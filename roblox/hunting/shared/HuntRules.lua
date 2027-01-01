--!strict
-- Purpose: the rules of a hunt as plain sums: the ring, the lines of a trail, size, coat, alarm, the count, experience, the ask.
-- Dependencies: HuntConfig. No instances, no clock: callers pass the time and a Random, so all of it is tested offline.
-- Public: every function below; the server decides with them, the client only draws with them.

local C = require(script.Parent:WaitForChild("HuntConfig")) :: any
local R = {}

export type Shot = { word: string, dist: number, unaware: boolean }
export type Hunt = {
	id: string, size: number, coat: number?, rank: number, tracked: boolean, faults: number, spooked: number,
	shot: Shot?, seam: { clean: number, hit: number }, chain: number, heels: boolean?,
}

local function lerp(a: number, b: number, t: number): number return a + (b - a) * t end
local function between(rng: any, r: { number }): number return rng:NextNumber(r[1], r[2]) end

-- the ring -----------------------------------------------------------------
-- seconds from the nearest close of the ring; the first close comes one period after the draw
function R.ringOff(held: number, period: number): number
	local k = math.max(1, math.floor(held / period + 0.5))
	return math.abs(held - k * period)
end
-- how wide the ring may be missed: the nearer you dared to come, the wider
function R.window(dist: number, bow: any, rank: number): number
	local B = C.Bow
	local t = math.clamp((dist - B.Near) / (B.Range - B.Near), 0, 1)
	return lerp(B.WindowNear, B.WindowFar, t) * (bow and bow.window or 1) * C.Stalk.Ranks[rank].ring
end
function R.judge(off: number, window: number, cleanShare: number): string
	if off <= window * cleanShare then return "clean" end
	return off <= window and "hit" or "miss"
end
-- damage of an arrow: prey falls to any hit; a fighter loses a share of its health, a sliver once it is up and angry
function R.damage(word: string, unaware: boolean, prey: boolean, hp: number, maxHp: number, bow: any): number
	local B = C.Bow
	if word == "miss" then return 0 end
	if prey then return hp * 2 end
	local share = not unaware and B.Awake or (word == "clean" and B.OpeningClean or B.OpeningHit)
	return math.min(maxHp * share, bow.power)
end

-- the trail ------------------------------------------------------------------
-- a hunter meets older animals as their own level grows
function R.rank(level: number): number
	local rank = 1
	for i, r in C.Stalk.Ranks do if level >= r.from then rank = i end end
	return rank
end
function R.signs(known: number, coat: number?, deep: boolean?): number
	local T = C.Trail
	return math.min(T.CoatSigns, (known >= T.KnownAfter and T.KnownSigns or T.Signs) + (coat and 1 or 0) + (deep and 1 or 0))
end
-- the lines that lead off a sign: { { yaw (radians), leg (studs), true } }, in no order that tells
function R.lines(rng: any, heading: number, level: number): { { any } }
	local T = C.Trail
	local n = (level >= T.TwoWrongFrom and rng:NextNumber() < 0.5) and 3 or 2
	local step = math.rad(T.Spread)
	local truth = rng:NextInteger(1, n)
	local out = {}
	for i = 1, n do
		local yaw = heading + (i - (n + 1) / 2) * step + rng:NextNumber(-0.12, 0.12)
		table.insert(out, { yaw, between(rng, i == truth and T.Leg or T.FalseLeg), i == truth })
	end
	return out
end

-- the animal -----------------------------------------------------------------
function R.size(rng: any): number -- 0 to 1, most of them in the middle
	return (rng:NextNumber() + rng:NextNumber() + rng:NextNumber()) / 3
end
function R.kg(id: string, size: number): number
	local kg = C.Species[id].kg
	local v = lerp(kg[1], kg[2], size)
	return v < 20 and math.floor(v * 10 + 0.5) / 10 or math.floor(v + 0.5)
end
function R.scale(size: number): number return lerp(C.Scale[1], C.Scale[2], size) end

export type World = { hour: number, weather: string, fullMoon: boolean }
function R.fits(when: string, w: World): boolean
	if when == "dawn" then return w.hour >= 5 and w.hour < 9 end
	if when == "dusk" then return w.hour >= 16 and w.hour < 20 end
	if when == "night" then return w.hour >= 20 or w.hour < 5 end
	if when == "rain" then return w.weather == "Rain" or w.weather == "Storm" end
	if when == "fog" then return w.weather == "Fog" end
	if when == "fullmoon" then return w.fullMoon end
	return true
end
-- which coat it wears (1 to 3) or nil; the rarest is asked first; dry = hunts since the last coat
function R.coat(rng: any, id: string, w: World, dry: number): number?
	local coats = C.Species[id].coats
	for i = #coats, 1, -1 do
		local c = coats[i]
		local chance = c[6] + (i == 1 and math.min(C.Coat.DryMost, dry * C.Coat.Dry) or 0)
		if R.fits(c[5], w) and rng:NextNumber() < chance then return i end
	end
	return nil
end

-- THE TALE of the rarest coat: how many steps of hunting until it is seen, and whether this is the hour it walks
function R.taleNeed(found: number): number return math.min(C.Tale.Most, C.Tale.First * (1 + found)) end
function R.taleStage(e: any): number -- 0 nothing yet, 1 hunters speak of it, 2 its tracks were found, 3 it has been seen
	if not e then return 0 end
	return math.clamp(math.floor((e.tale or 0) / R.taleNeed(e.found or 0) * 3), 0, 3)
end
function R.taleOut(b: any, id: string, w: World): boolean
	local coats = C.Species[id].coats
	return R.taleStage(b.kinds[id]) >= 3 and R.fits(coats[#coats][5], w)
end

-- the seam -----------------------------------------------------------------------
-- when each of the five cuts is due, in beats from the start: every species has its own rhythm
function R.points(id: string): { number }
	local out, at = {}, 0
	for i = 1, C.Seam.Points do
		at += C.Species[id] and C.Species[id].seam[i] or 1
		out[i] = at
	end
	return out
end
function R.nearest(points: { number }, at: number): number
	local best = 1
	for i, p in points do if math.abs(p - at) < math.abs(points[best] - at) then best = i end end
	return best
end

-- the stalk --------------------------------------------------------------------
function R.feed(rng: any, rank: number, downwind: boolean): number
	local S = C.Stalk
	return math.max(S.LeastFeed, between(rng, S.Feed) * S.Ranks[rank].feed * (downwind and S.Downwind or 1))
end
-- is your scent carried to it? wind in degrees (0 = blowing towards +X); dx, dz from you to the animal
function R.downwind(windDeg: number, dx: number, dz: number): boolean
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1 then return false end
	local a = math.rad(windDeg)
	return (dx * math.cos(a) + dz * math.sin(a)) / d > C.Stalk.DownwindDot
end
-- what your pace does: nil (nothing), "rise" (its head comes up), "gone" (it bolts or turns on you)
-- cover: 1 in the open; more when grass hides you, less when brambles crack under your feet
function R.alarm(mood: string, since: number, dist: number, speed: number, cover: number?): string?
	local S = C.Stalk
	if dist < S.Touch then return "gone" end
	dist *= cover or 1
	if mood == "listen" then
		return (since > S.Grace and speed > S.Still and dist < S.Hear) and "gone" or nil
	end
	return (mood == "feed" and speed > S.Run and dist < S.HearRun) and "rise" or nil
end

-- the count ---------------------------------------------------------------------
-- lines = { { label, points, kind } }, total, grade, flawless (nothing went wrong anywhere)
function R.count(h: Hunt): ({ { any } }, number, string, boolean)
	local N, lines = C.Count, {}
	local function add(label: string, n: number, kind: string) if n > 0 then table.insert(lines, { label, n, kind }) end end
	local s = h.shot
	if s then
		add(s.word == "clean" and "Clean shot" or "Hit", s.word == "clean" and N.Clean or N.Hit, s.word == "clean" and "perfect" or "add")
		if s.unaware then
			add(("Nerve, %d paces"):format(math.floor(s.dist + 0.5)), math.floor(N.Nerve * math.clamp(1 - (s.dist - C.Bow.Near) / (N.NerveFar - C.Bow.Near), 0, 1) + 0.5), "add")
		end
	end
	local faults = h.faults + h.spooked
	if h.tracked then add(faults == 0 and "Trail held" or "Trail", math.max(0, N.Trail - N.TrailFault * faults), faults == 0 and "perfect" or "add") else add("Chance meeting", N.Roaming, "add") end
	if h.heels then add("On its heels", N.Heels, "add") end
	add("Seam", h.seam.clean * N.SeamClean + h.seam.hit * N.SeamHit, h.seam.clean >= C.Seam.Points and "perfect" or "add")
	if h.size >= N.LargeFrom then add("Large animal", N.Large, "luck") end
	if h.coat then add(C.Species[h.id].coats[h.coat][2] .. " coat", N.Coat[h.coat], "crit") end
	if h.tracked then add(("Chain of %d"):format(h.chain), N.Chain * math.min(h.chain, N.ChainMost), "mult") end
	local total = 0
	for _, l in lines do total += l[2] end
	local grade = "common"
	for _, g in N.Grades do if total >= g[2] then grade = g[1] end end
	return lines, total, grade, R.clean(h) and h.seam.clean >= C.Seam.Points
end
function R.clean(h: Hunt): boolean
	return h.shot ~= nil and h.shot.unaware and h.shot.word == "clean" and h.faults == 0 and h.spooked == 0
end
-- three steps at most; a fault takes one step, never the whole chain
function R.chain(chain: number, clean: boolean): number
	return math.clamp(chain + (clean and 1 or -1), 0, C.Count.ChainMost)
end

-- experience --------------------------------------------------------------------------
function R.worth(level: number): number -- of a tracked hunt with a fine hide at this level
	local P = C.XP.Points
	for i = 2, #P do
		local a, b = P[i - 1], P[i]
		if level <= b[1] then
			local t = math.clamp((level - a[1]) / (b[1] - a[1]), 0, 1)
			return a[2] * (b[2] / a[2]) ^ t
		end
	end
	return P[#P][2]
end
function R.xp(h: Hunt, level: number, grade: string, asked: boolean): number
	if not h.tracked then return 0 end
	local X = C.XP
	local base = R.worth(math.min(level, C.Species[h.id].teach))
	return math.floor(base * X.Grade[grade] * (1 + X.Chain * h.chain) * (1 + (asked and X.Want or 0)) + 0.5)
end

-- the ask --------------------------------------------------------------------------------
export type Ask = { id: string, species: string, v: number? }
function R.ask(rng: any, species: { string }, last: Ask?): Ask?
	if #species == 0 then return nil end
	local list = {}
	for _, a in C.Asks do if not (last and last.id == a.id) then table.insert(list, a) end end
	local a = list[rng:NextInteger(1, #list)]
	local sp = species[rng:NextInteger(1, #species)]
	local v = a.v and between(rng, a.v) or nil
	if a.id == "near" and v then v = math.floor(v) end
	return { id = a.id, species = sp, v = v }
end
function R.askWords(a: Ask, name: string): string
	local words = ""
	for _, e in C.Asks do if e.id == a.id then words = e.words end end
	name = string.lower(name)
	if a.id == "near" then return words:format(name, a.v or 0) end
	if a.id == "heavy" then return words:format(name, tostring(R.kg(a.species, a.v or 0))) end
	return words:format(name)
end
function R.meets(a: Ask, h: Hunt): boolean
	if a.species ~= h.id then return false end
	local s = h.shot
	local clean = s ~= nil and s.unaware and s.word == "clean"
	if a.id == "clean" then return clean end
	if a.id == "near" then return clean and s ~= nil and s.dist <= (a.v or 0) end
	if a.id == "heavy" then return R.kg(h.id, h.size) >= R.kg(a.species, a.v or 0) end
	if a.id == "seam" then return h.seam.clean + h.seam.hit >= C.Seam.Points end
	if a.id == "trail" then return h.tracked and h.faults == 0 and h.spooked == 0 end
	return false
end

-- the journal ------------------------------------------------------------------------------
export type Entry = { n: number, best: number, coats: number, tale: number, found: number } -- coats: 1, 2, 4 added up; tale: steps towards the rarest coat; found: how many of those
export type Book = { kinds: { [string]: Entry }, chain: number, dry: number, ask: Ask?, asks: number }
local function num(v: any, lo: number, hi: number): number
	v = tonumber(v)
	return (v and v == v) and math.clamp(v, lo, hi) or lo
end
-- a saved journal, made safe: unknown species and broken numbers are dropped
function R.book(raw: any): Book
	raw = type(raw) == "table" and raw or {}
	local out: Book = { kinds = {}, chain = math.floor(num(raw.chain, 0, C.Count.ChainMost)), dry = math.floor(num(raw.dry, 0, C.BookDry)), asks = math.floor(num(raw.asks, 0, 1e9)), ask = nil }
	for id, e in type(raw.kinds) == "table" and raw.kinds or {} do
		if C.Species[id] and type(e) == "table" then
			out.kinds[id] = { n = math.floor(num(e.n, 0, 1e9)), best = num(e.best, 0, C.Species[id].kg[2]), coats = math.floor(num(e.coats, 0, 7)), tale = num(e.tale, 0, C.Tale.Most), found = math.floor(num(e.found, 0, 1e6)) }
		end
	end
	local a = raw.ask
	if type(a) == "table" and C.Species[a.species] then
		for _, e in C.Asks do
			if e.id == a.id and (not e.v or type(a.v) == "number") then out.ask = { id = a.id, species = a.species, v = e.v and num(a.v, e.v[1], e.v[2]) or nil } end
		end
	end
	return out
end
-- what a hunt does to the tale; h = nil: the rarest coat got away
function R.tell(e: any, h: Hunt?)
	local T, rarest = C.Tale, h and h.coat == #C.Species[h.id].coats
	if rarest then e.tale, e.found = 0, (e.found or 0) + 1
	elseif h then e.tale = math.min(T.Most, (e.tale or 0) + (R.clean(h) and T.Clean or T.Plain))
	else e.tale = math.min(e.tale or 0, math.max(0, R.taleNeed(e.found or 0) - T.Slip)) end
end
-- writes one finished hunt; returns whether the weight and the coat are new
function R.write(book: Book, h: Hunt): (boolean, boolean)
	local e = book.kinds[h.id] or { n = 0, best = 0, coats = 0, tale = 0, found = 0 }
	book.kinds[h.id] = e
	local kg, hadOne = R.kg(h.id, h.size), e.n > 0
	local record = kg > e.best
	e.n += 1
	e.best = math.max(e.best, kg)
	local bit = h.coat and 2 ^ (h.coat - 1) or 0
	local fresh = bit > 0 and math.floor(e.coats / bit) % 2 == 0
	if fresh then e.coats += bit end
	if h.tracked then R.tell(e, h) end
	if h.tracked then book.dry = h.coat and 0 or math.min(book.dry + 1, C.BookDry) end
	return record and hadOne, fresh
end
function R.hasCoat(e: Entry?, i: number): boolean
	return e ~= nil and math.floor(e.coats / 2 ^ (i - 1)) % 2 == 1
end

return R

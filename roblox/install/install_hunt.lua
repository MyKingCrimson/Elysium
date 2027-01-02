-- Elysium: Hunt installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[HuntInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.HuntConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number, species, coat, item and recipe of the hunting rework (trail, stalk, bow, seam, journal).
-- Dependencies: none (SkillData and RecipeConfig call extend and read Recipes).
-- Public: HuntConfig.<section>, HuntConfig.extend(K), HuntConfig.items(hex), HuntConfig.Recipes.

local C = {}

-- TRAIL: three signs, a short walk between them, never a stop to stare at the ground
C.Trail = {
	Signs = 3, KnownSigns = 2, CoatSigns = 4, -- a species you know well has fewer signs, a rare coat one more
	KnownAfter = 15, -- hunts of one species until you know it well
	Leg = { 28, 40 }, FalseLeg = { 20, 26 }, -- studs: a wrong line gives out sooner
	Spread = 48, -- degrees between two lines leading off
	TwoWrongFrom = 20, -- Hunting level from which a sign can have two wrong lines
	Arrive = 9, -- studs
	First = { 24, 38 }, FirstCone = 35, -- where the first sign lies, ahead of the way you go
	FirstWait = { 5, 8 }, NextWait = { 2, 4 }, -- seconds of walking in hunting grounds before a fresh trail shows
	LoseAt = 130, LoseAfter = 12, -- studs and seconds away from the trail before it is given up (no fault)
	Quarry = { 48, 58 }, -- studs from the last sign to the animal
	-- two trails show at once and you take one: the other is of another kind, or older and deeper: one more sign, a heavier animal
	Pair = { Apart = { 28, 48 }, Want = 0.5, Deep = 0.6 }, -- degrees to either side; chance that the second is the kind you are asked for; the least size of a deep print
	FreshLeg = { 44, 56 }, -- after the first bolt: one fresh sign this far on
	Heels = 3, WindedFeed = 1.35, WindedQuarry = { 38, 46 }, -- reach it in so many seconds and the animal is out of breath: near, and slow to look up
	Gear = 2, Grounds = 90, -- seconds between looks at pack and place; studs round a zone that still count
}

-- STALK: it feeds (walk), its head comes up (the tell), it listens (stand still)
C.Stalk = {
	Tick = 0.1, Feed = { 1.8, 3.0 }, Tell = 0.5, Listen = { 1.1, 1.9 }, Grace = 0.3, -- grace: what a slow line costs is not your fault
	Still = 3, Run = 20, -- studs/s: below Still you are standing, above Run you are heard
	Hear = 75, HearRun = 45, Touch = 8, Stands = 5, Crouched = 3, -- a standing and a crouched body in studs, for how much of it the grass hides
	LeastFeed = 1.5, -- seconds it always feeds: long enough for one ring to close
	FirstHunts = 3, -- so many hunts long the game says what to do, after that the animal says it
	Downwind = 0.65, DownwindDot = 0.5, -- your scent on the wind: it feeds this much shorter
	Watch = 95, -- studs: animals further from every raised bow are left to their usual ways
	Bolt = 3.5, Abandon = 30, -- seconds
	-- older animals for better hunters: shorter feeding and tell, wider awake
	Ranks = {
		{ name = "", from = 1, feed = 1, tell = 0.5, ring = 1 },
		{ name = "Old ", from = 30, feed = 0.9, tell = 0.45, ring = 0.92 },
		{ name = "Wary ", from = 60, feed = 0.8, tell = 0.4, ring = 0.85 },
		{ name = "Elder ", from = 85, feed = 0.72, tell = 0.36, ring = 0.8 },
	},
}

-- BOW: hold to draw, a ring closes, let go as it meets the point. Animals only, always.
C.Bow = {
	Period = 1.0, Range = 90, Near = 12, -- studs
	WindowNear = 0.17, WindowFar = 0.07, CleanShare = 0.5, -- seconds either side of the ring; the inner share is a clean shot
	Cooldown = 0.7, AimDot = 0.985, Late = 0.5, Early = 0.05, -- how old or early a client's time may be
	OpeningClean = 0.6, OpeningHit = 0.4, Awake = 0.08, -- share of a fighter's health: unaware, and once it is up
	MaxHold = 6, -- seconds the arm lasts
	Arrow = 220, -- studs/s, for the eye only
	PassBy = 30, -- studs: an arrow gone wide startles what stands this near its way
}
C.Bows = {
	HuntingBow = { power = 110, window = 1 },
	HornBow = { power = 240, window = 1.15 },
	TuskBow = { power = 460, window = 1.3 },
}

-- SEAM: five points along a drawn line, a ring on each. Doing nothing still ends with a common hide.
C.Seam = { Points = 5, Lead = 0.5, Beat = { 0.55, 0.1 }, Window = 0.16, PerTier = 0.01, CleanShare = 0.5, MostPrime = 3 } -- a species' own rhythm is its `seam`. beat = [1] + [2] x the knife's old time

-- COUNT: what the hide is worth, line by line
C.Count = {
	Clean = 30, Hit = 15, Nerve = 20, NerveFar = 65,
	Heels = 8, -- you ran it out of breath: part of what the first fright cost
	Trail = 20, TrailFault = 10, Roaming = 5, SeamClean = 6, SeamHit = 3,
	Chain = 4, ChainMost = 3, Large = 10, LargeFrom = 0.75, Coat = { 8, 14, 22 },
	Grades = { { "common", 0 }, { "fine", 50 }, { "superior", 78 }, { "masterwork", 102 } },
	Prime = { common = 0, fine = 1, superior = 1, masterwork = 2 },
}

-- TEMPER: how those that fight come for you. The blow itself (damage, reach, wind-up) stays as SkillConfig has it
C.Temper = {
	-- it stands and warns (seconds), comes straight, runs past by so much, and needs a moment to turn
	Boar = { Warn = 0.7, From = 26, Past = 9, Turn = 0.9 },
	-- it stands up on its hind legs and roars (seconds), drops onto all fours, then comes after you; lost sight of for so long, it stands up again. Each blow has its own warning: it rears for the whole wind-up
	Bear = { Warn = 1.2, Drop = 0.45, From = 24, Chase = 8 },
	-- it circles at this distance and springs when you look away (Side: below this share of a full look), or at the latest after Wait[2] seconds
	Wolf = { Ring = 11, Gait = 0.55, Arc = 40, Side = 0.35, Wait = { 1.2, 4 }, Spring = 3 },
	MoonmarkedWolf = { Ring = 12, Gait = 0.6, Arc = 40, Side = 0.5, Wait = { 0.8, 2.6 }, Spring = 3 },
}

-- EXPERIENCE of a whole tracked hunt (on top of today's kill and skin XP), by level: about 80 hours to 100
C.XP = {
	Points = { { 1, 20 }, { 10, 60 }, { 30, 170 }, { 50, 430 }, { 70, 810 }, { 85, 1190 }, { 100, 1360 } },
	Grade = { common = 0.7, fine = 1, superior = 1.2, masterwork = 1.45 },
	Chain = 0.05, Want = 0.35,
}

-- COATS: chance per hunt when its hour or weather is right; every hunt without one adds Dry
C.Coat = { Dry = 0.004, DryMost = 0.12 }
-- THE TALE: every tracked hunt of a species brings its rarest coat nearer. Once it has been seen, its trail shows at its hour
-- First: steps until then, each one found makes the next that much longer; Slip: lost by a mistake, it keeps away for so many
C.Tale = { First = 12, Most = 96, Clean = 2, Plain = 1, Slip = 4, Size = 0.8 }
-- seam: how long each of the five cuts takes against the others (together 5, none under 0.7)
-- teach: the level up to which the species still teaches at full worth. kg = lightest, heaviest
-- coats: id, name, colour, belly, when = any | dawn | dusk | night | rain | fog | fullmoon, chance, extra = item it always gives
C.Species = {
	Hare = { teach = 20, seam = { 1, 1, 1, 1, 1 }, kg = { 2, 6.5 }, prime = "PrimeHarePelt", print = "pad", sign = "Nibbled clover and round droppings", coats = {
		{ "Russet", "Russet", "#7a5238", "#d6b08c", "dusk", 0.06 }, { "Ash", "Ash", "#5c5a5a", "#a9a6a2", "rain", 0.03 },
		{ "Silver", "Silver", "#d9dde2", "#f2f4f6", "dawn", 0.012, extra = "SilverHarePelt" } } },
	Grouse = { teach = 20, seam = { 0.7, 0.7, 1.45, 0.7, 1.45 }, kg = { 0.5, 1.4 }, prime = "PrimePlume", print = "bird", sign = "A dust bath and one loose feather", coats = {
		{ "Copper", "Copper", "#96532f", "#c99a6a", "dusk", 0.06 }, { "Slate", "Slate", "#4b5560", "#8f9aa5", "fog", 0.03 },
		{ "Snow", "Snow", "#e8e9ea", "#ffffff", "dawn", 0.012 } } },
	Deer = { teach = 45, seam = { 1.2, 1.2, 0.7, 0.7, 1.2 }, kg = { 55, 210 }, prime = "PrimeDeerHide", print = "hoof", sign = "Split hooves and a browsed twig", coats = {
		{ "Dark", "Dark", "#4d3424", "#8b6b4c", "rain", 0.06 }, { "Dappled", "Dappled", "#b98a5a", "#ecd9b8", "dawn", 0.03 },
		{ "White", "White", "#ece8df", "#fbf9f4", "fog", 0.01, extra = "WhiteStagAntler" } } },
	Boar = { teach = 60, seam = { 1.3, 0.7, 1.3, 0.7, 1 }, kg = { 45, 190 }, prime = "PrimeBoarHide", print = "hoof", sign = "Turned earth and a muddied trunk", coats = {
		{ "Rust", "Rust", "#6a4a30", "#9a7654", "dusk", 0.06 }, { "Black", "Black", "#211d1b", "#3c3532", "night", 0.03 },
		{ "Bristleback", "Silver Bristleback", "#8f9193", "#4a4340", "fog", 0.012 } } },
	Wolf = { teach = 80, seam = { 0.8, 0.8, 0.8, 1.6, 1 }, kg = { 26, 72 }, prime = "PrimeWolfPelt", print = "paw", sign = "Four toes and claw marks", coats = {
		{ "Dun", "Dun", "#8c7350", "#c6b08a", "any", 0.05 }, { "Black", "Black", "#262626", "#4a4846", "rain", 0.03 },
		{ "Alpha", "Alpha", "#4f4b47", "#8d877f", "night", 0.012, extra = "AlphaWolfPelt" } } },
	Bear = { teach = 100, seam = { 1.5, 1.3, 0.7, 0.7, 0.8 }, kg = { 110, 430 }, prime = "PrimeBearPelt", print = "paw", sign = "A clawed trunk, hair in the bark", coats = {
		{ "Cinnamon", "Cinnamon", "#8a5330", "#a8724a", "dusk", 0.05 }, { "Black", "Black", "#1f1c1b", "#3a3431", "night", 0.03 },
		{ "Pale", "Pale", "#cbbfa8", "#e3dac8", "fog", 0.01, extra = "GreatBearHeart" } } },
	MoonmarkedWolf = { teach = 100, seam = { 0.7, 1.4, 0.7, 1.4, 0.8 }, kg = { 80, 165 }, prime = "PrimeMoonPelt", print = "paw", sign = "Prints that hold the moonlight", coats = {
		{ "Frost", "Frost", "#aebfd8", "#dfe8f5", "any", 0.05 }, { "Eclipse", "Eclipse", "#2b3045", "#596080", "fog", 0.03 },
		{ "FullMoon", "Full Moon", "#f0f3fb", "#ffffff", "fullmoon", 0.02, extra = "MoonCore" } } },
}
C.Scale = { 0.9, 1.18 } -- the smallest and largest body against today's model

-- THE ASK: one request at a time; it never runs out and is never lost
-- id, words (%s = species), v = { lowest, highest }
C.Asks = {
	{ id = "clean", words = "A %s with one clean shot" },
	{ id = "near", words = "A clean %s from within %d paces", v = { 22, 34 } },
	{ id = "heavy", words = "A %s of at least %s kg", v = { 0.55, 0.75 } },
	{ id = "seam", words = "A %s without a slip on the seam" },
	{ id = "trail", words = "A %s without losing the trail" },
}
C.AskSwap = 300 -- seconds between two swaps
C.BookDry = 500 -- cap of the counter of hunts without a coat

C.View = { Range = 160, Prints = 7, PrintWide = 1.7, Lift = 0.07, Hush = { 4, 90 }, Told = 6, Ray = 12, ArrowRange = 200, NeckFeed = -0.95, NeckListen = 0.4, NeckRate = 9 }

---------------------------------------------------------------------------
-- Items: prime hides (materials), three bows, the journal
---------------------------------------------------------------------------
C.Materials = {
	PrimeHarePelt = { name = "Prime Hare Pelt", icon = "hide", color = "#c4ab86", value = 14, weight = 0.3, rarity = "uncommon", use = "Leatherworking" },
	PrimePlume = { name = "Prime Plume", icon = "feather", color = "#a98658", value = 12, weight = 0.1, rarity = "uncommon", use = "Fletching, Tailoring" },
	PrimeDeerHide = { name = "Prime Deer Hide", icon = "hide", color = "#b07b50", value = 32, weight = 1.5, rarity = "uncommon", use = "Bowmaking, Leatherworking" },
	PrimeBoarHide = { name = "Prime Boar Hide", icon = "hide", color = "#6d5140", value = 55, weight = 2, rarity = "uncommon", use = "Bowmaking, Leatherworking" },
	PrimeWolfPelt = { name = "Prime Wolf Pelt", icon = "hide", color = "#8d8982", value = 80, weight = 1.5, rarity = "rare", use = "Leatherworking" },
	PrimeBearPelt = { name = "Prime Bear Pelt", icon = "hide", color = "#5c4331", value = 165, weight = 4, rarity = "rare", use = "Bowmaking, Leatherworking" },
	PrimeMoonPelt = { name = "Prime Moonmarked Pelt", icon = "hide", color = "#dbe2f2", value = 900, weight = 1.8, rarity = "legendary", use = "Leatherworking" },
}
local BOW = "For game only: it will not loose at people. Use it to raise and lower it; hold to draw, let go as the ring closes."
C.Tools = {
	HuntingBow = { name = "Hunting Bow", kind = "tool", bow = "HuntingBow", rarity = "common", stack = 1, weight = 2, icon = "roll", color = "#7a5638", lvl = 1, caption = "Hunting · Bow", desc = BOW },
	HornBow = { name = "Horn Bow", kind = "tool", bow = "HornBow", rarity = "uncommon", stack = 1, weight = 2.2, icon = "horn", color = "#cbb08a", lvl = 15, caption = "Hunting · Bow", desc = "Antler and sinew on a wooden heart; a wider ring. " .. BOW },
	TuskBow = { name = "Tusk Bow", kind = "tool", bow = "TuskBow", rarity = "rare", stack = 1, weight = 2.6, icon = "fang", color = "#e6d9bd", lvl = 40, caption = "Hunting · Bow", desc = "Boar tusk and bear hide; strong enough for the largest game. " .. BOW },
	HuntersJournal = { name = "Hunter's Journal", kind = "tool", huntBook = true, rarity = "common", stack = 1, weight = 0.5, icon = "roll", color = "#6a4a34", lvl = 1, caption = "Hunting · Journal", desc = "Your largest animals, the coats you have found and what the hunters' lodge asks for now." },
}
C.Recipes = {
	{ output = "HuntingBow", level = 1, xp = 24, category = "Hunting", materials = { { "Comp_WoodenShaft", 2 }, { "Comp_Bowstring", 1 } }, unlock = { { type = "starter" } } },
	{ output = "HuntersJournal", level = 1, xp = 12, category = "Hunting", materials = { { "Comp_ClothWrap", 2 }, { "HarePelt", 1 } }, unlock = { { type = "starter" } } },
	{ output = "HornBow", level = 18, xp = 70, category = "Hunting", materials = { { "Antler", 4 }, { "Sinew", 3 }, { "PrimeDeerHide", 2 } }, unlock = { { type = "starter" } } },
	{ output = "TuskBow", level = 42, xp = 260, category = "Hunting", materials = { { "BoarTusk", 6 }, { "Sinew", 6 }, { "PrimeBoarHide", 3 }, { "PrimeBearPelt", 2 } }, unlock = { { type = "starter" } } },
}

-- prime hides join the hunting materials, so the market, the journal of items and F2 know them
function C.extend(K: any)
	for id, m in C.Materials do
		m.desc = "Only from an animal taken well. Used in " .. m.use .. "."
		K.Materials[id] = K.Materials[id] or m
	end
end
function C.items(hex: (string) -> any): { [string]: any }
	local out = {}
	for id, t in C.Tools do
		local d: any = table.clone(t)
		d.iconColor, d.color = hex(t.color), nil
		d.craft, d.lvl, d.hunting = { cat = "hunting", lvl = t.lvl }, nil, true
		out[id] = d
	end
	return out
end

return C
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.HuntRules', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.BeastMotion', class = 'ModuleScript', source = [=[
--!strict
--!native
--!optimize 2
-- Purpose: how a four-legged animal to hunt moves: steps that hold the ground, grazing, the head that shoots up, flight, a blow, its fall. Maths only.
-- Dependencies: BoneRig, MotionMath (the creature base). One table of numbers per animal (Kinds).
-- Public: new(parts, kind, seed) -> state; update(state, dt, input) -> pose, lift (CFrame of the body's origin). input = { at: CFrame of the spot on the ground under it,
--         speed, mood: "feed" | "rise" | "listen" | nil, since (seconds in that mood), look: Vector3? (from it, in its own axes), ground: ((Vector3) -> number)?, hurt, dead (seconds),
--         angry: boolean (it fights), blow (seconds since its blow began), hit, over (when that blow lands and ends, seconds), fall (1 or -1: to which side it goes down) }.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RIG = require(ReplicatedStorage:WaitForChild("BoneRig")) :: any
local MM = require(ReplicatedStorage:WaitForChild("MotionMath")) :: any
local V3, CF, ANG, rad, sin, cos, pi = Vector3.new, CFrame.new, CFrame.Angles, math.rad, math.sin, math.cos, math.pi

local M = {}
-- gaits: at = studs a second at which it takes this stride, from = the speed at which it goes over into it, vault = how far hips and shoulders rise (walk) or sink (trot) over a leg that stands, stride, duty = share of a stride a hoof stands, when each hoof lands (share of a stride), lift, bounce, pitch in degrees, bend of the back
M.Kinds = {
	-- length: studs from hips to shoulders; swing: degrees hips turn with a step; nod; crouch before it sets off; muzzle: from the joint of the head; bite: studs over the ground
	Deer = {
		flank = { 40, 29, 14 }, -- the neck when it reaches round to its own side
		gaits = {
			{ at = 4, from = 0, vault = 0.1, stride = 3.4, duty = 0.66, off = { HL = 0, FL = 0.24, HR = 0.5, FR = 0.74 }, lift = 0.42, bounce = 0.05, pitch = 0.8, back = 1 },
			{ at = 10, from = 6.5, vault = -0.15, stride = 6, duty = 0.38, off = { HL = 0, FL = 0.5, HR = 0.5, FR = 0 }, lift = 0.7, bounce = 0.16, pitch = 1, back = 1 },
			{ at = 23, from = 14, vault = 0, stride = 11.6, duty = 0.14, off = { HL = 0, HR = 0.07, FL = 0.49, FR = 0.57 }, lift = 1.15, bounce = 0.62, pitch = 9, back = 13 },
		},
		-- degrees from rest: Neck, Neck2, Head (minus = down)
		length = 2.4, swing = 9, nod = 6, blade = 0.13, crouch = 1, spring = 0.9, skull = 0.5, muzzle = V3(0, -0.33, -0.92), bite = 0.14, stamps = true,
		graze = { -87, -9, 117 }, bow = 30, reach = 0.46, sink = 0.68, apart = 0.42, -- reach: how much longer the neck stretches; apart: studs between the front hooves, one before the other
		 high = { 17, 10, -23 }, walk = { -8, -4, 6 }, run = { -14, -2, 13 },
		runs = { 11, 6 }, eye = 5.2, flat = 0.66, drop = 0.7, fold = 0.32, lies = 0, long = 1, flag = -74, -- from what speed it bounds and over how much; how high it looks from; how high it lies on its side; how far its knees let it down; its tail in flight
	},
	-- drawn far larger than it lives, so these speeds are larger too. hop: from what speed both hind feet push together
	Hare = {
		gaits = {
			{ at = 5, from = 0, vault = 0, stride = 3.4, duty = 0.34, off = { HL = 0, HR = 0.03, FL = 0.46, FR = 0.54 }, lift = 0.5, bounce = 0.2, pitch = 4, back = 9 },
			{ at = 22, from = 12, vault = 0, stride = 9, duty = 0.16, off = { HL = 0, HR = 0.03, FL = 0.48, FR = 0.56 }, lift = 0.7, bounce = 0.45, pitch = 7, back = 15 },
			{ at = 58, from = 38, vault = 0, stride = 20, duty = 0.1, off = { HL = 0, HR = 0.05, FL = 0.48, FR = 0.6 }, lift = 1, bounce = 0.45, pitch = 7, back = 20 },
		},
		length = 2, swing = 4, nod = 2, blade = 0.06, crouch = 0.25, spring = 0.6, skull = 0.45, muzzle = V3(0, -0.28, -0.64), bite = 0.12,
		graze = { -52, -22, 44 }, bow = 12, reach = 0.1, sink = 0.2, apart = 0.25,
		high = { 16, 12, -12 }, walk = { -6, -4, 6 }, run = { -26, -14, 26 },
		runs = { 24, 16 }, hop = { 0.3, 2 }, eye = 3.2, flat = 0.68, rests = -0.1, knee = 0.75, drop = 0.5, float = 0.2, fold = 0.2, lies = -20, long = 0.8, flag = -30,
		ears = { 30, 44, 0.35 }, -- laid back at ease, further in flight, how far they turn
	},
	Boar = {
		gaits = {
			{ at = 2.8, from = 0, vault = 0.065, stride = 2.1, duty = 0.64, off = { HL = 0, FL = 0.24, HR = 0.5, FR = 0.74 }, lift = 0.24, bounce = 0.04, pitch = 0.8, back = 1 },
			{ at = 6.5, from = 4.5, vault = -0.09, stride = 3.5, duty = 0.38, off = { HL = 0, FL = 0.5, HR = 0.5, FR = 0 }, lift = 0.34, bounce = 0.09, pitch = 1.2, back = 1 },
			{ at = 15, from = 9.5, vault = 0, stride = 6.7, duty = 0.18, off = { HL = 0, HR = 0.1, FL = 0.46, FR = 0.57 }, lift = 0.55, bounce = 0.3, pitch = 8, back = 11 },
		},
		length = 2.2, swing = 8, nod = 4, blade = 0.1, crouch = 0.45, spring = 0.3, skull = 0.42, muzzle = V3(0, -0.72, -1.5), bite = 0.02,
		graze = { -20, -8, 12 }, bow = 10, reach = 0.14, sink = 0.22, apart = 0.3, root = 1, -- root: it shoves the earth up with its snout
		high = { 12, 9, 2 }, walk = { -6, -4, 4 }, run = { -12, -6, 6 },
		runs = { 8, 5 }, eye = 2.5, flat = 0.72, drop = 0.45, fold = 0.34, lies = -45, long = 0.65, flag = -95,
		-- angry: how it stands. warn: head low but facing you, weight rocking back, a hoof that scrapes. blow: see `blow` in update; rear and land in degrees, ahead and rise in studs
		angry = { neck = { -12, -7, 17 }, sink = 0.08, ears = 24, jaw = 4 }, bristle = { 0.2, 0.17 },
		blow = { back = 0.6, sink = 0.3, arch = 10, pitch = 2, neck = { -18, -12, 12 }, ahead = 1.6, rise = 0.3, rear = -5, land = 5, strike = { 10, 14, 26 }, twist = 20, roll = 22, jaw = { 6, 10 }, pull = { 0, 0, 0 }, reach = 0.5, step = 0.35, dig = 1 },
	},
	Wolf = {
		flank = { 36, -55, -16 },
		gaits = {
			{ at = 3.5, from = 0, vault = 0.075, stride = 3.2, duty = 0.64, off = { HL = 0, FL = 0.24, HR = 0.5, FR = 0.74 }, lift = 0.3, bounce = 0.04, pitch = 0.6, back = 1 },
			{ at = 8.5, from = 5.5, vault = -0.1, stride = 5.2, duty = 0.42, off = { HL = 0, FL = 0.5, HR = 0.5, FR = 0 }, lift = 0.42, bounce = 0.1, pitch = 0.8, back = 1 },
			{ at = 20, from = 12.5, vault = 0, stride = 10.8, duty = 0.17, off = { HL = 0, HR = 0.09, FL = 0.5, FR = 0.6 }, lift = 0.7, bounce = 0.34, pitch = 7, back = 20 },
		},
		length = 2.2, swing = 9.5, nod = 4.6, blade = 0.12, crouch = 0.75, spring = 0.55, skull = 0.3, muzzle = V3(0, -0.24, -1.3), bite = 0.2, meat = true,
		graze = { -62, -24, 46 }, bow = 14, reach = 0.14, sink = 0.35, apart = 0.3,
		high = { 22, 14, -26 }, walk = { -16, -8, 20 }, run = { -24, -10, 30 },
		runs = { 11, 6 }, eye = 3.4, flat = 0.58, drop = 0.6, fold = 0.34, lies = -62, long = 0.75, flag = -36,
		angry = { neck = { -30, -12, 36 }, sink = 0.26, ears = 42, jaw = 7 }, bristle = { 0.11, 0.09 },
		blow = { back = 0.62, sink = 0.62, arch = 13, pitch = 3, neck = { -14, 26, -10 }, ahead = 2.1, trail = 1.5, rise = 1.25, rear = 13, land = -13, strike = { -22, -8, 20 }, twist = 0, roll = 14, jaw = { 32, 5 }, pull = { 22, 20, -30 }, reach = 1.5, step = 0.9 },
	},
	-- heavy: it rolls from side to side over flat feet, and it can stand up. tall: degrees the trunk comes up, studs the hips sink and go back over the heels
	Bear = {
		flank = { 30, 20, 20 },
		gaits = {
			{ at = 4.5, from = 0, vault = 0.09, stride = 4.3, duty = 0.66, off = { HL = 0, FL = 0.2, HR = 0.5, FR = 0.7 }, lift = 0.42, bounce = 0.05, pitch = 0.9, back = 1 },
			{ at = 9.5, from = 6.5, vault = -0.1, stride = 6.2, duty = 0.44, off = { HL = 0, FL = 0.42, HR = 0.5, FR = 0.92 }, lift = 0.6, bounce = 0.13, pitch = 1.4, back = 1.5 },
			{ at = 20, from = 13, vault = 0, stride = 10.4, duty = 0.2, off = { HL = 0, HR = 0.12, FL = 0.47, FR = 0.6 }, lift = 0.85, bounce = 0.42, pitch = 8, back = 16 },
		},
		length = 3, swing = 9, nod = 5, blade = 0.17, crouch = 0.7, spring = 0.3, skull = 0.5, muzzle = V3(0, -0.36, -1.36), bite = 0.12,
		graze = { -52, -22, 24 }, bow = 14, reach = 0.16, sink = 0.5, apart = 0.45,
		high = { 14, 9, -12 }, walk = { -13, -6, 9 }, run = { -14, -5, 14 },
		runs = { 11, 6 }, eye = 3.9, flat = 0.98, drop = 0.8, fold = 0.32, lies = -20, long = 0.9, flag = -20,
		angry = { neck = { -17, -8, 20 }, sink = 0.14, ears = 34, jaw = 6 }, bristle = { 0.14, 0.12 },
		tall = { pitch = 70, sink = -0.1, back = 0.4 },
		blow = { back = 0.1, sink = 0.15, arch = 9, pitch = 4, neck = { 2, 2, 2 }, ahead = 1.9, rise = 0.1, rear = 0, land = -7, strike = { -12, -4, 12 }, twist = 12, roll = 8, jaw = { 26, 12 }, pull = { 4, 4, -4 }, reach = 0.6, step = 0.4, rears = 0.66 },
	},
}
local LIES = 80 -- degrees it goes over: not quite flat, so it lies on its ribs and its legs reach the ground
local LEGS = {
	FL = { "ArmL", "ForeL", "CannonL", "HoofL" }, FR = { "ArmR", "ForeR", "CannonR", "HoofR" },
	HL = { "ThighL", "ShinL", "HockL", "FootL" }, HR = { "ThighR", "ShinR", "HockR", "FootR" },
}
local ORDER = { "HL", "HR", "FL", "FR" }

export type State = any
type Out = { [string]: any }
function M.new(parts: any, kind: string, seed: number): State
	local st: any = { rig = RIG.new(parts), kind = M.Kinds[kind], who = kind, seed = seed, throws = 0, t = seed * 7.3 % 20, phase = seed * 0.37 % 1, feet = {}, off = {}, beat = 0, hand = 1, gait = 1,
		pace = 0.9 + 0.2 * MM.chance(seed * 1.9), breath = MM.chance(seed), deep = 1, effort = 0, blinkAt = 1, blinked = -9, swayAt = 0, sway = 0, lazy = 0, glanceAt = 0, glance = 0, glanceUp = 0, actAt = 2 + 4 * MM.chance(seed * 3.1),
		ears = { L = { at = 0, to = 0 }, R = { at = 0.4, to = 0 } }, wagAt = 1, wag = 0, give = MM.chance(seed * 5.3) }
	for name, chain in LEGS do
		local foot, hock = parts[chain[4]].pivot, parts[chain[3]].pivot
		st.feet[name] = { chain = chain, home = V3(foot.X, 0, foot.Z), up = foot.Y, shank = hock - foot, air = false, front = name:sub(1, 1) == "F",
			spread = if name == "FL" then V3(-0.1, 0, -1) elseif name == "FR" then V3(0.1, 0, 0.6) elseif name == "HL" then V3(-0.06, 0, 0.55) else V3(0.06, 0, -0.45) }
	end
	for i, n in { "Neck2", "Head" } do st["along" .. i] = parts[n].pivot - parts[parts[n].parent].pivot end
	return st
end

local function mix(a: number, b: number, u: number): number return a + (b - a) * u end
-- a new number, 0 to 1, each time it is asked: no two animals alike, nothing twice in the same beat
local function dice(st: any): number
	st.throws += 1
	return MM.chance(st.seed * 0.731 + st.throws * 1.618)
end
local function between(st: any, a: number, b: number): number return a + (b - a) * dice(st) end

-- its gait: it goes over into the next one at a certain speed and keeps it until it is well below, so it never wavers between two
local function gaitOf(st: any, K: any, v: number, dt: number): (any, any, number)
	local g = K.gaits
	local to = st.gaitTo or 1
	while to < #g and v > g[to + 1].from do to += 1 end
	while to > 1 and v < g[to].from * 0.78 do to -= 1 end
	if st.launched and st.launched < 0.7 then to = #g end -- a leap starts in its fastest gait
	st.gaitTo = to
	st.gait = RIG.soft(st.rig, "gait", to, 7, dt)
	local i = math.clamp(math.floor(st.gait), 1, #g - 1)
	return g[i], g[i + 1], math.clamp(st.gait - i, 0, 1)
end

-- where each hoof is, in the world: it stays where it stands until it is lifted
local function steps(st: any, dt: number, input: any, at: CFrame, g1: any, g2: any, u: number, v: number)
	local duty, stride = mix(g1.duty, g2.duty, u), mix(g1.stride * (v / g1.at) ^ 0.45, g2.stride * (v / g2.at) ^ 0.45, u)
	stride = math.max(stride, 0.6 * g1.stride)
	local worst = 0
	local function home(f: any): Vector3 return if st.wide then f.home + f.spread * st.kind.apart else f.home end
	for _, name in ORDER do
		local f = st.feet[name]
		if f.stand and not f.air then worst = math.max(worst, ((at:PointToObjectSpace(f.stand) - home(f)) * V3(1, 0, 1)).Magnitude) end
	end
	local moving = v > 0.6
	local beat = if moving then v / stride elseif worst > 0.3 then 1.15 + worst elseif st.beat > 0 and worst > 0.16 then 0.9 else 0
	if beat == 0 then for _, f in st.feet do if f.air then beat = 1.2 end end end -- a hoof in the air comes down first
	st.beat = if beat == 0 then 0 elseif st.beat == 0 and moving then beat else math.max(st.beat, 0.15) + (beat - math.max(st.beat, 0.15)) * (1 - math.exp(-12 * dt))
	local gathers = st.launched and st.launched < 0.2
	st.phase = (st.phase + st.beat * dt * (if st.launched then mix(0.12, 1, MM.smooth((st.launched - 0.1) / 0.16)) else 1)) % 1 -- it pushes off with both hind feet
	st.duty = duty
	for _, name in ORDER do
		local f = st.feet[name]
		local a, b = g1.off[name], g2.off[name]
		local want = a + (((b - a) + 0.5) % 1 - 0.5) * u
		st.off[name] = st.off[name] or want
		st.off[name] += (((want - st.off[name]) + 0.5) % 1 - 0.5) * (1 - math.exp(-7 * dt))
		local p = (st.phase - st.off[name]) % 1
		-- where it would land: ahead of its place by half of what the body travels while it stands
		local lead = if moving then duty * stride / 2 else 0
		local way = st.way or V3(0, 0, -1)
		local land = at:PointToWorldSpace(home(f) + way * lead)
		local function grounded(w: Vector3): Vector3 return V3(w.X, if input.ground then input.ground(w) else at.Y, w.Z) end
		if not f.stand then f.stand = grounded(at:PointToWorldSpace(home(f))) f.pos = f.stand end
		-- left too far behind (it has just set off): this hoof comes up before its turn
		if moving and f.stand and not f.air and p < duty and not (gathers and not f.front) and (at:PointToObjectSpace(f.stand) - home(f)):Dot(way) < -duty * stride * 0.56 then f.p0 = p end
		if f.p0 and f.p and p < f.p - 0.5 then f.p0 = nil end -- a new round
		f.p = p
		if p >= duty and not f.air and not f.p0 then -- up now; if its time in the air is nearly over it waits for the next step
			if p > 0.8 then f.waits = true elseif not f.waits then f.p0 = p end
		elseif p < duty then f.waits = false end
		if (p < duty and not f.p0) or f.waits or st.beat == 0 then
			if f.air then f.stand, f.air = grounded(f.aim or land), false end
			f.pos, f.fold, f.early = f.stand, 0, 0
		else
			local p0 = f.p0 or duty
			local s = math.clamp((p - p0) / (1 - p0), 0, 1)
			if not f.air then f.air, f.from, f.aim = true, f.stand, nil end
			-- the landing place is guessed anew until just before it comes down, then it holds
			if s < 0.8 or not f.aim then
				local aim = grounded(land + at:VectorToWorldSpace(way) * (if moving then (1 - s) * (1 - p0) * stride else 0))
				f.aim = if f.aim and s > 0.05 then f.aim:Lerp(aim, 1 - math.exp(-22 * dt)) else aim
			end
			local rise = s * s * (1 - s) ^ 1.5 * 5.38 -- it leaves and meets the ground without a knock; 1 at its highest, a little past the middle
			f.pos = f.from:Lerp(f.aim, MM.smooth(s)) + V3(0, mix(g1.lift, g2.lift, u) * (if moving then 1 else 0.6) * rise, 0)
			f.fold, f.early = sin(pi * s) ^ 2, sin(pi * s ^ 0.8) ^ 2
		end
		-- how far ahead it is (1 ahead, -1 behind), and how much it carries: what hips and shoulders go by
		local q = if p < duty then p / duty * 0.5 else 0.5 + (p - duty) / (1 - duty) * 0.5
		f.ahead, f.load, f.twice = cos(2 * pi * q), cos(2 * pi * (p - duty / 2)), cos(4 * pi * (p - duty / 2))
	end
end

---------------------------------------------------------------------------
-- Small things it does when nothing is wrong. u runs 0 to 1; each starts and ends in the pose it stands in.
-- n1, n2, n3: neck, upper neck and head up or down; yaw, roll: of the head; low, pitch, turn: the body; wave: how hard it shakes itself; jaw, tail, ears; feet by name.
---------------------------------------------------------------------------
local function bell(u: number, a: number, b: number): number return MM.smooth(u / a) * (1 - MM.smooth((u - b) / (1 - b))) end
local ACTS: { [string]: { long: { number }, run: (Out, number, any) -> () } } = {
	shake = { long = { 1, 1.4 }, run = function(o, u) o.wave = u end }, -- from the head to the tail, and it dies away
	flank = { long = { 2.8, 4 }, run = function(o, u, st) -- it turns round and nibbles at its own side
		local w = bell(u, 0.28, 0.72)
		local q = st.kind.flank
		o.n1 += q[1] * w o.n2 += q[2] * w o.n3 += q[3] * w o.yaw += st.hand * 172 * w o.bend += st.hand * 15 * w
		local nib = w * w * math.max(0, sin(st.t * 21 * st.pace))
		o.n3 += 4 * nib o.jaw += 8 * nib
	end },
	stamp = { long = { 0.95, 1.2 }, run = function(o, u) -- a forefoot up, held, and down hard
		local lift = MM.smooth(u / 0.3) * (1 - MM.smooth((u - 0.62) / 0.13))
		o.FR += V3(0, 0.75 * lift, 0.12 * lift) o.low -= 0.05 * MM.swell(u, 0.7, 0.78, 0.8, 1) o.n1 += 3 * lift - 4 * MM.swell(u, 0.7, 0.78, 0.8, 1)
	end },
	scent = { long = { 2.2, 3.4 }, run = function(o, u, st) -- the nose up into the wind, in small draughts
		local w = bell(u, 0.25, 0.7)
		o.n1 += 13 * w o.n2 += 8 * w o.n3 += (10 + 3.5 * sin(st.t * 13)) * w o.yaw += 26 * sin(u * 5 + st.seed) * w
	end },
	stretch = { long = { 2.6, 3.4 }, run = function(o, u) -- chest down between long forelegs, rump high, and a yawn
		local w = bell(u, 0.34, 0.62)
		o.pitch -= 17 * w o.low -= 0.2 * w o.back += 0.42 * w o.FL += V3(0, 0, -0.62 * w) o.FR += V3(0, 0, -0.42 * w) o.n1 += 22 * w o.n3 += 8 * w o.jaw += 26 * MM.swell(u, 0.3, 0.48, 0.55, 0.75) o.tail += 34 * w o.ears += 40 * w
	end },
	rub = { long = { 1.6, 2.2 }, run = function(o, u, st) -- a hind hoof comes up and it shifts
		local w = bell(u, 0.3, 0.6)
		o[if st.hand > 0 then "HL" else "HR"] += V3(0, (0.34 + 0.06 * sin(st.t * 24)) * w, -0.5 * w) o.low -= 0.04 * w
	end },
	tower = { long = { 3.4, 4.8 }, run = function(o, u, st) -- it stands up, looks about, and draws the wind in
		local w = bell(u, 0.24, 0.78)
		o.up = w o.n3 += 9 * w + 3 * sin(st.t * 12) * w * w o.yaw += 62 * sin((u - 0.5) * 6.4) * w * w o.ears -= 14 * w
	end },
	rake = { long = { 2.2, 3.2 }, run = function(o, u, st) -- a forepaw hooks into the earth and drags it back, twice or three times, the nose close behind
		local w = bell(u, 0.15, 0.85)
		local q = (u * 3) % 1
		local out_, pull_ = MM.smooth(q / 0.35), MM.smooth((q - 0.42) / 0.38)
		local paw = if st.hand > 0 then "FL" else "FR"
		o[paw] += V3(0, 0.55 * sin(pi * math.clamp(q / 0.42, 0, 1)), -1.35 * out_ + 2 * pull_ - 0.65 * MM.smooth((q - 0.84) / 0.16)) * w
		o.back += (0.16 * out_ - 0.3 * pull_ + 0.14 * MM.smooth((q - 0.84) / 0.16)) * -w o.low -= 0.1 * w o.pitch -= 3 * w o.bend += st.hand * (5 * out_ - 8 * pull_) * w o.roll += st.hand * 7 * w o.yaw -= st.hand * 34 * w o.n1 += 7 * w
		st.digs = if w > 0.5 and q > 0.45 and q < 0.75 then 1 else 0
	end },
	shove = { long = { 1.5, 2.3 }, run = function(o, u, st) -- it drives its snout through the earth with all its weight, and throws it up
		local w, toss = MM.smooth(u / 0.25) * (1 - MM.smooth((u - 0.62) / 0.3)), MM.swell(u, 0.5, 0.66, 0.68, 0.95)
		local push = sin(st.t * 10) * w -- shoulders and hind legs shove, again and again
		o.back -= 0.5 * w + 0.17 * push - 0.3 * toss o.pitch -= (6 + 2.5 * push) * w - 3 * toss o.low -= 0.12 * w + 0.04 * push o.n1 -= (4 + 5 * push) * w o.bend += st.hand * 7 * push
		st.digs = if toss > 0.3 then 2 elseif push > 0.5 then 1 else 0 o.n3 += 34 * toss o.n2 += 13 * toss o.yaw += st.hand * (13 * toss - 6 * w) o.roll += st.hand * 9 * toss
		o.n3 += 3 * w * sin(st.t * 17)
	end },
}
local HABITS: { [string]: { free: { string }, feed: { string }?, every: { number } } } = {
	Deer = { free = { "flank", "shake", "scent", "rub", "flank" }, every = { 5, 13 } },
	Hare = { free = { "shake", "scent" }, every = { 4, 10 } },
	Boar = { free = { "shake", "scent", "rub" }, feed = { "shove", "shove", "shove", "shake" }, every = { 2.2, 7 } },
	Bear = { free = { "tower", "scent", "shake", "stretch", "tower" }, feed = { "rake", "rake", "shake" }, every = { 4, 10 } },
	Wolf = { free = { "shake", "scent", "stretch", "flank", "scent" }, every = { 5, 12 } },
}
local function acts(st: any, dt: number, mood: string?, free: boolean, o: Out)
	local habit = HABITS[st.who]
	if st.act then
		local act = ACTS[st.act]
		-- something is wrong: whatever it was doing ends, quickly but not at once
		st.hurry = (st.hurry or 1) + ((if free or st.act == "stamp" then 1 else 3.5) - (st.hurry or 1)) * (1 - math.exp(-9 * dt))
		st.acted += dt * st.hurry
		local u = st.acted / st.actLong
		if u >= 1 then st.act, st.actAt = nil, st.t + between(st, habit.every[1], habit.every[2]) else act.run(o, u, st) end
	elseif free and st.t > st.actAt then
		local list = if mood == "feed" or mood == nil and st.grazes then habit.feed else habit.free
		if list then
			st.act, st.acted, st.hand = list[1 + math.floor(dice(st) * #list) % #list], 0, if dice(st) > 0.5 then 1 else -1
			st.actLong = between(st, ACTS[st.act].long[1], ACTS[st.act].long[2])
		else st.actAt = st.t + 2 end
	end
end

-- breath, lids, ears, weight: each in its own time
local function small(st: any, dt: number, K: any, run: number, still: number, calm: number)
	local goal = run
	st.effort += (goal - st.effort) * (1 - math.exp(-dt / (if goal > st.effort then 1.5 else 7))) -- out of breath, and long after
	st.breath += dt * (1 - 0.85 * still) * mix(0.34, 2.1, st.effort) * st.pace / st.deep
	if st.breath >= 1 then st.breath, st.deep = st.breath % 1, between(st, 0.8, 1.25) end
	local b = st.breath
	local full = if b < 0.38 then MM.smooth(b / 0.38) else 1 - MM.smooth((b - 0.38) / 0.5)
	if st.t > st.blinkAt then st.blinked, st.blinkAt = st.t, st.t + (if dice(st) < 0.2 then 0.32 else between(st, 1.2, 6)) end
	for _, n in { "L", "R" } do
		local e = st.ears[n]
		if st.t > e.at then e.at, e.to = st.t + between(st, 0.5, 3.2), (dice(st) - 0.45) * 66 end
		if calm > 0.5 and not e.flick and dice(st) < dt * 0.3 then e.flick = st.t end
		if e.flick and st.t > e.flick + 0.3 then e.flick = nil end
	end
	if st.t > st.swayAt then -- its weight goes over to the other side, and a hind leg rests
		st.swayAt = st.t + between(st, 2.5, 8)
		st.sway = (if st.sway > 0 then -1 else 1) * between(st, 0.45, 1)
		st.lazy = if dice(st) < 0.6 then 1 else 0
	end
	return (full - 0.35) * st.deep * (1 + 0.6 * st.effort)
end

function M.update(st: State, dt: number, input: any): ({ [string]: CFrame }, CFrame)
	local rig, K = st.rig, st.kind
	local S = RIG.soft
	st.t += dt
	local dead = input.dead or 0
	if dead > 0 and not st.died then -- how it falls: to which side, what gives first, and how fast it was going
		st.died = { v = st.v or 0, side = input.fall or (if st.give > 0.5 then 1 else -1), front = math.clamp((st.v or 0) / K.runs[1], 0, 1) > 0.5 or st.give * 7 % 1 > 0.5 }
	end
	local v = S(rig, "v", if dead > 0 then 0 else input.speed, if input.speed > 1 then 9 else 7, dt)
	if v < 0.05 then v = 0 end
	local push = math.clamp((v - (st.v or v)) / math.max(dt, 1e-3), -70, 70)
	local pull = S(rig, "pull", push, 12, dt) -- how hard it speeds up or brakes
	local heave = RIG.swung(rig, "heave", push, 9.5, 0.36, dt) -- the same in the trunk: it rocks past, and back, before it stands
	st.v = v
	if dead == 0 and not st.launched and v < 2.5 and input.speed >= K.gaits[#K.gaits].from then
		st.launched, st.stays = 0, 0
		rig.springs.gait = { x = #K.gaits, v = 0 }
		for name, at_ in K.gaits[#K.gaits].off do st.off[name] = at_ end
		st.phase = ((st.off.HL or 0) + 0.01) % 1
	elseif st.launched and input.speed < 1 and v < 1 then st.launched = nil end
	if st.launched then st.launched += dt end
	local g1, g2, u = gaitOf(st, K, v, dt)
	-- it comes round with weight: the body follows the way the game turned it, the feet follow the body
	local yaw = math.atan2(-input.at.LookVector.X, -input.at.LookVector.Z)
	st.round = (st.round or yaw) + ((yaw - (st.yaw or yaw) + pi) % (2 * pi) - pi)
	st.yaw = yaw
	local facing = if dead > 0 and st.faced then st.faced else S(rig, "round", st.round, if v > 2 then 11 else 7, dt)
	local spun = if st.faced then (facing - st.faced) / math.max(dt, 1e-3) else 0
	st.faced = facing
	local home = CF(input.at.Position) * ANG(0, yaw, 0)
	local at: CFrame = CF(input.at.Position) * ANG(0, facing, 0)
	local turn = S(rig, "turn", math.clamp(spun, -4, 4), 8, dt)
	if input.way then st.way = at:VectorToObjectSpace(input.at:VectorToWorldSpace(input.way)) end
	local ahead = math.clamp(st.round - facing, -1, 1) -- where it is turning to: the head is there first
	-- to feed it sets one front hoof before the other; whatever it hears, it stays standing so
	local mood, since = input.mood, input.since or 0
	if st.t > (st.grazeAt or 0) then -- alone it eats, looks up with its mouth full, and eats on
		st.grazes = not st.grazes
		st.grazeAt = st.t + (if st.grazes then between(st, 4, 9) else between(st, 2.6, 6))
		if not st.grazes then st.chews = st.t + between(st, 1.8, 4) end
	end
	if v > 0.6 then st.wide = false elseif mood == "feed" then st.wide = true elseif mood == nil and dead == 0 then st.wide = st.grazes end
	if input.blow and input.blow < (st.blew or 0) or input.blow and not st.blew then st.hand = if MM.chance(math.floor(st.t * 3) + st.seed) > 0.5 then 1 else -1 end -- to which side it strikes
	st.blew = input.blow
	if dead == 0 then st.struck = input.blow end
	local struck = if dead > 0 then (if st.struck then st.struck + dead else nil) else input.blow -- killed in the middle of a blow, the blow runs out of it while it falls
	local alive = 1 - MM.between(dead, 0, 0.34)
	steps(st, dt, input, at, g1, g2, u, v)

	local going = S(rig, "going", math.clamp(v / 3, 0, 1), 13, dt)
	local run = MM.smooth((v - K.runs[1] - 1) / K.runs[2])
	-- feeding: head down; now and then a look up, without fear. Alarm: the ears first, then the head, past its place and back; then nothing moves
	local alarm = mood == "rise" or mood == "listen"
	local gaze = if input.angry or input.warn then 0 elseif mood == nil and v < 1 then (if st.grazes then 1 else 0) elseif mood == "feed" then 1 else 0
	if mood == "feed" and since > 0.35 and since < 0.75 and st.was then gaze = 0.35 end -- a feint: half down, a last look, then it eats
	if mood == "listen" then st.was = true elseif mood == nil then st.was = false end
	local down = S(rig, "down", if alarm and since < 0.07 then (st.lowered or 0) elseif dead > 0 or alarm then 0 else gaze * (1 - going * 0.5) * (1 - run), if alarm then 11 else 3.6, dt)
	if not alarm then st.lowered = down end -- the head goes first, the root of the neck a moment later
	local nods = S(rig, "nods", if dead > 0 or alarm then 0 else gaze * (1 - going * 0.5) * (1 - run), if alarm then 15 else 3.3, dt) -- the same in the head: it is up first, and down last
	local high = RIG.swung(rig, "high", if alarm and since > 0.07 then 1 else 0, if alarm then 12 else 4, if alarm then 0.6 else 1, dt)
	local stretch = S(rig, "stretch", high, 9, dt) -- the root of the neck comes after
	local ears = S(rig, "ears", if alarm then 1 else 0, if alarm then 30 else 5, dt)
	local still = S(rig, "still", if mood == "listen" then 1 else 0, 8, dt) -- holds its breath
	local calm = 1 - math.max(still, run)

	-- it fights: low, ears back. Its blow, in this order: drawn back (wind), the hind legs push it off and the body flies (fly), the front feet land (fore),
	-- it strikes at `hit`, the hind feet follow (after), the head pulls back (tug), and it steps back to its place (late: 1 to 0)
	st.scraped, st.stomps, st.digs = false, false, 0 -- digs: how much earth its snout throws now (0, 1, 2)
	local warn = math.clamp(RIG.swung(rig, "warn", if K.angry and input.warn and dead == 0 then 1 else 0, 11, 1, dt), 0, 1)
	st.warns = if input.warn then (st.warns or 0) + dt elseif warn > 0.01 then st.warns else nil
	local wrath = math.max(math.clamp(RIG.swung(rig, "wrath", if K.angry and input.angry and dead == 0 then 1 else 0, 10, 1, dt), 0, 1) * (1 - run * 0.6), warn)
	local wind, fly, fore, after, tug, late, air, land = 0, 0, 0, 0, 0, 0, 0, 0
	local blow = K.blow
	if blow and struck and alive > 0 then
		local b, hit, over = struck, input.hit or 0.5, input.over or 1
		local let = hit - math.min(0.26, hit * 0.55) -- the spring itself is short, whatever the wind-up
		wind = MM.smooth(b / (let * 0.72)) * (1 - MM.between(b, let, hit - 0.03))
		fly, fore, after = MM.between(b, let, hit + 0.04), MM.between(b, let + 0.02, hit + 0.09), MM.between(b, let + 0.07, hit + 0.17)
		tug = MM.swell(b, hit + 0.05, hit + 0.15, hit + 0.24, hit + 0.42)
		late = 1 - MM.between(b, hit + 0.27, over + 0.3)
		air, land = sin(pi * MM.between(b, let, hit + 0.1)), MM.swell(b, hit - 0.03, hit + 0.05, hit + 0.14, hit + 0.36)
		wind, fly, fore, after, tug, air, land = wind * alive, fly * alive, fore * alive, after * alive, tug * alive, air * alive, land * alive
		down, calm = down * (1 - wind), 0
	end
	local thrust = fly * late
	local sweep, home_, rocks, follow, trails = 0, 0, 0, 0, 0 -- the paw that strikes: across (sweep), and back to the ground; its weight that keeps rocking back; its shoulder carried past you, and the head that comes round last
	if blow and blow.rears and struck and alive > 0 then
		local hit = input.hit or 0.5
		sweep, home_ = MM.between(struck, hit - 0.27, hit + 0.08), MM.between(struck, hit + 0.24, hit + 0.56)
		rocks = wind * MM.smooth(struck / math.max(hit - 0.2, 0.1))
		follow = MM.swell(struck, hit - 0.1, hit + 0.14, hit + 0.26, hit + 0.72) * alive
		trails = MM.swell(struck, hit + 0.02, hit + 0.26, hit + 0.32, hit + 0.85) * alive
	end
	local raw = wrath
	wrath = math.max(wrath, wind, thrust)
	local A: any = K.angry

	local free = v < 0.6 and not alarm and raw < 0.1 and wind == 0 and thrust == 0 and dead == 0 and not input.warn
	local o: Out = { n1 = 0, n2 = 0, n3 = 0, yaw = 0, roll = 0, low = 0, pitch = 0, back = 0, bend = 0, wave = 0, jaw = 0, tail = 0, ears = 0, up = 0, FL = V3(), FR = V3(), HL = V3(), HR = V3() }
	if mood == "listen" and K.stamps and since > 0.7 and not st.stamped and not st.act then st.act, st.acted, st.actLong, st.stamped = "stamp", 0, between(st, 0.95, 1.2), true end
	if not alarm then st.stamped = false end
	if not free then st.actAt = math.max(st.actAt, st.t + between(st, 1.6, 3)) end -- it stands a while before it does anything else
	acts(st, dt, mood, free, o)
	if not free then st.digs = 0 end -- something is wrong: no more earth from its snout
	if K.hop and v < 1 and dead == 0 then o.n3 += 0.7 * sin(st.t * 31) * math.clamp(sin(st.t * 2.3 + st.seed) * 2 + 1, 0.25, 1) end -- its nose is never at rest
	if dead > 0 then o.yaw, o.roll, o.bend = o.yaw * alive, o.roll * alive, o.bend * alive end
	-- it stands up: the trunk comes up over the hind feet, the forepaws hang
	local up = if K.tall then math.max(RIG.swung(rig, "tower", if v > 1.5 or dead > 0 then 0 else math.max(o.up, if input.warn then 1 else 0), if input.warn then 6 else 10.5, 1, dt), (if blow.rears then blow.rears * wind else 0), 0) else 0
	local belly_, rocking = 0, 0
	if K.tall then
		-- it roars: jaw wide, the head swings from side to side, the belly comes forward, it sways on its hind feet and takes a step to keep its balance
		st.roars = if input.warn then (st.roars or 0) + dt elseif up > 0.02 then st.roars else nil
		if st.roars and warn > 0 then
			o.jaw += 32 * warn o.n3 += (9 + 2.5 * sin(st.t * 27)) * warn o.yaw += 34 * sin(st.roars * 6.2 - 0.6) * warn o.roll += 9 * sin(st.roars * 6.2 + 0.4) * warn
		end
		if st.roars then
			belly_, rocking = math.min(up, 1), 5.5 * sin(st.roars * 4.4) * up
			local u = MM.between(st.roars, 0.42, 0.78)
			o.HL += V3(-0.34 * u * up, 0.5 * sin(pi * u) + (if input.warn then 0 else 0.5 * sin(pi * math.clamp(up, 0, 1))), -0.3 * u * up)
		end
		-- and drops: the forepaws hit the ground, the shoulders sink, the earth flies
		if up > 0.5 and st.roars then st.falls = true elseif st.falls and up < 0.25 then st.falls, st.stomp = nil, st.t st.scraped, st.stomps = true, true end
		local since_ = st.t - (st.stomp or -9)
		if since_ < 0.7 then
			local w = MM.swell(since_, 0, 0.1, 0.12, 0.6)
			o.low -= 0.5 * w o.pitch -= 6 * w o.n1 -= 9 * MM.swell(since_, 0.03, 0.15, 0.17, 0.65)
		end
		-- the blow: chest turned away, eyes on you; then the shoulder goes past you and the head follows
		o.yaw += st.hand * (-24 * rocks + 26 * follow - 22 * trails)
		o.low -= 0.22 * follow
	end
	local full = small(st, dt, K, run, still, calm)
	if dead > 0 then full *= 1 - MM.between(dead, 0.4, 1.6) end
	if A and raw > 0 then -- angry it is never still: it weaves, slowly, with its weight on its toes
		local w = raw * (1 - wind) * (1 - thrust)
		o.back += (0.045 * sin(st.t * 1.9) + 0.03 * sin(st.t * 3.1 + st.seed)) * w
		o.yaw += 3.5 * sin(st.t * 1.3 + st.seed) * w o.n1 += 1.6 * sin(st.t * 2.3) * w
	end
	local function shake(late_: number): number -- it begins at the head, runs down the back and dies away
		if o.wave <= 0 then return 0 end
		local u_ = o.wave - late_ * 0.9
		return if u_ <= 0 or u_ >= 0.8 then 0 else sin((st.t - late_) * 30) * bell(u_ / 0.8, 0.22, 0.5) * (1 - MM.between(dead, 0, 0.2)) * (1 - raw)
	end

	-- it sets off: down into the hind legs, and out of them
	local sprung = st.launched or 9
	local leap, flies = MM.swell(sprung, 0, 0.11, 0.13, 0.25), MM.swell(sprung, 0.13, 0.28, 0.33, 0.62)
	-- while it gathers the body stays where it is, then it catches up with the place the game gave it
	if sprung < 0.13 then st.stays = math.min((st.stays or 0) + input.speed * dt, 0.8 * K.length) end
	local behind = if sprung < 0.6 then (st.stays or 0) * (1 - MM.between(sprung, 0.12, 0.58)) else 0

	-- hips and shoulders, each from its own two feet: how high, which side carries, which side is ahead
	local F, L = st.feet, K.length
	local phase = st.phase * 2 * pi
	local bounce, vault, back = mix(g1.bounce, g2.bounce, u), mix(g1.vault, g2.vault, u), mix(g1.back, g2.back, u)
	local bound = S(rig, "bound", if st.gaitTo == #K.gaits or K.hop then going else 0, 6, dt)
	local step = if v > 0 then going else math.min(st.beat, 1) * 0.45
	step = S(rig, "step", step, 9, dt)
	local function girdle(l: any, r: any): (number, number, number, number)
		return (-(l.load + r.load) * 0.5 * bounce * 0.48 * bound + (l.twice + r.twice) * 0.5 * vault) * step, -- up
			(l.load - r.load) * 0.5 * step, (r.ahead - l.ahead) * 0.5 * step, (l.ahead + r.ahead) * 0.5 * step -- carries left, right side ahead, both ahead
	end
	local strides = 0.4 + 0.6 * math.clamp(2 - st.gait, 0, 1) -- hips and shoulders swing widest in a walk
	local upH, leftH, twistH, reachH = girdle(F.HL, F.HR)
	local upF, leftF, twistF, reachF = girdle(F.FL, F.FR)
	local flex = S(rig, "flex", (reachF - reachH) * 0.5 * back * bound, 30, dt) - 15 * leap + 15 * flies + (if blow then blow.arch * (1.3 * air - wind) else 0) -- long when the forelegs reach out and the hind legs push, round when they gather
	local hover = (sin(phase - 1.5) + (K.float or 0.35)) * bounce * 0.48 * bound * going
	local lean = S(rig, "lean", if free then st.sway else 0, 2.6, dt)
	local lazy = S(rig, "lazy", if free and not st.act then st.lazy * math.abs(st.sway) else 0, 3, dt) -- the hind leg that rests
	local low = (upH + upF) * 0.5 + hover - K.sink * down * (1 - going) + o.low - 0.07 * math.abs(lean) - K.crouch * leap + K.spring * flies + 0.02 * full
	local tilt = math.deg((upF - upH) / L) + RIG.bounded(heave * 0.2, 11) * (1 - 0.5 * bound) + 9 * leap + 7 * flies * (1 - math.clamp((sprung - 0.2) / 0.25, 0, 2)) + o.pitch
	tilt += sin(phase - 0.35) * mix(g1.pitch, g2.pitch, u) * bound * going
	if A then
		low -= A.sink * wrath * (1 - thrust) + blow.sink * wind - blow.rise * air + 0.1 * land
		tilt += blow.pitch * wind + blow.rear * air + blow.land * land
	end
	local coil = if alarm then 0.1 * high else 0
	local hurt = if input.hurt and input.hurt < 0.9 then alive else 0
	local function flinch(late_: number): number return if hurt > 0 then MM.pulse(input.hurt - late_, 0.19, 0.5) * hurt else 0 end -- it goes through the body, the head comes last
	low -= 0.35 * flinch(0)
	local front, hind = (F.FL.pos.Y + F.FR.pos.Y) / 2 - at.Y, (F.HL.pos.Y + F.HR.pos.Y) / 2 - at.Y
	if run > 0 then front, hind = front * (1 - run), hind * (1 - run) end
	local slope = S(rig, "slope", math.atan2(front - hind, 2.4) * (if going > 0 then 0.6 else 1), 5, dt)
	local sink = S(rig, "sink", math.clamp((front + hind) / 2, -0.8, 0.8) * (if going > 0 then 0.5 else 1), 5, dt)

	-- its death, in parts: the forelegs give and the shoulder lands, ribs and hips follow, the head drops last; running, it ploughs on
	local roll, ahead_, rest, side, kneel, slide, over, drop = 0, 0, 0, 1, 0, 0, 0, 0
	local fall = MM.between(dead, 0.05, 0.5)
	if dead > 0 then
		local d = st.died
		local fast = math.clamp(d.v / (K.runs[1] * 1.6), 0, 1)
		side = d.side
		local from = 0.24 + 0.1 * fast
		kneel = MM.swell(dead, 0, 0.3, from + 0.12, from + 0.62) * (if d.front then 1 else -0.7)
		local first, second = MM.between(dead, from, from + 0.5), MM.between(dead, from + 0.25, from + 0.82)
		if not d.front then first, second = second, first end
		roll = second - 0.05 * MM.swell(dead, from + 0.72, from + 0.84, from + 0.86, from + 1.1)
		ahead_ = first - second -- how far the shoulder is down before the hips
		rest = MM.between(dead, 0.5, 1.4)
		drop = MM.between(dead, from + 0.56, from + 0.92) - 0.16 * MM.swell(dead, from + 0.9, from + 1.02, from + 1.03, from + 1.24) -- it bounces once, softly
		slide = math.min(d.v * 0.11, 1.7) * (1 - math.exp(-dead * 5)) ^ 2
		over = 26 * fast * MM.between(dead, 0.1, 0.9) * side
	end
	local bank = S(rig, "bank", math.clamp(turn * v * 0.55, -17, 17), 7, dt)
	local lift = home:ToObjectSpace(at) * CF(0, sink * (1 - roll) + coil, behind - slide) * ANG(0, rad(over), rad(bank) * (1 - roll))
	local reach = if A then blow.back * wind - blow.ahead * thrust + warn * (0.2 + 0.13 * sin(st.t * 6)) else 0
	reach += RIG.bounded(heave * 0.012, 0.42) + o.back + 0.16 * leap
	local body = CF(0, low - fall * K.drop * (1 - roll), reach) * ANG(slope + rad(tilt) - rad(17) * kneel, 0, 0)
	if up > 0 then
		local hip, T = rig.parts.Hips.pivot, K.tall
		body = CF(0, 0, 1.8) * ANG(0, 0, rad(rocking)) * CF(0, 0, -1.8) * CF(hip + V3(0, -T.sink * up, T.back * up - 0.3 * belly_ + 0.42 * rocks)) * ANG(rad(T.pitch * up + 7 * belly_ + 7 * rocks), 0, 0) * CF(-hip) * body
	end
	if roll > 0 then body = CF(0, mix(0, K.flat, roll), 0) * ANG(0, 0, rad(LIES) * roll * side) * CF(0, -rig.parts.Chest.pivot.Y * roll * 0.94, 0) * body end

	-- the back: hips and shoulders are turned by their own feet, what lies between passes it on
	local twist, sag = S(rig, "twistH", twistH * K.swing * strides, 26, dt), S(rig, "sagH", leftH * K.swing * 0.9 * strides, 26, dt)
	local twist2, sag2 = S(rig, "twistF", twistF * K.swing * 0.7 * strides, 22, dt), S(rig, "sagF", leftF * K.swing * 0.75 * strides, 22, dt)
	local curl = S(rig, "curl", turn * 7 + math.deg(ahead) * 0.1 + o.bend, 8, dt) -- + : its head end to its left
	RIG.place(rig, "Hips", CF()) -- seats its pivot; then it is carried by the body
	local hips = body * CF(lean * 0.11 * K.length / 2.4, 0, 0) * CF(rig.parts.Hips.pivot) * ANG(rad(-flex * 0.55), rad(-curl * 0.5 + twist), rad(lean * 2.5 + lazy * lean * 3.5 - sag + shake(0.16) * 9))
	rig.world.Hips, rig.pose.Hips = hips, CF(rig.parts.Hips.pivot):Inverse() * hips
	local bow = -K.bow * down * (1 - going)
	local dYaw, dRoll = twist2 - twist + st.hand * (28 * rocks - 38 * follow), sag - sag2 + ahead_ * LIES * 0.8 * side
	local function vertebra(name: string, share: number, wave: number, bend: number)
		RIG.place(rig, name, ANG(rad(flex * 1.05 * share * 1.5 + bow * bend - full * 0.5 * share), rad(curl * share * 1.5 + dYaw * share), rad(dRoll * share - lean * 2.5 * share - lazy * lean * 3 * share + shake(wave) * 9)))
	end
	if rig.parts.Loin then
		vertebra("Loin", 0.3, 0.13, 0.15) vertebra("Spine", 0.35, 0.1, 0.35) vertebra("Chest", 0.35, 0.07, 0.5)
	else vertebra("Spine", 0.5, 0.11, 0.4) vertebra("Chest", 0.5, 0.07, 0.6) end
	local belly = (RIG.swung(rig, "belly", upH + upF, 13, 0.3, dt) - upH - upF) * 0.35 -- it hangs: it comes after the steps
	if st.t > (st.shiverNext or 0) then st.shivers, st.shiverAt, st.shiverNext = (if dice(st) > 0.5 then 1 else -1), st.t, st.t + between(st, 1.6, 6) end
	for n, s in { L = -1, R = 1 } do -- the flanks swell, and sink in
		local shiver = if st.shivers == s and st.t < st.shiverAt + 0.55 then sin((st.t - st.shiverAt) * 50) * sin((st.t - st.shiverAt) / 0.55 * pi) * 0.06 * calm else 0 -- a fly
		RIG.place(rig, "Flank" .. n, CF(s * (0.12 * full + shiver + 0.1 * rest) * K.length / 2.4, belly - 0.03 * full, shiver * 0.5))
	end

	-- neck and head. What it looks at is in the head first, then goes down the neck
	local wide, rise = 0, 0
	if input.look and (alarm or (input.angry and v < 15)) then
		local l = at:PointToObjectSpace(input.at * input.look)
		wide = math.clamp(math.deg(math.atan2(-l.X, -l.Z)), -105, 105)
		rise = math.clamp(math.deg(math.atan2(l.Y - K.eye, math.max(V3(l.X, 0, l.Z).Magnitude, 4))), -18, 12)
	elseif dead == 0 then
		if st.t > st.glanceAt then
			st.glanceAt = st.t + between(st, 0.9, 3.8)
			st.glance, st.glanceUp = (dice(st) - 0.5) * (if st.grazes then 40 else 110), (dice(st) - 0.4) * 14
		end
		wide, rise = st.glance * (1 - going * 0.65) * (1 - run) * (1 - down * 0.6), st.glanceUp * (1 - down)
	end
	wide = math.clamp(wide + math.deg(ahead) * 0.8 + turn * 9 * going, -115, 115) + o.yaw
	local quick = if alarm then 15 else 6.5
	local f3 = S(rig, "face3", wide * 0.37, quick, dt)
	local f2 = S(rig, "face2", wide * 0.27, quick * 0.72, dt)
	local f1 = S(rig, "face1", wide * 0.2, quick * 0.56, dt)
	local f0 = S(rig, "face0", wide * 0.16, quick * 0.46, dt)
	local nose = S(rig, "nose", rise * (if alarm then 1 else 1 - wrath), if alarm then 10 else 5, dt)
	-- it eats: short pulls at the grass, in bursts, and the head wanders from tuft to tuft
	local eats = down * (1 - going) * (1 - ears) * (if K.meat then 0.25 else 1)
	if st.t > (st.tuftAt or 0) then st.tuftAt, st.tuft, st.tuftZ, st.bites = st.t + between(st, 0.7, 2.1), (dice(st) - 0.5) * 40, dice(st) * 2 - 1, if dice(st) > 0.25 then 1 else 0 end
	local tears = S(rig, "tears", st.bites, 6, dt) * sin(st.t * 14 * st.pace) * eats
	local sway = S(rig, "tuft", st.tuft * eats, 3.2, dt)
	local gw, gr = going * (1 - run), run
	local function neck(i: number): number
		local a = K.graze[i] * (if i == 3 then nods else down) + K.high[i] * (if i == 1 then stretch else high) + (K.walk[i] * gw + K.run[i] * gr) * (1 - down) * (1 - math.min(high, 1))
		if A then a = a * (1 - wrath) + A.neck[i] * wrath * (1 - math.max(wind, thrust)) + blow.neck[i] * wind + blow.strike[i] * thrust + blow.pull[i] * tug end
		return a * (1 - rest) + (if i == 3 then -12 else -16) * rest
	end
	local hook = if blow then blow.roll * thrust * st.hand else 0
	local wring = if blow then blow.twist * land * st.hand else 0 -- the boar's head rips up and aside out of the shoulder
	-- the head rides steady over the steps: the neck gives what the shoulders do back, a moment late
	local sway1 = S(rig, "steady", tilt + flex * 0.5 + (if K.tall then K.tall.pitch * S(rig, "level", up, 14, dt) else 0), 24, dt) * (1 - rest)
	local dip = S(rig, "dip", upF, 20, dt)
	local nod = (F.FL.twice + F.FR.twice) * 0.5 * K.nod * step * (1 - bound) + reachF * 5 * bound * step
	local flop = if dead > 0 then RIG.swung(rig, "flop", -30 * MM.swell(dead, 0.1, 0.35, 0.4, 0.8), 9, 0.35, dt) else 0 -- the head comes down last
	local n1 = neck(1) + o.n1
	local nape = rig.parts.Nape and 0.42 or 0
	local world = rig.world
	RIG.place(rig, "Neck", ANG(rad(n1 * (1 - nape) + nod - sway1 * 0.42 - dip * 18 + tears * 1.2 - 6 * leap + flop * 0.5 - 10 * flinch(0.05)), rad(f0 + sway * 0.3 + wring * 0.5 - twist2 * 0.5), rad(-7 * rest * side + hook * 0.3 + sag2 * 0.5 + shake(0.05) * 10)))
	if nape > 0 then RIG.place(rig, "Nape", ANG(rad(n1 * nape - sway1 * 0.2 + tears * 0.6 + flop * 0.3), rad(f1 * (if nape > 0 then 1 else 0) + sway * 0.25 + wring * 0.2 - twist2 * 0.3), rad(hook * 0.2 + shake(0.035) * 11))) end
	local longer = K.reach * down * (1 - going)
	RIG.place(rig, "Neck2", CF(st.along1 * longer) * ANG(rad(neck(2) + o.n2 - nod * 0.5 - sway1 * 0.15 + tears * 0.8 + flop * 0.3), rad((if nape > 0 then f2 else f1 + f2) + sway * 0.2 + wring * 0.3), rad(hook * 0.2 + shake(0.02) * 11)))
	RIG.place(rig, "Head", CF(st.along2 * longer) * ANG(rad(neck(3) + o.n3 - nod * 0.5 - sway1 * 0.2 + nose + tears * 1.6 + 14 * flinch(0.11)), rad(f3 + sway * 0.25 + wring * 0.4), rad(f3 * 0.16 + o.roll - 5 * rest * side + hook * 0.6 + shake(0) * 22)))
	if wrath > 0 and alive > 0 then -- it keeps its eyes level on you, however its neck is bent
		RIG.place(rig, "Head", rig.pose.Head * ANG(0, 0, -math.asin(math.clamp(world.Head.RightVector.Y, -1, 1)) * 0.75 * wrath * (1 - thrust) * alive))
	end
	if down > 0.02 and K.muzzle and alive > 0 then -- what it eats is on the ground: the neck gives until the mouth is there
		local mouth = world.Head * K.muzzle
		local want = (input.ground and dt < 0.05 and input.ground((at * lift * mouth)) - at.Y or 0) + K.bite + (if K.root and st.act == "shove" then -0.06 else 0) - o.n3 * 0.004
		local root = world.Neck.Position
		local arm = math.max((mouth - root).Magnitude * 0.8, 0.8)
		local lower = S(rig, "mouth", math.clamp(math.deg((want - (lift * mouth).Y) / arm), -30, 30), 12, dt) * MM.smooth(down * 1.6 - 0.6) * alive
		for _, name in { "Neck", "Nape", "Neck2", "Head" } do if rig.parts[name] then RIG.place(rig, name, rig.pose[name] * (if name == "Neck" then ANG(rad(lower), 0, 0) elseif name == "Head" then ANG(rad(-lower * 0.6), 0, 0) else CF())) end end
	end
	local low_ = if dead > 0 and K.muzzle then 0.18 - math.min((lift * world.Head * K.muzzle).Y, (lift * world.Head).Position.Y - 0.35) else 0
	if low_ > 0 then -- the ground holds its chin up while the shoulder goes down
		for _, share in { 0.75, 1 } do
			local bone = world.Neck
			local way_ = (lift * world.Head * K.muzzle) - (lift * bone).Position
			low_ = 0.18 - math.min((lift * world.Head * K.muzzle).Y, (lift * world.Head).Position.Y - 0.35)
			local own = (lift * bone).Rotation
			RIG.place(rig, "Neck", rig.pose.Neck * (own:Inverse() * MM.align(way_.Unit, (way_ + V3(0, math.max(low_, 0) * share * 1.1, 0)).Unit) * own))
			for _, after_ in { "Nape", "Neck2", "Head" } do if rig.parts[after_] then RIG.place(rig, after_, rig.pose[after_]) end end
		end
	end
	if drop > 0 then -- the head comes down to the ground, by its own weight
		for _, step_ in { { "Neck", 0.6 }, { "Neck2", 1 } } do
			local name: any, share: any = step_[1], step_[2]
			local bone = world[name]
			local way_ = (lift * world.Head * (K.muzzle * 0.4)) - (lift * bone).Position
			local y = K.skull - (lift * bone).Position.Y
			local flat = V3(way_.X, 0, way_.Z)
			local to = flat.Unit * math.sqrt(math.max(way_.Magnitude ^ 2 - y * y, 0.01)) + V3(0, y, 0)
			local turn_ = CF():Lerp(MM.align(way_.Unit, to.Unit), drop * share)
			local own = (lift * bone).Rotation
			RIG.place(rig, name, rig.pose[name] * (own:Inverse() * turn_ * own))
			for _, after_ in { "Nape", "Neck2", "Head" } do if rig.parts[after_] and not (name == "Neck2" and after_ ~= "Head") then RIG.place(rig, after_, rig.pose[after_]) end end
		end
	end
	for n, s in { L = -1, R = 1 } do
		local lid = (st.t - st.blinked) / 0.17
		local shut = if dead > 0 then MM.between(dead, 0.9, 2.2) * 0.6 elseif lid < 1 then sin(pi * lid) ^ 0.6 else 0
		RIG.place(rig, "Lid" .. n, CF(s * 0.12 * shut, 0, 0))
	end
	local chewing = if st.chews and st.t < st.chews and v < 1 and not alarm and not K.meat then 1 else 0
	local chew = S(rig, "chew", chewing, 5, dt) * (1 - down)
	local pant = if K.meat then math.max(0, st.effort - 0.15) * (1 - run) * (0.6 + 0.4 * full) else 0
	RIG.place(rig, "Jaw", ANG(rad(-(chew * (3.5 + 3.5 * sin(st.t * 10.5 * st.pace)) + math.abs(tears) * 9 + run * 5 + 6 * rest + o.jaw + 16 * pant + (if A then A.jaw * wrath * (1 - thrust) + blow.jaw[1] * math.max(wind * 0.7, air * (1 - MM.between(fly, 0.72, 0.95))) + blow.jaw[2] * thrust else 0))), rad(chew * 4 * cos(st.t * 10.5 * st.pace)), 0))
	for n, s in { L = 1, R = -1 } do
		-- at ease each ear listens where it likes; in alarm both point at what it heard; running they lie back; they hang a little behind the head
		local e = st.ears[n]
		local a = S(rig, "ear" .. n, e.to * (1 - ears) * (1 - run), 13, dt)
		local flick = if e.flick then sin(math.clamp((st.t - e.flick) / 0.3, 0, 1) * 2 * pi) * sin(math.clamp((st.t - e.flick) / 0.3, 0, 1) * pi) * 56 * calm else 0
		local flap = RIG.swung(rig, "flap" .. n, -nod * 1.4 - flex * 0.5 + shake(-0.03) * 62 * s, 24, 0.4, dt)
		RIG.place(rig, "Ear" .. n, ANG(rad((if K.ears then K.ears[1] * (1 - ears) * (1 - run) + K.ears[2] * run + 62 * rest else 38 * run + 16 * ears) + (if A then A.ears * wrath else 0) + flap + o.ears), rad(s * (-34 * ears + a + flick + 46 * run) * (if K.ears then K.ears[3] else 1)), rad(s * (-14 * ears + 22 * run + (if K.ears then -4 else 20) * rest + 9 * eats))))
	end
	-- the tail comes after the hips
	local flag = S(rig, "flag", if run > 0.3 or (alarm and since > 0.3) then 1 else 0, 9, dt)
	if st.t > st.wagAt then st.wagAt, st.wagged = st.t + between(st, 0.8, 4.5), st.t end
	local wagging = if st.wagged and st.t < st.wagged + 0.6 then sin((st.t - st.wagged) / 0.6 * pi) * sin((st.t - st.wagged) * 23) * 30 * calm * (1 - going) else 0
	local trail = RIG.swung(rig, "trail", K.flag * flag * (1 - rest) - tilt * 1.2 + flex * 0.9 + o.tail * -1 - leap * 14, 10, 0.55, dt)
	local swing = RIG.swung(rig, "swing", -twist * 3.6 - turn * 7 - lean * 3 + shake(0.2) * 30, 6.5, 0.42, dt)
	if not rig.parts.Tail2 then RIG.place(rig, "Tail", ANG(rad(trail + K.lies * rest), rad(wagging + swing), 0))
	else
		RIG.place(rig, "Tail", ANG(rad(trail - 14 * wrath + K.lies * rest), rad(wagging * 0.5 + swing), 0))
		local tip = RIG.swung(rig, "tip", swing * 1.3 + wagging * 0.4, 7, 0.42, dt) -- the end comes after
		RIG.place(rig, "Tail2", ANG(rad(RIG.swung(rig, "tipUp", trail * 0.35 + flex * 0.8, 8, 0.45, dt) - 12 * rest), rad(tip), 0))
	end

	if K.bristle then -- only the tips of these locks hang on their own bones: pulled ahead and up, the hair stands
		local up = S(rig, "bristle", if dead > 0 then 0 else math.max(wrath, wind, thrust, high * 0.55), 9, dt)
		for _, n in { "BristleS", "BristleC", "BristleN" } do if rig.parts[n] then RIG.place(rig, n, CF(0.16 * shake(0.1), K.bristle[2] * up, -K.bristle[1] * up)) end end
	end

	-- legs: each hoof at its place, the joints between as they must
	local inv = (home * lift):Inverse()
	local idle = if lean > 0 then "HR" else "HL" -- the side it does not stand on
	for _, name in ORDER do
		local f = st.feet[name]
		local top, mid, can, hoof = f.chain[1], f.chain[2], f.chain[3], f.chain[4]
		local foot = inv * (f.pos + V3(0, f.up, 0))
		foot += o[name]
		local loose = if name == idle then lazy * math.min(1, math.abs(lean) * 2) else 0
		if loose > 0 then foot += V3(0, 0.07 + 0.5 * loose * math.max(0, 0.9 - loose), -0.3)  * loose * (K.length / 2.4) end
		if warn > 0.01 and name == "FR" and not K.tall then -- scrapes the ground: forward in the air, back through the earth
			local q = ((st.warns or 0) * 2.6) % 1
			st.scraped = q >= 0.45 and (st.q or 0) < 0.45 -- now the earth flies
			st.q = q
			foot += V3(0, 0.3 * math.max(0, sin(q / 0.45 * pi)) * (if q < 0.45 then 1 else 0), if q < 0.45 then mix(0.42, -0.5, MM.smooth(q / 0.45)) else mix(-0.5, 0.42, (q - 0.45) / 0.55)) * warn
		end
		if thrust > 0 or after > 0 then
			local u = if f.front then fore else after
			local again = sin(pi * math.clamp((if f.front then 1 - late else 1 - late - 0.25) * 1.5, 0, 1)) * (if u >= 1 then 1 else 0) -- the steps back
			foot += V3(0, blow.step * sin(pi * u) + 0.16 * again, -blow.ahead * u * late - blow.reach * sin(pi * u) * (if f.front then 1 else 0.35))
			if blow.trail and not f.front then foot += V3(0, 0.45, 1) * (blow.trail * air) end -- they push to the last and stretch out behind it
		end
		local seat = f.seat or rig.offsets[top]
		f.seat = seat
		local held = rig.world[rig.parts[top].parent]
		local root = held * seat
		local limb = (rig.parts[mid].pivot - rig.parts[top].pivot).Magnitude + (rig.parts[can].pivot - rig.parts[mid].pivot).Magnitude
		local hangs = 0
		if f.front and up > 0.001 then -- off the ground the forepaws hang before its chest; the one that strikes is drawn back beside its head and comes across
			local s = if name == "FL" then -1 else 1
			local strikes = wind > 0 or sweep > 0
			hangs = MM.smooth(up / 0.4)
			local hung = root + V3(-0.12 * s, -limb * 0.62, -limb * (0.5 + 0.05 * sin(st.t * 1.7 + s)))
			if st.roars then hung = hung:Lerp(root + V3(s * limb * (0.48 + 0.06 * sin(st.t * 4.4 + s)), -limb * 0.74, -limb * (0.24 + 0.07 * sin(st.t * 4.4 + 2 * s))), MM.smooth(up)) end -- wide, heavy, claws out
			if strikes and s == -st.hand then -- up in a bow round its shoulder
				local m = wind
				hung = hung:Lerp(root + held.Rotation * V3(s * limb * 0.62, 0, 0) + V3(0, limb * 0.66, limb * 0.1), m) + V3(s * 0.35, 0, -0.45) * (limb * sin(pi * m))
			end
			foot = foot:Lerp(hung, hangs)
		end
		if sweep > 0 and f.front and (if name == "FL" then 1 else -1) == st.hand then
			local s = -st.hand
			local q = sweep
			local arc = root + V3(mix(s * limb * 0.62, -s * limb * 0.62, q), mix(limb * 0.66, -limb * 0.66, q * q), limb * mix(0.1, -0.62, q) - limb * 0.5 * sin(pi * q))
			foot = foot:Lerp(arc, (1 - home_) * MM.smooth(sweep * 3))
			hangs = math.max(hangs, (1 - home_) * MM.smooth(sweep * 3))
		end
		local lag = math.atan2((foot - root).Z, math.max(root.Y - foot.Y, limb * 0.55)) -- how far the leg leans back
		-- the lower leg trails as the hoof comes up: in front it folds under the knee, behind it swings through late
		local a = if f.front then -lag * 0.9 - rad(80) * f.fold * (0.6 + 0.4 * run) else -lag * 0.8 - rad(30) * f.early
		if K.hop and not f.front then a = math.min(a, math.max(0, f.pos.Y - at.Y) / f.shank.Magnitude * 0.9) end -- a long hind foot: its heel stays above the ground
		local way = ANG(a, 0, 0)
		local s_ = if name == "FL" then -1 else 1
		if hangs > 0 then way = way:Lerp(ANG(rad(if s_ == -st.hand then 82 * MM.smooth((wind - 0.15) / 0.85) * (1 - sweep) + 24 * sweep - 12 elseif st.roars then -12 - 56 * up else -12), 0, 0), hangs) end
		if dead > 0 then -- the legs let go of the ground and lie with the body
			local k = MM.between(dead, 0.16, 0.8)
			local up = if name:sub(2, 2) == "L" then side else -side
			local whole = limb + f.shank.Magnitude
			local out_, fore_ = -body.UpVector * V3(1, 0, 1), body.LookVector * V3(1, 0, 1)
			out_ = if out_.Magnitude > 0.05 then out_.Unit else V3(side, 0, 0)
			-- loosely bent, on the ground: the legs of the upper side hang over the others
			local lying = root + out_ * whole * (if up > 0 then 0.6 else 0.68) + fore_ * whole * (if f.front then 0.16 + 0.12 * up else -0.08 - 0.14 * up)
			lying = V3(lying.X, if up > 0 then 0.12 else 0.34, lying.Z)
			foot = foot:Lerp(lying, k)
			way = way:Lerp(body.Rotation * ANG(rad(if f.front then 34 else -4), 0, 0), k)
		end
		if dead > 0 then foot = V3(foot.X, math.max(foot.Y, mix(f.up, 0.12, rest)), foot.Z) end
		local hock = foot + way * f.shank
		if dead > 0 then hock = V3(hock.X, math.max(hock.Y, 0.14), hock.Z) end
		-- a leg never stretches past itself: then the hoof comes up off the ground with it
		local away = hock - root
		local far, near = limb * 0.95, limb * K.fold -- and it folds only so far, softly
		local len = away.Magnitude
		if len < near * 1.5 then len = near + near * 0.5 * math.exp((len - near * 1.5) / (near * 0.5)) end
		-- the shoulder blade glides under the skin (behind, the hip gives a little): that is where a long step comes from
		local unit, more = away.Unit, math.max(0, len - far * (if f.front then 0.93 else 0.96))
		local glide = held:VectorToObjectSpace(unit * (more / (1 + more / (if f.front then 1 else 0.3))))
		if f.front then glide += V3(0, K.blade * f.load * step * (1 - bound) * strides, 0) end -- the blade comes up over the leg that carries
		rig.offsets[top], rig.seated[top] = seat + glide, CF(seat + glide)
		root = held * (seat + glide)
		local out, easy = len - glide.Magnitude, limb * 0.945 -- nearly straight it gives way more and more slowly: a knee never snaps
		if out > easy then out = easy + limb * 0.053 * (1 - math.exp((easy - out) / (limb * 0.053))) end
		hock = root + unit * out
		-- it bends in the plane of the leg, whichever way the leg points: an elbow back, a knee ahead, both a little outward
		local upper = (rig.parts[mid].pivot - rig.parts[top].pivot).Unit
		local aside = held.RightVector
		local to = (hock - root).Unit
		local pole = aside:Cross(to) * (if f.front then -1 else 1) + aside * (upper.X * 0.9)
		if dead > 0 or hangs > 0 then pole += held.LookVector * ((if f.front then -0.9 else 0.9) * math.max(MM.between(dead, 0.05, 0.35), hangs)) end -- on its side a leg may point straight out: the knee keeps to its own side
		if dead > 0 and K.knee and not f.front and name == (if side > 0 then "HL" else "HR") then pole += V3(0, K.knee * 2 * MM.between(dead, 0.16, 0.8), 0) end
		pole = pole.Unit
		if (dead > 0 or hangs > 0) and f.pole then pole = f.pole:Lerp(pole, 1 - math.exp((if dead > 0 then -9 else -16) * dt)) end -- nothing in a falling leg turns faster than its weight lets it
		f.pole = pole
		RIG.hold(rig, { top, mid, can }, 1, 2, 3, hock, way, 0, held.Rotation:Inverse() * MM.align(upper, pole.Unit))
		rig.pose[top] = CF(glide) * rig.pose[top]
		local toe = ANG(a * f.fold - rad(38) * f.early - rad(30) * loose, 0, 0)
		if hangs > 0 then toe = toe:Lerp(way, hangs) end -- the claws point where the paw hangs
		RIG.stand(rig, hoof, if dead > 0 then toe:Lerp(way * ANG(rad(-26) * rest, 0, 0), 1 - alive) else toe)
	end
	return rig.pose, lift
end

return M
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.BirdMotion', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a bird to hunt moves, worked out from what it does: it walks and pecks, freezes when it hears you, and bursts away low over the grass on whirring wings.
-- Dependencies: BoneRig, MotionMath (the creature base).
-- Public: Kinds; new(parts, kind, seed) -> state; update(state, dt, input) -> pose, lift. The same input as BeastMotion, so BeastView can use either.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RIG = require(ReplicatedStorage:WaitForChild("BoneRig")) :: any
local MM = require(ReplicatedStorage:WaitForChild("MotionMath")) :: any

local V3, CF, ANG, rad, sin, cos, pi = Vector3.new, CFrame.new, CFrame.Angles, math.rad, math.sin, math.cos, math.pi
local M = {}
M.Kinds = {
	Grouse = { -- studs as it was sculpted, a little over twice as large as it lives
		stride = 1.5, duty = 0.6, lift = 0.3, apart = 0.16, -- its steps; apart: one foot before the other when it stands
		fly = { 13, 7 }, high = 3.4, beat = 8.5, -- from what speed it flies and over how much; how high over the grass; wing beats a second
		burst = 1.3, glide = 0.75, -- seconds on beating wings, then on still ones
		peck = 0.62, flat = 0.62, fall = 30, -- seconds from peck to peck; how high it lies on its side; studs a second, squared
	},
}
local HABITS = { { "ruffle", 1.1 }, { "preen", 2.6 }, { "stretch", 1.9 }, { "ruffle", 1.1 } } -- what it does unasked, and how long
local LEG = { "Thigh", "Shin", "Hock", "Foot" }
local KNEE = ANG(rad(72), 0, 0) -- a bird's knee bends ahead, its ankle back

export type State = any
function M.new(parts: any, kind: string, seed: number): State
	local st: any = { rig = RIG.new(parts), kind = M.Kinds[kind], seed = seed, t = seed * 7.3 % 20, phase = seed * 0.37 % 1, beat = 0, air = 0, up = 0, lies = 0, actAt = seed * 7.3 % 20 + 2, feet = {} }
	for _, s in { "L", "R" } do
		local foot, hock = parts["Foot" .. s].pivot, parts["Hock" .. s].pivot
		st.feet[s] = { home = foot, shank = hock - foot, fold = {}, chain = { "Thigh" .. s, "Shin" .. s, "Hock" .. s } }
	end
	return st
end

local function mix(a: number, b: number, u: number): number return a + (b - a) * u end

-- 0 on the ground .. 1 in the air; how high it is over the ground, and how hard its wings beat
local function flight(st: any, K: any, dt: number, v: number, dead: number): (number, number, number)
	local rig = st.rig
	if dead > 0 then -- it drops as a stone does
		st.down = (st.down or 0) + K.fall * dt
		st.up = math.max(0, st.up - st.down * dt)
		if st.up == 0 then st.lies += dt end -- counts from where it strikes the grass
		return RIG.soft(rig, "air", if st.up > 0 then 1 else 0, 14, dt), st.up, RIG.soft(rig, "beats", 0, 14, dt)
	end
	local goal = if st.sprung and st.sprung < 0.12 then 0 elseif st.sprung and st.sprung < 0.6 then 1 else MM.smooth((v - K.fly[1]) / K.fly[2])
	local air = RIG.soft(rig, "air", goal, if goal > 0.5 then 11 else 6, dt)
	st.air = if air > 0.3 then st.air + dt else 0
	st.up = K.high * air * (1 + 0.08 * sin(st.t * 2.1))
	local round = K.burst + K.glide
	local beats = if st.air < K.burst * 1.4 or goal < 0.9 or (st.air + st.seed) % round < K.burst then 1 else 0 -- it bursts up, then beats and glides in turn
	return air, st.up, RIG.soft(rig, "beats", beats * MM.smooth(air * 4), 14, dt)
end

local function wings(st: any, K: any, dt: number, air: number, beats: number, dead: number, turn: number, startled: number)
	local rig = st.rig
	st.beat = (st.beat + dt * K.beat * (0.85 + 0.15 * beats)) % 1
	local open = RIG.soft(rig, "open", if dead > 0 then 0.5 * air + 0.3 * MM.swell(st.lies, 0, 0.12, 0.25, 0.9) + 0.12 else math.max(MM.smooth(air * 5), startled), if dead > 0 then 14 else 26, dt)
	local stroke = sin(st.beat * 2 * pi)
	local gone = MM.between(dead, 0, 0.22)
	for name, s in { L = -1, R = 1 } do
		local open = math.min(1, open * (if s == st.fell then 1 + 0.5 * gone else 1 - MM.between(st.lies, 0, 0.14)) + (if st.reaches == s then st.reach else 0)) -- falling, the upper wing trails; stretching, only one opens
		local raise = mix(-6, 24 + 46 * stroke, beats) + turn * s * 12 + (50 * air - 10) * gone -- gliding, they hang a little below the line of the back
		local tip = mix(-14, 30 * cos(st.beat * 2 * pi) - 4, beats) -- the hand comes after the arm
		RIG.place(rig, "WingA" .. name, ANG(0, 0, rad(s * raise * open)) * ANG(0, rad(-s * mix(90, 4 - 14 * (1 - beats), open)), 0) * ANG(rad(10 * stroke * beats * open), 0, 0))
		RIG.place(rig, "WingB" .. name, ANG(0, 0, rad(s * mix(177, tip, open))))
	end
end

function M.update(st: State, dt: number, input: any): ({ [string]: CFrame }, CFrame)
	local rig, K = st.rig, st.kind
	local S = RIG.soft
	st.t += dt
	local dead = input.dead or 0
	local v = S(rig, "v", if dead > 0 then 0 else input.speed, 10, dt)
	local at = input.at :: CFrame
	-- it bursts off: down into both legs, and out of them; while it gathers, its body stays where it is
	if dead == 0 and not st.sprung and v < 4 and input.speed > K.fly[1] then st.sprung, st.stays = 0, 0
	elseif st.sprung and st.sprung > 1 and (v < 2 or st.air == 0) then st.sprung = nil end
	if st.sprung then st.sprung += dt end
	local sprung = st.sprung or 9
	st.hand_ = -(st.hand or 1) -- + turns to its left, a hand of 1 is its right
	if sprung < 0.14 then st.stays = math.min(st.stays + input.speed * dt, 1.6) end
	local behind = if sprung < 0.7 then st.stays * (1 - MM.between(sprung, 0.12, 0.66)) else 0
	local crouch, push = MM.swell(sprung, 0, 0.1, 0.12, 0.2), MM.swell(sprung, 0.11, 0.19, 0.22, 0.42)
	local air, up, beats = flight(st, K, dt, v, dead)
	-- it comes down: breast up, wings against the air, feet ahead; its legs take the weight
	local brakes = S(rig, "brakes", if dead == 0 and st.air > 0.6 and input.speed < K.fly[1] then 1 else 0, 9, dt) * air
	if dead == 0 and st.was and air < 0.12 then st.landed = 0 end
	st.was = air > 0.12 and dead == 0
	if st.landed then st.landed += dt end
	local sinks = if st.landed then MM.swell(st.landed, 0, 0.12, 0.16, 0.6) else 0
	beats = math.max(beats, brakes)
	local ahead = at.LookVector
	local turn = if st.ahead and dt > 0 then math.clamp((st.ahead:Cross(ahead)).Y / dt, -4, 4) else 0 -- + to its left
	st.ahead = ahead
	turn = S(rig, "turn", turn, 8, dt)
	local going = math.clamp(v / 2.5, 0, 1) * (1 - air)

	-- its steps: each foot stays where it is set while the body goes over it
	local pace = math.max(v / K.stride, math.abs(turn) * 0.5) * (1 - air)
	st.phase = (st.phase + math.min(pace, 8) * dt) % 1
	local walk = math.max(going, math.min(math.abs(turn) * 0.4, 1) * (1 - air))

	local mood = if dead > 0 then nil else input.mood
	local alarm = mood == "rise" or mood == "listen"
	local high = S(rig, "high", if alarm then 1 else 0, 15, dt)
	local calm = (1 - going) * (1 - air) * (1 - high) * (if dead > 0 then 0 else 1)
	-- it pecks: a few quick ones, then a look around
	local bout = math.floor(st.t / (K.peck * 5))
	local n = math.floor(st.t / K.peck) % 5
	-- what it does unasked
	local act, w = nil, 0
	if st.act then
		st.acted += dt * (if calm > 0.6 then 1 else 4)
		local u = st.acted / st.act[2]
		if u >= 1 then st.act, st.actAt = nil, st.t + 2.5 + 6 * MM.chance(st.t) else act, w = st.act[1], MM.smooth(u / 0.25) * (1 - MM.smooth((u - 0.7) / 0.3)) end
	elseif calm > 0.9 and mood ~= "feed" and v < 0.5 and st.t > st.actAt then
		st.act, st.acted, st.hand = HABITS[1 + math.floor(MM.chance(st.t * 3.7) * #HABITS) % #HABITS], 0, if MM.chance(st.t * 5.1) > 0.5 then 1 else -1
	end
	local ruffle, preen = if act == "ruffle" then w else 0, if act == "preen" then w else 0
	st.reach, st.reaches = if act == "stretch" then 0.62 * w else 0, st.hand
	local stretch = if act == "stretch" then w else 0
	local shiver = ruffle * sin(st.t * 34)
	local wants = act == nil and mood == "feed" and n < 3 or act == nil and mood == nil and n < 2 and MM.chance(bout * 1.7 + st.seed) < 0.35
	local down = S(rig, "down", if wants and v < 1.5 and dead == 0 then 1 else 0, 9, dt)
	local peck = down * math.max(0, sin((st.t / K.peck % 1) * 2 * pi)) ^ 2
	-- it looks with its whole head, in jerks
	local glance = (MM.chance(math.floor(st.t / 0.8) * 1.9 + st.seed) - 0.5) * 110 * (1 - down) * (1 - air) * (1 - high * 0.75)
	if alarm and input.look then
		local far = math.deg(math.atan2(-input.look.X, -input.look.Z))
		glance += math.clamp(far + (if far > 0 then -55 else 55), -95, 95) * high -- a bird looks at you with one eye, from the side
	end
	local yaw = S(rig, "yaw", if dead > 0 then 0 else glance, 24, dt)
	local startled = if input.hurt and dead == 0 then MM.swell(input.hurt, 0, 0.08, 0.3, 0.55) else 0

	-- the body
	local roll, limp, drops, hops, lies = 0, 0, 0, 0, st.lies
	if dead > 0 then -- its breast strikes first and lifts once, it rolls over its wing, its head comes down last
		st.fell = st.fell or input.fall or (if st.seed % 2 < 1 then 1 else -1)
		roll = MM.between(lies, 0.08, 0.52) - 0.06 * MM.swell(lies, 0.52, 0.62, 0.64, 0.9)
		limp = MM.between(dead, 0, 0.3)
		drops = MM.between(lies, 0.34, 0.68) - 0.18 * MM.swell(lies, 0.66, 0.76, 0.78, 0.98)
		hops = 0.28 * MM.swell(lies, 0.05, 0.17, 0.19, 0.34)
	end
	local side = st.fell or 1
	local rush = if st.air > 0 then math.exp(-st.air * 3) else 0 -- breast up as it bursts away
	local nose = S(rig, "nose", air * (4 + 34 * rush) - 16 * down - peck * 16 + 12 * high + 30 * brakes + 16 * crouch + 14 * push - 9 * sinks - 14 * startled - 10 * stretch - (26 * air + 12 * (1 - roll)) * limp, 13, dt)
	local bob = sin(st.phase * 4 * pi) * 0.05 * going - sin(st.beat * 2 * pi) * 0.16 * beats * air
	local sit = (0.1 * down + 0.06 * (1 - going) * (1 - high)) * (1 - limp) + 0.27 * crouch + 0.22 * sinks + 0.2 * startled - 0.12 * push + (if dead > 0 then 0.5 * (1 - air) * (1 - roll) * MM.between(dead, 0, 0.28) else 0) -- its legs give first
	local hip = rig.parts.Hips.pivot
	local spin = if dead > 0 then (1 - MM.smooth(lies / 0.3)) * math.min(st.up, 1) * 40 * sin(dead * 11) * MM.between(dead, 0, 0.15) else 0
	local lift = CF(0, up + hops, behind) * ANG(0, 0, rad(math.clamp(turn * v * 0.7, -38, 38) * air + spin)) * CF(0, K.flat * roll, 0) * ANG(0, 0, rad(82 * roll * side)) * CF(0, -hip.Y * roll, 0)
	local breath = sin(st.t * 3.3) * (if dead > 0 then 0 else 1)
	local weight = S(rig, "weight", (MM.chance(math.floor(st.t / 3.1) + st.seed) - 0.5) * 2 * calm, 4, dt) -- over one leg, over the other
	RIG.place(rig, "Hips", CF(0.1 * weight, bob - sit, 0) * ANG(rad(nose), rad(5 * sin(st.phase * 2 * pi) * going), rad(sin(st.phase * 2 * pi) * 9 * going + 5 * weight + 7 * shiver)))
	RIG.place(rig, "Chest", ANG(rad(breath * 2.2 - 6 * air + 6 * preen), rad(-5 * sin(st.phase * 2 * pi) * going), rad(-6 * sin(st.phase * 2 * pi - 0.7) * going - 8 * shiver)))
	-- the head stays where it is in the world while the body walks on, then it jumps ahead
	local nod = (st.phase * 2) % 1
	local held = (if nod < 0.7 then 0.5 - nod / 0.7 else (nod - 0.7) / 0.3 - 0.5) * going
	RIG.place(rig, "Neck", CF(0, 0, -held * 0.24) * ANG(rad(-46 * down - 22 * peck + 13 * high - 34 * air + 26 * brakes - 24 * crouch - 12 * sinks + 20 * ruffle - 26 * limp * (1 - drops) - 52 * drops - 20 * preen), rad(yaw * 0.3 * (1 - preen) + st.hand_ * 62 * preen), rad(side * 34 * drops)))
	RIG.place(rig, "Neck2", CF(0, 0.12 * high, -held * 0.12) * ANG(rad(-44 * down - 12 * peck + 6 * high - 12 * air + 8 * brakes - 30 * limp * (1 - drops) - 6 * drops - 34 * preen - 9 * preen * sin(st.t * 15)), rad(yaw * 0.3 * (1 - preen) + st.hand_ * 58 * preen), rad(side * 20 * drops)))
	RIG.place(rig, "Head", ANG(rad(18 * down + 10 * peck - 16 * high + 40 * air - 30 * brakes - nose * (1 - down) * 0.6 * (1 - limp) + 22 * crouch + 34 * drops - 24 * preen), rad(yaw * 0.4 * (1 - preen) + st.hand_ * 30 * preen), rad(sin(st.t * 1.3 + st.seed) * 7 * calm + 16 * shiver + side * 10 * drops)))
	local fan = S(rig, "fan", if dead > 0 then 0.25 else math.max(air, 0.5 * high, 0.9 * ruffle, 0.7 * stretch, brakes * 1.4), 10, dt)
	local flick = calm * math.max(0, sin(st.t * 1.7 + st.seed)) ^ 12 * sin(st.t * 26)
	RIG.place(rig, "Tail", ANG(rad(-10 * high - 24 * rush * air + 6 * flick - 8 * down + 10 * limp - 26 * brakes), rad(-turn * 6 * air + 14 * shiver - 7 * sin(st.phase * 2 * pi - 1.2) * going), 0))
	for name, s in { L = -1, R = 1 } do RIG.place(rig, "Tail" .. name, ANG(0, rad(s * (14 * fan - 6)), rad(-s * 5 * fan))) end
	wings(st, K, dt, air, beats, dead, turn * air, startled)

	-- the legs: on the ground, drawn up under it in the air, loose when it is down
	local inv = lift:Inverse()
	for name, f in st.feet do
		local s = if name == "L" then -1 else 1
		local p = (st.phase + (if s > 0 then 0.5 else 0)) % 1
		local reach = math.min(v / math.max(pace, 0.01), K.stride) * (1 - air) * (1 - MM.swell(sprung, 0, 0.08, 0.6, 0.9))
		local z, y = 0, 0
		if p < K.duty then z = (p / K.duty - 0.5) * K.duty * reach else
			local u = (p - K.duty) / (1 - K.duty)
			z, y = (0.5 - MM.smooth(u)) * K.duty * reach, K.lift * sin(pi * u) * walk * (1 - crouch)
		end
		z += s * K.apart * (1 - going) * (1 - air)
		local ground = if input.ground and air < 0.05 and dead == 0 then math.clamp(input.ground((at * CF(f.home.X, 0, f.home.Z + z)).Position) - at.Y, -0.5, 0.5) else 0
		ground = S(rig, "ground" .. name, ground, 12, dt)
		local held = behind + math.max(0, 0.3 * brakes) -- it stands where the body is; before it lands, the feet come ahead
		local foot = inv * V3(f.home.X, f.home.Y + y + ground + math.max(0, up - 0.12), f.home.Z + z + behind - (held - behind))
		local away = S(rig, "tuck", if dead > 0 then math.max(MM.smooth(roll * 1.4 + air), MM.between(dead, 0, 0.22)) else MM.smooth(air * 1.6 - 0.25) * (1 - brakes), 11, dt)
		local way = ANG(rad(-30 * (y / K.lift) + 12 * brakes), 0, 0)
		RIG.hold(rig, f.chain, 1, 2, 3, foot + way * f.shank, way, 0, KNEE)
		RIG.stand(rig, "Foot" .. name, way)
		if away > 0.001 then -- between standing and drawn up each joint turns its own way: no leg ever snaps over
			local loose = if dead > 0 then (if s == side then 12 else -6) + 7 * (1 - roll) * sin(dead * 17 + s) else 0
			for n, a in { Thigh = 24 + loose, Shin = -48 + loose, Hock = -20, Foot = -38 } do f.fold[n] = ANG(rad(a), 0, 0) end
			for _, n in LEG do RIG.place(rig, n .. name, rig.pose[n .. name]:Lerp(f.fold[n], away)) end
		end
	end
	return rig.pose, lift
end

return M
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.DeerRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the deer's bones, in studs from the spot on the ground under it. Generated by roblox/hunting/animals/sculpt.py from deer.py; do not edit.
-- Dependencies: none.
-- Public: Parts (as BoneRig reads them).
return {
	Parts = {
		Hips = { pivot = Vector3.new(0, 3.906, 1.29), centre = Vector3.new(0, 3.906, 1.29) },
		Loin = { parent = "Hips", pivot = Vector3.new(-0, 3.961, 0.8291), centre = Vector3.new(-0, 3.961, 0.8291) },
		Spine = { parent = "Loin", pivot = Vector3.new(0, 4.017, 0.3685), centre = Vector3.new(0, 4.017, 0.3685) },
		Chest = { parent = "Spine", pivot = Vector3.new(0, 3.906, -0.5527), centre = Vector3.new(0, 3.906, -0.5527) },
		Neck = { parent = "Chest", pivot = Vector3.new(0, 4.127, -1.437), centre = Vector3.new(0, 4.127, -1.437) },
		Nape = { parent = "Neck", pivot = Vector3.new(-0, 4.514, -1.677), centre = Vector3.new(-0, 4.514, -1.677) },
		Neck2 = { parent = "Nape", pivot = Vector3.new(0, 4.901, -1.916), centre = Vector3.new(0, 4.901, -1.916) },
		Head = { parent = "Neck2", pivot = Vector3.new(0, 5.638, -2.285), centre = Vector3.new(0, 5.638, -2.285) },
		Jaw = { parent = "Head", pivot = Vector3.new(0, 5.527, -2.432), centre = Vector3.new(0, 5.527, -2.432) },
		Tail = { parent = "Hips", pivot = Vector3.new(0, 4.238, 2.211), centre = Vector3.new(0, 4.238, 2.211) },
		EarL = { parent = "Head", pivot = Vector3.new(-0.2653, 5.911, -2.196), centre = Vector3.new(-0.2653, 5.911, -2.196) },
		ArmL = { parent = "Chest", pivot = Vector3.new(-0.3685, 3.685, -0.9213), centre = Vector3.new(-0.3685, 3.685, -0.9213) },
		ForeL = { parent = "ArmL", pivot = Vector3.new(-0.4275, 2.911, -0.7739), centre = Vector3.new(-0.4275, 2.911, -0.7739) },
		CannonL = { parent = "ForeL", pivot = Vector3.new(-0.4275, 1.585, -0.9581), centre = Vector3.new(-0.4275, 1.585, -0.9581) },
		HoofL = { parent = "CannonL", pivot = Vector3.new(-0.4275, 0.4422, -0.9581), centre = Vector3.new(-0.4275, 0.4422, -0.9581) },
		ThighL = { parent = "Hips", pivot = Vector3.new(-0.3685, 3.685, 1.437), centre = Vector3.new(-0.3685, 3.685, 1.437) },
		ShinL = { parent = "ThighL", pivot = Vector3.new(-0.4569, 2.616, 1.105), centre = Vector3.new(-0.4569, 2.616, 1.105) },
		HockL = { parent = "ShinL", pivot = Vector3.new(-0.4422, 1.695, 1.879), centre = Vector3.new(-0.4422, 1.695, 1.879) },
		FootL = { parent = "HockL", pivot = Vector3.new(-0.4422, 0.4422, 1.732), centre = Vector3.new(-0.4422, 0.4422, 1.732) },
		EarR = { parent = "Head", pivot = Vector3.new(0.2653, 5.911, -2.196), centre = Vector3.new(0.2653, 5.911, -2.196) },
		ArmR = { parent = "Chest", pivot = Vector3.new(0.3685, 3.685, -0.9213), centre = Vector3.new(0.3685, 3.685, -0.9213) },
		ForeR = { parent = "ArmR", pivot = Vector3.new(0.4275, 2.911, -0.7739), centre = Vector3.new(0.4275, 2.911, -0.7739) },
		CannonR = { parent = "ForeR", pivot = Vector3.new(0.4275, 1.585, -0.9581), centre = Vector3.new(0.4275, 1.585, -0.9581) },
		HoofR = { parent = "CannonR", pivot = Vector3.new(0.4275, 0.4422, -0.9581), centre = Vector3.new(0.4275, 0.4422, -0.9581) },
		ThighR = { parent = "Hips", pivot = Vector3.new(0.3685, 3.685, 1.437), centre = Vector3.new(0.3685, 3.685, 1.437) },
		ShinR = { parent = "ThighR", pivot = Vector3.new(0.4569, 2.616, 1.105), centre = Vector3.new(0.4569, 2.616, 1.105) },
		HockR = { parent = "ShinR", pivot = Vector3.new(0.4422, 1.695, 1.879), centre = Vector3.new(0.4422, 1.695, 1.879) },
		FootR = { parent = "HockR", pivot = Vector3.new(0.4422, 0.4422, 1.732), centre = Vector3.new(0.4422, 0.4422, 1.732) },
		FlankL = { parent = "Spine", pivot = Vector3.new(-0.2948, 3.722, 0.3685), centre = Vector3.new(-0.2948, 3.722, 0.3685) },
		FlankR = { parent = "Spine", pivot = Vector3.new(0.2948, 3.722, 0.3685), centre = Vector3.new(0.2948, 3.722, 0.3685) },
		LidL = { parent = "Head", pivot = Vector3.new(-0.1474, 5.785, -2.506), centre = Vector3.new(-0.1474, 5.785, -2.506) },
		LidR = { parent = "Head", pivot = Vector3.new(0.1474, 5.785, -2.506), centre = Vector3.new(0.1474, 5.785, -2.506) },
	},
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.BoarRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the boar's bones, in studs from the spot on the ground under it. Generated by roblox/hunting/animals/sculpt.py from boar.py; do not edit.
-- Dependencies: none.
-- Public: Parts (as BoneRig reads them).
return {
	Parts = {
		Hips = { pivot = Vector3.new(0, 2.3, 1.3), centre = Vector3.new(0, 2.3, 1.3) },
		Loin = { parent = "Hips", pivot = Vector3.new(-0, 2.35, 0.85), centre = Vector3.new(-0, 2.35, 0.85) },
		Spine = { parent = "Loin", pivot = Vector3.new(0, 2.4, 0.4), centre = Vector3.new(0, 2.4, 0.4) },
		Chest = { parent = "Spine", pivot = Vector3.new(0, 2.4, -0.45), centre = Vector3.new(0, 2.4, -0.45) },
		Neck = { parent = "Chest", pivot = Vector3.new(0, 2.5, -1.25), centre = Vector3.new(0, 2.5, -1.25) },
		Nape = { parent = "Neck", pivot = Vector3.new(-0, 2.49, -1.45), centre = Vector3.new(-0, 2.49, -1.45) },
		Neck2 = { parent = "Nape", pivot = Vector3.new(0, 2.48, -1.65), centre = Vector3.new(0, 2.48, -1.65) },
		Head = { parent = "Neck2", pivot = Vector3.new(0, 2.42, -2), centre = Vector3.new(0, 2.42, -2) },
		Jaw = { parent = "Head", pivot = Vector3.new(0, 1.98, -2.3), centre = Vector3.new(0, 1.98, -2.3) },
		Tail = { parent = "Hips", pivot = Vector3.new(0, 2.55, 2.12), centre = Vector3.new(0, 2.55, 2.12) },
		Tail2 = { parent = "Tail", pivot = Vector3.new(0, 2.1, 2.3), centre = Vector3.new(0, 2.1, 2.3) },
		BristleS = { parent = "Spine", pivot = Vector3.new(0, 3.1, 0.4), centre = Vector3.new(0, 3.1, 0.4) },
		BristleC = { parent = "Chest", pivot = Vector3.new(0, 3.4, -0.6), centre = Vector3.new(0, 3.4, -0.6) },
		BristleN = { parent = "Neck", pivot = Vector3.new(0, 3.25, -1.4), centre = Vector3.new(0, 3.25, -1.4) },
		EarL = { parent = "Head", pivot = Vector3.new(-0.3, 2.84, -2.02), centre = Vector3.new(-0.3, 2.84, -2.02) },
		ArmL = { parent = "Chest", pivot = Vector3.new(-0.4, 2.15, -0.9), centre = Vector3.new(-0.4, 2.15, -0.9) },
		ForeL = { parent = "ArmL", pivot = Vector3.new(-0.45, 1.5, -0.62), centre = Vector3.new(-0.45, 1.5, -0.62) },
		CannonL = { parent = "ForeL", pivot = Vector3.new(-0.45, 0.8, -0.88), centre = Vector3.new(-0.45, 0.8, -0.88) },
		HoofL = { parent = "CannonL", pivot = Vector3.new(-0.45, 0.26, -0.88), centre = Vector3.new(-0.45, 0.26, -0.88) },
		ThighL = { parent = "Hips", pivot = Vector3.new(-0.38, 2.05, 1.45), centre = Vector3.new(-0.38, 2.05, 1.45) },
		ShinL = { parent = "ThighL", pivot = Vector3.new(-0.46, 1.42, 1.08), centre = Vector3.new(-0.46, 1.42, 1.08) },
		HockL = { parent = "ShinL", pivot = Vector3.new(-0.45, 0.9, 1.78), centre = Vector3.new(-0.45, 0.9, 1.78) },
		FootL = { parent = "HockL", pivot = Vector3.new(-0.45, 0.26, 1.62), centre = Vector3.new(-0.45, 0.26, 1.62) },
		EarR = { parent = "Head", pivot = Vector3.new(0.3, 2.84, -2.02), centre = Vector3.new(0.3, 2.84, -2.02) },
		ArmR = { parent = "Chest", pivot = Vector3.new(0.4, 2.15, -0.9), centre = Vector3.new(0.4, 2.15, -0.9) },
		ForeR = { parent = "ArmR", pivot = Vector3.new(0.45, 1.5, -0.62), centre = Vector3.new(0.45, 1.5, -0.62) },
		CannonR = { parent = "ForeR", pivot = Vector3.new(0.45, 0.8, -0.88), centre = Vector3.new(0.45, 0.8, -0.88) },
		HoofR = { parent = "CannonR", pivot = Vector3.new(0.45, 0.26, -0.88), centre = Vector3.new(0.45, 0.26, -0.88) },
		ThighR = { parent = "Hips", pivot = Vector3.new(0.38, 2.05, 1.45), centre = Vector3.new(0.38, 2.05, 1.45) },
		ShinR = { parent = "ThighR", pivot = Vector3.new(0.46, 1.42, 1.08), centre = Vector3.new(0.46, 1.42, 1.08) },
		HockR = { parent = "ShinR", pivot = Vector3.new(0.45, 0.9, 1.78), centre = Vector3.new(0.45, 0.9, 1.78) },
		FootR = { parent = "HockR", pivot = Vector3.new(0.45, 0.26, 1.62), centre = Vector3.new(0.45, 0.26, 1.62) },
		FlankL = { parent = "Spine", pivot = Vector3.new(-0.4, 2, 0.4), centre = Vector3.new(-0.4, 2, 0.4) },
		FlankR = { parent = "Spine", pivot = Vector3.new(0.4, 2, 0.4), centre = Vector3.new(0.4, 2, 0.4) },
		LidL = { parent = "Head", pivot = Vector3.new(-0.2, 2.62, -2.3), centre = Vector3.new(-0.2, 2.62, -2.3) },
		LidR = { parent = "Head", pivot = Vector3.new(0.2, 2.62, -2.3), centre = Vector3.new(0.2, 2.62, -2.3) },
	},
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.WolfRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the wolf's bones, in studs from the spot on the ground under it. Generated by roblox/hunting/animals/sculpt.py from wolf.py; do not edit.
-- Dependencies: none.
-- Public: Parts (as BoneRig reads them).
return {
	Parts = {
		Hips = { pivot = Vector3.new(0, 2.62, 1.2), centre = Vector3.new(0, 2.62, 1.2) },
		Loin = { parent = "Hips", pivot = Vector3.new(-0, 2.65, 0.775), centre = Vector3.new(-0, 2.65, 0.775) },
		Spine = { parent = "Loin", pivot = Vector3.new(0, 2.68, 0.35), centre = Vector3.new(0, 2.68, 0.35) },
		Chest = { parent = "Spine", pivot = Vector3.new(0, 2.62, -0.5), centre = Vector3.new(0, 2.62, -0.5) },
		Neck = { parent = "Chest", pivot = Vector3.new(0, 2.75, -1.2), centre = Vector3.new(0, 2.75, -1.2) },
		Nape = { parent = "Neck", pivot = Vector3.new(-0, 2.9, -1.41), centre = Vector3.new(-0, 2.9, -1.41) },
		Neck2 = { parent = "Nape", pivot = Vector3.new(0, 3.05, -1.62), centre = Vector3.new(0, 3.05, -1.62) },
		Head = { parent = "Neck2", pivot = Vector3.new(0, 3.32, -1.98), centre = Vector3.new(0, 3.32, -1.98) },
		Jaw = { parent = "Head", pivot = Vector3.new(0, 3.14, -2.36), centre = Vector3.new(0, 3.14, -2.36) },
		Tail = { parent = "Hips", pivot = Vector3.new(0, 2.66, 1.78), centre = Vector3.new(0, 2.66, 1.78) },
		Tail2 = { parent = "Tail", pivot = Vector3.new(0, 2.02, 2.2), centre = Vector3.new(0, 2.02, 2.2) },
		BristleC = { parent = "Chest", pivot = Vector3.new(0, 3.2, -0.7), centre = Vector3.new(0, 3.2, -0.7) },
		BristleN = { parent = "Neck", pivot = Vector3.new(0, 3.4, -1.4), centre = Vector3.new(0, 3.4, -1.4) },
		EarL = { parent = "Head", pivot = Vector3.new(-0.26, 3.66, -2.04), centre = Vector3.new(-0.26, 3.66, -2.04) },
		ArmL = { parent = "Chest", pivot = Vector3.new(-0.3, 2.3, -0.92), centre = Vector3.new(-0.3, 2.3, -0.92) },
		ForeL = { parent = "ArmL", pivot = Vector3.new(-0.34, 1.62, -0.58), centre = Vector3.new(-0.34, 1.62, -0.58) },
		CannonL = { parent = "ForeL", pivot = Vector3.new(-0.34, 0.62, -0.9), centre = Vector3.new(-0.34, 0.62, -0.9) },
		HoofL = { parent = "CannonL", pivot = Vector3.new(-0.34, 0.2, -0.96), centre = Vector3.new(-0.34, 0.2, -0.96) },
		ThighL = { parent = "Hips", pivot = Vector3.new(-0.28, 2.4, 1.3), centre = Vector3.new(-0.28, 2.4, 1.3) },
		ShinL = { parent = "ThighL", pivot = Vector3.new(-0.35, 1.58, 0.92), centre = Vector3.new(-0.35, 1.58, 0.92) },
		HockL = { parent = "ShinL", pivot = Vector3.new(-0.34, 0.98, 1.78), centre = Vector3.new(-0.34, 0.98, 1.78) },
		FootL = { parent = "HockL", pivot = Vector3.new(-0.34, 0.2, 1.58), centre = Vector3.new(-0.34, 0.2, 1.58) },
		EarR = { parent = "Head", pivot = Vector3.new(0.26, 3.66, -2.04), centre = Vector3.new(0.26, 3.66, -2.04) },
		ArmR = { parent = "Chest", pivot = Vector3.new(0.3, 2.3, -0.92), centre = Vector3.new(0.3, 2.3, -0.92) },
		ForeR = { parent = "ArmR", pivot = Vector3.new(0.34, 1.62, -0.58), centre = Vector3.new(0.34, 1.62, -0.58) },
		CannonR = { parent = "ForeR", pivot = Vector3.new(0.34, 0.62, -0.9), centre = Vector3.new(0.34, 0.62, -0.9) },
		HoofR = { parent = "CannonR", pivot = Vector3.new(0.34, 0.2, -0.96), centre = Vector3.new(0.34, 0.2, -0.96) },
		ThighR = { parent = "Hips", pivot = Vector3.new(0.28, 2.4, 1.3), centre = Vector3.new(0.28, 2.4, 1.3) },
		ShinR = { parent = "ThighR", pivot = Vector3.new(0.35, 1.58, 0.92), centre = Vector3.new(0.35, 1.58, 0.92) },
		HockR = { parent = "ShinR", pivot = Vector3.new(0.34, 0.98, 1.78), centre = Vector3.new(0.34, 0.98, 1.78) },
		FootR = { parent = "HockR", pivot = Vector3.new(0.34, 0.2, 1.58), centre = Vector3.new(0.34, 0.2, 1.58) },
		FlankL = { parent = "Spine", pivot = Vector3.new(-0.4, 2.28, 0.35), centre = Vector3.new(-0.4, 2.28, 0.35) },
		FlankR = { parent = "Spine", pivot = Vector3.new(0.4, 2.28, 0.35), centre = Vector3.new(0.4, 2.28, 0.35) },
		LidL = { parent = "Head", pivot = Vector3.new(-0.2, 3.52, -2.28), centre = Vector3.new(-0.2, 3.52, -2.28) },
		LidR = { parent = "Head", pivot = Vector3.new(0.2, 3.52, -2.28), centre = Vector3.new(0.2, 3.52, -2.28) },
	},
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.HareRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the hare's bones, in studs from the spot on the ground under it. Generated by roblox/hunting/animals/sculpt.py from hare.py; do not edit.
-- Dependencies: none.
-- Public: Parts (as BoneRig reads them).
return {
	Parts = {
		Hips = { pivot = Vector3.new(0, 1.92, 1.2), centre = Vector3.new(0, 1.92, 1.2) },
		Loin = { parent = "Hips", pivot = Vector3.new(-0, 2.04, 0.76), centre = Vector3.new(-0, 2.04, 0.76) },
		Spine = { parent = "Loin", pivot = Vector3.new(0, 2.16, 0.32), centre = Vector3.new(0, 2.16, 0.32) },
		Chest = { parent = "Spine", pivot = Vector3.new(0, 1.96, -0.6), centre = Vector3.new(0, 1.96, -0.6) },
		Neck = { parent = "Chest", pivot = Vector3.new(0, 2.2, -1.16), centre = Vector3.new(0, 2.2, -1.16) },
		Nape = { parent = "Neck", pivot = Vector3.new(-0, 2.36, -1.28), centre = Vector3.new(-0, 2.36, -1.28) },
		Neck2 = { parent = "Nape", pivot = Vector3.new(0, 2.52, -1.4), centre = Vector3.new(0, 2.52, -1.4) },
		Head = { parent = "Neck2", pivot = Vector3.new(0, 2.84, -1.64), centre = Vector3.new(0, 2.84, -1.64) },
		Jaw = { parent = "Head", pivot = Vector3.new(0, 2.64, -2.04), centre = Vector3.new(0, 2.64, -2.04) },
		Tail = { parent = "Hips", pivot = Vector3.new(0, 1.84, 2.08), centre = Vector3.new(0, 1.84, 2.08) },
		EarL = { parent = "Head", pivot = Vector3.new(-0.224, 3.32, -1.6), centre = Vector3.new(-0.224, 3.32, -1.6) },
		ArmL = { parent = "Chest", pivot = Vector3.new(-0.384, 1.72, -0.8), centre = Vector3.new(-0.384, 1.72, -0.8) },
		ForeL = { parent = "ArmL", pivot = Vector3.new(-0.4, 1.16, -0.544), centre = Vector3.new(-0.4, 1.16, -0.544) },
		CannonL = { parent = "ForeL", pivot = Vector3.new(-0.384, 0.4, -0.896), centre = Vector3.new(-0.384, 0.4, -0.896) },
		HoofL = { parent = "CannonL", pivot = Vector3.new(-0.384, 0.16, -0.928), centre = Vector3.new(-0.384, 0.16, -0.928) },
		ThighL = { parent = "Hips", pivot = Vector3.new(-0.48, 1.84, 1.16), centre = Vector3.new(-0.48, 1.84, 1.16) },
		ShinL = { parent = "ThighL", pivot = Vector3.new(-0.656, 1.16, 0.28), centre = Vector3.new(-0.656, 1.16, 0.28) },
		HockL = { parent = "ShinL", pivot = Vector3.new(-0.64, 0.44, 1.56), centre = Vector3.new(-0.64, 0.44, 1.56) },
		FootL = { parent = "HockL", pivot = Vector3.new(-0.64, 0.16, 0.6), centre = Vector3.new(-0.64, 0.16, 0.6) },
		EarR = { parent = "Head", pivot = Vector3.new(0.224, 3.32, -1.6), centre = Vector3.new(0.224, 3.32, -1.6) },
		ArmR = { parent = "Chest", pivot = Vector3.new(0.384, 1.72, -0.8), centre = Vector3.new(0.384, 1.72, -0.8) },
		ForeR = { parent = "ArmR", pivot = Vector3.new(0.4, 1.16, -0.544), centre = Vector3.new(0.4, 1.16, -0.544) },
		CannonR = { parent = "ForeR", pivot = Vector3.new(0.384, 0.4, -0.896), centre = Vector3.new(0.384, 0.4, -0.896) },
		HoofR = { parent = "CannonR", pivot = Vector3.new(0.384, 0.16, -0.928), centre = Vector3.new(0.384, 0.16, -0.928) },
		ThighR = { parent = "Hips", pivot = Vector3.new(0.48, 1.84, 1.16), centre = Vector3.new(0.48, 1.84, 1.16) },
		ShinR = { parent = "ThighR", pivot = Vector3.new(0.656, 1.16, 0.28), centre = Vector3.new(0.656, 1.16, 0.28) },
		HockR = { parent = "ShinR", pivot = Vector3.new(0.64, 0.44, 1.56), centre = Vector3.new(0.64, 0.44, 1.56) },
		FootR = { parent = "HockR", pivot = Vector3.new(0.64, 0.16, 0.6), centre = Vector3.new(0.64, 0.16, 0.6) },
		FlankL = { parent = "Spine", pivot = Vector3.new(-0.32, 1.84, 0.32), centre = Vector3.new(-0.32, 1.84, 0.32) },
		FlankR = { parent = "Spine", pivot = Vector3.new(0.32, 1.84, 0.32), centre = Vector3.new(0.32, 1.84, 0.32) },
		LidL = { parent = "Head", pivot = Vector3.new(-0.16, 3, -1.88), centre = Vector3.new(-0.16, 3, -1.88) },
		LidR = { parent = "Head", pivot = Vector3.new(0.16, 3, -1.88), centre = Vector3.new(0.16, 3, -1.88) },
	},
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.GrouseRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the grouse's bones, in studs from the spot on the ground under it. Generated by roblox/hunting/animals/sculpt.py from grouse.py; do not edit.
-- Dependencies: none.
-- Public: Parts (as BoneRig reads them).
return {
	Parts = {
		Hips = { pivot = Vector3.new(0, 1.28, 0.24), centre = Vector3.new(0, 1.28, 0.24) },
		Chest = { parent = "Hips", pivot = Vector3.new(0, 1.4, -0.36), centre = Vector3.new(0, 1.4, -0.36) },
		Neck = { parent = "Chest", pivot = Vector3.new(0, 1.72, -0.76), centre = Vector3.new(0, 1.72, -0.76) },
		Neck2 = { parent = "Neck", pivot = Vector3.new(0, 2.08, -0.96), centre = Vector3.new(0, 2.08, -0.96) },
		Head = { parent = "Neck2", pivot = Vector3.new(0, 2.4, -1.104), centre = Vector3.new(0, 2.4, -1.104) },
		Tail = { parent = "Hips", pivot = Vector3.new(0, 1.4, 0.92), centre = Vector3.new(0, 1.4, 0.92) },
		TailL = { parent = "Tail", pivot = Vector3.new(-0.096, 1.424, 0.96), centre = Vector3.new(-0.096, 1.424, 0.96) },
		TailR = { parent = "Tail", pivot = Vector3.new(0.096, 1.424, 0.96), centre = Vector3.new(0.096, 1.424, 0.96) },
		WingAL = { parent = "Chest", pivot = Vector3.new(-0.4, 1.48, -0.4), centre = Vector3.new(-0.4, 1.48, -0.4) },
		WingBL = { parent = "WingAL", pivot = Vector3.new(-1.24, 1.48, -0.4), centre = Vector3.new(-1.24, 1.48, -0.4) },
		ThighL = { parent = "Hips", pivot = Vector3.new(-0.32, 1.04, 0.08), centre = Vector3.new(-0.32, 1.04, 0.08) },
		ShinL = { parent = "ThighL", pivot = Vector3.new(-0.36, 0.76, -0.24), centre = Vector3.new(-0.36, 0.76, -0.24) },
		HockL = { parent = "ShinL", pivot = Vector3.new(-0.36, 0.4, 0.16), centre = Vector3.new(-0.36, 0.4, 0.16) },
		FootL = { parent = "HockL", pivot = Vector3.new(-0.36, 0.08, 0), centre = Vector3.new(-0.36, 0.08, 0) },
		WingAR = { parent = "Chest", pivot = Vector3.new(0.4, 1.48, -0.4), centre = Vector3.new(0.4, 1.48, -0.4) },
		WingBR = { parent = "WingAR", pivot = Vector3.new(1.24, 1.48, -0.4), centre = Vector3.new(1.24, 1.48, -0.4) },
		ThighR = { parent = "Hips", pivot = Vector3.new(0.32, 1.04, 0.08), centre = Vector3.new(0.32, 1.04, 0.08) },
		ShinR = { parent = "ThighR", pivot = Vector3.new(0.36, 0.76, -0.24), centre = Vector3.new(0.36, 0.76, -0.24) },
		HockR = { parent = "ShinR", pivot = Vector3.new(0.36, 0.4, 0.16), centre = Vector3.new(0.36, 0.4, 0.16) },
		FootR = { parent = "HockR", pivot = Vector3.new(0.36, 0.08, 0), centre = Vector3.new(0.36, 0.08, 0) },
	},
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.BearRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the bear's bones, in studs from the spot on the ground under it. Generated by roblox/hunting/animals/sculpt.py from bear.py; do not edit.
-- Dependencies: none.
-- Public: Parts (as BoneRig reads them).
return {
	Parts = {
		Hips = { pivot = Vector3.new(0, 3.3, 1.75), centre = Vector3.new(0, 3.3, 1.75) },
		Loin = { parent = "Hips", pivot = Vector3.new(-0, 3.375, 1.15), centre = Vector3.new(-0, 3.375, 1.15) },
		Spine = { parent = "Loin", pivot = Vector3.new(0, 3.45, 0.55), centre = Vector3.new(0, 3.45, 0.55) },
		Chest = { parent = "Spine", pivot = Vector3.new(0, 3.45, -0.65), centre = Vector3.new(0, 3.45, -0.65) },
		Neck = { parent = "Chest", pivot = Vector3.new(0, 3.55, -1.7), centre = Vector3.new(0, 3.55, -1.7) },
		Nape = { parent = "Neck", pivot = Vector3.new(-0, 3.585, -2), centre = Vector3.new(-0, 3.585, -2) },
		Neck2 = { parent = "Nape", pivot = Vector3.new(0, 3.62, -2.3), centre = Vector3.new(0, 3.62, -2.3) },
		Head = { parent = "Neck2", pivot = Vector3.new(0, 3.66, -2.82), centre = Vector3.new(0, 3.66, -2.82) },
		Jaw = { parent = "Head", pivot = Vector3.new(0, 3.26, -3.2), centre = Vector3.new(0, 3.26, -3.2) },
		Tail = { parent = "Hips", pivot = Vector3.new(0, 3.55, 2.85), centre = Vector3.new(0, 3.55, 2.85) },
		BristleC = { parent = "Chest", pivot = Vector3.new(0, 4.7, -0.85), centre = Vector3.new(0, 4.7, -0.85) },
		BristleN = { parent = "Neck", pivot = Vector3.new(0, 4.4, -1.8), centre = Vector3.new(0, 4.4, -1.8) },
		EarL = { parent = "Head", pivot = Vector3.new(-0.46, 4.16, -2.84), centre = Vector3.new(-0.46, 4.16, -2.84) },
		ArmL = { parent = "Chest", pivot = Vector3.new(-0.6, 3, -1.28), centre = Vector3.new(-0.6, 3, -1.28) },
		ForeL = { parent = "ArmL", pivot = Vector3.new(-0.7, 2.06, -0.8), centre = Vector3.new(-0.7, 2.06, -0.8) },
		CannonL = { parent = "ForeL", pivot = Vector3.new(-0.72, 0.74, -1.26), centre = Vector3.new(-0.72, 0.74, -1.26) },
		HoofL = { parent = "CannonL", pivot = Vector3.new(-0.72, 0.28, -1.4), centre = Vector3.new(-0.72, 0.28, -1.4) },
		ThighL = { parent = "Hips", pivot = Vector3.new(-0.5, 2.85, 1.95), centre = Vector3.new(-0.5, 2.85, 1.95) },
		ShinL = { parent = "ThighL", pivot = Vector3.new(-0.68, 1.92, 1.34), centre = Vector3.new(-0.68, 1.92, 1.34) },
		HockL = { parent = "ShinL", pivot = Vector3.new(-0.7, 0.72, 2.05), centre = Vector3.new(-0.7, 0.72, 2.05) },
		FootL = { parent = "HockL", pivot = Vector3.new(-0.72, 0.27, 1.58), centre = Vector3.new(-0.72, 0.27, 1.58) },
		EarR = { parent = "Head", pivot = Vector3.new(0.46, 4.16, -2.84), centre = Vector3.new(0.46, 4.16, -2.84) },
		ArmR = { parent = "Chest", pivot = Vector3.new(0.6, 3, -1.28), centre = Vector3.new(0.6, 3, -1.28) },
		ForeR = { parent = "ArmR", pivot = Vector3.new(0.7, 2.06, -0.8), centre = Vector3.new(0.7, 2.06, -0.8) },
		CannonR = { parent = "ForeR", pivot = Vector3.new(0.72, 0.74, -1.26), centre = Vector3.new(0.72, 0.74, -1.26) },
		HoofR = { parent = "CannonR", pivot = Vector3.new(0.72, 0.28, -1.4), centre = Vector3.new(0.72, 0.28, -1.4) },
		ThighR = { parent = "Hips", pivot = Vector3.new(0.5, 2.85, 1.95), centre = Vector3.new(0.5, 2.85, 1.95) },
		ShinR = { parent = "ThighR", pivot = Vector3.new(0.68, 1.92, 1.34), centre = Vector3.new(0.68, 1.92, 1.34) },
		HockR = { parent = "ShinR", pivot = Vector3.new(0.7, 0.72, 2.05), centre = Vector3.new(0.7, 0.72, 2.05) },
		FootR = { parent = "HockR", pivot = Vector3.new(0.72, 0.27, 1.58), centre = Vector3.new(0.72, 0.27, 1.58) },
		FlankL = { parent = "Spine", pivot = Vector3.new(-0.4, 3.05, 0.55), centre = Vector3.new(-0.4, 3.05, 0.55) },
		FlankR = { parent = "Spine", pivot = Vector3.new(0.4, 3.05, 0.55), centre = Vector3.new(0.4, 3.05, 0.55) },
		LidL = { parent = "Head", pivot = Vector3.new(-0.2, 3.86, -3.12), centre = Vector3.new(-0.2, 3.86, -3.12) },
		LidR = { parent = "Head", pivot = Vector3.new(0.2, 3.86, -3.12), centre = Vector3.new(0.2, 3.86, -3.12) },
	},
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.HuntJuice', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the feel of a hunt (words, sparks, sounds, the count) through the jobs' shared CraftJuice, or a plain stand-in until that is installed.
-- Dependencies: ElysiumUI; ReplicatedStorage.Craft.CraftJuice when it is there. Client only, shows things, decides nothing.
-- Public: word(at, text, kind), sparks(at, kind, n), punch(n), sound(name, speed?, volume?), tally(parent, lines, props) -> seconds, color(kind).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local J = {}
local craft = ReplicatedStorage:FindFirstChild("Craft")
local module = craft and craft:FindFirstChild("CraftJuice")
local CJ: any = nil
if module then
	local ok, res = pcall(require, module)
	if ok then
		CJ = res
		CJ.juiceSkill("Hunting") -- level gains wear the jobs' ring and banner
	end
end

-- the design system keeps green and blue for bars: whatever can be read is ink, a masterwork rose, trouble amber
local KIND = { crit = "Masterwork", miss = "Alarm", soft = "InkSoft" }
local SHARED = { crit = "crit", miss = "miss", soft = "good" } -- the same in CraftJuice's words
function J.color(kind: string?): Color3
	return UI.Color[KIND[kind or ""] or "Ink"] or Color3.fromHex("#D9837B") -- the rose of a masterwork
end
local function still(): boolean return UI.Settings.ReducedMotion == true end

local SOUNDS = {
	tick = "rbxasset://sounds/clickfast.wav", ring = "rbxasset://sounds/electronicpingshort.wav", slam = "rbxasset://sounds/impact_explosion_03.mp3",
	draw = "rbxasset://sounds/unsheath.wav", loose = "rbxasset://sounds/swordslash.wav", step = "rbxasset://sounds/action_footsteps_plastic.mp3",
}
function J.sound(name: string, speed: number?, volume: number?)
	local s = Instance.new("Sound")
	s.SoundId, s.PlaybackSpeed, s.Volume = SOUNDS[name] or "", speed or 1, volume or 0.4
	s.Parent = workspace.CurrentCamera
	s:Play()
	Debris:AddItem(s, 3)
end

function J.word(at: Vector3, text: string, kind: string)
	if CJ then return CJ.judge(at, text, SHARED[kind] or "add") end
	local a = Instance.new("Attachment")
	a.WorldPosition = at
	a.Parent = workspace.Terrain
	local b = UI.new("BillboardGui", { Size = UDim2.fromOffset(240, 44), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 140, Adornee = a, Parent = a })
	local t = UI.text("Damage", text, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = J.color(kind), Parent = b })
	UI.halo(t)
	if not still() then UI.tween(b, 0.8, { StudsOffsetWorldSpace = Vector3.new(0, 2, 0) }) end
	task.delay(0.55, function() UI.tween(t, 0.35, { TextTransparency = 1 }) end)
	Debris:AddItem(a, 1)
end
function J.sparks(at: Vector3, kind: string, n: number) if CJ then CJ.sparks(at, kind, n) end end
function J.punch(n: number) if CJ and not still() then CJ.punch(n) end end

-- the count: one line after the other; returns how long that takes
function J.tally(parent: Instance, lines: { { any } }, props: any): number
	if CJ then
		lines = table.clone(lines)
		for i, l in lines do lines[i] = { l[1], l[2], SHARED[l[3]] or "add" } end
		return (CJ.tally(parent, { lines = lines, position = props.Position, size = props.Size }))
	end
	local panel = UI.new("Frame", { Name = "CraftTally", BackgroundTransparency = 1, Position = props.Position, Size = props.Size, Parent = parent })
	UI.list(panel, 0)
	local gap = still() and 0 or 0.17
	for i, l in lines do
		local row = UI.new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Visible = false, Parent = panel })
		UI.text("HudValue", l[1], { Size = UDim2.new(0.75, 0, 1, 0), TextColor3 = UI.Color.InkSoft, Parent = row })
		UI.text("HudValue", "+" .. tostring(l[2]), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.25, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = J.color(l[3]), Parent = row })
		task.delay(gap * i, function()
			if not row.Parent then return end
			row.Visible = true
			J.sound("tick", 0.9 + i * 0.07, 0.3)
		end)
	end
	return gap * #lines + 0.2
end

return J
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.HuntView', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what a hunt looks like in the world: signs, lines of prints, the bow in the hand, arrows, the moods of an animal.
-- Dependencies: HuntConfig, ObjectPool, CharacterLayers (arm poses), ElysiumUI, QualityService, GrassTrail (optional). Client only.
-- Public: signs(list), lines(from, list, print), cold(i), clear(), hush(on), bow(char, id, draw), arrow(from, to), mood(model, hints), step(dt).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Hunting")
local C = require(Shared:WaitForChild("HuntConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local LAYERS = require(ReplicatedStorage:WaitForChild("CharacterLayers")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local V = {}
local folder = Instance.new("Folder")
folder.Name = "HuntView"
folder.Parent = workspace

---------------------------------------------------------------------------
-- Prints: pressed flat into the earth. A fresh one is dark, sharp and wet with a pale lip; an old one has crumbled and holds leaves
---------------------------------------------------------------------------
local EARTH = { soil = Color3.fromHex("#2c2017"), pit = Color3.fromHex("#17100b"), lip = Color3.fromHex("#a08a66"), wet = Color3.fromHex("#8f9a94"), leaf = { Color3.fromHex("#6d5230"), Color3.fromHex("#7f6a3a") } }
-- toes of each kind of print: { x, z, width, length, turn }, a share of the middle of a mark; round them the damp soil they were pressed into
local MIDDLE = 0.62
local SHAPE = {
	hoof = { { -0.165, -0.02, 0.3, 0.78, 8 }, { 0.165, -0.02, 0.3, 0.78, -8 } },
	paw = { { 0, 0.2, 0.5, 0.4, 0 }, { -0.28, -0.14, 0.19, 0.27, -14 }, { 0, -0.3, 0.19, 0.28, 0 }, { 0.28, -0.14, 0.19, 0.27, 14 } },
	pad = { { -0.18, -0.2, 0.2, 0.48, 0 }, { 0.18, -0.2, 0.2, 0.48, 0 }, { 0, 0.3, 0.19, 0.26, 0 } },
	bird = { { 0, -0.1, 0.11, 0.78, 0 }, { -0.2, -0.16, 0.1, 0.5, -32 }, { 0.2, -0.16, 0.1, 0.5, 32 } },
}
local SOIL = { { 0, 0, 1.5, 1.55, 0 }, { 0.05, -0.05, 1.25, 1.35, 20 }, { -0.04, 0.04, 1.02, 1.15, -15 } }
local LEAVES = { { -0.12, 0.2, 0.3, 0.15, 35 }, { 0.2, -0.16, 0.26, 0.13, -50 } }
local pool = ObjectPool.new(function()
	local p = Instance.new("Part")
	p.Name = "Print"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	local g = UI.new("SurfaceGui", { Name = "Ground", Face = Enum.NormalId.Top, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(96, 96), LightInfluence = 1, MaxDistance = 90, ZIndexBehavior = Enum.ZIndexBehavior.Global, Parent = p })
	local function oval(name: string, z: number)
		local f = UI.new("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, ZIndex = z, Visible = false, Parent = g })
		UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
	end
	for i in SOIL do oval("Soil" .. i, 1) end
	for i = 1, 4 do
		oval("Lip" .. i, 2)
		oval("Pit" .. i, 3)
		oval("Wet" .. i, 4)
	end
	for i in LEAVES do oval("Leaf" .. i, 5) end
	return p
end, 40)

local function lay(f: any, s: { number }?, color: Color3, clear: number, grow: number, dz: number)
	f.Visible = s ~= nil and clear < 1
	if not s then return end
	f.Position, f.Size = UDim2.fromScale(0.5 + s[1] * MIDDLE, 0.5 + (s[2] + dz) * MIDDLE), UDim2.fromScale(s[3] * grow * MIDDLE, s[4] * grow * MIDDLE)
	f.Rotation, f.BackgroundColor3, f.BackgroundTransparency = s[5], color, clear
end
local function shape(p: any, kind: string, fresh: number)
	local toes, g = SHAPE[kind] or SHAPE.paw, p.Ground
	local sharp = fresh > 0.5
	for i, s in SOIL do lay(g["Soil" .. i], s, EARTH.soil, sharp and 0.5 or 0.75, 1, 0) end
	for i = 1, 4 do
		local s = toes[i]
		lay(g["Lip" .. i], s, EARTH.lip, sharp and 0.8 or 0.9, 1.08, 0.05)
		lay(g["Pit" .. i], s, EARTH.pit, sharp and 0.06 or 0.5, sharp and 1 or 1.08, 0)
		lay(g["Wet" .. i], s, EARTH.wet, sharp and 0.84 or 1, 0.3, if s then -0.2 * s[4] else 0) -- a hoof has two toes, a pad three
	end
	for i, s in LEAVES do lay(g["Leaf" .. i], s, EARTH.leaf[i], sharp and 1 or 0.1, 1, 0) end
end

-- the grass thread's module, once it is installed: blades bend round a print, and it knows where none can be left
local trailModule = ReplicatedStorage:FindFirstChild("GrassTrail")
local GRASS: any = trailModule and require(trailModule) or nil
local GRASS_ID = "hunt"

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude
local function put(at: Vector3, yaw: number, kind: string, fresh: number, size: number, bend: boolean?): any
	local ahead = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local cf: CFrame?
	if bend and GRASS and GRASS.print then
		cf = GRASS.print(GRASS_ID, at, ahead, { Width = size * MIDDLE, Seconds = 90, Fresh = fresh })
		if not cf then return nil end -- stone keeps no print
	else
		ground.FilterDescendantsInstances = { folder, workspace:FindFirstChild("Creatures") :: any, game:GetService("Players").LocalPlayer.Character :: any }
		local hit = workspace:Raycast(at + Vector3.new(0, C.View.Ray, 0), Vector3.new(0, -C.View.Ray * 2, 0), ground)
		local pos, up = hit and hit.Position or at, hit and hit.Normal or Vector3.yAxis
		cf = CFrame.lookAt(pos, pos + (ahead - up * ahead:Dot(up)).Unit, up)
	end
	local p = pool:take() :: Part
	p.Size = Vector3.new(size, 0.05, size)
	p.CFrame = (cf :: CFrame) + (cf :: CFrame).UpVector * (C.View.Lift - 0.025) -- clear of the other flat layers on the ground
	shape(p, kind, fresh)
	p.Parent = folder
	return p
end

local shown: { { any } } = {} -- one list per line; before the first line, the sign itself
local beacons: { any } = {} -- the words over the signs you can walk to
local function drop(list: { any }?) for _, p in list or {} do pool:give(p) end end

function V.clear()
	for _, l in shown do drop(l) end
	table.clear(shown)
	if GRASS then GRASS.clear(GRASS_ID) end
	for _, b in beacons do b:Destroy() end
	table.clear(beacons)
end

-- the signs you can walk to (one, or two to choose from): a few prints crossing each other, a word above them, and what makes them different
-- each = { at, yaw, print, name?, fresh?, lasts?, deep?, strange? }
function V.signs(all: { any })
	V.clear()
	for n, s in all do
		local list = {}
		local size = C.View.PrintWide * (s.deep and 1.25 or 1)
		for i = 1, 4 do
			local p = put(s.at + Vector3.new(math.cos(i * 1.9) * 1.3, 0, math.sin(i * 1.9) * 1.3), s.yaw + math.sin(i * 2.4) * 0.5, s.print, 1, size, true)
			if p then table.insert(list, p) end
		end
		if #list == 0 then table.insert(list, put(s.at, s.yaw, s.print, 1, size)) end
		shown[n] = list
		local word = s.fresh and "Fresh prints" or s.strange and "Strange prints" or s.name and s.name .. " prints" or "Prints"
		local why = s.strange and "Nothing you know" or s.deep and "Deeper and older" or nil
		local b = UI.new("BillboardGui", { Size = UDim2.fromOffset(220, 46), StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 150, Adornee = list[1], Parent = folder })
		table.insert(beacons, b)
		UI.halo(UI.text("HudValue", word, { Size = UDim2.new(1, 0, 0, 26), TextXAlignment = Enum.TextXAlignment.Center, Parent = b }))
		if why then UI.halo(UI.text("Small", why, { Position = UDim2.fromOffset(0, 25), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.InkSoft, Parent = b })) end
		if s.lasts then -- so long the animal is still out of breath
			local bar = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 30), Size = UDim2.fromOffset(110, 3), BackgroundColor3 = UI.Color.Ink, BorderSizePixel = 0, Parent = b })
			game:GetService("TweenService"):Create(bar, TweenInfo.new(s.lasts, Enum.EasingStyle.Linear), { Size = UDim2.fromOffset(0, 3) }):Play()
		end
	end
end

-- the lines leading off a sign. The true one is sharp, even and the grass lies bent along it; the others are old and wander
function V.lines(from: Vector3, list: { any }, kind: string)
	V.clear()
	local per = Quality.GetLevel() == 0 and math.ceil(C.View.Prints * 0.6) or C.View.Prints
	for i, l in list do
		local to, crisp = l[1] :: Vector3, l[2] == 1
		local way = (to - from) * Vector3.new(1, 0, 1)
		local dir = way.Unit
		local side, yaw = Vector3.new(-dir.Z, 0, dir.X), math.atan2(-dir.X, -dir.Z)
		local gap, prints = way.Magnitude / (per + 1), {}
		if crisp and GRASS then GRASS.set(GRASS_ID, { from, to }, { Width = 1.2, Seconds = 90 }) end
		for k = 1, per do
			local off = (k % 2 == 0 and 0.45 or -0.45) + (crisp and 0 or math.noise(k * 1.7, i) * 2.2)
			local p = put(from + dir * (gap * k + 1) + side * off, yaw + (crisp and 0 or math.noise(i, k * 2.3) * 1.2), kind, crisp and 1 or 0.3, C.View.PrintWide * (crisp and 1 or 0.85), crisp)
			if p then table.insert(prints, p) end
		end
		shown[i] = prints
	end
end
function V.cold(i: number)
	drop(shown[i])
	shown[i] = {}
end
-- the moment it looks for you: the grass about you stands still, until it feeds again
function V.hush(on: boolean)
	if GRASS and GRASS.hush then GRASS.hush(on and C.View.Hush[1] or 0, C.View.Hush[2]) end
end

---------------------------------------------------------------------------
-- The bow: built from parts, held in the left hand; the arms through CharacterLayers
---------------------------------------------------------------------------
local LOOK = {
	HuntingBow = { limb = "#6e4e33", grip = "#3d2b20", wood = Enum.Material.Wood, long = 1.05 },
	HornBow = { limb = "#cbb08a", grip = "#5b3d2a", wood = Enum.Material.SmoothPlastic, long = 1 },
	TuskBow = { limb = "#e2d6ba", grip = "#33251d", wood = Enum.Material.SmoothPlastic, long = 1.15 },
}
local RAISED = { LS = { 82, 0, -18 }, LE = { 6, 0, 0 }, LW = { -4, 0, 0 }, RS = { 62, 0, -32 }, RE = { 70, 0, 0 }, W = { 0, -24, 0 }, N = { 0, 20, 0 } }
local DRAWN = { LS = { 90, 0, -14 }, LE = { 2, 0, 0 }, LW = { -4, 0, 0 }, RS = { 88, 0, 34 }, RE = { 128, 0, 0 }, W = { 0, -42, 0 }, N = { 0, 38, 0 } }
local KEYS = { "LS", "LE", "LW", "RS", "RE", "W", "N" }

local bows: { [Model]: any } = {}
local function bit(m: Model, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.Parent = m
	return p
end
function V.build(id: string): (Model, { Part })
	local look = LOOK[id] or LOOK.HuntingBow
	local m = Instance.new("Model")
	m.Name = "HuntBow"
	local limb, grip = Color3.fromHex(look.limb), Color3.fromHex(look.grip)
	local hold = bit(m, Vector3.new(0.2, 0.7, 0.26), CFrame.new(), grip, Enum.Material.Leather)
	m.PrimaryPart = hold
	for _, s in { 1, -1 } do -- two limbs of three pieces, bending back to the string (+Z = towards the archer)
		local at = CFrame.new(0, 0.3 * s, 0)
		for k = 1, 3 do
			local len = 0.62 * look.long
			at *= CFrame.Angles(math.rad((k == 1 and 14 or k == 2 and 16 or -24) * s), 0, 0)
			bit(m, Vector3.new(0.18 - k * 0.025, len + 0.06, 0.16 - k * 0.025), at * CFrame.new(0, len / 2 * s, 0), limb, look.wood)
			at *= CFrame.new(0, len * s, 0)
		end
		m:SetAttribute(s == 1 and "Top" or "Low", at.Position)
	end
	local cords = {}
	for i = 1, 2 do cords[i] = bit(m, Vector3.new(0.03, 1, 0.03), CFrame.new(), Color3.fromHex("#d9ccb0"), Enum.Material.Fabric) end
	cords[3] = bit(m, Vector3.new(0.06, 0.06, 2.3), CFrame.new(), Color3.fromHex("#8a6a48"), Enum.Material.Wood) -- the arrow
	return m, cords
end
local function weld(hand: BasePart, m: Model): { Weld }
	local root, welds = m.PrimaryPart :: BasePart, {}
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local w = Instance.new("Weld")
			w.Part0, w.Part1 = p == root and hand or root, p
			w.C0 = p == root and CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0) or root.CFrame:ToObjectSpace(p.CFrame)
			w.Parent = p
			table.insert(welds, w)
		end
	end
	return welds
end

-- id = nil puts it away; draw = nil, or the server time the draw began
function V.bow(char: Model, id: string?, draw: number?)
	local b = bows[char]
	if b and not b.gone and b.id ~= id then
		b.model:Destroy()
		for _, p in b.hidden do p.LocalTransparencyModifier = 0 end
		b.gone, b.model = true, nil
	end
	if not id then return end
	if not b or b.gone then
		local hand = char:FindFirstChild("LeftHand") :: BasePart?
		if not hand then return end
		local m, cords = V.build(id)
		weld(hand, m)
		m.Parent = char
		b = { id = id, model = m, cords = cords, w = b and b.w or 0, pull = 0, hidden = {} }
		for _, name in { "EquippedWeapon", "OffHandWeapon" } do -- what was in the hands waits out of sight
			local held = char:FindFirstChild(name)
			if held and held:GetAttribute("OffHand") ~= "sheath" then
				for _, d in held:GetDescendants() do if d:IsA("BasePart") then table.insert(b.hidden, d) end end
			end
		end
		bows[char] = b
	end
	if b.draw and not draw then b.empty = os.clock() + C.Bow.Cooldown * 0.6 end
	b.draw = draw
end

local function string_(b: any)
	local m = b.model
	local top, low = m:GetAttribute("Top") :: Vector3, m:GetAttribute("Low") :: Vector3
	local nock = Vector3.new(0, 0, top.Z + b.pull * 1.25)
	for i, tip in { top, low } do
		local cord = b.cords[i] :: BasePart
		local mid, len = (tip + nock) / 2, (tip - nock).Magnitude
		cord.Size = Vector3.new(0.03, len, 0.03)
		local w = cord:FindFirstChildOfClass("Weld") :: Weld
		w.C0 = CFrame.lookAt(mid, tip) * CFrame.Angles(math.rad(90), 0, 0)
	end
	local arrow = b.cords[3]
	arrow.Transparency = (b.empty or 0) > os.clock() and 1 or 0; -- an arrow always lies ready, but for the breath after a shot
	(arrow:FindFirstChildOfClass("Weld") :: Weld).C0 = CFrame.new(0.12, 0, nock.Z - 1.15)
end

local flying: { any } = {}
local arrows = ObjectPool.new(function() return bit(Instance.new("Model"), Vector3.new(0.08, 0.08, 2.4), CFrame.new(), Color3.fromHex("#8a6a48"), Enum.Material.Wood) end, 8)
function V.arrow(from: Vector3, to: Vector3)
	if #flying >= 8 or (to - from).Magnitude < 1 then return end
	local p = arrows:take()
	p.Anchored = true
	p.Parent = folder
	table.insert(flying, { part = p, from = from, to = to, at = 0, lasts = (to - from).Magnitude / C.Bow.Arrow })
end

---------------------------------------------------------------------------
-- Moods: one word over an animal that is being stalked
---------------------------------------------------------------------------
local moods: { [Model]: any } = {}
local WORDS = { feed = { "Walk", "InkSoft" }, rise = { "Stand still", "Alarm" }, listen = { "Stand still", "Alarm" } }
function V.mood(model: Model, show: boolean)
	local mood = show and model:GetAttribute("Mood") or nil
	local word = mood and WORDS[mood]
	local g = moods[model]
	if not word then
		if g then g.gui:Destroy() moods[model] = nil end
		return
	end
	if not g then
		local gui = UI.new("BillboardGui", { Size = UDim2.fromOffset(160, 26), StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 110, Adornee = model.PrimaryPart, Parent = folder })
		local t = UI.text("HudValue", "", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = gui })
		UI.halo(t)
		g = { gui = gui, text = t }
		moods[model] = g
	end
	g.text.Text, g.text.TextColor3 = word[1], UI.Color[word[2]]
end

---------------------------------------------------------------------------
-- Each frame: only what is in a hand or in the air
---------------------------------------------------------------------------
function V.step(dt: number)
	local ease = 1 - math.exp(-14 * dt)
	for char, b in bows do
		b.w += ((b.gone and 0 or 1) - b.w) * ease
		b.pull += ((b.draw and not b.gone and 1 or 0) - b.pull) * (b.draw and 1 - math.exp(-6 * dt) or ease)
		local s = LAYERS.get(char)
		if not char.Parent or (b.gone and b.w < 0.02) then
			for _, k in KEYS do s.overW[k], s.over[k] = nil, nil end
			bows[char] = nil
			continue
		end
		for _, k in KEYS do
			local a, z = (RAISED :: any)[k], (DRAWN :: any)[k]
			local o = s.over[k] or { 0, 0, 0 }
			for i = 1, 3 do o[i] = a[i] + (z[i] - a[i]) * b.pull end
			s.over[k], s.overW[k] = o, b.w
		end
		if b.model then
			string_(b)
			for _, p in b.hidden do p.LocalTransparencyModifier = 1 end
		end
	end
	for i = #flying, 1, -1 do
		local f = flying[i]
		f.at += dt / f.lasts
		if f.at >= 1 then
			arrows:give(f.part)
			table.remove(flying, i)
		else
			f.part.CFrame = CFrame.lookAt(f.from:Lerp(f.to, f.at), f.to)
		end
	end
	for model in moods do if not model.Parent then V.mood(model, false) end end
end

return V
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.HuntHud', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the flat half of a hunt: what the trail told you, the ring of the bow, the seam, the count, the journal.
-- Dependencies: HuntConfig, HuntRules, HuntJuice, ElysiumUI, Skills.SkillData (names). Client only; the server sends every result.
-- Public: told(data), say(text, kind), gone(), ring(state), seam(view, name), cut(word, i), seamEnd(), count(data), setBook(data), openBook(), closeBook(), touch(on, down, up).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Hunting")
local C = require(Shared:WaitForChild("HuntConfig")) :: any
local R = require(Shared:WaitForChild("HuntRules")) :: any
local J = require(Shared:WaitForChild("HuntJuice")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local K = (require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillData")) :: any).K
local Col = UI.Color
local CENTER = Enum.TextXAlignment.Center

local Hud = { onSwap = nil :: (() -> ())?, green = true } -- green: one of the first hunts, which are told what to do
local root = UI.screen("HuntHUD", 6)

---------------------------------------------------------------------------
-- What the trail told you: one line and a small one, high on the screen, no panel
---------------------------------------------------------------------------
local top = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 96), Size = UDim2.fromOffset(520, 64), BackgroundTransparency = 1, Visible = false, Parent = root })
local steps = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(0, 6), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Parent = top })
UI.list(steps, 5, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
local title = UI.text("CardTitle", "", { Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 24), TextXAlignment = CENTER, Parent = top })
local under = UI.text("Small", "", { Position = UDim2.fromOffset(0, 37), Size = UDim2.new(1, 0, 0, 20), TextXAlignment = CENTER, Parent = top })
UI.halo(title)
UI.halo(under)
local dots = {}
for i = 1, C.Trail.CoatSigns do dots[i] = UI.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(22, 3), BorderSizePixel = 0, Parent = steps }) end

local function stepsTo(i: number, need: number)
	for k, d in dots do
		d.Visible = k <= need
		d.BackgroundColor3 = k <= i and Col.Ink or Col.InkFaint
		d.BackgroundTransparency = k <= i and 0 or 0.5
	end
end
-- what is told goes again by itself: the trail is on the ground, not on the screen
local shownAt = 0
local function show()
	shownAt = os.clock()
	top.Visible = true
	local mark = shownAt
	task.delay(C.View.Told, function() if shownAt == mark then top.Visible = false end end)
end
function Hud.told(d: any)
	show()
	Hud.green = d.new == true
	under.TextColor3 = Col.InkSoft
	stepsTo(d.i, d.need)
	local parts = {}
	if d.kg then table.insert(parts, ("%s kg"):format(tostring(d.kg)) .. (d.large and ", a large one" or "")) end
	if d.coat then table.insert(parts, d.coat .. " hair on a thorn") end
	title.Text = d.name .. (#parts > 0 and "  ·  " .. table.concat(parts, "  ·  ") or "")
	title.TextColor3 = d.coat and J.color("crit") or Col.Ink
	under.Text = d.sign .. (not d.lines and ". It is close now." or d.new and ". Follow the sharper prints." or "")
end
function Hud.say(text: string, kind: string?)
	show()
	under.Text = text
	under.TextColor3 = kind and J.color(kind) or Col.InkSoft
end
function Hud.gone()
	local mark = shownAt
	task.delay(2.5, function() if shownAt == mark then top.Visible = false end end)
end

---------------------------------------------------------------------------
-- The ring of the bow: it closes on the point; let go as it meets the inner circle
---------------------------------------------------------------------------
local INNER = 30
local function circle(size: number, color: Color3, thick: number): (Frame, UIStroke)
	local f = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Visible = false, Parent = root })
	UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
	return f, UI.new("UIStroke", { Color = color, Thickness = thick, Parent = f })
end
local goal, goalLine = circle(INNER, Col.Ink, 2)
local closing, closingLine = circle(INNER, Col.InkSoft, 2)
-- s = nil, or { at = Vector2 (pixels), held = seconds or nil, window = seconds or nil (an animal under the aim) }
function Hud.ring(s: any)
	goal.Visible = s ~= nil
	closing.Visible = s ~= nil and s.held ~= nil
	if not s then return end
	local scale = root.AbsoluteSize.X > 0 and root.Size.X.Scale or 1
	local at = UDim2.fromOffset(s.at.X * scale, s.at.Y * scale)
	goal.Position, closing.Position = at, at
	goalLine.Color = s.window and Col.Verdigris or Col.Ink
	goalLine.Thickness = s.window and math.clamp(s.window * 40, 2, 9) or 2 -- the band is as wide as the time you have
	if not s.held then return end
	local P = C.Bow.Period
	local left = P - (s.held % P)
	if s.held >= P and s.held % P < 0.12 then left = -(s.held % P) end -- a breath past the close it is still shown closed
	closing.Size = UDim2.fromOffset(INNER + math.max(0, left) / P * 90, INNER + math.max(0, left) / P * 90)
	closingLine.Color = s.window and math.abs(left) <= s.window and Col.Verdigris or Col.InkSoft
end

---------------------------------------------------------------------------
-- The seam: a drawn line with five points; the knife runs along it
---------------------------------------------------------------------------
local WIDE = 340
local seamBox = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.84), Size = UDim2.fromOffset(WIDE, 60), BackgroundTransparency = 1, Visible = false, Parent = root })
UI.new("Frame", { Position = UDim2.new(0, 0, 0.5, -1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Col.InkFaint, BorderSizePixel = 0, Parent = seamBox })
local hint = UI.text("HudLabel", "", { Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = CENTER, Parent = seamBox })
UI.halo(hint)
local points, bands = {}, {}
for i = 1, C.Seam.Points do
	bands[i] = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Col.Ink, BackgroundTransparency = 0.75, BorderSizePixel = 0, Parent = seamBox })
	points[i] = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(9, 9), Rotation = 45, BorderSizePixel = 0, Parent = seamBox })
end
local knife = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(3, 34), BackgroundColor3 = Col.Ink, BorderSizePixel = 0, Parent = seamBox })
local seam: any = nil
function Hud.seam(view: any)
	seam = view
	seamBox.Visible = true
	hint.Visible = Hud.green
	hint.Text = UI.styleText("HudLabel", UI.isTouch() and "Tap on each point" or "Press on each point")
	for i, p in points do
		local at = UDim2.fromScale(view.points[i] / view.n, 0.5) -- every species has its own rhythm
		p.Position, bands[i].Position = at, at
		p.BackgroundColor3, p.Size = Col.InkSoft, UDim2.fromOffset(9, 9)
		bands[i].Size = UDim2.fromOffset(view.window * 2 / view.beat * WIDE / view.n, 18)
	end
end
function Hud.cut(word: string, i: number)
	local p = points[i]
	if not p then return end
	p.BackgroundColor3 = word == "clean" and Col.Verdigris or word == "hit" and Col.Ink or Col.Alarm
	if word ~= "miss" then p.Size = UDim2.fromOffset(15, 15) UI.tween(p, 0.2, { Size = UDim2.fromOffset(11, 11) }) end
end
function Hud.seamEnd()
	seam = nil
	seamBox.Visible = false
end
function Hud.step()
	if not seam then return end
	local x = (workspace:GetServerTimeNow() - seam.t0) / (seam.beat * seam.n)
	knife.Position = UDim2.fromScale(math.clamp(x, 0, 1.03), 0.5)
end

---------------------------------------------------------------------------
-- The count
---------------------------------------------------------------------------
local WHEN = { any = "at any hour", dawn = "at dawn", dusk = "at dusk", night = "by night", rain = "in the rain", fog = "in fog", fullmoon = "under a full moon" }
-- what hunters say of a species' rarest coat: 1 a rumour, 2 its tracks, 3 it has been seen and walks at its hour
function Hud.tale(id: string, stage: number): string
	local coats = C.Species[id].coats
	local c = coats[#coats]
	local name = c[2] .. " " .. K.Creatures[id].name
	if stage >= 3 then return ("The %s has been seen. It walks %s."):format(name, WHEN[c[5]]) end
	return (stage == 2 and "Tracks of a %s were found. Keep hunting its kind." or "Hunters speak of a %s."):format(name)
end
local card: any = nil
function Hud.count(d: any)
	Hud.seamEnd() -- the seam is off the screen before the count comes
	if card then card:Destroy() end
	local rows = #d.lines
	local panel = UI.panel({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -UI.Size.HudMargin, 0.5, 0), Size = UDim2.fromOffset(280, 134 + rows * 20 + (d.asked and 20 or 0)), Parent = root }, { plate = true })
	card = panel
	UI.topRule(panel, d.coat and J.color("crit") or nil)
	UI.text("CardTitle", d.name, { Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 22), Parent = panel })
	local notes = { tostring(d.kg) .. " kg" }
	if d.record then table.insert(notes, "your largest") end
	if d.tale then task.delay(1.5, Hud.say, Hud.tale(d.tale[1], d.tale[2])) end
	if d.coat then table.insert(notes, d.coat .. " coat" .. (d.fresh and ", new in your journal" or "")) end
	UI.text("Small", table.concat(notes, "  ·  "), { Position = UDim2.fromOffset(16, 34), Size = UDim2.new(1, -32, 0, 18), TextColor3 = (d.record or d.fresh) and Col.Ink or Col.InkSoft, Parent = panel })
	local lasts = J.tally(panel, d.lines, { Position = UDim2.fromOffset(16, 60), Size = UDim2.new(1, -32, 0, rows * 20) })
	task.delay(lasts, function()
		if panel ~= card then return end
		local y = 68 + rows * 20
		UI.grade(d.grade, { Position = UDim2.fromOffset(16, y), Size = UDim2.new(0.6, 0, 0, 16), Parent = panel }, { reveal = true })
		UI.text("HudValue", tostring(d.total), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, y), Size = UDim2.fromOffset(60, 16), TextXAlignment = Enum.TextXAlignment.Right, Parent = panel })
		if d.prime > 0 then UI.text("Small", d.prime == 1 and "1 prime hide" or d.prime .. " prime hides", { Position = UDim2.fromOffset(16, y + 20), Size = UDim2.new(1, -32, 0, 18), TextColor3 = Col.Ink, Parent = panel }) end
		if d.asked then UI.text("Small", "Asked for, and brought in", { Position = UDim2.fromOffset(16, y + 40), Size = UDim2.new(1, -32, 0, 18), TextColor3 = Col.Ink, Parent = panel }) end
		if d.xp > 0 then UI.text("HudValue", ("+%d Hunting"):format(d.xp), { Position = UDim2.new(0, 16, 1, -26), Size = UDim2.new(1, -32, 0, 16), TextColor3 = Col.InkSoft, Parent = panel }) end
		J.sound(d.grade == "masterwork" and "slam" or "ring", 1, 0.35)
	end)
	task.delay(lasts + 4, function()
		if panel ~= card then return end
		card = nil
		panel:Destroy()
	end)
end

---------------------------------------------------------------------------
-- The journal
---------------------------------------------------------------------------
local data: any = nil
local page: any = nil
function Hud.closeBook()
	if not page then return end
	page:Destroy()
	page = nil
	UI.setOverlay("HuntJournal", nil)
end
local function outNow(id: string, i: number): boolean
	for _, o in data.out or {} do if o[1] == id and o[2] == i then return true end end
	return false
end
-- a book is paper: the light sheet of the design system (UI.Vellum), ink on it, no colour but the coats' own
local P = UI.Vellum
local function write(kind: string, text: string, props: any): TextLabel
	props.TextColor3 = props.TextColor3 or P.Ink
	return UI.text(kind, text, props)
end
local function press(text: string, run: () -> (), props: any): TextButton
	local b = UI.new("TextButton", { AutoButtonColor = true, BackgroundColor3 = P.Surface2, BorderSizePixel = 0, FontFace = UI.Font.LabelBold, TextSize = 12, TextColor3 = P.Ink, Text = string.upper(text) })
	for k, v in props do b[k] = v end
	UI.corner(b, UI.Radius)
	UI.stroke(b, P.InkFaint)
	b.Activated:Connect(run)
	return b
end
function Hud.openBook()
	Hud.closeBook()
	if not data then return end
	page = UI.panel({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0), Size = UDim2.fromOffset(460, 622), BackgroundColor3 = P.Bg, Parent = root })
	for _, line in page:GetChildren() do if line:IsA("UIStroke") then line.Color = P.Rule end end
	UI.topRule(page, P.Wine)
	UI.setOverlay("HuntJournal", true)
	write("WindowTitle", "Hunter's journal", { Position = UDim2.fromOffset(24, 18), Size = UDim2.new(1, -48, 0, 30), Parent = page })
	write("Eyebrow", "Asked for now", { Position = UDim2.fromOffset(24, 58), Size = UDim2.new(1, -48, 0, 14), TextColor3 = P.InkSoft, Parent = page })
	write("CardTitle", data.ask or "Nothing yet", { Position = UDim2.fromOffset(24, 74), Size = UDim2.new(1, -190, 0, 24), TextWrapped = true, Parent = page })
	local swap = press(data.swap > 0 and ("In %d min"):format(math.ceil(data.swap / 60)) or "Ask for another", function() if data.swap <= 0 and Hud.onSwap then Hud.onSwap() end end, { Position = UDim2.new(1, -154, 0, 64), Size = UDim2.fromOffset(130, 38), Parent = page })
	write("Small", ("Brought in: %d  ·  Chain of clean hunts: %d of %d"):format(data.asks, data.chain, C.Count.ChainMost), { Position = UDim2.fromOffset(24, 104), Size = UDim2.new(1, -48, 0, 18), TextColor3 = P.InkSoft, Parent = page })
	UI.divider({ Position = UDim2.fromOffset(24, 125), Size = UDim2.new(1, -48, 0, 9), Parent = page }, { color = P.Rule })
	write("Small", data.tale and Hud.tale(data.tale[1], data.tale[2]) or "Rare coats, and when they show themselves", { Position = UDim2.fromOffset(24, 136), Size = UDim2.new(1, -48, 0, 18), TextColor3 = P.InkSoft, Parent = page })
	for n, id in K.CreatureOrder do
		local sp, e = C.Species[id], data.kinds[id]
		if not sp then continue end
		local row = UI.new("Frame", { Position = UDim2.fromOffset(24, 108 + n * 54), Size = UDim2.new(1, -48, 0, 50), BackgroundTransparency = 1, Parent = page })
		write("CardTitle", K.Creatures[id].name, { Size = UDim2.new(0.5, 0, 0, 22), TextColor3 = e and P.Ink or P.InkFaint, Parent = row })
		write("Small", e and ("%d taken  ·  largest %s kg"):format(e.n, tostring(e.best)) or "Not taken yet", { Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.5, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = P.InkSoft, Parent = row })
		for i, c in sp.coats do
			local has, out = R.hasCoat(e, i), outNow(id, i)
			local cell = UI.new("Frame", { Position = UDim2.new((i - 1) / 3, 0, 0, 24), Size = UDim2.new(1 / 3, -6, 0, 20), BackgroundTransparency = 1, Parent = row })
			local chip = UI.new("Frame", { Position = UDim2.fromOffset(0, 4), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = has and Color3.fromHex(c[3]) or P.Surface2, BorderSizePixel = 0, Parent = cell })
			UI.stroke(chip, (has or out) and P.Ink or P.InkFaint)
			write("Flag", has and c[2] or (c[5] == "any" and "any hour" or WHEN[c[5]]) .. (out and ", now" or ""), { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -18, 1, 0), TextColor3 = (has or out) and P.Ink or P.InkFaint, Parent = cell })
		end
	end
	press("Close", Hud.closeBook, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(140, 36), Parent = page })
	UI.select(swap)
end
function Hud.setBook(d: any)
	if not d then return end
	data = d
	if page then Hud.openBook() end
end

---------------------------------------------------------------------------
-- Touch: one large button, for the draw and for the seam
---------------------------------------------------------------------------
local thumb: any = nil
function Hud.touch(text: string?, down: (() -> ())?, up: (() -> ())?)
	if thumb then thumb:Destroy() thumb = nil end
	if not (text and down and UI.isTouch()) then return end
	thumb = UI.button(text, nil, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -150, 1, -210), Size = UDim2.fromOffset(104, 104), Parent = root }, "primary")
	thumb.InputBegan:Connect(function(i: InputObject) if i.UserInputType == Enum.UserInputType.Touch then down() end end)
	thumb.InputEnded:Connect(function(i: InputObject) if up and i.UserInputType == Enum.UserInputType.Touch then up() end end)
end

return Hud
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Hunting.BeastView', class = 'ModuleScript', source = [=[
--!strict
--!native
--!optimize 2
-- Purpose: dresses an animal to hunt in its sculpted body and moves it (BeastMotion, a bird by BirdMotion); the block body the server built stays below, out of sight.
-- Dependencies: BeastMotion, BirdMotion, <Animal>Rig, the creature base (BoneRig, MotionMath, CreatureMeshes), ReplicatedStorage.Creatures.Hunt<Animal> (install_hunt_animals.lua). Client only.
-- Public: animate(model, state, dt) -> true when this animal is ours to move; false = the block body moves as before (no body filed, or the base is not in).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Hunting")
local V3, FLAT = Vector3.new, Vector3.new(1, 0, 1)

local CFG = {
	Full = 55, Half = 120, -- studs: every frame, every second frame, beyond that every fourth
	Ground = 45, -- studs: nearer than this each hoof asks for its own ground
	Reach = 2.5, -- studs a hoof goes up or down to find it
	Look = 0.4, Eye = 110, Angry = 4, -- seconds between two looks for who it listens to, and how far it sees; how long it stays angry after a blow
}
local WEARS: { [string]: string } = { MoonmarkedWolf = "Wolf" } -- who wears another's body (its own coat and size)
local EXTRA: { [string]: string } = { MoonmarkedWolf = "Mane" } -- and a piece of its own on it
local M = {}
local parts: any = nil -- the modules, once; false when the creature base is missing
local function load_(): any
	if parts ~= nil then return parts end
	local ok, res = pcall(function()
		for _, name in { "BoneRig", "MotionMath", "CreatureMeshes", "CreatureEyeLights" } do assert(ReplicatedStorage:FindFirstChild(name), name) end
		local moves = {} -- by animal: who moves it
		for _, name in { "BeastMotion", "BirdMotion" } do
			local B = require(Shared:WaitForChild(name) :: any) :: any
			for id in B.Kinds do moves[id] = B end
		end
		return { moves = moves, MESH = require(ReplicatedStorage:FindFirstChild("CreatureMeshes") :: any) :: any, rigs = {} }
	end)
	parts = ok and res or false
	return parts
end
local function rigOf(P: any, id: string): any
	if P.rigs[id] == nil then
		local m = Shared:FindFirstChild(id .. "Rig")
		P.rigs[id] = m and (require(m) :: any).Parts or false
	end
	return P.rigs[id]
end

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
local function exclude() -- people and animals are no ground
	local out: { Instance } = {}
	for _, name in { "Creatures", "HuntView" } do
		local f = workspace:FindFirstChild(name)
		if f then table.insert(out, f) end
	end
	for _, p in Players:GetPlayers() do if p.Character then table.insert(out, p.Character) end end
	rays.FilterDescendantsInstances = out
end

local function dress(model: Model, root: BasePart): any
	local who = model:GetAttribute("CreatureId") :: string
	local id = WEARS[who] or who
	local P = load_()
	local folder = ReplicatedStorage:FindFirstChild("Creatures")
	local template = folder and folder:FindFirstChild("Hunt" .. tostring(id))
	local rig = P and template and P.moves[id] and rigOf(P, id)
	local hum, body = model:FindFirstChildOfClass("Humanoid"), model:FindFirstChild("Body") :: BasePart?
	if not (rig and hum and body) then return false end
	local skills = ReplicatedStorage:FindFirstChild("Skills")
	local config = skills and skills:FindFirstChild("SkillConfig")
	local def = config and (require(config) :: any).Creatures[who]
	local size = root.Size.Z / (template:GetAttribute("Long") :: number) -- this animal against the one that was sculpted
	local skin = template:Clone() :: Model
	skin.Name = "Skin"
	skin:ScaleTo(size)
	for _, piece in skin:GetChildren() do
		if not piece:IsA("BasePart") then continue end
		local shape = piece:GetAttribute("Shape")
		if shape and shape ~= EXTRA[who] then
			piece:Destroy()
			continue
		end
		local rest = piece:GetAttribute("Rest") :: CFrame
		piece:SetAttribute("Rest", rest.Rotation + rest.Position * size)
		piece.Color, piece.Anchored = if shape then body.Color:Lerp(Color3.new(1, 1, 1), 0.1) else body.Color, false -- its coat: the picture is clear where there is only hair
		local weld = Instance.new("Weld")
		weld.Name, weld.Part0, weld.Part1, weld.Parent = "ToRoot", root, piece, piece
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
	end
	skin.Parent = model
	local st: any = {
		id = id, size = size, hum = hum, under = hum.HipHeight + root.Size.Y / 2, root = root, skin = skin, P = P,
		B = P.moves[id], motion = P.moves[id].new(rig, id, math.random(1, 9999)), view = P.MESH.new(skin, rig, 0), wait = 0, owed = 0, since = 0, attack = def and def.attack, calm = 99, hp = hum.Health, look = 0, pose = {},
	}
	model.Destroying:Connect(function() P.MESH.drop(st.view) end)
	return st
end

-- whom it listens to: the nearest person; where that is, seen from it
local function watched(st: any, at: CFrame): Vector3?
	local best: Vector3?, far = nil, CFG.Eye
	for _, p in Players:GetPlayers() do
		local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
		local d = head and (head.Position - at.Position).Magnitude or far
		if head and d < far then best, far = head.Position, d end
	end
	return best
end

-- the earth its hoof throws back, or its snout throws up: one emitter that never runs by itself
local function throw(st: any, where: Vector3, many: number)
	if not st.earth then
		local at = Instance.new("Attachment")
		at.Name = "Scrape"
		local e = Instance.new("ParticleEmitter")
		e.Name, e.Enabled, e.Texture = "Earth", false, "rbxasset://textures/particles/smoke_main.dds"
		e.Color, e.LightInfluence = ColorSequence.new(Color3.fromRGB(74, 58, 42)), 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0.16) }) -- clods, not smoke
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(0.45, 0.75), NumberRange.new(5, 9), Vector2.new(18, 18)
		e.Acceleration, e.EmissionDirection, e.Parent = V3(0, -22, 0), Enum.NormalId.Back, at
		at.Parent = st.root
		st.earth, st.spot = e, at
	end
	st.spot.Position = where
	st.earth:Emit(many)
end

local function move(model: Model, st: any, dt: number, dist: number)
	local root, size = st.root :: BasePart, st.size
	local dead = model:GetAttribute("Corpse") ~= nil or st.hum.Health <= 0
	local cf = root.CFrame
	local at: CFrame
	if dead then
		if not st.dead then
			st.dead = st.at and 0 or 30 -- seen falling, or found lying
			local way = cf.LookVector * FLAT
			local from = st.at and watched(st, st.at) -- it goes down on the side away from whoever brought it down
			st.fall = from and (if st.at:PointToObjectSpace(from).X > 0 then 1 else -1) or nil
			st.at = st.at or CFrame.lookAlong(cf.Position - V3(0, root.Size.X / 2, 0), way.Magnitude > 0.1 and way or Vector3.zAxis)
		end
		st.dead += dt
		at = st.at
		if st.dead > 6 and st.lies then return st.P.MESH.place(st.view, root, at) end -- it lies still: nothing left to work out
		st.lies = st.dead > 6
	else
		local way = cf.LookVector * FLAT
		at = CFrame.lookAlong(cf.Position - V3(0, st.under, 0), way.Magnitude > 0.1 and way or Vector3.zAxis)
		st.at = at
	end
	local mood = model:GetAttribute("Mood")
	st.since = mood == st.mood and st.since + dt or 0
	st.mood = mood
	if st.hum.Health < st.hp - 0.5 then st.hurt = 0 elseif st.hurt then st.hurt = st.hurt < 1 and st.hurt + dt or nil end
	st.hp = st.hum.Health
	-- its blow: the server says when it winds up; the numbers are those the server strikes with
	local fights = model:GetAttribute("CombatState")
	if st.attack and fights == "windup" and st.fights ~= "windup" then st.blow, st.calm = 0, 0
	elseif st.blow then st.blow = fights ~= "stunned" and fights ~= "downed" and st.blow < st.attack.Windup + st.attack.Recovery + 0.3 and -- the last steps back
			 st.blow + dt or nil end
	st.fights = fights
	st.calm += dt
	local temper = not dead and model:GetAttribute("Temper") or nil
	if temper then st.calm = 0 end
	st.look -= dt
	if st.look <= 0 then
		st.look = CFG.Look
		exclude()
		st.sees = (temper or mood and mood ~= "feed") and watched(st, at) or nil
	elseif mood == "rise" and not st.sees then st.sees = watched(st, at) end
	local v = dead and Vector3.zero or root.AssemblyLinearVelocity * FLAT
	local speed = v.Magnitude
	local here = CFrame.new(at.Position / size) * at.Rotation -- worked out at the size it was sculpted in
	local pose, lift = st.B.update(st.motion, dt, {
		at = here, speed = speed / size, mood = not dead and mood or nil, since = st.since, hurt = st.hurt,
		angry = st.calm < CFG.Angry, warn = temper == "warn", blow = not dead and st.blow or nil, hit = st.attack and st.attack.Windup, over = st.attack and st.attack.Windup + st.attack.Recovery,
		dead = dead and math.max(st.dead, 1e-3) or nil, fall = st.fall,
		way = speed > 0.6 and at:VectorToObjectSpace(v.Unit) or nil,
		look = st.sees and here:PointToObjectSpace(st.sees / size) or nil,
		ground = dist < CFG.Ground and function(w: Vector3): number
			local hit = workspace:Raycast(V3(w.X * size, at.Y + CFG.Reach, w.Z * size), V3(0, -CFG.Reach * 2, 0), rays)
			return (hit and hit.Position.Y or at.Y) / size
		end or nil,
	})
	if dist < CFG.Full and not dead then
		local digs = st.motion.digs or 0
		if st.motion.scraped then
			local hoof = st.motion.feet.FR.home
			if st.motion.stomps then -- both forepaws, and ahead of them
				for _, s in { -1.4, 1.4 } do throw(st, V3(hoof.X * s * size, 0.1 - st.under, (hoof.Z - 0.6) * size), 12) end
			else throw(st, V3(hoof.X * size, 0.1 - st.under, (hoof.Z + 0.35) * size), 7) end
		elseif digs > 0 and (digs > (st.dug or 0) or st.motion.t > (st.digAt or 0)) then
			local snout = st.motion.rig.world.Head * V3(0, -0.1, -0.9)
			throw(st, V3(snout.X * size, 0.1 - st.under, snout.Z * size), if digs > (st.dug or 0) then 4 * digs else 2)
			st.digAt = st.motion.t + 0.12
		end
		st.dug = digs
	end
	for name, turn in pose do st.pose[name] = size == 1 and turn or turn.Rotation + turn.Position * size end
	st.P.MESH.pose(st.view, st.pose)
	st.P.MESH.place(st.view, root, at * (lift.Rotation + lift.Position * size))
end

-- called every frame for each animal near (SkillsClient, through CreatureModels.animate)
function M.animate(model: Model, state: any, dt: number): boolean
	local st = state.beast
	if st == false then return false end
	local root = model.PrimaryPart
	if not root then return false end
	if not st then
		st = dress(model, root)
		state.beast = st
		if not st then return false end
	end
	local dist = (workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude
	st.owed += dt
	st.wait -= 1
	if st.wait > 0 then return true end
	st.wait = dist < CFG.Full and 1 or dist < CFG.Half and 2 or 4
	local step = math.min(st.owed, 0.1)
	st.owed = 0
	st.P.MESH.choose(st.view, dist)
	move(model, st, step, dist)
	return true
end

return M
]=] })
table.insert(NEW, { path = 'ServerScriptService.HuntService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the hunt on the server: trails, animals that listen, the hunting bow (animals only), the seam, the count, the journal.
-- Dependencies: HuntConfig, HuntRules, WorldTime; HuntingService (spawning, corpses, skinning) calls it through lines marked [ElysiumHunt].
-- Public: init(H, S), raise(player, def), request(player, what, a), admin(player, species?, coat?), and for HuntingService only:
--         quarry, dress, born, minds, temper, hurt, fell, seam, most, finish.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Hunting")
local C = require(Shared:WaitForChild("HuntConfig")) :: any
local R = require(Shared:WaitForChild("HuntRules")) :: any
local DEF = (require(ReplicatedStorage:WaitForChild("ItemData")) :: any).Items

local M = {}
local H: any, S: any, K: any
local rng = Random.new()
local hunters: { [Player]: any } = {} -- { gear, grounds, bow, draw, trail, walk, ... }

type Root = { player: Player, root: BasePart, char: Model }

local function now(): number return workspace:GetServerTimeNow() end
local function flat(v: Vector3): Vector3 return Vector3.new(v.X, 0, v.Z) end
local function push(player: Player, what: string, data: any?) S.fire(player, "Hunt", what, data) end
local function between(r: { number }): number return rng:NextNumber(r[1], r[2]) end
local function perk(player: Player, name: string): boolean
	local P = S.PROG
	return P ~= nil and P.jobPerk ~= nil and P.jobPerk(player, name) == true
end
local function levelOf(player: Player): number return S.level(player, "Hunting") end

-- the journal is part of the character's save (SkillService packs skills.hunt)
local function book(player: Player): any
	local k = S.data(player)
	if not k then return nil end
	k.hunt = k.hunt or R.book(nil)
	return k.hunt
end

-- the first few hunts are told what to do
local function hunts(player: Player): number
	local n, b = 0, book(player)
	for _, e in b and b.kinds or {} do n += e.n end
	return n
end
local function green(player: Player): boolean return hunts(player) < C.Stalk.FirstHunts end

local function world(): any
	local w = { hour = 12, weather = ReplicatedStorage:GetAttribute("W_To") or "Clear", fullMoon = false }
	local m = ReplicatedStorage:FindFirstChild("WorldTime")
	local ok, st = pcall(function() return m and (require(m) :: any).state() end)
	if ok and st then w.hour, w.fullMoon = st.clock, st.fullMoon and not st.isDay end
	return w
end

---------------------------------------------------------------------------
-- The ask
---------------------------------------------------------------------------
local function askable(level: number): { string }
	local open = {}
	for _, id in K.CreatureOrder do
		if C.Species[id] and K.Creatures[id].active ~= "fullmoon" and K.Creatures[id].huntLvl <= level then table.insert(open, id) end
	end
	while #open > 3 do table.remove(open, 1) end -- what still teaches you something
	return open
end
local function currentAsk(player: Player, b: any): any
	if not b.ask then b.ask = R.ask(rng, askable(levelOf(player)), nil) end
	return b.ask
end
local function bookView(player: Player): any
	local b = book(player)
	if not b then return nil end
	local ask, h = currentAsk(player, b), hunters[player]
	local out: any = { kinds = {}, chain = b.chain, asks = b.asks, swap = h and math.max(0, C.AskSwap - (os.clock() - (h.swapped or -C.AskSwap))) or 0 }
	out.ask = ask and R.askWords(ask, K.Creatures[ask.species].name) or nil
	local most = 0
	for id, e in b.kinds do
		out.kinds[id] = { n = e.n, best = e.best, coats = e.coats }
		local stage = R.taleStage(e)
		if stage > most then most, out.tale = stage, { id, stage } end
	end
	if perk(player, "Season Book") then
		out.out = {}
		local w = world()
		for id, sp in C.Species do for i, c in sp.coats do if c[5] ~= "any" and R.fits(c[5], w) then table.insert(out.out, { id, i }) end end end
	end
	return out
end

---------------------------------------------------------------------------
-- Animals: size, coat and rank (HuntingService.spawn)
---------------------------------------------------------------------------
-- every animal has a size of its own; a tracked one also a rank and perhaps a coat
function M.quarry(q: any): any
	return q or { size = R.size(rng), rank = 1 }
end
-- a copy of the species with this animal's body: CreatureModels builds from it
function M.dress(id: string, def: any, q: any): any
	local coat = q.coat and C.Species[id] and C.Species[id].coats[q.coat]
	local d = table.clone(def)
	local look = table.clone(def.look or {})
	look.size = (look.size or 1) * R.scale(q.size)
	if coat then look.color, look.belly = coat[3], coat[4] end
	d.look, d.name = look, C.Stalk.Ranks[q.rank].name .. (coat and coat[2] .. " " or "") .. def.name
	return d
end
function M.born(st: any, q: any)
	st.q = q
	if q.by then st.model:SetAttribute("Quarry", q.by.UserId) end
end

---------------------------------------------------------------------------
-- The stalk: it feeds, its head comes up, it listens
---------------------------------------------------------------------------
local function setMood(st: any, mood: string?, t: number, lasts: number?)
	st.mood, st.moodFrom, st.moodTo = mood, t, t + (lasts or 0)
	st.model:SetAttribute("Mood", mood)
end
local function feedOf(st: any, downwind: boolean): number
	return R.feed(rng, st.q.rank, downwind) * (st.winded and C.Trail.WindedFeed or 1)
end
local function owner(st: any): (Player?, any)
	local by = st.q and st.q.by
	local h = by and hunters[by]
	return by, h
end
-- it has had enough: prey runs, the others come for whoever woke them
local function provoke(st: any, r: Root?, t: number, why: string)
	if not st.mood then return end
	setMood(st, nil, t)
	local by = owner(st)
	if by then push(by, "Gone", { why = why, prey = st.def.behaviour == "flee", new = green(by) }) end
	if st.q and st.q.by then st.q.spooked += 1 end
	if st.def.behaviour == "flee" then
		st.fleeFrom, st.fleeUntil = r and r.root.Position or st.root.Position, t + C.Stalk.Bolt
		st.bolted = t
	elseif r then
		st.target, st.angryAt = { player = r.player, root = r.root, char = r.char }, t
	end
end
function M.hurt(st: any) -- struck by anything: no more listening
	if not st.mood then return end
	setMood(st, nil, os.clock())
	if st.def.behaviour == "flee" and st.q and st.q.by then st.bolted = os.clock() end
end

-- how much further away you seem to be: crouched (the stance's own NoticeWild), and in the grass once that thread's module is installed
local function cover(r: Root): number
	local low = r.char:GetAttribute("Stance") == "crouch"
	local still = math.clamp(r.char:GetAttribute("NoticeWild") or 1, 0.3, 1)
	local module = ReplicatedStorage:FindFirstChild("GrassCover")
	if not module then return 1 / still end
	local feet = r.root.Position - Vector3.new(0, 3, 0)
	local ok, v = pcall(function()
		local G = require(module) :: any
		return (1 + G.hide(feet, low and C.Stalk.Crouched or C.Stalk.Stands)) / G.noise(feet)
	end)
	return (ok and v or 1) / still
end
local function raised(player: Player): boolean
	local h = hunters[player]
	return h ~= nil and h.bow ~= nil
end
local function mindStep(st: any, t: number, roots: { Root })
	local near: Root?, dist = nil, C.Stalk.Watch
	for _, r in roots do
		local d = (r.root.Position - st.root.Position).Magnitude
		if d < dist and (raised(r.player) or (st.q and st.q.by == r.player) or d < 20) then near, dist = r, d end
	end
	local S_ = C.Stalk
	if not st.mood then
		-- any grazing prey is stalked once a bow is up near it; a quarry starts out feeding
		if near and not st.bolted and st.def.behaviour == "flee" and dist > 20 and t >= (st.fleeUntil or 0) then setMood(st, "feed", t, R.feed(rng, st.q.rank, false)) end
		return
	end
	if not near then
		if not (st.q and st.q.by) then setMood(st, nil, t) end -- alone again: back to its usual ways
		return
	end
	st.hears = near.player
	local v = flat(near.root.AssemblyLinearVelocity).Magnitude
	local says = R.alarm(st.mood, t - st.moodFrom, dist, v, cover(near))
	if says == "gone" then return provoke(st, near, t, dist < S_.Touch and "close" or "moved") end
	local rank = S_.Ranks[st.q.rank]
	if says == "rise" or (st.mood == "feed" and t >= st.moodTo) then
		setMood(st, "rise", t, rank.tell)
		st.scent = R.downwind(ReplicatedStorage:GetAttribute("W_WindAngle") or 0, st.root.Position.X - near.root.Position.X, st.root.Position.Z - near.root.Position.Z)
		st.hum:MoveTo(st.root.Position)
	elseif st.mood == "rise" and t >= st.moodTo then
		setMood(st, "listen", t, rng:NextNumber(S_.Listen[1], S_.Listen[2]))
	elseif st.mood == "listen" and t >= st.moodTo then
		setMood(st, "feed", t, feedOf(st, st.scent))
		st.hum.WalkSpeed = 4
		local a = rng:NextNumber() * math.pi * 2
		st.hum:MoveTo(st.root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * 4)
	end
end
-- While the one you stalk looks for you (your quarry, or else the nearest) you can't loose: the string is held, the ring is gone. It starts anew when the head goes down
-- The others round it are not asked: two or three that look up in turn would leave no time for a shot
local function watchStep(roots: { Root }, t: number)
	local at: { [Player]: Vector3 }, best: { [Player]: any }, near: { [Player]: number } = {}, {}, {}
	for _, r in roots do at[r.player] = r.root.Position end
	for _, st in H.creatures() do
		local p = st.mood and st.hears
		if p and at[p] and st.hum.Health > 0 then
			local d = st.q.by == p and 0 or (st.root.Position - at[p]).Magnitude
			if d < (near[p] or math.huge) then best[p], near[p] = st, d end
		end
	end
	local eyes: { [Player]: boolean } = {}
	for p, st in best do eyes[p] = st.mood == "rise" or st.mood == "listen" end
	for _, r in roots do
		local h = hunters[r.player]
		if h and (h.watched ~= nil) ~= (eyes[r.player] == true) then
			h.watched = eyes[r.player] and now() or nil
			if not h.watched and h.draw then
				h.draw = now()
				r.char:SetAttribute("HuntDraw", h.draw)
			end
			push(r.player, "Watch", { on = h.watched ~= nil, draw = h.draw })
		end
	end
end
-- HuntingService asks before its own behaviour: true = this animal is being stalked, leave it be
function M.minds(st: any): boolean
	if st.temper and not st.target then M.ease(st) end
	return st.mood ~= nil
end

---------------------------------------------------------------------------
-- Temper: the boar warns and comes straight, the bear stands up and then hunts you, the wolf circles and springs when you look away
---------------------------------------------------------------------------
local function phase(st: any, name: string, t: number, lasts: number)
	st.temper = { phase = name, from = t, to = t + lasts, blow = st.nextAttack }
	st.model:SetAttribute("Temper", name) -- the client shows it
end
function M.ease(st: any)
	st.temper = nil
	st.model:SetAttribute("Temper", nil)
end
local function face(st: any, at: Vector3, share: number)
	local pos = st.root.Position
	local way = flat(at - pos)
	if way.Magnitude < 0.1 then return end
	way = st.root.CFrame.LookVector:Lerp(way.Unit, share)
	if way.Magnitude > 0.1 then st.root.CFrame = CFrame.lookAt(pos, pos + flat(way)) end
end
-- HuntingService asks once it has a target and before it runs at it: true = leave it be this time
function M.temper(st: any, target: any, dist: number, reach: number, t: number): boolean
	local T = C.Temper[st.id]
	if not T then return false end
	local now_, pos, there = st.temper, st.root.Position, target.root.Position
	local struck = now_ and st.nextAttack ~= now_.blow -- its blow has been given
	if T.Warn then
		if not now_ then
			if dist > T.From then return false end
			phase(st, "warn", t, T.Warn)
			st.hum:MoveTo(pos)
			face(st, there, 0.6)
		elseif now_.phase == "warn" then
			face(st, there, 0.6)
			if t >= now_.to and T.Chase then phase(st, "drop", t, T.Drop)
			elseif t >= now_.to then
				local way = flat(there - pos)
				phase(st, "charge", t, (way.Magnitude + T.Past) / st.def.speed + 0.4)
				st.temper.aim = there + (if way.Magnitude > 0.1 then way.Unit else Vector3.new(0, 0, 1)) * T.Past
			end
		elseif now_.phase == "drop" then
			if t >= now_.to then phase(st, "chase", t, T.Chase) end
		elseif now_.phase == "chase" then
			if struck then now_.to, now_.blow = t + T.Chase, st.nextAttack end -- as long as it reaches you it does not stop to threaten
			if t >= now_.to then M.ease(st) end
			return false
		elseif now_.phase == "charge" then
			if struck or t >= now_.to or flat(now_.aim - pos).Magnitude < 2 then
				phase(st, "turn", t, T.Turn)
				st.hum:MoveTo(pos)
			elseif dist <= reach and flat(there - pos):Dot(flat(now_.aim - pos)) > 0 then return false -- you stand in its way: the blow
			else
				st.hum.WalkSpeed = st.def.speed
				st.hum:MoveTo(now_.aim)
			end
		elseif t >= now_.to then M.ease(st)
		else face(st, there, 0.35) end -- heavy: it comes round slowly
		return true
	end
	if not now_ or struck then
		if not now_ and dist > T.Ring + 5 then return false end
		phase(st, "circle", t, rng:NextNumber(T.Wait[1], T.Wait[2]))
		st.temper.late, st.temper.side = t + T.Wait[2], if rng:NextNumber() < 0.5 then 1 else -1
		now_ = st.temper
	end
	if now_.phase == "spring" then
		if t < now_.to then return false end
		M.ease(st)
		return true
	end
	local out = flat(pos - there)
	out = if out.Magnitude > 0.1 then out.Unit else Vector3.new(0, 0, 1)
	local seen = flat(target.root.CFrame.LookVector):Dot(out)
	if (t >= now_.to and seen < T.Side) or t >= now_.late then
		phase(st, "spring", t, T.Spring)
		return false
	end
	local a = math.rad(T.Arc) * now_.side
	local goal = Vector3.new(out.X * math.cos(a) - out.Z * math.sin(a), 0, out.X * math.sin(a) + out.Z * math.cos(a)) * T.Ring
	st.hum.WalkSpeed = st.def.speed * T.Gait
	st.hum:MoveTo(Vector3.new(there.X, pos.Y, there.Z) + goal)
	return true
end

---------------------------------------------------------------------------
-- The trail
---------------------------------------------------------------------------
local function grounded(from: Vector3, yaw: number, leg: number): Vector3?
	local p = H.dropTo(from.X - math.sin(yaw) * leg, from.Z - math.cos(yaw) * leg)
	return p and math.abs(p.Y - from.Y) < leg * 0.7 and p or nil
end
local function yawOf(v: Vector3): number return math.atan2(-v.X, -v.Z) end

local function endTrail(player: Player, h: any, what: string?)
	h.trail, h.walk = nil, rng:NextNumber(C.Trail.NextWait[1], C.Trail.NextWait[2])
	push(player, "End", what and { why = what } or nil)
end
local function dropChain(player: Player)
	local b = book(player)
	if b then b.chain = R.chain(b.chain, false) end
end

-- the rarest coat got away: it keeps to itself for a few hunts, but the tale goes on
local function missed(player: Player, q: any)
	local b = book(player)
	local e = b and b.kinds[q.id]
	if e and q.coat == #C.Species[q.id].coats then R.tell(e, nil) end
end

-- which animal made this trail: what lives here now, what your level can skin; rather what still teaches you. want: this one or none
local function choose(player: Player, zone: any, want: string?): string?
	local level, weights = levelOf(player), {}
	for id, w in zone and zone.weights or {} do
		local sp, def = C.Species[id], K.Creatures[id]
		if sp and def and def.huntLvl <= level then weights[id] = w * (sp.teach >= level and 1 or 0.3) end
	end
	local w = world()
	local day = w.hour >= 6 and w.hour < 18
	if want then return weights[want] and H.pick({ weights = { [want] = 1 } }, day, w.fullMoon) or nil end
	return H.pick({ weights = weights }, day, w.fullMoon)
end
-- the species whose rarest coat walks here at this hour, if hunters have seen one
local function walking(player: Player, b: any, zone: any): string?
	local w = world()
	for id in b.kinds do
		if R.taleOut(b, id, w) and choose(player, zone, id) then return id end
	end
	return nil
end

-- one set of prints ahead of you, off to a side by so many degrees
local function prints(player: Player, b: any, r: Root, id: string, heading: number, side: number): any
	for try = 0, 7 do
		local yaw = heading + math.rad(side) + (try == 0 and 0 or rng:NextNumber(-0.3, 0.3))
		local p = grounded(r.root.Position - Vector3.new(0, 3, 0), yaw, rng:NextNumber(C.Trail.First[1], C.Trail.First[2]))
		if p then
			return { at = p, yaw = yaw, print = C.Species[id].print, name = b.kinds[id] and K.Creatures[id].name or nil,
				q = { by = player, id = id, size = R.size(rng), rank = R.rank(levelOf(player)), faults = 0, spooked = 0 } }
		end
	end
	return nil
end
local function shown(o: any): any return { at = o.at, yaw = o.yaw, print = o.print, name = o.name, deep = o.deep, strange = o.strange } end
-- you take one of the trails: now it is settled how many signs it has and what coat waits at its end
local function take(player: Player, h: any, o: any)
	local tr, q, b = h.trail, o.q, book(player)
	tr.choice, tr.q, tr.sign, tr.yaw = nil, q, o.at, o.yaw
	if o.strange then q.coat, q.size = #C.Species[q.id].coats, math.max(q.size, C.Tale.Size) end
	q.coat = q.coat or R.coat(rng, q.id, world(), b.dry)
	tr.need = R.signs(b.kinds[q.id] and b.kinds[q.id].n or 0, q.coat, o.deep)
end

-- a fresh trail shows. After the first hunts there are two, and the walk there is a choice: another animal, or an older and deeper print
local function begin(player: Player, h: any, r: Root, forced: string?, coat: number?): boolean
	local b = book(player)
	local id = forced or choose(player, h.zone)
	if not (b and id) then return false end
	local P = C.Trail.Pair
	local v = flat(r.root.AssemblyLinearVelocity)
	local heading = yawOf(v.Magnitude > 1 and v or r.root.CFrame.LookVector)
	local two = not forced and not green(player)
	local side = (rng:NextNumber() < 0.5 and 1 or -1) * (two and rng:NextNumber(P.Apart[1], P.Apart[2]) or rng:NextNumber(0, C.Trail.FirstCone))
	local one = prints(player, b, r, id, heading, side)
	if not one then return false end
	one.q.coat = coat
	h.trail = { i = 0, phase = "seek", sign = one.at }
	if not two then
		take(player, h, one)
		push(player, "Sign", { shown(one) })
		return true
	end
	local strange = walking(player, b, h.zone)
	local asked = b.ask and b.ask.species ~= id and rng:NextNumber() < P.Want and choose(player, h.zone, b.ask.species) or nil
	local other = strange or asked or choose(player, h.zone) :: string
	local second = prints(player, b, r, other, heading, -side)
	h.trail.choice = { one, second }
	if second then
		second.strange = strange ~= nil
		second.deep = other == id and not strange
		if second.deep then second.q.size = math.max(R.size(rng), P.Deep + rng:NextNumber() * (1 - P.Deep) * 0.6) end
	end
	local told = { shown(one), second and shown(second) or nil }
	told[1].tell = hunts(player) < C.Stalk.FirstHunts * 2 -- the first few times it is said that you choose
	push(player, "Sign", told)
	return true
end

local function release(player: Player, h: any, r: Root): boolean
	local tr = h.trail
	local away = flat(tr.sign - r.root.Position)
	local base = tr.yaw or yawOf(away.Magnitude > 1 and away or r.root.CFrame.LookVector)
	for try = 0, 9 do
		local yaw = base + (try % 2 == 0 and 1 or -1) * math.ceil(try / 2) * 0.3
		local p = grounded(tr.sign, yaw, between(tr.winded and C.Trail.WindedQuarry or C.Trail.Quarry))
		local model = p and H.spawn(tr.q.id, p, nil, tr.q)
		local st = model and H.creatures()[model]
		if st then
			tr.phase, tr.st = "stalk", st
			st.winded = tr.winded -- out of breath: it stands and blows
			setMood(st, "feed", os.clock(), feedOf(st, false))
			push(player, "Near", { model = model, at = p, new = green(player), winded = tr.winded })
			return true
		end
	end
	return false
end

-- you stand on a sign: it tells you something, and lines lead off
local function readSign(player: Player, h: any, r: Root)
	local tr = h.trail
	local q = tr.q
	tr.i += 1
	if tr.fresh and tr.fast and os.clock() <= tr.fast then tr.winded, q.heels = true, true end
	local sp, name = C.Species[q.id], K.Creatures[q.id].name
	local told: any = { i = tr.i, need = tr.need, name = C.Stalk.Ranks[q.rank].name .. name, sign = sp.sign, print = sp.print, new = green(player) }
	if tr.i >= 2 or tr.need <= 2 then told.kg, told.large = R.kg(q.id, q.size), q.size >= C.Count.LargeFrom end
	if q.coat and tr.i >= tr.need - 1 then told.coat, told.rare = sp.coats[q.coat][2], q.coat end
	if tr.fresh or tr.i >= tr.need then
		push(player, "Read", told)
		if not release(player, h, r) then endTrail(player, h, "ground") end
		return
	end
	for _ = 1, 8 do
		local lines, truth = {}, false
		for _, l in R.lines(rng, tr.yaw, levelOf(player)) do
			local p = grounded(tr.sign, l[1], l[2])
			if p then table.insert(lines, { to = p, yaw = l[1], ok = l[3] }) truth = truth or l[3] end
		end
		if truth then
			tr.lines, tr.phase = lines, "follow"
			told.at, told.lines = tr.sign, {}
			for _, l in lines do table.insert(told.lines, { l.to, l.ok and 1 or 0 }) end -- 1 = the crisper prints
			return push(player, "Read", told)
		end
		tr.yaw += 0.8 -- water or a cliff ahead: it turned here
	end
	endTrail(player, h, "ground")
end

local function trailStep(player: Player, h: any, r: Root, t: number)
	local tr, pos = h.trail, r.root.Position
	local T = C.Trail
	if tr.phase == "stalk" then
		local st = tr.st
		if not st.model.Parent or st.hum.Health <= 0 then return end -- M.fell closes the trail
		local d = flat(st.root.Position - pos).Magnitude
		if st.bolted and t - st.bolted >= C.Stalk.Bolt and st.hum.Health >= st.hum.MaxHealth and d > 45 then
			-- gone from sight. Once, it leaves a fresh sign; after that it is really gone
			local dir = flat(st.root.Position - pos)
			H.despawn(st)
			local p = tr.q.spooked < 2 and grounded(pos - Vector3.new(0, 3, 0), yawOf(dir), rng:NextNumber(T.FreshLeg[1], T.FreshLeg[2]))
			if p then
				tr.phase, tr.fresh, tr.sign, tr.yaw, tr.st = "seek", true, p, yawOf(dir), nil
				tr.fast = t + T.Heels
				return push(player, "Sign", { { at = p, yaw = tr.yaw, print = C.Species[tr.q.id].print, fresh = true, lasts = T.Heels } })
			end
			dropChain(player)
			missed(player, tr.q)
			return endTrail(player, h, "lost")
		end
		if d < T.LoseAt then tr.far = nil return end
		tr.far = tr.far or t
		if t - tr.far > C.Stalk.Abandon then H.despawn(st) endTrail(player, h, "far") end
		return
	end
	local d = flat(tr.sign - pos).Magnitude
	for _, o in tr.choice or {} do -- two trails show: the one you walk up to is yours
		local e = flat(o.at - pos).Magnitude
		if e < T.Arrive then
			take(player, h, o)
			return readSign(player, h, r)
		end
		d = math.min(d, e)
	end
	if tr.phase == "seek" and not tr.choice and d < T.Arrive then return readSign(player, h, r) end
	if tr.phase == "follow" then
		for i, l in tr.lines do
			local e = flat(l.to - pos).Magnitude
			d = math.min(d, e)
			if e < T.Arrive and not l.cold then
				if l.ok then
					tr.sign, tr.yaw, tr.lines = l.to, l.yaw, nil
					return readSign(player, h, r)
				end
				l.cold = true
				tr.q.faults += 1
				push(player, "Cold", { i = i })
			end
		end
	end
	if d < T.LoseAt then tr.far = nil return end
	tr.far = tr.far or t
	if t - tr.far > T.LoseAfter * (perk(player, "Fresh Print") and 2 or 1) then endTrail(player, h, "far") end
end

---------------------------------------------------------------------------
-- Who is hunting
---------------------------------------------------------------------------
local function gearOf(player: Player): boolean
	local c = S.current(player)
	if not (c and c.inv) then return false end
	for _, list in { c.inv.bar, c.inv.bag } do
		for _, s in list do
			local def = s and DEF[s.id]
			if def and def.bow then return true end
		end
	end
	return H.bestKnife(player) ~= nil
end
local function zoneAt(pos: Vector3): any
	for _, z in H.zones() do
		local d = flat(pos - z.center).Magnitude
		if d <= z.ring[2] + C.Trail.Grounds and d >= z.ring[1] - C.Trail.Grounds / 2 then return z end
	end
	return nil
end

local function lower(player: Player, h: any, why: string?)
	if not h.bow then return end
	h.bow, h.draw = nil, nil
	local char = h.char
	if char and char.Parent then
		char:SetAttribute("HuntBow", nil)
		char:SetAttribute("HuntDraw", nil)
	end
	if why then push(player, "Lowered", { why = why }) end
end
local function canHold(char: Model): boolean
	local hum = char:FindFirstChildOfClass("Humanoid")
	local state = char:GetAttribute("CombatState")
	return hum ~= nil and hum.Health > 0 and not hum.Sit and (state == nil or state == "idle")
		and char:GetAttribute("Skinning") == nil and char:GetAttribute("CraftAction") == nil
end

local function hunterStep(player: Player, r: Root, t: number)
	local h = hunters[player]
	if not h then
		h = { walk = rng:NextNumber(C.Trail.FirstWait[1], C.Trail.FirstWait[2]), nextGear = 0 }
		hunters[player] = h
	end
	if t >= h.nextGear then
		h.nextGear = t + C.Trail.Gear
		h.gear, h.zone = gearOf(player), zoneAt(r.root.Position)
	end
	if h.bow then
		if h.char ~= r.char or not canHold(r.char) then lower(player, h, "busy")
		elseif h.draw and not h.watched and now() - h.draw > C.Bow.MaxHold then h.draw = nil h.char:SetAttribute("HuntDraw", nil) push(player, "Slack") end
	end
	if h.trail then return trailStep(player, h, r, t) end
	if not (h.gear and h.zone) or r.char:GetAttribute("Skinning") then return end
	if flat(r.root.AssemblyLinearVelocity).Magnitude < C.Stalk.Still then return end
	h.walk -= C.Stalk.Tick
	if h.walk <= 0 and not begin(player, h, r) then h.walk = C.Trail.NextWait[1] end
end

local function step()
	local t, roots = os.clock(), H.playerRoots()
	if #roots == 0 then return end
	local bows = false
	for _, r in roots do
		hunterStep(r.player, r, t)
		bows = bows or raised(r.player)
	end
	for _, st in H.creatures() do
		if (st.mood or bows) and st.hum.Health > 0 and st.root.Parent then mindStep(st, t, roots) end
		if st.temper then H.step(st, t) end -- a charge can't wait for HuntingService's slower round
	end
	watchStep(roots, t)
end

---------------------------------------------------------------------------
-- The bow
---------------------------------------------------------------------------
-- used from the hotbar (GameServer.useItem): up, and with the next use down again
function M.raise(player: Player, def: any)
	local h, char = hunters[player], player.Character
	if not (h and char) then return end
	if h.bow then
		local same = h.bow == def.bow
		lower(player, h)
		if same then return end
	end
	if not canHold(char) then return S.notify(player, "You can't raise a bow now.") end
	h.bow, h.char, h.ready = def.bow, char, 0
	char:SetAttribute("HuntBow", def.bow)
end

local actions: { [string]: (Player, any, any) -> any } = {}

local function when(v: any): number? -- a client's time, held to what a real delay can explain
	if type(v) ~= "number" or v ~= v then return nil end
	return math.clamp(v, now() - C.Bow.Late, now() + C.Bow.Early)
end
function actions.draw(_, h: any, a: any): any
	local t = when(a)
	if not (h.bow and t) or h.draw or os.clock() < h.ready then return false end
	h.draw = t
	h.char:SetAttribute("HuntDraw", t)
	return true
end
function actions.slack(_, h: any): any
	h.draw = nil
	if h.bow then h.char:SetAttribute("HuntDraw", nil) end
	return true
end

local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Exclude
local function clear(from: Vector3, to: Vector3, char: Model): boolean
	sight.FilterDescendantsInstances = { char, workspace:FindFirstChild("Creatures") :: any }
	local hit = workspace:Raycast(from, to - from, sight)
	return hit == nil or (hit.Position - to).Magnitude < 2
end
-- the animal the arrow is meant for. Only HuntingService's own animals are ever looked at: no player, no person, no mount
local function aimedAt(h: any, from: Vector3, dir: Vector3): (any, number)
	local best, bestDot, bestDist = nil, -1, 0
	for _, st in H.creatures() do
		if st.hum.Health > 0 and st.root.Parent then
			local to = st.root.Position - from
			local d = to.Magnitude
			if d > 1 and d <= C.Bow.Range then
				local dot = dir:Dot(to / d)
				local need = math.min(C.Bow.AimDot, math.cos(math.atan(st.root.Size.Z / d)))
				if dot > need and dot > bestDot and clear(from, st.root.Position, h.char) then best, bestDot, bestDist = st, dot, d end
			end
		end
	end
	return best, bestDist
end

function actions.loose(player: Player, h: any, a: any): any
	if not (h.bow and h.draw and type(a) == "table") then return nil end
	local t, dir = when(a[1]), a[2]
	local head = h.char:FindFirstChild("Head") :: BasePart?
	if not (t and head) or typeof(dir) ~= "Vector3" or not (dir.Magnitude > 0.5 and dir.Magnitude < 2) then return nil end
	local held = t - h.draw
	h.draw = nil
	h.char:SetAttribute("HuntDraw", nil)
	if h.watched and t >= h.watched then return { word = "watched" } end -- it is looking at you: the string is eased, nothing flies
	if held < C.Bow.Period * 0.5 then return { word = "slack" } end
	h.ready = os.clock() + C.Bow.Cooldown
	dir = dir.Unit
	local from = head.Position
	local st, dist = aimedAt(h, from, dir)
	local bow = C.Bows[h.bow]
	local word = st and R.judge(R.ringOff(held, C.Bow.Period), R.window(dist, bow, st.q.rank), C.Bow.CleanShare) or "miss"
	local to = st and st.root.Position or from + dir * C.Bow.Range
	if st and word == "miss" then to += Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(1, 3), rng:NextNumber(-3, 3)) end
	local root: Root = { player = player, root = h.char.PrimaryPart, char = h.char }
	for _, r in H.playerRoots() do
		if r.player ~= player and (r.root.Position - from).Magnitude < C.View.ArrowRange then push(r.player, "Arrow", { from, to }) end
	end
	local clock = os.clock()
	if st and word ~= "miss" then
		local prey, unaware = st.def.behaviour == "flee", st.mood ~= nil
		st.shots = st.shots or {}
		st.shots[player] = st.shots[player] or { word = word, dist = dist, unaware = unaware }
		local amount = R.damage(word, unaware, prey, st.hum.Health, st.hum.MaxHealth, bow)
		H.combat("damage", h.char, st.model, amount, { Tag = { DEX = 100 }, Poise = 0 })
		if st.hum.Health > 0 and not prey then
			setMood(st, nil, clock)
			st.target, st.angryAt = { player = player, root = root.root, char = h.char }, clock
		end
	else -- an arrow gone wide: whatever stands near its way has heard it
		for _, c in H.creatures() do
			if c.mood and c.root.Parent then
				local along = math.clamp((c.root.Position - from):Dot(dir), 0, C.Bow.Range)
				if (from + dir * along - c.root.Position).Magnitude < C.Bow.PassBy then provoke(c, root, clock, "arrow") end
			end
		end
	end
	return { word = word, to = to, dist = dist, hit = st ~= nil and word ~= "miss" }
end

---------------------------------------------------------------------------
-- The kill, the seam, the count (called by HuntingService)
---------------------------------------------------------------------------
function M.fell(st: any, corpse: any)
	local q = st.q or M.quarry(nil)
	corpse.hunt, corpse.shots = q, st.shots or {}
	st.model:SetAttribute("Mood", nil)
	local by, h = owner(st)
	if by and h and h.trail and h.trail.st == st then
		endTrail(by, h, corpse.owners[by] and "taken" or "other")
	end
end

-- the knife follows a drawn line: five points, a ring on each. Returns how long the work takes
function M.seam(player: Player, s: any, corpse: any): number
	local N = C.Seam
	local knife = H.bestKnife(player)
	local beat = N.Beat[1] + N.Beat[2] * s.dur -- a better knife still works faster
	s.seam = { points = R.points(corpse.id), t0 = now() + N.Lead, beat = beat, window = N.Window + N.PerTier * (knife and knife.tier or 1), clean = 0, hit = 0, last = 0 }
	s.dur = N.Lead + beat * N.Points + 0.35
	s.corpse = corpse
	return s.dur
end
function M.seamView(s: any): any return { t0 = s.seam.t0, beat = s.seam.beat, window = s.seam.window, n = C.Seam.Points, points = s.seam.points } end
function actions.cut(player: Player, _, a: any): any
	local s, t = H.session(player), when(a)
	if not (s and s.seam and t) then return nil end
	local m = s.seam
	local i = R.nearest(m.points, (t - m.t0) / m.beat)
	if i <= m.last then return nil end -- one cut a point
	m.last = i
	local word = R.judge(math.abs(t - m.t0 - m.points[i] * m.beat), m.window, C.Seam.CleanShare)
	if word == "miss" and perk(player, "Clean Knife") then word = "hit" end
	if word ~= "miss" then m[word] += 1 end
	return { i = i, word = word }
end

-- the most this skin can give, so a full pack is told before the work and not after it
function M.most(corpse: any, loot: { [string]: number }): { [string]: number }
	local out = table.clone(loot)
	local sp = C.Species[corpse.id]
	if sp then
		out[sp.prime] = (out[sp.prime] or 0) + C.Seam.MostPrime
		local coat = corpse.hunt and corpse.hunt.coat and sp.coats[corpse.hunt.coat]
		if coat and coat.extra then out[coat.extra] = (out[coat.extra] or 0) + 1 end
	end
	return out
end

-- the work is done: what it was worth. Adds to s.loot before HuntingService hands it over
function M.finish(player: Player, corpse: any, s: any)
	local sp, b, m = C.Species[corpse.id], book(player), s.seam
	if not (sp and b and m) then return end
	local q = corpse.hunt or M.quarry(nil)
	local mine = q.by == player
	local hunt = {
		id = corpse.id, size = q.size, coat = mine and q.coat or nil, rank = q.rank, tracked = mine, faults = mine and q.faults or 0, spooked = mine and q.spooked or 0,
		shot = corpse.shots and corpse.shots[player] or nil, seam = { clean = m.clean, hit = m.hit }, chain = 0, heels = mine and q.heels or nil,
	}
	if mine then
		b.chain = R.chain(b.chain, R.clean(hunt))
		hunt.chain = b.chain
	end
	local lines, total, grade, flawless = R.count(hunt)
	if perk(player, "Perfect Hide") and rng:NextNumber() < 0.1 then grade = "masterwork" end
	local ask = currentAsk(player, b)
	local asked = ask ~= nil and R.meets(ask, hunt)
	local prime = corpse.scorched and 0 or C.Count.Prime[grade] + (asked and 1 or 0)
	if prime > 0 then s.loot[sp.prime] = (s.loot[sp.prime] or 0) + prime end
	local coat = hunt.coat and sp.coats[hunt.coat]
	if coat and coat.extra then s.loot[coat.extra] = (s.loot[coat.extra] or 0) + 1 end
	local before = R.taleStage(b.kinds[corpse.id])
	local record, fresh = R.write(b, hunt)
	local stage = R.taleStage(b.kinds[corpse.id])
	local xp = R.xp(hunt, levelOf(player), grade, asked)
	if xp > 0 then S.addXP(player, "Hunting", xp, "hunt") end
	if asked then
		b.asks += 1
		b.ask = R.ask(rng, askable(levelOf(player)), ask)
	end
	push(player, "Count", {
		lines = lines, total = total, grade = grade, flawless = flawless, xp = xp, name = C.Stalk.Ranks[q.rank].name .. K.Creatures[corpse.id].name,
		kg = R.kg(corpse.id, q.size), record = record, coat = coat and coat[2] or nil, fresh = fresh, chain = hunt.chain, prime = prime,
		tale = stage > before and { corpse.id, stage } or nil,
		asked = asked and R.askWords(ask, K.Creatures[ask.species].name) or nil,
	})
	push(player, "Book", bookView(player))
end

---------------------------------------------------------------------------
-- Requests, admin, start
---------------------------------------------------------------------------
function actions.book(player: Player): any return bookView(player) end
function actions.swap(player: Player, h: any): any
	local b = book(player)
	if b and os.clock() - (h.swapped or -math.huge) >= C.AskSwap then
		h.swapped = os.clock()
		b.ask = R.ask(rng, askable(levelOf(player)), b.ask)
	end
	return bookView(player)
end
-- through SkillServer's remote, which already limits how often a player may ask
function M.request(player: Player, what: any, a: any): any
	local act, h = type(what) == "string" and actions[what], hunters[player]
	if not (act and h) then return nil end
	return act(player, h, a)
end

-- F2: a trail right in front of you, of any species, with any coat, whatever the hour and your level
function M.admin(player: Player, species: string?, coat: number?): boolean
	local h = hunters[player]
	local char = player.Character
	if not (h and char and char.PrimaryPart) then return false end
	if species and not C.Species[species] then return false end
	if h.trail then
		if h.trail.st then H.despawn(h.trail.st) end
		endTrail(player, h)
	end
	return begin(player, h, { player = player, root = char.PrimaryPart, char = char }, species or "Hare", coat)
end
function M.openBook(player: Player) push(player, "Book", bookView(player)) push(player, "Open") end

function M.init(hunting: any, service: any)
	H, S = hunting, service
	K = S.K
	Players.PlayerRemoving:Connect(function(player)
		local h = hunters[player]
		hunters[player] = nil
		if h and h.trail and h.trail.st then H.despawn(h.trail.st) end
	end)
	task.spawn(function()
		while true do
			task.wait(C.Stalk.Tick)
			local ok, err = pcall(step)
			if not ok then warn("HuntService: step failed: " .. tostring(err)) task.wait(1) end
		end
	end)
end

return M
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.HuntClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: the hunter's hands: what the server tells goes to HuntView and HuntHud, draw / loose / cut go back. It decides nothing.
-- Dependencies: HuntConfig, HuntRules, HuntView, HuntHud, HuntJuice, SkillEvent and SkillRemote (the skills' remotes), ElysiumUI.
-- Public: none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Hunting")
local C = require(Shared:WaitForChild("HuntConfig")) :: any
local R = require(Shared:WaitForChild("HuntRules")) :: any
local V = require(Shared:WaitForChild("HuntView")) :: any
local Hud = require(Shared:WaitForChild("HuntHud")) :: any
local J = require(Shared:WaitForChild("HuntJuice")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local event = ReplicatedStorage:WaitForChild("SkillEvent") :: RemoteEvent
local ask = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local player = Players.LocalPlayer

local function request(what: string, a: any?): any
	local ok, res = pcall(ask.InvokeServer, ask, "hunt", what, a)
	return ok and res or nil
end
local function now(): number return workspace:GetServerTimeNow() end

---------------------------------------------------------------------------
-- The bow
---------------------------------------------------------------------------
local PRIORITY = 3000 -- above the sword's keys: a click with the bow up is the bow's
local drawn: number? = nil -- server time of the draw
local bowUp: string? = nil
local watched = false -- an animal is looking for you: nobody looses now
local turned: Humanoid? = nil

local function aim(): (Vector2, Vector3?)
	local cam = workspace.CurrentCamera
	local at = UI.InputMode == "mouse" and UserInputService.MouseBehavior == Enum.MouseBehavior.Default and UserInputService:GetMouseLocation() or cam.ViewportSize / 2
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not head then return at, nil end
	local ray = cam:ViewportPointToRay(at.X, at.Y)
	local far = ray.Origin + ray.Direction * (C.Bow.Range + (cam.CFrame.Position - head.Position).Magnitude)
	-- the animal nearest the line of sight pulls the aim onto its body, as the server will judge it
	local best, bestOff = far, 0.06
	local folder = workspace:FindFirstChild("Creatures")
	for _, m in folder and folder:GetChildren() or {} do
		local p = (m :: Model).PrimaryPart
		if p and not m:GetAttribute("Corpse") then
			local to = p.Position - ray.Origin
			local off = math.acos(math.clamp(to.Unit:Dot(ray.Direction), -1, 1))
			if off < bestOff and (p.Position - head.Position).Magnitude <= C.Bow.Range then best, bestOff = p.Position, off end
		end
	end
	return at, best - head.Position
end
local function windowNow(dir: Vector3?): number? -- how wide the ring is for the animal under the aim
	if not (dir and bowUp) or dir.Magnitude > C.Bow.Range then return nil end
	return R.window(dir.Magnitude, C.Bows[bowUp], 1)
end

local function draw()
	if drawn or not bowUp then return end
	local t = now()
	drawn = t
	J.sound("draw", 1.3, 0.25)
	task.spawn(function() if request("draw", t) ~= true and drawn == t then drawn = nil end end)
end
local function slack()
	if not drawn then return end
	drawn = nil
	task.spawn(request, "slack")
end
local WORD = { clean = { "Clean", "perfect" }, hit = { "Hit", "add" }, miss = { "Wide", "miss" } }
local function loose()
	if not drawn then return end
	local t = now()
	if watched then return slack() end -- eased, not shot
	local early = t - drawn < C.Bow.Period * 0.5
	drawn = nil
	local _, dir = aim()
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if early or not (dir and head) then task.spawn(request, "slack") return end
	J.sound("loose", 1.4, 0.4)
	J.punch(0.2)
	task.spawn(function()
		local res = request("loose", { t, dir.Unit })
		if not res or not res.to then return end -- eased: too early, or its head had just come up
		V.arrow(head.Position, res.to)
		local w = (WORD :: any)[res.word]
		task.wait((res.to - head.Position).Magnitude / C.Bow.Arrow)
		J.word(res.to + Vector3.new(0, 2, 0), w[1], w[2])
		if res.hit then J.sparks(res.to, res.word == "clean" and "perfect" or "good", 10) end
	end)
end

local function bowInput(_, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if UI.anyOverlay() then return Enum.ContextActionResult.Pass end
	local off = input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2
	if state == Enum.UserInputState.Begin then
		if off then slack() else draw() end
	elseif state == Enum.UserInputState.End and not off then loose()
	elseif state == Enum.UserInputState.Cancel then slack() end
	return Enum.ContextActionResult.Sink
end
local function bowChanged()
	local char = player.Character
	local id = char and char:GetAttribute("HuntBow") :: string?
	if id == bowUp then return end
	bowUp, drawn = id, nil
	if id then
		ContextActionService:BindActionAtPriority("HuntBow", bowInput, false, PRIORITY, Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonL2)
		Hud.touch("Draw", draw, loose)
	else
		ContextActionService:UnbindAction("HuntBow")
		Hud.touch(nil)
		Hud.ring(nil)
	end
end
-- while you draw you face where you aim
local function face(dir: Vector3?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local want = drawn ~= nil and dir ~= nil and hum ~= nil and root ~= nil
	if turned and (not want or turned ~= hum) then turned.AutoRotate = true turned = nil end
	if not want then return end
	local h, r, d = hum :: Humanoid, root :: BasePart, (dir :: Vector3) * Vector3.new(1, 0, 1)
	if d.Magnitude < 1 then return end
	h.AutoRotate, turned = false, h
	r.CFrame = r.CFrame:Lerp(CFrame.lookAt(r.Position, r.Position + d), 0.25)
end

---------------------------------------------------------------------------
-- The seam
---------------------------------------------------------------------------
local cutting = false
local function cut()
	task.spawn(function()
		local res = request("cut", now())
		if not res then return end
		Hud.cut(res.word, res.i)
		J.sound(res.word == "miss" and "step" or "tick", res.word == "clean" and 1.3 or 0.9, 0.4)
	end)
end
local function cutInput(_, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then cut() end
	return Enum.ContextActionResult.Sink
end
local function endSeam()
	if not cutting then return end
	cutting = false
	ContextActionService:UnbindAction("HuntCut")
	Hud.touch(nil)
	Hud.seamEnd()
end
local function startSeam(view: any)
	endSeam()
	cutting = true
	Hud.seam(view)
	ContextActionService:BindActionAtPriority("HuntCut", cutInput, false, PRIORITY, Enum.UserInputType.MouseButton1, Enum.KeyCode.E, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonX)
	Hud.touch("Cut", cut)
end

---------------------------------------------------------------------------
-- What the server tells
---------------------------------------------------------------------------
local print_ = "paw"
local quarry: Model? = nil
local ENDS = { lost = "It is gone. A fresh trail will show as you walk on.", far = "You left the trail behind.", ground = "The trail ends on hard ground.", other = "Another hunter took it." }
local GONE = { moved = "It saw you move.", close = "Too close.", arrow = "The arrow went wide." }
local told: { [string]: (any) -> () } = {
	Sign = function(d)
		quarry = nil
		V.signs(d)
		if d[1].fresh then Hud.say("It is out of breath. Run!")
		elseif d[2] and d[1].tell then Hud.say("Two trails. Take one, the other goes cold.") end
	end,
	Read = function(d)
		print_ = d.print
		J.sound("ring", d.coat and 1.4 or 1, 0.25)
		if d.coat then J.sound("slam", 1.2, 0.2) end
		Hud.told(d)
		if d.lines then V.lines(d.at, d.lines, print_) else V.clear() end
	end,
	Cold = function(d)
		V.cold(d.i)
		J.sound("step", 0.7, 0.3)
		Hud.say("These prints give out. Back to the sharper line.", "miss")
	end,
	Near = function(d)
		quarry = d.model
		if d.winded then Hud.say("You ran it down. It stands and blows.")
		elseif d.new then Hud.say("Crouch in the high grass. Move while it feeds, stand still when it looks up.") end
	end,
	Watch = function(d)
		watched = d.on
		if not d.on and drawn and d.draw then drawn = d.draw end -- the ring starts anew
		V.hush(d.on)
	end,
	Gone = function(d)
		J.sound("slam", 1.5, 0.25)
		Hud.say((GONE[d.why] or "It heard you.") .. (d.prey and (d.new and " One quick arrow, or follow it." or "") or " It is coming for you."), "miss")
	end,
	End = function(d)
		quarry = nil
		V.clear()
		if d and ENDS[d.why] then Hud.say(ENDS[d.why]) end
		Hud.gone()
	end,
	Lowered = function() end,
	Slack = function() drawn = nil end,
	Arrow = function(d) V.arrow(d[1], d[2]) end,
	Count = Hud.count,
	Book = Hud.setBook,
	Open = Hud.openBook,
}
event.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any)
	if kind == "Hunt" then
		local fn = told[a]
		if fn then fn(b) end
	elseif kind == "SkinStart" and c then startSeam(c)
	elseif kind == "SkinEnd" or kind == "SkinDone" then endSeam() end
end)
Hud.onSwap = function() Hud.setBook(request("swap")) end
UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then Hud.closeBook() end
end)

---------------------------------------------------------------------------
-- Bows on everybody near, moods on animals near: looked at ten times a second, drawn each frame
---------------------------------------------------------------------------
local look = 0
RunService.RenderStepped:Connect(function(dt)
	look -= dt
	if look <= 0 then
		look = 0.1
		bowChanged()
		local eye = workspace.CurrentCamera.CFrame.Position
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local root = char and char.PrimaryPart
			if char and root then
				local near = (root.Position - eye).Magnitude < C.View.Range
				V.bow(char, near and char:GetAttribute("HuntBow") or nil, char:GetAttribute("HuntDraw"))
			end
		end
		local folder = workspace:FindFirstChild("Creatures")
		for _, m in folder and folder:GetChildren() or {} do
			local root = (m :: Model).PrimaryPart
			if root then V.mood(m, Hud.green and (bowUp ~= nil or m == quarry) and (root.Position - eye).Magnitude < 110) end
		end
	end
	local at, dir
	if bowUp then
		at, dir = aim()
		Hud.ring(not watched and not UI.anyOverlay() and { at = at, held = drawn and now() - drawn or nil, window = windowNow(dir) } or nil)
	end
	face(dir)
	V.step(dt)
	Hud.step()
end)
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.HuntingService', hunks = { { [=[
local H = {}
local S -- SkillService
]=], [=[
local HUNT = require(script.Parent:WaitForChild("HuntService")) -- [ElysiumHunt]
local H = {}
local S -- SkillService
]=] }, { [=[
function H.spawn(id, position, zone)
]=], [=[
function H.spawn(id, position, zone, quarry) -- [ElysiumHunt]
	quarry = HUNT.quarry(quarry)
]=] }, { [=[
	local model = MODELS.build(id, def)
]=], [=[
	local model = MODELS.build(id, HUNT.dress(id, def, quarry)) -- [ElysiumHunt] its own size, coat and age
]=] }, { [=[
	creatures[model] = st
]=], [=[
	creatures[model] = st
	HUNT.born(st, quarry) -- [ElysiumHunt]
]=] }, { [=[
	local pos = root.Position
	local fromHome =]=], [=[
	if HUNT.minds(st) then return end -- [ElysiumHunt] stalked: it feeds and listens
	local pos = root.Position
	local fromHome =]=] }, { [=[
			local reach = math.max(3, (def.attack and def.attack.Range or 4) - 1)
]=], [=[
			local reach = math.max(3, (def.attack and def.attack.Range or 4) - 1)
			if HUNT.temper(st, target, dist, reach, t) then return end -- [ElysiumHunt] the boar warns, the wolf circles
]=] }, { [=[
	if not st then return end
	local r = attacker.char]=], [=[
	if not st then return end
	HUNT.hurt(st) -- [ElysiumHunt]
	local r = attacker.char]=] }, { [=[
	corpses[model] = c
]=], [=[
	corpses[model] = c
	HUNT.fell(st, c) -- [ElysiumHunt]
]=] }, { [=[
	if not fits(player, loot) then
]=], [=[
	if not fits(player, HUNT.most(c, loot)) then -- [ElysiumHunt] with what good work may add
]=] }, { [=[
	sessions[player] = s
	char:SetAttribute]=], [=[
	sessions[player] = s
	dur = HUNT.seam(player, s, c) -- [ElysiumHunt]
	char:SetAttribute]=] }, { [=[
	S.fire(player, "SkinStart", dur, c.def.name)
]=], [=[
	S.fire(player, "SkinStart", dur, c.def.name, HUNT.seamView(s)) -- [ElysiumHunt]
]=] }, { [=[
				local got = {}
]=], [=[
				HUNT.finish(player, cc, s) -- [ElysiumHunt] the count, before the loot is handed over
				local got = {}
]=] }, { [=[
function H.zones() return zones end
]=], [=[
function H.zones() return zones end
H.dropTo, H.pick, H.combat, H.playerRoots, H.despawn, H.step = dropTo, pickCreature, combat, playerRoots, despawn, stepCreature -- [ElysiumHunt]
function H.session(player) return sessions[player] end -- [ElysiumHunt]
]=] }, { [=[
	S.onCreatureDamaged(]=], [=[
	HUNT.init(H, S) -- [ElysiumHunt]
	S.onCreatureDamaged(]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.SkillServer', hunks = { { [=[
	elseif action == "cast" then
]=], [=[
	elseif action == "hunt" then -- [ElysiumHunt] draw, loose, cut, journal
		return require(SSS:WaitForChild("HuntService")).request(player, a, b)
	elseif action == "cast" then
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.SkillService', hunks = { { [=[
function S.unpackInto(slot, raw)
]=], [=[
do -- [ElysiumHunt] the journal is saved with the skills
	local pack = S.pack
	function S.pack(c)
		local out = pack(c)
		out.hunt = c.skills and c.skills.hunt
		return out
	end
end
function S.unpackInto(slot, raw)
]=] }, { [=[
	slot.skills = defaults(raw and raw.skills)
]=], [=[
	slot.skills = defaults(raw and raw.skills)
	slot.skills.hunt = require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("HuntRules")).book(raw and raw.skills and raw.skills.hunt) -- [ElysiumHunt]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
	local use = def.use
	if not use then
		if s.id == "PathCoin" then
]=], [=[
	if def.bow then require(script.Parent:WaitForChild("HuntService")).raise(player, def) return end -- [ElysiumHunt]
	if def.huntBook then require(script.Parent:WaitForChild("HuntService")).openBook(player) return end -- [ElysiumHunt]
	local use = def.use
	if not use then
		if s.id == "PathCoin" then
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
	return list
end
-- [ElysiumLore] end
]=], [=[
	local hunt = require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("HuntConfig")) -- [ElysiumHunt] a trail before your feet, with any coat
	local animals = require(game:GetService("ReplicatedStorage"):WaitForChild("Skills"):WaitForChild("SkillData")).K
	for _, id in ipairs(animals.CreatureOrder) do
		local sp = hunt.Species[id]
		if sp then
			local name = animals.Creatures[id].name
			table.insert(list, { id = "animal:" .. id, name = name, desc = "A wild animal, standing here." })
			table.insert(list, { id = "hunt:" .. id, name = "Trail: " .. name, desc = "Fresh prints ahead of you, whatever the hour and your level." })
			for i, c in ipairs(sp.coats) do table.insert(list, { id = ("hunt:%s:%d"):format(id, i), name = ("Trail: %s %s"):format(c[2], name), desc = "The same, with this coat at its end." }) end
		end
	end
	return list
end
-- [ElysiumLore] end
]=] }, { [=[
	local kind = opts.kind
	local n = count(opts.count)
]=], [=[
	local kind = opts.kind
	local n = count(opts.count)
	local hunted = type(kind) == "string" and string.split(kind, ":") or {} -- [ElysiumHunt]
	if hunted[1] == "hunt" then
		local ok = require(script.Parent:WaitForChild("HuntService")).admin(player, hunted[2], tonumber(hunted[3]))
		return { ok = ok, msg = ok and "Prints lie ahead of you." or "No room for a trail here." }
	elseif hunted[1] == "animal" then
		local made, hook = 0, ServerStorage:FindFirstChild("SkillDebug")
		for i = 1, n do
			local pos = spotFor(player, i, n, 12)
			if pos and hook and hook:Invoke("spawn", hunted[2], pos) then made += 1 end
		end
		return { ok = made > 0, msg = ("Spawned %d."):format(made) }
	end
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.SkillData', hunks = { { [=[
local D = { K = K }
]=], [=[
local HUNT = require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("HuntConfig")) -- [ElysiumHunt]
HUNT.extend(K)
local D = { K = K }
]=] }, { [=[
local installed = false
function D.install(itemTable)
]=], [=[
for id, def in pairs(HUNT.items(hex)) do Items[id] = def end -- [ElysiumHunt] bows and the journal

local installed = false
function D.install(itemTable)
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.CreatureModels', hunks = { { [=[
function M.animate(model, state, dt)
]=], [=[
function M.animate(model, state, dt)
	if require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("BeastView")).animate(model, state, dt) then return end -- [ElysiumHunt] its sculpted body, where one is filed
]=] }, { [=[
				m.Transform = CFrame.Angles(dead and 0.6 or math.sin(state.phase * 2) * 0.06 * (0.3 + amp), 0, 0)
]=], [=[
				local mood, view = model:GetAttribute("Mood"), require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("HuntConfig")).View -- [ElysiumHunt] head down to feed, up to listen
				local to = mood == "feed" and view.NeckFeed or mood and view.NeckListen or 0
				state.neck = (state.neck or 0) + (to - (state.neck or 0)) * (1 - math.exp(-view.NeckRate * dt))
				m.Transform = CFrame.Angles(dead and 0.6 or state.neck + math.sin(state.phase * 2) * 0.06 * (0.3 + amp), 0, 0)
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.RecipeConfig', hunks = { { [=[
R.SmithingCategoryOrder = {]=], [=[
for _, row in ipairs(require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("HuntConfig")).Recipes) do table.insert(R.Crafting, row) end -- [ElysiumHunt]
table.insert(R.CraftingCategoryOrder, "Hunting")
R.SmithingCategoryOrder = {]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
	{
		name = "Riding",
]=], [=[
	{
		name = "Hunting", -- [ElysiumHunt]
		{ text = "Raise or lower the bow: its hotbar key", kb = { "1–9" }, pad = { "Use in the inventory" } },
		{ text = "Draw: hold; let go as the ring closes", kb = { "LMB" }, pad = { K.ButtonR2 } },
		{ text = "Ease the string without a shot", kb = { "RMB" }, pad = { K.ButtonL2 } },
		{ text = "Follow the seam while skinning: press on each point", kb = { "LMB", K.E }, pad = { K.ButtonR2, K.ButtonX } },
	},
	{
		name = "Riding",
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
		if p and p.clip.free then wantIK = false end -- the technique gives this hand its own job
]=], [=[
		if p and p.clip.free then wantIK = false end -- the technique gives this hand its own job
		if char:GetAttribute("HuntBow") then wantIK = false end -- [ElysiumHunt] the left hand holds the bow
]=] } }, either = {  } })
local WAS = {  }

-- What a hunk adds beside its anchor. Other threads write between the two, so a piece is known by itself and not by its neighbour.
local MARK = "[ElysiumHunt]"
local function own(a, r)
	local piece = r
	if #r > #a and r:sub(1, #a) == a then piece = r:sub(#a + 1) elseif #r > #a and r:sub(-#a) == a then piece = r:sub(1, #r - #a) end
	return string.find(piece, MARK, 1, true) and piece or r
end
-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for _, w in ipairs(WAS) do -- an earlier install of this set: its old lines first
		local at = w[1] == p.path and not string.find(src, w[3], 1, true) and string.find(src, w[2], 1, true)
		if at then
			src = src:sub(1, at - 1) .. w[3] .. src:sub(at + #w[2])
			applied += 1
		end
	end
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		local piece = own(a, r)
		local there = string.find(src, piece, 1, true)
		while there do -- earlier installs wrote the same piece again when another thread's lines had come between: one stays
			local again = string.find(src, piece, there + #piece, true)
			if not again then break end
			src = src:sub(1, again - 1) .. src:sub(again + #piece)
			applied += 1
		end
		if not there then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	for i, alts in ipairs(p.either) do
		local there, fits = false, nil
		for _, h in ipairs(alts) do
			if string.find(src, h[2], 1, true) then there = true end
			if string.find(src, h[1], 1, true) then fits = fits or h end
		end
		if not there then
			assert(fits, ("choice %d not found in %s"):format(i, p.path))
			local at = string.find(src, fits[1], 1, true)
			src = src:sub(1, at - 1) .. fits[2] .. src:sub(at + #fits[1])
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local first = not ServerStorage:FindFirstChild("HuntInstallBackup")
local backup = ServerStorage:FindFirstChild("HuntInstallBackup") or Instance.new("Folder")
backup.Name = "HuntInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
if first then -- what stood in the place of a new script comes back with the undo
	for _, n in ipairs(NEW) do
		local was = find(n.path)
		if was then
			local copy = was:Clone()
			copy.Name = n.path
			if copy:IsA("BaseScript") then copy.Disabled = true end
			copy.Parent = backup
		end
	end
end
if not game:GetService("ReplicatedStorage"):FindFirstChild("Hunting") then
	local f = Instance.new("Folder")
	f.Name = "Hunting"
	f.Parent = game:GetService("ReplicatedStorage")
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("HuntInstallReport") or Instance.new("StringValue")
rv.Name = "HuntInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[HuntInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


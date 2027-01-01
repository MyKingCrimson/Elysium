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
	FirstWait = { 6, 10 }, NextWait = { 4, 8 }, -- seconds of walking in hunting grounds before a fresh trail shows
	LoseAt = 130, LoseAfter = 12, -- studs and seconds away from the trail before it is given up (no fault)
	Quarry = { 48, 58 }, -- studs from the last sign to the animal
	FreshLeg = { 34, 44 }, -- after the first bolt: one fresh sign this far on
	Gear = 2, Grounds = 90, -- seconds between looks at pack and place; studs round a zone that still count
}

-- STALK: it feeds (walk), its head comes up (the tell), it listens (stand still)
C.Stalk = {
	Tick = 0.1, Feed = { 1.8, 3.0 }, Tell = 0.5, Listen = { 1.1, 1.9 }, Grace = 0.3, -- grace: what a slow line costs is not your fault
	Still = 3, Run = 20, -- studs/s: below Still you are standing, above Run you are heard
	Hear = 75, HearRun = 45, Touch = 8, Stands = 5, -- Stands: a standing body in studs, for how much of it the grass hides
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
C.Seam = { Points = 5, Lead = 0.5, Beat = { 0.55, 0.1 }, Window = 0.16, PerTier = 0.01, CleanShare = 0.5, MostPrime = 3 } -- beat = [1] + [2] x the knife's old time

-- COUNT: what the hide is worth, line by line
C.Count = {
	Clean = 30, Hit = 15, Nerve = 20, NerveFar = 65,
	Trail = 20, TrailFault = 10, Roaming = 5, SeamClean = 6, SeamHit = 3,
	Chain = 4, ChainMost = 3, Large = 10, LargeFrom = 0.75, Coat = { 8, 14, 22 },
	Grades = { { "common", 0 }, { "fine", 50 }, { "superior", 78 }, { "masterwork", 102 } },
	Prime = { common = 0, fine = 1, superior = 1, masterwork = 2 },
}

-- EXPERIENCE of a whole tracked hunt (on top of today's kill and skin XP), by level: about 80 hours to 100
C.XP = {
	Points = { { 1, 20 }, { 10, 60 }, { 30, 170 }, { 50, 430 }, { 70, 900 }, { 85, 1350 }, { 100, 1550 } },
	Grade = { common = 0.7, fine = 1, superior = 1.2, masterwork = 1.45 },
	Chain = 0.05, Want = 0.5,
}

-- COATS: chance per hunt when its hour or weather is right; every hunt without one adds Dry
C.Coat = { Dry = 0.004, DryMost = 0.12 }
-- teach: the level up to which the species still teaches at full worth. kg = lightest, heaviest
-- coats: id, name, colour, belly, when = any | dawn | dusk | night | rain | fog | fullmoon, chance, extra = item it always gives
C.Species = {
	Hare = { teach = 20, kg = { 2, 6.5 }, prime = "PrimeHarePelt", print = "pad", sign = "Nibbled clover and round droppings", coats = {
		{ "Russet", "Russet", "#8e4f30", "#d6b08c", "dusk", 0.06 }, { "Ash", "Ash", "#5c5a5a", "#a9a6a2", "rain", 0.03 },
		{ "Silver", "Silver", "#d9dde2", "#f2f4f6", "dawn", 0.012, extra = "SilverHarePelt" } } },
	Grouse = { teach = 20, kg = { 0.5, 1.4 }, prime = "PrimePlume", print = "bird", sign = "A dust bath and one loose feather", coats = {
		{ "Copper", "Copper", "#96532f", "#c99a6a", "dusk", 0.06 }, { "Slate", "Slate", "#4b5560", "#8f9aa5", "fog", 0.03 },
		{ "Snow", "Snow", "#e8e9ea", "#ffffff", "dawn", 0.012 } } },
	Deer = { teach = 45, kg = { 55, 210 }, prime = "PrimeDeerHide", print = "hoof", sign = "Split hooves and a browsed twig", coats = {
		{ "Dark", "Dark", "#4d3424", "#8b6b4c", "rain", 0.06 }, { "Dappled", "Dappled", "#b98a5a", "#ecd9b8", "dawn", 0.03 },
		{ "White", "White", "#ece8df", "#fbf9f4", "fog", 0.01, extra = "WhiteStagAntler" } } },
	Boar = { teach = 60, kg = { 45, 190 }, prime = "PrimeBoarHide", print = "hoof", sign = "Turned earth and a muddied trunk", coats = {
		{ "Rust", "Rust", "#7a4428", "#a5744f", "dusk", 0.06 }, { "Black", "Black", "#211d1b", "#3c3532", "night", 0.03 },
		{ "Bristleback", "Silver Bristleback", "#8f9193", "#4a4340", "fog", 0.012 } } },
	Wolf = { teach = 80, kg = { 26, 72 }, prime = "PrimeWolfPelt", print = "paw", sign = "Four toes and claw marks", coats = {
		{ "Dun", "Dun", "#8c7350", "#c6b08a", "any", 0.05 }, { "Black", "Black", "#262626", "#4a4846", "rain", 0.03 },
		{ "Alpha", "Alpha", "#4f4b47", "#8d877f", "night", 0.012, extra = "AlphaWolfPelt" } } },
	Bear = { teach = 100, kg = { 110, 430 }, prime = "PrimeBearPelt", print = "paw", sign = "A clawed trunk, hair in the bark", coats = {
		{ "Cinnamon", "Cinnamon", "#8a5330", "#a8724a", "dusk", 0.05 }, { "Black", "Black", "#1f1c1b", "#3a3431", "night", 0.03 },
		{ "Pale", "Pale", "#cbbfa8", "#e3dac8", "fog", 0.01, extra = "GreatBearHeart" } } },
	MoonmarkedWolf = { teach = 100, kg = { 80, 165 }, prime = "PrimeMoonPelt", print = "paw", sign = "Prints that hold the moonlight", coats = {
		{ "Frost", "Frost", "#aebfd8", "#dfe8f5", "any", 0.05 }, { "Eclipse", "Eclipse", "#2b3045", "#596080", "fog", 0.03 },
		{ "FullMoon", "Full Moon", "#f0f3fb", "#ffffff", "fullmoon", 0.02, extra = "MoonCore" } } },
}
C.Scale = { 0.9, 1.18 } -- the smallest and largest body against today's model

-- THE ASK: one request at a time; it never runs out and is never lost
-- id, words (%s = species), v = { lowest, highest }
C.Asks = {
	{ id = "clean", words = "A %s with one clean shot" },
	{ id = "near", words = "A clean %s from within %d studs", v = { 22, 34 } },
	{ id = "heavy", words = "A %s of at least %s kg", v = { 0.55, 0.75 } },
	{ id = "seam", words = "A %s without a slip on the seam" },
	{ id = "trail", words = "A %s without losing the trail" },
}
C.AskSwap = 300 -- seconds between two swaps
C.BookDry = 500 -- cap of the counter of hunts without a coat

C.View = { Range = 160, Prints = 7, PrintGap = 3.4, Ray = 12, ArrowRange = 200, NeckFeed = -0.95, NeckListen = 0.4, NeckRate = 9 }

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
	shot: Shot?, seam: { clean: number, hit: number }, chain: number,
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
function R.signs(known: number, coat: number?): number
	local T = C.Trail
	return (known >= T.KnownAfter and T.KnownSigns or T.Signs) + (coat and 1 or 0)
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

-- the stalk --------------------------------------------------------------------
function R.feed(rng: any, rank: number, downwind: boolean): number
	local S = C.Stalk
	return between(rng, S.Feed) * S.Ranks[rank].feed * (downwind and S.Downwind or 1)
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
			add(("Nerve, %d studs"):format(math.floor(s.dist + 0.5)), math.floor(N.Nerve * math.clamp(1 - (s.dist - C.Bow.Near) / (N.NerveFar - C.Bow.Near), 0, 1) + 0.5), "add")
		end
	end
	local faults = h.faults + h.spooked
	if h.tracked then add(faults == 0 and "Trail held" or "Trail", math.max(0, N.Trail - N.TrailFault * faults), faults == 0 and "perfect" or "add") else add("Chance meeting", N.Roaming, "add") end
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
export type Entry = { n: number, best: number, coats: number } -- coats: 1, 2, 4 added up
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
			out.kinds[id] = { n = math.floor(num(e.n, 0, 1e9)), best = num(e.best, 0, C.Species[id].kg[2]), coats = math.floor(num(e.coats, 0, 7)) }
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
-- writes one finished hunt; returns whether the weight and the coat are new
function R.write(book: Book, h: Hunt): (boolean, boolean)
	local e = book.kinds[h.id] or { n = 0, best = 0, coats = 0 }
	book.kinds[h.id] = e
	local kg, hadOne = R.kg(h.id, h.size), e.n > 0
	local record = kg > e.best
	e.n += 1
	e.best = math.max(e.best, kg)
	local bit = h.coat and 2 ^ (h.coat - 1) or 0
	local fresh = bit > 0 and math.floor(e.coats / bit) % 2 == 0
	if fresh then e.coats += bit end
	if h.tracked then book.dry = h.coat and 0 or math.min(book.dry + 1, C.BookDry) end
	return record and hadOne, fresh
end
function R.hasCoat(e: Entry?, i: number): boolean
	return e ~= nil and math.floor(e.coats / 2 ^ (i - 1)) % 2 == 1
end

return R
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

local KIND = { add = "Ink", perfect = "Verdigris", luck = "Verdigris", mult = "Tide", crit = "Masterwork", miss = "Alarm", soft = "InkSoft" }
function J.color(kind: string?): Color3
	return UI.Color[KIND[kind or "add"] or "Ink"] or Color3.fromHex("#D9837B") -- the rose of a masterwork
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
	if CJ then return CJ.judge(at, text, kind == "soft" and "good" or kind) end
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
	if CJ then return (CJ.tally(parent, { lines = lines, position = props.Position, size = props.Size })) end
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
-- Dependencies: HuntConfig, ObjectPool, CharacterLayers (arm poses), ElysiumUI, QualityService. Client only.
-- Public: sign(at, print, fresh), lines(from, list, print), cold(i), clear(), bow(char, id, draw), arrow(from, to), mood(model, hints), step(dt).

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
-- Prints: a dark mark on the ground and a small mark above the grass, so you follow them with your head up
---------------------------------------------------------------------------
local EARTH = Color3.fromHex("#2a201a")
-- toes of each kind of print: { x, z, width, length } on a mark one stud wide
local SHAPE = {
	hoof = { { -0.17, 0, 0.26, 0.8 }, { 0.17, 0, 0.26, 0.8 } },
	paw = { { 0, 0.2, 0.56, 0.44 }, { -0.28, -0.2, 0.2, 0.28 }, { 0, -0.34, 0.2, 0.28 }, { 0.28, -0.2, 0.2, 0.28 } },
	pad = { { -0.18, -0.2, 0.22, 0.5 }, { 0.18, -0.2, 0.22, 0.5 }, { 0, 0.3, 0.2, 0.26 } },
	bird = { { 0, -0.1, 0.12, 0.8 }, { -0.22, -0.2, 0.12, 0.5 }, { 0.22, -0.2, 0.12, 0.5 } },
}
local pool = ObjectPool.new(function()
	local p = Instance.new("Part")
	p.Name = "Print"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(1, 0.05, 1)
	local g = UI.new("SurfaceGui", { Name = "Ground", Face = Enum.NormalId.Top, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(64, 64), LightInfluence = 1, MaxDistance = 90, Parent = p })
	local b = UI.new("BillboardGui", { Name = "Mark", Size = UDim2.fromScale(0.75, 0.75), StudsOffsetWorldSpace = Vector3.new(0, 0.5, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 75, Parent = p })
	for i = 1, 4 do
		for _, gui in { g, b } do
			local f = UI.new("Frame", { Name = "Toe" .. i, AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Parent = gui })
			UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
		end
	end
	return p
end, 40)

local function shape(p: any, kind: string, strength: number)
	local toes = SHAPE[kind] or SHAPE.paw
	for _, gui in { p.Ground, p.Mark } do
		local mark = gui == p.Mark
		for i = 1, 4 do
			local f, s = gui["Toe" .. i], toes[i]
			f.Visible = s ~= nil
			if s then
				f.Position, f.Size = UDim2.fromScale(0.5 + s[1], 0.5 + s[2]), UDim2.fromScale(s[3], s[4])
				f.BackgroundColor3 = mark and UI.Color.Ink or EARTH
				f.BackgroundTransparency = mark and (1 - strength * 0.75) or (1 - strength * 0.85)
			end
		end
	end
end

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude
local function put(at: Vector3, yaw: number, kind: string, strength: number, size: number): any
	ground.FilterDescendantsInstances = { folder, workspace:FindFirstChild("Creatures") :: any, game:GetService("Players").LocalPlayer.Character :: any }
	local hit = workspace:Raycast(at + Vector3.new(0, C.View.Ray, 0), Vector3.new(0, -C.View.Ray * 2, 0), ground)
	local p = pool:take() :: Part
	local pos, up = hit and hit.Position or at, hit and hit.Normal or Vector3.yAxis
	local ahead = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	p.Size = Vector3.new(size, 0.05, size)
	p.CFrame = CFrame.lookAt(pos, pos + (ahead - up * ahead:Dot(up)).Unit, up) + up * 0.04
	shape(p, kind, strength)
	p.Parent = folder
	return p
end

local shown: { { any } } = {} -- one list per line; list 0 = the sign itself
local beacon: any = nil
local function drop(list: { any }?) for _, p in list or {} do pool:give(p) end end

function V.clear()
	for _, l in shown do drop(l) end
	table.clear(shown)
	if beacon then beacon:Destroy() beacon = nil end
end

-- a sign to walk to: a cluster of prints, and one word above it with how far it is
function V.sign(at: Vector3, kind: string, fresh: boolean?)
	V.clear()
	local list = {}
	for i = 1, 4 do table.insert(list, put(at + Vector3.new(math.cos(i * 1.9) * 1.6, 0, math.sin(i * 1.9) * 1.6), i * 1.3, kind, 1, 1)) end
	shown[#shown + 1] = list
	local p = list[1]
	beacon = UI.new("BillboardGui", { Size = UDim2.fromOffset(200, 34), StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 150, Adornee = p, Parent = folder })
	UI.halo(UI.text("HudValue", fresh and "Fresh sign" or "Prints", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = fresh and UI.Color.Verdigris or UI.Color.Ink, Parent = beacon }))
end

-- the lines leading off a sign. The true one is crisp and even, the others blur and wander
function V.lines(from: Vector3, list: { any }, kind: string)
	V.clear()
	local per = Quality.GetLevel() == 0 and math.ceil(C.View.Prints * 0.6) or C.View.Prints
	for i, l in list do
		local to, crisp = l[1] :: Vector3, l[2] == 1
		local way = (to - from) * Vector3.new(1, 0, 1)
		local dir = way.Unit
		local side, yaw = Vector3.new(-dir.Z, 0, dir.X), math.atan2(-dir.X, -dir.Z)
		local gap, prints = way.Magnitude / (per + 1), {}
		for k = 1, per do
			local off = (k % 2 == 0 and 0.45 or -0.45) + (crisp and 0 or math.noise(k * 1.7, i) * 2.2)
			table.insert(prints, put(from + dir * (gap * k + 1) + side * off, yaw + (crisp and 0 or math.noise(i, k * 2.3) * 1.2), kind, crisp and 1 or 0.55, crisp and 1 or 0.85))
		end
		shown[i] = prints
	end
end
function V.cold(i: number)
	drop(shown[i])
	shown[i] = {}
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
	arrow.Transparency = b.draw and 0 or 1;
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

local Hud = { onSwap = nil :: (() -> ())? }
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
function Hud.told(d: any)
	top.Visible = true
	stepsTo(d.i, d.need)
	local parts = {}
	if d.kg then table.insert(parts, ("%s kg"):format(tostring(d.kg)) .. (d.large and ", a large one" or "")) end
	if d.coat then table.insert(parts, d.coat .. " hair on a thorn") end
	title.Text = d.name .. (#parts > 0 and "  ·  " .. table.concat(parts, "  ·  ") or "")
	title.TextColor3 = d.coat and J.color("crit") or Col.Ink
	under.Text = d.lines and d.sign .. ". Follow the sharper prints." or d.sign .. ". It is close now."
end
function Hud.say(text: string, kind: string?)
	top.Visible = true
	under.Text = text
	under.TextColor3 = kind and J.color(kind) or Col.InkSoft
end
function Hud.gone()
	local mark = title.Text
	task.delay(2.5, function() if title.Text == mark then top.Visible = false title.Text = "" under.TextColor3 = Col.InkSoft end end)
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
local seamBox = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromOffset(WIDE, 60), BackgroundTransparency = 1, Visible = false, Parent = root })
UI.new("Frame", { Position = UDim2.new(0, 0, 0.5, -1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Col.InkFaint, BorderSizePixel = 0, Parent = seamBox })
local hint = UI.text("HudLabel", "", { Position = UDim2.fromOffset(0, -18), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = CENTER, Parent = seamBox })
UI.halo(hint)
local points, bands = {}, {}
for i = 1, C.Seam.Points do
	bands[i] = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(i / C.Seam.Points, 0.5), BackgroundColor3 = Col.Ink, BackgroundTransparency = 0.75, BorderSizePixel = 0, Parent = seamBox })
	points[i] = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(i / C.Seam.Points, 0.5), Size = UDim2.fromOffset(9, 9), Rotation = 45, BorderSizePixel = 0, Parent = seamBox })
end
local knife = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(3, 34), BackgroundColor3 = Col.Ink, BorderSizePixel = 0, Parent = seamBox })
local seam: any = nil
function Hud.seam(view: any)
	seam = view
	seamBox.Visible = true
	hint.Text = UI.styleText("HudLabel", UI.isTouch() and "Tap on each point" or "Press on each point")
	for i, p in points do
		p.BackgroundColor3, p.Size = Col.InkSoft, UDim2.fromOffset(9, 9)
		bands[i].Size = UDim2.fromOffset(view.window * 2 / view.beat * WIDE / view.n, 18)
	end
end
function Hud.cut(word: string, i: number)
	local p = points[i]
	if not p then return end
	p.BackgroundColor3 = J.color(word == "clean" and "perfect" or word == "hit" and "add" or "miss")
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
local card: any = nil
function Hud.count(d: any)
	if card then card:Destroy() end
	local rows = #d.lines
	local panel = UI.panel({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -UI.Size.HudMargin, 0.5, 0), Size = UDim2.fromOffset(280, 134 + rows * 20 + (d.asked and 20 or 0)), Parent = root }, { plate = true })
	card = panel
	UI.topRule(panel, d.coat and J.color("crit") or nil)
	UI.text("CardTitle", d.name, { Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 22), Parent = panel })
	local notes = { tostring(d.kg) .. " kg" }
	if d.record then table.insert(notes, "your largest") end
	if d.coat then table.insert(notes, d.coat .. " coat" .. (d.fresh and ", new in your journal" or "")) end
	UI.text("Small", table.concat(notes, "  ·  "), { Position = UDim2.fromOffset(16, 34), Size = UDim2.new(1, -32, 0, 18), TextColor3 = (d.record or d.fresh) and J.color("luck") or Col.InkSoft, Parent = panel })
	local lasts = J.tally(panel, d.lines, { Position = UDim2.fromOffset(16, 60), Size = UDim2.new(1, -32, 0, rows * 20) })
	task.delay(lasts, function()
		if panel ~= card then return end
		local y = 68 + rows * 20
		UI.grade(d.grade, { Position = UDim2.fromOffset(16, y), Size = UDim2.new(0.6, 0, 0, 16), Parent = panel }, { reveal = true })
		UI.text("HudValue", tostring(d.total), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, y), Size = UDim2.fromOffset(60, 16), TextXAlignment = Enum.TextXAlignment.Right, Parent = panel })
		if d.prime > 0 then UI.text("Small", d.prime == 1 and "1 prime hide" or d.prime .. " prime hides", { Position = UDim2.fromOffset(16, y + 20), Size = UDim2.new(1, -32, 0, 18), TextColor3 = Col.Ink, Parent = panel }) end
		if d.asked then UI.text("Small", "Asked for, and brought in", { Position = UDim2.fromOffset(16, y + 40), Size = UDim2.new(1, -32, 0, 18), TextColor3 = Col.Verdigris, Parent = panel }) end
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
local WHEN = { any = "any hour", dawn = "at dawn", dusk = "at dusk", night = "by night", rain = "in the rain", fog = "in fog", fullmoon = "under a full moon" }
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
function Hud.openBook()
	Hud.closeBook()
	if not data then return end
	page = UI.panel({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0), Size = UDim2.fromOffset(460, 590), Parent = root }, { frieze = true })
	UI.setOverlay("HuntJournal", true)
	UI.text("WindowTitle", "Hunter's journal", { Position = UDim2.fromOffset(20, 24), Size = UDim2.new(1, -40, 0, 28), Parent = page })
	UI.text("Eyebrow", "Asked for now", { Position = UDim2.fromOffset(20, 62), Size = UDim2.new(1, -40, 0, 14), Parent = page })
	UI.text("CardTitle", data.ask or "Nothing yet", { Position = UDim2.fromOffset(20, 78), Size = UDim2.new(1, -170, 0, 24), TextWrapped = true, Parent = page })
	local swap = UI.button(data.swap > 0 and ("In %d min"):format(math.ceil(data.swap / 60)) or "Ask for another", function() if data.swap <= 0 and Hud.onSwap then Hud.onSwap() end end, { Position = UDim2.new(1, -150, 0, 68), Size = UDim2.fromOffset(130, 38), Parent = page })
	UI.text("Small", ("Brought in: %d  ·  Chain of clean hunts: %d of %d"):format(data.asks, data.chain, C.Count.ChainMost), { Position = UDim2.fromOffset(20, 108), Size = UDim2.new(1, -40, 0, 18), Parent = page })
	UI.divider({ Position = UDim2.fromOffset(20, 130), Size = UDim2.new(1, -40, 0, 9), Parent = page })
	for n, id in K.CreatureOrder do
		local sp, e = C.Species[id], data.kinds[id]
		if not sp then continue end
		local row = UI.new("Frame", { Position = UDim2.fromOffset(20, 88 + n * 54), Size = UDim2.new(1, -40, 0, 50), BackgroundTransparency = 1, Parent = page })
		UI.text("CardTitle", K.Creatures[id].name, { Size = UDim2.new(0.5, 0, 0, 22), TextColor3 = e and Col.Ink or Col.InkFaint, Parent = row })
		UI.text("Small", e and ("%d taken  ·  largest %s kg"):format(e.n, tostring(e.best)) or "Not taken yet", { Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.5, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
		for i, c in sp.coats do
			local has = R.hasCoat(e, i)
			local cell = UI.new("Frame", { Position = UDim2.new((i - 1) / 3, 0, 0, 24), Size = UDim2.new(1 / 3, -6, 0, 20), BackgroundTransparency = 1, Parent = row })
			local chip = UI.new("Frame", { Position = UDim2.fromOffset(0, 4), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = has and Color3.fromHex(c[3]) or Col.Surface2, BorderSizePixel = 0, Parent = cell })
			UI.stroke(chip, has and Col.InkSoft or Col.Rule)
			UI.text("Flag", has and c[2] or WHEN[c[5]], { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -18, 1, 0), TextColor3 = has and Col.Ink or outNow(id, i) and Col.Verdigris or Col.InkFaint, Parent = cell })
		end
	end
	UI.button("Close", Hud.closeBook, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(140, 38), Parent = page })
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
table.insert(NEW, { path = 'ServerScriptService.HuntService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the hunt on the server: trails, animals that listen, the hunting bow (animals only), the seam, the count, the journal.
-- Dependencies: HuntConfig, HuntRules, WorldTime; HuntingService (spawning, corpses, skinning) calls it through lines marked [ElysiumHunt].
-- Public: init(H, S), raise(player, def), request(player, what, a), admin(player, species?, coat?), and for HuntingService only:
--         quarry, dress, born, minds, hurt, fell, seam, most, finish.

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
	for id, e in b.kinds do out.kinds[id] = { n = e.n, best = e.best, coats = e.coats } end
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
	if by then push(by, "Gone", { why = why, prey = st.def.behaviour == "flee" }) end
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

-- grass and brambles, once the grass thread's module is installed: how much further away you seem to be
local function cover(r: Root): number
	local module = ReplicatedStorage:FindFirstChild("GrassCover")
	if not module then return 1 end
	local feet = r.root.Position - Vector3.new(0, 3, 0)
	local ok, v = pcall(function()
		local G = require(module) :: any
		return (1 + G.hide(feet, C.Stalk.Stands)) / G.noise(feet)
	end)
	return ok and v or 1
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
		setMood(st, "feed", t, R.feed(rng, st.q.rank, st.scent))
		st.hum.WalkSpeed = 4
		local a = rng:NextNumber() * math.pi * 2
		st.hum:MoveTo(st.root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * 4)
	end
end
-- HuntingService asks before its own behaviour: true = this animal is being stalked, leave it be
function M.minds(st: any): boolean return st.mood ~= nil end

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

-- which animal made this trail: what lives here now, what your level can skin; rather what still teaches you
local function choose(player: Player, zone: any): string?
	local level, weights = levelOf(player), {}
	for id, w in zone and zone.weights or {} do
		local sp, def = C.Species[id], K.Creatures[id]
		if sp and def and def.huntLvl <= level then weights[id] = w * (sp.teach >= level and 1 or 0.3) end
	end
	local w = world()
	return H.pick({ weights = weights }, w.hour >= 6 and w.hour < 18, w.fullMoon)
end

local function begin(player: Player, h: any, r: Root, forced: string?, coat: number?): boolean
	local b = book(player)
	local id = forced or choose(player, h.zone)
	if not (b and id) then return false end
	local v = flat(r.root.AssemblyLinearVelocity)
	local heading = yawOf(v.Magnitude > 1 and v or r.root.CFrame.LookVector)
	for _ = 1, 8 do
		local cone = math.rad(C.Trail.FirstCone)
		local yaw = heading + rng:NextNumber(-cone, cone)
		local p = grounded(r.root.Position - Vector3.new(0, 3, 0), yaw, rng:NextNumber(C.Trail.First[1], C.Trail.First[2]))
		if p then
			local known = b.kinds[id] and b.kinds[id].n or 0
			coat = coat or R.coat(rng, id, world(), b.dry)
			h.trail = {
				q = { by = player, id = id, size = R.size(rng), coat = coat, rank = R.rank(levelOf(player)), faults = 0, spooked = 0 },
				need = R.signs(known, coat), i = 0, sign = p, yaw = yaw, phase = "seek",
			}
			push(player, "Sign", { at = p, print = C.Species[id].print })
			return true
		end
	end
	return false
end

local function release(player: Player, h: any, r: Root): boolean
	local tr = h.trail
	local away = flat(tr.sign - r.root.Position)
	local base = tr.yaw or yawOf(away.Magnitude > 1 and away or r.root.CFrame.LookVector)
	for try = 0, 9 do
		local yaw = base + (try % 2 == 0 and 1 or -1) * math.ceil(try / 2) * 0.3
		local p = grounded(tr.sign, yaw, rng:NextNumber(C.Trail.Quarry[1], C.Trail.Quarry[2]))
		local model = p and H.spawn(tr.q.id, p, nil, tr.q)
		local st = model and H.creatures()[model]
		if st then
			tr.phase, tr.st = "stalk", st
			setMood(st, "feed", os.clock(), R.feed(rng, tr.q.rank, false))
			push(player, "Near", { model = model, at = p })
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
	local sp, name = C.Species[q.id], K.Creatures[q.id].name
	local told: any = { i = tr.i, need = tr.need, name = C.Stalk.Ranks[q.rank].name .. name, sign = sp.sign }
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
				return push(player, "Sign", { at = p, print = C.Species[tr.q.id].print, fresh = true })
			end
			dropChain(player)
			return endTrail(player, h, "lost")
		end
		if d < T.LoseAt then tr.far = nil return end
		tr.far = tr.far or t
		if t - tr.far > C.Stalk.Abandon then H.despawn(st) endTrail(player, h, "far") end
		return
	end
	local d = flat(tr.sign - pos).Magnitude
	if tr.phase == "seek" and d < T.Arrive then return readSign(player, h, r) end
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
		elseif h.draw and now() - h.draw > C.Bow.MaxHold then h.draw = nil h.char:SetAttribute("HuntDraw", nil) push(player, "Slack") end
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
	end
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
	s.seam = { t0 = now() + N.Lead, beat = beat, window = N.Window + N.PerTier * (knife and knife.tier or 1), clean = 0, hit = 0, last = 0 }
	s.dur = N.Lead + beat * N.Points + 0.35
	s.corpse = corpse
	return s.dur
end
function M.seamView(s: any): any return { t0 = s.seam.t0, beat = s.seam.beat, window = s.seam.window, n = C.Seam.Points } end
function actions.cut(player: Player, _, a: any): any
	local s, t = H.session(player), when(a)
	if not (s and s.seam and t) then return nil end
	local m = s.seam
	local i = math.clamp(math.floor((t - m.t0) / m.beat + 0.5), 1, C.Seam.Points)
	if i <= m.last then return nil end -- one cut a point
	m.last = i
	local word = R.judge(math.abs(t - m.t0 - i * m.beat), m.window, C.Seam.CleanShare)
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
		shot = corpse.shots and corpse.shots[player] or nil, seam = { clean = m.clean, hit = m.hit }, chain = 0,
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
	local record, fresh = R.write(b, hunt)
	local xp = R.xp(hunt, levelOf(player), grade, asked)
	if xp > 0 then S.addXP(player, "Hunting", xp, "hunt") end
	if asked then
		b.asks += 1
		b.ask = R.ask(rng, askable(levelOf(player)), ask)
	end
	push(player, "Count", {
		lines = lines, total = total, grade = grade, flawless = flawless, xp = xp, name = C.Stalk.Ranks[q.rank].name .. K.Creatures[corpse.id].name,
		kg = R.kg(corpse.id, q.size), record = record, coat = coat and coat[2] or nil, fresh = fresh, chain = hunt.chain, prime = prime,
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
		if not res or not res.to then return end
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
-- the grass lies flat along the true line, once the grass thread's module is installed
local trailModule = ReplicatedStorage:FindFirstChild("GrassTrail")
local GRASS: any = trailModule and require(trailModule) or nil
local function flatten(from: Vector3?, to: Vector3?)
	if not GRASS then return end
	if from and to then GRASS.set("hunt", { from, to }, { Width = 1.2, Seconds = 90 }) else GRASS.clear("hunt") end
end
local quarry: Model? = nil
local ENDS = { lost = "It is gone. A fresh trail will show as you walk on.", far = "You left the trail behind.", ground = "The trail ends on hard ground.", other = "Another hunter took it." }
local GONE = { moved = "It saw you move.", close = "Too close.", arrow = "The arrow went wide." }
local told: { [string]: (any) -> () } = {
	Sign = function(d)
		print_, quarry = d.print, nil
		V.sign(d.at, d.print, d.fresh)
		if d.fresh then Hud.say("It ran, but it left a fresh sign.", "luck") end
	end,
	Read = function(d)
		J.sound("ring", d.coat and 1.4 or 1, 0.25)
		if d.coat then J.sound("slam", 1.2, 0.2) end
		Hud.told(d)
		if d.lines then
			V.lines(d.at, d.lines, print_)
			for _, l in d.lines do if l[2] == 1 then flatten(d.at, l[1]) end end
		else
			V.clear()
		end
	end,
	Cold = function(d)
		V.cold(d.i)
		J.sound("step", 0.7, 0.3)
		Hud.say("These prints give out. Back to the sharper line.", "miss")
	end,
	Near = function(d)
		quarry = d.model
		Hud.say("Walk while it feeds, stand still when its head comes up.")
	end,
	Gone = function(d)
		J.sound("slam", 1.5, 0.25)
		Hud.say((GONE[d.why] or "It heard you.") .. (d.prey and "" or " It is coming for you."), "miss")
	end,
	End = function(d)
		quarry = nil
		V.clear()
		flatten()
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
			if root then V.mood(m, (bowUp ~= nil or m == quarry) and (root.Position - eye).Magnitude < 110) end
		end
	end
	local at, dir
	if bowUp then
		at, dir = aim()
		Hud.ring(not UI.anyOverlay() and { at = at, held = drawn and now() - drawn or nil, window = windowNow(dir) } or nil)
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
H.dropTo, H.pick, H.combat, H.playerRoots, H.despawn = dropTo, pickCreature, combat, playerRoots, despawn -- [ElysiumHunt]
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


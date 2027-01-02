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

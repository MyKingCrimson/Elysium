-- Elysium: Ringbearers — horse breeds, stats, traits and the roller (shared)
-- Put this ModuleScript in ReplicatedStorage, named "HorseData".
--
-- A horse is plain data (saved as-is):
--   { id, name, breed, rarity, stats = { Speed, Stamina, Acceleration, Handling, Vitality } (ratings 0..1.15),
--     traits = { traitId... }, look = { ...see HorseLook }, iconic = id or nil, price }
-- Ratings become real numbers through H.derive. Rolls happen on the server only.

local H = {}

---------------------------------------------------------------------------
-- Stats: what a rating of 0 and 1 mean. Legendary horses can go past 1.
---------------------------------------------------------------------------
H.StatOrder = { "Speed", "Stamina", "Acceleration", "Handling", "Vitality" }
H.StatInfo = {
	Speed = { desc = "Canter and gallop speed." },
	Stamina = { desc = "How long it can gallop before it is winded." },
	Acceleration = { desc = "How quickly it gets up to speed." },
	Handling = { desc = "How tightly it turns." },
	Vitality = { desc = "How much punishment it takes." },
}
local function lerp(a, b, t) return a + (b - a) * t end

---------------------------------------------------------------------------
-- Rarity of a roll. Odds in percent; band = where in the breed's range its
-- stats land; bonus = extra boosted stats past the breed's best.
---------------------------------------------------------------------------
H.RarityOrder = { "common", "uncommon", "rare", "legendary", "unique" }
H.Rarity = {
	common = { odds = 55, band = { 0.0, 0.55 }, traits = { 0, 1 }, quirk = 0.4, bonus = 0, price = { 80, 180 } },
	uncommon = { odds = 28, band = { 0.25, 0.75 }, traits = { 1, 1 }, quirk = 0.15, bonus = 0, price = { 200, 420 } },
	rare = { odds = 12.5, band = { 0.45, 0.9 }, traits = { 2, 2 }, quirk = 0, bonus = 0, price = { 450, 900 } },
	legendary = { odds = 4, band = { 0.7, 1.0 }, traits = { 2, 2 }, quirk = 0, bonus = 1, golden = true, price = { 950, 1800 } },
	unique = { odds = 0.5, price = { 2600, 3200 } }, -- one of the iconic horses
}
H.RollCost = 20 -- Silver Marks per reroll
H.Pity = 60 -- rolls without a legendary or better before one is guaranteed
H.MaxHorses = 3

---------------------------------------------------------------------------
-- Breeds: stat ranges (ratings), size, coats with weights, and how often
-- they get face and leg markings.
---------------------------------------------------------------------------
H.BreedOrder = { "Cob", "Palfrey", "Steppe", "Draft", "Destrier", "Sandrunner" }
H.Breeds = {
	Cob = {
		name = "Hearthholm Cob", weight = 30,
		desc = "The farm horse of the Hearthholm valley. Steady, forgiving and found in every yard.",
		stats = { Speed = { 0.25, 0.55 }, Stamina = { 0.4, 0.7 }, Acceleration = { 0.35, 0.6 }, Handling = { 0.35, 0.6 }, Vitality = { 0.45, 0.7 } },
		scale = { 0.96, 1.04 },
		coats = { bay = 30, brown = 20, chestnut = 20, black = 10, grey = 8, roan = 6, pinto = 6 },
		face = 0.45, legs = 0.4, mane = { normal = 6, long = 2, roached = 1, braided = 1 }, tail = { full = 8, knot = 1 },
	},
	Palfrey = {
		name = "Orchard Palfrey", weight = 25,
		desc = "Bred in the Orchard for a smooth, quick ride between the hamlets. Light on its feet.",
		stats = { Speed = { 0.35, 0.6 }, Stamina = { 0.3, 0.6 }, Acceleration = { 0.5, 0.8 }, Handling = { 0.55, 0.85 }, Vitality = { 0.3, 0.55 } },
		scale = { 0.94, 1.02 },
		coats = { chestnut = 25, bay = 20, palomino = 15, buckskin = 12, grey = 12, dapple = 8, champagne = 5, leopard = 4, cremello = 3 },
		face = 0.5, legs = 0.45, mane = { normal = 4, long = 4, running = 2 }, tail = { full = 1 },
	},
	Steppe = {
		name = "Ashfell Steppe Pony", weight = 16,
		desc = "Small, shaggy and tireless. Ashfell herders say a steppe pony will outlast its rider.",
		stats = { Speed = { 0.2, 0.5 }, Stamina = { 0.65, 0.95 }, Acceleration = { 0.55, 0.8 }, Handling = { 0.6, 0.9 }, Vitality = { 0.35, 0.6 } },
		scale = { 0.84, 0.92 },
		coats = { dun = 30, grullo = 20, reddun = 15, buckskin = 15, roan = 10, appaloosa = 8, pinto = 5 },
		face = 0.2, legs = 0.15, mane = { roached = 4, wild = 3, long = 2 }, tail = { full = 3, knot = 1 },
	},
	Draft = {
		name = "Brewham Draft", weight = 12,
		desc = "Brewham's great wagon horses. Slow to get going, nearly impossible to stop.",
		stats = { Speed = { 0.1, 0.4 }, Stamina = { 0.45, 0.75 }, Acceleration = { 0.15, 0.4 }, Handling = { 0.2, 0.45 }, Vitality = { 0.7, 1.0 } },
		scale = { 1.08, 1.18 },
		coats = { black = 25, bay = 25, grey = 20, chestnut = 20, roan = 10 },
		face = 0.8, legs = 0.85, feather = true, mane = { normal = 3, long = 3, braided = 3 }, tail = { full = 3, braided = 2 },
	},
	Destrier = {
		name = "Sangrata Destrier", weight = 9,
		desc = "The warhorse of Vessina Sangrata, bred for the charge. Strong in every way.",
		stats = { Speed = { 0.5, 0.8 }, Stamina = { 0.45, 0.75 }, Acceleration = { 0.4, 0.7 }, Handling = { 0.4, 0.7 }, Vitality = { 0.6, 0.9 } },
		scale = { 1.02, 1.1 },
		coats = { black = 30, dapple = 25, darkbay = 25, grey = 10, leopard = 5, perlino = 3 },
		face = 0.35, legs = 0.3, mane = { long = 5, normal = 2, running = 2, braided = 2 }, tail = { full = 4, knot = 2 },
	},
	Sandrunner = {
		name = "Kairos Sandrunner", weight = 8,
		desc = "Lean desert runners from the City of Kairos. Nothing on four legs is faster, or more fragile.",
		stats = { Speed = { 0.65, 0.95 }, Stamina = { 0.5, 0.8 }, Acceleration = { 0.6, 0.9 }, Handling = { 0.5, 0.8 }, Vitality = { 0.2, 0.45 } },
		scale = { 0.95, 1.03 },
		coats = { grey = 25, fleabit = 20, chestnut = 15, champagne = 15, bay = 15, black = 10 },
		face = 0.45, legs = 0.4, mane = { normal = 6, roached = 3, long = 1 }, tail = { full = 1 },
	},
}

---------------------------------------------------------------------------
-- Coats. tier: 0 common .. 3 very rare (adds to the price).
-- coat/shade/points/mane/tail/muzzle as hex; pattern adds markings on top.
---------------------------------------------------------------------------
H.Coats = {
	bay = { name = "Bay", tier = 0, coat = "#7a4426", points = "#221a17", mane = "#1c1512" },
	darkbay = { name = "Dark bay", tier = 0, coat = "#4a2a1a", points = "#18120f", mane = "#141010" },
	brown = { name = "Seal brown", tier = 0, coat = "#553522", points = "#1d1510", mane = "#17110e" },
	chestnut = { name = "Chestnut", tier = 0, coat = "#8e4a24", points = "#7a3f1f", mane = "#73391b", flaxen = 0.3 },
	black = { name = "Black", tier = 0, coat = "#221d1b", points = "#151211", mane = "#121010" },
	grey = { name = "Grey", tier = 0, coat = "#aaa59d", points = "#5e5a55", mane = "#d8d4cc" },
	dapple = { name = "Dapple grey", tier = 1, coat = "#8b8883", points = "#45423f", mane = "#cfcac2", pattern = "dapple", patternColor = "#cdc9c1" },
	palomino = { name = "Palomino", tier = 1, coat = "#cf9d4c", points = "#c08e44", mane = "#f1e7cf" },
	buckskin = { name = "Buckskin", tier = 1, coat = "#c99a5a", points = "#201914", mane = "#1a1410" },
	dun = { name = "Dun", tier = 1, coat = "#b8956a", points = "#2a2018", mane = "#2a2018", pattern = "dorsal" },
	reddun = { name = "Red dun", tier = 1, coat = "#c27e4e", points = "#7c3f24", mane = "#6e3820", pattern = "dorsal" },
	grullo = { name = "Grullo", tier = 1, coat = "#7a746a", points = "#2a2622", mane = "#25211e", pattern = "dorsal" },
	roan = { name = "Roan", tier = 1, coat = "#7a4426", points = "#221a17", mane = "#1c1512", pattern = "roan", patternColor = "#d9d0c4", base = { "bay", "black", "chestnut" } },
	pinto = { name = "Pinto", tier = 2, coat = "#7a4426", points = "#221a17", mane = "#1c1512", pattern = "pinto", patternColor = "#ebe5da", base = { "bay", "black", "chestnut", "palomino" } },
	leopard = { name = "Leopard spotted", tier = 2, coat = "#ece6da", points = "#8b8780", mane = "#7a7068", pattern = "leopard", patternColor = "#2a201a" },
	appaloosa = { name = "Appaloosa", tier = 2, coat = "#7a4426", points = "#221a17", mane = "#1c1512", pattern = "appaloosa", patternColor = "#ebe5da", base = { "bay", "black", "chestnut", "grullo" } },
	champagne = { name = "Champagne", tier = 2, coat = "#c9a771", points = "#8c6c48", mane = "#9c7a50", shine = 0.06 },
	fleabit = { name = "Flea-bitten grey", tier = 2, coat = "#ddd8cf", points = "#8b8780", mane = "#e6e1d8", pattern = "fleabit", patternColor = "#6b3b22" },
	cremello = { name = "Cremello", tier = 3, coat = "#ece0c6", points = "#e0d0b0", mane = "#f6efe0", hoof = "#c9b89a", muzzle = "#d9b9a0" },
	perlino = { name = "Perlino", tier = 3, coat = "#e6d2ab", points = "#b88f63", mane = "#a8825a", hoof = "#c9b89a", muzzle = "#d9b9a0" },
}
H.FaceNames = { none = nil, star = "star", strip = "strip", blaze = "blaze", bald = "bald face", snip = "snip" }
H.LegNames = { coronet = "coronet", sock = "sock", stocking = "stocking" }

---------------------------------------------------------------------------
-- Traits. mods multiply derived values (Speed = both gaits, Gallop = gallop
-- only). golden traits only come on legendary horses; quirks are faults.
---------------------------------------------------------------------------
H.Traits = {
	Fleet = { name = "Fleet", desc = "Top speed +6%.", mods = { Speed = 1.06 } },
	Tireless = { name = "Tireless", desc = "Gallop drains stamina 25% slower.", mods = { Drain = 0.75 } },
	QuickStart = { name = "Quick Off the Mark", desc = "Gets up to speed 35% faster.", mods = { Accel = 0.65 } },
	Nimble = { name = "Nimble", desc = "Turns 30% tighter.", mods = { Turn = 1.3 } },
	Ironhide = { name = "Ironhide", desc = "Vitality +20%.", mods = { Vitality = 1.2 } },
	Steady = { name = "Steady", desc = "Takes 15% less damage.", mods = { Guard = 0.15 } },
	Surefooted = { name = "Surefooted", desc = "Climbs steep slopes other horses refuse.", mods = { Slope = 75 } },
	SecondWind = { name = "Second Wind", desc = "Stamina recovers 50% faster.", mods = { Regen = 1.5 } },
	Swimmer = { name = "Strong Swimmer", desc = "Loses no speed in deep water.", mods = { Swim = 1 } },
	Loyal = { name = "Loyal", desc = "Comes the moment it is called.", mods = { Loyal = 1 } },
	-- golden: legendary only
	Windborne = { name = "Windborne", golden = true, desc = "Gallop +10%.", mods = { Gallop = 1.1 } },
	Unbroken = { name = "Unbroken", golden = true, desc = "Gallop drains stamina 45% slower.", mods = { Drain = 0.55 } },
	Warhorse = { name = "Warhorse", golden = true, desc = "Takes 35% less damage.", mods = { Guard = 0.35 } },
	Gale = { name = "Gale", golden = true, desc = "Reaches full speed almost at once and turns sharply.", mods = { Accel = 0.45, Turn = 1.25 } },
	-- quirks: faults on cheap horses
	Skittish = { name = "Skittish", quirk = true, desc = "Vitality -12%.", mods = { Vitality = 0.88 } },
	Stubborn = { name = "Stubborn", quirk = true, desc = "Slow to get going: acceleration -25%.", mods = { Accel = 1.25 } },
	Heavyfooted = { name = "Heavy-footed", quirk = true, desc = "Top speed -4%.", mods = { Speed = 0.96 } },
	Greedy = { name = "Greedy", quirk = true, desc = "Stamina recovers 30% slower.", mods = { Regen = 0.7 } },
	-- signature traits of the iconic horses
	EmberStride = { name = "Ember Stride", signature = true, desc = "Speed +8%. Its hooves throw sparks at the gallop.", mods = { Speed = 1.08 } },
	Starlit = { name = "Starlit", signature = true, desc = "Stamina recovers twice as fast.", mods = { Regen = 2 } },
	Unshakeable = { name = "Unshakeable", signature = true, desc = "Takes half damage.", mods = { Guard = 0.5 } },
	PaleWind = { name = "Pale Wind", signature = true, desc = "Gallop +12%.", mods = { Gallop = 1.12 } },
	Ashborn = { name = "Ashborn", signature = true, desc = "Gallop drains stamina half as fast.", mods = { Drain = 0.5 } },
	-- the mounts of the Horsemen of Amaria
	Concord = { name = "Concord", signature = true, desc = "Takes 40% less damage and stamina recovers 50% faster.", mods = { Guard = 0.4, Regen = 1.5 } },
	Unswerving = { name = "Unswerving", signature = true, desc = "The fastest thing on any straight road, and it never tires. It turns like a falling wall and takes a long road to stop.", mods = { Drain = 0.3, Gallop = 1.25, Understeer = 0.9, Brake = 0.6 } },
	StarFist = { name = "Star Strike", signature = true, desc = "Its dash stills the world around it for a heartbeat: colour drains and every sound stops. Once every 50 seconds.", mods = { Hush = 1, Accel = 0.8 } },
	Firstborn = { name = "Firstborn", signature = true, desc = "The first horse. Vitality +60%, stamina recovers twice as fast, and frost and fallen leaves follow its hooves.", mods = { Vitality = 1.6, Regen = 2, Guard = 0.3 } },
	Evergreen = { name = "Evergreen", signature = true, desc = "Vitality +40% and stamina recovers twice as fast.", mods = { Vitality = 1.4, Regen = 2 } },
	Bounty = { name = "Bounty", signature = true, desc = "Vitality +50% and takes 25% less damage.", mods = { Vitality = 1.5, Guard = 0.25 } },
}
H.TraitPool = { "Fleet", "Tireless", "QuickStart", "Nimble", "Ironhide", "Steady", "Surefooted", "SecondWind", "Swimmer", "Loyal" }
H.GoldenPool = { "Windborne", "Unbroken", "Warhorse", "Gale" }
H.QuirkPool = { "Skittish", "Stubborn", "Heavyfooted", "Greedy" }

---------------------------------------------------------------------------
-- Iconic horses: one of a kind looks and a signature trait. A unique roll
-- gives one of these.
---------------------------------------------------------------------------
H.Iconic = {
	Emberhoof = {
		name = "Emberhoof", breed = "Destrier",
		desc = "A black destrier with a mane like banked coals. Stable hands swear the straw smokes where it sleeps.",
		stats = { Speed = 0.98, Stamina = 0.85, Acceleration = 0.8, Handling = 0.75, Vitality = 0.9 },
		traits = { "EmberStride", "Tireless" },
		look = { coat = "#1b1716", shade = "#141110", points = "#0f0d0c", mane = "#ff7a2a", tail = "#ff7a2a", muzzle = "#2a201c", hoof = "#3a2a20",
			glow = "#ff7a2a", face = "none", legs = {}, scale = 1.08, maneStyle = "long", embers = true,
			pattern = { kind = "embers", color = "#ff7a2a", seed = 2 } },
	},
	Hollowstar = {
		name = "Hollowstar", breed = "Palfrey",
		desc = "Silver-dappled, with a white star no brush can dull. Said to have been foaled under the Lumengard lights.",
		stats = { Speed = 0.85, Stamina = 0.9, Acceleration = 0.95, Handling = 1.0, Vitality = 0.6 },
		traits = { "Starlit", "Nimble" },
		look = { coat = "#9fb2c8", shade = "#7d8ea3", points = "#6f8296", mane = "#e4eeff", tail = "#e4eeff", muzzle = "#7f8fa2", hoof = "#5a6676",
			glow = "#cfe0ff", face = "star", legs = { FL = "coronet", FR = "coronet" }, scale = 1.0, maneStyle = "long", transparency = 0.35,
			pattern = { kind = "stars", color = "#eef4ff", seed = 7 } },
	},
	OldBrewer = {
		name = "Old Brewer", breed = "Draft",
		desc = "The biggest horse in Brewham, and the oldest. Has pulled the harvest wagon through two floods and a war.",
		stats = { Speed = 0.6, Stamina = 0.9, Acceleration = 0.55, Handling = 0.5, Vitality = 1.15 },
		traits = { "Unshakeable", "Ironhide" },
		look = { coat = "#8a4320", shade = "#6e341a", points = "#7a3a1c", mane = "#e2cc95", tail = "#e2cc95", muzzle = "#6a3a24", hoof = "#c9b89a",
			face = "bald", legs = { FL = "stocking", FR = "stocking", BL = "stocking", BR = "stocking" }, scale = 1.22, maneStyle = "long", feather = true },
	},
	PaleCourser = {
		name = "The Pale Courser", breed = "Sandrunner",
		desc = "White as salt and quicker than rumor. Kairos riders say it has never been caught, only lent.",
		stats = { Speed = 1.12, Stamina = 0.8, Acceleration = 1.0, Handling = 0.85, Vitality = 0.5 },
		traits = { "PaleWind", "Fleet" },
		look = { coat = "#f1e6c8", shade = "#dccb9f", points = "#e8d9b0", mane = "#f3d77e", tail = "#f3d77e", muzzle = "#d9bfa0", hoof = "#e3c77a",
			glow = "#f0d48a", face = "none", legs = {}, scale = 1.0, maneStyle = "long", tailStyle = "full",
			pattern = { kind = "feathers", color = "#fffaf0", seed = 11 } },
	},
	Ashwalker = {
		name = "Ashwalker", breed = "Steppe",
		desc = "A grullo pony that walked out of the Ashfell burn alone. It has never once been tired.",
		stats = { Speed = 0.7, Stamina = 1.15, Acceleration = 0.85, Handling = 0.95, Vitality = 0.7 },
		traits = { "Ashborn", "Surefooted" },
		look = { coat = "#5d5b58", shade = "#4a4846", points = "#2a2827", mane = "#8c8984", tail = "#8c8984", muzzle = "#3d3b39", hoof = "#2a2724",
			face = "snip", legs = {}, scale = 0.9, maneStyle = "wild", pattern = { kind = "cracks", color = "#1c1a19", seed = 3 } },
	},
}
-- The four mounts of the Horsemen of Amaria wear their own bodies (look.body)
-- and keep the colours they were made with (look.fixed).
H.Iconic.Accord = {
	name = "Accord", breed = "Destrier",
	desc = "The white mount of the Horseman of Peace. Where it walks, quarrels go quiet and blades find their sheaths.",
	stats = { Speed = 0.9, Stamina = 0.95, Acceleration = 0.8, Handling = 0.9, Vitality = 1.05 },
	traits = { "Concord", "Steady" },
	look = { body = "hm0", fixed = true, coat = "#f2ede4", shade = "#e6dfd2", points = "#e6dfd2", mane = "#fff1c8", tail = "#fff1c8", hoof = "#f0c860",
		glow = "#ffd88a", face = "none", legs = {}, scale = 1.14, pattern = { kind = "filigree", color = "#e9d49a" } },
}
H.Iconic.Unswerving = {
	name = "Unswerving", breed = "Destrier",
	desc = "Iron-shod and blinkered, the mount of the Horseman of Purpose has never once turned from a road it chose.",
	-- a six-legged warhorse, 1.4 times a normal horse
	stats = { Speed = 1.15, Stamina = 1.15, Acceleration = 0.7, Handling = 0.35, Vitality = 1.0 },
	traits = { "Unswerving", "Fleet" },
	look = { body = "hm1", fixed = true, coat = "#3a3d44", shade = "#16171b", points = "#121316", mane = "#121316", tail = "#121316", hoof = "#9a9fa8",
		glow = "#ff6a48", face = "none", legs = {}, scale = 1.4, pattern = { kind = "scales", color = "#5a606b" } },
}
H.Iconic.Everbloom = {
	name = "Everbloom", breed = "Sandrunner",
	desc = "Blossom opens on its branches in every season. The mount of the Horseman of Life leaves green hoofprints in ash.",
	stats = { Speed = 0.95, Stamina = 1.05, Acceleration = 0.95, Handling = 1.0, Vitality = 0.85 },
	traits = { "Evergreen", "SecondWind" },
	look = { body = "hm2", fixed = true, coat = "#e8e0c8", shade = "#a9c28f", points = "#5f7d48", mane = "#9fdc6e", tail = "#9fdc6e", hoof = "#6b5a40",
		glow = "#a8e27a", face = "none", legs = {}, scale = 1.06, pattern = { kind = "vines", color = "#6fa84a" } },
}
H.Iconic.GildedPlenty = {
	name = "Gilded Plenty", breed = "Draft",
	desc = "Hung with hoarded gold, the mount of the Horseman of Satiety eats from every table and is never full.",
	stats = { Speed = 0.65, Stamina = 0.95, Acceleration = 0.6, Handling = 0.55, Vitality = 1.15 },
	traits = { "Bounty", "Ironhide" },
	look = { body = "hm3", fixed = true, coat = "#4d2130", shade = "#2a0f19", points = "#2a0f19", mane = "#f0cc6a", tail = "#f0cc6a", hoof = "#e8b84e",
		glow = "#ffcf5a", face = "none", legs = {}, scale = 1.2, pattern = { kind = "filigree", color = "#e8b84e" } },
}
-- working name: the user may rename it
H.Iconic.PlatinumStar = {
	name = "Platinum Star", breed = "Destrier",
	desc = "A deep purple warhorse, heavy with muscle, branded with a star no smith will claim. When it charges, the world holds its breath.",
	stats = { Speed = 0.95, Stamina = 0.9, Acceleration = 1.0, Handling = 0.8, Vitality = 0.95 },
	traits = { "StarFist", "Steady" },
	look = { body = "PlatinumStar", fixed = true, coat = "#4b2a6e", shade = "#2a1440", points = "#24123a", mane = "#1a1626", tail = "#1a1626", hoof = "#2a2430",
		face = "none", legs = {}, scale = 1.08, pattern = { kind = "stars", color = "#d8c2ff" } },
}
-- The first horse, made by the goddess of nature. Never rolled: granted by the
-- boss fight through ServerStorage.StableGrant:Invoke(player, "Primordial").
H.Iconic.Primordial = {
	name = "The Primordial Steed", breed = "Draft", noRoll = true,
	desc = "The first horse, made by the goddess of nature, and father of every breed in Elysium. Winter in its skull, autumn in its tail.",
	stats = { Speed = 1.0, Stamina = 1.05, Acceleration = 0.85, Handling = 0.85, Vitality = 1.15 },
	traits = { "Firstborn", "Surefooted" },
	look = { body = "Primordial", fixed = true, coat = "#4f8a2f", shade = "#3f2b1d", points = "#3f2b1d", mane = "#5fa03a", tail = "#b5651d", hoof = "#3f2b1d",
		face = "none", legs = {}, scale = 1.5 },
}
H.IconicOrder = { "Emberhoof", "Hollowstar", "OldBrewer", "PaleCourser", "Ashwalker", "Accord", "Unswerving", "Everbloom", "GildedPlenty", "PlatinumStar" }

H.Names = {
	"Bramble", "Copper", "Thistle", "Hazel", "Juniper", "Marlow", "Sorrel", "Tansy", "Rowan", "Ember", "Dusk", "Bracken",
	"Willow", "Fennel", "Clover", "Ashby", "Mabel", "Barley", "Pippin", "Wren", "Moss", "Gideon", "Hollis", "Saffron",
	"Briar", "Cinder", "Ottoline", "Rook", "Tamsin", "Quill", "Larkin", "Oriel", "Fable", "Ferris", "Galen", "Ivo",
	"Jonquil", "Kestrel", "Linden", "Merrow", "Nettle", "Odo", "Peregrine", "Rue", "Sable", "Tobin", "Umber", "Vesper",
	"Whistle", "Yarrow", "Bastian", "Cobble", "Dapple", "Elsbeth", "Foxglove", "Gale", "Heron", "Isolde", "Jasper", "Ketch",
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function pickWeighted(rng, map)
	local total = 0
	for _, w in pairs(map) do total += w end
	local r = rng:NextNumber() * total
	local keys = {}
	for k in pairs(map) do table.insert(keys, k) end
	table.sort(keys) -- stable order so a seed always gives the same result
	for _, k in ipairs(keys) do
		r -= map[k]
		if r <= 0 then return k end
	end
	return keys[#keys]
end

local function jitter(hex, rng, amount)
	local c = Color3.fromHex(hex)
	local h, s, v = c:ToHSV()
	h = (h + (rng:NextNumber() - 0.5) * 0.03 * amount) % 1
	s = math.clamp(s * (1 + (rng:NextNumber() - 0.5) * 0.16 * amount), 0, 1)
	v = math.clamp(v * (1 + (rng:NextNumber() - 0.5) * 0.12 * amount), 0, 1)
	return Color3.fromHSV(h, s, v):ToHex()
end
local function darker(hex, f)
	local c = Color3.fromHex(hex)
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, s, v * f):ToHex()
end

-- The look of a rolled horse.
local function rollLook(rng, breed)
	local B = H.Breeds[breed]
	local coatId = pickWeighted(rng, B.coats)
	local C = H.Coats[coatId]
	local base = C
	if C.base then base = H.Coats[C.base[rng:NextInteger(1, #C.base)]] end
	local look = {
		coatId = coatId,
		coat = jitter(base.coat, rng, 1),
		points = jitter(base.points, rng, 0.6),
		mane = jitter(base.mane, rng, 0.6),
		hoof = base.hoof or C.hoof or "#3a332c",
		scale = math.floor(lerp(B.scale[1], B.scale[2], rng:NextNumber()) * 100 + 0.5) / 100,
		maneStyle = pickWeighted(rng, B.mane),
		tailStyle = pickWeighted(rng, B.tail or { full = 1 }),
		feather = B.feather or false,
		face = "none",
		legs = {},
		shine = C.shine,
	}
	if base.flaxen and rng:NextNumber() < base.flaxen then look.mane = jitter("#d9c08a", rng, 0.6) look.flaxen = true end
	look.tail = look.mane
	look.shade = darker(look.coat, 0.8)
	look.muzzle = C.muzzle or darker(look.coat, 0.72)
	if C.pattern then
		look.pattern = { kind = C.pattern, color = C.patternColor or look.points, seed = rng:NextInteger(1, 1e6) }
	end
	if rng:NextNumber() < B.face then
		look.face = pickWeighted(rng, { star = 4, strip = 3, blaze = 4, snip = 2, bald = B.feather and 3 or 1 })
	end
	if rng:NextNumber() < B.legs then
		local kind = pickWeighted(rng, { coronet = 3, sock = 5, stocking = B.feather and 6 or 2 })
		local count = pickWeighted(rng, { [1] = 3, [2] = 4, [4] = 2 })
		local order = { "BL", "BR", "FL", "FR" }
		if rng:NextNumber() < 0.5 then order = { "FL", "FR", "BL", "BR" } end
		for i = 1, count do look.legs[order[i]] = kind end
	end
	if B.feather then look.featherColor = look.legs.FL and "#ebe5da" or look.points end
	return look
end

function H.describeLook(look)
	local C = H.Coats[look.coatId or ""]
	local parts = { C and C.name or "Rare coat" }
	if look.flaxen then parts[1] ..= " with a flaxen mane" end
	local f = H.FaceNames[look.face or "none"]
	if f then table.insert(parts, f) end
	local legs = 0
	local kind
	for _, k in pairs(look.legs or {}) do legs += 1 kind = k end
	if legs > 0 then table.insert(parts, (legs == 4 and "four " or (legs == 1 and "one " or legs .. " ")) .. H.LegNames[kind] .. (legs > 1 and "s" or "")) end
	return table.concat(parts, ", ")
end

function H.price(horse, rng)
	local R = H.Rarity[horse.rarity]
	local sum = 0
	for _, k in ipairs(H.StatOrder) do sum += horse.stats[k] end
	local q = math.clamp(sum / 5, 0, 1.1)
	local tier = (horse.look.coatId and H.Coats[horse.look.coatId] and H.Coats[horse.look.coatId].tier) or 0
	local p = lerp(R.price[1], R.price[2], math.clamp(q, 0, 1)) * (1 + tier * 0.12)
	return math.floor(p / 5 + 0.5) * 5
end

-- Roll a horse. opts: { rarity =, breed =, free = bool }
function H.roll(rng, opts)
	opts = opts or {}
	local rarity = opts.rarity
	if not rarity then
		local odds = {}
		for k, v in pairs(H.Rarity) do odds[k] = v.odds end
		rarity = pickWeighted(rng, odds)
	end
	local horse
	if rarity == "unique" then
		local id = opts.iconic or H.IconicOrder[rng:NextInteger(1, #H.IconicOrder)]
		local I = H.Iconic[id]
		local look = table.clone(I.look)
		look.legs = table.clone(I.look.legs or {})
		look.iconic = id
		horse = { name = I.name, breed = I.breed, rarity = "unique", iconic = id, stats = table.clone(I.stats), traits = table.clone(I.traits), look = look }
	else
		local R = H.Rarity[rarity]
		local breed = opts.breed
		if not breed then
			local w = {}
			for k, b in pairs(H.Breeds) do w[k] = b.weight end
			breed = pickWeighted(rng, w)
		end
		local B = H.Breeds[breed]
		local stats = {}
		for _, k in ipairs(H.StatOrder) do
			local t = lerp(R.band[1], R.band[2], rng:NextNumber())
			stats[k] = math.floor(lerp(B.stats[k][1], B.stats[k][2], t) * 1000 + 0.5) / 1000
		end
		for _ = 1, R.bonus do
			local k = H.StatOrder[rng:NextInteger(1, #H.StatOrder)]
			stats[k] = math.min(1.15, B.stats[k][2] + 0.1 + rng:NextNumber() * 0.08)
		end
		local traits = {}
		local pool = table.clone(H.TraitPool)
		local n = rng:NextInteger(R.traits[1], R.traits[2])
		for _ = 1, n do
			local i = rng:NextInteger(1, #pool)
			table.insert(traits, table.remove(pool, i))
		end
		if R.golden then table.insert(traits, 1, H.GoldenPool[rng:NextInteger(1, #H.GoldenPool)]) end
		if rng:NextNumber() < R.quirk then table.insert(traits, H.QuirkPool[rng:NextInteger(1, #H.QuirkPool)]) end
		horse = { name = H.Names[rng:NextInteger(1, #H.Names)], breed = breed, rarity = rarity, stats = stats, traits = traits, look = rollLook(rng, breed) }
	end
	horse.id = tostring(rng:NextInteger(1, 2 ^ 30)) .. tostring(os.time() % 100000)
	horse.price = opts.free and 0 or H.price(horse, rng)
	return horse
end

-- Momentum on horseback (every horse; traits change these)
H.Momentum = {
	turnFalloff = 0.55,   -- share of turn rate lost at full gallop
	brake = 40,           -- studs/s^2 when easing off
	haltBrake = 1.5,      -- a hard halt from a gallop brakes this much harder, sliding
	dashCooldown = 9,     -- seconds between dashes
	dashBoost = 1.35,     -- top speed multiplier during a dash
	dashTime = 0.9,       -- seconds
	dashStamina = 0.12,   -- share of stamina a dash costs
	hushCooldown = 50,    -- the world hush (server enforced)
	hushRadius = 60,
}

-- What the ratings and traits mean in play.
function H.derive(horse)
	local s = horse.stats
	local m = { Speed = 1, Gallop = 1, Drain = 1, Regen = 1, Accel = 1, Turn = 1, Vitality = 1, Guard = 0, Slope = 55, Swim = 0, Loyal = 0, Understeer = 0, Brake = 1, Hush = 0 }
	for _, id in ipairs(horse.traits or {}) do
		local T = H.Traits[id]
		if T then
			for k, v in pairs(T.mods) do
				if k == "Guard" then m.Guard = 1 - (1 - m.Guard) * (1 - v)
				elseif k == "Slope" then m.Slope = math.max(m.Slope, v)
				elseif k == "Swim" or k == "Loyal" or k == "Hush" then m[k] = 1
				elseif k == "Understeer" then m.Understeer = math.max(m.Understeer, v)
				else m[k] *= v end
			end
		end
	end
	local size = horse.look and horse.look.scale or 1
	return {
		canter = lerp(22, 30, s.Speed) * m.Speed,
		gallop = lerp(38, 52, s.Speed) * m.Speed * m.Gallop,
		staminaSecs = lerp(6, 20, s.Stamina) / m.Drain,
		regenSecs = lerp(14, 7, s.Stamina) / m.Regen, -- empty to full while not galloping
		accelTime = lerp(1.3, 0.35, s.Acceleration) * m.Accel,
		turnRate = lerp(140, 380, s.Handling) * m.Turn,
		vitality = math.floor(lerp(250, 650, s.Vitality) * m.Vitality * (0.9 + 0.1 * size)),
		guard = m.Guard,
		-- momentum: how much of the turn rate is lost at full gallop, and braking (studs/s^2)
		turnFalloff = math.max(H.Momentum.turnFalloff, m.Understeer),
		brake = H.Momentum.brake * m.Brake,
		dashCooldown = H.Momentum.dashCooldown,
		hush = m.Hush == 1,
		slope = m.Slope,
		swimmer = m.Swim == 1,
		loyal = m.Loyal == 1,
	}
end

-- A letter for a rating, for the stat bars.
function H.grade(r)
	if r >= 1.0 then return "S" end
	if r >= 0.8 then return "A" end
	if r >= 0.6 then return "B" end
	if r >= 0.4 then return "C" end
	if r >= 0.2 then return "D" end
	return "E"
end

return H

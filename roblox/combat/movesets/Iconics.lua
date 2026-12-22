-- Elysium: Ringbearers — iconic weapon movesets
-- Child of ReplicatedStorage.Movesets.
--
-- Iconic weapons (dropped, crafted or found) get a moveset of their own and a
-- heavy that fits their theme. They share no clip with any standard weapon:
-- Movesets.validate() fails if one does.
--
-- These two are PLACEHOLDERS that prove the pipeline. Names, lore and models
-- are open questions for the owner (see the report):
--   Twinsun     a greatsword of the two suns: every chain is a day, the heavy is an eclipse
--   Moonglaive  a crescent glaive: cuts named for the phases, the heavy is the full moon

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local T = require(ReplicatedStorage:WaitForChild("Tech"))

local LAND = { RH = { 36, 0, 0 }, RK = { -60, 0, 0 }, LH = { 28, 0, 0 }, LK = { -54, 0, 0 } }
local sets = {}

-------------------------------------------------------------------- TWINSUN
do
	local legs = { RH = { 14, 0, 10 }, LH = { 6, 0, -10 }, RK = { -24, 0, 0 }, LK = { -20, 0, 0 } }
	local function c(x0, z0, x1, z1, o)
		o = o or {}
		o.off, o.legs = "two", legs
		return T.cut(x0, z0, x1, z1, o)
	end
	table.insert(sets, {
		id = "Twinsun", name = "Twinsun Cleaver", origin = "Original: a blade forged under both suns", iconic = true,
		desc = "The chain is a day: dawn rises, noon falls, dusk drags low, and the second sun comes up behind the first. The heavy is the eclipse, one sun crossing the other.",
		-- held low and behind, the edge turned up to the sky
		Guard = { RS = { -24, 0, 26 }, RE = { 30, 0, 0 }, RW = { -120, 0, 0 }, W = { -6, -26, 0 }, R = { 0, 16, 0 },
			RH = { 14, 0, 10 }, LH = { 6, 0, -10 }, RK = { -24, 0, 0 }, LK = { -20, 0, 0 } },
		Idle = { RS = { 150, 0, 24 }, RE = { 100, 0, 0 }, RW = { -80, 0, 0 }, LS = { 0, 0, -8 }, LE = { 16, 0, 0 }, W = { 2, -6, 0 } },
		-- the broad flat raised like a rising sun
		Block = { RS = { 84, 0, -24 }, RE = { 30, 0, 0 }, RW = { -20, 0, 0 }, W = { 4, -10, 0 }, R = { 0, 14, 0 },
			RH = { 16, 0, 10 }, LH = { 8, 0, -10 }, RK = { -28, 0, 0 }, LK = { -24, 0, 0 } },
		Parry = T.parry(
			{ RS = { 100, 0, 22 }, RE = { 20, 0, 0 }, RW = { -30, 0, 0 }, W = { 6, -30, 0 }, R = { 0, 14, 0 }, RH = { 16, 0, 10 }, LH = { 8, 0, -10 }, RK = { -28, 0, 0 }, LK = { -24, 0, 0 } },
			{ RS = { 40, 0, 24 }, RE = { 30, 0, 0 }, RW = { -70, 0, 0 }, W = { 0, -28, 0 }, R = { 0, 16, 0 }, RH = { 14, 0, 10 }, LH = { 6, 0, -10 }, RK = { -24, 0, 0 }, LK = { -20, 0, 0 } }),
		ParryBonus = -1,
		Light = {
			-- Dawn: from behind the hip, up through the east
			T.move("SunDawn", "light", "slash", { 14, 5, 17 }, c(-28, 30, 128, -24, { e0 = 28, cock = -118, aim = 30, tw = 34, lean0 = -6, lean = 0 }), { lunge = 2, zone = "mid", armor = true }),
			-- Noon: straight down from the zenith
			T.move("SunNoon", "light", "slash", { 13, 5, 17 }, c(180, 4, 58, -4, { e0 = 36, aim = -10, tw = 6, lean0 = 10, lean = 26, step = "L" }), { lunge = 1.5, zone = "head", armor = true }),
			-- Dusk: a long low arc into the west
			T.move("SunDusk", "light", "slash", { 14, 6, 18 }, c(70, -92, 52, 60, { e0 = 36, aim = -26, tw = 46, lean = 18, step = "low" }), { lunge = 2, zone = "low", armor = true }),
			-- flourish: the Second Sun. The blade keeps turning with the body and rises again, higher.
			T.move("SunSecond", "finisher", "slash", { 20, 8, 44 }, c(-34, -40, 150, 30, { e0 = 20, cock = -110, aim = 50, tw = 40, lean0 = -4, lean = -10, step = "deepL" }), {
				lunge = 3, zone = "high", spin = 360, spinFrom = 0.2, knockback = { 26, 30 }, knockdown = true,
				post = { { at = 0.4, pose = { RS = { 176, 0, 16 }, RE = { 30, 0, 0 }, RW = { -30, 0, 0 }, W = { 14, -14, 0 }, RH = { 10, 0, 6 }, LH = { 10, 0, -6 }, RK = { -10, 0, 0 }, LK = { -10, 0, 0 } } } } }),
		},
		-- Eclipse: the blade rises through them and falls back along the same line. Two suns, two hits.
		Heavy = T.move("SunEclipse", "heavy", "slash", { 30, 8, 36 }, {
			wind = { RS = { -36, 0, 20 }, RE = { 24, 0, 0 }, RW = { -124, 0, 0 }, W = { -14, -36, 0 }, R = { -4, 10, 0 }, RH = { 30, 0, 10 }, LH = { 14, 0, -10 }, RK = { -50, 0, 0 }, LK = { -44, 0, 0 } },
			hit = { RS = { 172, 0, -6 }, RE = { 10, 0, 0 }, RW = { -70, 0, 0 }, W = { 14, 14, 0 }, R = { 4, 0, 0 }, RH = { 6, 0, 6 }, LH = { 6, 0, -6 }, RK = { -6, 0, 0 }, LK = { -6, 0, 0 } },
			follow = { RS = { 44, 0, -14 }, RE = { 4, 0, 0 }, RW = { -62, 0, 0 }, W = { -30, 20, 0 }, R = { -8, 0, 0 }, RH = { 46, 0, 0 }, LH = { -28, 0, 0 }, RK = { -50, 0, 0 }, LK = { -8, 0, 0 } },
		}, { lunge = 3.5, zone = "high", armor = true, rehit = 4, dmg = 0.7, charge = { max = 45, bonus = 0.5 }, knockdown = true }),
		-- the sun comes over the hill: a rising cut out of the run
		Sprint = T.move("SunCrest", "sprint", "slash", { 16, 7, 26 }, c(-30, 10, 140, -10, { e0 = 16, cock = -100, aim = 40, tw = 14, lean0 = 8, lean = -6, step = "deep" }), { lunge = 6, zone = "mid", armor = true }),
		-- Meteor
		Air = T.move("SunMeteor", "air", "slash", { 14, 10, 26 }, T.airborne(c(178, 0, 40, 0, { e0 = 44, aim = -30, tw = 4, lean0 = 20, lean = 38, step = "none" }), LAND), { zone = "head", armor = true, knockdown = true }),
		-- Corona: the blade circles overhead like a halo, then the ring comes down level
		Skill = T.move("SunCorona", "skill", "slash", { 28, 12, 40 }, c(150, 110, 96, -70, { e0 = 14, aim = 0, tw = 20, lean = 4, step = "wide" }),
			{ lunge = 2, zone = "head", spin = 720, rehit = 8, armor = true, cost = 34, knockback = { 30, 10 } }),
	})
end

----------------------------------------------------------------- MOONGLAIVE
do
	local RY = -30
	local legs = { LH = { 20, 0, 0 }, RH = { -14, 0, 0 }, LK = { -22, 0, 0 }, RK = { -16, 0, 0 } }
	local function g(x0, z0, x1, z1, o)
		o = o or {}
		o.off, o.legs = "two", legs
		o.e0 = o.e0 or 36
		local p = T.cut(x0, z0, x1, z1, o)
		for _, pose in pairs(p) do pose.R = { (pose.R and pose.R[1]) or 0, o.ry or RY, 0 } end
		return p
	end
	table.insert(sets, {
		id = "Moonglaive", name = "Moonphase Glaive", origin = "Original: a crescent blade on a long haft", iconic = true,
		desc = "It cuts in phases. The waxing crescent rises, the quarter moon sweeps a half circle, the waning blade falls; the gibbous turn all but closes the ring, and the heavy is the full moon.",
		-- the crescent held high and back, haft sloping down across the body
		Guard = { RS = { 126, 14, 20 }, RE = { 44, 0, 0 }, RW = { -30, 10, 0 }, W = { 2, -12, 0 }, R = { 0, RY, 0 },
			LH = { 20, 0, 0 }, RH = { -14, 0, 0 }, LK = { -22, 0, 0 }, RK = { -16, 0, 0 } },
		-- butt planted, crescent overhead like a standard
		Idle = { RS = { 20, 0, 14 }, RE = { 60, 0, 0 }, RW = { 10, 0, 0 }, LS = { 0, 0, -6 }, LE = { 14, 0, 0 }, W = { 2, 4, 0 } },
		Block = { RS = { 70, 14, -6 }, RE = { 60, 0, 0 }, RW = { -66, 60, 0 }, W = { 0, 0, 0 }, R = { 0, -14, 0 },
			LH = { 16, 0, 0 }, RH = { -8, 0, 0 }, LK = { -26, 0, 0 }, RK = { -22, 0, 0 } },
		-- the haft rolls the blow round and off, a half moon in the air
		Parry = T.parry(
			{ RS = { 96, 14, 30 }, RE = { 30, 0, 0 }, RW = { -70, 30, 0 }, W = { 2, -26, 0 }, R = { 0, -20, 0 }, LH = { 16, 0, 0 }, RH = { -8, 0, 0 }, LK = { -26, 0, 0 }, RK = { -22, 0, 0 } },
			{ RS = { 110, 14, 24 }, RE = { 44, 0, 0 }, RW = { -40, 16, 0 }, W = { 2, -16, 0 }, R = { 0, RY, 0 }, LH = { 20, 0, 0 }, RH = { -14, 0, 0 }, LK = { -22, 0, 0 }, RK = { -16, 0, 0 } }),
		Light = {
			-- Waxing: a thin rising arc
			T.move("MoonWaxing", "light", "slash", { 12, 4, 15 }, g(10, 50, 124, -30, { aim = 34, tw = 30, lean0 = -4, lean = 2 }), { lunge = 2, zone = "mid" }),
			-- First quarter: a level half circle
			T.move("MoonQuarter", "light", "slash", { 13, 5, 16 }, g(92, 104, 88, -58, { aim = 0, tw = 44, step = "L" }), { lunge = 1.5, zone = "mid" }),
			-- Waning: the crescent comes down the far side
			T.move("MoonWaning", "light", "slash", { 13, 4, 16 }, g(164, -30, 60, 34, { aim = -8, tw = 28, lean = 18, step = "R" }), { lunge = 1.5, zone = "high" }),
			-- flourish: Gibbous. The haft spins across the shoulders and the blade nearly closes the circle.
			T.move("MoonGibbous", "finisher", "slash", { 19, 8, 42 }, g(100, 112, 80, -64, { aim = -6, tw = 40, lean = 12, step = "wide", ry = 0 }), {
				lunge = 2, zone = "mid", spin = 360, spinFrom = 0.25, knockback = { 40, 12 }, knockdown = true,
				pre = { { at = 0.5, pose = { RS = { 150, 0, 60 }, RE = { 80, 0, 0 }, RW = { -200, 0, 0 }, W = { 6, -30, 0 }, R = { 0, 0, 0 }, LK = { -24, 0, 0 }, RK = { -24, 0, 0 } } } } }),
		},
		-- Full Moon: low and all the way round, then round again above it
		Heavy = T.move("MoonFull", "heavy", "slash", { 30, 8, 36 }, g(60, 110, 96, -70, { e0 = 20, aim = -14, tw = 36, lean = 10, step = "wide", ry = 0 }),
			{ lunge = 1.5, zone = "low", spin = 720, rehit = 5, dmg = 0.7, armor = true, charge = { max = 45, bonus = 0.5 }, knockdown = true }),
		-- the haft plants and the body swings round it, feet first, blade trailing
		Sprint = T.move("MoonVault", "sprint", "slash", { 15, 7, 25 }, g(150, 70, 70, -50, { aim = -4, tw = 40, lean = 22, step = "deep" }), { lunge = 6.5, zone = "high" }),
		-- Moonfall
		Air = T.move("MoonFall", "air", "slash", { 13, 9, 24 }, T.airborne(g(170, 40, 50, -30, { aim = -24, tw = 24, lean = 30, step = "none" }), LAND), { zone = "head" }),
		-- New Moon: a cut that leaves. The crescent flicks out and the wielder is already six paces back.
		Skill = T.move("MoonNew", "skill", "slash", { 18, 5, 30 }, g(70, 96, 84, -40, { aim = 4, tw = 34, step = "back" }),
			{ lunge = 1, retreat = 7, zone = "mid", cost = 24 }),
	})
end

return sets

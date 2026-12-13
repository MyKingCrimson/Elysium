-- Elysium: Ringbearers — sword movesets
-- Child of ReplicatedStorage.Movesets.
--   Longsword   HEMA longsword: guards, master cuts, a winding thrust
--   Katana      Kenjutsu and Iaijutsu: quick cuts, the sheathe-and-draw flourish
--   Sabre       cavalry sabre: moulinets and great arcs
--   Greatsword  momentum: every cut feeds the next spin
--   Gladius     Roman short sword behind a big shield: bumps and short stabs
-- Poses use the WeaponAnims convention; T.cut / T.thrust build them (see Tech).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local T = require(ReplicatedStorage:WaitForChild("Tech"))

local LAND = { RH = { 38, 0, 0 }, RK = { -58, 0, 0 }, LH = { 26, 0, 0 }, LK = { -52, 0, 0 } }
local sets = {}

------------------------------------------------------------------ LONGSWORD
do
	local legs = { RH = { -10, 0, 0 }, LH = { 16, 0, 0 }, RK = { -12, 0, 0 }, LK = { -16, 0, 0 } }
	table.insert(sets, {
		id = "Longsword", name = "Longsword", origin = "German longsword (Liechtenauer's tradition) in two hands",
		desc = "Pflug at the hip, cuts that flow from guard to guard, the Zwerchhau across the head, a winding thrust and the Scheitelhau.",
		-- Pflug: hilt at the hip, point at the face, left foot forward
		Guard = { RS = { 20, 0, -15 }, RE = { 70, 0, 0 }, RW = { -55, 0, 0 }, W = { 0, -10, 0 }, R = { 0, 14, 0 },
			RH = { -10, 0, 0 }, LH = { 16, 0, 0 }, RK = { -12, 0, 0 }, LK = { -16, 0, 0 } },
		-- Alber: the point resting low in front
		Idle = { RS = { 14, 0, -8 }, RE = { 22, 0, 0 }, RW = { -82, 0, 0 }, LS = { 16, 0, 10 }, LE = { 30, 0, 0 }, W = { 3, 0, 0 } },
		-- Kron: hilt before the face, blade upright
		Block = { RS = { 70, 0, -20 }, RE = { 42, 0, 0 }, RW = { -22, 0, 0 }, W = { 2, -6, 0 }, R = { 0, 12, 0 },
			RH = { -10, 0, 0 }, LH = { 18, 0, 0 }, RK = { -16, 0, 0 }, LK = { -20, 0, 0 } },
		-- Absetzen: the strong turns the blow aside to the right
		Parry = T.parry(
			{ RS = { 84, 0, 26 }, RE = { 34, 0, 0 }, RW = { -42, 0, 0 }, W = { 0, -22, 0 }, R = { 0, 12, 0 }, RH = { -10, 0, 0 }, LH = { 18, 0, 0 }, RK = { -14, 0, 0 }, LK = { -18, 0, 0 } },
			{ RS = { 45, 0, 5 }, RE = { 60, 0, 0 }, RW = { -50, 0, 0 }, W = { 0, -14, 0 }, R = { 0, 14, 0 }, RH = { -10, 0, 0 }, LH = { 16, 0, 0 }, RK = { -12, 0, 0 }, LK = { -16, 0, 0 } }),
		Light = {
			-- Oberhau from the right shoulder
			T.move("Long1", "light", "slash", { 12, 4, 15 }, T.cut(156, 34, 62, -38, { off = "two", legs = legs, step = "R", tw = 30 }), { lunge = 2, zone = "high" }),
			-- Unterhau rising from the left
			T.move("Long2", "light", "slash", { 12, 4, 15 }, T.cut(24, -56, 106, 34, { off = "two", legs = legs, step = "L", tw = 30 }), { lunge = 1.5, zone = "mid" }),
			-- Zwerchhau: a flat cut across the temple, hilt high
			T.move("Long3", "light", "slash", { 13, 4, 16 }, T.cut(122, 86, 112, -40, { off = "two", legs = legs, e0 = 72, aim = 0, step = "R", tw = 34, lean = 6 }), { lunge = 1.5, zone = "head" }),
			-- Winden: the blade winds on the bind into Ochs and the point goes in
			T.move("Long4", "light", "thrust", { 13, 3, 16 },
				T.thrust(122, 96, { off = "two", legs = legs, e0 = 74, aim0 = -12, aim = -8, step = "L", tw = 16, z0 = -10 }), { lunge = 2.5, zone = "high" }),
			-- flourish: a moulinet wheels the blade round into the Scheitelhau
			T.move("LongScheitel", "finisher", "slash", { 18, 6, 38 },
				T.cut(178, 0, 54, -5, { off = "two", legs = legs, e0 = 48, aim = -6, tw = 6, lean0 = 12, lean = 24, step = "deep" }), {
					lunge = 3, zone = "head", knockback = { 30, 10 },
					pre = { { at = 0.5, pose = { RS = { 42, 0, 62 }, RE = { 42, 0, 0 }, RW = { -124, 0, 0 }, W = { 2, -26, 0 }, RK = { -18, 0, 0 }, LK = { -18, 0, 0 } } } },
					-- the point sinks to Alber and stays there: the punish window
					post = { { at = 0.5, pose = { RS = { 20, 0, -8 }, RE = { 14, 0, 0 }, RW = { -84, 0, 0 }, W = { -14, 6, 0 }, RH = { 40, 0, 0 }, RK = { -42, 0, 0 }, LH = { -26, 0, 0 } } } } }),
		},
		-- Zornhau, the wrath cut: can be held on the shoulder
		Heavy = T.move("LongZorn", "heavy", "slash", { 27, 6, 30 },
			T.cut(166, 30, 48, -32, { off = "two", legs = legs, e0 = 66, tw = 42, lean0 = 12, lean = 26, step = "deep" }),
			{ lunge = 3, zone = "high", armor = true, charge = { max = 40, bonus = 0.4 } }),
		Sprint = T.move("LongSprint", "sprint", "thrust", { 14, 5, 22 },
			T.thrust(14, 86, { off = "two", e0 = 96, tw = 20, lean = 22, step = "deep" }), { lunge = 6, zone = "mid" }),
		Air = T.move("LongAir", "air", "slash", { 12, 8, 22 },
			T.airborne(T.cut(176, 0, 50, -5, { off = "two", e0 = 55, aim = -15, tw = 6, lean = 28, step = "none" }), LAND), { zone = "head" }),
	})
end

--------------------------------------------------------------------- KATANA
do
	local legs = { RH = { 14, 0, 0 }, LH = { -10, 0, 0 }, RK = { -14, 0, 0 }, LK = { -12, 0, 0 } }
	-- the sword at the left hip, as if sheathed: hand across the body, blade pointing back
	local SHEATHED = { RS = { 22, 0, -72 }, RE = { 76, 0, 0 }, RW = { 108, 0, 0 }, LS = { -8, 0, -6 }, LE = { 72, 0, 0 },
		W = { -12, 34, 0 }, R = { 0, 10, 0 }, RH = { 30, 0, 0 }, RK = { -44, 0, 0 }, LH = { -8, 0, 0 }, LK = { -34, 0, 0 } }
	local function sheathed(over)
		local p = {}
		for k, v in pairs(SHEATHED) do p[k] = { v[1], v[2], v[3] } end
		for k, v in pairs(over or {}) do p[k] = v end
		return p
	end
	table.insert(sets, {
		id = "Katana", name = "Katana", origin = "Kenjutsu and Iaijutsu",
		desc = "Seigan with the point at the throat. Kesa-giri, the returning cut, a flat cut, a thrust; the flourish sheathes the blade and draws it in one motion.",
		-- seigan no kamae
		Guard = { RS = { 25, 0, -18 }, RE = { 55, 0, 0 }, RW = { -50, 0, 0 }, W = { 0, -6, 0 },
			RH = { 14, 0, 0 }, LH = { -10, 0, 0 }, RK = { -14, 0, 0 }, LK = { -12, 0, 0 } },
		-- the blade carried low and back at the right side
		Idle = { RS = { -10, 0, 10 }, RE = { 26, 0, 0 }, RW = { -102, 0, 0 }, LS = { -6, 0, -6 }, LE = { 60, 0, 0 }, W = { 2, -4, 0 } },
		Block = { RS = { 76, 0, -28 }, RE = { 46, 0, 0 }, RW = { -46, 0, 0 }, W = { 2, -4, 0 },
			RH = { 16, 0, 0 }, LH = { -10, 0, 0 }, RK = { -18, 0, 0 }, LK = { -16, 0, 0 } },
		-- uke-nagashi: the blow slides off the angled blade over the shoulder
		Parry = T.parry(
			{ RS = { 116, 0, -34 }, RE = { 70, 0, 0 }, RW = { -150, 0, 0 }, W = { 4, 18, 0 }, RH = { 16, 0, 0 }, LH = { -10, 0, 0 }, RK = { -18, 0, 0 }, LK = { -16, 0, 0 } },
			{ RS = { 60, 0, -22 }, RE = { 60, 0, 0 }, RW = { -80, 0, 0 }, W = { 2, 6, 0 }, RH = { 14, 0, 0 }, LH = { -10, 0, 0 }, RK = { -14, 0, 0 }, LK = { -12, 0, 0 } }),
		ParryBonus = 1,
		Light = {
			-- kesa-giri: shoulder to hip
			T.move("Katana1", "light", "slash", { 11, 3, 13 }, T.cut(150, 30, 58, -42, { off = "two", legs = legs, e0 = 60, tw = 26 }), { lunge = 2, zone = "high" }),
			-- gyaku-kesa: back up the same line
			T.move("Katana2", "light", "slash", { 11, 3, 13 }, T.cut(20, -50, 110, 38, { off = "two", legs = legs, e0 = 40, tw = 26, step = "L" }), { lunge = 1.5, zone = "mid" }),
			-- do-giri: a flat cut through the body
			T.move("Katana3", "light", "slash", { 11, 4, 14 }, T.cut(86, 86, 78, -42, { off = "two", legs = legs, e0 = 66, aim = 0, tw = 36, step = "L" }), { lunge = 2, zone = "mid" }),
			-- tsuki
			T.move("Katana4", "light", "thrust", { 12, 3, 14 }, T.thrust(24, 86, { off = "two", legs = legs, e0 = 92, tw = 14, step = "R" }), { lunge = 2.5, zone = "high" }),
			-- flourish: noto into nukitsuke, then chiburi. The blade goes home, flashes out, and is flicked clean.
			T.move("KatanaIai", "finisher", "slash", { 18, 5, 40 }, {
				wind = sheathed(),
				hit = { RS = { 86, 0, 46 }, RE = { 5, 0, 0 }, RW = { -72, 0, 0 }, LS = { -14, 0, -10 }, LE = { 66, 0, 0 },
					W = { -10, -34, 0 }, R = { -4, -8, 0 }, RH = { 44, 0, 0 }, RK = { -44, 0, 0 }, LH = { -30, 0, 0 }, LK = { -6, 0, 0 } },
				follow = { RS = { 92, 0, 66 }, RE = { 8, 0, 0 }, RW = { -70, 0, 0 }, LS = { -16, 0, -10 }, LE = { 64, 0, 0 },
					W = { -10, -42, 0 }, R = { -4, -10, 0 }, RH = { 44, 0, 0 }, RK = { -44, 0, 0 }, LH = { -30, 0, 0 }, LK = { -6, 0, 0 } },
			}, { lunge = 3.5, zone = "mid", lhFree = true, knockback = { 28, 8 },
				post = {
					-- chiburi: a sharp flick down to the right
					{ at = 0.28, ease = "in", pose = { RS = { 28, 0, 44 }, RE = { 8, 0, 0 }, RW = { -84, 0, 0 }, LS = { -10, 0, -8 }, LE = { 70, 0, 0 }, W = { -4, -14, 0 }, RH = { 30, 0, 0 }, RK = { -30, 0, 0 }, LH = { -18, 0, 0 } } },
					-- noto: the blade slides home
					{ at = 0.66, pose = sheathed({ W = { -4, 20, 0 }, RK = { -24, 0, 0 }, LK = { -20, 0, 0 }, RH = { 16, 0, 0 } }) },
				} }),
		},
		-- jodan: the sword high overhead, then straight down
		Heavy = T.move("KatanaJodan", "heavy", "slash", { 24, 5, 28 },
			T.cut(178, 5, 52, -5, { off = "two", legs = legs, e0 = 50, aim = -5, tw = 6, lean0 = 10, lean = 24, step = "deep" }),
			{ lunge = 3, zone = "head", charge = { max = 36, bonus = 0.4 } }),
		-- a running cut that passes through
		Sprint = T.move("KatanaSprint", "sprint", "slash", { 13, 5, 20 },
			T.cut(40, -70, 88, 50, { off = "two", e0 = 60, tw = 40, lean = 22, step = "deep" }), { lunge = 7, zone = "mid" }),
		Air = T.move("KatanaAir", "air", "slash", { 11, 7, 20 },
			T.airborne(T.cut(174, 6, 54, -6, { off = "two", e0 = 52, aim = -12, tw = 6, lean = 26, step = "none" }), LAND), { zone = "head" }),
		-- Iai: from the sheath, one long step and one cut
		Skill = T.move("KatanaFlash", "skill", "slash", { 24, 5, 34 }, {
			wind = sheathed({ RH = { 40, 0, 0 }, RK = { -62, 0, 0 }, LK = { -50, 0, 0 }, W = { -18, 40, 0 } }),
			hit = { RS = { 90, 0, 60 }, RE = { 4, 0, 0 }, RW = { -78, 0, 0 }, LS = { -20, 0, -14 }, LE = { 50, 0, 0 },
				W = { -16, -40, 0 }, R = { -8, -12, 0 }, RH = { 56, 0, 0 }, RK = { -58, 0, 0 }, LH = { -38, 0, 0 }, LK = { -4, 0, 0 } },
			follow = { RS = { 94, 0, 84 }, RE = { 6, 0, 0 }, RW = { -76, 0, 0 }, LS = { -22, 0, -14 }, LE = { 48, 0, 0 },
				W = { -16, -50, 0 }, R = { -8, -14, 0 }, RH = { 56, 0, 0 }, RK = { -58, 0, 0 }, LH = { -38, 0, 0 }, LK = { -4, 0, 0 } },
		}, { lunge = 9, lungeFrom = 0.8, zone = "mid", lhFree = true, cost = 30 }),
	})
end

---------------------------------------------------------------------- SABRE
do
	local legs = { RH = { 16, 0, 0 }, LH = { -12, 0, 0 }, RK = { -12, 0, 0 }, LK = { -14, 0, 0 } }
	local side = { R = { 0, -28, 0 } }
	local function sab(poses)
		for _, p in pairs(poses) do p.R = p.R or side.R end
		return poses
	end
	table.insert(sets, {
		id = "Sabre", name = "Cavalry Sabre", origin = "Hussar and dragoon sabre drill: the six cuts and the moulinet",
		desc = "A hanging guard with the off hand on the hip. Every cut is a wheel from the wrist and shoulder; the flourish is a full turning sweep.",
		-- hanging guard: hilt high, point low and forward
		Guard = { RS = { 106, 0, 10 }, RE = { 30, 0, 0 }, RW = { -176, 0, 0 }, LS = { -8, 0, -6 }, LE = { 72, 0, 0 },
			W = { 2, 12, 0 }, R = { 0, -28, 0 }, RH = { 16, 0, 0 }, LH = { -12, 0, 0 }, RK = { -12, 0, 0 }, LK = { -14, 0, 0 } },
		Idle = { RS = { 40, 0, -20 }, RE = { 112, 0, 0 }, RW = { 10, 0, 0 }, LS = { -8, 0, -6 }, LE = { 70, 0, 0 }, W = { 2, -4, 0 } },
		-- tierce: hilt forward at the chest, blade up and a little out
		Block = { RS = { 68, 0, 14 }, RE = { 50, 0, 0 }, RW = { -40, 0, 0 }, LS = { -8, 0, -6 }, LE = { 72, 0, 0 },
			W = { 2, 10, 0 }, R = { 0, -30, 0 }, RH = { 18, 0, 0 }, LH = { -12, 0, 0 }, RK = { -16, 0, 0 }, LK = { -16, 0, 0 } },
		Parry = T.parry(
			{ RS = { 78, 0, 40 }, RE = { 40, 0, 0 }, RW = { -54, 0, 0 }, LS = { -8, 0, -6 }, LE = { 72, 0, 0 }, W = { 2, -12, 0 }, R = { 0, -28, 0 }, RH = { 18, 0, 0 }, LH = { -12, 0, 0 }, RK = { -16, 0, 0 }, LK = { -16, 0, 0 } },
			{ RS = { 90, 0, 20 }, RE = { 36, 0, 0 }, RW = { -120, 0, 0 }, LS = { -8, 0, -6 }, LE = { 72, 0, 0 }, W = { 2, 6, 0 }, R = { 0, -28, 0 }, RH = { 16, 0, 0 }, LH = { -12, 0, 0 }, RK = { -12, 0, 0 }, LK = { -14, 0, 0 } }),
		Light = {
			-- cut one: a moulinet from the right, down across
			T.move("Sabre1", "light", "slash", { 12, 4, 14 }, sab(T.cut(142, 60, 70, -46, { off = "hip", legs = legs, e0 = 40, tw = 24 })), {
				lunge = 2, zone = "high",
				pre = { { at = 0.5, pose = { RS = { 96, 0, 70 }, RE = { 60, 0, 0 }, RW = { -190, 0, 0 }, LS = { -8, 0, -6 }, LE = { 72, 0, 0 }, W = { 2, -14, 0 }, R = { 0, -28, 0 }, RK = { -14, 0, 0 }, LK = { -14, 0, 0 } } } } }),
			-- cut two: the wheel comes back from the left
			T.move("Sabre2", "light", "slash", { 11, 4, 14 }, sab(T.cut(140, -52, 72, 42, { off = "hip", legs = legs, e0 = 40, tw = 24 })), { lunge = 1.5, zone = "high" }),
			-- cut three: rising from the right, under the guard
			T.move("Sabre3", "light", "slash", { 12, 4, 15 }, sab(T.cut(30, 62, 102, -36, { off = "hip", legs = legs, e0 = 30, tw = 28 })), { lunge = 2, zone = "mid" }),
			-- flourish: the whole body turns and the sabre sweeps a full circle
			T.move("SabreWheel", "finisher", "slash", { 17, 6, 36 }, T.cut(96, 96, 90, -52, { off = "hip", legs = legs, e0 = 50, aim = 5, tw = 44, step = "wide" }),
				{ lunge = 2.5, zone = "mid", spin = 360, knockback = { 34, 12 } }),
		},
		-- the sabre drawn right back, then a long leaning cut with the whole arm
		Heavy = T.move("SabreCleave", "heavy", "slash", { 25, 6, 28 },
			sab(T.cut(170, 46, 46, -46, { off = "hip", legs = legs, e0 = 40, tw = 40, lean0 = 10, lean = 26, step = "deep" })),
			{ lunge = 3.5, zone = "high", charge = { max = 36, bonus = 0.4 } }),
		-- riding-by cut on foot
		Sprint = T.move("SabreSprint", "sprint", "slash", { 13, 5, 20 },
			T.cut(100, 92, 84, -42, { off = "hip", e0 = 55, tw = 38, lean = 18, step = "deep" }), { lunge = 7, zone = "mid" }),
		Air = T.move("SabreAir", "air", "slash", { 11, 7, 20 },
			T.airborne(T.cut(168, 30, 56, -30, { off = "hip", e0 = 50, aim = -8, tw = 20, lean = 24, step = "none" }), LAND), { zone = "head" }),
	})
end

----------------------------------------------------------------- GREATSWORD
do
	local legs = { RH = { 10, 0, 8 }, LH = { 10, 0, -8 }, RK = { -22, 0, 0 }, LK = { -22, 0, 0 } }
	table.insert(sets, {
		id = "Greatsword", name = "Greatsword", origin = "Montante and zweihander rules: keep the blade moving",
		desc = "Too heavy to stop, so it never does. Wide sweeps that roll into a full spin, a rising cut and a turning overhead smash.",
		-- the blade resting on the right shoulder
		Guard = { RS = { 30, 0, -30 }, RE = { 116, 0, 0 }, RW = { -22, 0, 0 }, W = { 0, -18, 0 },
			RH = { 10, 0, 8 }, LH = { 10, 0, -8 }, RK = { -22, 0, 0 }, LK = { -22, 0, 0 } },
		Idle = { RS = { -4, 0, 12 }, RE = { 20, 0, 0 }, RW = { -100, 0, 0 }, LS = { 0, 0, -8 }, LE = { 18, 0, 0 }, W = { 4, -4, 0 }, R = { 0, 0, 2 } },
		-- the flat presented across the front, point up and left
		Block = { RS = { 52, 0, -30 }, RE = { 72, 0, 0 }, RW = { -32, 0, 0 }, W = { 4, -8, 0 },
			RH = { 12, 0, 8 }, LH = { 12, 0, -8 }, RK = { -26, 0, 0 }, LK = { -26, 0, 0 } },
		Parry = T.parry(
			{ RS = { 80, 0, 18 }, RE = { 50, 0, 0 }, RW = { -40, 0, 0 }, W = { 4, -26, 0 }, RH = { 12, 0, 8 }, LH = { 12, 0, -8 }, RK = { -26, 0, 0 }, LK = { -26, 0, 0 } },
			{ RS = { 44, 0, -10 }, RE = { 90, 0, 0 }, RW = { -30, 0, 0 }, W = { 2, -22, 0 }, RH = { 10, 0, 8 }, LH = { 10, 0, -8 }, RK = { -22, 0, 0 }, LK = { -22, 0, 0 } }),
		ParryBonus = -2,
		Light = {
			-- a wide flat sweep from the right
			T.move("Great1", "light", "slash", { 14, 5, 17 }, T.cut(86, 100, 85, -46, { off = "two", legs = legs, e0 = 62, aim = 4, tw = 50, step = "R" }), { lunge = 1.5, zone = "mid", armor = true }),
			-- its momentum carries the whole body round for a second pass
			T.move("Great2", "light", "slash", { 14, 6, 18 }, T.cut(90, 96, 84, -52, { off = "two", legs = legs, e0 = 40, aim = 0, tw = 40, step = "wide" }), { lunge = 2, zone = "mid", spin = 360, armor = true }),
			-- out of the turn, a rising cut from the low left
			T.move("Great3", "light", "slash", { 14, 5, 18 }, T.cut(18, -62, 122, 40, { off = "two", legs = legs, e0 = 30, tw = 40, step = "L" }), { lunge = 1.5, zone = "mid", armor = true }),
			-- flourish: one more turn and the blade comes over the top
			T.move("GreatFall", "finisher", "slash", { 20, 7, 44 }, T.cut(176, 10, 46, -10, { off = "two", legs = legs, e0 = 50, aim = -20, tw = 8, lean0 = 14, lean = 30, step = "deep" }), {
				lunge = 3, zone = "head", spin = 360, spinFrom = 0.3, knockback = { 30, 8 }, knockdown = true,
				pre = { { at = 0.55, pose = { RS = { 40, 0, 70 }, RE = { 30, 0, 0 }, RW = { -110, 0, 0 }, W = { -6, -30, 0 }, RK = { -30, 0, 0 }, LK = { -30, 0, 0 }, RH = { 14, 0, 8 }, LH = { 14, 0, -8 } } } },
				post = { { at = 0.5, pose = { RS = { 34, 0, -10 }, RE = { 6, 0, 0 }, RW = { -70, 0, 0 }, W = { -34, 6, 0 }, RH = { 48, 0, 0 }, RK = { -52, 0, 0 }, LH = { -30, 0, 0 }, LK = { -8, 0, 0 } } } } }),
		},
		-- the pendulum: swung far behind, then a turning cleave with everything in it
		Heavy = T.move("GreatPendulum", "heavy", "slash", { 32, 8, 36 },
			T.cut(100, 118, 78, -56, { off = "two", legs = legs, e0 = 34, aim = -4, tw = 58, lean = 18, step = "deep" }),
			{ lunge = 3, zone = "mid", spin = 360, armor = true, charge = { max = 45, bonus = 0.5 }, knockdown = true }),
		-- the point dragged behind the run, then ripped upward
		Sprint = T.move("GreatSprint", "sprint", "slash", { 16, 6, 27 },
			T.cut(-22, 22, 112, -22, { off = "two", e0 = 20, cock = -72, tw = 20, lean0 = -10, lean = 4, step = "deep" }), { lunge = 5, zone = "mid", armor = true }),
		Air = T.move("GreatAir", "air", "slash", { 14, 10, 25 },
			T.airborne(T.cut(176, -6, 46, -8, { off = "two", e0 = 60, aim = -22, tw = 6, lean0 = 18, lean = 34, step = "none" }), LAND), { zone = "head", armor = true, knockdown = true }),
		-- whirlwind: two full turns, the blade level, hitting again each time round
		Skill = T.move("GreatWhirl", "skill", "slash", { 26, 14, 42 },
			T.cut(92, 104, 86, -60, { off = "two", legs = legs, e0 = 24, aim = 0, tw = 30, lean = 6, step = "wide" }),
			{ lunge = 4, zone = "mid", spin = 720, armor = true, rehit = 7, cost = 30 }),
	})
end

-------------------------------------------------------------------- GLADIUS
do
	local legs = { RH = { -6, 0, 0 }, LH = { 22, 0, 0 }, RK = { -26, 0, 0 }, LK = { -30, 0, 0 } }
	local SH = { LS = { 42, 0, 14 }, LE = { 92, 0, 0 } } -- shield held in front
	local function shielded(pose)
		pose.LS, pose.LE = pose.LS or SH.LS, pose.LE or SH.LE
		pose.R = pose.R or { 0, -20, 0 }
		return pose
	end
	local function bash(id, f, reach, extra)
		local m = { id = id, type = "strike", src = "Shield", f = f,
			wind = shielded({ RS = { 5, 0, 14 }, RE = { 86, 0, 0 }, RW = { -76, 0, 0 }, LS = { 30, 0, 2 }, LE = { 118, 0, 0 }, W = { -4, 16, 0 }, RH = { -6, 0, 0 }, LH = { 22, 0, 0 }, RK = { -30, 0, 0 }, LK = { -34, 0, 0 } }),
			hit = shielded({ RS = { -6, 0, 16 }, RE = { 80, 0, 0 }, RW = { -70, 0, 0 }, LS = { 76 + reach, 0, 20 }, LE = { 44 - reach, 0, 0 }, W = { -14, -18, 0 }, RH = { -22, 0, 0 }, LH = { 40, 0, 0 }, RK = { -8, 0, 0 }, LK = { -36, 0, 0 } }),
		}
		m.follow = shielded({ RS = { -8, 0, 16 }, RE = { 80, 0, 0 }, RW = { -70, 0, 0 }, LS = { 80 + reach, 0, 22 }, LE = { 38 - reach, 0, 0 }, W = { -16, -22, 0 }, RH = { -22, 0, 0 }, LH = { 40, 0, 0 }, RK = { -8, 0, 0 }, LK = { -36, 0, 0 } })
		for k, v in pairs(extra or {}) do m[k] = v end
		return m
	end
	local function stab(x0, x1, o)
		o.off, o.legs = "shield", o.legs or legs
		local p = T.thrust(x0, x1, o)
		for _, pose in pairs(p) do pose.R = pose.R or { 0, -20, 0 } end
		return p
	end
	table.insert(sets, {
		id = "Gladius", name = "Gladius and Scutum", origin = "The Roman legionary: shield first, sword second",
		desc = "Crouched behind a body-length shield. The boss punches, the short sword darts out under and over the rim, and the line walks forward.",
		Guard = shielded({ RS = { 5, 0, 12 }, RE = { 85, 0, 0 }, RW = { -75, 0, 0 }, W = { -6, 8, 0 },
			RH = { -6, 0, 0 }, LH = { 22, 0, 0 }, RK = { -26, 0, 0 }, LK = { -30, 0, 0 } }),
		Idle = { RS = { 2, 0, 8 }, RE = { 20, 0, 0 }, RW = { -100, 0, 0 }, LS = { 14, 0, -6 }, LE = { 60, 0, 0 }, W = { 2, 0, 0 } },
		-- the scutum lifted and squared, eyes over the rim
		Block = shielded({ RS = { 0, 0, 14 }, RE = { 88, 0, 0 }, RW = { -76, 0, 0 }, LS = { 62, 0, 22 }, LE = { 98, 0, 0 }, W = { -10, 6, 0 },
			RH = { -4, 0, 0 }, LH = { 26, 0, 0 }, RK = { -34, 0, 0 }, LK = { -38, 0, 0 }, N = { 8, 0, 0 } }),
		-- the rim snaps out to meet the blow
		Parry = T.parry(
			shielded({ RS = { 0, 0, 14 }, RE = { 88, 0, 0 }, RW = { -76, 0, 0 }, LS = { 84, 0, 34 }, LE = { 46, 0, 0 }, W = { -6, -14, 0 }, RH = { -4, 0, 0 }, LH = { 26, 0, 0 }, RK = { -30, 0, 0 }, LK = { -34, 0, 0 } }),
			shielded({ RS = { 4, 0, 12 }, RE = { 86, 0, 0 }, RW = { -76, 0, 0 }, LS = { 50, 0, 18 }, LE = { 86, 0, 0 }, W = { -6, 2, 0 }, RH = { -6, 0, 0 }, LH = { 22, 0, 0 }, RK = { -26, 0, 0 }, LK = { -30, 0, 0 } })),
		ParryBonus = 1,
		Light = {
			-- the boss punches the guard open
			bash("Gladius1", { 11, 3, 13 }, 0, { lunge = 1.5, zone = "mid" }),
			-- a short stab under the rim
			T.move("Gladius2", "light", "thrust", { 10, 3, 12 }, stab(0, 70, { e0 = 100, aim = -8, aim0 = 0, step = "L", tw = 16 }), { lunge = 1.5, zone = "low" }),
			-- and one over it, at the face
			T.move("Gladius3", "light", "thrust", { 11, 3, 14 }, stab(118, 96, { e0 = 108, aim0 = -20, aim = -14, step = "L", tw = 14 }), { lunge = 1.5, zone = "head" }),
			-- flourish: the shield slams them upright and the sword drives in to the hilt
			T.move("GladiusDrive", "finisher", "thrust", { 16, 5, 34 }, stab(-6, 84, { e0 = 106, step = "deepL", lean = 20, tw = 30 }), {
				lunge = 3, zone = "mid", knockback = { 40, 12 },
				pre = { { at = 0.55, pose = shielded({ RS = { -4, 0, 16 }, RE = { 96, 0, 0 }, RW = { -84, 0, 0 }, LS = { 86, 0, 22 }, LE = { 36, 0, 0 }, W = { -10, -16, 0 }, LH = { 34, 0, 0 }, LK = { -36, 0, 0 }, RK = { -14, 0, 0 } }) } } }),
		},
		-- the whole weight goes in behind the scutum
		Heavy = bash("GladiusCharge", { 24, 6, 28 }, 10, { lunge = 5, zone = "mid", armor = true, poise = 1.3, knockdown = true }),
		Sprint = bash("GladiusSprint", { 13, 5, 22 }, 6, { lunge = 6, zone = "mid", armor = true }),
		Air = T.move("GladiusAir", "air", "thrust", { 11, 6, 19 },
			T.airborne(stab(150, 78, { e0 = 60, aim0 = -60, aim = -65, lean = 24, step = "none", legs = T.Tuck }), LAND), { zone = "high" }),
	})
end

return sets

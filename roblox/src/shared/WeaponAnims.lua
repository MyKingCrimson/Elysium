-- Elysium: Ringbearers — procedural weapon animations (shared)
-- Put this ModuleScript in ReplicatedStorage, named "WeaponAnims".
--
-- Angles are degrees in the PARENT part's space (torso for arms, lower torso
-- for the waist, root for the hips):
--   x = pitch: arms/legs swing forward (+) or back (-); waist/root lean back (+) or forward (-)
--   y = twist: + turns to the character's left, - to the right
--   z = roll:  + swings a limb toward the character's right side
-- Joints: RS/RE/RW right shoulder/elbow/wrist, LS/LE left shoulder/elbow,
--         W waist, R root (whole body), RH/LH hips, RK/LK knees.
-- Rule of thumb: the weapon points forward when the arm hangs down, and its
-- angle above horizontal is about RS + RE + RW.
--
-- Each swing has three keyframes:
--   wind   anticipation, reached by the end of the wind-up
--   hit    the strike, snapped into right as the hit lands
--   follow follow-through overshoot just after the hit
-- Lunge = forward studs/s given to the attacker on the hit.
--
-- Two-handed weapons (spear, greataxe) do not pose the left arm: the left hand
-- is placed on the shaft every frame by A.leftArmIK (see WeaponData.LeftHand).
--
-- Each set is modelled on how the weapon was really fought:
--   Dagger   knife fighting / Fiore's dagger: low crouch, live left hand that
--            checks, short thrusts and slashes, a teep (push kick) to break off.
--   Sword    one-handed arming sword, German school cuts: vom Tag guard over the
--            shoulder, Oberhau, Unterhau, Mittelhau, a pommel strike, Zornhau.
--   Spear    two-handed infantry spear: bladed stance, rear hand at the hip,
--            the shaft across the body, jab thrusts that slide through the front
--            hand, a low-high feint, a shaft beat, a butt-spike strike,
--            and a long lunge.
--   Greataxe Dane axe: carried on the shoulder, figure-eight diagonal cuts,
--            a full horizontal sweep, a haft-top jab, an overhead split.

local A = {}

A.Guard = {
	-- crouched, left hand out front to check, knife chambered at the hip
	Dagger = { RS = { 15, 0, 15 }, RE = { 75, 0, 0 }, RW = { -60, 0, 0 }, LS = { 50, 0, -5 }, LE = { 65, 0, 0 },
		W = { -8, 10, 0 }, R = { 0, -15, 0 }, RH = { 12, 0, 0 }, LH = { 18, 0, 0 }, RK = { -20, 0, 0 }, LK = { -22, 0, 0 } },
	-- vom Tag: sword up over the right shoulder, right foot forward
	Sword = { RS = { 60, 0, 30 }, RE = { 80, 0, 0 }, RW = { -5, 0, 0 }, LS = { 20, 0, -15 }, LE = { 40, 0, 0 },
		R = { 0, 15, 0 }, RH = { 15, 0, 0 }, LH = { -10, 0, 0 }, RK = { -10, 0, 0 }, LK = { -15, 0, 0 } },
	-- low guard: rear hand at the hip, shaft across the body, point at the face
	Spear = { RS = { 10, 20, -30 }, RE = { 35, 0, 0 }, RW = { -30, 15, 0 },
		W = { 0, 5, 0 }, R = { 0, -35, 0 }, LH = { 20, 0, 0 }, RH = { -12, 0, 0 }, LK = { -18, 0, 0 }, RK = { -12, 0, 0 } },
	-- shoulder carry: haft across the chest, head up behind the right shoulder
	Greataxe = { RS = { 20, 0, -40 }, RE = { 110, 0, 0 }, RW = { -10, -35, 0 },
		W = { 0, -25, 0 }, RH = { 8, 0, 0 }, LH = { 8, 0, 0 }, RK = { -15, 0, 0 }, LK = { -15, 0, 0 } },
}

-- Relaxed stances out of combat. The character eases into these a few
-- seconds after the last swing, hit or block, and snaps back to the guard
-- the moment a fight starts. Two-handers let go with the left hand here.
A.Idle = {
	-- knife held low at the side, point down, left hand loose
	Dagger = { RS = { 2, 0, 8 }, RE = { 25, 0, 0 }, RW = { -110, 0, 0 }, LS = { 5, 0, -6 }, LE = { 15, 0, 0 },
		W = { 2, 4, 0 } },
	-- sword resting back on the right shoulder
	Sword = { RS = { 45, 0, -25 }, RE = { 110, 0, 0 }, RW = { 15, 0, 0 }, LS = { 0, 0, -6 }, LE = { 20, 0, 0 },
		W = { 2, -6, 0 } },
	-- spear upright beside the body, butt by the right foot
	Spear = { RS = { 12, 0, 18 }, RE = { 70, 0, 0 }, RW = { 8, 0, 0 }, LS = { 0, 0, -6 }, LE = { 15, 0, 0 },
		W = { 2, 5, 0 } },
	-- greataxe hanging head-down at the right side, haft in a loose fist
	Greataxe = { RS = { -5, 0, 12 }, RE = { 20, 0, 0 }, RW = { -95, 0, 0 }, LS = { 0, 0, -8 }, LE = { 18, 0, 0 },
		W = { 4, -4, 0 }, R = { 0, 0, 2 } },
}

A.Swings = {
	-- DAGGER -----------------------------------------------------------------
	-- 1 straight jab-thrust from the hip while the left hand pulls back
	Dagger1 = { lunge = 8,
		wind = { RS = { 0, 0, 15 }, RE = { 95, 0, 0 }, RW = { -65, 0, 0 }, LS = { 55, 0, -5 }, LE = { 50, 0, 0 }, W = { -8, -20, 0 }, RK = { -20, 0, 0 }, LK = { -22, 0, 0 } },
		hit = { RS = { 80, 0, 0 }, RE = { 5, 0, 0 }, RW = { -75, 0, 0 }, LS = { 30, 0, -10 }, LE = { 100, 0, 0 }, W = { -15, 20, 0 }, RH = { 25, 0, 0 }, RK = { -25, 0, 0 } },
		follow = { RS = { 85, 0, 0 }, RE = { 0, 0, 0 }, RW = { -80, 0, 0 }, LS = { 30, 0, -10 }, LE = { 105, 0, 0 }, W = { -18, 24, 0 }, RH = { 25, 0, 0 }, RK = { -25, 0, 0 } } },
	-- 2 backhand slash, left to right
	Dagger2 = { lunge = 6,
		wind = { RS = { 70, 0, -65 }, RE = { 75, 0, 0 }, RW = { -45, 0, 0 }, LS = { 40, 0, -10 }, LE = { 80, 0, 0 }, W = { -8, 30, 0 }, RK = { -20, 0, 0 }, LK = { -20, 0, 0 } },
		hit = { RS = { 80, 0, 50 }, RE = { 10, 0, 0 }, RW = { -65, 0, 0 }, LS = { 40, 0, -10 }, LE = { 80, 0, 0 }, W = { -8, -25, 0 } },
		follow = { RS = { 70, 0, 70 }, RE = { 15, 0, 0 }, RW = { -65, 0, 0 }, LS = { 40, 0, -10 }, LE = { 80, 0, 0 }, W = { -8, -32, 0 } } },
	-- 3 forehand slash, high right to low left
	Dagger3 = { lunge = 6,
		wind = { RS = { 130, 0, 45 }, RE = { 55, 0, 0 }, RW = { -60, 0, 0 }, LS = { 45, 0, -5 }, LE = { 60, 0, 0 }, W = { -5, -25, 0 } },
		hit = { RS = { 50, 0, -50 }, RE = { 15, 0, 0 }, RW = { -50, 0, 0 }, LS = { 35, 0, -10 }, LE = { 90, 0, 0 }, W = { -12, 30, 0 }, RH = { 20, 0, 0 }, RK = { -20, 0, 0 } },
		follow = { RS = { 30, 0, -60 }, RE = { 15, 0, 0 }, RW = { -50, 0, 0 }, LS = { 35, 0, -10 }, LE = { 90, 0, 0 }, W = { -14, 36, 0 }, RH = { 20, 0, 0 }, RK = { -20, 0, 0 } } },
	-- 4 overhand downward stab (fendente) with a step
	Dagger4 = { lunge = 9,
		wind = { RS = { 165, 0, 15 }, RE = { 60, 0, 0 }, RW = { -30, 0, 0 }, LS = { 70, 0, -5 }, LE = { 30, 0, 0 }, W = { 10, -15, 0 } },
		hit = { RS = { 70, 0, 0 }, RE = { 10, 0, 0 }, RW = { -95, 0, 0 }, LS = { 25, 0, -15 }, LE = { 70, 0, 0 }, W = { -22, 10, 0 }, R = { -5, 0, 0 }, RH = { 35, 0, 0 }, RK = { -35, 0, 0 }, LH = { -10, 0, 0 } },
		follow = { RS = { 60, 0, 0 }, RE = { 10, 0, 0 }, RW = { -95, 0, 0 }, LS = { 25, 0, -15 }, LE = { 70, 0, 0 }, W = { -26, 10, 0 }, R = { -5, 0, 0 }, RH = { 35, 0, 0 }, RK = { -35, 0, 0 }, LH = { -10, 0, 0 } } },
	-- 5 FINISHER: left hand checks, then a teep (front push kick)
	DaggerKick = { lunge = 4, finisher = true,
		wind = { RH = { 80, 0, 0 }, RK = { -115, 0, 0 }, LK = { -15, 0, 0 }, W = { 12, 0, 0 }, RS = { 20, 0, 25 }, RE = { 90, 0, 0 }, RW = { -60, 0, 0 }, LS = { 75, 0, -5 }, LE = { 20, 0, 0 } },
		hit = { RH = { 85, 0, 0 }, RK = { -5, 0, 0 }, W = { 20, 0, 0 }, R = { 12, 0, 0 }, RS = { 15, 0, 35 }, RE = { 80, 0, 0 }, RW = { -60, 0, 0 }, LS = { 30, 0, -35 }, LE = { 60, 0, 0 } },
		follow = { RH = { 78, 0, 0 }, RK = { -15, 0, 0 }, W = { 18, 0, 0 }, R = { 10, 0, 0 }, RS = { 15, 0, 35 }, RE = { 80, 0, 0 }, RW = { -60, 0, 0 }, LS = { 30, 0, -35 }, LE = { 60, 0, 0 } } },
	-- HEAVY: the left hand grabs and pulls while the knife drives into the gut
	DaggerHeavy = { lunge = 18,
		wind = { RS = { -5, 0, 15 }, RE = { 115, 0, 0 }, RW = { -70, 0, 0 }, LS = { 85, 0, 5 }, LE = { 10, 0, 0 }, W = { -5, -35, 0 }, RK = { -30, 0, 0 }, LK = { -30, 0, 0 } },
		hit = { RS = { 75, 0, 0 }, RE = { 5, 0, 0 }, RW = { -75, 0, 0 }, LS = { 25, 0, -10 }, LE = { 110, 0, 0 }, W = { -22, 28, 0 }, R = { -8, 0, 0 }, RH = { 40, 0, 0 }, RK = { -30, 0, 0 }, LH = { -20, 0, 0 } },
		follow = { RS = { 80, 0, 0 }, RE = { 0, 0, 0 }, RW = { -80, 0, 0 }, LS = { 20, 0, -10 }, LE = { 115, 0, 0 }, W = { -25, 32, 0 }, R = { -8, 0, 0 }, RH = { 40, 0, 0 }, RK = { -30, 0, 0 }, LH = { -20, 0, 0 } } },

	-- SWORD ------------------------------------------------------------------
	-- 1 Oberhau: descending diagonal from the right shoulder, stepping in
	Sword1 = { lunge = 8,
		wind = { RS = { 150, 0, 40 }, RE = { 40, 0, 0 }, RW = { 0, 0, 0 }, LS = { 30, 0, -20 }, LE = { 40, 0, 0 }, W = { 5, -30, 0 } },
		hit = { RS = { 60, 0, -40 }, RE = { 0, 0, 0 }, RW = { -40, 0, 0 }, LS = { 15, 0, -25 }, LE = { 30, 0, 0 }, W = { -10, 30, 0 }, RH = { 25, 0, 0 }, RK = { -15, 0, 0 }, LH = { -10, 0, 0 } },
		follow = { RS = { 35, 0, -60 }, RE = { 0, 0, 0 }, RW = { -45, 0, 0 }, LS = { 10, 0, -30 }, LE = { 30, 0, 0 }, W = { -14, 40, 0 }, RH = { 25, 0, 0 }, RK = { -15, 0, 0 }, LH = { -10, 0, 0 } } },
	-- 2 Unterhau: rising backhand from low left to high right
	Sword2 = { lunge = 7,
		wind = { RS = { 20, 0, -50 }, RE = { 30, 0, 0 }, RW = { -40, 0, 0 }, LS = { 20, 0, -30 }, LE = { 30, 0, 0 }, W = { -10, 35, 0 }, RK = { -25, 0, 0 }, LK = { -25, 0, 0 } },
		hit = { RS = { 100, 0, 35 }, RE = { 0, 0, 0 }, RW = { -60, 0, 0 }, LS = { 20, 0, -30 }, LE = { 30, 0, 0 }, W = { 0, -25, 0 } },
		follow = { RS = { 120, 0, 45 }, RE = { 10, 0, 0 }, RW = { -50, 0, 0 }, LS = { 20, 0, -30 }, LE = { 30, 0, 0 }, W = { 5, -32, 0 } } },
	-- 3 Mittelhau: flat horizontal cut from the right
	Sword3 = { lunge = 8,
		wind = { RS = { 90, 0, 90 }, RE = { 60, 0, 0 }, RW = { -20, 0, 0 }, LS = { 40, 0, -20 }, LE = { 40, 0, 0 }, W = { 0, -40, 0 } },
		hit = { RS = { 85, 0, -30 }, RE = { 0, 0, 0 }, RW = { -80, 0, 0 }, LS = { 15, 0, -35 }, LE = { 30, 0, 0 }, W = { -5, 35, 0 }, RH = { 20, 0, 0 }, RK = { -15, 0, 0 } },
		follow = { RS = { 80, 0, -55 }, RE = { 0, 0, 0 }, RW = { -80, 0, 0 }, LS = { 10, 0, -40 }, LE = { 30, 0, 0 }, W = { -5, 45, 0 }, RH = { 20, 0, 0 }, RK = { -15, 0, 0 } } },
	-- 4 FINISHER: pommel strike to the face with a body check
	SwordShove = { lunge = 16, finisher = true,
		wind = { RS = { 40, 0, 10 }, RE = { 120, 0, 0 }, RW = { -30, 0, 0 }, LS = { 50, 0, 30 }, LE = { 90, 0, 0 }, W = { 0, -40, 0 }, R = { 0, 10, 0 }, RK = { -25, 0, 0 }, LK = { -25, 0, 0 } },
		hit = { RS = { 95, 0, -10 }, RE = { 20, 0, 0 }, RW = { 60, 0, 0 }, LS = { 90, 0, 20 }, LE = { 20, 0, 0 }, W = { -15, 20, 0 }, R = { -10, 0, 0 }, RH = { 35, 0, 0 }, RK = { -30, 0, 0 } },
		follow = { RS = { 98, 0, -10 }, RE = { 15, 0, 0 }, RW = { 60, 0, 0 }, LS = { 92, 0, 20 }, LE = { 15, 0, 0 }, W = { -18, 22, 0 }, R = { -10, 0, 0 }, RH = { 35, 0, 0 }, RK = { -30, 0, 0 } } },
	-- HEAVY: Zornhau, the wrath cut with the whole body behind it
	SwordHeavy = { lunge = 12,
		wind = { RS = { 170, 0, 20 }, RE = { 60, 0, 0 }, RW = { 20, 0, 0 }, LS = { 120, 0, -30 }, LE = { 30, 0, 0 }, W = { 15, -35, 0 }, R = { 0, 15, 0 }, RK = { -15, 0, 0 } },
		hit = { RS = { 50, 0, -25 }, RE = { 0, 0, 0 }, RW = { -45, 0, 0 }, LS = { 30, 0, -10 }, LE = { 20, 0, 0 }, W = { -25, 25, 0 }, RH = { 40, 0, 0 }, RK = { -35, 0, 0 }, LH = { -25, 0, 0 } },
		follow = { RS = { 30, 0, -45 }, RE = { 0, 0, 0 }, RW = { -45, 0, 0 }, LS = { 25, 0, -15 }, LE = { 20, 0, 0 }, W = { -30, 32, 0 }, RH = { 40, 0, 0 }, RK = { -35, 0, 0 }, LH = { -25, 0, 0 } } },

	-- SPEAR ------------------------------------------------------------------
	-- 1 jab: the rear hand drives the shaft forward, sliding it through the front hand
	Spear1 = { lunge = 10,
		wind = { RS = { -10, 20, -30 }, RE = { 55, 0, 0 }, RW = { -40, 15, 0 }, W = { 0, -5, 0 }, R = { 0, -35, 0 }, LH = { 20, 0, 0 }, RH = { -12, 0, 0 }, LK = { -18, 0, 0 }, RK = { -12, 0, 0 } },
		hit = { RS = { 45, 20, -25 }, RE = { 0, 0, 0 }, RW = { -45, 15, 0 }, W = { -10, 15, 0 }, R = { 0, -30, 0 }, LH = { 30, 0, 0 }, LK = { -25, 0, 0 }, RH = { -15, 0, 0 } },
		follow = { RS = { 50, 20, -25 }, RE = { 0, 0, 0 }, RW = { -50, 15, 0 }, W = { -12, 18, 0 }, R = { 0, -30, 0 }, LH = { 30, 0, 0 }, LK = { -25, 0, 0 }, RH = { -15, 0, 0 } } },
	-- 2 feint low, thrust high: the point dips to the legs, then rises to the face
	Spear2 = { lunge = 10,
		wind = { RS = { 5, 20, -30 }, RE = { 20, 0, 0 }, RW = { -65, 15, 0 }, W = { -10, 0, 0 }, R = { 0, -35, 0 }, LH = { 25, 0, 0 }, LK = { -30, 0, 0 }, RK = { -25, 0, 0 } },
		hit = { RS = { 60, 20, -25 }, RE = { 10, 0, 0 }, RW = { -60, 15, 0 }, W = { -8, 15, 0 }, R = { 0, -30, 0 }, LH = { 30, 0, 0 }, LK = { -25, 0, 0 }, RH = { -15, 0, 0 } },
		follow = { RS = { 65, 20, -25 }, RE = { 10, 0, 0 }, RW = { -63, 15, 0 }, W = { -10, 18, 0 }, R = { 0, -30, 0 }, LH = { 30, 0, 0 }, LK = { -25, 0, 0 }, RH = { -15, 0, 0 } } },
	-- 3 beat: the shaft sweeps right to left to knock the guard aside
	Spear3 = { lunge = 6,
		wind = { RS = { 30, 20, 5 }, RE = { 40, 0, 0 }, RW = { -40, 15, 0 }, W = { 0, -45, 0 }, R = { 0, -35, 0 }, RK = { -15, 0, 0 }, LK = { -15, 0, 0 } },
		hit = { RS = { 40, 20, -50 }, RE = { 20, 0, 0 }, RW = { -40, 15, 0 }, W = { -5, 35, 0 }, R = { 0, -35, 0 }, LH = { 15, 0, 0 } },
		follow = { RS = { 40, 20, -60 }, RE = { 20, 0, 0 }, RW = { -40, 15, 0 }, W = { -5, 45, 0 }, R = { 0, -35, 0 }, LH = { 15, 0, 0 } } },
	-- 4 FINISHER: the spear turns and the butt spike drives into the chest
	SpearShove = { lunge = 16, finisher = true,
		wind = { RS = { 30, 20, 20 }, RE = { 90, 0, 0 }, RW = { 60, 15, 0 }, W = { 0, 40, 0 }, R = { 0, -20, 0 }, RK = { -20, 0, 0 }, LK = { -20, 0, 0 } },
		hit = { RS = { 70, 20, -20 }, RE = { 10, 0, 0 }, RW = { 95, 15, 0 }, W = { -15, -10, 0 }, R = { -10, -30, 0 }, RH = { 35, 0, 0 }, RK = { -30, 0, 0 } },
		follow = { RS = { 75, 20, -20 }, RE = { 5, 0, 0 }, RW = { 95, 15, 0 }, W = { -18, -12, 0 }, R = { -10, -30, 0 }, RH = { 35, 0, 0 }, RK = { -30, 0, 0 } } },
	-- HEAVY: long lunge, front knee deep, rear leg straight, full extension
	SpearHeavy = { lunge = 26,
		wind = { RS = { -20, 20, -30 }, RE = { 60, 0, 0 }, RW = { -40, 15, 0 }, W = { 5, -25, 0 }, R = { 0, -35, 0 }, LK = { -35, 0, 0 }, RK = { -35, 0, 0 } },
		hit = { RS = { 55, 20, -25 }, RE = { 0, 0, 0 }, RW = { -50, 15, 0 }, W = { -25, 20, 0 }, R = { -15, -30, 0 }, LH = { 55, 0, 0 }, LK = { -45, 0, 0 }, RH = { -35, 0, 0 }, RK = { 0, 0, 0 } },
		follow = { RS = { 60, 20, -25 }, RE = { 0, 0, 0 }, RW = { -55, 15, 0 }, W = { -28, 22, 0 }, R = { -15, -30, 0 }, LH = { 55, 0, 0 }, LK = { -45, 0, 0 }, RH = { -35, 0, 0 }, RK = { 0, 0, 0 } } },

	-- GREATAXE ---------------------------------------------------------------
	-- 1 descending diagonal off the shoulder, right high to left low
	Axe1 = { lunge = 6,
		wind = { RS = { 145, 0, -15 }, RE = { 60, 0, 0 }, RW = { 0, -20, 0 }, W = { 10, -30, 0 }, RK = { -15, 0, 0 }, LK = { -15, 0, 0 } },
		hit = { RS = { 60, 0, -50 }, RE = { 0, 0, 0 }, RW = { -40, 0, 0 }, W = { -20, 30, 0 }, RH = { 30, 0, 0 }, RK = { -25, 0, 0 } },
		follow = { RS = { 40, 0, -60 }, RE = { 0, 0, 0 }, RW = { -45, 0, 0 }, W = { -24, 40, 0 }, RH = { 30, 0, 0 }, RK = { -25, 0, 0 } } },
	-- 2 rising backhand: the figure-eight returns from low left to high right
	Axe2 = { lunge = 6,
		wind = { RS = { 15, 0, -60 }, RE = { 30, 0, 0 }, RW = { -40, 0, 0 }, W = { -10, 40, 0 }, RK = { -25, 0, 0 }, LK = { -25, 0, 0 } },
		hit = { RS = { 95, 0, 0 }, RE = { 0, 0, 0 }, RW = { -50, 0, 0 }, W = { 0, -35, 0 } },
		follow = { RS = { 120, 0, 20 }, RE = { 0, 0, 0 }, RW = { -50, 0, 0 }, W = { 5, -42, 0 } } },
	-- 3 full horizontal sweep from the right, hips leading
	Axe3 = { lunge = 8,
		wind = { RS = { 75, 0, 15 }, RE = { 80, 0, 0 }, RW = { -30, 0, 0 }, W = { 0, -70, 0 }, R = { 0, -25, 0 }, RK = { -20, 0, 0 }, LK = { -20, 0, 0 } },
		hit = { RS = { 85, 0, -50 }, RE = { 0, 0, 0 }, RW = { -80, 0, 0 }, W = { -5, 40, 0 }, R = { 0, 10, 0 }, RH = { 20, 0, 0 }, RK = { -20, 0, 0 } },
		follow = { RS = { 80, 0, -65 }, RE = { 0, 0, 0 }, RW = { -80, 0, 0 }, W = { -5, 55, 0 }, R = { 0, 15, 0 }, RH = { 20, 0, 0 }, RK = { -20, 0, 0 } } },
	-- 4 FINISHER: both hands drive the top of the haft forward in a jab
	AxeShove = { lunge = 14, finisher = true,
		wind = { RS = { 25, 0, -20 }, RE = { 100, 0, 0 }, RW = { -40, 0, 0 }, W = { 5, 30, 0 }, RK = { -25, 0, 0 }, LK = { -25, 0, 0 } },
		hit = { RS = { 70, 0, -15 }, RE = { 10, 0, 0 }, RW = { -80, 0, 0 }, W = { -20, -10, 0 }, R = { -10, 0, 0 }, RH = { 40, 0, 0 }, RK = { -30, 0, 0 } },
		follow = { RS = { 73, 0, -15 }, RE = { 5, 0, 0 }, RW = { -80, 0, 0 }, W = { -22, -12, 0 }, R = { -10, 0, 0 }, RH = { 40, 0, 0 }, RK = { -30, 0, 0 } } },
	-- HEAVY: overhead split, leaning back then folding over a deep step
	AxeHeavy = { lunge = 10,
		wind = { RS = { 160, 0, -30 }, RE = { 80, 0, 0 }, RW = { 20, 0, 0 }, W = { 25, -10, 0 }, RK = { -20, 0, 0 }, LK = { -20, 0, 0 } },
		hit = { RS = { 45, 0, -15 }, RE = { 0, 0, 0 }, RW = { -60, 0, 0 }, W = { -40, 0, 0 }, R = { -10, 0, 0 }, RH = { 45, 0, 0 }, RK = { -50, 0, 0 }, LK = { -20, 0, 0 } },
		follow = { RS = { 30, 0, -15 }, RE = { 0, 0, 0 }, RW = { -60, 0, 0 }, W = { -45, 0, 0 }, R = { -10, 0, 0 }, RH = { 45, 0, 0 }, RK = { -50, 0, 0 }, LK = { -20, 0, 0 } } },
}

A.Joints = {
	RS = { "RightUpperArm", "RightShoulder" }, RE = { "RightLowerArm", "RightElbow" },
	RW = { "RightHand", "RightWrist" }, LS = { "LeftUpperArm", "LeftShoulder" },
	LE = { "LeftLowerArm", "LeftElbow" }, W = { "UpperTorso", "Waist" },
	R = { "LowerTorso", "Root" }, RH = { "RightUpperLeg", "RightHip" },
	LH = { "LeftUpperLeg", "LeftHip" }, RK = { "RightLowerLeg", "RightKnee" },
	LK = { "LeftLowerLeg", "LeftKnee" },
	-- used by the movement layer (ReplicatedStorage.Locomotion)
	N = { "Head", "Neck" }, RA = { "RightFoot", "RightAnkle" },
	LA = { "LeftFoot", "LeftAnkle" },
}

-- Builds the rotation for one joint from {x, y, z} degrees in parent space.
-- Shoulders: z sweeps the arm sideways. When the arm is raised forward the
-- sweep turns into a horizontal swing (yaw), when it hangs down it raises the
-- arm out to the side (roll), and in between it blends.
function A.rotation(jointName, angles)
	local x, y, z = math.rad(angles[1]), math.rad(angles[2]), math.rad(angles[3])
	if jointName == "RightShoulder" or jointName == "LeftShoulder" then
		local s = math.clamp(math.sin(x), 0, 1)
		return CFrame.Angles(0, y - z * s, 0) * CFrame.Angles(x, 0, 0) * CFrame.Angles(0, 0, z * (1 - s))
	end
	return CFrame.Angles(x, y, z)
end

-- Turns a parent-space rotation into the joint's own Transform space.
function A.toJoint(joint, angles)
	local r = A.rotation(joint.Name, angles)
	local frame
	if joint:IsA("Motor6D") then
		frame = joint.C0
	elseif joint.Attachment0 then
		frame = joint.Attachment0.CFrame
	else
		return r
	end
	frame = frame.Rotation
	return frame:Inverse() * r * frame
end

-- A shift in the parent's space (studs) as a joint Transform.
function A.offset(joint, v)
	local frame
	if joint:IsA("Motor6D") then
		frame = joint.C0
	elseif joint.Attachment0 then
		frame = joint.Attachment0.CFrame
	else
		return CFrame.new(v)
	end
	return CFrame.new(frame.Rotation:VectorToObjectSpace(v))
end

-- Joint frames: Part0, its frame, and Part1's frame (Motor6D or AnimationConstraint).
local function frames(joint)
	if joint:IsA("Motor6D") then return joint.Part0, joint.C0, joint.C1 end
	return joint.Attachment0.Parent, joint.Attachment0.CFrame, joint.Attachment1.CFrame
end

-- A part rotation whose -Y axis points from a to b (limbs hang along -Y).
local function limbRotation(a, b, ref)
	local up = (a - b).Unit
	local x = ref - up * ref:Dot(up)
	if x.Magnitude < 1e-3 then x = up:Cross(Vector3.zAxis) end
	return CFrame.fromMatrix(Vector3.zero, x.Unit, up)
end

-- Two-bone IK: returns the LeftShoulder and LeftElbow Transforms that put the
-- left hand on the equipped weapon's shaft. `grip` is {min, max}: how far along
-- the shaft from the right hand the left hand may hold (+ towards the head).
-- Within that range the hand slides to the spot nearest a comfortable reach
-- in front of the body, the way a spear slides through the front hand on a
-- thrust. Uses last frame's part positions.
function A.leftArmIK(char, gripRange)
	local torso = char:FindFirstChild("UpperTorso")
	local ua, la, hand = char:FindFirstChild("LeftUpperArm"), char:FindFirstChild("LeftLowerArm"), char:FindFirstChild("LeftHand")
	local weapon = char:FindFirstChild("EquippedWeapon")
	local grip = weapon and weapon.PrimaryPart
	if not (torso and ua and la and hand and grip) then return end
	local ls, le, lw = ua:FindFirstChild("LeftShoulder"), la:FindFirstChild("LeftElbow"), hand:FindFirstChild("LeftWrist")
	if not (ls and le and lw) then return end
	local _, sc0, sc1 = frames(ls)
	local _, ec0, ec1 = frames(le)
	local _, wc0 = frames(lw)
	local l1 = (ec0.Position - sc1.Position).Magnitude
	local l2 = (wc0.Position - ec1.Position).Magnitude + 0.25
	local tcf = torso.CFrame
	local s = (tcf * sc0).Position
	local gcf = grip.CFrame
	local rest = s + tcf.LookVector * 1.6 - tcf.UpVector * 0.6 + tcf.RightVector * 0.4
	local t = math.clamp((rest - gcf.Position):Dot(gcf.UpVector), gripRange[1], gripRange[2])
	local target = gcf.Position + gcf.UpVector * t
	if (target - s).Magnitude > l1 + l2 then
		-- out of reach: grab the spot on the shaft nearest the shoulder instead
		t = math.clamp((s - gcf.Position):Dot(gcf.UpVector), gripRange[1], gripRange[2])
		target = gcf.Position + gcf.UpVector * t
	end
	local toT = target - s
	if toT.Magnitude < 1e-3 then return end
	local dir = toT.Unit
	local d = math.clamp(toT.Magnitude, math.abs(l1 - l2) + 0.05, l1 + l2 - 0.02)
	local cosA = math.clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
	local pole = tcf:VectorToWorldSpace(Vector3.new(-0.6, -1, 0.2))
	local n = pole - dir * pole:Dot(dir)
	if n.Magnitude < 1e-3 then n = -tcf.RightVector end
	n = n.Unit
	local elbow = s + dir * cosA * l1 + n * math.sqrt(1 - cosA * cosA) * l1
	local handPos = s + dir * d
	local ref = tcf.RightVector
	local uaRot = limbRotation(s, elbow, ref)
	local uaCF = CFrame.new(s - uaRot:VectorToWorldSpace(sc1.Position)) * uaRot
	local laRot = limbRotation(elbow, handPos, ref)
	local laCF = CFrame.new(elbow - laRot:VectorToWorldSpace(ec1.Position)) * laRot
	local shoulderT = sc0:Inverse() * tcf:Inverse() * uaCF * sc1
	local elbowT = ec0:Inverse() * uaCF:Inverse() * laCF * ec1
	return shoulderT, elbowT, ls, le
end

-- FISTS ----------------------------------------------------------------------
-- Bare-knuckle boxing, only for characters proficient in the fist style
-- (GameServer lets them holster their weapon): a high guard with the fists by
-- the chin, jab, cross, lead hook, a two-hand shove finisher and a crouching
-- uppercut for the heavy. Kept in one block so it can be added to a place
-- whose WeaponAnims has other changes.
A.Guard.Fists = { RS = { 45, 0, -12 }, RE = { 115, 0, 0 }, RW = { -10, 0, 0 }, LS = { 55, 0, 12 }, LE = { 110, 0, 0 },
	W = { -6, 15, 0 }, R = { 0, -20, 0 }, LH = { 15, 0, 0 }, RH = { -8, 0, 0 }, LK = { -15, 0, 0 }, RK = { -12, 0, 0 } }
-- out of combat: hands loose at the sides
A.Idle.Fists = { RS = { 4, 0, 6 }, RE = { 18, 0, 0 }, LS = { 4, 0, -6 }, LE = { 18, 0, 0 }, W = { 2, 0, 0 } }
-- 1 lead-hand jab, turning the shoulder in
A.Swings.Fist1 = { lunge = 6,
	wind = { RS = { 45, 0, -12 }, RE = { 115, 0, 0 }, LS = { 42, 0, 10 }, LE = { 125, 0, 0 }, W = { -6, 22, 0 }, LK = { -18, 0, 0 } },
	hit = { RS = { 50, 0, -12 }, RE = { 115, 0, 0 }, LS = { 90, 0, 6 }, LE = { 5, 0, 0 }, W = { -8, -18, 0 }, LH = { 20, 0, 0 }, LK = { -20, 0, 0 } },
	follow = { RS = { 50, 0, -12 }, RE = { 115, 0, 0 }, LS = { 93, 0, 5 }, LE = { 0, 0, 0 }, W = { -9, -22, 0 }, LH = { 20, 0, 0 }, LK = { -20, 0, 0 } } }
-- 2 rear-hand cross, hips turning through
A.Swings.Fist2 = { lunge = 8,
	wind = { RS = { 35, 0, -10 }, RE = { 125, 0, 0 }, LS = { 55, 0, 12 }, LE = { 110, 0, 0 }, W = { -5, 28, 0 }, RK = { -18, 0, 0 } },
	hit = { RS = { 90, 0, -6 }, RE = { 5, 0, 0 }, LS = { 50, 0, 15 }, LE = { 120, 0, 0 }, W = { -12, -32, 0 }, RH = { 20, 0, 0 }, RK = { -22, 0, 0 } },
	follow = { RS = { 94, 0, -5 }, RE = { 0, 0, 0 }, LS = { 50, 0, 15 }, LE = { 120, 0, 0 }, W = { -14, -38, 0 }, RH = { 20, 0, 0 }, RK = { -22, 0, 0 } } }
-- 3 lead hook: the elbow comes up level and the body whips round
A.Swings.Fist3 = { lunge = 6,
	wind = { RS = { 45, 0, -12 }, RE = { 115, 0, 0 }, LS = { 75, 0, -55 }, LE = { 95, 0, 0 }, W = { -4, 32, 0 }, LK = { -22, 0, 0 } },
	hit = { RS = { 50, 0, -12 }, RE = { 115, 0, 0 }, LS = { 85, 0, 20 }, LE = { 90, 0, 0 }, W = { -8, -36, 0 }, LK = { -18, 0, 0 } },
	follow = { RS = { 50, 0, -12 }, RE = { 115, 0, 0 }, LS = { 85, 0, 30 }, LE = { 90, 0, 0 }, W = { -10, -44, 0 }, LK = { -18, 0, 0 } } }
-- 4 finisher: both palms drive into the chest and shove
A.Swings.FistShove = { lunge = 16, finisher = true,
	wind = { RS = { 40, 0, 10 }, RE = { 125, 0, 0 }, RW = { 40, 0, 0 }, LS = { 40, 0, -10 }, LE = { 125, 0, 0 }, W = { 6, 0, 0 }, RK = { -28, 0, 0 }, LK = { -28, 0, 0 } },
	hit = { RS = { 88, 0, 8 }, RE = { 10, 0, 0 }, RW = { 70, 0, 0 }, LS = { 88, 0, -8 }, LE = { 10, 0, 0 }, W = { -18, 0, 0 }, R = { -8, 0, 0 }, RH = { 35, 0, 0 }, RK = { -30, 0, 0 } },
	follow = { RS = { 92, 0, 8 }, RE = { 5, 0, 0 }, RW = { 70, 0, 0 }, LS = { 92, 0, -8 }, LE = { 5, 0, 0 }, W = { -20, 0, 0 }, R = { -9, 0, 0 }, RH = { 35, 0, 0 }, RK = { -30, 0, 0 } } }
-- HEAVY: drop low, then a rising rear uppercut
A.Swings.FistHeavy = { lunge = 10,
	wind = { RS = { 10, 0, -8 }, RE = { 120, 0, 0 }, LS = { 55, 0, 12 }, LE = { 115, 0, 0 }, W = { -14, 30, 0 }, R = { -6, 0, 0 }, RK = { -40, 0, 0 }, LK = { -40, 0, 0 }, RH = { 25, 0, 0 }, LH = { 25, 0, 0 } },
	hit = { RS = { 120, 0, -10 }, RE = { 70, 0, 0 }, LS = { 50, 0, 15 }, LE = { 120, 0, 0 }, W = { 8, -30, 0 }, R = { 4, 0, 0 }, RK = { -5, 0, 0 }, LK = { -10, 0, 0 } },
	follow = { RS = { 130, 0, -10 }, RE = { 60, 0, 0 }, LS = { 50, 0, 15 }, LE = { 120, 0, 0 }, W = { 10, -34, 0 }, R = { 5, 0, 0 }, RK = { -5, 0, 0 }, LK = { -10, 0, 0 } } }

return A

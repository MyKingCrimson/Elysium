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
	LW = { "LeftHand", "LeftWrist" },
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

-- Where along the shaft the left hand holds: the comfortable spot, or as near to it as a bent arm can reach.
function A.leftHold(grip, axis, shoulder, rest, reach, gripRange)
	local t = (rest - grip):Dot(axis)
	local mid = (shoulder - grip):Dot(axis)
	local off = (shoulder - grip - axis * mid).Magnitude
	local free = math.sqrt(math.max(0, reach * reach - off * off))
	return math.clamp(math.clamp(t, mid - free, mid + free), gripRange[1], gripRange[2])
end

-- How fast the arm that follows a shaft may turn. When the shaft swings past the shoulder the elbow has to change
-- sides; without a limit it does so in a single frame. The hand catches up with the shaft a few frames later.
A.ArmTurnRate = math.rad(2100) -- a second: 35 degrees in a 60th

-- `to`, or as far towards it as a joint can turn from `from` in `dt` seconds.
function A.turnToward(from, to, dt)
	if not from then return to end
	local _, angle = (from:Inverse() * to):ToAxisAngle()
	local most = A.ArmTurnRate * dt
	return angle > most and from:Lerp(to, most / angle) or to
end

-- Two-bone IK: the shoulder and elbow Transforms that put a hand on `target` (world), the elbow where the pose has it.
-- torsoCF: where the chest is, if that is known better than from the last picture.
function A.armTo(char, right, target, torsoCF)
	local torso = char:FindFirstChild("UpperTorso")
	local side = right and "Right" or "Left"
	local ua, la, hand = char:FindFirstChild(side .. "UpperArm"), char:FindFirstChild(side .. "LowerArm"), char:FindFirstChild(side .. "Hand")
	if not (torso and ua and la and hand) then return end
	local ls, le, lw = ua:FindFirstChild(side .. "Shoulder"), la:FindFirstChild(side .. "Elbow"), hand:FindFirstChild(side .. "Wrist")
	if not (ls and le and lw) then return end
	local _, sc0, sc1 = frames(ls)
	local _, ec0, ec1 = frames(le)
	local _, wc0 = frames(lw)
	local l1 = (ec0.Position - sc1.Position).Magnitude
	local l2 = (wc0.Position - ec1.Position).Magnitude + 0.25
	local bone = ec0.Position - sc1.Position
	-- the shoulder joint sits beside the arm, so a straight arm reaches a little less far than its bones add up to
	local reach = math.sqrt(bone.X ^ 2 + (Vector3.new(0, bone.Y, bone.Z).Magnitude + l2) ^ 2) - 0.01
	local tcf = torsoCF or torso.CFrame
	local s = (tcf * sc0).Position
	local toT = target - s
	if toT.Magnitude < 1e-3 then return end
	local dir = toT.Unit
	local d = math.clamp(toT.Magnitude, math.abs(l1 - l2) + 0.05, reach)
	local cosA = math.clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
	-- the elbow goes to the side where the pose has it: clips keep it clear of the body
	local pole = (tcf * sc0 * ls.Transform * sc1:Inverse() * ec0).Position - s
	local n = pole - dir * pole:Dot(dir)
	if n.Magnitude < 0.08 then
		pole = tcf:VectorToWorldSpace(Vector3.new(right and 0.6 or -0.6, -1, 0.2))
		n = pole - dir * pole:Dot(dir)
		if n.Magnitude < 1e-3 then n = right and tcf.RightVector or -tcf.RightVector end
	end
	n = n.Unit
	local elbow = s + dir * cosA * l1 + n * math.sqrt(1 - cosA * cosA) * l1
	local handPos = s + dir * d
	-- the shoulder joint sits beside the arm, not on top of it: the hinge of the elbow (x) is the
	-- axis square to the forearm that puts the upper arm's own elbow end on that spot
	local u, f = (elbow - s).Unit, (handPos - elbow).Unit
	local side = u - f * u:Dot(f)
	local x = tcf.RightVector
	if side.Magnitude > 1e-3 then
		local want = math.clamp(bone.X / l1 / side.Magnitude, -1, 1)
		side = side.Unit
		local up = f:Cross(side)
		x = side * want - up * math.sqrt(1 - want * want) -- of the two ways, the one an elbow can bend
	end
	-- upper arm: x known, y from the bone
	local flat = Vector3.new(0, bone.Y, bone.Z)
	local across = u * l1 - x * bone.X
	local uaRot
	if across.Magnitude > 1e-3 and flat.Magnitude > 1e-3 then
		uaRot = CFrame.fromMatrix(Vector3.zero, x, -(across - x * across:Dot(x)).Unit)
	else
		uaRot = limbRotation(s, elbow, x)
	end
	local uaCF = CFrame.new(s - uaRot:VectorToWorldSpace(sc1.Position)) * uaRot
	local laRot = limbRotation(elbow, handPos, x)
	local laCF = CFrame.new(elbow - laRot:VectorToWorldSpace(ec1.Position)) * laRot
	local shoulderT = sc0:Inverse() * tcf:Inverse() * uaCF * sc1
	local elbowT = ec0:Inverse() * uaCF:Inverse() * laCF * ec1
	return shoulderT, elbowT, ls, le
end

-- The same for a leg: the hip and knee Transforms that put that ankle on `target` (world), knee forward. hipsCF: where the LowerTorso is
-- (default: last frame's). side: how far the knee points outward (0 = straight ahead).
function A.legTo(char, right, target, hipsCF, side)
	local name = right and "Right" or "Left"
	local hips, ul, ll, foot = char:FindFirstChild("LowerTorso"), char:FindFirstChild(name .. "UpperLeg"), char:FindFirstChild(name .. "LowerLeg"), char:FindFirstChild(name .. "Foot")
	if not (hips and ul and ll and foot) then return end
	local hj, kj, aj = ul:FindFirstChild(name .. "Hip"), ll:FindFirstChild(name .. "Knee"), foot:FindFirstChild(name .. "Ankle")
	if not (hj and kj and aj) then return end
	local _, hc0, hc1 = frames(hj)
	local _, kc0, kc1 = frames(kj)
	local _, ac0 = frames(aj)
	local thigh, shin = kc0.Position - hc1.Position, ac0.Position - kc1.Position
	local l1, l2 = thigh.Magnitude, shin.Magnitude
	local tcf = hipsCF or hips.CFrame
	local from = (tcf * hc0).Position
	local to = target - from
	if to.Magnitude < 1e-3 then return end
	local dir, d = to.Unit, math.clamp(to.Magnitude, math.abs(l1 - l2) + 0.05, l1 + l2 - 0.01)
	-- a foot at the height of the hips or above: the knee points up, or it would flip over when the foot passes straight ahead
	local high = math.max(0, dir:Dot(tcf.UpVector) + 0.3) * 2.4
	local ahead = tcf.LookVector + tcf.UpVector * (0.25 + high) + tcf.RightVector * ((right and 1 or -1) * (side or 0))
	local n = ahead - dir * ahead:Dot(dir)
	if n.Magnitude < 1e-3 then return end
	n = n.Unit
	local cosA = math.clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
	local knee = from + dir * cosA * l1 + n * math.sqrt(1 - cosA * cosA) * l1
	local ankle = from + dir * d
	local x = dir:Cross(n) -- the hinge: the front of the leg looks where the knee points
	local uRot = limbRotation(from, knee, x)
	local uCF = CFrame.new(from - uRot:VectorToWorldSpace(hc1.Position)) * uRot
	local lRot = limbRotation(knee, ankle, x)
	local lCF = CFrame.new(knee - lRot:VectorToWorldSpace(kc1.Position)) * lRot
	return hc0:Inverse() * tcf:Inverse() * uCF * hc1, kc0:Inverse() * uCF:Inverse() * lCF * kc1, hj, kj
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
	local bone = ec0.Position - sc1.Position
	-- the shoulder joint sits beside the arm, so a straight arm reaches a little less far than its bones add up to
	local reach = math.sqrt(bone.X ^ 2 + (Vector3.new(0, bone.Y, bone.Z).Magnitude + l2) ^ 2) - 0.01
	local tcf = torso.CFrame
	local s = (tcf * sc0).Position
	local gcf = grip.CFrame
	local rest = s + tcf.LookVector * 1.6 - tcf.UpVector * 0.6 + tcf.RightVector * 0.4
	local target = gcf.Position + gcf.UpVector * A.leftHold(gcf.Position, gcf.UpVector, s, rest, reach * 0.94, gripRange)
	return A.armTo(char, false, target, tcf)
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

-- STYLE SWINGS --------------------------------------------------------------
-- Moved here from FightingStyles: the swings of the reverse-grip knife, the
-- rapier, the spinning staff, the berserker axe and the two extra fist styles.
-- zone = where the swing lands (LimbData).

-- 1 hammer-fist stab: the fist comes down, the point drives into the collarbone
A.Swings.Silat1 = { lunge = 7, zone = "high",
	wind = { RS = { 150, 0, 20 }, RE = { 40, 0, 0 }, RW = { -185, 0, 0 }, LS = { 70, 0, 10 }, LE = { 40, 0, 0 }, W = { 6, -15, 0 }, RK = { -25, 0, 0 }, LK = { -25, 0, 0 } },
	hit = { RS = { 70, 0, -5 }, RE = { 15, 0, 0 }, RW = { -185, 0, 0 }, LS = { 35, 0, -10 }, LE = { 95, 0, 0 }, W = { -18, 12, 0 }, RH = { 25, 0, 0 }, RK = { -32, 0, 0 } },
	follow = { RS = { 55, 0, -10 }, RE = { 15, 0, 0 }, RW = { -185, 0, 0 }, LS = { 35, 0, -10 }, LE = { 95, 0, 0 }, W = { -22, 14, 0 }, RH = { 25, 0, 0 }, RK = { -32, 0, 0 } } }
-- 2 hooking slash: the blade rakes across the body from right to left
A.Swings.Silat2 = { lunge = 6, zone = "mid",
	wind = { RS = { 80, 0, 75 }, RE = { 55, 0, 0 }, RW = { -185, 0, 0 }, LS = { 55, 0, 15 }, LE = { 75, 0, 0 }, W = { -6, -30, 0 }, RK = { -28, 0, 0 } },
	hit = { RS = { 85, 0, -45 }, RE = { 25, 0, 0 }, RW = { -185, 0, 0 }, LS = { 40, 0, -15 }, LE = { 90, 0, 0 }, W = { -10, 32, 0 } },
	follow = { RS = { 80, 0, -70 }, RE = { 30, 0, 0 }, RW = { -185, 0, 0 }, LS = { 40, 0, -15 }, LE = { 90, 0, 0 }, W = { -12, 40, 0 } } }
-- 3 the return: a backhand rip along the same line
A.Swings.Silat3 = { lunge = 6, zone = "mid",
	wind = { RS = { 85, 0, -65 }, RE = { 35, 0, 0 }, RW = { -185, 0, 0 }, LS = { 50, 0, 10 }, LE = { 80, 0, 0 }, W = { -8, 38, 0 } },
	hit = { RS = { 80, 0, 60 }, RE = { 20, 0, 0 }, RW = { -185, 0, 0 }, LS = { 45, 0, -10 }, LE = { 85, 0, 0 }, W = { -10, -30, 0 }, LH = { 20, 0, 0 }, LK = { -25, 0, 0 } },
	follow = { RS = { 75, 0, 80 }, RE = { 25, 0, 0 }, RW = { -185, 0, 0 }, LS = { 45, 0, -10 }, LE = { 85, 0, 0 }, W = { -10, -38, 0 }, LH = { 20, 0, 0 }, LK = { -25, 0, 0 } } }
-- 4 elbow strike, the reversed blade trailing behind it
A.Swings.Silat4 = { lunge = 8, zone = "head",
	wind = { RS = { 60, 0, 60 }, RE = { 140, 0, 0 }, RW = { -185, 0, 0 }, LS = { 60, 0, 10 }, LE = { 70, 0, 0 }, W = { -4, -35, 0 }, RK = { -30, 0, 0 } },
	hit = { RS = { 95, 0, -35 }, RE = { 145, 0, 0 }, RW = { -185, 0, 0 }, LS = { 30, 0, -20 }, LE = { 100, 0, 0 }, W = { -12, 38, 0 }, RH = { 22, 0, 0 } },
	follow = { RS = { 95, 0, -50 }, RE = { 145, 0, 0 }, RW = { -185, 0, 0 }, LS = { 30, 0, -20 }, LE = { 100, 0, 0 }, W = { -14, 45, 0 }, RH = { 22, 0, 0 } } }
-- 5 FINISHER: chambered side kick (tendangan samping) to the ribs
A.Swings.SilatKick = { lunge = 4, finisher = true, zone = "mid",
	wind = { R = { 0, 60, 0 }, RH = { 78, 0, 24 }, RK = { -120, 0, 0 }, LK = { -20, 0, 0 }, W = { 6, -20, 6 }, RS = { 40, 0, 20 }, RE = { 100, 0, 0 }, RW = { -185, 0, 0 }, LS = { 60, 0, 10 }, LE = { 80, 0, 0 } },
	hit = { R = { 0, 75, 8 }, RH = { 90, 0, 62 }, RK = { -5, 0, 0 }, LK = { -12, 0, 0 }, W = { 8, -25, 14 }, RS = { 30, 0, 30 }, RE = { 95, 0, 0 }, RW = { -185, 0, 0 }, LS = { 54, 0, 56 }, LE = { 82, 0, 0 } },
	follow = { R = { 0, 74, 8 }, RH = { 90, 0, 62 }, RK = { -5, 0, 0 }, LK = { -12, 0, 0 }, W = { 8, -25, 14 }, RS = { 30, 0, 30 }, RE = { 95, 0, 0 }, RW = { -185, 0, 0 }, LS = { 54, 0, 56 }, LE = { 82, 0, 0 } } }
-- HEAVY: the left hand traps the arm, then a dropping two-step stab
A.Swings.SilatHeavy = { lunge = 16, zone = "high",
	wind = { RS = { 165, 0, 10 }, RE = { 50, 0, 0 }, RW = { -185, 0, 0 }, LS = { 90, 0, 5 }, LE = { 5, 0, 0 }, W = { 12, -25, 0 }, RK = { -15, 0, 0 } },
	hit = { RS = { 55, 0, 0 }, RE = { 10, 0, 0 }, RW = { -185, 0, 0 }, LS = { 30, 0, -10 }, LE = { 110, 0, 0 }, W = { -28, 18, 0 }, R = { -10, 0, 0 }, RH = { 45, 0, 0 }, RK = { -50, 0, 0 }, LH = { -25, 0, 0 }, LK = { -30, 0, 0 } },
	follow = { RS = { 40, 0, 0 }, RE = { 10, 0, 0 }, RW = { -185, 0, 0 }, LS = { 25, 0, -10 }, LE = { 115, 0, 0 }, W = { -32, 20, 0 }, R = { -10, 0, 0 }, RH = { 45, 0, 0 }, RK = { -50, 0, 0 }, LH = { -25, 0, 0 }, LK = { -30, 0, 0 } } }
		

-- 1 estocada: a straight thrust off the extended arm
A.Swings.Destreza1 = { lunge = 11, zone = "high",
	wind = { RS = { 80, 0, 10 }, RE = { 35, 0, 0 }, RW = { -110, 0, 0 }, LS = { -15, 0, -25 }, LE = { 70, 0, 0 }, W = { 6, 20, 0 }, R = { 0, -25, 0 } },
	hit = { RS = { 92, 0, 0 }, RE = { 0, 0, 0 }, RW = { -90, 0, 0 }, LS = { -30, 0, -30 }, LE = { 40, 0, 0 }, W = { -8, 25, 0 }, R = { 0, -30, 0 }, RH = { 30, 0, 0 }, RK = { -25, 0, 0 }, LH = { -15, 0, 0 } },
	follow = { RS = { 94, 0, 0 }, RE = { 0, 0, 0 }, RW = { -92, 0, 0 }, LS = { -32, 0, -30 }, LE = { 40, 0, 0 }, W = { -10, 26, 0 }, R = { 0, -30, 0 }, RH = { 30, 0, 0 }, RK = { -25, 0, 0 }, LH = { -15, 0, 0 } } }
-- 2 tajo: a short cut from the wrist, down and across
A.Swings.Destreza2 = { lunge = 7, zone = "high",
	wind = { RS = { 115, 0, 20 }, RE = { 10, 0, 0 }, RW = { -40, 0, 0 }, LS = { -10, 0, -25 }, LE = { 70, 0, 0 }, W = { 6, 10, 0 }, R = { 0, -20, 0 } },
	hit = { RS = { 80, 0, -20 }, RE = { 0, 0, 0 }, RW = { -95, 0, 0 }, LS = { -15, 0, -25 }, LE = { 70, 0, 0 }, W = { -4, 25, 0 }, R = { 0, -25, 0 }, RH = { 15, 0, 0 } },
	follow = { RS = { 75, 0, -30 }, RE = { 0, 0, 0 }, RW = { -100, 0, 0 }, LS = { -15, 0, -25 }, LE = { 70, 0, 0 }, W = { -6, 30, 0 }, R = { 0, -25, 0 }, RH = { 15, 0, 0 } } }
-- 3 revés: the rising back cut, stepping round on the circle
A.Swings.Destreza3 = { lunge = 7, zone = "mid",
	wind = { RS = { 70, 0, -45 }, RE = { 15, 0, 0 }, RW = { -110, 0, 0 }, LS = { -10, 0, -25 }, LE = { 70, 0, 0 }, W = { 0, 35, 0 }, R = { 0, -10, 0 }, LK = { -15, 0, 0 } },
	hit = { RS = { 100, 0, 35 }, RE = { 0, 0, 0 }, RW = { -70, 0, 0 }, LS = { -15, 0, -25 }, LE = { 70, 0, 0 }, W = { 0, -10, 0 }, R = { 0, -40, 0 } },
	follow = { RS = { 110, 0, 45 }, RE = { 5, 0, 0 }, RW = { -65, 0, 0 }, LS = { -15, 0, -25 }, LE = { 70, 0, 0 }, W = { 2, -16, 0 }, R = { 0, -42, 0 } } }
-- HEAVY: estocada de puño, the deep lunge with the back leg straight
A.Swings.DestrezaHeavy = { lunge = 24, zone = "mid",
	wind = { RS = { 70, 0, 15 }, RE = { 70, 0, 0 }, RW = { -130, 0, 0 }, LS = { 20, 0, -30 }, LE = { 60, 0, 0 }, W = { 10, 25, 0 }, R = { 0, -20, 0 }, RK = { -20, 0, 0 }, LK = { -20, 0, 0 } },
	hit = { RS = { 95, 0, 0 }, RE = { 0, 0, 0 }, RW = { -95, 0, 0 }, LS = { -40, 0, -35 }, LE = { 5, 0, 0 }, W = { -22, 25, 0 }, R = { -12, -30, 0 }, RH = { 55, 0, 0 }, RK = { -60, 0, 0 }, LH = { -40, 0, 0 } },
	follow = { RS = { 96, 0, 0 }, RE = { 0, 0, 0 }, RW = { -96, 0, 0 }, LS = { -42, 0, -35 }, LE = { 5, 0, 0 }, W = { -25, 26, 0 }, R = { -12, -30, 0 }, RH = { 55, 0, 0 }, RK = { -60, 0, 0 }, LH = { -40, 0, 0 } } }
		

-- 1 lan-na-zha: the point circles the opponent's weapon, then thrusts
A.Swings.Staff1 = { lunge = 10, zone = "mid",
	wind = { RS = { 10, 10, -25 }, RE = { 60, 0, 0 }, RW = { -30, 45, 0 }, W = { 0, -5, 0 }, R = { 0, -30, 0 }, LH = { 22, 0, 0 }, LK = { -30, 0, 0 }, RK = { -25, 0, 0 } },
	hit = { RS = { 50, 15, -20 }, RE = { 0, 0, 0 }, RW = { -50, 10, 0 }, W = { -12, 18, 0 }, R = { 0, -30, 0 }, LH = { 35, 0, 0 }, LK = { -30, 0, 0 }, RH = { -15, 0, 0 } },
	follow = { RS = { 55, 15, -20 }, RE = { 0, 0, 0 }, RW = { -55, 10, 0 }, W = { -14, 20, 0 }, R = { 0, -30, 0 }, LH = { 35, 0, 0 }, LK = { -30, 0, 0 }, RH = { -15, 0, 0 } } }
-- 2 the butt end swings up from below into the jaw
A.Swings.Staff2 = { lunge = 8, zone = "head",
	wind = { RS = { -25, 0, 10 }, RE = { 80, 0, 0 }, RW = { 40, 0, 0 }, W = { -6, -40, 0 }, R = { 0, -10, 0 }, LK = { -30, 0, 0 }, RK = { -30, 0, 0 } },
	hit = { RS = { 40, 0, -40 }, RE = { 70, 0, 0 }, RW = { 70, 0, 0 }, W = { 4, 35, 0 }, R = { 0, 10, 0 }, RH = { 20, 0, 0 }, RK = { -20, 0, 0 } },
	follow = { RS = { 50, 0, -50 }, RE = { 65, 0, 0 }, RW = { 75, 0, 0 }, W = { 6, 42, 0 }, R = { 0, 12, 0 }, RH = { 20, 0, 0 }, RK = { -20, 0, 0 } } }
-- 3 pi: the shaft whips overhead and smashes down
A.Swings.Staff3 = { lunge = 9, zone = "high",
	wind = { RS = { 160, 0, 15 }, RE = { 30, 0, 0 }, RW = { 10, 0, 0 }, W = { 12, -10, 0 }, R = { 0, -15, 0 }, LK = { -10, 0, 0 } },
	hit = { RS = { 75, 0, -5 }, RE = { 5, 0, 0 }, RW = { -65, 0, 0 }, W = { -22, 10, 0 }, R = { -6, -25, 0 }, LH = { 35, 0, 0 }, LK = { -40, 0, 0 }, RK = { -30, 0, 0 } },
	follow = { RS = { 65, 0, -5 }, RE = { 5, 0, 0 }, RW = { -70, 0, 0 }, W = { -26, 12, 0 }, R = { -6, -25, 0 }, LH = { 35, 0, 0 }, LK = { -40, 0, 0 }, RK = { -30, 0, 0 } } }
-- 4 FINISHER: sao, a low spinning sweep through the legs
A.Swings.StaffSweep = { lunge = 5, finisher = true, zone = "low",
	wind = { RS = { 30, 0, 80 }, RE = { 20, 0, 0 }, RW = { -70, 0, 0 }, W = { -10, -45, 0 }, R = { 0, 110, 0 }, RH = { 30, 0, 0 }, LH = { 30, 0, 0 }, RK = { -50, 0, 0 }, LK = { -55, 0, 0 } },
	hit = { RS = { 40, 0, -50 }, RE = { 0, 0, 0 }, RW = { -95, 0, 0 }, W = { -18, 40, 0 }, R = { -4, -40, 0 }, RH = { 40, 0, 0 }, LH = { 20, 0, 0 }, RK = { -65, 0, 0 }, LK = { -45, 0, 0 } },
	follow = { RS = { 35, 0, -70 }, RE = { 0, 0, 0 }, RW = { -95, 0, 0 }, W = { -18, 50, 0 }, R = { -4, -60, 0 }, RH = { 40, 0, 0 }, LH = { 20, 0, 0 }, RK = { -65, 0, 0 }, LK = { -45, 0, 0 } } }
-- HEAVY: a leaping overhead slam, both feet leaving the ground
A.Swings.StaffHeavy = { lunge = 18, zone = "high",
	wind = { RS = { 170, 0, 5 }, RE = { 20, 0, 0 }, RW = { 25, 0, 0 }, W = { 18, 0, 0 }, R = { 6, -10, 0 }, RH = { 50, 0, 0 }, RK = { -90, 0, 0 }, LH = { 20, 0, 0 }, LK = { -60, 0, 0 } },
	hit = { RS = { 70, 0, 0 }, RE = { 0, 0, 0 }, RW = { -75, 0, 0 }, W = { -30, 5, 0 }, R = { -10, -20, 0 }, RH = { 55, 0, 0 }, RK = { -70, 0, 0 }, LH = { -20, 0, 0 }, LK = { -30, 0, 0 } },
	follow = { RS = { 62, 0, 0 }, RE = { 0, 0, 0 }, RW = { -80, 0, 0 }, W = { -34, 5, 0 }, R = { -10, -20, 0 }, RH = { 55, 0, 0 }, RK = { -70, 0, 0 }, LH = { -20, 0, 0 }, LK = { -30, 0, 0 } } }
		

-- 1 a rising diagonal from the low left
A.Swings.Berserk1 = { lunge = 9, zone = "mid",
	wind = { RS = { -20, 0, -30 }, RE = { 40, 0, 0 }, RW = { -60, 0, 0 }, W = { -20, 40, 0 }, R = { 0, 15, 0 }, RK = { -40, 0, 0 }, LK = { -35, 0, 0 } },
	hit = { RS = { 120, 0, 40 }, RE = { 10, 0, 0 }, RW = { -30, 0, 0 }, W = { 5, -35, 0 }, R = { 0, -15, 0 }, RH = { 15, 0, 0 } },
	follow = { RS = { 145, 0, 50 }, RE = { 15, 0, 0 }, RW = { -20, 0, 0 }, W = { 10, -45, 0 }, R = { 0, -20, 0 }, RH = { 15, 0, 0 } } }
-- 2 the whole body spins and the axe follows, flat
A.Swings.Berserk2 = { lunge = 7, zone = "mid",
	wind = { RS = { 85, 0, 95 }, RE = { 30, 0, 0 }, RW = { -70, 0, 0 }, W = { -10, -50, 0 }, R = { 0, -70, 0 }, RK = { -30, 0, 0 }, LK = { -30, 0, 0 } },
	hit = { RS = { 85, 0, -40 }, RE = { 0, 0, 0 }, RW = { -85, 0, 0 }, W = { -10, 45, 0 }, R = { 0, 40, 0 }, RK = { -25, 0, 0 }, LK = { -25, 0, 0 } },
	follow = { RS = { 80, 0, -65 }, RE = { 0, 0, 0 }, RW = { -85, 0, 0 }, W = { -12, 55, 0 }, R = { 0, 55, 0 }, RK = { -25, 0, 0 }, LK = { -25, 0, 0 } } }
-- 3 an overhead chop with a roar, bending at the hips
A.Swings.Berserk3 = { lunge = 8, zone = "high",
	wind = { RS = { 175, 0, 10 }, RE = { 50, 0, 0 }, RW = { 20, 0, 0 }, W = { 18, -5, 0 }, N = { -15, 0, 0 } },
	hit = { RS = { 70, 0, -10 }, RE = { 0, 0, 0 }, RW = { -55, 0, 0 }, W = { -35, 8, 0 }, RH = { 35, 0, 0 }, RK = { -35, 0, 0 }, LH = { -15, 0, 0 }, N = { 10, 0, 0 } },
	follow = { RS = { 55, 0, -10 }, RE = { 0, 0, 0 }, RW = { -60, 0, 0 }, W = { -40, 10, 0 }, RH = { 35, 0, 0 }, RK = { -35, 0, 0 }, LH = { -15, 0, 0 }, N = { 12, 0, 0 } } }
-- 4 FINISHER: shoulder charge, the haft held across the body like a bar
A.Swings.BerserkCharge = { lunge = 22, finisher = true, zone = "mid",
	wind = { RS = { 20, 0, -45 }, RE = { 100, 0, 0 }, RW = { -20, -40, 0 }, W = { -10, -45, 0 }, R = { 0, -20, 0 }, RK = { -40, 0, 0 }, LK = { -40, 0, 0 } },
	hit = { RS = { 35, 0, -50 }, RE = { 95, 0, 0 }, RW = { -20, -40, 0 }, W = { -30, -55, 0 }, R = { -12, 10, 0 }, RH = { 45, 0, 0 }, RK = { -40, 0, 0 }, LH = { -25, 0, 0 } },
	follow = { RS = { 35, 0, -50 }, RE = { 95, 0, 0 }, RW = { -20, -40, 0 }, W = { -32, -58, 0 }, R = { -12, 10, 0 }, RH = { 45, 0, 0 }, RK = { -40, 0, 0 }, LH = { -25, 0, 0 } } }
-- HEAVY: a wind-up that coils all the way round, then a full turning cleave
A.Swings.BerserkHeavy = { lunge = 14, zone = "high",
	wind = { RS = { 120, 0, 110 }, RE = { 40, 0, 0 }, RW = { -20, 0, 0 }, W = { 10, -60, 0 }, R = { 0, -110, 0 }, RK = { -30, 0, 0 }, LK = { -20, 0, 0 } },
	hit = { RS = { 60, 0, -50 }, RE = { 0, 0, 0 }, RW = { -70, 0, 0 }, W = { -25, 50, 0 }, R = { -6, 60, 0 }, RH = { 35, 0, 0 }, RK = { -40, 0, 0 }, LH = { -20, 0, 0 } },
	follow = { RS = { 45, 0, -70 }, RE = { 0, 0, 0 }, RW = { -75, 0, 0 }, W = { -28, 60, 0 }, R = { -6, 75, 0 }, RH = { 35, 0, 0 }, RK = { -40, 0, 0 }, LH = { -20, 0, 0 } } }
		

-- 1 right haymaker, swung wide from the shoulder
A.Swings.Brawl1 = { lunge = 7, zone = "head",
	wind = { RS = { 70, 0, 85 }, RE = { 70, 0, 0 }, LS = { 40, 0, -8 }, LE = { 90, 0, 0 }, W = { -4, -38, 0 }, RK = { -20, 0, 0 } },
	hit = { RS = { 85, 0, -25 }, RE = { 55, 0, 0 }, LS = { 30, 0, -10 }, LE = { 90, 0, 0 }, W = { -12, 35, 0 }, RH = { 20, 0, 0 } },
	follow = { RS = { 80, 0, -50 }, RE = { 50, 0, 0 }, LS = { 30, 0, -10 }, LE = { 90, 0, 0 }, W = { -14, 45, 0 }, RH = { 20, 0, 0 } } }
-- 2 left hook dug into the gut
A.Swings.Brawl2 = { lunge = 6, zone = "mid",
	wind = { RS = { 35, 0, 10 }, RE = { 90, 0, 0 }, LS = { 30, 0, -55 }, LE = { 95, 0, 0 }, W = { -10, 32, 0 }, LK = { -25, 0, 0 }, RK = { -25, 0, 0 } },
	hit = { RS = { 40, 0, 10 }, RE = { 95, 0, 0 }, LS = { 60, 0, 25 }, LE = { 95, 0, 0 }, W = { -18, -30, 0 }, LK = { -28, 0, 0 }, RK = { -28, 0, 0 } },
	follow = { RS = { 40, 0, 10 }, RE = { 95, 0, 0 }, LS = { 62, 0, 35 }, LE = { 95, 0, 0 }, W = { -20, -38, 0 }, LK = { -28, 0, 0 }, RK = { -28, 0, 0 } } }
-- 3 grab the collar with both hands and drive the forehead in
A.Swings.Brawl3 = { lunge = 8, zone = "head",
	wind = { RS = { 75, 0, -10 }, RE = { 60, 0, 0 }, LS = { 75, 0, 10 }, LE = { 60, 0, 0 }, W = { 14, 0, 0 }, N = { -25, 0, 0 } },
	hit = { RS = { 70, 0, -15 }, RE = { 85, 0, 0 }, LS = { 70, 0, 15 }, LE = { 85, 0, 0 }, W = { -28, 0, 0 }, N = { 25, 0, 0 }, RH = { 20, 0, 0 }, RK = { -20, 0, 0 } },
	follow = { RS = { 68, 0, -15 }, RE = { 88, 0, 0 }, LS = { 68, 0, 15 }, LE = { 88, 0, 0 }, W = { -30, 0, 0 }, N = { 28, 0, 0 }, RH = { 20, 0, 0 }, RK = { -20, 0, 0 } } }
-- 4 FINISHER: a looping overhand right, all the weight behind it
A.Swings.BrawlOverhand = { lunge = 14, finisher = true, zone = "head",
	wind = { RS = { 150, 0, 60 }, RE = { 80, 0, 0 }, LS = { 50, 0, -10 }, LE = { 80, 0, 0 }, W = { 12, -35, 0 }, R = { 0, 10, 0 }, RK = { -15, 0, 0 } },
	hit = { RS = { 80, 0, -20 }, RE = { 20, 0, 0 }, LS = { 20, 0, -20 }, LE = { 60, 0, 0 }, W = { -25, 35, 0 }, R = { -8, -10, 0 }, RH = { 35, 0, 0 }, RK = { -35, 0, 0 }, LH = { -15, 0, 0 } },
	follow = { RS = { 65, 0, -35 }, RE = { 20, 0, 0 }, LS = { 20, 0, -20 }, LE = { 60, 0, 0 }, W = { -30, 42, 0 }, R = { -8, -10, 0 }, RH = { 35, 0, 0 }, RK = { -35, 0, 0 }, LH = { -15, 0, 0 } } }
-- HEAVY: the bull rush, head down, arms wrapping the waist
A.Swings.BrawlTackle = { lunge = 24, zone = "mid",
	wind = { RS = { 20, 0, 30 }, RE = { 60, 0, 0 }, LS = { 20, 0, -30 }, LE = { 60, 0, 0 }, W = { -15, 0, 0 }, R = { 0, 0, 0 }, RK = { -50, 0, 0 }, LK = { -50, 0, 0 }, RH = { 35, 0, 0 }, LH = { 35, 0, 0 } },
	hit = { RS = { 80, 0, -40 }, RE = { 70, 0, 0 }, LS = { 80, 0, 40 }, LE = { 70, 0, 0 }, W = { -40, 0, 0 }, R = { -18, 0, 0 }, RH = { 50, 0, 0 }, RK = { -40, 0, 0 }, LH = { -30, 0, 0 }, N = { -20, 0, 0 } },
	follow = { RS = { 82, 0, -45 }, RE = { 75, 0, 0 }, LS = { 82, 0, 45 }, LE = { 75, 0, 0 }, W = { -42, 0, 0 }, R = { -18, 0, 0 }, RH = { 50, 0, 0 }, RK = { -40, 0, 0 }, LH = { -30, 0, 0 }, N = { -20, 0, 0 } } }
		

-- 1 lead horizontal elbow
A.Swings.Muay1 = { lunge = 6, zone = "head",
	wind = { RS = { 60, 0, -5 }, RE = { 100, 0, 0 }, LS = { 90, 0, -60 }, LE = { 145, 0, 0 }, W = { 0, 30, 0 } },
	hit = { RS = { 60, 0, -5 }, RE = { 100, 0, 0 }, LS = { 95, 0, 35 }, LE = { 150, 0, 0 }, W = { -6, -30, 0 }, LH = { 15, 0, 0 } },
	follow = { RS = { 60, 0, -5 }, RE = { 100, 0, 0 }, LS = { 95, 0, 45 }, LE = { 150, 0, 0 }, W = { -8, -38, 0 }, LH = { 15, 0, 0 } } }
-- 2 hands clinch the neck, the rear knee drives up
A.Swings.Muay2 = { lunge = 6, zone = "mid",
	wind = { RS = { 100, 0, -10 }, RE = { 70, 0, 0 }, LS = { 100, 0, 10 }, LE = { 70, 0, 0 }, W = { 10, 0, 0 }, RH = { -25, 0, 0 }, RK = { -40, 0, 0 } },
	hit = { RS = { 90, 0, -15 }, RE = { 95, 0, 0 }, LS = { 90, 0, 15 }, LE = { 95, 0, 0 }, W = { 14, 0, 0 }, R = { 8, 0, 0 }, RH = { 105, 0, 0 }, RK = { -130, 0, 0 }, LK = { -5, 0, 0 } },
	follow = { RS = { 88, 0, -15 }, RE = { 98, 0, 0 }, LS = { 88, 0, 15 }, LE = { 98, 0, 0 }, W = { 15, 0, 0 }, R = { 8, 0, 0 }, RH = { 100, 0, 0 }, RK = { -130, 0, 0 }, LK = { -5, 0, 0 } } }
-- 3 rear low kick: the shin turns over into the thigh
A.Swings.Muay3 = { lunge = 4, zone = "low",
	wind = { RS = { -20, 0, 20 }, RE = { 30, 0, 0 }, LS = { 75, 0, 5 }, LE = { 85, 0, 0 }, W = { 0, 25, 0 }, R = { 0, -20, 0 }, RH = { -20, 0, 10 }, RK = { -46, 0, 0 } },
	hit = { RS = { -40, 0, 35 }, RE = { 20, 0, 0 }, LS = { 56, 0, 62 }, LE = { 80, 0, 0 }, W = { 8, -15, 0 }, R = { 0, 70, 6 }, RH = { 40, 0, 60 }, RK = { -5, 0, 0 }, LK = { -10, 0, 0 } },
	follow = { RS = { -45, 0, 40 }, RE = { 20, 0, 0 }, LS = { 56, 0, 62 }, LE = { 80, 0, 0 }, W = { 8, -18, 0 }, R = { 0, 85, 6 }, RH = { 35, 0, 55 }, RK = { -10, 0, 0 }, LK = { -10, 0, 0 } },
	-- the knee comes back before the foot goes down
	back = { RS = { 10, 0, 20 }, RE = { 60, 0, 0 }, LS = { 76, 0, 20 }, LE = { 104, 0, 0 }, W = { 4, -6, 0 }, R = { 0, 40, 3 }, RH = { 56, 0, 28 }, RK = { -84, 0, 0 }, LK = { -14, 0, 0 } } }
-- 4 spinning back elbow
A.Swings.Muay4 = { lunge = 8, zone = "head",
	wind = { RS = { 90, 0, -60 }, RE = { 140, 0, 0 }, LS = { 70, 0, 5 }, LE = { 80, 0, 0 }, W = { 0, -30, 0 }, R = { 0, 120, 0 } },
	hit = { RS = { 95, 0, 50 }, RE = { 150, 0, 0 }, LS = { 60, 0, 10 }, LE = { 90, 0, 0 }, W = { -6, -20, 0 }, R = { 0, -20, 0 }, RH = { 15, 0, 0 } },
	follow = { RS = { 95, 0, 65 }, RE = { 150, 0, 0 }, LS = { 60, 0, 10 }, LE = { 90, 0, 0 }, W = { -8, -26, 0 }, R = { 0, -30, 0 }, RH = { 15, 0, 0 } } }
-- 5 FINISHER: teep, the push kick to the belly
A.Swings.MuayTeep = { lunge = 3, finisher = true, zone = "mid",
	wind = { RS = { 60, 0, -5 }, RE = { 100, 0, 0 }, LS = { 70, 0, 5 }, LE = { 80, 0, 0 }, W = { 10, 0, 0 }, RH = { 85, 0, 0 }, RK = { -120, 0, 0 }, LK = { -15, 0, 0 } },
	hit = { RS = { 20, 0, 20 }, RE = { 60, 0, 0 }, LS = { 75, 0, 5 }, LE = { 80, 0, 0 }, W = { 22, 0, 0 }, R = { 10, 0, 0 }, RH = { 92, 0, 0 }, RK = { -4, 0, 0 }, LK = { -10, 0, 0 } },
	follow = { RS = { 20, 0, 20 }, RE = { 60, 0, 0 }, LS = { 75, 0, 5 }, LE = { 80, 0, 0 }, W = { 20, 0, 0 }, R = { 9, 0, 0 }, RH = { 85, 0, 0 }, RK = { -15, 0, 0 }, LK = { -10, 0, 0 } } }
-- HEAVY: khao loi, the flying knee
A.Swings.MuayFlyingKnee = { lunge = 20, zone = "head",
	wind = { RS = { 30, 0, 20 }, RE = { 60, 0, 0 }, LS = { 30, 0, -20 }, LE = { 60, 0, 0 }, W = { -10, 0, 0 }, RH = { 20, 0, 0 }, LH = { 20, 0, 0 }, RK = { -50, 0, 0 }, LK = { -50, 0, 0 } },
	hit = { RS = { 150, 0, -10 }, RE = { 60, 0, 0 }, LS = { 150, 0, 10 }, LE = { 60, 0, 0 }, W = { 18, 0, 0 }, R = { 6, 0, 0 }, RH = { 115, 0, 0 }, RK = { -140, 0, 0 }, LH = { -20, 0, 0 }, LK = { -40, 0, 0 } },
	follow = { RS = { 140, 0, -10 }, RE = { 70, 0, 0 }, LS = { 140, 0, 10 }, LE = { 70, 0, 0 }, W = { 16, 0, 0 }, R = { 5, 0, 0 }, RH = { 105, 0, 0 }, RK = { -135, 0, 0 }, LH = { -20, 0, 0 }, LK = { -40, 0, 0 } } }
		


return A

-- One weapon, one way of fighting: the first three (numbers: WEAPON-STYLES-first-three-v1, revision 3), choreographed with choreo.luau
-- and played against someone with a sword. ARGS: weapon, scene ("chain" | "heavy" | "crit" | "fail" | "spam" | "poses"), the other's weapon.
-- Nothing here is read by the game.
--!nocheck
local WHAT, SCENE, OTHER = ARGS[1], ARGS[2], ARGS[3] or "Sword"
local KIN, CLIPS, SETS, FEEL = require({ __mod = "Kinematics" }), require({ __mod = "Clips" }), require({ __mod = "Movesets" }), require({ __mod = "AnimConfig" }).Feel
local V3 = Vector3.new
local W = {}

------------------------------------------------------------------- GREATSWORD
do
	local OVER = { h = { 0.0, 2.05, -0.7 }, d = { 0.02, 1, 0.12 }, W = { 13, 10, 0 }, R = { 4, 0, 0 }, s = 0.06, e = { 0.75, 0.25, -0.3 }, le = { 0.75, 0.25, -0.3 } }
	local DOWN = { h = { 0.08, 0.58, -1.68 }, d = { 0, 0.02, -1 }, W = { -8, 4, 0 }, R = { -7, 0, 0 }, s = 0.42, e = { 0.4, -0.7, -0.3 }, le = { 0.4, -0.7, -0.3 } }
	local SPENT = { h = { 0.06, 0.12, -1.6 }, d = { 0, -0.36, -1 }, W = { -10, 5, 0 }, R = { -8, 0, 0 }, s = 0.52 }
	W.Greatsword = {
		gap = 6.4, near = 4.1, feet = { R = { 0.8, 0.35 }, L = { -0.75, -0.35 } },
		guard = { h = { 0.62, 1.0, -1.15 }, d = { 0.42, 0.84, 0.42 }, W = { 0, -14, 0 }, R = { 0, -6, 0 }, s = 0.12, e = { 0.6, -0.6, 0 }, le = { 0.3, -0.7, -0.4 } },
		chain = {
			{ id = "1 Sweep", travel = 18, hold = 12, active = 5, rec = 28, rest = 6, go = 2.4,
				pause = { h = { 1.5, 0.72, 0.42 }, d = { 0.9, 0.12, 0.5 }, W = { 6, -48, 0 }, R = { 2, -30, 0 }, s = 0.42, e = { 0.55, -0.5, 0.4 }, le = { 0.2, -0.6, -0.6 } },
				hit = { h = { 0.25, 0.5, -1.75 }, d = { 0.08, 0.02, -1 }, W = { -4, 6, 0 }, R = { -2, 2, 0 }, s = 0.5 },
				follow = { h = { -0.7, 0.75, -1.8 }, d = { -0.8, 0.5, -0.4 }, W = { -3, 20, 0 }, R = { -2, 12, 0 }, s = 0.5 },
				out = { h = { -0.7, 1.0, -1.7 }, d = { -0.5, 0.85, -0.15 }, W = { -2, 24, 0 }, R = { 0, 14, 0 }, s = 0.34 },
				feet = { { "R", 2, 13, 0.95, 0.75 }, { "L", 28, 33, -0.75, -1.15, 0.22 }, { "R", 40, 51, 0.85, 0.75 } } },
			{ id = "2 Return", travel = 11, hold = 30, active = 6, rec = 12, link = true, path = { { 0, 0, 0, 0 }, { 10, 0, -0.7, 4 }, { 40, 0, -0.7, 4 }, { 46, 0, 0, 0 } },
				pause = { h = { -1.35, 1.0, -0.95 }, d = { -0.95, 0.28, 0.12 }, W = { 4, 50, 0 }, R = { 2, 30, 0 }, s = 0.52, e = { 0.3, -0.5, -0.7 }, le = { 0.6, -0.4, 0.4 } },
				hit = { h = { 0.1, 0.5, -1.72 }, d = { -0.05, 0, -1 }, W = { -5, -4, 0 }, R = { -2, 0, 0 }, s = 0.5 },
				follow = { h = { 1.3, 0.48, -1.38 }, d = { 0.96, -0.12, -0.12 }, W = { -4, -34, 0 }, R = { -2, -20, 0 }, s = 0.48 },
				feet = { { "R", 1, 9, 0.85, 0.75 }, { "L", 4, 11, -0.75, -0.2 }, { "R", 39, 44, 0.8, -1.15, 0.22 }, { "L", 48, 57, -0.8, 0.4 } } },
			{ id = "3 Fall", travel = 13, hold = 7, active = 7, rec = 44, rest = 24, go = 1.5, stop = 6, react = "knockdown",
				pause = OVER, hit = DOWN, follow = SPENT,
				feet = { { "R", 18.5, 23.5, 0.7, -1.35, 0.3 }, { "R", 52, 66, 0.8, 0.35, 0.12 }, { "L", 60, 72, -0.75, -0.35, 0.12 } } },
		},
		heavy = { { id = "Heavy Pendulum", travel = 18, hold = 14, active = 8, rec = 38, rest = 10, go = 2.4, at = 0.55, stop = 6, react = "knockdown", path = { { 1, 0, 0, 0 }, { 14, 1.0, 0, 0 }, { 31, 1.0, 0, 0 }, { 40, 0.2, 2.4, 0 } },
			pause = { h = { 1.1, 2.3, -0.05 }, d = { 0.5, -0.8, 0.33 }, W = { 6, -30, 14 }, R = { 3, -18, 4 }, s = 0.3, e = { 0.85, 0.45, -0.1 }, le = { 0.85, 0.6, -0.5 } },
			mid = { { 1.6, { h = { 1.5, 1.0, -0.2 }, d = { 0.85, -0.25, 0.45 }, e = { 0.7, 0, 0 } } } },
			hit = { h = { 0.3, 0.5, -1.72 }, d = { 0.12, 0, -1 }, W = { -5, 12, 0 }, R = { -3, 4, 0 }, s = 0.5, e = { 0.4, -0.7, -0.3 }, le = { 0.4, -0.7, -0.3 } },
			follow = { h = { -0.95, 0.1, -1.6 }, d = { -0.75, -0.5, -0.45 }, W = { -9, 20, 0 }, R = { -4, 12, 0 }, s = 0.6 },
			after = { { 21, { h = { -0.3, 0.8, -1.7 }, d = { -0.35, 0.6, -0.7 }, W = { -4, 10, 0 }, R = { 0, 4, 0 }, s = 0.4 } } },
			feet = { { "R", 2, 14, 0.9, 0.95 }, { "L", 30, 36, -0.75, -1.4, 0.26 }, { "R", 44, 54, 0.8, 0.35 }, { "L", 56, 69, -0.75, -0.35 } } } },
		crit = { { id = "Critical Mowing circle", travel = 20, hold = 20, active = 14, rec = 7, rest = 0, at = 0.16, stop = 4, path = { { 2, 0, 0, 0 }, { 17, 1.9, 0, 0 }, { 39, 1.9, 0, 0 }, { 55, 0.1, 2.2, 360 } },
			pause = { h = { 1.42, -0.1, 0.85 }, d = { 0.95, 0.12, 0.25 }, W = { -14, -60, -4 }, R = { -4, -78, 0 }, s = 0.98, e = { 0.55, -0.5, 0.4 }, le = { 0.2, -0.7, -0.6 } },
			hit = { h = { 1.0, 0.45, -1.35 }, d = { 0.8, 0.02, -0.65 }, W = { -1, -4, 0 }, R = { -2, -6, 0 }, s = 0.5 },
			follow = { h = { 0.5, 0.9, -1.5 }, d = { 0.35, 0.45, -0.85 }, W = { -2, 4, 0 }, R = { 0, 0, 0 }, s = 0.4 },
			out = { h = { 0.2, 1.8, -0.95 }, d = { 0.08, 0.98, -0.2 }, W = { 8, 2, 0 }, R = { 3, 0, 0 }, s = 0.15 },
			feet = { { "R", 2, 10, 0.85, 1.4, 0.18 }, { "L", 8, 17, -0.86, -0.56, 0.18 }, { "R", 41, 48, 1.2, -0.1, 0.16 }, { "L", 42, 51, -1.2, 0.1, 0.16 }, { "R", 49, 56, 0.85, 0.15, 0.16 }, { "L", 52, 59, -0.8, 0.05, 0.14 } } },
			{ id = "Critical Fall", travel = 6, hold = 10, active = 6, rec = 46, rest = 12, go = 0.8, stop = 8, react = "knockdown",
				pause = OVER, hit = DOWN, follow = { h = { 0.06, 0.3, -1.6 }, d = { 0, -0.42, -1 }, W = { -6, 5, 0 }, R = { -8, 0, 0 }, s = 0.36 }, feet = { { "R", 15, 19, 0.75, -0.95, 0.3 }, { "R", 48, 62, 0.8, 0.35 } } } },
	}
end

----------------------------------------------------------------------- KATANA
do
	local G = { h = { 0.2, 0.62, -1.42 }, d = { 0.02, 0.5, -0.86 }, W = { 0, -5, 0 }, R = { 0, 0, 0 }, s = 0.06, e = { 0.3, -0.8, 0 }, le = { 0.3, -0.8, 0 } }
	local KATLOW = { h = { 0.95, -0.4, -1.2 }, d = { 0.72, -0.5, -0.5 }, W = { -11, -14, -3 }, R = { -5, -6, 0 }, s = 0.4 } -- the chain is over: blade low, open
	W.Katana = {
		gap = 5.8, near = 3.9, feet = { R = { 0.5, -0.3 }, L = { -0.5, 0.55 } }, guard = G,
		chain = {
			{ id = "1 Kesa", travel = 11, hold = 10, active = 3, rec = 8, link = true, go = 2.2,
				pause = { h = { 0.95, 1.5, -0.35 }, d = { 0.3, 0.82, 0.5 }, W = { 6, -26, 0 }, R = { 2, -10, 0 }, s = 0.2, e = { 0.85, -0.1, 0.1 }, le = { 0.2, -0.6, -0.7 } },
				hit = { h = { 0.2, 0.7, -1.78 }, d = { -0.02, 0.18, -1 }, W = { -6, 8, 0 }, R = { -3, 4, 0 }, s = 0.33, e = { 0.4, -0.7, -0.2 }, le = { 0.4, -0.7, -0.2 } },
				follow = { h = { -0.35, -0.05, -1.6 }, d = { -0.62, -0.38, -0.68 }, W = { -11, 24, 0 }, R = { -4, 12, 0 }, s = 0.4 },
				feet = { { "R", 20, 23.5, 0.5, -1.05, 0.2 }, { "L", 25.5, 31, -0.55, 0.35 } } },
			{ id = "2 Return", travel = 7, hold = 5, active = 3, rec = 19, rest = 8, settle = 4, go = 1,
				pause = { h = { -1.35, 1.1, -0.8 }, d = { -0.96, 0.24, 0.12 }, W = { 2, 52, 0 }, R = { 0, 24, 0 }, s = 0.28, e = { 0.2, -0.3, -0.8 }, le = { 0.9, 0, 0.1 } },
				hit = { h = { 0.0, 0.72, -1.78 }, d = { -0.02, 0.12, -1 }, W = { -6, 2, 0 }, R = { -3, 0, 0 }, s = 0.4, e = { 0.4, -0.7, -0.2 }, le = { 0.4, -0.7, -0.2 } },
				follow = { h = { 0.95, 1.2, -1.15 }, d = { 0.78, 0.5, -0.3 }, W = { 2, -26, 0 }, R = { 0, -10, 0 }, s = 0.26 },
				feet = { { "R", 11, 14.5, 0.5, -1.05, 0.14 }, { "L", 20, 27, -0.55, 0.55 }, { "R", 26, 33, 0.5, -0.3 } } },
			{ id = "3 Flat", travel = 10, hold = 26, active = 4, rec = 9, link = true, path = { { 0, 0, 0, 0 }, { 9, 0, -0.8, -4 }, { 35, 0, -0.8, -4 }, { 40, 0, 0, 0 } },
				pause = { h = { 1.55, 0.88, 0.05 }, d = { 0.9, 0.1, 0.4 }, W = { 2, -48, 0 }, R = { 0, -28, 0 }, s = 0.58, e = { 0.8, 0.05, 0.35 }, le = { 0.2, -0.5, -0.7 } },
				hit = { h = { 0.15, 0.55, -1.78 }, d = { 0.04, 0, -1 }, W = { -8, 6, 0 }, R = { -3, 2, 0 }, s = 0.6, e = { 0.4, -0.7, -0.2 }, le = { 0.4, -0.7, -0.2 } },
				follow = { h = { -1.0, 0.6, -1.3 }, d = { -0.95, 0.1, -0.4 }, W = { -8, 38, 0 }, R = { -3, 16, 0 }, s = 0.58 },
				feet = { { "R", 1, 7, 0.68, -0.4, 0.12 }, { "L", 3, 10, -0.72, 0.7, 0.12 }, { "R", 35, 39, 0.5, -1.05, 0.2 }, { "L", 41, 47, -0.55, 0.45, 0.12 } } },
			{ id = "4 Thrust", travel = 8, hold = 6, active = 3, rec = 42, rest = 8, stop = 6, react = "stagger", shove = { 1.4, 0 }, after = { { 18, KATLOW }, { 32, KATLOW } }, path = { { 0, 0, 0, 0 }, { 7, -0.3, -0.35, -4 }, { 13, -0.3, -0.35, -4 }, { 17, -0.1, 0.3, 0 } }, blade = false, at = 0.7,
				pause = { h = { -0.6, 1.2, -0.95 }, d = { 0.25, 0.08, -1 }, W = { 4, 34, 0 }, R = { 0, 16, 0 }, s = 0.4, e = { 0.2, -0.3, -0.8 }, le = { 0.9, 0, 0.1 } },
				hit = { h = { 0.1, 0.95, -1.95 }, d = { -0.03, 0.0, -1 }, W = { -12, 14, 0 }, R = { -6, 4, 0 }, s = 0.55, e = { 0.4, -0.7, -0.2 }, le = { 0.4, -0.7, -0.2 } },
				follow = { h = { 0.08, 0.95, -2.0 }, d = { -0.03, 0.0, -1 }, W = { -6, 18, 0 }, R = { -4, 6, 0 }, s = 0.45 },
				feet = { { "R", 13, 16.5, 0.45, -1.25, 0.18 }, { "L", 20, 27, -0.5, 0.45, 0.12 }, { "R", 36, 48, 0.5, -0.3 }, { "L", 44, 54, -0.5, 0.55, 0.12 } } },
		},
		heavy = { { id = "Heavy Jodan", travel = 15, hold = 13, active = 5, rec = 30, rest = 10, go = 2.4, stop = 6, react = "knockdown",
			pause = { h = { -0.05, 2.0, -0.7 }, d = { 0, 1, 0.04 }, W = { 8, 12, 0 }, R = { 3, 0, 0 }, s = 0.02, e = { 1.0, 0.35, 0 }, le = { 1.0, 0.35, 0 } },
			hit = { h = { 0.08, 0.6, -1.8 }, d = { 0, 0.08, -1 }, W = { -18, 2, 0 }, R = { -7, 0, 0 }, s = 0.62, e = { 0.4, -0.7, -0.2 }, le = { 0.4, -0.7, -0.2 } },
			follow = { h = { 0.05, -0.05, -1.55 }, d = { 0, -0.3, -1 }, W = { -26, 3, 0 }, R = { -9, 0, 0 }, s = 0.85 },
			feet = { { "L", 2, 12, -0.5, 0.95 }, { "R", 27, 31.5, 0.5, -1.4, 0.34 }, { "R", 46, 58, 0.5, -0.3 }, { "L", 46, 58, -0.5, 0.55 } } } },
		crit = { { id = "Critical The draw", travel = 22, hold = 22, active = 5, rec = 40, rest = 12, free = true, stop = 8, react = "knockdown", at = 0.55,
			mid = { { 1.5, { h = { -0.15, 0.3, -1.5 }, d = { -0.96, -0.02, -0.15 }, W = { -16, 62, 0 } } } },
			path = { { 3, 0, 0, 0 }, { 19, 4.4, -0.6, 16 }, { 43.4, 4.4, -0.6, 16 }, { 48, 2.0, 4.6, 6 }, { 51.5, 1.5, 9.8, 0 }, { 56, 1.5, 10.4, 0 } },
			via = { { 6, { h = { 0.25, 1.15, -1.15 }, d = { -0.75, 0.6, 0.1 }, W = { -2, 14, 0 }, R = { 0, 0, 0 }, s = 0.3 } }, { 11, { h = { -0.3, 0.4, -1.2 }, d = { -0.8, -0.1, 0.55 }, W = { -14, 48, 0 } } }, { 17, { W = { -18, 54, 0 }, s = 0.95 } } },
			sheath = { { 0, 0, 2.2 }, { 8, 0, 2.2 }, { 12, 1, 1.9 }, { 19, 1, 1.0, 0 }, { 43.4, 1, 1.1, 0 }, { 44.7, 1, 1.9, 0 }, { 45.4, 0, 2.6, 0 }, { 80, 0, 2.6, 0 } },
			belt = { { 0, 0, 0, 0, 0 }, { 11, 0, 0, 0, 0 }, { 16.5, -26, 34, 0.3, 0.45, 0.6 }, { 22.5, -6, 46, 0.45, 0.85, 0.75 }, { 43.4, -6, 46, 0.45, 0.85, 0.75 }, { 47, -4, 14, 0.1, 0.4, 0.4 }, { 66, 0, 0, 0, 0 } },
			pause = { h = { 0.2, 1.25, -1.95 }, d = { 0, -0.85, 0.5 }, W = { -24, 50, 0 }, R = { -12, 8, 0 }, s = 1.35, e = { 0.9, -0.5, 0.1 }, le = { 0.8, -0.5, 0.2 } },
			hit = { h = { 0.2, 0.6, -1.75 }, d = { -0.5, 0.04, -0.85 }, W = { -14, -14, 0 }, R = { -8, -20, 0 }, s = 0.95, e = { 0.5, -0.6, 0 } },
			follow = { h = { 1.72, 0.75, -0.6 }, d = { 0.92, 0.06, 0.3 }, W = { -14, -34, 0 }, R = { -6, -30, 0 }, s = 0.92, lw = { 1, 0, 0 }, l = { -1.75, 0.0, -0.2 }, look = 0 },
			after = { { 18, { h = { 1.45, 0.1, -0.75 }, d = { 0.6, -0.45, -0.6 }, W = { -6, -18, 0 }, R = { -2, -14, 0 }, s = 0.6 } }, { 23, { h = { 1.4, 0.05, -0.8 }, d = { 0.55, -0.5, -0.6 }, W = { -6, -16, 0 } } } },
			out = { h = { 1.35, 0.0, -0.8 }, d = { 0.45, -0.4, -0.8 }, W = { 0, -10, 0 }, R = { 0, -8, 0 }, s = 0.1 },
			feet = { { "R", 2, 8, 1.3, -0.78, 0.2 }, { "L", 6.5, 12.5, -0.77, 0.95, 0.2 }, { "R", 12.5, 18.5, 0.86, -0.9, 0.06 }, { "R", 43, 47.5, 0.72, -1.36, 0.3 }, { "L", 45.5, 51.5, -0.51, 1.23, 0.2 }, { "L", 68, 82, -0.52, 0.57, 0.18 }, { "R", 67.5, 83.5, 0.47, -0.23, 0.18 } } } },
	}
end

----------------------------------------------------------------------- DAGGER
do
	local G = { h = { 1.25, 0.1, -1.05 }, d = { -0.1, 0.32, -0.93 }, l = { -0.75, 0.55, -1.6 }, W = { -10, 8, 0 }, R = { -2, -14, 0 }, s = 0.36, e = { 0.5, -0.8, 0.2 } }
	-- the pause before the long stab: a coil close to the ground, knife out beside the hip, the free hand on the target. Nothing like the first stab
	local LONGLOW = { h = { 2.05, -0.55, 0.3 }, d = { 0.6, 0.42, -0.75 }, l = { -0.2, 0.75, -2.0 }, W = { -18, -40, -4 }, R = { -8, -36, 0 }, s = 1.2, e = { 0.8, -0.5, 0.6 } }
	local DAGLOW = { h = { 1.95, -0.7, -0.45 }, d = { 0.55, -0.4, -0.75 }, l = { -1.85, -0.35, -0.6 }, W = { -12, -14, -4 }, R = { -5, -8, 0 }, s = 0.42, e = { 0.8, -0.5, 0.3 } } -- the chain is over: weapon low, open
	W.Dagger = {
		gap = 4.4, near = 2.9, feet = { R = { 0.55, 0.55 }, L = { -0.5, -0.45 } }, guard = G,
		chain = {
			{ id = "1 Stab", travel = 8, hold = 7, active = 3, rec = 7, link = true, go = 1.4, blade = false, path = { { 0, 0, 0, 0 }, { 7, 0.55, 0, 6 }, { 14, 0.55, 0, 6 }, { 18, 0.1, 1.4, 0 } },
				pause = { h = { 1.75, 1.0, 0.7 }, d = { -0.12, 0.02, -1 }, l = { -0.2, 0.85, -1.95 }, W = { -6, -42, -6 }, R = { -4, -34, 0 }, s = 0.72, e = { 0.5, 0.1, 1 } },
				hit = { h = { 0.3, 0.6, -2.0 }, d = { 0, 0.03, -1 }, l = { -1.2, 0.35, -0.5 }, W = { -16, 26, 0 }, R = { -7, 0, 0 }, s = 0.72, e = { 0.45, -0.6, -0.4 } },
				follow = { h = { 0.25, 0.6, -2.08 }, d = { 0, 0.03, -1 }, l = { -1.3, 0.3, -0.25 }, W = { -18, 30, 0 }, R = { -8, 2, 0 }, s = 0.74 },
				feet = { { "R", 0, 7, 0.65, 0.5, 0.14 }, { "L", 14, 17, -0.45, -0.95, 0.16 }, { "R", 19, 24.5, 0.55, 0.45, 0.12 } } },
			{ id = "2 Backhand", travel = 7, hold = 5, active = 3, rec = 7, link = true, path = { { 0, 0, 0, 0 }, { 6, 0.02, -0.15, 2 }, { 11, 0.02, -0.15, 2 }, { 15, 0, 0.05, 0 } },
				pause = { h = { 0.2, 1.5, -1.05 }, d = { -0.6, 0.6, 0.5 }, l = { -1.55, -0.1, -0.75 }, W = { 2, 30, 0 }, R = { 0, 2, 0 }, s = 0.5, e = { 0.1, 0.2, -1 } },
				hit = { h = { 0.3, 0.72, -1.9 }, d = { -0.05, 0.03, -1 }, l = { -1.4, 0.1, -0.2 }, W = { -10, -6, 0 }, R = { -5, 0, 0 }, s = 0.58, e = { 0.45, -0.6, -0.3 } },
				follow = { h = { 1.8, 0.6, -1.05 }, d = { 0.9, 0.05, -0.35 }, l = { -1.4, 0.35, 0.1 }, W = { -8, -32, 0 }, R = { -4, -16, 0 }, s = 0.55, e = { 0.6, -0.5, 0.1 } },
				feet = { { "L", 10.5, 14, -0.45, -0.9, 0.12 }, { "R", 15, 20, 0.55, 0.5, 0.1 } } },
			{ id = "3 Rising stab", travel = 7, hold = 5, active = 3, rec = 15, rest = 3, path = { { 0, 0, 0, 0 }, { 6, 0.05, -0.1, 4 }, { 11, 0.05, -0.1, 4 }, { 15, 0, 0.1, 0 } }, blade = false,
				pause = { h = { 1.9, -0.45, 0.35 }, d = { 0.35, 0.1, -0.93 }, l = { -1.95, 0.2, -0.55 }, W = { -9, -22, 0 }, R = { -4, -18, 0 }, s = 0.92, e = { 0.7, -0.7, 0.4 } },
				hit = { h = { 0.35, 0.95, -1.85 }, d = { -0.08, 0.72, -0.7 }, l = { -1.4, 0.1, -0.1 }, W = { -6, 20, 0 }, R = { -5, 0, 0 }, s = 0.42, e = { 0.45, -0.7, -0.3 } },
				follow = { h = { 0.3, 1.4, -1.8 }, d = { -0.08, 0.78, -0.62 }, l = { -1.35, 0.05, 0.1 }, W = { 0, 26, 0 }, R = { -2, 2, 0 }, s = 0.2 },
				feet = { { "L", 10.5, 14, -0.45, -0.9, 0.12 }, { "R", 16, 22, 0.55, 0.55, 0.1 }, { "L", 22, 28, -0.5, -0.45, 0.1 } } },
			{ id = "4 Long stab", travel = 10, hold = 24, active = 3, rec = 7, link = true, blade = false, path = { { 0, 0, 0, 0 }, { 9.5, 1.75, -1.3, 17 }, { 33, 1.75, -1.35, 17 }, { 37.5, 0.1, 0.35, 0 } },
				pause = LONGLOW,
				hit = { h = { 0.3, 0.7, -2.02 }, d = { 0, 0.03, -1 }, l = { -1.2, 0.35, -0.4 }, W = { -18, 28, 0 }, R = { -8, 2, 0 }, s = 0.85, e = { 0.45, -0.6, -0.4 } },
				follow = { h = { 0.25, 0.7, -2.08 }, d = { 0, 0.03, -1 }, l = { -1.3, 0.3, -0.2 }, W = { -20, 32, 0 }, R = { -9, 4, 0 }, s = 0.86 },
				feet = { { "R", 1, 7.5, 0.8, 0.8, 0.14 }, { "L", 4.5, 11, -0.65, -0.45, 0.12 }, { "L", 33, 36.5, -0.45, -1.1, 0.18 }, { "R", 38, 43, 0.72, 0.35, 0.12 } } },
			{ id = "5 Push kick", travel = 9, hold = 5, active = 4, rec = 40, rest = 10, path = { { 0, 0, 0, 0 }, { 7, 0.4, 0, 0 }, { 13, 0.4, 0, 0 }, { 17, 0.3, 0.1, 0 } }, stop = 6, react = "stagger", shove = { 2.0, 1.6 }, after = { { 16, DAGLOW }, { 31, DAGLOW } }, blade = false, kick = true,
				pause = { h = { 1.75, 0.75, 0.75 }, d = { 0.35, 0.65, -0.65 }, l = { -1.0, 0.95, -1.45 }, W = { 6, -12, 0 }, R = { 6, 14, 0 }, s = 0.12, e = { 0.7, -0.3, 0.6 } },
				hit = { h = { 1.85, 0.5, 0.75 }, d = { 0.5, 0.5, -0.7 }, l = { -1.5, 0.5, -0.8 }, W = { 14, -8, 0 }, R = { 14, 10, 0 }, s = 0.1 },
				follow = { h = { 1.85, 0.5, 0.7 }, d = { 0.5, 0.5, -0.7 }, l = { -1.5, 0.5, -0.8 }, W = { 14, -8, 0 }, R = { 14, 10, 0 }, s = 0.1 },
				lift = { { 0, 0.55, -2.75, 0.45, 0, 0 }, { 1, 0.55, -2.75, 0.45, 0, 0 }, { 8.5, 0.75, -1.15, -1.0, 1, -35 }, { 13.6, 0.75, -1.1, -0.95, 1, -40 }, { 16, 0.0, -0.65, -1.75, 1, -80 }, { 23, 0.0, -0.65, -1.72, 1, -80 }, { 29, 0.4, -1.6, -1.0, 1, -30 }, { 36, 0.5, -2.75, -0.6, 0, 0 } },
				feet = { { "R", 28.5, 33, 0.62, -0.58, 0 }, { "R", 38, 45, 0.56, 0.8, 0.14 }, { "L", 1, 7, -0.78, 0.0, 0.12 }, { "L", 34, 42, -0.49, -0.44, 0.12 } } },
		},
		heavy = { { id = "Heavy Thrust", travel = 14, hold = 12, active = 4, rec = 26, rest = 10, go = 1.4, stop = 6, react = "stagger", blade = false,
			pause = { h = { 1.35, 1.95, 0.05 }, d = { 0.1, -0.82, -0.55 }, l = { -1.9, 0.75, -0.75 }, W = { 14, -30, 0 }, R = { 6, -16, 0 }, s = 0.42, e = { 0.95, 0.4, 0.15 } },
			hit = { h = { 0.35, 0.95, -1.85 }, d = { 0, -0.6, -0.8 }, l = { -1.4, 0.2, -0.1 }, W = { -20, 26, 0 }, R = { -8, 2, 0 }, s = 0.7, e = { 0.6, -0.3, -0.5 } },
			follow = { h = { 0.3, 0.45, -1.85 }, d = { 0, -0.7, -0.7 }, l = { -1.4, 0.1, 0.1 }, W = { -28, 32, 0 }, R = { -10, 4, 0 }, s = 0.85 },
			feet = { { "R", 1, 11, 0.6, 1.0, 0.16 }, { "L", 25, 28.5, -0.45, -1.1, 0.18 }, { "R", 42, 54, 0.55, 0.55 }, { "L", 44, 55, -0.5, -0.45, 0.12 } } } },
		crit = { { id = "Critical Slip", ribs = true, travel = 18, hold = 18, active = 4, rec = 6, rest = 0, free = true, stop = 3, blade = false, settle = 0.5,
			path = { { 1, 0, 0, 0 }, { 9, -2.2, 1.3, -24 }, { 17, -4.5, 3.9, -78 }, { 35, -4.5, 3.9, -78 }, { 38, -3.2, 4.1, -82 } },
			pause = { h = { -0.35, -0.45, -1.15 }, d = { -0.05, 0.12, -1 }, l = { -1.75, 0.3, -0.8 }, W = { -10, -22, 0 }, R = { -5, -20, 0 }, s = 0.78, e = { 1, 0.1, 0.4 } },
			hit = { h = { 0.25, 0.35, -1.95 }, d = { 0, 0.18, -1 }, l = { -0.75, 0.9, -1.5 }, W = { -14, 22, 0 }, R = { -6, 0, 0 }, s = 0.7, e = { 0.45, -0.7, -0.2 } },
			follow = { h = { 0.25, 0.38, -1.95 }, d = { 0, 0.18, -1 }, W = { -14, 22, 0 }, R = { -6, 0, 0 }, s = 0.7 },
			out = { h = { 1.2, 0.0, -0.6 }, d = { -0.05, 0.15, -1 }, l = { -0.6, 0.95, -1.6 }, W = { -14, -8, 0 }, R = { -5, -12, 0 }, s = 0.74 },
			feet = { { "L", 0, 9.5, -0.9, -0.52, 0.16 }, { "R", 3.5, 8.5, 0.43, -0.42, 0.16 }, { "L", 10, 15.5, -1.03, -0.98, 0.16 }, { "R", 13, 18, 0.5, 1.01, 0.14 } } },
			{ id = "Critical Stick", ribs = true, travel = 0.5, hold = 0.5, active = 4, rec = 36, rest = 12, free = true, path = { { 0.5, 0, 0, 0 }, { 5, 0, 0.2, 0 }, { 26, 0, 0.2, 0 }, { 40, 0, -0.6, 0 } }, stop = 8, react = "stagger", blade = false,
				pause = { h = { 1.2, 0.0, -0.6 }, d = { -0.05, 0.15, -1 }, W = { -14, -8, 0 }, R = { -5, -12, 0 }, s = 0.74 },
				hit = { h = { 0.15, 0.6, -2.0 }, d = { 0, 0.28, -1 }, l = { -1.2, 0.75, -1.5 }, W = { -14, 32, 0 }, R = { -7, 6, 0 }, s = 0.6, e = { 0.45, -0.7, -0.3 } },
				follow = { h = { 0.12, 0.66, -2.05 }, d = { 0, 0.3, -1 }, l = { -1.25, 0.7, -1.45 }, W = { -14, 34, 0 }, R = { -8, 8, 0 }, s = 0.58 },
				feet = { { "R", 24, 32, 0.6, 0.55, 0.12 }, { "L", 31, 39, -0.6, -0.35, 0.12 } } } },
	}
end

---------------------------------------------------------------------- the scene
-- parried: the blade is thrown back the way it came, he stumbles, stands open and has to find his guard again
local PARRIED = {
	Greatsword = { active = 5, at = 0.5, rec = 78, path = { { 2, 0, 0, 0 }, { 17, 1.9, 0, 0 }, { 39, 1.9, 0, 0 }, { 43, 1.8, 0.4, 8 }, { 58, 2.1, -1.0, 0 } },
		follow = { h = { 1.35, 1.35, -0.75 }, d = { 0.75, 0.7, 0.1 }, W = { 8, -30, 0 }, R = { 4, -14, 0 }, s = 0.25 },
		after = { { 14, { h = { 1.3, 0.9, -0.95 }, d = { 0.85, 0.45, 0.05 }, W = { 6, -28, -4 }, R = { 3, -16, 0 }, s = 0.35 } }, { 48, { h = { 1.2, 0.75, -1.05 }, d = { 0.8, 0.4, 0 }, W = { -4, -22, -4 }, R = { 0, -12, 0 }, s = 0.4 } } },
		feet = { { "R", 2, 10, 0.85, 1.4 }, { "L", 8, 17, -0.86, -0.56 }, { "L", 43, 50, -0.8, 0.0, 0.18 }, { "R", 47, 58, 0.85, 0.85, 0.18 }, { "L", 56, 63, -0.75, -0.35, 0.12 }, { "R", 92, 104, 0.8, 0.35, 0.1 } } },
	Katana = { rec = 70, path = { { 3, 0, 0, 0 }, { 19, 4.4, -0.6, 16 }, { 43.4, 4.4, -0.6, 16 }, { 48, 2.9, 2.0, 0 }, { 63, 2.9, 0.7, 0 } },
		follow = { h = { 1.5, 1.6, -0.7 }, d = { 0.55, 0.85, 0.05 }, W = { 8, -28, 0 }, R = { 4, -14, 0 }, s = 0.3, lw = { 1, 0, 0 }, l = { -1.75, 0.6, -0.9 } },
		after = { { 14, { h = { 1.65, 0.9, -0.9 }, d = { 0.85, 0.5, -0.2 }, W = { 5, -26, -4 }, R = { 2, -14, 0 }, s = 0.35, l = { -1.75, 0.35, -0.9 }, lw = { 1, 0, 0 } } }, { 46, { h = { 1.5, 0.6, -1.1 }, d = { 0.6, 0.4, -0.7 }, W = { -3, -18, -3 }, R = { 0, -10, 0 }, s = 0.35, l = { -1.5, 0.4, -1.4 }, lw = { 1, 0, 0 } } } },
		feet = { { "R", 2, 8, 1.3, -0.78, 0.2 }, { "L", 6.5, 12.5, -0.77, 0.95, 0.2 }, { "R", 12.5, 18.5, 0.86, -0.9, 0.06 }, { "R", 43, 48.5, 0.5, -1.2, 0.3 }, { "R", 51, 57, 0.7, -0.6, 0.16 }, { "L", 56, 64, -0.6, 0.6, 0.16 }, { "R", 92, 102, 0.5, -0.3, 0.1 } } },
	Dagger = { rec = 66, path = { { 1, 0, 0, 0 }, { 9, -2.2, 1.3, -24 }, { 17, -4.5, 3.9, -78 }, { 35, -4.5, 3.9, -78 }, { 38, -3.0, 4.0, -80 }, { 53, -4.2, 4.0, -76 } },
		follow = { h = { 1.75, 1.3, -0.45 }, d = { 0.25, 0.9, -0.2 }, l = { -1.6, 0.9, -0.95 }, W = { 8, -26, 0 }, R = { 4, -14, 0 }, s = 0.4 },
		after = { { 14, { h = { 1.85, 0.6, -0.6 }, d = { 0.4, 0.6, -0.6 }, l = { -1.75, 0.4, -0.8 }, W = { 6, -22, -4 }, R = { 3, -14, 0 }, s = 0.45 } }, { 44, { h = { 1.6, 0.2, -0.95 }, d = { 0.1, 0.4, -0.9 }, l = { -1.2, 0.5, -1.4 }, W = { -4, -10, -3 }, R = { 0, -14, 0 }, s = 0.45 } } },
		feet = { { "L", 0, 9.5, -0.9, -0.52, 0.16 }, { "R", 3.5, 8.5, 0.43, -0.42, 0.16 }, { "L", 10, 15.5, -1.03, -0.98, 0.16 }, { "R", 13, 18, 0.5, 1.01, 0.14 }, { "R", 41, 47, 0.7, 0.75, 0.16 }, { "L", 45, 53, -0.65, -0.45, 0.16 } } },
}

-- the frames come from the game's own table (combat/HitboxData). The steps above are written for shorter pauses:
-- whatever happens after the middle of a pause moves back by what the pause has gained.
local BOX = require({ __mod = "HitboxData" })
local function timed(m, row)
	assert(m.id == row.id and m.travel == row.travel, m.id)
	local mid, more = m.travel + m.hold / 2, row.pause - m.hold
	local function late(t) return t > mid and t + more or t end
	for _, k in ipairs({ "path", "sheath", "belt", "lift" }) do for _, q in ipairs(m[k] or {}) do q[1] = late(q[1]) end end
	for _, q in ipairs(m.feet or {}) do q[2], q[3] = late(q[2]), late(q[3]) end
	m.hold, m.active, m.rec, m.at, m.row = row.pause, row.active, row.recovery, row.at, row
end
for name, w in pairs(W) do
	local D = BOX.Weapons[name]
	for i, m in ipairs(w.chain) do timed(m, D.light[i]) end
	timed(w.heavy[1], D.heavy)
	for i, m in ipairs(w.crit) do timed(m, D.crit[i]) end
end

-- the blow after the pause of somebody who only clicks, parried: it flies back the way it came, he stands open and is struck
local SPAM = {
	Greatsword = { path = { { 0, 0, 0, 0 }, { 10, 0, -0.7, 4 }, { 40, 0, -0.7, 4 }, { 45, 0, 0, 0 }, { 60, 0.1, -1.2, 0 }, { 76, 0.1, -2.0, 0 } },
		feet = { { "R", 1, 9, 0.85, 0.75 }, { "L", 4, 11, -0.75, -0.2 }, { "R", 39, 44, 0.8, -1.0, 0.22 }, { "R", 48, 55, 0.95, 0.9, 0.2 }, { "L", 54, 62, -0.85, 0.35, 0.16 }, { "R", 68, 76, 0.85, 0.75, 0.16 }, { "L", 74, 82, -0.8, -0.2, 0.16 } } },
	Katana = { path = { { 0, 0, 0, 0 }, { 9, 0, -0.8, -4 }, { 35, 0, -0.8, -4 }, { 39, 0, -0.3, 0 }, { 54, 0.1, -1.4, 0 }, { 71, 0.1, -2.3, 0 } },
		feet = { { "R", 1, 7, 0.68, -0.4, 0.12 }, { "L", 3, 10, -0.72, 0.7, 0.12 }, { "R", 35, 38, 0.5, -0.8, 0.18 }, { "R", 42, 49, 0.65, 0.6, 0.2 }, { "L", 48, 56, -0.6, 0.85, 0.16 }, { "R", 63, 70, 0.6, 0.1, 0.16 }, { "L", 68, 76, -0.55, 0.6, 0.16 } } },
	Dagger = { path = { { 0, 0, 0, 0 }, { 9.5, 1.75, -1.3, 17 }, { 33, 1.75, -1.35, 17 }, { 36.5, 0.2, -0.2, 0 }, { 52, 0.3, -1.3, 0 }, { 69, 0.2, -2.1, 0 } },
		feet = { { "R", 1, 8, 0.65, 0.8, 0.14 }, { "L", 4, 10.5, -0.5, -0.45, 0.12 }, { "L", 33, 36, -0.45, -0.8, 0.14 }, { "R", 40, 47, 0.65, 0.9, 0.16 }, { "L", 46, 54, -0.6, 0.0, 0.14 }, { "R", 61, 68, 0.6, 0.7, 0.14 }, { "L", 66, 74, -0.5, -0.3, 0.14 } } },
}
local function spammed(m, guard, plan)
	m = table.clone(m)
	local p, g = m.pause, guard
	local function pose(from, W, s) local q = table.clone(from) q.W, q.s = W, s return q end
	m.follow = pose(p, { 9, p.W[2] * 0.7, 0 }, 0.3) m.follow.R = { 4, (p.R or { 0, 0, 0 })[2] * 0.6, 0 }
	local sag = pose(g, { 5, g.W[2], -3 }, 0.38) sag.h = { g.h[1] + 0.25, g.h[2] - 0.45, g.h[3] + 0.1 }
	local struck = pose(sag, { 15, g.W[2] + 10, 5 }, 0.42)
	m.after = { { 13, sag }, { 23, sag }, { 30, struck }, { 46, sag } }
	m.out, m.rec, m.rest, m.path, m.feet = guard, 74, 4, plan.path, plan.feet
	return m
end
local w = W[WHAT]
local c = Choreo.new(WHAT, w.guard, w.feet)
local GAP = w.gap
c.foe, c.near = GAP, w.near
c.t = 30
local list = SCENE == "fail" and w.crit or SCENE == "spam" and {} or w[SCENE == "poses" and "chain" or SCENE]
local function opens(i) return SCENE ~= "chain" and SCENE ~= "spam" or BOX.opens(WHAT, i, #w.chain) end -- a blow that opens a string has the pause before it
if SCENE == "spam" then
	for i, m in ipairs(w.chain) do
		if i > 1 and opens(i) then table.insert(list, spammed(m, w.guard, SPAM[WHAT])) break end
		table.insert(list, m)
	end
end
if SCENE == "poses" then list = table.clone(list) for _, k in ipairs({ "heavy", "crit" }) do for _, m in ipairs(w[k]) do table.insert(list, m) end end end
for _, m in ipairs(list) do
	if SCENE == "fail" then
		if m ~= list[1] then break end
		m = table.clone(m)
		for k, v in pairs(PARRIED[WHAT]) do m[k] = v end
		m.out, m.rest = w.guard, 4
	end
	c:move(m)
end
if ARGS[4] == "check" then CHECK = {} end
c.quick, c.polish = ARGS[4] == "legs", ARGS[4] == "polish"
c:build(40)
if CHECK then
	for _, q in ipairs(CHECK) do
		if q[2] > 0.15 or q[3] > 0.2 or q[4] > 34 then
			local id = "" for _, m in ipairs(c.marks) do if q[1] >= m[1] then id = m[2] .. " +" .. (q[1] - m[1]) end end
			print(string.format("%-28s right hand off %.2f, left %.2f, %3d deg/frame %s", id, q[2], q[3], q[4], q[5]))
		end
	end
	return
end
local b, foe = Body.new(WHAT), Body.new(OTHER)
foe.head, foe.pos = math.pi, V3(0, 3, -GAP)
-- struck in the side: the body folds as ever, but the sword arm stays in front of it instead of flying out over whoever stands there
local function ribs(clip)
	local knots, frames, drops = {}, {}, {}
	local held = foe.set.Guard
	for f = 0, clip.len, 2 do
		local p, q = CLIPS.sample(clip, f, {}), {}
		for _, k in ipairs(CLIPS.JointOrder) do local v = p[k] or { 0, 0, 0 } q[k] = { v[1], v[2], v[3] } end
		for _, k in ipairs({ "RS", "RE", "RW" }) do local v = held[k] or { 0, 0, 0 } q[k] = { v[1], v[2], v[3] - (k == "RS" and 48 * math.min(1, f / 5, (clip.len - f) / 8) or 0) } end
		table.insert(knots, f) table.insert(frames, q) table.insert(drops, CLIPS.track(clip.drop, f))
	end
	local out = CLIPS.fromFrames("React:ribs", knots, frames, drops)
	out.kind, out.full = "react", true
	return out
end
local frames, other, marks, cams, stills, holds = {}, {}, {}, {}, {}, {}
local function rec()
	table.insert(frames, b:record()) table.insert(other, foe:record())
	table.insert(cams, string.format("[%.3f,%.3f,%.3f,%.4f]", b.pos.X, 4.5, b.pos.Z, 0))
end
local k, met = 0, true
-- what the server holds against the other one (CombatServer.sweep): the striking part of the weapon or the shin and foot, and how wide it is
local boxes, windows, said, due = {}, {}, {}, nil
local function striking()
	local row = list[k].row
	local radius = BOX.radius(WHAT, row.src)
	if row.src then
		local p, foot = b.parts.RK.CFrame.Position, b.parts.RA.CFrame * V3(0, -0.1, -0.4)
		return p:Lerp(foot, 0.5), foot, radius
	end
	local g, reach = b.grip.CFrame, b.wdef.Reach
	local from = g * V3(0, reach * (b.wdef.StrikeFrom or 0.2), 0)
	if list[k].blade == false then from = g * V3(0, 0.5, 0) end -- a thrust wounds with everything ahead of the hand
	return from, g * V3(0, reach, 0), radius
end
local last
local away, backs = 0, 0 -- studs he slides in this frame, studs he then walks back on his own feet
for i = 0, c.N do
	local m = c.marks[k + 1]
	if m and i >= m[1] then
		k += 1 met = false
		table.insert(marks, string.format('[%d,"%s"]', #frames, m[2]))
		c.marks[k].out = #frames
	end
	m = c.marks[k]
	if m and (SCENE == "fail" and m.H - 5 == math.floor(i) or SCENE == "spam" and k == #list and math.floor(m.hit) - 4 == i) then foe:play(SETS.parryClip(foe.set), nil, 3) end
	local g0 = b.grip.CFrame
	c:show(b, i)
	if due and i == due then foe:attack("Light", 1) end
	local walk = V3(0, 0, 0)
	if backs > 0 and not foe.clip then
		local v = math.min(0.085, 0.012 + backs * 0.09)
		backs = backs > 0.02 and backs - v or 0
		walk = V3(0, 0, -v * 60)
	end
	foe:step(1 / 60, walk)
	if due and i >= due then foe.pos = V3(foe.pos.X, foe.pos.Y, math.min(foe.pos.Z, b.pos.Z - 3.4)) end -- his step ends at a sword's length
	if m and i >= math.floor(m.H) and i <= math.ceil(m.E) then
		local from, to, radius = striking()
		if i == math.floor(m.H) then last = nil end
		table.insert(boxes, string.format("[%d,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f]", #frames, from.X, from.Y, from.Z, to.X, to.Y, to.Z, radius))
		local there = CFrame.new(foe.pos) * CFrame.Angles(0, foe.head, 0)
		for s = 0, 8 do
			if not said[k] and last then
				local a, z = last[1]:Lerp(from, s / 8), last[2]:Lerp(to, s / 8)
				if BOX.bodyGap(KIN.segDist, there, 1, "stand", a, z) <= radius then said[k] = #frames - 1 + s / 8 end
			end
		end
		last = { from, to }
	end
	if away > 0 then foe.pos += V3(0, 0, -away) away *= 0.82 if away < 0.004 then away = 0 end end
	rec()
	if m and i == math.ceil(m.P) and m.H - m.P > 2 and opens(k) then table.insert(holds, string.format("[%d,%d]", #frames - 1, #frames - 1 + math.floor(m.H - m.P))) end
	if m and i == math.floor(m.H) - 1 then table.insert(stills, #frames - 1) end
	if m and not met and i >= m.hit - 1.2 and i <= m.E + 1 then
		local g = b.grip.CFrame
		local reach = b.wdef.Reach
		local touch = false
		if SCENE ~= "fail" and i == math.floor(m.E + 1) and not list[k].kick then io_note = (io_note or "") .. m[2] .. "; " end
		if list[k].kick then touch = i >= m.hit else
			for s = 0, 5 do for q = 1, 8 do -- the way since the last frame, not only where it is now
				local p = (g0 * V3(0, reach * q / 8, 0)):Lerp(g * V3(0, reach * q / 8, 0), s / 5)
				if p.Y > 0.6 and V3(p.X - foe.pos.X, 0, p.Z - foe.pos.Z).Magnitude < 1.05 then touch = true end
			end end
		end
		if DBG then local a, q = g * V3(0, reach, 0), g.Position print(m[2], i, m.hit, m.E, a.X, a.Y, a.Z, q.X, q.Y, q.Z, foe.pos.X, foe.pos.Z) end
		if touch then
			met = true
			if opens(k) then table.insert(windows, string.format("[%d,%d]", #frames - 9, #frames - 1)) end
			if SCENE == "spam" and k == #list then due = i + 12 end
			local parried = SCENE == "fail" or SCENE == "spam" and k == #list
			local stop = parried and FEEL.HitStop.parry or m.stop
			for _ = 1, stop do
				if #boxes > 0 then table.insert(boxes, (string.gsub(boxes[#boxes], "^%[%d+", "[" .. #frames))) end
				rec()
			end
			if not parried then
				foe:react(m.react or "stagger", m.react == "knockdown" and 0.9 or 0.4)
				if list[k].ribs then foe.clip = ribs(foe.clip) end
				local shove = list[k].shove
				if shove then away, backs = shove[1] * 0.18, shove[2] elseif m.stop > 3 then away = 0.12 end
			end
		end
	end
end
-- blows that never reached him are told on the first line of the marks
if io_note then table.insert(marks, 1, string.format("[0,\"MISSED %s\"]", io_note)) end
local xs = {} for i = 0, c.N do local q = {} for k, v in ipairs(c.F[i].x) do q[k] = string.format("%.4g", v) end xs[i + 1] = "[" .. table.concat(q, ",") .. "]" end
print(string.format('{"x":[' .. table.concat(xs, ",") .. '],"weapon":"%s","off":"%s","kind":"%s","two":true,"boxes":[' .. table.concat(boxes, ",") .. '],"parry":[' .. table.concat(windows, ",") .. '],"server":[' .. table.concat((function() local o = {} for q = 1, #list do o[q] = said[q] and string.format("%.2f", said[q]) or "null" end return o end)(), ",") .. '],"props":[],"stills":[%s],"holds":[%s],"marks":[%s],"cams":[%s],"frames":[%s],"foe":{"weapon":"%s","off":"","frames":[%s]}}', b.wdef.Model, b.wdef.OffHand and b.wdef.OffHand.Model or "", b.wdef.OffHand and b.wdef.OffHand.Kind or "", table.concat(stills, ","), table.concat(holds, ","), table.concat(marks, ","), table.concat(cams, ","), table.concat(frames, ","), foe.wdef.Model, table.concat(other, ",")))

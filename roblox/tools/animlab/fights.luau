-- One weapon, one way of fighting: the first three (numbers: WEAPON-STYLES-first-three-v1, revision 2), choreographed with choreo.luau
-- and played against someone with a sword. ARGS: weapon, scene ("chain" | "heavy" | "crit" | "fail" | "poses"), the other's weapon.
-- Nothing here is read by the game.
--!nocheck
local WHAT, SCENE, OTHER = ARGS[1], ARGS[2], ARGS[3] or "Sword"
local KIN, CLIPS, SETS, FEEL = require({ __mod = "Kinematics" }), require({ __mod = "Clips" }), require({ __mod = "Movesets" }), require({ __mod = "AnimConfig" }).Feel
local V3 = Vector3.new
local W = {}

------------------------------------------------------------------- GREATSWORD
do
	local OVER = { h = { 0.12, 2.65, -0.45 }, d = { 0.02, 1, 0.22 }, W = { 13, 0, 0 }, R = { 4, 0, 0 }, s = 0.06, e = { 0.75, 0.25, -0.3 }, le = { 0.75, 0.25, -0.3 } }
	local DOWN = { h = { 0.08, 0.45, -1.75 }, d = { 0, 0.02, -1 }, W = { -20, 4, 0 }, R = { -8, 0, 0 }, s = 0.62, e = { 0.4, -0.7, -0.3 }, le = { 0.4, -0.7, -0.3 } }
	local SPENT = { h = { 0.06, -0.15, -1.5 }, d = { 0, -0.27, -1 }, W = { -30, 5, 0 }, R = { -11, 0, 0 }, s = 0.95 }
	W.Greatsword = {
		gap = 6.4, near = 4.5, feet = { R = { 0.8, 0.35 }, L = { -0.75, -0.35 } },
		guard = { h = { 0.62, 1.0, -1.15 }, d = { 0.42, 0.84, 0.42 }, W = { 0, -14, 0 }, R = { 0, -6, 0 }, s = 0.12, e = { 0.6, -0.6, 0 }, le = { 0.3, -0.7, -0.4 } },
		chain = {
			{ id = "1 Sweep", travel = 18, hold = 12, active = 5, rec = 28, rest = 10, go = 2.4,
				pause = { h = { 1.5, 0.72, 0.42 }, d = { 0.9, 0.12, 0.5 }, W = { 6, -48, 0 }, R = { 2, -30, 0 }, s = 0.42, e = { 0.55, -0.5, 0.4 }, le = { 0.2, -0.6, -0.6 } },
				hit = { h = { 0.25, 0.5, -1.7 }, d = { 0.08, 0.02, -1 }, W = { -8, 8, 0 }, R = { -3, 2, 0 }, s = 0.6 },
				follow = { h = { -1.05, 0.55, -1.6 }, d = { -0.97, 0.06, -0.1 }, W = { -8, 44, 0 }, R = { -3, 22, 0 }, s = 0.55 },
				out = { h = { -1.35, 0.72, -1.2 }, d = { -0.92, 0.14, 0.2 }, W = { -2, 48, 0 }, R = { 0, 24, 0 }, s = 0.34 },
				feet = { { "R", 2, 13, 0.95, 0.75 }, { "L", 28, 33, -0.75, -1.15, 0.22 }, { "R", 42, 54, 0.85, 0.85 } } },
			{ id = "2 Return", travel = 9, hold = 7, active = 6, rec = 22, rest = 6, go = 1.4,
				pause = { h = { -1.6, 0.85, -0.85 }, d = { -0.9, 0.16, 0.34 }, W = { 4, 52, 0 }, R = { 2, 34, 0 }, s = 0.4, e = { 0.3, -0.5, -0.7 }, le = { 0.6, -0.4, 0.4 } },
				hit = { h = { 0.1, 0.5, -1.72 }, d = { -0.05, 0, -1 }, W = { -8, -4, 0 }, R = { -3, 0, 0 }, s = 0.6 },
				follow = { h = { 1.3, 0.35, -1.4 }, d = { 0.96, -0.12, -0.12 }, W = { -9, -34, 0 }, R = { -3, -20, 0 }, s = 0.58 },
				out = { h = { 1.6, 0.05, -0.9 }, d = { 0.92, -0.35, 0.08 }, W = { -4, -36, -6 }, R = { 0, -22, 0 }, s = 0.5, e = { 0.6, -0.6, 0.2 } },
				feet = { { "R", 14, 19, 0.8, -1.15, 0.22 }, { "L", 26, 38, -0.8, 0.6 } } },
			{ id = "3 Rising", travel = 7, hold = 6, active = 5, rec = 22, rest = 7, go = 1.2,
				pause = { h = { 1.5, -0.22, -0.3 }, d = { 0.86, -0.5, 0.2 }, W = { -6, -34, 14 }, R = { 0, -22, 6 }, s = 0.66, e = { 0.6, -0.6, 0.3 }, le = { 0.3, 0.1, -0.7 } },
				hit = { h = { 0.3, 0.55, -1.72 }, d = { 0.08, 0.1, -1 }, W = { -4, 4, 0 }, R = { -2, 0, 0 }, s = 0.45 },
				follow = { h = { -0.55, 1.75, -1.1 }, d = { -0.55, 0.8, 0.0 }, W = { 8, 32, 0 }, R = { 3, 16, 0 }, s = 0.15, e = { 0.4, -0.5, -0.6 } },
				out = { h = { -0.3, 2.05, -0.85 }, d = { -0.35, 0.95, 0.1 }, W = { 8, 18, 0 }, R = { 3, 8, 0 }, s = 0.12 },
				feet = { { "L", 12, 17, -0.75, -1.1, 0.22 }, { "R", 24, 36, 0.8, 0.6 } } },
			{ id = "4 Fall", travel = 12, hold = 10, active = 7, rec = 44, rest = 12, go = 1.5, stop = 6, react = "knockdown",
				pause = OVER, hit = DOWN, follow = SPENT,
				feet = { { "R", 21, 26, 0.7, -1.3, 0.34 }, { "R", 48, 62, 0.8, 0.35 } } },
		},
		heavy = { { id = "Heavy Pendulum", travel = 18, hold = 14, active = 8, rec = 38, rest = 10, go = 2.4, at = 0.55, stop = 6, react = "knockdown",
			pause = { h = { 0.5, 2.4, 0.45 }, d = { -0.6, -0.5, 0.68 }, W = { 15, -26, 0 }, R = { 5, -16, 0 }, s = 0.36, e = { 0.85, 0.45, -0.1 }, le = { 0.85, 0.5, -0.4 } },
			mid = { { 1.6, { h = { 1.35, 1.55, 0.05 }, d = { 0.75, 0.25, 0.65 }, e = { 0.7, 0, 0 } } } },
			hit = { h = { 0.3, 0.5, -1.72 }, d = { 0.12, 0, -1 }, W = { -14, 12, 0 }, R = { -6, 4, 0 }, s = 0.75, e = { 0.4, -0.7, -0.3 }, le = { 0.4, -0.7, -0.3 } },
			follow = { h = { -1.1, 0.25, -1.6 }, d = { -0.97, -0.12, -0.08 }, W = { -16, 48, 0 }, R = { -5, 26, 0 }, s = 0.78 },
			feet = { { "R", 2, 14, 0.9, 0.95 }, { "L", 30, 36, -0.75, -1.4, 0.26 }, { "R", 44, 54, 0.8, 0.35 }, { "L", 56, 69, -0.75, -0.35 } } } },
		crit = { { id = "Critical Mowing circle", travel = 20, hold = 20, active = 14, rec = 7, rest = 0, at = 0.16, stop = 4, path = { { 2, 0, 0, 0 }, { 17, 1.9, 0, 0 }, { 39, 1.9, 0, 0 }, { 55, 0.8, 1.7, 360 } },
			pause = { h = { 1.42, -0.1, 0.85 }, d = { 0.86, 0.03, 0.52 }, W = { -14, -56, -4 }, R = { -4, -62, 0 }, s = 0.98, e = { 0.55, -0.5, 0.4 }, le = { 0.2, -0.7, -0.6 } },
			hit = { h = { 1.0, 0.45, -1.35 }, d = { 0.8, 0.02, -0.65 }, W = { -6, -8, 0 }, R = { -3, -6, 0 }, s = 0.7 },
			follow = { h = { 0.5, 0.9, -1.5 }, d = { 0.35, 0.45, -0.85 }, W = { -2, 4, 0 }, R = { 0, 0, 0 }, s = 0.4 },
			out = { h = { 0.2, 1.8, -0.95 }, d = { 0.08, 0.98, -0.2 }, W = { 8, 2, 0 }, R = { 3, 0, 0 }, s = 0.15 },
			feet = { { "R", 2, 10, 0.75, 1.15 }, { "L", 8, 17, -0.45, -0.75 }, { "R", 40, 46, 0.95, -0.35, 0.16 }, { "L", 45, 51, -0.95, 0.3, 0.16 }, { "R", 50, 56, 0.85, 0.15, 0.16 }, { "L", 54, 59, -0.8, 0.05, 0.14 } } },
			{ id = "Critical Fall", travel = 6, hold = 10, active = 6, rec = 46, rest = 12, go = 0.8, stop = 8, react = "knockdown",
				pause = OVER, hit = DOWN, follow = SPENT, feet = { { "R", 15, 19, 0.7, -1.3, 0.3 }, { "R", 48, 62, 0.8, 0.35 } } } },
	}
end

----------------------------------------------------------------------- KATANA
do
	local G = { h = { 0.2, 0.62, -1.42 }, d = { 0.02, 0.5, -0.86 }, W = { 0, -5, 0 }, R = { 0, 0, 0 }, s = 0.06, e = { 0.3, -0.8, 0 }, le = { 0.3, -0.8, 0 } }
	W.Katana = {
		gap = 5.8, near = 3.9, feet = { R = { 0.5, -0.3 }, L = { -0.5, 0.55 } }, guard = G,
		chain = {
			{ id = "1 Kesa", travel = 11, hold = 10, active = 3, rec = 20, rest = 7, settle = 5, go = 2.2,
				pause = { h = { 0.95, 1.5, -0.35 }, d = { 0.3, 0.82, 0.5 }, W = { 6, -26, 0 }, R = { 2, -10, 0 }, s = 0.2, e = { 0.85, -0.1, 0.1 }, le = { 0.2, -0.6, -0.7 } },
				hit = { h = { 0.2, 0.7, -1.78 }, d = { -0.02, 0.18, -1 }, W = { -10, 8, 0 }, R = { -4, 4, 0 }, s = 0.4, e = { 0.4, -0.7, -0.2 }, le = { 0.4, -0.7, -0.2 } },
				follow = { h = { -0.55, -0.1, -1.4 }, d = { -0.62, -0.38, -0.68 }, W = { -16, 26, 0 }, R = { -5, 12, 0 }, s = 0.45 },
				feet = { { "R", 20, 23.5, 0.5, -1.05, 0.2 }, { "L", 32, 40, -0.5, 0.55 }, { "R", 33, 41, 0.5, -0.3 } } },
			{ id = "2 Return", travel = 7, hold = 6, active = 3, rec = 15, rest = 5, settle = 4, go = 1,
				pause = { h = { -1.18, 0.95, -0.72 }, d = { -0.84, 0.24, 0.48 }, W = { 2, 40, 0 }, R = { 0, 20, 0 }, s = 0.28, e = { 0.2, -0.3, -0.8 }, le = { 0.9, 0, 0.1 } },
				hit = { h = { 0.0, 0.72, -1.78 }, d = { -0.02, 0.12, -1 }, W = { -6, 2, 0 }, R = { -3, 0, 0 }, s = 0.4, e = { 0.4, -0.7, -0.2 }, le = { 0.4, -0.7, -0.2 } },
				follow = { h = { 0.95, 1.2, -1.15 }, d = { 0.78, 0.5, -0.3 }, W = { 2, -26, 0 }, R = { 0, -10, 0 }, s = 0.26 },
				feet = { { "R", 12, 15.5, 0.5, -0.95, 0.18 }, { "L", 22, 28, -0.5, 0.55 }, { "R", 23, 29, 0.5, -0.3 } } },
			{ id = "3 Flat", travel = 7, hold = 6, active = 4, rec = 15, rest = 5, settle = 4, go = 1,
				pause = { h = { 1.45, 0.92, -0.18 }, d = { 0.88, 0.06, 0.46 }, W = { 2, -40, 0 }, R = { 0, -18, 0 }, s = 0.4, e = { 0.8, 0.05, 0.35 }, le = { 0.2, -0.5, -0.7 } },
				hit = { h = { 0.15, 0.55, -1.78 }, d = { 0.04, 0, -1 }, W = { -8, 6, 0 }, R = { -3, 2, 0 }, s = 0.6, e = { 0.4, -0.7, -0.2 }, le = { 0.4, -0.7, -0.2 } },
				follow = { h = { -0.98, 0.5, -1.2 }, d = { -0.95, 0.02, -0.1 }, W = { -8, 38, 0 }, R = { -3, 16, 0 }, s = 0.58 },
				feet = { { "L", 12, 16, -0.55, -0.95, 0.18 }, { "L", 23, 31, -0.5, 0.55 } } },
			{ id = "4 Thrust", travel = 7, hold = 6, active = 3, rec = 15, rest = 5, settle = 4, go = 1.1, blade = false, at = 0.7,
				pause = { h = { 1.0, 1.5, -0.4 }, d = { -0.2, 0.02, -1 }, W = { 6, -34, 0 }, R = { 2, -14, 0 }, s = 0.22, e = { 0.95, 0.2, 0.1 }, le = { 0.9, 0.1, -0.5 } },
				hit = { h = { 0.1, 0.95, -1.95 }, d = { -0.03, 0.0, -1 }, W = { -12, 14, 0 }, R = { -6, 4, 0 }, s = 0.55, e = { 0.4, -0.7, -0.2 }, le = { 0.4, -0.7, -0.2 } },
				follow = { h = { 0.08, 0.95, -2.0 }, d = { -0.03, 0.0, -1 }, W = { -14, 18, 0 }, R = { -7, 6, 0 }, s = 0.6 },
				feet = { { "R", 12, 15.5, 0.45, -1.2, 0.2 }, { "R", 22, 30, 0.5, -0.3 } } },
			{ id = "5 Draw", travel = 12, hold = 10, active = 5, rec = 40, rest = 10, path = { { 0, 0, 0, 0 }, { 10, -1.5, 0, -8 }, { 21, -1.5, 0, -8 }, { 26.5, -1.2, 0.5, 0 } }, stop = 6, react = "knockdown", at = 0.6,
				mid = { { 1.6, { h = { -0.15, 0.3, -1.5 }, d = { -0.96, -0.02, -0.15 }, W = { -14, 22, 4 } } } },
				via = { { 4, { h = { 0.2, 1.05, -1.15 }, d = { -0.75, 0.55, 0.1 }, W = { -2, 10, 0 }, R = { 0, 0, 0 } } } },
				sheath = { { 0, 0, 2.2 }, { 4, 0, 2.2 }, { 8, 1, 1.5 }, { 11.5, 1, 0.05 }, { 21.4, 1, 0.05 }, { 22.8, 1, 1.6 }, { 23.4, 0, 2.6 }, { 60, 0, 2.6 } },
				pause = { h = { -0.6, -0.2, -0.95 }, d = { -0.75, -0.45, 0.5 }, W = { -20, 46, 10 }, R = { -6, -30, 0 }, s = 0.86, e = { 0.95, -0.25, -0.2 }, le = { 0.8, -0.5, 0.2 } },
				hit = { h = { 0.3, 0.62, -1.78 }, d = { -0.05, 0.04, -1 }, W = { -12, -14, 0 }, R = { -5, -20, 0 }, s = 0.9, e = { 0.5, -0.6, 0 } },
				follow = { h = { 1.65, 0.8, -0.85 }, d = { 0.95, 0.08, -0.15 }, W = { -9, -34, 0 }, R = { -4, -28, 0 }, s = 0.86, lw = { 1, 0, 0 }, l = { -1.75, 0.0, -0.2 } },
				after = { { 24, { h = { 1.2, 0.2, -0.9 }, d = { 0.75, -0.3, -0.5 }, W = { -4, -20, 0 }, R = { 0, -12, 0 }, s = 0.4, l = { -1.4, 0.35, -1.5 }, lw = { 0.95, 0, 0 } } } },
				out = { h = G.h, d = G.d, W = G.W, R = G.R, s = 0.06, e = G.e, le = G.le, lw = { 0, 0, 0 } },
				feet = { { "L", 0, 6, -0.6, 0.95 }, { "R", 4, 11, 0.5, -0.5 }, { "R", 20, 24.5, 0.5, -1.5, 0.2 }, { "R", 42, 58, 0.5, -0.3 }, { "L", 40, 56, -0.5, 0.55 } } },
		},
		heavy = { { id = "Heavy Jodan", travel = 15, hold = 13, active = 5, rec = 30, rest = 10, go = 2.4, stop = 6, react = "knockdown",
			pause = { h = { 0.1, 2.6, -0.2 }, d = { 0.05, 0.72, 0.69 }, W = { 14, 0, 0 }, R = { 5, 0, 0 }, s = 0.12, e = { 1.0, 0.35, 0 }, le = { 1.0, 0.35, 0 } },
			hit = { h = { 0.08, 0.6, -1.8 }, d = { 0, 0.08, -1 }, W = { -18, 2, 0 }, R = { -7, 0, 0 }, s = 0.62, e = { 0.4, -0.7, -0.2 }, le = { 0.4, -0.7, -0.2 } },
			follow = { h = { 0.05, -0.05, -1.55 }, d = { 0, -0.3, -1 }, W = { -26, 3, 0 }, R = { -9, 0, 0 }, s = 0.85 },
			feet = { { "L", 2, 12, -0.5, 0.95 }, { "R", 27, 31.5, 0.5, -1.4, 0.34 }, { "R", 46, 58, 0.5, -0.3 }, { "L", 46, 58, -0.5, 0.55 } } } },
		crit = { { id = "Critical The draw", travel = 22, hold = 22, active = 5, rec = 40, rest = 12, free = true, stop = 8, react = "knockdown", at = 0.55,
			mid = { { 1.5, { h = { -0.15, 0.3, -1.5 }, d = { -0.96, -0.02, -0.15 }, W = { -14, 22, 4 } } } },
			path = { { 3, 0, 0, 0 }, { 19, -2.6, 0, -6 }, { 43.4, -2.6, 0, -6 }, { 51.5, -2.0, 9.8, 0 }, { 56, -2.0, 10.4, 0 } },
			via = { { 6, { h = { 0.25, 1.15, -1.15 }, d = { -0.75, 0.6, 0.1 }, W = { -2, 14, 0 }, R = { 0, 0, 0 }, s = 0.3 } }, { 11, { h = { -0.3, 0.4, -1.2 }, d = { -0.8, -0.1, 0.55 } } } },
			sheath = { { 0, 0, 2.2 }, { 8, 0, 2.2 }, { 12, 1, 1.9 }, { 20, 1, 0.0 }, { 21, 1, 0, 0 }, { 24, 1, 0, 1 }, { 42, 1, 0, 1 }, { 43.4, 1, 0.05, 0 }, { 44.7, 1, 1.6, 0 }, { 45.4, 0, 2.6, 0 }, { 80, 0, 2.6, 0 } },
			pause = { h = { -0.6, -0.2, -0.95 }, d = { -0.75, -0.45, 0.5 }, W = { -22, 48, 12 }, R = { -8, -40, 0 }, s = 1.02, e = { 1.0, 0.05, -0.1 }, le = { 0.8, -0.5, 0.2 } },
			hit = { h = { 0.95, 0.6, -1.55 }, d = { 0.8, 0.04, -0.6 }, W = { -14, -14, 0 }, R = { -8, -20, 0 }, s = 0.95, e = { 0.5, -0.6, 0 } },
			follow = { h = { 1.72, 0.75, -0.6 }, d = { 0.92, 0.06, 0.3 }, W = { -14, -34, 0 }, R = { -6, -30, 0 }, s = 0.92, lw = { 1, 0, 0 }, l = { -1.75, 0.0, -0.2 }, look = 0 },
			after = { { 18, { h = { 1.45, 0.1, -0.75 }, d = { 0.6, -0.45, -0.6 }, W = { -6, -18, 0 }, R = { -2, -14, 0 }, s = 0.6 } }, { 23, { h = { 1.4, 0.05, -0.8 }, d = { 0.55, -0.5, -0.6 }, W = { -6, -16, 0 } } } },
			out = { h = { 1.35, 0.0, -0.8 }, d = { 0.45, -0.4, -0.8 }, W = { 0, -10, 0 }, R = { 0, -8, 0 }, s = 0.1 },
			feet = { { "L", 3, 12, -0.7, 0.7, 0.2 }, { "R", 9, 19, 0.55, -0.6, 0.2 }, { "R", 43, 48.5, 0.5, -1.4, 0.3 }, { "L", 45, 51, -0.6, 1.2, 0.2 }, { "L", 66, 82, -0.5, 0.45 }, { "R", 68, 84, 0.5, -0.3 } } } },
	}
end

----------------------------------------------------------------------- DAGGER
do
	local G = { h = { 1.25, 0.1, -1.05 }, d = { -0.1, 0.32, -0.93 }, l = { -0.75, 0.55, -1.6 }, W = { -10, 8, 0 }, R = { -2, -14, 0 }, s = 0.36, e = { 0.5, -0.8, 0.2 } }
	W.Dagger = {
		gap = 4.4, near = 2.9, feet = { R = { 0.55, 0.55 }, L = { -0.5, -0.45 } }, guard = G,
		chain = {
			{ id = "1 Stab", travel = 8, hold = 7, active = 3, rec = 15, rest = 5, go = 1.4, blade = false, path = { { 0, 0, 0, 0 }, { 7, 0.55, 0, 6 }, { 14, 0.55, 0, 6 }, { 18, 0.1, 1.4, 0 } },
				pause = { h = { 1.95, 0.98, 0.1 }, d = { -0.2, 0.02, -1 }, l = { -0.35, 0.75, -1.95 }, W = { -8, -24, -6 }, R = { -4, -22, 0 }, s = 0.72, e = { 0.95, 0.1, 0.45 } },
				hit = { h = { 0.3, 0.6, -2.0 }, d = { 0, 0.03, -1 }, l = { -1.2, 0.35, -0.5 }, W = { -16, 26, 0 }, R = { -7, 0, 0 }, s = 0.72, e = { 0.45, -0.6, -0.4 } },
				follow = { h = { 0.25, 0.6, -2.08 }, d = { 0, 0.03, -1 }, l = { -1.3, 0.3, -0.25 }, W = { -18, 30, 0 }, R = { -8, 2, 0 }, s = 0.74 },
				feet = { { "R", 0, 7, 0.65, 0.5, 0.14 }, { "L", 14, 17, -0.45, -0.95, 0.16 }, { "R", 20, 28, 0.55, 0.55, 0.14 } } },
			{ id = "2 Backhand", travel = 7, hold = 5, active = 3, rec = 12, rest = 4, path = { { 0, 0, 0, 0 }, { 6, -0.95, 0, -6 }, { 11, -0.95, 0, -6 }, { 15, -0.25, 0.1, 0 } },
				pause = { h = { -1.35, 1.35, -0.75 }, d = { -0.72, 0.6, 0.2 }, l = { -1.15, -0.45, -0.75 }, W = { -4, 34, 10 }, R = { -3, 14, 4 }, s = 0.5, e = { 0.0, 0.1, -0.95 } },
				hit = { h = { 0.3, 0.72, -1.9 }, d = { -0.05, 0.03, -1 }, l = { -1.4, 0.1, -0.2 }, W = { -10, -6, 0 }, R = { -5, 0, 0 }, s = 0.58, e = { 0.45, -0.6, -0.3 } },
				follow = { h = { 1.8, 0.6, -1.05 }, d = { 0.9, 0.05, -0.35 }, l = { -1.4, 0.35, 0.1 }, W = { -8, -32, 0 }, R = { -4, -16, 0 }, s = 0.55, e = { 0.6, -0.5, 0.1 } },
				feet = { { "L", 0, 5, -0.5, -0.5, 0.12 }, { "R", 1, 6.5, 0.55, 0.55, 0.12 }, { "L", 11, 14.5, -0.45, -0.85, 0.12 }, { "R", 17, 23, 0.55, 0.55, 0.1 } } },
			{ id = "3 Rising stab", travel = 7, hold = 5, active = 3, rec = 13, rest = 4, path = { { 0, 0, 0, 0 }, { 6, 1.2, 0, 8 }, { 11, 1.2, 0, 8 }, { 15, 0.4, 0.1, 0 } }, blade = false,
				pause = { h = { 1.9, -0.45, 0.35 }, d = { 0.35, 0.1, -0.93 }, l = { -1.95, 0.2, -0.55 }, W = { -26, -22, 0 }, R = { -10, -18, 0 }, s = 1.05, e = { 0.7, -0.7, 0.4 } },
				hit = { h = { 0.35, 0.95, -1.85 }, d = { -0.08, 0.72, -0.7 }, l = { -1.4, 0.1, -0.1 }, W = { -6, 20, 0 }, R = { -5, 0, 0 }, s = 0.42, e = { 0.45, -0.7, -0.3 } },
				follow = { h = { 0.3, 1.4, -1.8 }, d = { -0.08, 0.78, -0.62 }, l = { -1.35, 0.05, 0.1 }, W = { 0, 26, 0 }, R = { -2, 2, 0 }, s = 0.2 },
				feet = { { "R", 0, 5, 0.65, 0.5, 0.12 }, { "L", 1, 6.5, -0.5, -0.5, 0.12 }, { "L", 11, 14.5, -0.45, -0.85, 0.12 }, { "R", 17, 23, 0.55, 0.55, 0.1 } } },
			{ id = "4 Push kick", travel = 10, hold = 8, active = 4, rec = 30, rest = 6, go = 0.2, stop = 6, react = "knockdown", blade = false, kick = true,
				pause = { h = { 1.75, 0.75, 0.75 }, d = { 0.35, 0.65, -0.65 }, l = { -1.0, 0.95, -1.45 }, W = { 6, -12, 0 }, R = { 6, 14, 0 }, s = 0.12, e = { 0.7, -0.3, 0.6 } },
				hit = { h = { 1.85, 0.5, 0.75 }, d = { 0.5, 0.5, -0.7 }, l = { -1.5, 0.5, -0.8 }, W = { 14, -8, 0 }, R = { 14, 10, 0 }, s = 0.1 },
				follow = { h = { 1.85, 0.5, 0.7 }, d = { 0.5, 0.5, -0.7 }, l = { -1.5, 0.5, -0.8 }, W = { 14, -8, 0 }, R = { 14, 10, 0 }, s = 0.1 },
				lift = { { 0, 0.55, -2.75, 0.5, 0, 0 }, { 2, 0.55, -2.75, 0.5, 0, 0 }, { 9, 0.45, -1.35, -1.0, 1, -35 }, { 17.6, 0.45, -1.3, -0.95, 1, -40 }, { 20, 0.2, -0.65, -1.75, 1, -80 }, { 27, 0.2, -0.65, -1.72, 1, -80 }, { 33, 0.4, -1.6, -1.0, 1, -30 }, { 40, 0.5, -2.75, -0.6, 0, 0 } },
				feet = { { "R", 34, 40, 0.5, -0.6, 0 }, { "R", 42, 51, 0.55, 0.55, 0.14 }, { "L", 1, 6, -0.3, 0.05, 0.12 }, { "L", 40, 48, -0.5, -0.45, 0.12 } } },
		},
		heavy = { { id = "Heavy Thrust", travel = 14, hold = 12, active = 4, rec = 26, rest = 10, go = 1.4, stop = 6, react = "stagger", blade = false,
			pause = { h = { 1.35, 1.95, 0.05 }, d = { 0.1, -0.82, -0.55 }, l = { -1.9, 0.75, -0.75 }, W = { 14, -30, 0 }, R = { 6, -16, 0 }, s = 0.42, e = { 0.95, 0.4, 0.15 } },
			hit = { h = { 0.35, 0.95, -1.85 }, d = { 0, -0.6, -0.8 }, l = { -1.4, 0.2, -0.1 }, W = { -20, 26, 0 }, R = { -8, 2, 0 }, s = 0.7, e = { 0.6, -0.3, -0.5 } },
			follow = { h = { 0.3, 0.45, -1.85 }, d = { 0, -0.7, -0.7 }, l = { -1.4, 0.1, 0.1 }, W = { -28, 32, 0 }, R = { -10, 4, 0 }, s = 0.85 },
			feet = { { "R", 1, 11, 0.6, 1.0, 0.16 }, { "L", 25, 28.5, -0.45, -1.1, 0.18 }, { "R", 42, 54, 0.55, 0.55 }, { "L", 44, 55, -0.5, -0.45, 0.12 } } } },
		crit = { { id = "Critical Slip", travel = 18, hold = 18, active = 4, rec = 6, rest = 0, free = true, stop = 3, blade = false, settle = 0.5,
			path = { { 1, 0, 0, 0 }, { 9, -1.9, 1.3, -24 }, { 17, -3.15, 3.9, -78 }, { 35, -3.15, 3.9, -78 }, { 38, -2.75, 4.0, -82 } },
			pause = { h = { 1.6, -0.3, 0.5 }, d = { -0.12, 0.12, -1 }, l = { -0.5, 0.95, -1.75 }, W = { -14, -24, 0 }, R = { -5, -24, 0 }, s = 0.78, e = { 0.7, -0.6, 0.5 } },
			hit = { h = { 0.25, 0.35, -1.95 }, d = { 0, 0.18, -1 }, l = { -0.75, 0.9, -1.5 }, W = { -14, 22, 0 }, R = { -6, 0, 0 }, s = 0.7, e = { 0.45, -0.7, -0.2 } },
			follow = { h = { 0.25, 0.38, -1.95 }, d = { 0, 0.18, -1 }, W = { -14, 22, 0 }, R = { -6, 0, 0 }, s = 0.7 },
			out = { h = { 1.2, 0.0, -0.6 }, d = { -0.05, 0.15, -1 }, l = { -0.6, 0.95, -1.6 }, W = { -14, -8, 0 }, R = { -5, -12, 0 }, s = 0.74 },
			feet = { { "L", 1, 8, -0.6, -0.4, 0.16 }, { "R", 6, 13, 0.4, -0.6, 0.16 }, { "L", 11, 17, -0.5, -0.55, 0.16 }, { "R", 12, 17.8, 0.6, 0.6, 0.14 } } },
			{ id = "Critical Stick", travel = 0.5, hold = 0.5, active = 4, rec = 36, rest = 12, free = true, go = 0.2, stop = 8, react = "stagger", blade = false,
				pause = { h = { 1.2, 0.0, -0.6 }, d = { -0.05, 0.15, -1 }, W = { -14, -8, 0 }, R = { -5, -12, 0 }, s = 0.74 },
				hit = { h = { 0.15, 0.6, -2.0 }, d = { 0, 0.28, -1 }, l = { -0.95, 0.8, -1.2 }, W = { -14, 32, 0 }, R = { -7, 6, 0 }, s = 0.6, e = { 0.45, -0.7, -0.3 } },
				follow = { h = { 0.12, 0.66, -2.05 }, d = { 0, 0.3, -1 }, l = { -1.0, 0.7, -1.1 }, W = { -14, 34, 0 }, R = { -8, 8, 0 }, s = 0.58 },
				feet = {} } },
	}
end

---------------------------------------------------------------------- the scene
local w = W[WHAT]
local c = Choreo.new(WHAT, w.guard, w.feet)
local GAP = w.gap
c.foe, c.near = GAP, w.near
c.t = 30
local list = SCENE == "fail" and w.crit or w[SCENE == "poses" and "chain" or SCENE]
if SCENE == "poses" then list = table.clone(list) for _, k in ipairs({ "heavy", "crit" }) do for _, m in ipairs(w[k]) do table.insert(list, m) end end end
for _, m in ipairs(list) do
	if SCENE == "fail" and m ~= list[1] then break end
	c:move(m)
end
if ARGS[4] == "check" then CHECK = {} end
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
local frames, other, marks, cams, stills, holds = {}, {}, {}, {}, {}, {}
local function rec()
	table.insert(frames, b:record()) table.insert(other, foe:record())
	table.insert(cams, string.format("[%.3f,%.3f,%.3f,%.4f]", b.pos.X, 4.5, b.pos.Z, 0))
end
local k, met = 0, true
local away = 0
for i = 0, c.N do
	local m = c.marks[k + 1]
	if m and i >= m[1] then
		k += 1 met = false
		table.insert(marks, string.format('[%d,"%s"]', #frames, m[2]))
		c.marks[k].out = #frames
	end
	m = c.marks[k]
	if m and SCENE == "fail" and m.H - 5 == math.floor(i) then foe:play(SETS.parryClip(foe.set), nil, 3) end
	local g0 = b.grip.CFrame
	c:show(b, i)
	foe:step(1 / 60)
	if away > 0 then foe.pos += V3(0, 0, -away) away *= 0.82 if away < 0.004 then away = 0 end end
	rec()
	if m and i == math.ceil(m.P) and m.H - m.P > 2 then table.insert(holds, string.format("[%d,%d]", #frames - 1, #frames - 1 + math.floor(m.H - m.P))) end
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
			local stop = SCENE == "fail" and FEEL.HitStop.parry or m.stop
			for _ = 1, stop do rec() end
			if SCENE == "fail" then
				-- parried: the blade is thrown back the way it came and he stands open
				b.fail = i
				break
			end
			foe:react(m.react or "stagger", m.react == "knockdown" and 0.9 or 0.4)
			if m.stop > 3 then away = 0.12 end
		end
	end
end
if b.fail then
	-- back from the contact into the open stagger of the game
	local from = c.F[b.fail]
	b.shown = c:angles(b.fail)
	b.blend = { out = b.shown, last = {}, off = {}, vel = {}, ex = { from.roll, 0, from.drop }, exLast = { from.roll, 0, from.drop }, exOff = { 0, 0, 0 }, exVel = { 0, 0, 0 }, t = 0 }
	for key, v in pairs(b.shown) do b.blend.last[key] = table.clone(v) end
	local _, ry = from.root:ToEulerAnglesYXZ()
	b.head, b.pos = ry, V3(from.root.X, 3, from.root.Z)
	b:react("stagger", 0.9)
	local turned = ry
	for i = 1, 90 do
		if WHAT == "Greatsword" then b.head = turned * (1 - math.min(1, i / 16)) ^ 2 end -- thrown out of his turn, back to the other
		b:step(1 / 60) foe:step(1 / 60) rec() end
end
-- blows that never reached him are told on the first line of the marks
if io_note then table.insert(marks, 1, string.format("[0,\"MISSED %s\"]", io_note)) end
print(string.format('{"weapon":"%s","off":"%s","kind":"%s","two":true,"props":[],"stills":[%s],"holds":[%s],"marks":[%s],"cams":[%s],"frames":[%s],"foe":{"weapon":"%s","off":"","frames":[%s]}}', b.wdef.Model, b.wdef.OffHand and b.wdef.OffHand.Model or "", b.wdef.OffHand and b.wdef.OffHand.Kind or "", table.concat(stills, ","), table.concat(holds, ","), table.concat(marks, ","), table.concat(cams, ","), table.concat(frames, ","), foe.wdef.Model, table.concat(other, ",")))

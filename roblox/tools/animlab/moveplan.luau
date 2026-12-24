-- The dashes and parkour moves, drawn as keys. Read by moves_author.luau, which solves the limbs and writes
-- src/shared/MoveBank.lua (see moves_bake.py).
--
-- A move: frames (60 a second), loop, full (owns the whole body) or feet = true (only hips, chest and the spots of the
-- feet; the arms stay with the combat stance), travel(u) = how far the root has gone since the start {x, y, z},
-- floor = false in the air, edge = true over an obstacle, keys.
--   grip = true: a hand with a blade keeps the grip it began with from key to key,
-- A key: u = 0..1, R W N = hips, chest and neck in degrees; y = sink in studs, or "g": as low as the floor allows.
--   rf / lf  a foot, one of  { h = {x,y,z}, k = deg, a = {x,y,z} } joint angles,
--            { x, z, toe = deg, up = studs } on the floor in root space, { hold = true, toe = } where it stood in the key before,
--            { at = {x,y,z}, sole = {x,y,z} } anywhere, the sole's normal (away from the ground) given
--   r / l    a hand { x, y, z, dir = blade direction, fing = finger direction of an empty hand, sp = "W" (chest space; flat = true: only the spot) or nil (root),
--            pad = true (leaning on it), hold = true } ; the spot is the end of the fist ; r1 / l1 the same when that hand holds a blade and does something else then.
--   A left arm with a shield follows l2, or l where there is none, with the shield kept clear of the body.
-- Signs: R.x < 0 leans forward, y > 0 turns left, z > 0 tips the head to the left; the root stands 3 above the floor.
local CURVE = require({ __mod = "AnimConfig" }).Dash.Curve
local TR = require({ __mod = "Clips" }).track
local function dash(x, z) return function(u) local d = TR(CURVE, u) return { x * d, 0, z * d } end end
local P = {}

---------------------------------------------------------------- dashes
local HUGR, HUGL = { 0.95, -0.15, -1.2, sp = "W", dir = { 1, 0, 0 }, fing = { -0.6, -0.7, -0.3 } }, { -0.95, -0.15, -1.2, sp = "W", dir = { -1, 0, 0 }, fing = { 0.6, -0.7, -0.3 } }
P.roll = { frames = 26, full = true, travel = dash(0, -16), keys = {
	{ u = 0, R = { -14, 0, 0 }, W = { -10, 0, 0 }, N = { 12, 0, 0 }, y = 0.3, rf = { 0.5, -0.05, toe = 12 }, lf = { -0.5, -0.8 },
		r = { 1.2, -0.7, -0.7, dir = { 1, 0.1, -0.35 }, fing = { 0, -0.5, -1 } }, l = { -1.2, -0.7, -0.7, dir = { -1, 0.1, -0.35 }, fing = { 0, -0.5, -1 } } },
	{ u = 0.12, R = { -46, 0, 4 }, W = { -26, 0, 0 }, N = { 14, 0, 0 }, y = 0.8, rf = { hold = true, toe = 55 }, lf = { hold = true, toe = 25 },
		r = { 0.95, -1.75, -1.9, dir = { 1, 0.05, -0.1 }, fing = { -0.2, -0.5, -1 } }, l = { -0.95, -1.75, -1.9, dir = { -1, 0.05, -0.1 }, fing = { 0.2, -0.5, -1 } } },
	{ u = 0.25, R = { -108, 0, 10 }, W = { -44, 0, 0 }, N = { -34, 0, 0 }, y = "g", rf = { h = { 34, 0, 4 }, k = -38, a = { -30 } }, lf = { h = { 74, 0, -4 }, k = -84, a = { -24 } },
		r = { 0.9, 0.75, -1.15, sp = "W", dir = { 1, 0, 0 }, fing = { -0.3, 1, 0.1 } }, l = { -0.9, 0.75, -1.15, sp = "W", dir = { -1, 0, 0 }, fing = { 0.3, 1, 0.1 } } },
	{ u = 0.41, R = { -186, 0, 12 }, W = { -40, 0, 0 }, N = { -38, 0, 0 }, y = "g", rf = { h = { 98, 0, 7 }, k = -136, a = { -26 } }, lf = { h = { 104, 0, -7 }, k = -132, a = { -26 } }, r = HUGR, l = HUGL },
	{ u = 0.57, R = { -264, 0, 6 }, W = { -38, 0, 0 }, N = { -30, 0, 0 }, y = "g", rf = { h = { 100, 0, 7 }, k = -138, a = { -10 } }, lf = { h = { 103, 0, -7 }, k = -132, a = { -6 } }, r = HUGR, l = HUGL },
	{ u = 0.71, R = { -322, 0, 2 }, W = { -36, 0, 0 }, N = { 4, 0, 0 }, y = "g", rf = { h = { 92, 0, 6 }, k = -140, a = { 22 } }, lf = { h = { 104, 0, -6 }, k = -116, a = { 14 } },
		r = { 1.15, -0.35, -1.1, sp = "W", dir = { 1, 0.1, -0.1 }, fing = { 0, -1, -0.3 } }, l = { -1.15, -0.35, -1.1, sp = "W", dir = { -1, 0.1, -0.1 }, fing = { 0, -1, -0.3 } } },
	{ u = 0.83, R = { -384, 0, 0 }, W = { -24, 0, 0 }, N = { 26, 0, 0 }, y = 0.85, lf = { -0.5, -0.85 }, rf = { 0.5, 0.75, toe = 48 },
		r = { 1.35, -1.0, -0.5, dir = { 0.75, 0.15, -0.7 }, fing = { 0.2, -1, -0.2 } }, l = { -1.3, -1.0, -0.7, dir = { -0.75, 0.15, -0.7 }, fing = { -0.2, -1, -0.2 } } },
	{ u = 1, R = { -374, 0, 0 }, W = { -10, 0, 0 }, N = { 14, 0, 0 }, y = 0.3, lf = { hold = true }, rf = { h = { 38, 0, 2 }, k = -72, a = { 0 } },
		r = { 1.25, -0.8, -0.4, dir = { 0.5, 0.3, -0.8 }, fing = { 0, -1, -0.3 } }, l = { -1.25, -0.8, -0.5, dir = { -0.5, 0.3, -0.8 }, fing = { 0, -1, -0.3 } } },
} }
P.backflip = { frames = 28, full = true, travel = dash(0, 13), keys = {
	{ u = 0, R = { 4, 0, 0 }, W = { -10, 0, 0 }, N = { 4, 0, 0 }, y = 0.45, rf = { 0.5, 0.5 }, lf = { -0.5, 0.42 },
		r = { 1.35, -0.9, 0.3, dir = { 0.9, -0.05, -0.4 }, fing = { 0, -1, 0.2 } }, l = { -1.35, -0.9, 0.3, dir = { -0.9, -0.05, -0.4 }, fing = { 0, -1, 0.2 } } },
	{ u = 0.12, R = { 14, 0, 0 }, W = { -22, 0, 0 }, N = { 8, 0, 0 }, y = 0.8, rf = { hold = true }, lf = { hold = true },
		r = { 1.3, -0.3, -0.8, dir = { 1, 0.1, -0.2 }, fing = { 0, -0.3, -1 } }, l = { -1.3, -0.3, -0.8, dir = { -1, 0.1, -0.2 }, fing = { 0, -0.3, -1 } } },
	{ u = 0.23, R = { 48, 0, 0 }, W = { 16, 0, 0 }, N = { 14, 0, 0 }, y = -0.55, rf = { h = { -8, 0, 3 }, k = -10, a = { -34 } }, lf = { h = { -2, 0, -3 }, k = -14, a = { -34 } },
		r = { 1.05, 1.75, -0.45, sp = "W", dir = { 1, 0.2, -0.1 }, fing = { 0, 1, 0 } }, l = { -1.05, 1.75, -0.45, sp = "W", dir = { -1, 0.2, -0.1 }, fing = { 0, 1, 0 } } },
	{ u = 0.38, R = { 138, 0, 0 }, W = { -26, 0, 0 }, N = { 6, 0, 0 }, y = -2.1, rf = { h = { 98, 0, 6 }, k = -118, a = { -26 } }, lf = { h = { 104, 0, -6 }, k = -124, a = { -26 } }, r = HUGR, l = HUGL },
	{ u = 0.53, R = { 228, 0, 0 }, W = { -36, 0, 0 }, N = { -10, 0, 0 }, y = -2.4, rf = { h = { 110, 0, 6 }, k = -132, a = { -26 } }, lf = { h = { 112, 0, -6 }, k = -130, a = { -26 } }, r = HUGR, l = HUGL },
	{ u = 0.68, R = { 306, 0, 0 }, W = { -22, 0, 0 }, N = { 8, 0, 0 }, y = -1.5, rf = { h = { 70, 0, 5 }, k = -66, a = { -6 } }, lf = { h = { 64, 0, -5 }, k = -58, a = { -6 } },
		r = { 1.5, 0.35, -0.9, sp = "W", dir = { 1, 0.1, -0.3 }, fing = { 0.3, 0.2, -1 } }, l = { -1.5, 0.35, -0.9, sp = "W", dir = { -1, 0.1, -0.3 }, fing = { -0.3, 0.2, -1 } } },
	{ u = 0.81, R = { 344, 0, 0 }, W = { -20, 0, 0 }, N = { 18, 0, 0 }, y = 0.45, rf = { 0.55, 0.35, toe = 14 }, lf = { -0.55, 0.15, toe = 10 },
		r = { 1.75, 0.0, -0.5, dir = { 0.9, 0.1, -0.5 }, fing = { 0.6, -0.4, -0.5 } }, l = { -1.75, 0.0, -0.6, dir = { -0.9, 0.1, -0.5 }, fing = { -0.6, -0.4, -0.5 } } },
	{ u = 0.91, R = { 338, 0, 0 }, W = { -26, 0, 0 }, N = { 26, 0, 0 }, y = 0.95, rf = { hold = true }, lf = { hold = true },
		r = { 1.5, -1.0, -0.7, dir = { 0.8, 0.15, -0.6 }, fing = { 0.2, -1, -0.3 } }, l = { -1.5, -1.0, -0.8, dir = { -0.8, 0.15, -0.6 }, fing = { -0.2, -1, -0.3 } } },
	{ u = 1, R = { 354, 0, 0 }, W = { -10, 0, 0 }, N = { 10, 0, 0 }, y = 0.35, rf = { hold = true }, lf = { hold = true },
		r = { 1.3, -0.8, -0.4, dir = { 0.5, 0.3, -0.8 }, fing = { 0, -1, -0.3 } }, l = { -1.3, -0.8, -0.5, dir = { -0.5, 0.3, -0.8 }, fing = { 0, -1, -0.3 } } },
} }
local DRAG = { -1.6, -2.66, 0.75, dir = { -0.6, 0.12, 1 }, fing = { -0.35, -1, 0.35 } } -- a hand trailing over the ground
P.slide = { frames = 30, full = true, grip = true, travel = dash(0, -19), keys = {
	{ u = 0, R = { -14, 0, 0 }, W = { -8, 0, 0 }, N = { 12, 0, 0 }, y = 0.25, lf = { -0.45, -0.75 }, rf = { h = { 42, 0, 0 }, k = -62, a = { 6 } },
		r = { 1.3, -0.8, 0.0, dir = { 0.55, 0.1, 1 }, fing = { 0, -1, -0.3 } }, l = { -1.3, -0.6, -0.5, dir = { -0.6, 0.12, 1 }, fing = { 0, -0.6, -1 } } },
	{ u = 0.12, R = { 18, -10, 4 }, W = { -14, 6, 0 }, N = { -2, 4, -4 }, y = 0.95, lf = { hold = true, toe = 12 }, rf = { h = { 74, 0, 2 }, k = -24, a = { 16 } },
		r = { 1.5, -0.6, -0.5, dir = { 0.55, 0.1, 1 }, fing = { 0.4, -0.5, -1 } }, r1 = { 1.75, -1.4, 0.5, dir = { 0.45, -0.15, 1 } }, l = { -1.75, -1.0, 0.5, dir = { -0.6, 0.12, 1 }, fing = { -0.6, -1, 0.4 } } },
	{ u = 0.25, R = { 52, -20, 16 }, W = { -14, 10, 4 }, N = { -26, 12, -16 }, y = "g", rf = { h = { 30, 0, 3 }, k = -9, a = { 6 } }, lf = { h = { 62, 0, -16 }, k = -140, a = { -40 } },
		r = { 1.65, -0.9, -0.15, dir = { 0.55, 0.1, 1 }, fing = { 0.4, -0.1, -1 } }, r1 = { 2.05, -1.95, 1.0, dir = { 0.35, 0.0, 1 } }, l = DRAG },
	-- held here at full speed ...
	{ u = 0.36, R = { 64, -26, 27 }, W = { -8, 14, 10 }, N = { -38, 12, -20 }, y = "g", rf = { h = { 31, 0, 4 }, k = -8, a = { -14 } }, lf = { h = { 66, 0, -20 }, k = -146, a = { -46 } },
		r = { 1.75, -0.7, 0.05, dir = { 0.55, 0.1, 1 }, fing = { 0.5, 0.1, -1 } }, r1 = { 2.1, -2.0, 1.1, dir = { 0.35, 0.04, 1 } }, l = DRAG },
	-- ... and sinking to here as it slows
	{ u = 0.5, R = { 76, -30, 32 }, W = { -10, 18, 15 }, N = { -40, 12, -20 }, y = "g", rf = { h = { 25, 0, 6 }, k = -14, a = { -8 } }, lf = { h = { 58, 0, -22 }, k = -147, a = { -46 } },
		r = { 1.75, -1.0, 0.0, dir = { 0.55, 0.1, 1 }, fing = { 0.5, -0.2, -1 } }, r1 = { 2.1, -2.0, 1.2, dir = { 0.35, 0.06, 1 } }, l = DRAG },
	-- up off that hand, the hips over the folded leg
	{ u = 0.66, R = { 24, -20, 18 }, W = { -26, 6, 14 }, N = { -2, 10, -12 }, y = 1.15, rf = { 0.5, -1.15, toe = -8 }, lf = { h = { 74, 0, -8 }, k = -142, a = { -20 } },
		r = { 1.6, -0.9, -0.5, dir = { 0.55, 0.1, 1 }, fing = { 0.4, -0.4, -1 } }, r1 = { 1.75, -1.6, 0.6, dir = { 0.4, -0.1, 1 } }, l = { -1.5, -2.8, 0.4, dir = { -0.6, 0.12, 1 }, fing = { -0.35, -1, 0.2 }, pad = true } },
	{ u = 0.82, R = { -16, -6, 0 }, W = { -22, 4, 0 }, N = { 20, 0, 0 }, y = 1.0, rf = { 0.5, -0.95 }, lf = { -0.5, 0.75, toe = 50 },
		r = { 1.4, -1.1, -0.5, dir = { 0.55, 0.1, 1 }, fing = { 0, -1, -0.4 } }, r1 = { 1.5, -1.0, 0.0, dir = { 0.5, -0.5, 1 } }, l = { -1.4, -1.2, -0.5, dir = { -0.6, 0.12, 1 }, fing = { 0, -1, -0.3 } } },
	{ u = 1, R = { -14, 0, 0 }, W = { -8, 0, 0 }, N = { 12, 0, 0 }, y = 0.3, rf = { hold = true, toe = 8 }, lf = { h = { 30, 0, -2 }, k = -70, a = { 0 } },
		r = { 1.3, -0.8, -0.3, dir = { 0.55, 0.1, 1 }, fing = { 0, -1, -0.3 } }, r1 = { 1.4, -0.8, 0.0, dir = { 0.5, -0.4, 1 } }, l = { -1.3, -0.8, -0.5, dir = { -0.6, 0.12, 1 }, fing = { 0, -1, -0.3 } } },
} }
-- left shoulder first, the forearm across the chest, the weapon trailing; three driving steps and a braced stop
local TRAIL, RAM = { 1.4, -0.55, 0.3, sp = "W", flat = true, dir = { 0.5, 0.1, 1 }, fing = { 0.2, -1, 0.3 } }, { -0.35, -0.05, -1.05, sp = "W", dir = { 0.1, 1, -0.25 }, fing = { 0.7, 0.7, 0 } }
local TR0, RAM0 = TRAIL, RAM
P.charge = { frames = 20, full = true, travel = dash(0, -11), keys = {
	{ u = 0, R = { -14, -18, 0 }, W = { -8, -8, 0 }, N = { 10, 20, 0 }, y = 0.35, rf = { 0.5, 0.3, toe = 15 }, lf = { -0.45, -0.55 }, r = TR0, l = RAM0 },
	{ u = 0.12, R = { -30, -44, 0 }, W = { -14, -16, 0 }, N = { 24, 48, 0 }, y = 0.65, rf = { hold = true, toe = 45 }, lf = { h = { 78, 0, -2 }, k = -96, a = { 10 } }, r = TR0, l = RAM0 },
	{ u = 0.24, R = { -34, -50, 0 }, W = { -12, -20, 0 }, N = { 26, 52, 0 }, y = 0.6, lf = { -0.35, -1.2 }, rf = { h = { -14, 0, 2 }, k = -72, a = { -20 } }, r = TR0, l = RAM0 },
	{ u = 0.34, R = { -34, -46, 0 }, W = { -12, -18, 0 }, N = { 26, 48, 0 }, y = 0.65, lf = { hold = true, toe = 35 }, rf = { h = { 66, 0, 2 }, k = -104, a = { 8 } }, r = TR0, l = RAM0 },
	{ u = 0.45, R = { -34, -42, 0 }, W = { -12, -18, 0 }, N = { 26, 46, 0 }, y = 0.6, rf = { 0.35, -1.2 }, lf = { h = { -10, 0, -2 }, k = -80, a = { -20 } }, r = TR0, l = RAM0 },
	{ u = 0.56, R = { -36, -52, 0 }, W = { -12, -24, 0 }, N = { 26, 56, 0 }, y = 0.65, rf = { hold = true, toe = 25 }, lf = { h = { 72, 0, -4 }, k = -84, a = { 10 } }, r = TR0, l = RAM0 },
	{ u = 0.7, R = { -30, -58, 0 }, W = { -14, -26, 0 }, N = { 24, 62, 0 }, y = 0.9, lf = { -0.45, -1.35 }, rf = { h = { -6, 0, 6 }, k = -54, a = { -16 } }, r = TR0, l = { -0.45, 0.0, -1.15, sp = "W", dir = { 0.1, 1, -0.25 }, fing = { 0.7, 0.7, 0 } } },
	{ u = 0.84, R = { -20, -44, 0 }, W = { -14, -16, 0 }, N = { 20, 46, 0 }, y = 0.95, lf = { hold = true }, rf = { 0.6, 0.95, toe = 40 }, r = TR0, l = RAM0 },
	{ u = 1, R = { -10, -20, 0 }, W = { -8, -8, 0 }, N = { 10, 22, 0 }, y = 0.4, lf = { hold = true }, rf = { hold = true, toe = 22 }, r = { 1.3, -0.8, 0.0, dir = { 0.4, 0.2, -0.6 }, fing = { 0, -1, 0 } }, l = RAM0 },
} }
-- low and long to the right; the left side is the mirror. The arms keep the guard.
P.sidehop = { frames = 26, feet = true, travel = dash(16, 0), keys = {
	{ u = 0, R = { -8, 0, -4 }, W = { -6, 0, 2 }, N = { 0, 0, 0 }, y = 0.35, rf = { 0.7, 0 }, lf = { -0.2, 0.05 } },
	{ u = 0.13, R = { -14, 0, -16 }, W = { -8, 0, 5 }, N = { 0, 0, 0 }, y = 0.55, lf = { hold = true, toe = 40 }, rf = { 1.5, -0.25, up = 0.4 } },
	{ u = 0.3, R = { -10, 0, -14 }, W = { -6, 0, 5 }, N = { 0, 0, 0 }, y = -0.05, lf = { -1.55, 0.35, up = 0.45, toe = 45 }, rf = { 1.75, -0.35, up = 0.75 } },
	{ u = 0.5, R = { -10, 0, -2 }, W = { -8, 0, 2 }, N = { 0, 0, 0 }, y = -0.1, lf = { -0.75, 0.45, up = 0.95, toe = 35 }, rf = { 1.85, -0.2, up = 0.55 } },
	{ u = 0.66, R = { -14, 0, 10 }, W = { -10, 0, -4 }, N = { 0, 0, 0 }, y = 0.35, lf = { -0.75, 0.4, up = 0.6, toe = 25 }, rf = { 1.95, -0.05, up = 0.28 } },
	{ u = 0.8, R = { -18, 0, 13 }, W = { -14, 0, -6 }, N = { 2, 0, 0 }, y = 0.85, lf = { -0.65, 0.35, up = 0.22, toe = 15 }, rf = { 1.3, 0 } },
	{ u = 0.9, R = { -14, 0, 7 }, W = { -10, 0, -3 }, N = { 0, 0, 0 }, y = 0.65, lf = { -0.6, 0.3 }, rf = { hold = true } },
	{ u = 1, R = { -4, 0, 2 }, W = { -4, 0, 0 }, N = { 0, 0, 0 }, y = 0.25, lf = { hold = true }, rf = { hold = true } },
} }
-- gather, gone, and a long low arrival that skids and rises
P.blink = { frames = 18, feet = true, travel = function() return { 0, 0, 0 } end, keys = {
	{ u = 0, R = { -4, 0, 0 }, W = { -4, 0, 0 }, N = { 0, 0, 0 }, y = 0.2, rf = { 0.5, 0.25 }, lf = { -0.5, -0.25 } },
	{ u = 0.16, R = { -10, -16, 0 }, W = { -12, -18, 0 }, N = { 4, 26, 0 }, y = 0.8, rf = { 0.5, 0.25 }, lf = { -0.5, -0.25 } },
	{ u = 0.31, R = { -36, -6, 0 }, W = { -14, 6, 0 }, N = { 22, 4, 0 }, y = 0.5, rf = { 0.5, 1.0, toe = 52 }, lf = { -0.45, -0.35, up = 0.35 } },
	{ u = 0.36, R = { 10, 14, 0 }, W = { -22, 10, 0 }, N = { 12, -18, 0 }, y = 0.95, rf = { 0.65, 0.85, toe = 42 }, lf = { -0.5, -1.35, toe = -14 } },
	{ u = 0.58, R = { 0, 12, 0 }, W = { -18, 8, 0 }, N = { 12, -14, 0 }, y = 0.9, rf = { 0.65, 0.8, toe = 38 }, lf = { -0.5, -1.25 } },
	{ u = 0.82, R = { -6, 6, 0 }, W = { -8, 2, 0 }, N = { 6, -6, 0 }, y = 0.4, rf = { 0.55, 0.45, toe = 12 }, lf = { -0.5, -0.8 } },
	{ u = 1, R = { 0, 0, 0 }, W = { 0, 0, 0 }, N = { 0, 0, 0 }, y = 0.1, rf = { 0.5, 0.3, toe = 5 }, lf = { -0.5, -0.45 } },
} }

---------------------------------------------------------------- parkour
-- running along a wall on the right, 1.45 from the middle of the body. One cycle of both feet in 28 frames: long bounds.
do
	local D, ON = 1.45, 0.175 -- share of the cycle a foot is on the stone: 2.45 studs at 30 studs/s
	-- one leg over its cycle, as a sprinter's: hip, knee, ankle, then how far it leans to the stone and the sole's tilt onto it.
	-- Down in front, a long push behind, the heel to the seat, the knee driven through.
	local PTS = { { 0, 44, -22, 6, 1 }, { ON / 2, 4, -26, 4, 1 }, { ON, -38, -10, -36, 1 }, { 0.3, -20, -86, -34, 0.4 }, { 0.45, 40, -118, -18, 0 }, { 0.6, 88, -104, 0, 0 }, { 0.75, 98, -62, 6, 0.3 }, { 0.88, 74, -30, 10, 0.8 }, { 1, 44, -22, 6, 1 } }
	local function foot(ph, left)
		ph = ph % 1
		for i = 1, #PTS - 1 do
			local a, b = PTS[i], PTS[i + 1]
			if ph <= b[1] then
				local k = (ph - a[1]) / (b[1] - a[1])
				local function at(c) return a[c] + (b[c] - a[c]) * k end
				local on = at(5)
				-- (the outer leg crosses to the stone)
				return { h = { at(2), 0, left and -4 + 25 * on or 3 - 15 * on }, k = at(3), a = { at(4), 0, 20 * on } }
			end
		end
	end
	local keys = {}
	local N = 14 -- one key a sample
	for i = 0, N do
		local ph = i / N
		local c = math.cos(ph * 2 * math.pi)
		local c2 = math.cos((ph - ON / 2) * 4 * math.pi) -- 1 over a pushing foot, -1 in the air between two
		table.insert(keys, { u = ph, R = { -20 - 3 * c2, 13 * c - 12, 32 + 4 * c }, W = { -8 - 3 * c2, 15 - 22 * c, -11 - 4 * c }, N = { 18, -8 + 9 * c, -16 }, y = 0.02 + 0.15 * c2,
			rf = foot(ph), lf = foot(ph + 0.5, true),
			r = { D - 0.12, 0.35 + 0.08 * c, -0.75 - 0.12 * c, fing = { 0.8, 0.25, -0.6 }, path = true },
			r1 = { 0.8, -0.6, 0.2 + 0.2 * c, dir = { -0.35, 0.12, 1 }, path = true },
			l = { -1.95, 0.05 + 0.12 * c2, 0.15 - 0.4 * c, dir = { -0.45, -0.12, 0.9 }, fing = { -1, -0.25, 0.1 }, path = true },
			l1 = { -1.9, -0.4 + 0.1 * c2, 0.1 - 0.3 * c, dir = { -0.8, -0.2, 0.55 }, path = true } })
	end
	P.wallrun = { frames = 28, loop = true, full = true, floor = false, wall = { 1, D }, travel = function() return { 0, 0, 0 } end, keys = keys }
end
-- up a wall in front, 1.35 from the middle of the body. One cycle in 22 frames.
do
	local D = 1.35
	local function lerpPts(pts, ph)
		ph = ph % 1
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			if ph <= b[1] then
				local k = (ph - a[1]) / (b[1] - a[1])
				local o = {}
				for j = 2, #a do o[j - 1] = a[j] + (b[j] - a[j]) * k end
				return o
			end
		end
	end
	local FOOT = { { 0, -1.55, -D + 0.42, 0.62 }, { 0.36, -2.6, -D + 0.42, 0.75 }, { 0.5, -2.65, -0.35, 1 }, { 0.68, -2.1, -0.2, 0.95 }, { 0.86, -1.5, -0.65, 0.8 }, { 1, -1.55, -D + 0.42, 0.62 } }
	local HAND = { { 0, 1.75, -D + 0.12 }, { 0.42, 0.35, -D + 0.12 }, { 0.6, 0.3, -0.85 }, { 0.8, 1.1, -0.8 }, { 1, 1.75, -D + 0.12 } }
	local keys = {}
	for i = 0, 12 do
		local ph = i / 12
		local c, s = math.cos(ph * 2 * math.pi), math.sin(ph * 2 * math.pi)
		local function foot(p, x) local q = lerpPts(FOOT, p) return { at = { x, q[1], q[2] }, sole = { 0, q[3], math.sqrt(1 - q[3] * q[3]) }, path = true } end
		local function hand(p, x) local q = lerpPts(HAND, p) return { x, q[1], q[2], fing = { 0, 0.5, -1 }, path = true } end
		local l = hand(ph, -0.75)
		-- right foot and left hand pull together
		table.insert(keys, { u = ph, R = { -4, 5 * c, 4 * c }, W = { -6, -10 * c, -5 * c }, N = { 24, 4 * c, 0 }, y = 0.05 * math.cos(ph * 4 * math.pi), rf = foot(ph, 0.45), lf = foot(ph + 0.5, -0.45),
			r = hand(ph + 0.5, 0.75), r1 = { 1.35, -0.45 - 0.35 * c, -0.35 - 0.3 * c, dir = { 0.45, -0.1, 1 }, path = true },
			l = l, l1 = { -1.35, -0.45 + 0.35 * c, -0.35 + 0.3 * c, dir = { -0.45, -0.1, 1 }, path = true } })
	end
	P.climb = { frames = 22, loop = true, full = true, floor = false, wall = { 3, -D }, travel = function() return { 0, 0, 0 } end, keys = keys }
end
-- off a wall on the right
local WIDE_R, WIDE_L = { 1.65, 0.75, 0.1, sp = "W", dir = { 0.6, 0.25, 0.75 }, fing = { 1, 0.35, 0.2 } }, { -1.65, 0.75, -0.1, sp = "W", dir = { -0.6, 0.25, 0.75 }, fing = { -1, 0.35, 0 } }
local GUARD = { -1.35, -0.1, -0.75, sp = "W", fing = { 0, 0, -1 } } -- a shield stays in front of the body
P.kick = { frames = 26, full = true, floor = false, travel = function(u) return { -9.5 * u, 11 * u, -11.7 * u } end, keys = {
	-- both knees fold against the stone
	{ u = 0, R = { -20, -14, 38 }, W = { -20, -6, -12 }, N = { 14, 14, -16 }, y = 0.4, rf = { at = { 1.12, -1.55, 0.35 }, sole = { -0.9, 0.45, 0 } }, lf = { at = { 0.95, -1.75, -0.6 }, sole = { -0.8, 0.6, 0 } },
		r = { 1.25, -0.7, 0.6, dir = { 0.45, 0.05, 1 }, fing = { 0.2, -1, 0.5 } }, r1 = { 1.2, -0.05, 0.75, dir = { -0.02, -0.12, 1 } }, l = { -1.4, -0.7, 0.4, dir = { -0.45, 0.05, 1 }, fing = { -0.4, -1, 0.4 } }, l2 = GUARD },
	{ u = 0.09, R = { -24, -12, 46 }, W = { -26, -8, -14 }, N = { 16, 16, -20 }, y = 0.45, rf = { at = { 1.5, -1.5, 0.45 }, sole = { -0.95, 0.35, 0 } }, lf = { at = { 1.2, -1.75, -0.55 }, sole = { -0.9, 0.5, 0 } },
		r = { 1.25, -0.8, 0.65, dir = { 0.45, 0.05, 1 }, fing = { 0.2, -1, 0.5 } }, r1 = { 1.2, 0.0, 0.8, dir = { -0.05, -0.12, 1 } }, l = { -1.4, -0.95, 0.35, dir = { -0.45, 0.05, 1 }, fing = { -0.4, -1, 0.4 } }, l2 = GUARD },
	-- one long line away from it: the pushing leg straight, the chest turned to where it goes, the arms flung open
	{ u = 0.27, R = { -14, 18, 56 }, W = { 12, 26, -18 }, N = { 4, 10, -30 }, y = -0.2, rf = { h = { -14, 0, 36 }, k = -3, a = { -44 } }, lf = { h = { 100, 0, -8 }, k = -104, a = { -14 } },
		r = { 1.8, 0.7, 0.4, sp = "W", dir = { 0.45, 0.05, 1 }, fing = { 1, 0.3, 0.4 } }, r1 = { 1.4, 0.15, 0.6, dir = { -0.12, -0.05, 1 } }, l = { -1.6, 1.3, -0.4, sp = "W", dir = { -0.45, 0.05, 1 }, fing = { -0.9, 0.8, -0.3 } }, l2 = GUARD },
	-- it floats: chest open, arms wide, the pushing leg trailing
	{ u = 0.5, R = { -12, 18, 30 }, W = { 14, 14, -12 }, N = { 2, 8, -16 }, y = -0.15, rf = { h = { -38, 0, 22 }, k = -44, a = { -42 } }, lf = { h = { 84, 0, -12 }, k = -74, a = { -22 } },
		r = { 1.85, 0.6, 0.2, sp = "W", dir = { 0.45, 0.05, 1 }, fing = { 1, 0.2, 0.2 } }, r1 = { 1.7, 0.3, 0.2, dir = { 0.1, 0.05, 1 } }, l = { -1.85, 0.8, -0.2, sp = "W", dir = { -0.45, 0.05, 1 }, fing = { -1, 0.35, 0 } } },
	{ u = 0.77, R = { -10, 8, 12 }, W = { -8, 2, -5 }, N = { 8, 4, -6 }, y = -0.05, rf = { h = { 34, 0, 10 }, k = -88, a = { -26 } }, lf = { h = { 78, 0, -7 }, k = -78, a = { -14 } },
		r = { 1.75, 0.2, -0.2, dir = { 0.45, 0.05, 1 }, fing = { 1, -0.3, -0.2 } }, l = { -1.75, 0.3, -0.35, dir = { -0.45, 0.05, 1 }, fing = { -1, -0.2, -0.3 } } },
	{ u = 1, R = { -8, 0, 3 }, W = { -6, 0, -1 }, N = { 8, 0, -1 }, y = 0, rf = { h = { 14, 0, 5 }, k = -70, a = { -20 } }, lf = { h = { 46, 0, -5 }, k = -34, a = { -4 } },
		r = { 1.6, -0.1, -0.35, dir = { 0.45, 0.05, 1 }, fing = { 0.7, -0.6, -0.4 } }, l = { -1.6, -0.1, -0.35, dir = { -0.45, 0.05, 1 }, fing = { -0.7, -0.6, -0.4 } } },
} }
-- off a wall behind you, both feet
P.kickback = { frames = 18, full = true, floor = false, travel = function(u) return { 0, 8 * u, -9 * u } end, keys = {
	{ u = 0, R = { -16, 0, 0 }, W = { -26, 0, 0 }, N = { 26, 0, 0 }, y = 0.4, rf = { at = { 0.45, -2.05, 0.8 }, sole = { 0, 0.6, -0.8 } }, lf = { at = { -0.45, -1.8, 0.8 }, sole = { 0, 0.6, -0.8 } },
		r = { 1.35, -0.8, 0.5, dir = { 0.5, -0.1, 1 }, fing = { 0.2, -1, 0.5 } }, l = { -1.35, -0.8, 0.5, dir = { -0.5, -0.1, 1 }, fing = { -0.2, -1, 0.5 } } },
	{ u = 0.22, R = { -56, 0, 0 }, W = { 14, 0, 0 }, N = { 32, 0, 0 }, y = -0.1, rf = { h = { -14, 0, 3 }, k = -6, a = { -36 } }, lf = { h = { -2, 0, -3 }, k = -14, a = { -36 } },
		r = { 1.45, 1.3, -0.5, sp = "W", dir = { 0.7, 0.4, -0.5 }, fing = { 0.4, 1, -0.2 } }, l = { -1.35, 1.35, -0.5, sp = "W", dir = { -0.7, 0.4, -0.5 }, fing = { -0.4, 1, -0.2 } } },
	{ u = 0.52, R = { -44, 0, 0 }, W = { 12, 0, 0 }, N = { 30, 0, 0 }, y = -0.1, rf = { h = { -6, 0, 3 }, k = -34, a = { -36 } }, lf = { h = { 30, 0, -3 }, k = -64, a = { -30 } }, r = WIDE_R, l = WIDE_L },
	{ u = 1, R = { -12, 0, 0 }, W = { -6, 0, 0 }, N = { 10, 0, 0 }, y = 0, rf = { h = { 24, 0, 5 }, k = -58, a = { -10 } }, lf = { h = { 34, 0, -5 }, k = -46, a = { -10 } },
		r = { 1.6, -0.1, -0.35, dir = { 0.6, 0.1, -0.6 }, fing = { 0.7, -0.6, -0.4 } }, l = { -1.6, -0.1, -0.35, dir = { -0.6, 0.1, -0.6 }, fing = { -0.7, -0.6, -0.4 } } },
} }
-- a spear thrown along the line of travel: one hand cuts the air in front, the weapon lies along the body
local BACK = { 1.4, -0.75, 0.35, sp = "W", flat = true, dir = { 0.5, 0.15, 1 }, fing = { 0.1, -1, 0.3 } }
P.airdash = { frames = 21, full = true, floor = false, travel = function(u) return { 0, 0, -13 * u } end, keys = {
	{ u = 0, R = { -18, 0, 0 }, W = { -20, 0, 0 }, N = { 16, 0, 0 }, y = 0.1, rf = { h = { 40, 0, 3 }, k = -84, a = { -10 } }, lf = { h = { 56, 0, -3 }, k = -96, a = { -10 } },
		r = { 1.35, -0.7, 0.2, dir = { 0.3, 0, 1 }, fing = { 0.2, -1, 0 } }, l = { -1.1, -0.1, -0.9, dir = { -0.7, 0.5, 0.3 }, fing = { 0, 0, -1 } } },
	{ u = 0.18, R = { -66, 0, -16 }, W = { 8, -16, 0 }, N = { 40, 14, 6 }, y = 0, rf = { h = { -12, 0, 3 }, k = -8, a = { -38 } }, lf = { h = { 2, 0, -3 }, k = -24, a = { -38 } },
		r = BACK, l = { -0.75, 1.75, -0.35, sp = "W", dir = { -0.3, 1, 0 }, fing = { 0.1, 1, 0 } } },
	{ u = 0.58, R = { -62, 0, 10 }, W = { 10, -10, 0 }, N = { 40, 8, -4 }, y = 0, rf = { h = { -4, 0, 3 }, k = -22, a = { -38 } }, lf = { h = { -10, 0, -3 }, k = -10, a = { -38 } },
		r = BACK, l = { -0.85, 1.7, -0.4, sp = "W", dir = { -0.3, 1, 0 }, fing = { 0.1, 1, 0 } } },
	{ u = 1, R = { -16, 0, 2 }, W = { -4, 0, 0 }, N = { 14, 0, 0 }, y = 0, rf = { h = { 30, 0, 4 }, k = -54, a = { -10 } }, lf = { h = { 4, 0, -4 }, k = -30, a = { -20 } },
		r = { 1.6, -0.2, 0.1, dir = { 0.6, 0, 0.6 }, fing = { 0.7, -0.7, 0 } }, l = { -1.6, 0, -0.4, dir = { -0.6, 0.1, -0.6 }, fing = { -0.7, -0.4, -0.4 } } },
} }
-- a hurdle: the lead knee drives over, the trailing leg opens to the side and follows
P.vaultstep = { frames = 13, full = true, floor = false, travel = function(u) return { 0, 0.8 * math.sin(math.pi * u), -5 * u } end, keys = {
	{ u = 0, R = { -14, 8, 0 }, W = { -8, -14, 0 }, N = { 12, 6, 0 }, y = 0.1, rf = { h = { 40, 0, 0 }, k = -88, a = { 0 } }, lf = { h = { -24, 0, 0 }, k = -14, a = { -34 } },
		r = { 1.3, -0.7, 0.4, dir = { 0.3, 0, 1 }, fing = { 0.2, -1, 0.3 } }, l = { -1.05, -0.2, -0.9, dir = { -0.6, 0.6, -0.4 }, fing = { 0, 0, -1 } } },
	{ u = 0.32, R = { -24, 12, 0 }, W = { -18, -20, 0 }, N = { 26, 8, 0 }, y = -0.1, rf = { h = { 108, 0, 2 }, k = -72, a = { 10 } }, lf = { h = { -18, 0, -18 }, k = -48, a = { -34 } },
		r = { 1.45, -0.6, 0.6, dir = { 0.35, 0.05, 1 }, fing = { 0.2, -1, 0.5 } }, l = { -0.85, 0.05, -1.75, dir = { -0.6, 0.6, -0.4 }, fing = { 0, 0, -1 } } },
	{ u = 0.62, R = { -22, -2, 0 }, W = { -14, 4, 0 }, N = { 22, 0, 0 }, y = -0.05, rf = { h = { 82, 0, 2 }, k = -28, a = { 6 } }, lf = { h = { 52, 0, -48 }, k = -104, a = { -12 } },
		r = { 1.5, -0.5, 0.2, dir = { 0.4, 0.05, 1 }, fing = { 0.2, -1, 0.2 } }, l = { -1.5, -0.5, -0.5, dir = { -0.7, 0.3, 0.3 }, fing = { -0.4, -0.6, -0.4 } } },
	{ u = 1, R = { -14, -8, 0 }, W = { -8, 14, 0 }, N = { 12, -4, 0 }, y = 0.1, rf = { h = { 30, 0, 0 }, k = -16, a = { -8 } }, lf = { h = { 74, 0, -6 }, k = -100, a = { 4 } },
		r = { 1.35, -0.5, -0.4, dir = { 0.4, 0.1, 0.8 }, fing = { 0, -0.6, -1 } }, l = { -1.35, -0.7, 0.3, dir = { -0.4, 0.1, 0.8 }, fing = { 0, -1, 0.3 } } },
} }
-- speed vault: the left hand on the edge, the body lies over it, both legs pass on the right, the weapon stays high and clear
do
	local function trav(u) return { 0, 2 * math.sin(math.pi * u), -5.5 * u } end
	P.vaultside = { frames = 18, full = true, floor = false, travel = trav, edge = true, keys = {
		{ u = 0, R = { -16, 0, 0 }, W = { -10, 0, 0 }, N = { 16, 0, 0 }, y = 0.1, rf = { h = { 66, 0, 2 }, k = -84, a = { 0 } }, lf = { h = { -22, 0, 0 }, k = -14, a = { -36 } },
			r = { 1.5, -0.3, -0.2, dir = { 0.6, 0.6, -0.4 }, fing = { 0.4, -0.6, -0.5 } }, l = { -1.3, -0.5, -1.2, dir = { -1, 0, -0.3 }, fing = { -0.2, -0.3, -1 } } },
		{ u = 0.24, R = { -30, 8, 26 }, W = { -8, 0, 0 }, N = { 26, -4, -18 }, y = 0, rf = { h = { 84, 0, 22 }, k = -60, a = { -20 } }, lf = { h = { 30, 0, 14 }, k = -52, a = { -34 } },
			r = { 1.7, 0.7, -0.3, dir = { 0.6, 0.7, -0.2 }, fing = { 0.8, 0.6, -0.2 } }, l = { -1.5, -1.32, -1.5, dir = { -1, 0.05, 0 }, fing = { -0.1, -1, 0 }, pad = true } },
		{ u = 0.5, R = { -14, 14, 46 }, W = { -8, 0, 4 }, N = { 14, -6, -32 }, y = -0.05, rf = { h = { 78, 0, 26 }, k = -22, a = { -26 } }, lf = { h = { 82, 0, 24 }, k = -40, a = { -26 } },
			r = { 1.6, 0.9, 0.1, sp = "W", dir = { 0.6, 0.8, 0 }, fing = { 0.8, 0.8, 0 } }, l = { hold = true } },
		{ u = 0.68, R = { 2, 8, 30 }, W = { -14, 0, 0 }, N = { 10, -4, -20 }, y = 0, rf = { h = { 72, 0, 14 }, k = -14, a = { -10 } }, lf = { h = { 80, 0, 8 }, k = -44, a = { -14 } },
			r = { 1.6, 0.4, -0.4, sp = "W", dir = { 0.7, 0.6, -0.2 }, fing = { 1, 0.1, -0.2 } }, l = { hold = true } },
		{ u = 1, R = { -8, 0, 0 }, W = { -8, 0, 0 }, N = { 12, 0, 0 }, y = 0.1, rf = { h = { 34, 0, 2 }, k = -18, a = { -4 } }, lf = { h = { 56, 0, -2 }, k = -88, a = { 0 } },
			r = { 1.4, -0.4, -0.4, dir = { 0.5, 0.4, -0.5 }, fing = { 0, -0.7, -0.8 } }, l = { -1.4, -0.7, 0.3, dir = { -0.6, 0, 0.7 }, fing = { -0.1, -1, 0.3 } } },
	} }
	-- both hands on the edge, the hips fly up and the knees shoot through between the arms
	local function trav2(u) return { 0, 3.3 * math.sin(math.pi * u), -6.1 * u } end
	P.vault = { frames = 22, full = true, floor = false, travel = trav2, edge = true, keys = {
		{ u = 0, R = { -14, 0, 0 }, W = { -12, 0, 0 }, N = { 20, 0, 0 }, y = 0.2, rf = { h = { 50, 0, 2 }, k = -80, a = { 0 } }, lf = { h = { -22, 0, 0 }, k = -14, a = { -36 } },
			r = { 1.1, 0.0, -1.2, dir = { 1, 0.2, -0.2 }, fing = { 0, 0, -1 } }, l = { -1.1, 0.0, -1.2, dir = { -1, 0.2, -0.2 }, fing = { 0, 0, -1 } } },
		{ u = 0.23, R = { -50, 0, 0 }, W = { -14, 0, 0 }, N = { 40, 0, 0 }, y = 0, rf = { h = { 14, 0, 6 }, k = -52, a = { -36 } }, lf = { h = { 0, 0, -6 }, k = -40, a = { -36 } },
			r = { 1.05, -0.62, -1.85, dir = { 0.75, 0.04, 0.6 }, fing = { 0, -1, 0 }, pad = true }, l = { -1.05, -0.62, -1.85, dir = { -0.75, 0.04, 0.6 }, fing = { 0, -1, 0 }, pad = true } },
		{ u = 0.46, R = { -54, 0, 0 }, W = { -24, 0, 0 }, N = { 44, 0, 0 }, y = -0.1, rf = { h = { 106, 0, 0 }, k = -128, a = { -20 } }, lf = { h = { 100, 0, 0 }, k = -124, a = { -20 } }, r = { hold = true }, l = { hold = true } },
		{ u = 0.62, R = { -24, 0, 0 }, W = { -24, 0, 0 }, N = { 28, 0, 0 }, y = -0.1, rf = { h = { 116, 0, 0 }, k = -106, a = { -4 } }, lf = { h = { 112, 0, 0 }, k = -112, a = { -4 } },
			r = { 1.55, -1.0, 0.3, dir = { 0.6, 0.1, 0.8 }, fing = { 0.1, -1, 0.4 } }, l = { -1.55, -1.0, 0.3, dir = { -0.6, 0.1, 0.8 }, fing = { -0.1, -1, 0.4 } } },
		{ u = 0.78, R = { 8, 0, 0 }, W = { -18, 0, 0 }, N = { 10, 0, 0 }, y = 0, rf = { h = { 78, 0, 2 }, k = -30, a = { 0 } }, lf = { h = { 64, 0, -2 }, k = -52, a = { 0 } },
			r = { 1.6, -0.6, 0.4, dir = { 0.6, 0.1, 0.8 }, fing = { 0.4, -1, 0.4 } }, l = { -1.6, -0.6, 0.4, dir = { -0.6, 0.1, 0.8 }, fing = { -0.4, -1, 0.4 } } },
		{ u = 1, R = { -8, 0, 0 }, W = { -10, 0, 0 }, N = { 14, 0, 0 }, y = 0.1, rf = { h = { 36, 0, 2 }, k = -22, a = { -4 } }, lf = { h = { 26, 0, -2 }, k = -70, a = { 0 } },
			r = { 1.45, -0.5, -0.2, dir = { 0.6, 0.3, -0.4 }, fing = { 0.2, -0.8, -0.4 } }, l = { -1.45, -0.5, -0.2, dir = { -0.6, 0.3, -0.4 }, fing = { -0.2, -0.8, -0.4 } } },
	} }
end
MovePlan = P

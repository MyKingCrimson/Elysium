-- The master versions: how a fighter at the top of a weapon moves. Read by animate.luau.
-- The frame data and the server's hit path do not know about it: a master strikes at the same
-- moment and the same place as a beginner. He does not jump about: he knows more.
-- Every move gets a deeper, longer body:
--   deep   how much further the hips sink into the blow (studs)
--   wide   how much longer the stance of the blow is
--   arch   degrees the back bends away before the blow and folds into it
--   push   how much further the body and the free arm coil and are thrown
-- The great moves of a weapon are techniques, choreographed step by step. Time: 0 to 1 is the
-- wind-up, 1 the blow, 1 to 2 the recovery.
--   keys   { time, pose }: names only what changes, everything else stays as it was
--   sink   { time, studs the hips have sunk }
--   feet   { foot, from, to, x, z, lift }: a step, to a spot measured from the body (z < 0 is ahead)
--   saya   lists of { time, studs drawn }: the blade is in the scabbard (Katana)
--   aim    { from, to, direction }: the point stays on the enemy whatever the body does
--   left   { from, to, "saya" | "hilt" | ground spot, ramp frames }: where the free hand is
--!nocheck
local WEIGHT = { -- light weapons are quick and springy, heavy ones shake the ground
	KnifeFighting = "light", Silat = "light", Rapier = "light", Kali = "light", TwinBlades = "light", Pugilism = "light", EightLimbs = "light",
	Greatsword = "heavy", DaneAxe = "heavy", Berserker = "heavy", Moonglaive = "heavy", Twinsun = "heavy", Mace = "heavy", Brawler = "heavy",
}
local KIND = {
	light = {
		light = { deep = 0.16, wide = 1.22, arch = 5, push = 0.7 },
		finisher = { deep = 0.3, wide = 1.35, arch = 12, push = 0.8 },
		heavy = { deep = 0.42, wide = 1.45, arch = 16, push = 0.9 },
		sprint = { deep = 0.35, wide = 1.4, arch = 8, push = 0.7 },
	},
	medium = {
		light = { deep = 0.2, wide = 1.25, arch = 7, push = 0.7 },
		finisher = { deep = 0.36, wide = 1.4, arch = 16, push = 0.85 },
		heavy = { deep = 0.45, wide = 1.45, arch = 22, push = 0.95 },
		sprint = { deep = 0.36, wide = 1.4, arch = 10, push = 0.75 },
	},
	heavy = {
		light = { deep = 0.28, wide = 1.3, arch = 10, push = 0.8 },
		finisher = { deep = 0.45, wide = 1.4, arch = 20, push = 0.95 },
		heavy = { deep = 0.5, wide = 1.4, arch = 26, push = 1 },
		sprint = { deep = 0.42, wide = 1.4, arch = 12, push = 0.8 },
	},
}
local Tech = {}

-- KATANA -------------------------------------------------------------------------
-- Iai: the blade goes home, is drawn and cuts in the same motion, is flicked clean and goes home again.
local SAYA_ARM = { RS = { 26, 0, -74 }, RE = { 78, 0, 0 }, RW = { 90, 0, 0 } }
local function K(over, body) local p = table.clone(over) for k, v in pairs(body or {}) do p[k] = v end return p end
local OPEN = { RS = { 94, 0, 72 }, RE = { 5, 0, 0 }, RW = { -74, 0, 0 } }
local FLICK = { RS = { 24, 0, 46 }, RE = { 4, 0, 0 }, RW = { -80, 0, 0 } }

-- 2 gyaku-kesa becomes nukitsuke: out of the scabbard and up across the body
Tech.Katana2 = {
	keys = {
		{ 0.42, K(SAYA_ARM, { W = { -22, 56, 16 }, R = { 0, 14, 0 } }) },
		{ 0.66, { W = { -20, 46, 0 } } },
		{ 1, { W = { -4, -30, 0 }, R = { -2, -14, 0 }, LS = { -30, 0, -10 }, LE = { 70, 0, 0 } } },
		{ 1.14, { RS = { 128, 0, 56 }, RE = { 6, 0, 0 }, RW = { -92, 0, 0 }, W = { 4, -42, 0 } } },
		{ 1.4, { RS = { 96, 0, 20 }, RE = { 40, 0, 0 }, RW = { -80, 0, 0 }, W = { 0, -22, 0 } } },
	},
	sink = { { 0.5, 0.5 }, { 1, 0.42 }, { 1.3, 0.36 } },
	feet = { { "L", 0.35, 1, -0.55, -1.2, 0.18 }, { "R", 1.1, 1.7, 0.55, -0.4, 0.18 } },
	saya = { { { 0.4, 0.25 }, { 0.55, 0 }, { 0.64, 0.1 }, { 0.84, 1.7 } } },
	left = { { 0.35, 1.1, "saya" }, { 1.6, 2, "hilt" } },
}
-- the finisher: home, a held breath, the draw, zanshin, chiburi, noto
Tech.KatanaIai = {
	keys = {
		{ 0.4, K(SAYA_ARM, { W = { -26, 60, 18 }, R = { 0, 18, 0 } }) },
		{ 0.72, { W = { -32, 66, 18 }, R = { -4, 20, 0 } } },
		{ 1, { W = { -14, -36, 0 }, R = { -4, -16, 0 }, LS = { -30, 0, -12 }, LE = { 74, 0, 0 } } },
		{ 1.07, K(OPEN, { W = { -12, -52, 0 }, R = { -4, -20, 0 } }) },
		{ 1.24, K(OPEN, { RS = { 96, 0, 78 }, W = { -10, -56, 0 } }) }, -- zanshin: nothing moves but the breath
		{ 1.36, { RS = { 128, 0, 34 }, RE = { 104, 0, 0 }, RW = { -30, 0, 0 }, W = { 4, -26, 0 }, R = { 0, -8, 0 } } }, -- the hand to the temple
		{ 1.46, K(FLICK, { W = { -14, -20, 0 } }) }, -- chiburi
		{ 1.54, K(FLICK, { W = { -12, -18, 0 } }) },
		{ 1.66, K(SAYA_ARM, { W = { -24, 60, 18 }, R = { 0, 16, 0 } }) },
		{ 1.84, { W = { -18, 52, 18 }, R = { 0, 12, 0 } } },
	},
	sink = { { 0.45, 0.6 }, { 0.75, 0.82 }, { 1, 0.95 }, { 1.26, 0.92 }, { 1.48, 0.62 }, { 1.7, 0.4 }, { 1.86, 0.2 } },
	feet = { { "L", 0.12, 0.45, -0.6, 0.95, 0.18 }, { "R", 0.5, 1, 0.55, -1.65, 0.18 }, { "L", 0.74, 1.06, -0.6, 1.35, 0.18 }, { "L", 1.34, 1.56, -0.6, 0.55, 0.18 }, { "R", 1.66, 1.92, 0.55, -0.5, 0.18 } },
	saya = { { { 0.34, 0.5 }, { 0.5, 0 }, { 0.72, 0.08 }, { 0.95, 1.8 } }, { { 1.62, 1.6 }, { 1.76, 0.25 }, { 1.82, 0 }, { 1.86, 0.05 }, { 1.95, 1.5 }, ease = 5 } },
	left = { { 0.26, 1.2, "saya" }, { 1.54, 1.94, "saya" } },
	home = { R = 1.95, L = 1.8 },
}
-- the skill: a long stillness, then nine studs in one step
Tech.KatanaFlash = {
	keys = {
		{ 0.3, K(SAYA_ARM, { W = { -26, 58, 18 }, R = { 0, 18, 0 } }) },
		{ 0.6, { W = { -36, 62, 16 }, R = { -8, 22, 0 } } },
		{ 0.84, { W = { -40, 66, 14 }, R = { -10, 24, 0 } } },
		{ 1, { W = { -18, -34, 0 }, R = { -8, -16, 0 }, LS = { -34, 0, -14 }, LE = { 70, 0, 0 } } },
		{ 1.08, K(OPEN, { RS = { 94, 0, 86 }, W = { -18, -58, 0 }, R = { -8, -20, 0 } }) },
		{ 1.32, { RS = { 90, 0, 90 }, W = { -20, -62, 0 } } },
		{ 1.44, K(FLICK, { W = { -8, -26, 0 }, R = { 0, -8, 0 } }) },
		{ 1.52, K(FLICK, { W = { -6, -22, 0 } }) },
		{ 1.64, K(SAYA_ARM, { W = { -23, 54, 14 }, R = { 0, 16, 0 } }) },
		{ 1.88, { W = { -24, 58, 20 }, R = { 0, 14, 0 } } },
	},
	sink = { { 0.3, 0.6 }, { 0.8, 1.02 }, { 1, 1.0 }, { 1.34, 0.95 }, { 1.52, 0.55 }, { 1.74, 0.3 }, { 1.88, 0.16 } },
	feet = { { "L", 0.08, 0.36, -0.65, 1.15, 0.18 }, { "R", 0.78, 1, 0.55, -1.7, 0.18 }, { "L", 0.86, 1.02, -0.6, 1.4, 0.18 }, { "L", 1.36, 1.56, -0.6, 0.6, 0.18 } },
	saya = { { { 0.26, 0.5 }, { 0.38, 0 }, { 0.8, 0.12 }, { 0.96, 1.8 } }, { { 1.6, 1.6 }, { 1.75, 0.25 }, { 1.82, 0 }, { 1.86, 0.05 }, { 1.95, 1.5 }, ease = 5 } },
	left = { { 0.2, 1.24, "saya" }, { 1.52, 1.94, "saya" } },
	home = { R = 1.84, L = 1.9 },
}
-- the heavy: mae. Drawn up past the ear, both hands overhead, and down to one knee
Tech.KatanaJodan = {
	keys = {
		{ 0.24, K(SAYA_ARM, { W = { -14, 38, 0 }, R = { 0, 12, 0 } }) },
		{ 0.5, { RS = { 128, 0, -40 }, RE = { 64, 0, 0 }, RW = { -120, 0, 0 }, W = { 6, 24, 0 }, LS = { 40, 0, 0 }, LE = { 80, 0, 0 } } }, -- the flat slides past the left ear
		{ 0.74, { RS = { 178, 0, -6 }, RE = { 56, 0, 0 }, RW = { 4, 0, 0 }, W = { 16, 0, 0 }, R = { 6, 0, 0 }, LS = { 170, 0, 10 }, LE = { 60, 0, 0 } } },
		{ 0.88, { W = { 22, 0, 0 }, R = { 8, 0, 0 } } },
		{ 1, { W = { -20, 4, 0 }, R = { -6, 0, 0 } } },
		{ 1.08, { RS = { 40, 0, -10 }, RE = { 6, 0, 0 }, RW = { -56, 0, 0 }, W = { -30, 6, 0 }, R = { -10, 0, 0 } } },
		{ 1.32, { RS = { 42, 0, -10 }, W = { -28, 6, 0 } } },
		{ 1.5, K(FLICK, { W = { -8, -26, 0 }, R = { 0, -6, 0 }, LS = { -8, 0, -8 }, LE = { 76, 0, 0 } }) },
		{ 1.62, K(FLICK, { W = { -6, -22, 0 } }) },
	},
	sink = { { 0.26, 0.5 }, { 0.6, 0.1 }, { 0.84, 0.02 }, { 1, 0.7 }, { 1.06, 1.12 }, { 1.34, 1.1 }, { 1.6, 0.5 }, { 1.84, 0.12 } },
	feet = { { "R", 0.52, 1, 0.5, -1.25, 0.55 }, { "L", 0.8, 1.06, -0.55, 1.15, 0.18 }, { "L", 1.36, 1.6, -0.55, 0.5, 0.18 } },
	saya = { { { 0.18, 0.5 }, { 0.27, 0 }, { 0.32, 0.1 }, { 0.42, 1.6 } } },
	left = { { 0.12, 0.42, "saya" }, { 0.72, 1.34, "hilt", 5 }, { 1.5, 1.66, "saya" }, { 1.9, 2, "hilt" } },
}
-- the running cut is drawn on the run and passes through
Tech.KatanaSprint = {
	keys = {
		{ 0.36, K(SAYA_ARM, { W = { -24, 40, 0 }, R = { -6, 12, 0 } }) },
		{ 0.7, { W = { -32, 50, 0 }, R = { -10, 16, 0 } } },
		{ 1, { W = { -18, -32, 0 }, R = { -8, -14, 0 }, LS = { -34, 0, -14 }, LE = { 66, 0, 0 } } },
		{ 1.1, K(OPEN, { RS = { 96, 0, 84 }, W = { -14, -56, 0 }, R = { -6, -18, 0 } }) },
		{ 1.36, { RS = { 92, 0, 86 }, W = { -12, -58, 0 } } },
		{ 1.62, K(FLICK, { W = { -4, -20, 0 }, R = { 0, -6, 0 } }) },
	},
	sink = { { 0.5, 0.6 }, { 1, 0.9 }, { 1.36, 0.88 }, { 1.7, 0.36 } },
	feet = { { "R", 0.4, 1, 0.55, -1.6, 0.2 }, { "L", 0.55, 0.9, -0.55, 1.2, 0.18 }, { "L", 1.36, 1.66, -0.5, 0.4, 0.18 } },
	saya = { { { 0.32, 0.4 }, { 0.5, 0 }, { 0.68, 0.1 }, { 0.94, 1.7 } } },
	left = { { 0.24, 1.2, "saya" }, { 1.8, 2, "hilt" } },
}

-- RAPIER -------------------------------------------------------------------------
-- the finisher: the point slips under, the hand goes up beside the ear, the free hand measures the
-- target, then the whole body goes in behind the point; the blade is torn free, the enemy saluted
Tech.DestrezaStoccata = {
	keys = {
		{ 0.2, { RS = { 72, 0, 22 }, RE = { 30, 0, 0 }, RW = { -128, 0, 0 }, W = { -4, 0, 0 }, LS = { 24, 0, -12 }, LE = { 60, 0, 0 } } },
		{ 0.55, { RS = { 122, 0, 26 }, RE = { 88, 0, 0 }, RW = { -216, 0, 0 }, W = { 16, -36, 0 }, R = { 6, -30, 0 }, LS = { 88, 0, 14 }, LE = { 4, 0, 0 } } },
		{ 0.8, { RS = { 126, 0, 30 }, RE = { 96, 0, 0 }, RW = { -226, 0, 0 }, W = { 22, -44, 0 }, R = { 8, -32, 0 }, LS = { 92, 0, 8 } } },
		{ 1, { W = { -20, 34, 0 }, R = { -12, -26, 0 }, LS = { -50, 0, -34 }, LE = { 10, 0, 0 } } },
		{ 1.08, { RS = { 98, 0, -4 }, RE = { 0, 0, 0 }, RW = { -96, 0, 0 }, W = { -28, 48, 0 }, R = { -14, -30, 0 }, LS = { -66, 0, -38 }, LE = { 2, 0, 0 } } },
		{ 1.26, { RS = { 100, 0, -6 }, RW = { -97, 0, 0 }, W = { -31, 52, 0 }, LS = { -70, 0, -38 } } },
		{ 1.4, { RS = { 62, 0, 30 }, RE = { 96, 0, 0 }, RW = { -152, 0, 0 }, W = { 12, -30, 0 }, R = { 4, -20, 0 }, LS = { 36, 0, -16 }, LE = { 40, 0, 0 } } }, -- torn free
		{ 1.56, { RS = { 56, 0, -34 }, RE = { 112, 0, 0 }, RW = { -78, 0, 0 }, W = { 6, 6, 0 }, R = { 0, -14, 0 }, LS = { -26, 0, -26 }, LE = { 86, 0, 0 } } }, -- salute
		{ 1.7, { RS = { 58, 0, -34 }, RE = { 112, 0, 0 }, RW = { -78, 0, 0 }, W = { 6, 4, 0 } } },
		{ 1.83, { RS = { 40, 0, 50 }, RE = { 4, 0, 0 }, RW = { -74, 0, 0 }, W = { 4, -20, 0 }, LS = { -26, 0, -40 }, LE = { 60, 0, 0 } } },
	},
	sink = { { 0.2, 0.2 }, { 0.6, 0.52 }, { 0.8, 0.56 }, { 1, 0.96 }, { 1.1, 1.08 }, { 1.28, 1.06 }, { 1.44, 0.5 }, { 1.58, 0.02 }, { 1.72, 0.0 } },
	feet = { { "R", 0.1, 0.5, 0.35, -0.95, 0.3 }, { "R", 0.7, 1, 0.35, -1.6, 0.4 }, { "L", 0.86, 1.1, -0.35, 1.5, 0.18 }, { "R", 1.28, 1.5, 0.3, -0.25, 0.18 }, { "L", 1.3, 1.52, -0.3, 0.3, 0.18 } },
	aim = { { 0.45, 0.84, Vector3.new(0, -0.05, -1).Unit } },
}
-- the heavy: passata sotto. The body drops under the enemy's blade onto the free hand, the point goes up into them
Tech.DestrezaHeavy = {
	keys = {
		{ 0.25, { RS = { 84, 0, 30 }, RE = { 24, 0, 0 }, RW = { -118, 0, 0 }, W = { 10, -4, 0 }, LS = { 10, 0, -30 }, LE = { 60, 0, 0 } } },
		{ 0.6, { RS = { 58, 0, 24 }, RE = { 96, 0, 0 }, RW = { -150, 0, 0 }, W = { 20, -34, 0 }, R = { 6, -30, 0 }, LS = { 70, 0, 0 }, LE = { 30, 0, 0 } } },
		{ 0.82, { RS = { 54, 0, 26 }, RE = { 104, 0, 0 }, RW = { -156, 0, 0 }, W = { 24, -40, 0 } } },
		{ 1, { RS = { 122, 0, 0 }, RE = { 3, 0, 0 }, RW = { -80, 0, 0 }, W = { -34, 30, -6 }, R = { -14, -20, 0 }, LS = { 30, 0, -30 }, LE = { 10, 0, 0 } } },
		{ 1.1, { RS = { 128, 0, 0 }, RE = { 0, 0, 0 }, RW = { -78, 0, 0 }, W = { -46, 34, -8 }, R = { -20, -20, 0 } } },
		{ 1.36, { RS = { 130, 0, 0 }, W = { -46, 36, -8 } } },
		{ 1.62, { RS = { 70, 0, 20 }, RE = { 60, 0, 0 }, RW = { -124, 0, 0 }, W = { 4, -10, 0 }, R = { 0, -25, 0 }, LS = { 10, 0, -30 }, LE = { 60, 0, 0 } } },
	},
	sink = { { 0.25, 0.16 }, { 0.8, 0.5 }, { 1, 1.0 }, { 1.08, 1.16 }, { 1.38, 1.14 }, { 1.66, 0.4 }, { 1.85, 0.05 } },
	feet = { { "R", 0.3, 0.62, 0.35, -0.85, 0.2 }, { "R", 0.74, 1, 0.45, -1.35, 0.3 }, { "L", 0.86, 1.06, -0.4, 1.75, 0.18 }, { "L", 1.4, 1.62, -0.35, 0.5, 0.18 } },
	aim = { { 0.5, 0.86, Vector3.new(0, 0.05, -1).Unit } },
	left = { { 1, 1.34, Vector3.new(-1.1, 0, -1.55), 4 } },
}

-- GREAT AXE ----------------------------------------------------------------------
-- the heavy: the head is dragged behind, hauled over by the whole body and buried; then wrenched free
Tech.AxeHeavy = {
	keys = {
		{ 0.3, { RS = { 14, 0, 40 }, RE = { 10, 0, 0 }, RW = { -120, 0, 0 }, W = { -26, -46, 0 }, R = { -6, -16, 0 } } }, -- the head falls back and drags
		{ 0.52, { RS = { 60, 0, 60 }, RE = { 20, 0, 0 }, RW = { -60, 0, 0 }, W = { -10, -50, 0 }, R = { 0, -18, 0 } } },
		{ 0.8, { RS = { 172, 0, 10 }, RE = { 62, 0, 0 }, RW = { 6, 0, 0 }, W = { 26, -16, 0 }, R = { 10, -6, 0 } } },
		{ 0.92, { RS = { 178, 0, 6 }, W = { 30, -8, 0 }, R = { 12, 0, 0 } } },
		{ 1, { W = { -26, 10, 0 }, R = { -10, 4, 0 } } },
		{ 1.06, { RS = { 74, 0, -6 }, RE = { 6, 0, 0 }, RW = { -66, 0, 0 }, W = { -46, 14, 0 }, R = { -18, 6, 0 } } },
		{ 1.34, { W = { -48, 14, 0 } } },
		{ 1.44, { W = { -26, -14, 0 }, R = { 4, -4, 0 } } }, -- a heave that fails
		{ 1.5, { W = { -40, 6, 0 }, R = { -10, 0, 0 } } },
		{ 1.64, { RS = { 40, 0, 6 }, RE = { 70, 0, 0 }, RW = { -50, 0, 0 }, W = { 18, -30, 0 }, R = { 8, -8, 0 } } }, -- and one that does not
	},
	sink = { { 0.3, 0.62 }, { 0.6, 0.5 }, { 0.88, 0.04 }, { 1, 0.72 }, { 1.06, 1.14 }, { 1.36, 1.1 }, { 1.44, 0.8 }, { 1.5, 0.98 }, { 1.66, 0.5 }, { 1.86, 0.2 } },
	feet = { { "R", 0.06, 0.3, 0.75, 0.85, 0.18 }, { "R", 0.6, 1, 0.6, -1.25, 0.7 }, { "L", 0.84, 1.06, -0.65, 1.2, 0.18 }, { "L", 1.34, 1.46, -0.65, -0.5, 0.2 }, { "R", 1.66, 1.88, 0.6, 0.1, 0.18 } },
	spread = 3,
}

function Master(set, move, grade)
	local o = table.clone(KIND[WEIGHT[set.id] or "medium"][move.kind == "skill" and "heavy" or move.kind] or { deep = 0, wide = 1, arch = 10, push = 0.8 })
	if move.type == "thrust" then o.deep, o.arch = o.deep * 0.75, o.arch * 0.5 end -- the point must stay on its line
	-- a long shaft held at the hip cannot follow hips that drop as far as a swordsman's
	if move.type == "thrust" and (set.id == "InfantrySpear" or set.id == "Qiang" or set.id == "Hoplite" or set.id == "Bo") then
		o.deep, o.arch, o.wide = o.deep * 0.66, o.arch * 0.8, 1 + (o.wide - 1) * 0.7
	end
	if grade == "adept" then -- half way there; lights and jump attacks are still a beginner's
		o.deep, o.wide, o.arch, o.push = o.deep * 0.5, 1 + (o.wide - 1) * 0.5, o.arch * 0.5, o.push * 0.5
	else
		o.tech = Tech[move.id]
	end
	return o
end

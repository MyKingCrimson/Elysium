-- Flair: what a fighter does around the blow because they can. Read by animate.luau only:
-- the movesets, the frame data and the server's hit path do not know about it.
--   post  = key poses in the recovery { at = share of the recovery, pose (over the guard) }
--   twirl = whole turns of the weapon in the hand { phase "wind" or "back", from, to (shares), turns, joint, axis }
-- A turn about RW y wheels the weapon round the line of the forearm, so it never cuts the arm:
-- arm up = overhead, arm out = beside the body, arm forward = a disc in front.
-- Two-handed weapons let the left hand go from the first turn to the last (`free`).
--!nocheck
local Flair = {}
local LF = { LS = { -14, 0, -42 }, LE = { 38, 0, 0 } } -- the free hand thrown out for balance
local function P(over, body) local p = table.clone(over) for k, v in pairs(body or {}) do p[k] = v end return p end
local UP = { RS = { 168, 0, 14 }, RE = { 6, 0, 0 }, RW = { 0, 0, 0 }, W = { 8, -12, 0 }, LS = LF.LS, LE = LF.LE }
local SIDE = { RS = { 14, 0, 84 }, RE = { 6, 0, 0 }, RW = { 0, 0, 0 }, W = { 3, -26, -3 }, LS = LF.LS, LE = LF.LE }
local FRONT = { RS = { 92, 0, 10 }, RE = { 8, 0, 0 }, RW = { 0, 0, 0 }, W = { 2, 12, 0 }, LS = { -24, 0, -34 }, LE = { 46, 0, 0 } }
-- the hips and shoulders sway against the turning weapon, so the body is not a stand for the arm
local function sway(pose, s)
	local w = pose.W or { 0, 0, 0 }
	return P(pose, { W = { w[1] + 5 * s, w[2] + 20 * s, w[3] - 5 * s }, R = { 2 * s, -12 * s, 5 * s } })
end
local function wind(a, b, n, j, c) return { phase = "wind", from = a, to = b, turns = n, joint = j or "RW", axis = c or 2 } end
local function back(a, b, n, j, c) return { phase = "back", from = a, to = b, turns = n, joint = j or "RW", axis = c or 2 } end
local function at(t, pose) return { at = t, pose = pose } end
local function wheel(arm, body, a, b, n, extra) -- hold the arm out while the weapon goes round once
	local pose = P(arm, body)
	local f = { post = { at(a + 0.06, sway(pose, -1)), at(b - 0.08, sway(pose, 1)) }, twirl = { back(a, b, n or 1) } }
	for k, v in pairs(extra or {}) do f[k] = v end
	return f
end

-- knives: the blade flips through the fingers
local KNIFE = { RS = { 62, 0, 46 }, RE = { 44, 0, 0 }, RW = { -10, 0, 0 }, W = { -2, -14, 0 }, LS = { 34, 0, -14 }, LE = { 84, 0, 0 } }
Flair.Dagger4 = { twirl = { back(0.3, 0.95, 1) } }
Flair.DaggerKick = wheel(KNIFE, nil, 0.3, 0.74, 1)
Flair.DaggerHeavy = { post = { at(0.38, sway(KNIFE, -1)), at(0.6, sway(KNIFE, 1)) }, twirl = { wind(0.15, 0.95, 1), back(0.3, 0.78, -1) } }
-- the claw turns on its finger ring
local CLAW = { RS = { 58, 0, 30 }, RE = { 70, 0, 0 }, RW = { -185, 0, 0 }, W = { -6, -8, 0 }, LS = { 62, 0, 4 }, LE = { 96, 0, 0 } }
Flair.Silat3 = { twirl = { back(0.3, 0.95, 1, "RW", 1) } }
Flair.SilatKick = { post = { at(0.32, sway(CLAW, -1)), at(0.66, sway(CLAW, 1)) }, twirl = { back(0.24, 0.5, 1, "RW", 1), back(0.54, 0.82, -1, "RW", 1) } }
Flair.SilatHeavy = { post = { at(0.34, sway(CLAW, -1)), at(0.62, sway(CLAW, 1)) }, twirl = { wind(0.1, 0.95, 1, "RW", 1), back(0.3, 0.74, -1, "RW", 1) } }
-- arming sword: a wheel beside the body
Flair.SwordShove = wheel(SIDE, { W = { 6, -30, -4 } }, 0.3, 0.74, 1)
Flair.SwordHeavy = { post = { at(0.4, sway(SIDE, -1)), at(0.6, sway(SIDE, 1)) }, twirl = { wind(0.1, 1, 1), back(0.28, 0.76, -1) } }
-- rapier: the salute, then the point swished out and down
local SALUTE = { RS = { 58, 0, -30 }, RE = { 108, 0, 0 }, RW = { -84, 0, 0 }, W = { 8, 4, 0 }, R = { 0, -8, 0 }, LS = { -26, 0, -30 }, LE = { 84, 0, 0 } }
local SWISH = { RS = { 44, 0, 62 }, RE = { 4, 0, 0 }, RW = { -72, 0, 0 }, W = { 8, -22, 0 }, R = { 0, -14, 0 }, LS = { -30, 0, -44 }, LE = { 60, 0, 0 } }
Flair.DestrezaShove = { post = { at(0.34, SALUTE), at(0.46, SALUTE), at(0.66, SWISH) } }
Flair.DestrezaHeavy = { post = { at(0.38, SALUTE), at(0.48, SALUTE), at(0.68, SWISH) } }
Flair.Destreza3 = { twirl = { back(0.25, 0.95, 1) } }
-- longsword: too long to wheel beside the body
local ALBER = { RS = { 20, 0, -8 }, RE = { 14, 0, 0 }, RW = { -84, 0, 0 }, W = { -16, 8, 0 } }
Flair.LongScheitel = { post = { at(0.22, ALBER), at(0.42, sway(UP, -1)), at(0.62, sway(UP, 1)) }, twirl = { back(0.32, 0.76, 1) } }
Flair.LongZorn = { post = { at(0.4, sway(UP, -1)), at(0.6, sway(UP, 1)) }, twirl = { wind(0.1, 1, 1), back(0.28, 0.76, -1) } }
-- katana: the blade is flicked clean and goes home
local FLICK = { RS = { 30, 0, 52 }, RE = { 4, 0, 0 }, RW = { -80, 0, 0 }, W = { -6, -24, 0 }, LS = { -10, 0, -8 }, LE = { 72, 0, 0 } }
local HOME = { RS = { 22, 0, -72 }, RE = { 76, 0, 0 }, RW = { 108, 0, 0 }, LS = { -8, 0, -6 }, LE = { 72, 0, 0 }, W = { -4, 20, 0 } }
Flair.KatanaJodan = { post = { at(0.36, P(FRONT, { RS = { 78, 0, 30 } })), at(0.62, FLICK) }, twirl = { back(0.24, 0.58, 1) }, free = true }
Flair.KatanaFlash = { post = { at(0.2, P(FLICK, { RS = { 92, 0, 80 }, W = { -14, -46, 0 } })), at(0.36, FLICK), at(0.44, FLICK), at(0.68, HOME) } }
-- sabre: moulinets, and a salute from the hussar
Flair.SabreWheel = wheel(FRONT, { RS = { 96, 0, 24 } }, 0.3, 0.74, 1)
Flair.SabreCleave = { post = { at(0.38, P(SALUTE, { R = { 0, -20, 0 } })), at(0.5, P(SALUTE, { R = { 0, -20, 0 } })), at(0.68, SWISH) }, twirl = { wind(0.1, 1, 1), back(0.44, 0.9, -1) } }
Flair.Sabre3 = { twirl = { back(0.2, 0.95, 1) } }
-- greatsword: too heavy to stop, so it goes once round overhead and drops on the shoulder
Flair.GreatFall = { post = { at(0.2, { RS = { 34, 0, -10 }, RE = { 6, 0, 0 }, RW = { -70, 0, 0 }, W = { -34, 6, 0 } }), at(0.42, sway(UP, -1)), at(0.62, sway(UP, 1)) }, twirl = { back(0.34, 0.74, 1) } }
Flair.GreatPendulum = wheel(UP, nil, 0.3, 0.72, 1)
-- sword and shield: beating the rim
local function beat(open, shut) return { post = { at(0.3, open), at(0.41, shut), at(0.52, open), at(0.63, shut) } } end
local GO = { RS = { 58, 0, 34 }, RE = { 92, 0, 0 }, RW = { -20, 0, 0 }, LS = { 62, 0, 10 }, LE = { 84, 0, 0 }, W = { 6, -16, 0 } }
local GS = { RS = { 74, 0, -16 }, RE = { 74, 0, 0 }, RW = { -20, 0, 0 }, LS = { 70, 0, 20 }, LE = { 78, 0, 0 }, W = { 2, 6, 0 } }
Flair.GladiusDrive, Flair.GladiusCharge = beat(GO, GS), beat(GO, GS)
Flair.VikingSplit = beat(GO, GS)
Flair.VikingLeap = wheel(FRONT, { RS = { 88, 0, 34 }, LS = { 44, 0, 4 }, LE = { 94, 0, 0 }, W = { 2, -8, 0 } }, 0.3, 0.72, 1)
Flair.HopliteOthismos = beat(P(GO, { RS = { 120, 0, 36 }, RE = { 60, 0, 0 }, RW = { 20, 0, 0 } }), P(GS, { RS = { 112, 0, 2 }, RE = { 50, 0, 0 }, RW = { 20, 0, 0 } }))
Flair.HopliteLunge = wheel(UP, { LS = { 40, 0, 0 }, LE = { 92, 0, 0 } }, 0.28, 0.74, 1)
-- shafts: once round overhead
Flair.SpearShove = wheel(UP, nil, 0.28, 0.74, 1)
Flair.SpearHeavy = wheel(UP, nil, 0.3, 0.76, 1)
Flair.StaffSweep = { post = { at(0.32, sway(UP, -1)), at(0.64, sway(UP, 1)) }, twirl = { back(0.36, 0.78, 1) } }
Flair.StaffHeavy = { post = { at(0.4, sway(UP, -1)), at(0.62, sway(UP, 1)) }, twirl = { wind(0.05, 1, 1), back(0.3, 0.76, -1) } }
Flair.BoWheel = wheel(FRONT, nil, 0.26, 0.74, 1)
Flair.BoSlam = { post = { at(0.38, sway(FRONT, -1)), at(0.62, sway(FRONT, 1)) }, twirl = { wind(0.05, 1, 1), back(0.28, 0.76, -1) } }
Flair.MoonGibbous = wheel(UP, nil, 0.3, 0.74, 1)
Flair.MoonFull = wheel(UP, { W = { 6, 10, 0 } }, 0.3, 0.74, -1)
Flair.SunSecond = { post = { at(0.3, sway(UP, -1)), at(0.6, sway(UP, 1)) }, twirl = { back(0.24, 0.7, 1) } }
Flair.SunEclipse = wheel(UP, nil, 0.3, 0.74, 1)
Flair.AxeShove = wheel(UP, nil, 0.3, 0.74, 1)
Flair.AxeHeavy = { post = { at(0.42, sway(UP, -1)), at(0.62, sway(UP, 1)) }, twirl = { back(0.34, 0.78, 1) } }
-- the berserker throws his arms wide and roars
local ROAR = { RS = { 12, 0, 74 }, RE = { 34, 0, 0 }, RW = { -30, 0, 0 }, LS = { 12, 0, -74 }, LE = { 34, 0, 0 }, W = { 24, 0, 0 }, R = { 4, 0, 0 }, N = { 26, 0, 0 } }
Flair.BerserkCharge = { post = { at(0.3, ROAR), at(0.6, P(ROAR, { W = { 28, 0, 0 } })) }, free = true }
Flair.BerserkHeavy = { post = { at(0.38, ROAR), at(0.64, P(ROAR, { W = { 28, 0, 0 } })) }, free = true }
Flair.MaceCrown = wheel(SIDE, { LS = { 30, 0, -10 }, LE = { 80, 0, 0 } }, 0.28, 0.74, 1)
Flair.MaceCrush = { post = { at(0.4, sway(SIDE, -1)), at(0.6, sway(SIDE, 1)) }, twirl = { wind(0.05, 1, 1), back(0.28, 0.76, -1) } }
-- pairs: both hands at once, mirrored
local BOTH = { RS = { 62, 0, 58 }, RE = { 24, 0, 0 }, RW = { 0, 0, 0 }, LS = { 62, 0, -58 }, LE = { 24, 0, 0 }, LW = { 0, 0, 0 }, W = { 4, 0, 0 } }
local function pair(a, b) return { post = { at(a + 0.08, sway(BOTH, -1)), at(b - 0.12, sway(BOTH, 1)) }, twirl = { back(a, b, 1), back(a, b, -1, "LW") } } end
Flair.KaliRedonda, Flair.KaliCross = pair(0.28, 0.78), pair(0.3, 0.8)
Flair.TwinSwallow, Flair.TwinCrescent = pair(0.28, 0.74), pair(0.3, 0.78)
-- bare hands
local OPEN = { RS = { 34, 0, 60 }, RE = { 40, 0, 0 }, LS = { 34, 0, -60 }, LE = { 40, 0, 0 }, W = { 14, 0, 0 }, N = { 10, 0, 0 } }
local FISTS = { RS = { 66, 0, -26 }, RE = { 74, 0, 0 }, LS = { 66, 0, 26 }, LE = { 74, 0, 0 }, W = { -8, 0, 0 } }
Flair.FistShove = { post = { at(0.3, P(FISTS, { RS = { 58, 0, 10 }, LS = { 58, 0, -10 } })), at(0.42, FISTS), at(0.52, P(FISTS, { RS = { 58, 0, 8 }, LS = { 58, 0, -8 } })), at(0.62, FISTS) } }
Flair.FistHeavy = { post = { at(0.4, OPEN), at(0.6, FISTS) } }
local PALM = { RS = { 60, 0, -34 }, RE = { 84, 0, 0 }, LS = { 58, 0, 18 }, LE = { 88, 0, 0 }, W = { -6, 14, 0 } }
Flair.BrawlOverhand = { post = { at(0.34, OPEN), at(0.6, P(OPEN, { W = { 20, 0, 0 }, N = { 16, 0, 0 } })) } }
Flair.BrawlTackle = { post = { at(0.36, P(OPEN, { LS = { 58, 0, 14 }, LE = { 88, 0, 0 } })), at(0.48, PALM), at(0.62, PALM) } }
Flair.MuayTeep = { post = { at(0.38, P(FISTS, { RS = { 104, 0, -18 }, RE = { 108, 0, 0 }, LS = { 104, 0, 18 }, LE = { 108, 0, 0 } })), at(0.6, P(FISTS, { RS = { 104, 0, -18 }, RE = { 108, 0, 0 }, LS = { 104, 0, 18 }, LE = { 108, 0, 0 } })) } }
Flair.MuayFlyingKnee = { post = { at(0.38, OPEN), at(0.62, P(FISTS, { RS = { 88, 0, -18 }, RE = { 100, 0, 0 }, LS = { 88, 0, 18 }, LE = { 100, 0, 0 } })) } }

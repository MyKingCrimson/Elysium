-- The master versions: how a fighter at the top of a weapon moves. Read by animate.luau.
-- The movesets, the frame data and the server's hit path do not know about it: a master
-- strikes at the same moment and the same place as a beginner, with a body that does far more.
--   leap   studs the body leaves the ground in the wind-up; it lands with the blow
--   legs   what the legs do in the air: "split" (a knee driven up, the other leg trailing), "tuck", "dive"
--   deep   how much further the hips sink into the blow (studs)
--   wide   how much longer the stance of the blow is
--   arch   degrees the back bends away before the blow and folds into it
--   push   how much further the body and the free arm coil and are thrown
--   hop    studs of the light spring back into guard
--   post   key poses in the recovery { at = share of the recovery, pose (over the guard) }
--!nocheck
local WEIGHT = { -- light weapons are quick and springy, heavy ones shake the ground
	KnifeFighting = "light", Silat = "light", Rapier = "light", Kali = "light", TwinBlades = "light", Pugilism = "light", EightLimbs = "light",
	Greatsword = "heavy", DaneAxe = "heavy", Berserker = "heavy", Moonglaive = "heavy", Twinsun = "heavy", Mace = "heavy", Brawler = "heavy",
}
local KIND = {
	light = {
		light = { leap = 0.35, legs = "split", deep = 0.16, wide = 1.22, arch = 5, push = 0.7, hop = 0 },
		finisher = { leap = 1.3, legs = "split", deep = 0.3, wide = 1.35, arch = 12, push = 0.8, hop = 0.45 },
		heavy = { leap = 2.3, legs = "split", deep = 0.42, wide = 1.45, arch = 16, push = 0.9, hop = 0.5 },
		sprint = { leap = 1.0, legs = "dive", deep = 0.35, wide = 1.4, arch = 8, push = 0.7, hop = 0 },
	},
	medium = {
		light = { leap = 0.22, legs = "split", deep = 0.2, wide = 1.25, arch = 7, push = 0.7, hop = 0 },
		finisher = { leap = 1.5, legs = "split", deep = 0.36, wide = 1.4, arch = 16, push = 0.85, hop = 0 },
		heavy = { leap = 2.6, legs = "split", deep = 0.45, wide = 1.45, arch = 22, push = 0.95, hop = 0 },
		sprint = { leap = 1.1, legs = "dive", deep = 0.36, wide = 1.4, arch = 10, push = 0.75, hop = 0 },
	},
	heavy = {
		light = { leap = 0, legs = "split", deep = 0.28, wide = 1.3, arch = 10, push = 0.8, hop = 0 },
		finisher = { leap = 1.6, legs = "tuck", deep = 0.45, wide = 1.4, arch = 20, push = 0.95, hop = 0 },
		heavy = { leap = 2.6, legs = "tuck", deep = 0.5, wide = 1.4, arch = 26, push = 1, hop = 0 },
		sprint = { leap = 0.9, legs = "split", deep = 0.42, wide = 1.4, arch = 12, push = 0.8, hop = 0 },
	},
}
local AIRLEGS = { -- front and back leg: hip, knee, ankle pitch
	split = { { 84, -92, 10 }, { -46, -44, -30 } },
	tuck = { { 74, -112, 0 }, { 46, -104, -10 } },
	dive = { { 62, -40, -20 }, { -56, -22, -40 } },
}
local Moves = {}
local function P(over, body) local p = table.clone(over) for k, v in pairs(body or {}) do p[k] = v end return p end
local function at(t, pose) return { at = t, pose = pose } end
-- rapier and sabre: a duellist's salute, then the point swished out and down
local SALUTE = { RS = { 58, 0, -30 }, RE = { 108, 0, 0 }, RW = { -84, 0, 0 }, W = { 8, 4, 0 }, R = { 0, -8, 0 }, LS = { -26, 0, -30 }, LE = { 84, 0, 0 } }
local SWISH = { RS = { 44, 0, 62 }, RE = { 4, 0, 0 }, RW = { -72, 0, 0 }, W = { 8, -22, 0 }, R = { 0, -14, 0 }, LS = { -30, 0, -44 }, LE = { 60, 0, 0 } }
Moves.DestrezaShove = { post = { at(0.38, SALUTE), at(0.5, SALUTE), at(0.68, SWISH) } }
-- katana: the blade is flicked clean and goes home
local FLICK = { RS = { 30, 0, 52 }, RE = { 4, 0, 0 }, RW = { -80, 0, 0 }, W = { -6, -24, 0 }, LS = { -10, 0, -8 }, LE = { 72, 0, 0 } }
local HOME = { RS = { 22, 0, -72 }, RE = { 76, 0, 0 }, RW = { 108, 0, 0 }, LS = { -8, 0, -6 }, LE = { 72, 0, 0 }, W = { -4, 20, 0 } }
Moves.KatanaFlash = { leap = 0, deep = 0.55, wide = 1.6, post = { at(0.2, P(FLICK, { RS = { 92, 0, 80 }, W = { -14, -46, 0 } })), at(0.38, FLICK), at(0.46, FLICK), at(0.68, HOME) } }
Moves.KatanaIai = { leap = 0, deep = 0.5, wide = 1.55 } -- the draw is one long step along the ground
-- sword and shield: beating the rim
local function beat(open, shut) return { post = { at(0.34, open), at(0.45, shut), at(0.55, open), at(0.65, shut) } } end
local GO = { RS = { 58, 0, 34 }, RE = { 92, 0, 0 }, RW = { -20, 0, 0 }, LS = { 62, 0, 10 }, LE = { 84, 0, 0 }, W = { 6, -16, 0 } }
local GS = { RS = { 74, 0, -16 }, RE = { 74, 0, 0 }, RW = { -20, 0, 0 }, LS = { 70, 0, 20 }, LE = { 78, 0, 0 }, W = { 2, 6, 0 } }
Moves.GladiusDrive, Moves.VikingSplit = beat(GO, GS), beat(GO, GS)
-- the berserker throws his arms wide and roars
local ROAR = { RS = { 12, 0, 74 }, RE = { 34, 0, 0 }, RW = { -30, 0, 0 }, LS = { 12, 0, -74 }, LE = { 34, 0, 0 }, W = { 24, 0, 0 }, R = { 4, 0, 0 }, N = { 26, 0, 0 } }
Moves.BerserkCharge = { post = { at(0.36, ROAR), at(0.62, P(ROAR, { W = { 28, 0, 0 } })) } }

function Master(set, move, grade)
	local o = table.clone(KIND[WEIGHT[set.id] or "medium"][move.kind == "skill" and "heavy" or move.kind] or { leap = 0, legs = "tuck", deep = 0, wide = 1, arch = 10, push = 0.8, hop = 0 })
	if move.type == "thrust" then o.deep, o.arch = o.deep * 0.75, o.arch * 0.5 end -- the point must stay on its line
	-- a long shaft held at the hip cannot follow hips that drop as far as a swordsman's
	if move.type == "thrust" and (set.id == "InfantrySpear" or set.id == "Qiang" or set.id == "Hoplite" or set.id == "Bo") then
		o.deep, o.arch, o.wide = o.deep * 0.66, o.arch * 0.8, 1 + (o.wide - 1) * 0.7
	end
	for k, v in pairs(Moves[move.id] or {}) do o[k] = v end
	if grade == "adept" then -- half way there; lights and jump attacks are still a beginner's
		o.leap, o.deep, o.wide, o.arch, o.push, o.hop, o.post = o.leap * 0.45, o.deep * 0.5, 1 + (o.wide - 1) * 0.5, o.arch * 0.5, o.push * 0.5, 0, nil
	end
	return o
end

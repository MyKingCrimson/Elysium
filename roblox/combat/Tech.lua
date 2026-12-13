-- Elysium: Ringbearers — technique builders for moveset files (shared)
-- ModuleScript in ReplicatedStorage, named "Tech".
--
-- Moveset files describe attacks as wind / hit / follow poses (WeaponAnims
-- convention: degrees in parent space; RS x = arm forward and up, z = out to
-- the right; W and R y = turn left; blade angle above horizontal is about
-- RS + RE + RW). Writing those by hand for every cut is long, so these
-- builders make the three poses of a cut or thrust from a few numbers. The
-- result is ordinary pose data; a moveset can still override any joint.
--
--   T.cut(x0, z0, x1, z1, o)   slash: shoulder from (x0, z0) to (x1, z1)
--   T.thrust(x0, x1, o)        thrust: chambered at x0, extended at x1
--   T.pole(a, b, o)            two-handed shaft thrust / strike from explicit arm numbers
-- o (all optional):
--   e0, e1      elbow bend at wind / hit            cock   wrist at the wind-up
--   aim         blade angle above horizontal at the hit (default 15; 0 for thrusts)
--   tw          waist twist amplitude               lean0, lean   back-lean in the wind-up, forward lean in the hit
--   step        "R" | "L" | "deep" | "low" | "none" | "back"    legs at the hit
--   legs        leg pose of the wind-up (default: soft knees)
--   off         free hand: "guard" | "back" | "shield" | "check" | "hip" | "two" (two = left hand follows the weapon)
--   sy, wy      shoulder / wrist twist held through the move (pole weapons)
--   hand = "L"  mirrored: the left hand strikes
--   wind, hit, follow   joint overrides per pose

local T = {}

local function merge(dst, src)
	if src then
		for k, v in pairs(src) do dst[k] = v end
	end
	return dst
end

local SWAP = { RS = "LS", LS = "RS", RE = "LE", LE = "RE", RW = "LW", LW = "RW", RH = "LH", LH = "RH", RK = "LK", LK = "RK", RA = "LA", LA = "RA" }
local function mirror(pose)
	local out = {}
	for k, v in pairs(pose) do out[SWAP[k] or k] = { v[1], -v[2], -v[3] } end
	return out
end
T.mirror = mirror

local OFF = {
	guard = { { LS = { 30, 0, -20 }, LE = { 45, 0, 0 } }, { LS = { 15, 0, -28 }, LE = { 30, 0, 0 } } },
	back = { { LS = { -15, 0, -28 }, LE = { 65, 0, 0 } }, { LS = { -32, 0, -32 }, LE = { 30, 0, 0 } } },
	shield = { { LS = { 42, 0, 14 }, LE = { 92, 0, 0 } }, { LS = { 30, 0, 4 }, LE = { 96, 0, 0 } } },
	check = { { LS = { 55, 0, -5 }, LE = { 50, 0, 0 } }, { LS = { 32, 0, -10 }, LE = { 95, 0, 0 } } },
	hip = { { LS = { -8, 0, -6 }, LE = { 72, 0, 0 } }, { LS = { -14, 0, -8 }, LE = { 62, 0, 0 } } },
	low = { { LS = { 8, 0, -12 }, LE = { 30, 0, 0 } }, { LS = { -10, 0, -22 }, LE = { 20, 0, 0 } } },
	-- a second weapon in the off hand: chambered across the chest / trailing behind / held out in front
	stick = { { LS = { 62, 0, -12 }, LE = { 96, 0, 0 }, LW = { -30, 0, 0 } }, { LS = { 40, 0, -30 }, LE = { 70, 0, 0 }, LW = { -30, 0, 0 } } },
	rear = { { LS = { -20, 0, -30 }, LE = { 20, 0, 0 }, LW = { -60, 0, 0 } }, { LS = { -42, 0, -40 }, LE = { 10, 0, 0 }, LW = { -80, 0, 0 } } },
	fore = { { LS = { 86, 0, -5 }, LE = { 10, 0, 0 }, LW = { -82, 0, 0 } }, { LS = { 70, 0, -22 }, LE = { 30, 0, 0 }, LW = { -72, 0, 0 } } },
}

local STEP = {
	R = { RH = { 26, 0, 0 }, RK = { -18, 0, 0 }, LH = { -12, 0, 0 }, LK = { -6, 0, 0 } },
	L = { LH = { 26, 0, 0 }, LK = { -18, 0, 0 }, RH = { -12, 0, 0 }, RK = { -6, 0, 0 } },
	deep = { RH = { 48, 0, 0 }, RK = { -48, 0, 0 }, LH = { -32, 0, 0 }, LK = { -4, 0, 0 } },
	deepL = { LH = { 48, 0, 0 }, LK = { -48, 0, 0 }, RH = { -32, 0, 0 }, RK = { -4, 0, 0 } },
	low = { RH = { 34, 0, 0 }, RK = { -52, 0, 0 }, LH = { 22, 0, 0 }, LK = { -48, 0, 0 } },
	back = { RH = { -14, 0, 0 }, RK = { -10, 0, 0 }, LH = { 16, 0, 0 }, LK = { -22, 0, 0 } },
	wide = { RH = { 10, 0, 16 }, RK = { -24, 0, 0 }, LH = { 10, 0, -16 }, LK = { -24, 0, 0 } },
	none = {},
}
T.Step = STEP
local SOFT = { RK = { -18, 0, 0 }, LK = { -18, 0, 0 }, RH = { 8, 0, 0 }, LH = { 8, 0, 0 } }

local function finish(o, wind, hit, follow, turn)
	local tw = o.tw or 28
	local lean0, lean = o.lean0 or 4, o.lean or 12
	local wy = o.wy0 -- explicit wind twist
	wind.W = { lean0, wy or -turn * tw, 0 }
	hit.W = { -lean, turn * tw * 0.85, 0 }
	follow.W = { -lean - 3, turn * tw * 1.15, 0 }
	merge(wind, o.legs or SOFT)
	local st = STEP[o.step or "R"] or STEP.R
	merge(hit, st)
	merge(follow, st)
	if o.rootLean then
		hit.R = { -o.rootLean, 0, 0 }
		follow.R = { -o.rootLean, 0, 0 }
	end
	local off = o.off or "guard"
	if off ~= "two" then
		local p = OFF[off] or OFF.guard
		merge(wind, p[1])
		merge(hit, p[2])
		merge(follow, p[2])
	end
	merge(wind, o.wind)
	merge(hit, o.hit)
	merge(follow, o.follow)
	if o.hand == "L" then
		return { wind = mirror(wind), hit = mirror(hit), follow = mirror(follow) }
	end
	return { wind = wind, hit = hit, follow = follow }
end

-- Slash. The shoulder travels from (x0, z0) to (x1, z1); the waist uncoils
-- the same way and the elbow snaps straight.
function T.cut(x0, z0, x1, z1, o)
	o = o or {}
	local e0, e1 = o.e0 or 55, o.e1 or 3
	local aim = o.aim or 15
	local sy, wy = o.sy or 0, o.wy or 0
	local dx, dz = x1 - x0, z1 - z0
	local over = o.over or 0.28
	local wind = { RS = { x0, sy, z0 }, RE = { e0, 0, 0 }, RW = { o.cock or -5, wy, 0 } }
	local hit = { RS = { x1, sy, z1 }, RE = { e1, 0, 0 }, RW = { aim - x1 - e1, wy, 0 } }
	local follow = { RS = { x1 + dx * over, sy, z1 + dz * over }, RE = { e1 + 4, 0, 0 }, RW = { aim - x1 - e1 - 6, wy, 0 } }
	-- the body turns the way the blade travels: right-to-left is a turn to the left
	local turn = o.turn or ((math.abs(dz) > 12) and (dz < 0 and 1 or -1) or 0)
	return finish(o, wind, hit, follow, turn)
end

-- Thrust. Chambered with a bent elbow at shoulder angle x0, driven out to x1.
function T.thrust(x0, x1, o)
	o = o or {}
	local e0, e1 = o.e0 or 100, o.e1 or 3
	local aim, aim0 = o.aim or 0, o.aim0 or 12
	local z0, z1 = o.z0 or 12, o.z or 0
	local sy, wy = o.sy or 0, o.wy or 0
	local wind = { RS = { x0, sy, z0 }, RE = { e0, 0, 0 }, RW = { aim0 - x0 - e0, wy, 0 } }
	local hit = { RS = { x1, sy, z1 }, RE = { e1, 0, 0 }, RW = { aim - x1 - e1, wy, 0 } }
	local follow = { RS = { x1 + 4, sy, z1 }, RE = { math.max(0, e1 - 3), 0, 0 }, RW = { aim - x1 - e1 - 3, wy, 0 } }
	o.tw = o.tw or 22
	o.lean0 = o.lean0 or 0
	-- the striking shoulder comes forward: a turn to the left for the right hand
	return finish(o, wind, hit, follow, o.turn or 1)
end

-- Explicit arm numbers for shaft weapons: a and b are { RSx, RE, RWx } at the
-- wind-up and the hit. The left hand follows the shaft (off = "two").
function T.pole(a, b, o)
	o = o or {}
	local sy, wy = o.sy or 20, o.wy or 15
	local z0, z1 = o.z0 or -30, o.z or -25
	local wind = { RS = { a[1], sy, z0 }, RE = { a[2], 0, 0 }, RW = { a[3], wy, 0 } }
	local hit = { RS = { b[1], sy, z1 }, RE = { b[2], 0, 0 }, RW = { b[3], wy, 0 } }
	local follow = { RS = { b[1] + 5, sy, z1 }, RE = { math.max(0, b[2] - 3), 0, 0 }, RW = { b[3] - 4, wy, 0 } }
	o.off = o.off or "two"
	o.tw = o.tw or 18
	o.lean0 = o.lean0 or 0
	local res = finish(o, wind, hit, follow, o.turn or 1)
	-- bladed stance: the body stays side-on
	local ry = o.ry or -32
	for _, p in pairs(res) do
		p.R = { (p.R and p.R[1]) or 0, ry, 0 }
	end
	return res
end

-- Adds a move's bookkeeping to a pose triple:
--   T.move("Long1", "light", "slash", { 12, 4, 15 }, T.cut(...), { lunge = 3, zone = "high" })
function T.move(id, kind, type_, frames, poses, extra)
	local m = { id = id, kind = kind, type = type_, f = frames, wind = poses.wind, hit = poses.hit, follow = poses.follow }
	return merge(m, extra)
end

-- A move from an old three-pose swing (WeaponAnims.Swings). Clips.bake keeps
-- the old exaggeration for these, so they read as they always did.
function T.legacy(swing, id, type_, frames, extra)
	local m = { id = id, type = type_, f = frames, wind = swing.wind, hit = swing.hit, follow = swing.follow,
		lunge = (swing.lunge or 0) * 0.2, zone = swing.zone, legacy = true }
	return merge(m, extra)
end

-- Legs for moves in the air: knees tucked through the whole move.
T.Tuck = { RH = { 42, 0, 0 }, RK = { -72, 0, 0 }, LH = { 14, 0, 0 }, LK = { -46, 0, 0 } }
function T.airborne(poses, landing)
	for name, p in pairs(poses) do
		merge(p, (name == 'follow' and landing) or T.Tuck)
	end
	return poses
end

-- A parry: the guard snaps into `deflect`, holds through the window, eases to `settle`.
function T.parry(deflect, settle)
	return { deflect = deflect, settle = settle }
end

return T

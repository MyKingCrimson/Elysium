-- Elysium: Ringbearers — movement animation (shared)
-- Put this ModuleScript in ReplicatedStorage, named "Locomotion".
--
-- Replaces Roblox's stock walk/run/idle. Every frame it reads a character's
-- velocity and builds a pose for the legs, hips, torso, head and free arms.
-- All numbers live in AnimConfig.Loco and AnimConfig.Dash.
--
--   idle       breathing, slow weight shifts, the head looking around
--   walk / jog / run / sprint   four gaits blended by speed: opposite arm and
--              leg, forward lean that grows with speed, a steadied head, the
--              stride driven by distance travelled so the feet never skate
--   start, stop, sharp 180 turn   one-shot transitions laid over the stride
--   strafe     8 directions: the legs step along the way you move while the
--              body keeps facing where you look (lock-on, shift-lock)
--   backpedal  short, careful steps, weight back
--   jump, fall, land soft / land hard
--   dash       one pose set per kind: shoulder charge, roll, slide, backflip, blink
--   parkour    wall run, wall climb, kick-off, air dash, slide, vault, landing roll
--              (opts.parkour names the move; ParkourClient simulates it)
--   carry      how each weapon class is carried while travelling (upper body layer)
--   flavour    STR heavier and grounded, DEX lighter and quicker, MAG composed and upright
--
-- Angles use the WeaponAnims convention (degrees, parent space).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))
local LC = CFG.Loco

local L = {}

local function lerp(a, b, t) return a + (b - a) * t end
local function approach(cur, target, rate, dt) return cur + (target - cur) * (1 - math.exp(-rate * dt)) end
local function smooth(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
local TAU = math.pi * 2
local function wrapDeg(a) return (a + 180) % 360 - 180 end

---------------------------------------------------------------------------
-- CARRY POSES: the upper body while travelling with a weapon out of guard.
-- pose = standing / walking, run = at a run. swing = how much of the natural
-- arm swing each arm keeps. twoHand: the left hand stays on the weapon.
---------------------------------------------------------------------------
L.Carry = {
	-- point down beside the leg; trails behind at a run
	sword = { pose = { RS = { -12, 0, 10 }, RE = { 18, 0, 0 }, RW = { -96, 0, 0 } },
		run = { RS = { -30, 0, 16 }, RE = { 40, 0, 0 }, RW = { -100, 0, 0 } }, swing = { 0.3, 1 } },
	-- flat of the blade resting on the right shoulder
	greatsword = { pose = { RS = { 40, 0, 18 }, RE = { 128, 0, 0 }, RW = { -25, 0, 0 } },
		run = { RS = { 46, 0, 20 }, RE = { 124, 0, 0 }, RW = { -22, 0, 0 } }, swing = { 0.08, 0.8 } },
	-- upright at the side; levelled at the trail when running
	spear = { pose = { RS = { 8, 0, 12 }, RE = { 30, 0, 0 }, RW = { 40, 0, 0 } },
		run = { RS = { -10, 0, 14 }, RE = { 70, 0, 0 }, RW = { -55, 0, 0 } }, swing = { 0.15, 0.9 } },
	-- low and forward, ready
	dagger = { pose = { RS = { -10, 0, 10 }, RE = { 55, 0, 0 }, RW = { -60, 0, 0 } },
		run = { RS = { -20, 0, 12 }, RE = { 60, 0, 0 }, RW = { -70, 0, 0 } }, swing = { 0.5, 1 } },
	-- both blades low, points trailing
	dual = { pose = { RS = { -18, 0, 12 }, RE = { 30, 0, 0 }, RW = { -80, 0, 0 }, LS = { -18, 0, -12 }, LE = { 30, 0, 0 }, LW = { -80, 0, 0 } },
		run = { RS = { -34, 0, 18 }, RE = { 40, 0, 0 }, RW = { -88, 0, 0 }, LS = { -34, 0, -18 }, LE = { 40, 0, 0 }, LW = { -88, 0, 0 } }, swing = { 0.35, 0.35 } },
	-- bow in the left hand at the side, the right arm free
	bow = { pose = { LS = { 6, 0, -10 }, LE = { 40, 0, 0 }, LW = { -20, 0, 0 } },
		run = { LS = { -6, 0, -12 }, LE = { 62, 0, 0 }, LW = { -20, 0, 0 } }, swing = { 1, 0.25 } },
	-- upright like a walking staff; tucked under the arm at a run
	staff = { pose = { RS = { 30, 0, 14 }, RE = { 60, 0, 0 }, RW = { 0, 0, 0 } },
		run = { RS = { 4, 0, 14 }, RE = { 84, 0, 0 }, RW = { -78, 0, 0 } }, swing = { 0.15, 0.9 } },
	-- weapon low on the right, the shield arm tucked against the body
	shield = { pose = { RS = { -12, 0, 10 }, RE = { 18, 0, 0 }, RW = { -96, 0, 0 }, LS = { 20, 0, -6 }, LE = { 85, 0, 0 } },
		run = { RS = { -28, 0, 14 }, RE = { 40, 0, 0 }, RW = { -100, 0, 0 }, LS = { 26, 0, -4 }, LE = { 92, 0, 0 } }, swing = { 0.3, 0.12 } },
}
L.CarryJoints = { RS = true, RE = true, RW = true, LS = true, LE = true, LW = true }

function L.new()
	return {
		phase = 0, speed = 0, prevSpeed = 0, accel = 0, air = 0,
		time = 0, sideS = 0, fwdS = 1, vy = 0, lastVy = 0,
		start = 0, stop = 0, turn = 0, turnSide = 1, jump = 0,
		landSoft = 0, landHard = 0, slowDir = Vector3.zero, slowSpeed = 0,
		dashT = 0, dashDur = 0.3, dashKind = nil, dashF = 1, dashS = 0,
		pkState = nil, pkT = 0, pkW = 0,
	}
end

-- Starts a dash pose. kind: "charge" | "roll" | "slide" | "backflip" | "blink"
-- (nil: the generic lean of the old dash). fwd, side: direction in the body's space.
function L.dash(st, duration, kind, fwd, side)
	st.dashT = duration or 0.3
	st.dashDur = st.dashT
	st.dashKind = kind
	st.dashF, st.dashS = fwd or 1, side or 0
	st.time = st.time or 0
end

local function add(pose, key, x, y, z, w)
	if w == 0 then return end
	local p = pose[key]
	if not p then p = { 0, 0, 0 } pose[key] = p end
	p[1] += x * w
	p[2] += y * w
	p[3] += z * w
end

local function addPose(pose, src, w)
	if w <= 0 then return end
	for key, v in pairs(src) do add(pose, key, v[1], v[2], v[3], w) end
end

-- gait numbers at a speed (piecewise between walk, jog, run and sprint)
local ORDER = { "walk", "jog", "run", "sprint" }
local FIELDS = { "cadence", "hip", "knee", "lift", "lean", "arm", "elbow", "bob", "twist" }
local gaitOut = {}
local function gaitAt(speed)
	local G = LC.Gaits
	local a, b, t = G.walk, G.walk, 0
	if speed >= G.sprint.speed then
		a, b = G.sprint, G.sprint
	else
		for i = 1, #ORDER - 1 do
			local g0, g1 = G[ORDER[i]], G[ORDER[i + 1]]
			if speed <= g1.speed then
				a, b = g0, g1
				t = math.clamp((speed - g0.speed) / (g1.speed - g0.speed), 0, 1)
				break
			end
		end
	end
	for _, f in ipairs(FIELDS) do gaitOut[f] = lerp(a[f], b[f], t) end
	-- stride length (studs per full cycle) keeps the feet planted at any speed
	gaitOut.stride = lerp(a.speed / a.cadence, b.speed / b.cadence, t)
	return gaitOut
end

---------------------------------------------------------------------------
-- One-shot poses (added on top, weight = an envelope that rises and falls)
---------------------------------------------------------------------------
local START = { R = { -14, 0, 0 }, W = { -8, 0, 0 }, RH = { 30, 0, 0 }, RK = { -40, 0, 0 }, LH = { -24, 0, 0 }, LK = { -8, 0, 0 }, RS = { -30, 0, 6 }, LS = { 34, 0, -6 }, RE = { 60, 0, 0 }, LE = { 70, 0, 0 } }
local STOP = { R = { 12, 0, 0 }, W = { 8, 0, 0 }, RH = { 42, 0, 0 }, RK = { -14, 0, 0 }, LH = { -8, 0, 0 }, LK = { -42, 0, 0 }, RS = { 22, 0, 26 }, LS = { 22, 0, -26 }, RE = { 30, 0, 0 }, LE = { 30, 0, 0 } }
-- sharp 180: the outside foot plants and skids, the body drops and winds round it (authored turning left)
local TURN = { R = { 4, 28, -14 }, W = { -10, 30, 8 }, RH = { 34, 0, 24 }, RK = { -20, 0, 0 }, LH = { 20, 0, -8 }, LK = { -62, 0, 0 }, RS = { 10, 0, 40 }, LS = { -20, 0, -20 }, RE = { 35, 0, 0 }, LE = { 60, 0, 0 } }
local JUMP = { R = { -6, 0, 0 }, W = { 6, 0, 0 }, RH = { -14, 0, 0 }, LH = { -22, 0, 0 }, RK = { -6, 0, 0 }, LK = { -10, 0, 0 }, RA = { 30, 0, 0 }, LA = { 34, 0, 0 }, RS = { 70, 0, 16 }, LS = { 70, 0, -16 }, RE = { 30, 0, 0 }, LE = { 30, 0, 0 } }
local LAND_SOFT = { RH = { 22, 0, 0 }, LH = { 22, 0, 0 }, RK = { -38, 0, 0 }, LK = { -38, 0, 0 }, R = { -8, 0, 0 }, W = { -6, 0, 0 }, RS = { 10, 0, 14 }, LS = { 10, 0, -14 } }
local LAND_HARD = { RH = { 62, 0, 6 }, LH = { 40, 0, -6 }, RK = { -104, 0, 0 }, LK = { -112, 0, 0 }, R = { -26, 0, 0 }, W = { -22, 0, 0 }, N = { 20, 0, 0 },
	RS = { 20, 0, 26 }, RE = { 30, 0, 0 }, LS = { 58, 0, -10 }, LE = { 16, 0, 0 } }

-- rise fast, hold, fall: u is 0..1 through the one-shot
local function envelope(u, attack, release)
	if u <= 0 or u >= 1 then return 0 end
	if u < attack then return smooth(u / attack) end
	if u > 1 - release then return smooth((1 - u) / release) end
	return 1
end

---------------------------------------------------------------------------
-- Dash poses. Each returns nothing and adds into `pose`; t = 0..1 through
-- the dash, f / s = direction in the body's space. `full` poses take the
-- whole body (the combat layer steps aside).
---------------------------------------------------------------------------
local DASH = {}
-- STR: shoulder charge. Head down, lead shoulder in front, short driving steps.
DASH.charge = function(pose, t, f, s, w)
	local drive = math.sin(t * TAU * 2.5)
	add(pose, "R", -30, 34, 0, w)
	add(pose, "W", -16, 22, 0, w)
	add(pose, "N", 18, -40, 0, w)
	add(pose, "LS", 30, 0, 20, w)
	add(pose, "LE", 120, 0, 0, w)
	add(pose, "RS", -20, 0, 14, w)
	add(pose, "RE", 70, 0, 0, w)
	add(pose, "RH", 30 + 34 * drive, 0, 0, w)
	add(pose, "LH", 30 - 34 * drive, 0, 0, w)
	add(pose, "RK", -50 - 20 * math.max(0, -drive), 0, 0, w)
	add(pose, "LK", -50 - 20 * math.max(0, drive), 0, 0, w)
	return 0.35 * w, false
end
-- DEX sideways: a low side-hop. The far leg drives, the near leg reaches out and
-- takes the landing, the hips lead and the chest stays square to the target, so
-- the head (stabilised below) keeps its aim. The upper body stays with the combat layer.
local function sidestep(pose, t, s, rArm, lArm)
	local sg = s > 0 and 1 or -1
	local lead, trail = s > 0 and "R" or "L", s > 0 and "L" or "R"
	local e = envelope(t, 0.12, 0.35)
	local push = envelope(t / 0.45, 0.35, 0.55)
	local reach = math.sin(math.clamp((t - 0.08) / 0.6, 0, 1) * math.pi)
	local settle = envelope((t - 0.5) / 0.5, 0.3, 0.6)
	add(pose, "R", -10, 0, 12 * sg, e)
	add(pose, "W", -6, 0, -7 * sg, e)
	add(pose, trail .. "H", 24, 0, 8 * sg, push)
	add(pose, trail .. "K", -48, 0, 0, push)
	add(pose, lead .. "H", 16, 0, 24 * sg, reach)
	add(pose, lead .. "K", -26, 0, 0, reach)
	add(pose, "RH", 22, 0, 0, settle)
	add(pose, "LH", 22, 0, 0, settle)
	add(pose, "RK", -40, 0, 0, settle)
	add(pose, "LK", -40, 0, 0, settle)
	-- the trailing arm swings out for balance (only as far as the weapon lets it)
	add(pose, trail .. "S", 12, 0, -24 * sg, e * (s > 0 and lArm or rArm))
	return 0.32 * e + 0.22 * settle
end

-- DEX: roll. A full turn over the shoulder in the direction of travel, tucked tight.
-- Mostly sideways input gives the side-hop instead: a barrel roll reads wrong and spins the head.
DASH.roll = function(pose, t, f, s, w, rArm, lArm)
	if math.abs(s) > math.abs(f) then
		return sidestep(pose, t, s, rArm or 1, lArm or 1), false
	end
	local turn = smooth((t - 0.06) / 0.78) * 360
	local tuck = envelope(t, 0.18, 0.25)
	add(pose, "R", (f >= 0 and -1 or 1) * turn, 0, 0, 1)
	add(pose, "W", -38, 0, 0, tuck)
	add(pose, "N", 28, 0, 0, tuck)
	add(pose, "RH", 104, 0, 6, tuck)
	add(pose, "LH", 96, 0, -6, tuck)
	add(pose, "RK", -128, 0, 0, tuck)
	add(pose, "LK", -122, 0, 0, tuck)
	add(pose, "RS", 50, 0, -10, tuck)
	add(pose, "LS", 50, 0, 10, tuck)
	add(pose, "RE", 110, 0, 0, tuck)
	add(pose, "LE", 110, 0, 0, tuck)
	return 1.25 * tuck, true
end
-- DEX from a sprint: slide. Hips low, lead leg long, the trailing knee folded, a hand skimming the ground.
DASH.slide = function(pose, t, f, s, w)
	local e = envelope(t, 0.14, 0.3)
	add(pose, "R", 34, -18, 0, e)
	add(pose, "W", -22, 14, 0, e)
	add(pose, "N", -14, 6, 0, e)
	add(pose, "RH", 86, 0, 0, e)
	add(pose, "RK", -8, 0, 0, e)
	add(pose, "LH", 40, 0, -18, e)
	add(pose, "LK", -128, 0, 0, e)
	add(pose, "LS", -46, 0, -24, e)
	add(pose, "LE", 14, 0, 0, e)
	add(pose, "RS", 30, 0, 20, e)
	add(pose, "RE", 70, 0, 0, e)
	return 1.45 * e, true
end
-- DEX with backward input: backflip. Arms throw up and back, knees tuck, open for the landing.
DASH.backflip = function(pose, t, f, s, w)
	local turn = smooth((t - 0.1) / 0.72) * 360
	local tuck = envelope(t, 0.3, 0.3)
	local throw = envelope(t * 2.2, 0.3, 0.4)
	add(pose, "R", turn, 0, 0, 1)
	add(pose, "W", 14, 0, 0, throw)
	add(pose, "RS", 150, 0, 14, throw)
	add(pose, "LS", 150, 0, -14, throw)
	add(pose, "RH", 96, 0, 0, tuck)
	add(pose, "LH", 96, 0, 0, tuck)
	add(pose, "RK", -118, 0, 0, tuck)
	add(pose, "LK", -118, 0, 0, tuck)
	add(pose, "RS", 40, 0, 0, tuck * (1 - throw))
	add(pose, "LS", 40, 0, 0, tuck * (1 - throw))
	-- the body rises through the flip instead of dropping
	return -1.6 * math.sin(math.clamp(t / 0.9, 0, 1) * math.pi), true
end
-- MAG: blink-step. A composed half step, one hand cutting forward; upright on arrival.
DASH.blink = function(pose, t, f, s, w)
	local at = CFG.Dash.Kinds.blink.teleportAt / CFG.Dash.Kinds.blink.frames
	local before = t < at and smooth(t / at) or 0
	local after = t >= at and (1 - smooth((t - at) / (1 - at))) or 0
	-- gather: weight sinks, the casting hand draws back
	add(pose, "R", -6, -12, 0, before)
	add(pose, "W", 4, -18, 0, before)
	add(pose, "RH", 16, 0, 0, before)
	add(pose, "RK", -30, 0, 0, before)
	add(pose, "LK", -24, 0, 0, before)
	add(pose, "LS", 40, 0, -10, before)
	add(pose, "LE", 70, 0, 0, before)
	-- arrive: tall, the hand swept forward, the cloak of motion settling
	add(pose, "R", 4, 10, 0, after)
	add(pose, "W", 8, 16, 0, after)
	add(pose, "N", -6, 0, 0, after)
	add(pose, "LS", 84, 0, -8, after)
	add(pose, "LE", 12, 0, 0, after)
	add(pose, "RS", -16, 0, 12, after)
	add(pose, "LH", 20, 0, 0, after)
	add(pose, "RH", -14, 0, 0, after)
	add(pose, "RK", -8, 0, 0, after)
	return 0.18 * before, false
end
-- the old generic lean (no kind given)
DASH.lean = function(pose, t, f, s, w, rArm, lArm)
	local df, ds = math.max(0, f), math.max(0, -f)
	local dr, dl = math.max(0, s), math.max(0, -s)
	add(pose, "R", -28, 0, 0, w * df)
	add(pose, "RH", 55, 0, 0, w * df)
	add(pose, "RK", -60, 0, 0, w * df)
	add(pose, "LH", -35, 0, 0, w * df)
	add(pose, "LK", -25, 0, 0, w * df)
	add(pose, "RS", -45, 0, 10, w * df * rArm)
	add(pose, "LS", -45, 0, -10, w * df * lArm)
	add(pose, "R", 14, 0, 0, w * ds)
	add(pose, "W", -10, 0, 0, w * ds)
	add(pose, "RH", -25, 0, 0, w * ds)
	add(pose, "LH", 40, 0, 0, w * ds)
	add(pose, "LK", -55, 0, 0, w * ds)
	add(pose, "RK", -15, 0, 0, w * ds)
	add(pose, "R", 0, 0, 22, w * dr)
	add(pose, "RH", 0, 0, 28, w * dr)
	add(pose, "LH", 0, 0, 18, w * dr)
	add(pose, "LK", -35, 0, 0, w * dr)
	add(pose, "R", 0, 0, -22, w * dl)
	add(pose, "LH", 0, 0, -28, w * dl)
	add(pose, "RH", 0, 0, -18, w * dl)
	add(pose, "RK", -35, 0, 0, w * dl)
	add(pose, "W", -8, 0, 0, w)
	return 0, false
end
L.DashPoses = DASH

-- Parkour poses -----------------------------------------------------------------
-- fn(pose, t, u, w): t seconds in the move, u 0..1 through a one-shot (0 for held
-- moves), w the blend weight. Returns the root drop (studs). Each one is written
-- for the whole body; what was there is faded out by the caller.
local PK = {}
local PK_TIME = { vault = 0.36, vaultside = 0.3, vaultstep = 0.22, airdash = 0.35, kick = 0.3, roll = 0.45 }
local pkTemp = {}
-- wall on the right: feet out on the wall, the body leaning away, the near hand
-- trailing on the stone, the far arm thrown out for balance; the legs keep running
local function wallrun(pose, t, w, side)
	local c = math.sin(t * 17)
	local c2 = math.cos(t * 17)
	local near, far = side > 0 and "R" or "L", side > 0 and "L" or "R"
	-- (+z on the root tips the head to the left: the lean away from a wall on the right is +z)
	add(pose, "R", -10, 0, 18 * side, w)
	add(pose, "W", -6, 10 * side, -6 * side, w)
	add(pose, "N", 8, -8 * side, -4 * side, w)
	add(pose, near .. "S", 24, 0, 62 * side, w)
	add(pose, near .. "E", 22, 0, 0, w)
	add(pose, far .. "S", -18 + 22 * c, 0, -38 * side, w)
	add(pose, far .. "E", 48, 0, 0, w)
	add(pose, "RH", 22 + 46 * c, 0, 6 * side, w)
	add(pose, "LH", 22 - 46 * c, 0, 6 * side, w)
	add(pose, "RK", -52 - 38 * c2, 0, 0, w)
	add(pose, "LK", -52 + 38 * c2, 0, 0, w)
	return 0
end
PK.wallrunR = function(pose, t, u, w) return wallrun(pose, t, w, 1) end
PK.wallrunL = function(pose, t, u, w) return wallrun(pose, t, w, -1) end
-- running up the wall: chest to the stone, hands reaching in turn, knees driving high
PK.climb = function(pose, t, u, w)
	local c = math.sin(t * 19)
	local up, dn = math.max(0, c), math.max(0, -c)
	add(pose, "R", 8, 0, 0, w)
	add(pose, "W", -10, 8 * c, 0, w)
	add(pose, "N", 18, 0, 0, w)
	add(pose, "RS", 128 + 34 * up, 0, 10, w)
	add(pose, "LS", 128 + 34 * dn, 0, -10, w)
	add(pose, "RE", 58 - 40 * up, 0, 0, w)
	add(pose, "LE", 58 - 40 * dn, 0, 0, w)
	add(pose, "RH", 18 + 74 * dn, 0, 0, w)
	add(pose, "LH", 18 + 74 * up, 0, 0, w)
	add(pose, "RK", -30 - 80 * dn, 0, 0, w)
	add(pose, "LK", -30 - 80 * up, 0, 0, w)
	return 0
end
-- kick-off: the pushing leg snaps long behind, the body opens and the arms throw wide,
-- then everything gathers for the flight
PK.kick = function(pose, t, u, w)
	local push = envelope(u, 0.18, 0.6)
	local gather = smooth((u - 0.45) / 0.55)
	add(pose, "R", -14 * push, 0, 0, w)
	add(pose, "W", 12 * push - 6 * gather, 0, 0, w)
	add(pose, "N", -8 * push, 0, 0, w)
	add(pose, "RH", -34 * push + 40 * gather, 0, 0, w)
	add(pose, "RK", -6 * push - 60 * gather, 0, 0, w)
	add(pose, "LH", 62 * push + 30 * gather, 0, 0, w)
	add(pose, "LK", -84 * push - 50 * gather, 0, 0, w)
	add(pose, "RS", -30 * push + 30 * gather, 0, 58 * push + 24 * gather, w)
	add(pose, "LS", -30 * push + 30 * gather, 0, -58 * push - 24 * gather, w)
	add(pose, "RE", 20, 0, 0, w)
	add(pose, "LE", 20, 0, 0, w)
	return 0
end
-- air dash: a flat dive along the line of travel, arms swept back, legs trailing long;
-- it opens at the end so the fall pose can take over
PK.airdash = function(pose, t, u, w)
	local e = envelope(u, 0.15, 0.4)
	add(pose, "R", -58 * e, 0, 0, w)
	add(pose, "W", 10 * e, 0, 0, w)
	add(pose, "N", 40 * e, 0, 0, w)
	add(pose, "RS", -62 * e, 0, 16, w)
	add(pose, "LS", -62 * e, 0, -16, w)
	add(pose, "RE", 12, 0, 0, w)
	add(pose, "LE", 12, 0, 0, w)
	add(pose, "RH", -16 * e + 20 * (1 - e), 0, 0, w)
	add(pose, "RK", -14 * e - 30 * (1 - e), 0, 0, w)
	add(pose, "LH", 14 * e + 10 * (1 - e), 0, 0, w)
	add(pose, "LK", -62 * e - 20 * (1 - e), 0, 0, w)
	return 0
end
-- slide: the dash slide, held for as long as the slide lasts
PK.slide = function(pose, t, u, w)
	table.clear(pkTemp)
	DASH.slide(pkTemp, 0.5, 1, 0, 1)
	addPose(pose, pkTemp, w)
	add(pose, "N", 0, 4 * math.sin(t * 3), 0, w)
	return 1.45 * w
end
-- vault: both hands plant on the edge and the body swings through, knees tucked to
-- the chest; the hands push off behind as the legs reach for the ground
PK.vault = function(pose, t, u, w)
	local plant = envelope(u, 0.2, 0.45)
	local tuck = envelope(u, 0.3, 0.3)
	local reach = smooth((u - 0.6) / 0.4)
	add(pose, "R", -26 * plant + 6 * reach, 0, 0, w)
	add(pose, "W", -14 * tuck, 0, 0, w)
	add(pose, "N", 18 * plant, 0, 0, w)
	add(pose, "RS", 58 * plant - 34 * reach, 0, 10, w)
	add(pose, "LS", 58 * plant - 34 * reach, 0, -10, w)
	add(pose, "RE", 16 + 30 * reach, 0, 0, w)
	add(pose, "LE", 16 + 30 * reach, 0, 0, w)
	add(pose, "RH", 96 * tuck + 30 * reach, 0, 5, w)
	add(pose, "LH", 84 * tuck + 12 * reach, 0, -5, w)
	add(pose, "RK", -112 * tuck - 12 * reach, 0, 0, w)
	add(pose, "LK", -104 * tuck - 34 * reach, 0, 0, w)
	return 0
end
-- speed vault: the right hand plants beside the hip and the body tips over it, both
-- legs swinging through together on the left, the left arm thrown out for balance
PK.vaultside = function(pose, t, u, w)
	local e = envelope(u, 0.28, 0.4)
	local out = smooth((u - 0.6) / 0.4)
	add(pose, "R", -12 * e, 10 * e, 38 * e, w)
	add(pose, "W", -8 * e, -12 * e, -10 * e, w)
	add(pose, "N", 10 * e, 0, -22 * e, w)
	add(pose, "RS", 14 * e - 30 * out, 0, 42 * e + 8, w)
	add(pose, "RE", 10 + 26 * out, 0, 0, w)
	add(pose, "LS", 30 * e + 10, 0, -64 * e - 10, w)
	add(pose, "LE", 24, 0, 0, w)
	add(pose, "RH", 74 * e + 24 * out, 0, 0, w)
	add(pose, "LH", 86 * e + 6 * out, 0, -6, w)
	add(pose, "RK", -46 * e - 14 * out, 0, 0, w)
	add(pose, "LK", -58 * e - 30 * out, 0, 0, w)
	return 0
end
-- step-over: the stride just gets bigger. The lead knee drives high over the edge,
-- the trailing leg folds through behind it, the arms keep their running swing.
PK.vaultstep = function(pose, t, u, w)
	local lead = envelope(u, 0.3, 0.45)
	local trail = envelope(u - 0.3, 0.3, 0.3)
	add(pose, "R", -10, 0, 0, w)
	add(pose, "N", 6, 0, 0, w)
	add(pose, "RH", 92 * lead - 20 * trail, 0, 0, w)
	add(pose, "RK", -96 * lead - 10, 0, 0, w)
	add(pose, "LH", -26 * lead + 78 * trail, 0, 0, w)
	add(pose, "LK", -30 * lead - 104 * trail - 8, 0, 0, w)
	add(pose, "RS", -36 * lead + 30 * trail, 0, 12, w)
	add(pose, "LS", 44 * lead - 20 * trail, 0, -12, w)
	add(pose, "RE", 62, 0, 0, w)
	add(pose, "LE", 62, 0, 0, w)
	return 0
end
-- landing roll: the dodge roll, forward
PK.roll = function(pose, t, u, w)
	table.clear(pkTemp)
	local drop = DASH.roll(pkTemp, u, 1, 0, 1)
	addPose(pose, pkTemp, w)
	return drop * w
end
-- Traversal poses (pole swing, hang, perch, rope reel): another client system owns the
-- body and names the pose with the character attribute "Traverse". lean is degrees:
-- positive swings the feet forward of the hands.
-- swing: both hands up on the bar, the body a long line that trails the swing, the
-- legs a beat behind the chest and the toes pointed
PK.swing = function(pose, t, u, w, lean)
	local a = math.clamp(lean or 0, -80, 80)
	local k = a / 80
	add(pose, "R", a, 0, 0, w)
	add(pose, "W", -10 * k, 0, 0, w)
	add(pose, "N", -14 * k - 6, 0, 0, w)
	add(pose, "RS", 172 - 8 * math.abs(k), 0, 8, w)
	add(pose, "LS", 172 - 8 * math.abs(k), 0, -8, w)
	add(pose, "RE", 6, 0, 0, w)
	add(pose, "LE", 6, 0, 0, w)
	add(pose, "RH", -22 * k + 6, 0, 2, w)
	add(pose, "LH", -30 * k - 4, 0, -2, w)
	add(pose, "RK", -12 - 26 * math.max(0, -k), 0, 0, w)
	add(pose, "LK", -18 - 34 * math.max(0, -k), 0, 0, w)
	add(pose, "RA", -26, 0, 0, w)
	add(pose, "LA", -26, 0, 0, w)
	return 0
end
-- hang: still, arms straight up, the weight hanging off the shoulders, the legs loose
PK.hang = function(pose, t, u, w)
	local s = math.sin(t * 1.3)
	add(pose, "R", 2 * s, 0, 1.5 * math.sin(t * 0.9), w)
	add(pose, "N", -12, 0, 0, w)
	add(pose, "RS", 174, 0, 7, w)
	add(pose, "LS", 174, 0, -7, w)
	add(pose, "RE", 4, 0, 0, w)
	add(pose, "LE", 4, 0, 0, w)
	add(pose, "RH", 5 - 3 * s, 0, 2, w)
	add(pose, "LH", -3 + 3 * s, 0, -2, w)
	add(pose, "RK", -10, 0, 0, w)
	add(pose, "LK", -16, 0, 0, w)
	add(pose, "RA", -22, 0, 0, w)
	add(pose, "LA", -22, 0, 0, w)
	return 0
end
-- perch: a deep crouch balanced on the balls of the feet, knees wide, the arms out
-- and low, always correcting. The root drops so the soles stay where a standing
-- body's would be.
PK.perch = function(pose, t, u, w)
	local s = math.sin(t * 2.1)
	local s2 = math.sin(t * 3.3 + 1)
	add(pose, "R", -16, 0, 2.5 * s, w)
	add(pose, "W", -12, 0, -2 * s, w)
	add(pose, "N", 22, 0, 0, w)
	add(pose, "RH", 104, 0, 16, w)
	add(pose, "LH", 104, 0, -16, w)
	add(pose, "RK", -128, 0, 0, w)
	add(pose, "LK", -128, 0, 0, w)
	add(pose, "RA", 40, 0, 0, w)
	add(pose, "LA", 40, 0, 0, w)
	add(pose, "RS", 24, 0, 46 + 7 * s + 3 * s2, w)
	add(pose, "LS", 24, 0, -46 + 7 * s - 3 * s2, w)
	add(pose, "RE", 34, 0, 0, w)
	add(pose, "LE", 34, 0, 0, w)
	return 1.0 * w
end
-- reel: flying up the rope, the right arm out along it, the left swept back, the body
-- a line behind the hand and the legs trailing
PK.reel = function(pose, t, u, w)
	local f = math.sin(t * 9)
	add(pose, "R", -46, 0, 6, w)
	add(pose, "W", 6, -8, 0, w)
	add(pose, "N", 34, 6, 0, w)
	add(pose, "RS", 166, 0, 4, w)
	add(pose, "RE", 5, 0, 0, w)
	add(pose, "LS", -44, 0, -18, w)
	add(pose, "LE", 18, 0, 0, w)
	add(pose, "RH", 4 + 3 * f, 0, 0, w)
	add(pose, "LH", -16 - 3 * f, 0, 0, w)
	add(pose, "RK", -18, 0, 0, w)
	add(pose, "LK", -42, 0, 0, w)
	add(pose, "RA", -28, 0, 0, w)
	add(pose, "LA", -28, 0, 0, w)
	return 0
end
L.ParkourPoses = PK

local NONE = { 1, 1 }
local weightsOut = { move = 0, run = 0, air = 0, full = 0, carry = 0, phase = 0, land = 0 }

-- st: state from L.new; root: HumanoidRootPart; grounded: bool.
-- opts: "none" | "one" | "two" (how busy the arms are; the old signature), or
--   { armed = "none"|"one"|"two", carry = L.Carry key or nil, build = "STR"|"DEX"|"MAG", frozen = bool,
--     parkour = a Parkour state name, or swing / hang / perch / reel, or nil;
--     lean = radians, for swing }
-- Returns pose { key = { x, y, z } }, rootDrop (studs), weights
--   { move, run, air, full (a dash pose owns the whole body), phase, land }.
function L.update(st, dt, root, grounded, opts)
	local armed, carry, build
	if type(opts) == "table" then
		armed, carry, build = opts.armed or "none", opts.carry and L.Carry[opts.carry], opts.build
	else
		armed = opts or "none"
	end
	local fl = LC.Flavour[build or ""]
	st.time += dt
	local vel = root.AssemblyLinearVelocity
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local localV = root.CFrame:VectorToObjectSpace(flat)
	local speed = flat.Magnitude

	st.prevSpeed = st.speed
	st.speed = approach(st.speed, speed, 12, dt)
	local rawAccel = (st.speed - st.prevSpeed) / math.max(dt, 1e-3)
	st.accel = approach(st.accel, rawAccel, 6, dt)
	local dashing = st.dashT > 0
	local dirRate = dashing and 35 or 10
	if speed > 1 then
		st.fwdS = approach(st.fwdS, -localV.Z / speed, dirRate, dt)
		st.sideS = approach(st.sideS, localV.X / speed, dirRate, dt)
	end
	st.vy = vel.Y

	-- one-shots: start, stop, sharp turn ---------------------------------
	local FPS = CFG.FPS
	if not dashing and grounded then
		if st.start <= 0 and st.stop <= 0 and st.prevSpeed < 5 and speed > 7 and rawAccel > LC.StartAccel * 0.5 then
			st.start = 1
		end
		if st.stop <= 0 and st.slowSpeed > 15 and speed < 6 then
			st.stop = 1
			st.start = 0
		end
		if speed > 2 then
			local dir = flat.Unit
			if st.turn <= 0 and st.slowSpeed > LC.TurnMinSpeed and st.slowDir.Magnitude > 0.5
				and st.slowDir.Unit:Dot(dir) < LC.TurnDot then
				st.turn = 1
				st.turnSide = st.slowDir:Cross(dir).Y >= 0 and 1 or -1
				st.slowDir = dir
			end
			st.slowDir = st.slowDir:Lerp(dir, 1 - math.exp(-7 * dt))
		end
	end
	st.slowSpeed = approach(st.slowSpeed, speed, 5, dt)
	st.start = math.max(0, st.start - dt * FPS / LC.StartFrames)
	st.stop = math.max(0, st.stop - dt * FPS / LC.StopFrames)
	st.turn = math.max(0, st.turn - dt * FPS / LC.TurnFrames)

	-- air ------------------------------------------------------------------
	local wasAir = st.air > 0.5
	if not wasAir and not grounded and vel.Y > 8 and st.jump <= 0 then st.jump = 1 end
	st.air = approach(st.air, grounded and 0 or 1, grounded and 18 or 10, dt)
	if wasAir and grounded then
		local fall = -st.lastVy
		if fall >= LC.LandHard then st.landHard = 1 elseif fall >= LC.LandSoft then st.landSoft = 1 end
	end
	if not grounded then st.lastVy = vel.Y end
	st.jump = math.max(0, st.jump - dt * FPS / 10)
	st.landSoft = math.max(0, st.landSoft - dt * FPS / LC.LandSoftFrames)
	st.landHard = math.max(0, st.landHard - dt * FPS / LC.LandHardFrames)
	st.dashT = math.max(0, st.dashT - dt)

	-- dash weight: quick in, hold, ease out
	local dw, dashU = 0, 0
	if st.dashT > 0 then
		dashU = 1 - st.dashT / st.dashDur
		dw = math.min(1, dashU / 0.12) * (dashU > 0.7 and (1 - dashU) / 0.3 or 1)
	end

	-- gait -----------------------------------------------------------------
	local g = gaitAt(st.speed)
	local cadMul, bobMul, leanMul, armMul = 1, 1, 1, 1
	if fl then cadMul, bobMul, leanMul, armMul = fl.cadence, fl.bob, fl.lean, fl.arm end
	local move = math.clamp((st.speed - 0.6) / 5, 0, 1) * (1 - st.air) * (1 - 0.9 * dw)
	local run = math.clamp((st.speed - LC.Gaits.jog.speed) / (LC.Gaits.run.speed - LC.Gaits.jog.speed), 0, 1)
	local sprint = math.clamp((st.speed - LC.Gaits.run.speed) / (LC.Gaits.sprint.speed - LC.Gaits.run.speed), 0, 1)
	-- a quicker cadence means a shorter stride at the same speed, and the other way round
	local stride = g.stride / cadMul
	st.phase = (st.phase + dt * math.min(st.speed, 32) / stride * TAU * (1 - dw)) % TAU
	local p = st.phase
	local sR, sL = math.sin(p), -math.sin(p)
	local cR, cL = math.cos(p), -math.cos(p)
	local f, s = st.fwdS, st.sideS
	local fa = math.abs(f)
	local back = math.clamp(-f, 0, 1) -- 1 = straight backwards
	local BP, SF = LC.Backpedal, LC.Strafe

	local pose = {}
	local w = move

	-- legs: step along the direction of travel -----------------------------
	local hipAmp = g.hip * w * lerp(1, BP.hip, back)
	local lift = g.lift * w * lerp(1, BP.lift, back)
	local sideAmp = hipAmp * SF.hip
	add(pose, "RH", hipAmp * sR * f, 0, sideAmp * sR * s, 1)
	add(pose, "LH", hipAmp * sL * f, 0, sideAmp * sL * s, 1)
	-- strafing: the trailing leg crosses in front or behind in turn, hips roll into it
	add(pose, "RH", 0, 0, -SF.cross * 0.4 * math.abs(s) * w * math.max(0, cR), 1)
	add(pose, "LH", 0, 0, SF.cross * 0.4 * math.abs(s) * w * math.max(0, cL), 1)
	-- the knee folds while the leg swings through (its cosine is positive)
	local dirShare = 0.35 + 0.65 * math.max(fa, math.abs(s) * 0.6)
	add(pose, "RK", -(g.knee * w + lift * math.max(0, cR) ^ 1.5 * dirShare), 0, 0, 1)
	add(pose, "LK", -(g.knee * w + lift * math.max(0, cL) ^ 1.5 * dirShare), 0, 0, 1)
	-- sprint: the heel kicks up behind
	add(pose, "RK", -26 * sprint * w * math.max(0, -sR) * math.max(0, f), 0, 0, 1)
	add(pose, "LK", -26 * sprint * w * math.max(0, -sL) * math.max(0, f), 0, 0, 1)

	-- hips and torso ---------------------------------------------------------
	local twist = g.twist * w
	add(pose, "R", 0, sR * twist * f, 0, 1) -- the pelvis turns with the forward leg
	add(pose, "W", 0, -sR * twist * 1.7 * f, 0, 1) -- the shoulders counter-turn
	-- diagonals: the hips open toward the way you travel, the chest stays on target
	add(pose, "R", 0, -s * 22 * fa * w * (f >= 0 and 1 or -1), 0, 1)
	add(pose, "W", 0, s * 16 * fa * w * (f >= 0 and 1 or -1), 0, 1)
	local lean = (g.lean * leanMul * math.max(0, f) + BP.lean * back) * w
	add(pose, "R", -lean - math.clamp(st.accel * 0.45, -8, 10) * (1 - dw), 0, s * 7 * w, 1)
	add(pose, "W", -3 * run * w - 3 * sprint * w, 0, -s * 3 * w, 1)

	-- arms: opposite arm and leg; elbows fold as the pace rises -------------
	local sw = carry and carry.swing or NONE
	local rArm = (armed == "none" and 1 or (carry and sw[1] or 0.25))
	local lArm = (armed == "two" and 0.2 or (carry and sw[2] or 1))
	local armAmp = g.arm * w * armMul * lerp(1, BP.arm, back)
	local elbow = g.elbow * w
	add(pose, "RS", -armAmp * sR * fa - 6 * run * w, 0, 6 * w, rArm)
	add(pose, "LS", -armAmp * sL * fa - 6 * run * w, 0, -6 * w, lArm)
	add(pose, "RE", elbow + 14 * math.max(0, -sR) * run, 0, 0, rArm)
	add(pose, "LE", elbow + 14 * math.max(0, -sL) * run, 0, 0, lArm)

	-- idle: breathing and a relaxed stance ------------------------------------
	local idle = (1 - move) * (1 - st.air) * (1 - dw)
	local tm = st.time
	local breath = math.sin(tm * 1.7)
	add(pose, "W", 1.5 * breath, 0, 0, idle)
	add(pose, "N", -1.2 * breath, 0, 0, idle)
	add(pose, "RS", 0, 0, 3 + 1.5 * breath, idle * (armed == "none" and 1 or 0))
	add(pose, "LS", 0, 0, -3 - 1.5 * breath, idle * (armed == "two" and 0 or 1))
	add(pose, "RH", 4, 0, 2, idle)
	add(pose, "LH", -3, 0, -2, idle)
	add(pose, "RK", -6, 0, 0, idle)
	add(pose, "LK", -2, 0, 0, idle)
	-- slow weight shifts, a lazy torso sway and the head looking around, on
	-- cycles that never line up so the idle never loops visibly
	local shift = math.sin(tm * 0.85) * 0.7 + math.sin(tm * 0.31 + 1.7) * 0.3
	add(pose, "R", 0, 2 * math.sin(tm * 0.43), 3 * shift, idle)
	add(pose, "RH", 0, 0, -3 * shift, idle)
	add(pose, "LH", 0, 0, -3 * shift, idle)
	add(pose, "RK", -3 * math.max(0, -shift), 0, 0, idle)
	add(pose, "LK", -3 * math.max(0, shift), 0, 0, idle)
	add(pose, "W", 0, 3 * math.sin(tm * 0.57 + 0.8), -1.5 * shift, idle)
	local look = math.sin(tm * 0.37) * 0.6 + math.sin(tm * 0.13 + 2.1) * 0.4
	local headLook = 12 * look * idle

	-- build flavour: stance width and chest carriage, at rest and on the move
	if fl then
		local on = (1 - st.air) * (1 - dw)
		add(pose, "RH", 0, 0, fl.stance, on)
		add(pose, "LH", 0, 0, -fl.stance, on)
		add(pose, "W", fl.chest, 0, 0, on)
		if fl.stance > 0 then
			add(pose, "RK", -fl.stance, 0, 0, on)
			add(pose, "LK", -fl.stance, 0, 0, on)
		end
	end

	-- one-shots ---------------------------------------------------------------
	if st.start > 0 then addPose(pose, START, envelope(1 - st.start, 0.25, 0.5) * math.max(0, f) * 0.8) end
	if st.stop > 0 then addPose(pose, STOP, envelope(1 - st.stop, 0.2, 0.55)) end
	local turnDrop = 0
	if st.turn > 0 then
		local e = envelope(1 - st.turn, 0.22, 0.5)
		turnDrop = 0.35 * e
		if st.turnSide >= 0 then
			addPose(pose, TURN, e)
		else
			for key, v in pairs(TURN) do
				local k2 = key
				local c1 = string.sub(key, 1, 1)
				if #key == 2 and (c1 == "R" or c1 == "L") then k2 = (c1 == "R" and "L" or "R") .. string.sub(key, 2) end
				add(pose, k2, v[1], -v[2], -v[3], e)
			end
		end
	end

	-- air: launch, tuck going up, open and reach coming down --------------------
	local a = st.air
	local up = math.clamp(st.vy / 30, 0, 1)
	local down = math.clamp(-st.vy / 40, 0, 1)
	if st.jump > 0 then addPose(pose, JUMP, envelope(1 - st.jump, 0.2, 0.5)) end
	add(pose, "RH", lerp(15, 45, up) - 10 * down, 0, 4, a)
	add(pose, "LH", lerp(-5, 20, up) + 6 * down, 0, -4, a)
	add(pose, "RK", lerp(-35, -75, up) + 14 * down, 0, 0, a)
	add(pose, "LK", lerp(-15, -45, up) - 8 * down, 0, 0, a)
	add(pose, "W", lerp(4, -6, up) - 6 * down, 0, 0, a)
	add(pose, "R", -4 * down, 0, 0, a)
	add(pose, "RS", 25 + 40 * down, 0, 28 + 22 * down, a * (armed == "none" and 1 or 0.2))
	add(pose, "LS", 25 + 40 * down, 0, -28 - 22 * down, a * (armed == "two" and 0 or 1))

	-- landings: weight sinks into the legs, then pushes back up -------------------
	local ls = st.landSoft > 0 and envelope(1 - st.landSoft, 0.2, 0.6) or 0
	local lh = st.landHard > 0 and envelope(1 - st.landHard, 0.12, 0.55) or 0
	addPose(pose, LAND_SOFT, ls)
	addPose(pose, LAND_HARD, lh)

	-- dash ------------------------------------------------------------------------
	local dashDrop, full = 0, 0
	if st.dashT > 0 then
		local fn = DASH[st.dashKind or "lean"] or DASH.lean
		local df, ds = st.dashF, st.dashS
		if not st.dashKind then df, ds = f, s end
		local d, whole = fn(pose, dashU, df, ds, dw, rArm, lArm)
		dashDrop = d or 0
		if whole then full = math.min(1, dashU / 0.1) * (dashU > 0.8 and (1 - dashU) / 0.2 or 1) end
	end

	-- parkour: the pose of the move takes the whole body, eased in and out ----------
	local pk = type(opts) == "table" and opts.parkour or nil
	if pk and not PK[pk] then pk = nil end
	if pk then
		if pk ~= st.pkState then st.pkState, st.pkT = pk, 0 end
		st.pkT += dt
	end
	st.pkW = approach(st.pkW or 0, pk and 1 or 0, pk and 26 or 14, dt)
	if st.pkW < 0.01 and not pk then st.pkW, st.pkState = 0, nil end
	if st.pkState and st.pkW > 0 then
		local pw = st.pkW
		for _, v in pairs(pose) do
			v[1] *= 1 - pw
			v[2] *= 1 - pw
			v[3] *= 1 - pw
		end
		local dur = PK_TIME[st.pkState]
		local pu = dur and math.clamp((st.pkT or 0) / dur, 0, 1) or 0
		st.pkLean = approach(st.pkLean or 0, math.deg(type(opts) == "table" and tonumber(opts.lean) or 0), 14, dt)
		local d = PK[st.pkState](pose, st.pkT or 0, pu, pw, st.pkLean)
		dashDrop = dashDrop * (1 - pw) + (d or 0)
		full = math.max(full, pw)
	end

	-- feet roughly flat ---------------------------------------------------------
	for _, side in ipairs({ "R", "L" }) do
		local h, k = pose[side .. "H"], pose[side .. "K"]
		local hx, kx = h and h[1] or 0, k and k[1] or 0
		add(pose, side .. "A", -(hx + kx) * 0.55, 0, 0, (1 - a * 0.6) * (1 - full))
	end
	-- head stabilisation: the neck takes back a share of what the body below it does
	local r, wst = pose.R or { 0, 0, 0 }, pose.W or { 0, 0, 0 }
	-- angles are wrapped first: a whole turn (roll, flip) ends at 360, which is no lean at all,
	-- and the share fades with `full` instead of switching, so the head never snaps as a move ends
	local hs = LC.HeadStable * (1 - full)
	local rx, ry, rz = wrapDeg(r[1]) * (1 - full), wrapDeg(r[2]), wrapDeg(r[3])
	add(pose, "N", -(rx + wst[1]) * hs, -(ry + wst[2]) * (hs + 0.1) + headLook, -(rz + wst[3]) * hs * 0.85, 1)

	-- the body dips at each footfall when running, rises mid-step when walking
	local bob = g.bob * bobMul * w
	local drop = bob * (math.abs(cR) - 0.5) * (1 - 2 * run)
		+ 0.3 * ls + 1.05 * lh + turnDrop + 0.2 * (st.stop > 0 and envelope(1 - st.stop, 0.2, 0.55) or 0)
		+ dashDrop

	weightsOut.move = math.max(move, dw)
	weightsOut.run = run
	weightsOut.air = st.air
	weightsOut.full = full
	weightsOut.phase = p
	weightsOut.land = math.max(ls, lh)
	return pose, drop, weightsOut
end

-- Long skirts: a character with the attribute LongSkirt takes shorter steps, so no leg comes through the cloth, and
-- the skirt turns a little with the stride. Call it after the joints are posed. Degrees; the limits fit the skirts of
-- roblox/models/items/npc_gear.py and are checked by roblox/tools/check_skirts.py.
L.Skirt = { Hip = { 4.5, 2, 1.5 }, Knee = 2, Ankle = 8, Twist = 2, Ease = 10 }
local SKIRT_LIMIT = { RH = L.Skirt.Hip, LH = L.Skirt.Hip, RK = { L.Skirt.Knee, 0, 0 }, LK = { L.Skirt.Knee, 0, 0 },
	RA = { L.Skirt.Ankle, 4, 4 }, LA = { L.Skirt.Ankle, 4, 4 } }
local skirtTurn = setmetatable({}, { __mode = "k" }) -- [weld] = shown twist

local function within(a, limit)
	local m = math.rad(limit)
	return math.clamp(a, -m, m)
end

function L.skirt(char, joints, dt)
	if not char:GetAttribute("LongSkirt") then return end
	local stride = 0
	for key, limit in pairs(SKIRT_LIMIT) do
		local joint = joints[key]
		if joint then
			local x, y, z = joint.Transform:ToEulerAnglesXYZ()
			x, y, z = within(x, limit[1]), within(y, limit[2]), within(z, limit[3])
			joint.Transform = CFrame.fromEulerAnglesXYZ(x, y, z)
			if key == "RH" then stride += x elseif key == "LH" then stride -= x end
		end
	end
	local gear = char:FindFirstChild("NpcSkirt")
	local weld = gear and gear:FindFirstChild("SkirtWeld", true)
	if weld and weld:IsA("Weld") then
		local want = math.rad(L.Skirt.Twist) * math.clamp(stride / math.rad(2 * L.Skirt.Hip[1]), -1, 1)
		local shown = approach(skirtTurn[weld] or 0, want, L.Skirt.Ease, dt)
		skirtTurn[weld] = shown
		weld.C0 = CFrame.Angles(0, shown, 0) * (weld:GetAttribute("Rest") or CFrame.identity)
	end
end

-- The carry pose of a class at a pace (0 = standing or walking, 1 = running),
-- written into `out`. Returns nil when the class has none.
function L.carryPose(class, run, out)
	local c = L.Carry[class]
	if not c then return nil end
	out = out or {}
	for key in pairs(L.CarryJoints) do
		local a, b = c.pose[key], (c.run or c.pose)[key]
		if a or b then
			a, b = a or b, b or a
			local o = out[key]
			if not o then o = { 0, 0, 0 } out[key] = o end
			o[1], o[2], o[3] = lerp(a[1], b[1], run), lerp(a[2], b[2], run), lerp(a[3], b[3], run)
		else
			out[key] = nil
		end
	end
	return out
end

return L

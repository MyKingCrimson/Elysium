-- Elysium: Ringbearers — movement animation (shared)
-- Put this ModuleScript in ReplicatedStorage, named "Locomotion".
--
-- Replaces Roblox's stock walk/run/idle. Every frame it reads a character's
-- velocity and builds a pose for the legs, hips, torso, head and free arms.
-- All numbers live in AnimConfig.Loco and AnimConfig.Dash.
--
--   feet       on the ground the legs are solved from where the feet are: a standing
--              foot stays on its spot in the world while the hips travel over it
--   idle       breathing, slow weight shifts over planted feet, small gestures
--   walk / jog / run / sprint   four gaits blended by speed: heel strike, push-off
--              from the toes, the hips bob, sway and roll over the standing leg,
--              opposite arm and leg with the arms trailing, a steadied head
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
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics"))
local BANK = require(ReplicatedStorage:WaitForChild("MoveBank"))
local LC = CFG.Loco
local LEG = KIN.Leg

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
	-- the point trails low behind, clear of the ground (past 180: it gets there over the shoulder)
	sword = { pose = { RS = { -12, 0, 10 }, RE = { 18, 0, 0 }, RW = { 206, 0, 0 } },
		run = { RS = { -26, 0, 16 }, RE = { 40, 0, 0 }, RW = { 184, 0, 0 } }, swing = { 0.22, 1 } },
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
	dual = { pose = { RS = { -18, 0, 12 }, RE = { 30, 0, 0 }, RW = { 222, 0, 0 }, LS = { -18, 0, -12 }, LE = { 30, 0, 0 }, LW = { 222, 0, 0 } },
		run = { RS = { -34, 0, 18 }, RE = { 40, 0, 0 }, RW = { 200, 0, 0 }, LS = { -34, 0, -18 }, LE = { 40, 0, 0 }, LW = { 200, 0, 0 } }, swing = { 0.35, 0.35 } },
	-- bow in the left hand at the side, the right arm free
	bow = { pose = { LS = { 6, 0, -10 }, LE = { 40, 0, 0 }, LW = { -20, 0, 0 } },
		run = { LS = { -6, 0, -12 }, LE = { 62, 0, 0 }, LW = { -20, 0, 0 } }, swing = { 1, 0.25 } },
	-- upright like a walking staff; tucked under the arm at a run
	staff = { pose = { RS = { 30, 0, 14 }, RE = { 60, 0, 0 }, RW = { 0, 0, 0 } },
		run = { RS = { 4, 0, 14 }, RE = { 84, 0, 0 }, RW = { -78, 0, 0 } }, swing = { 0.15, 0.9 } },
	-- weapon low on the right, the shield arm tucked against the body
	shield = { pose = { RS = { -12, 0, 10 }, RE = { 18, 0, 0 }, RW = { 204, 0, 0 }, LS = { 20, 0, -6 }, LE = { 85, 0, 0 } },
		run = { RS = { -28, 0, 14 }, RE = { 40, 0, 0 }, RW = { 182, 0, 0 }, LS = { 26, 0, -4 }, LE = { 92, 0, 0 } }, swing = { 0.2, 0.12 } },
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
		move = {}, pkShown = {}, pkLast = {}, -- poses reused every frame
		curve = 0, seed = math.random() * 40,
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
local FIELDS = { "cadence", "duty", "lift", "toe", "strike", "sink", "bob", "sway", "roll", "twist", "lean", "arm", "elbow" }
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
-- (on the ground the legs follow from the hips and the planted feet)
local START = { R = { -12, 0, 0 }, W = { -8, 0, 0 }, RS = { -30, 0, 6 }, LS = { 34, 0, -6 }, RE = { 60, 0, 0 }, LE = { 70, 0, 0 } }
local STOP = { R = { 11, 0, 0 }, W = { -4, 0, 0 }, RS = { 22, 0, 26 }, LS = { 22, 0, -26 }, RE = { 30, 0, 0 }, LE = { 30, 0, 0 } }
-- sharp 180: the outside foot plants and skids, the body drops and winds round it (authored turning left)
local TURN = { R = { 4, 28, -14 }, W = { -10, 30, 8 }, RS = { 10, 0, 40 }, LS = { -20, 0, -20 }, RE = { 35, 0, 0 }, LE = { 60, 0, 0 } }
local JUMP = { R = { -6, 0, 0 }, W = { 6, 0, 0 }, RH = { -14, 0, 0 }, LH = { -22, 0, 0 }, RK = { -6, 0, 0 }, LK = { -10, 0, 0 }, RA = { 30, 0, 0 }, LA = { 34, 0, 0 }, RS = { 70, 0, 16 }, LS = { 70, 0, -16 }, RE = { 30, 0, 0 }, LE = { 30, 0, 0 } }
local LAND_SOFT = { R = { -8, 0, 0 }, W = { -6, 0, 0 }, RS = { 10, 0, 14 }, LS = { 10, 0, -14 } }
local LAND_HARD = { R = { -26, 0, 0 }, W = { -22, 0, 0 }, N = { 20, 0, 0 },
	RS = { 20, 0, 26 }, RE = { 30, 0, 0 }, LS = { 58, 0, -10 }, LE = { 16, 0, 0 } }

-- rise fast, hold, fall: u is 0..1 through the one-shot
local function envelope(u, attack, release)
	if u <= 0 or u >= 1 then return 0 end
	if u < attack then return smooth(u / attack) end
	if u > 1 - release then return smooth((1 - u) / release) end
	return 1
end

---------------------------------------------------------------------------
-- Dashes and parkour moves. Their motion is finished offline (tools/animlab/moveplan.luau)
-- and lies in MoveBank as evenly spaced samples: here it is only read, mirrored and blended in.
-- `full` moves own the whole body; the others give hips, chest and the spots of the feet, and
-- leave the arms to the combat stance.
---------------------------------------------------------------------------
local MOVES = {} -- name -> { n, loop, full, seconds, channels }
for name, m in pairs(BANK) do
	local tr = m.tr
	local function limb(id, last) -- shoulder or hip x y z, elbow or knee x, wrist or ankle x (y) z
		return { tr[id .. (last == "arm" and "1" or "H1")] or 0, tr[id .. (last == "arm" and "2" or "H2")] or 0, tr[id .. (last == "arm" and "3" or "H3")] or 0,
			tr[id .. (last == "arm" and "4" or "K1")] or 0, tr[id .. (last == "arm" and "5" or "A1")] or 0, tr[id .. (last == "arm" and "6" or "A3")] or 0, last == "arm" and tr[id .. "7"] or 0 }
	end
	local function three(id) return { tr[id .. "1"] or 0, tr[id .. "2"] or 0, tr[id .. "3"] or 0 } end
	MOVES[name] = { n = m.n, loop = m.loop, full = m.full, seconds = m.frames / CFG.FPS, y = tr.y or 0, R = three("R"), W = three("W"), N = three("N"),
		legR = m.full and limb("R"), legL = m.full and limb("L"),
		armR = { [false] = limb("r0", "arm"), [true] = limb("r1", "arm") }, armL = { [false] = limb("l0", "arm"), [true] = limb("l1", "arm"), shield = limb("l2", "arm") },
		footR = not m.full and { tr.rf1 or 0, tr.rf2 or 0, tr.rf3 or 0, tr.rf4 or 0 }, footL = not m.full and { tr.lf1 or 0, tr.lf2 or 0, tr.lf3 or 0, tr.lf4 or 0 } }
end
local i0, i1, i2, i3, w0, w1, w2, w3 = 1, 1, 1, 1, 0, 1, 0, 0
-- the four samples around u and their weights; they serve every channel
local function seek(m, u)
	local n = m.n
	local x = (m.loop and u % 1 or math.clamp(u, 0, 1)) * n
	local i = math.min(math.floor(x), n - 1)
	local v = x - i
	i1, i2 = i + 1, i + 2
	i0 = i > 0 and i or m.loop and n or 1
	i3 = i + 3 <= n + 1 and i + 3 or m.loop and 2 or n + 1
	local v2, v3 = v * v, v * v * v
	w0, w1, w2, w3 = -0.5 * v3 + v2 - 0.5 * v, 1.5 * v3 - 2.5 * v2 + 1, -1.5 * v3 + 2 * v2 + 0.5 * v, 0.5 * v3 - 0.5 * v2
end
local function chan(c)
	return type(c) == "table" and c[i0] * w0 + c[i1] * w1 + c[i2] * w2 + c[i3] * w3 or c
end
local function put(pose, key, x, y, z)
	local p = pose[key]
	if not p then pose[key] = { x, y, z } return end
	p[1], p[2], p[3] = x, y, z
end
-- Writes a move at u (0..1) into `out`. mir = -1 plays its mirror image; bladeR, bladeL: whether a hand holds
-- a weapon (true), a shield ("shield") or nothing (false). Returns the sink in studs.
local function readMove(out, m, u, mir, bladeR, bladeL)
	seek(m, u)
	put(out, "R", wrapDeg(chan(m.R[1])), chan(m.R[2]) * mir, chan(m.R[3]) * mir)
	put(out, "W", chan(m.W[1]), chan(m.W[2]) * mir, chan(m.W[3]) * mir)
	put(out, "N", chan(m.N[1]), chan(m.N[2]) * mir, chan(m.N[3]) * mir)
	if m.full then
		for sg = 1, -1, -2 do
			local own = sg * mir > 0
			local leg = own and m.legR or m.legL
			local side = sg > 0 and "R" or "L"
			put(out, side .. "H", chan(leg[1]), chan(leg[2]) * mir, chan(leg[3]) * mir)
			put(out, side .. "K", chan(leg[4]), 0, 0)
			put(out, side .. "A", chan(leg[5]), 0, chan(leg[6]) * mir)
			local blade = sg > 0 and bladeR or sg < 0 and bladeL or false
			local arm = (own and m.armR or m.armL)[blade] or m.armL[blade]
			-- arms are kept as angles of their own side: + is always outward
			put(out, side .. "S", chan(arm[1]), chan(arm[2]) * sg, chan(arm[3]) * sg)
			put(out, side .. "E", chan(arm[4]), 0, 0)
			put(out, side .. "W", chan(arm[5]), chan(arm[7]) * sg, chan(arm[6]) * sg)
		end
	end
	return chan(m.y)
end
-- `pose` moves toward `src` by k
local function toward(pose, src, k)
	for key, v in pairs(src) do
		local p = pose[key]
		if not p then p = { 0, 0, 0 } pose[key] = p end
		p[1] += (v[1] - p[1]) * k
		p[2] += (v[2] - p[2]) * k
		p[3] += (v[3] - p[3]) * k
	end
end

-- which move a dash plays, and whether mirrored
local function dashMove(kind, f, s)
	if kind == "roll" then
		-- mostly sideways input gives the side-hop: a barrel roll reads wrong and spins the head
		if math.abs(s) > math.abs(f) then return MOVES.sidehop, s > 0 and 1 or -1 end
		if f < 0 then return MOVES.backflip, 1 end
	end
	return MOVES[kind], 1
end
local DASH = {}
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

-- Parkour poses -----------------------------------------------------------------
-- The moves of the Parkour system, by the name of their state: seconds of a one-shot (nil: held).
local PK_TIME = { vault = 0.36, vaultside = 0.3, vaultstep = 0.22, airdash = 0.35, kick = 0.3, roll = 0.45 }
local PK_MOVE = { climb = "climb", airdash = "airdash", slide = "slide", vault = "vault", vaultside = "vaultside", vaultstep = "vaultstep", roll = "roll" }
-- the move, its mirror, and u at `t` seconds. from: the state before (a kick-off depends on the wall it leaves)
local function parkourMove(state, t, from)
	if state == "wallrunR" or state == "wallrunL" then return MOVES.wallrun, state == "wallrunR" and 1 or -1, t / MOVES.wallrun.seconds end
	if state == "kick" then
		if from == "wallrunR" then return MOVES.kick, 1, t / PK_TIME.kick end
		if from == "wallrunL" then return MOVES.kick, -1, t / PK_TIME.kick end
		return MOVES.kickback, 1, t / PK_TIME.kick
	end
	local m = MOVES[PK_MOVE[state] or ""]
	if not m then return nil end
	if state == "slide" then return m, 1, 0.5 * smooth(0.1 + t / 0.3) end -- down, and it stays there
	return m, 1, m.loop and t / m.seconds or t / PK_TIME[state]
end
-- Poses written here: fn(pose, t, u, w, lean) adds itself with weight w and returns the sink.
local PK = {}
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

---------------------------------------------------------------------------
-- Feet. Everything here is in the body's own units (studs of a stock R15 body).
---------------------------------------------------------------------------
-- A foot that rolls over its toes (toe > 0) or its heel (toe < 0) turns about that edge, and
-- the edge stays put: how far the ankle goes forward and up for it.
local BALL, SOLE = 0.5, 0.25
local function rolled(toe)
	local r = math.rad(math.abs(toe))
	local sn, cs = math.sin(r), math.cos(r)
	return (BALL * (1 - cs) + SOLE * sn) * (toe < 0 and -1 or 1), BALL * sn + SOLE * (cs - 1)
end
-- One foot of the stride at phase u (0 = it lands): how far ahead of the hips it is,
-- how far its roll shifts the ankle along the foot, how high the ankle is above standing, the heel's lift in degrees.
-- tip: share of the toe and heel roll (less when stepping sideways, the other way round going back)
local function stride(u, duty, contact, g, tip)
	local front = contact * LC.FootFront
	local back = front - contact
	local a, toe, up = 0, 0, 0
	if u < duty then
		-- standing: it goes back exactly as fast as the body goes forward
		local v = u / duty
		toe = g.toe * smooth((v - 0.5) / 0.5) - g.strike * (1 - smooth(v / 0.25))
		a = front - contact * v
	else
		-- swinging through: leaves and lands close to the speed of the ground
		local v = (u - duty) / (1 - duty)
		local m = -contact / duty * (1 - duty)
		local v2, v3 = v * v, v * v * v
		a = (2 * v3 - 3 * v2 + 1) * back + (v3 - 2 * v2 + v) * m * 0.3 + (3 * v2 - 2 * v3) * front + (v3 - v2) * m * 0.3
		toe = g.toe * (1 - smooth(v / 0.75)) - g.strike * smooth((v - 0.55) / 0.45)
		up = g.lift * math.sin(math.pi * v ^ 0.82)
	end
	toe *= tip
	local da, du = rolled(toe)
	return a, da, up + du, toe
end

-- Puts an ankle at (x, z) of root space, `up` above standing. pel: the hips' rotation;
-- px, py, pz: the hips' pivot. Writes the leg angles into out (weight w over what is there).
local REACH = LEG.Thigh + LEG.Shin - 0.015
local STAND = LEG.Thigh + LEG.Shin -- hip above a standing ankle
local function plant(pose, side, x, z, up, toe, pel, px, py, pz, w)
	local sg = side == "R" and 1 or -1
	local hip = pel * Vector3.new(LEG.HipX * sg, 0, 0)
	local dx, dy, dz = x - px - hip.X, -STAND + up - py - hip.Y, z - pz - hip.Z
	dy = math.min(dy, -0.62) -- in a deep crouch the foot has less room to swing under the hip
	local flat = math.sqrt(dx * dx + dz * dz)
	local most = math.sqrt(math.max(0.01, REACH * REACH - dy * dy))
	if flat > most then
		-- too far: up on the toes first, then the foot comes along
		local rise = math.min((flat - most) * 0.8, 0.34)
		dy += rise
		toe = math.max(toe, 0) + math.deg(math.asin(rise / 0.5)) * (1 - math.clamp(toe, 0, 50) / 80)
		most = math.sqrt(math.max(0.01, REACH * REACH - dy * dy))
		if flat > most then dx, dz = dx * most / flat, dz * most / flat end
	end
	local l = pel:VectorToObjectSpace(Vector3.new(dx + hip.X, dy + hip.Y, dz + hip.Z))
	local hx, hz, k, ax, az = KIN.legIK(sg, l.X, l.Y + LEG.HipY, l.Z, pel, toe)
	local v = 1 - w
	for i = 1, 3 do
		local key = side .. (i == 1 and "H" or i == 2 and "K" or "A")
		local p = pose[key]
		if not p then p = { 0, 0, 0 } pose[key] = p end
		p[1] = p[1] * v + (i == 1 and hx or i == 2 and k or ax) * w
		p[2] *= v
		p[3] = p[3] * v + (i == 1 and hz or i == 3 and az or 0) * w
	end
end

-- Small things a body does when nothing happens, one at a time, seconds apart. Each adds
-- its share to the pose; g is the envelope. Returns sway, step (R foot), step (L foot).
local GESTURES = {
	function(pose, u, e, arms) -- a look over the shoulder, the chest follows the eyes
		add(pose, "N", 2, 46 * e, 0, 1)
		add(pose, "W", 0, 13 * e * smooth(u * 2), 0, 1)
		return 0.4
	end,
	function(pose, u, e, arms) -- rolls the shoulders and lets the breath go
		local c = math.sin(u * TAU)
		add(pose, "W", 5 * c * e, 0, 0, 1)
		add(pose, "RS", -10 * c * e, 0, 9 * e, arms)
		add(pose, "LS", -10 * c * e, 0, -9 * e, arms)
		add(pose, "N", 5 * e, 0, 9 * math.sin(u * TAU * 0.5) * e, 1)
		return 0
	end,
	function(pose, u, e, arms) -- shifts to the other foot and resettles it
		add(pose, "N", -7 * e, -16 * e, 0, 1)
		return -1
	end,
	function(pose, u, e, arms) -- looks the other way, chin up
		add(pose, "N", 6 * e, -40 * e, 3 * e, 1)
		add(pose, "W", 0, -10 * e, 0, 1)
		return -0.5
	end,
}

local NONE = { 1, 1 }
local weightsOut = { move = 0, run = 0, air = 0, full = 0, carry = 0, phase = 0, land = 0 }

-- st: state from L.new; root: HumanoidRootPart; grounded: bool.
-- opts: "none" | "one" | "two" (how busy the arms are; the old signature), or
--   { armed = "none"|"one"|"two", carry = L.Carry key or nil, hold = the weapon's Carry class or nil, build = "STR"|"DEX"|"MAG", frozen = bool,
--     parkour = a Parkour state name, or swing / hang / perch / reel, or nil;
--     lean = radians, for swing;
--     baseR = the LowerTorso angles, baseYaw = the turn (degrees), sink = the drop (studs) the
--       combat layer adds under this pose: the feet are solved for the sum;
--     feet = { R = { x, z }, L = { x, z } } where the stance's ankles stand;
--     quiet = 0..1, how far a clip owns the hips and legs; upper = share of this pose the torso keeps;
--     guard = bool (ready stance: a light bounce, no gestures), scale = leg length over a stock body's }
-- Returns pose { key = { x, y, z } }, rootDrop (studs), weights
--   { move, run, air, full (a dash pose owns the whole body), phase, land,
--     swayX, swayZ (studs to shift the root sideways and back), legs (1 = the leg angles are final) }.
function L.update(st, dt, root, grounded, opts)
	local armed, carry, build
	if type(opts) == "table" then
		armed, carry, build = opts.armed or "none", opts.carry and L.Carry[opts.carry], opts.build
	else
		armed = opts or "none"
	end
	local full_ = type(opts) == "table" and opts or NONE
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
	if dashing and st.dashKind then
		-- the burst of a dash is not a run: it leaves no stride, skid or lean behind when it ends
		st.speed, st.accel, st.slowSpeed = math.min(st.speed, LC.Gaits.run.speed), 0, 0
	end

	-- one-shots: start, stop, sharp turn ---------------------------------
	local FPS = CFG.FPS
	if not dashing and grounded then
		if st.start <= 0 and st.stop <= 0 and st.prevSpeed < 5 and speed > 7 and rawAccel > LC.StartAccel * 0.5 then
			st.start = 1
		end
		if st.stop <= 0 and st.slowSpeed > 15 and speed < 6 then
			st.stop = 1
			st.stopLead = math.sin(st.phase + 0.6) >= 0 and 1 or -1 -- the foot that is coming down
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
	-- how hard the path bends (sideways g): the body leans into it
	local look = root.CFrame.LookVector
	if st.look and speed > 3 and grounded and st.turn <= 0 then
		local rate = math.clamp((st.look.Z * look.X - st.look.X * look.Z) / math.max(dt, 1e-3), -8, 8)
		st.curve = approach(st.curve, rate * st.speed * math.max(0, st.fwdS), 7, dt)
	else
		st.curve = approach(st.curve, 0, 9, dt)
	end
	st.look = look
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
	local move = math.clamp((st.speed - 0.6) / 3.4, 0, 1) * (1 - st.air) * (1 - 0.9 * dw)
	local run = math.clamp((st.speed - LC.Gaits.jog.speed) / (LC.Gaits.run.speed - LC.Gaits.jog.speed), 0, 1)
	local f, s = st.fwdS, st.sideS
	local fa, sa = math.abs(f), math.abs(s)
	local back = math.clamp(-f, 0, 1) -- 1 = straight backwards
	local BP, SF = LC.Backpedal, LC.Strafe
	local scale = full_.scale or 1
	-- a quicker cadence means a shorter stride at the same speed, and the other way round;
	-- small steps when creeping, sideways and backwards
	local short = lerp(1, SF.stride, sa * sa) * lerp(1, BP.stride, back) * lerp(0.5, 1, smooth(st.speed / LC.Gaits.walk.speed))
	local len = g.stride / cadMul * short
	st.phase = (st.phase + dt * st.speed / scale / len * TAU * (1 - dw)) % TAU
	local p = st.phase
	-- the right foot lands at phase 90 degrees, so its leg is furthest forward at sin = 1
	local uR = (p / TAU - 0.25) % 1
	local uL = (uR + 0.5) % 1
	local contact = math.min(len * g.duty, LC.MaxContact * lerp(1, 0.62, sa * sa))
	local duty = contact / len
	local sR = math.sin(p)
	local mid = math.cos((uR - duty / 2) * TAU) -- 1 while the right leg carries, -1 while the left does
	local twice = math.cos((uR - duty / 2) * 2 * TAU) -- 1 over each standing leg

	local pose = {}
	local w = move
	local alongX, alongZ = s, -f
	do local m = math.sqrt(s * s + f * f) local k = math.max(m, 0.5) alongX, alongZ = s / k, -f / k end -- (a reversal passes through small steps, never a jump)

	-- hips and torso ---------------------------------------------------------
	local swayX, swayZ = g.sway * mid * w * (1 - 0.6 * sa), 0
	local sink = (g.sink - g.bob * bobMul * twice) * w
	local twist = g.twist * w
	add(pose, "R", 0, sR * twist * f, 0, 1) -- the pelvis turns with the forward leg
	add(pose, "W", 0, -sR * twist * 1.9 * f, 0, 1) -- the shoulders counter-turn
	-- the hip of the swinging leg drops, the shoulders stay level
	add(pose, "R", 0, 0, g.roll * mid * w, 1)
	add(pose, "W", 0, 0, -g.roll * 1.35 * mid * w, 1)
	-- the hips open toward the way you travel, the chest stays on target
	local open = SF.open * s * (1 - 0.25 * fa) * w * (f > -0.25 and -1 or 1)
	st.open = approach(st.open or 0, open, 12, dt)
	add(pose, "R", 0, st.open, 0, 1)
	add(pose, "W", 0, -st.open * 0.8, 0, 1)
	local lean = (g.lean * leanMul * math.max(0, f) + BP.lean * back) * w
	local curve = math.clamp(st.curve * 0.24, -LC.TurnLean, LC.TurnLean) * w
	add(pose, "R", -lean * 0.62 - math.clamp(st.accel * 0.4, -8, 10) * (1 - dw), 0, curve - s * 5 * w, 1)
	add(pose, "W", -lean * 0.38 + 1.6 * twice * run * w, curve * 0.5, -s * 2 * w - curve * 0.35, 1)

	-- arms: opposite arm and leg, a beat behind them; elbows fold as the pace rises -------
	local sw = carry and carry.swing or NONE
	local rArm = (armed == "none" and 1 or (carry and sw[1] or 0.25))
	local lArm = (armed == "two" and 0.2 or (carry and sw[2] or 1))
	local aR, eR = math.sin(p - LC.ArmLag), math.sin(p - LC.ArmLag * 2)
	local armAmp = g.arm * w * armMul * lerp(1, BP.arm, back) * lerp(1, 0.55, sa)
	local elbow = g.elbow * w * lerp(1, 0.75, sa)
	-- (the arm swings further back than forward at the elbow's height: the hand travels a curve)
	add(pose, "RS", -armAmp * aR - 5 * run * w, 0, (6 - 5 * math.max(0, -aR) * run) * w, rArm)
	add(pose, "LS", armAmp * aR - 5 * run * w, 0, -(6 - 5 * math.max(0, aR) * run) * w, lArm)
	add(pose, "RE", elbow - (10 + 12 * run) * eR * w, 0, 0, rArm)
	add(pose, "LE", elbow + (10 + 12 * run) * eR * w, 0, 0, lArm)
	add(pose, "RW", 8 * eR * w, 0, 0, armed == "none" and 1 or 0)
	add(pose, "LW", -8 * eR * w, 0, 0, lArm)

	-- idle: the weight rests on one leg, then the other; breathing --------------------------
	local idle = (1 - move) * (1 - st.air) * (1 - dw) * (1 - (full_.quiet or 0)) -- an attack brings its own hips
	local calm = full_.guard and 0.25 or 1
	local tm = st.time + st.seed
	local breath = math.sin(tm * 1.7)
	add(pose, "W", 1.8 * breath, 0, 0, idle)
	add(pose, "N", -1.4 * breath, 0, 0, idle)
	add(pose, "RS", -0.8 * breath, 0, 3 + 1.8 * breath, idle * (armed == "none" and 1 or 0))
	add(pose, "LS", -0.8 * breath, 0, -3 - 1.8 * breath, idle * (armed == "two" and 0 or 1))
	-- cycles that never line up, so the idle never loops visibly; the shift rests at its ends
	local shift = math.sin(tm * 0.62) * 0.75 + math.sin(tm * 0.27 + 1.7) * 0.35
	shift = shift * (1.5 - 0.5 * shift * shift) * calm
	local ID = LC.Idle
	swayX += ID.sway * shift * idle
	sink += (ID.sink + 0.018 * breath) * idle
	add(pose, "R", 0, 2 * math.sin(tm * 0.43) * calm, 3.4 * shift, idle)
	add(pose, "W", 0, 3 * math.sin(tm * 0.57 + 0.8) * calm, -4.2 * shift, idle)
	add(pose, "N", 0, 0, 1.4 * shift, idle)
	local glance = math.sin(tm * 0.37) * 0.6 + math.sin(tm * 0.13 + 2.1) * 0.4
	local headLook = 9 * glance * idle * calm
	if full_.guard then
		-- on the balls of the feet: a light bounce that drifts forward and back
		local b = tm * LC.Ready.rate * TAU
		sink += LC.Ready.bounce * (0.5 + 0.5 * math.sin(b)) * idle
		swayZ += 0.05 * math.sin(b * 0.5) * idle
		add(pose, "W", 1.2 * math.sin(b - 0.7), 0, 0, idle)
	end
	-- a small gesture now and then, never twice the same
	local stepR, stepL = 0, 0
	if idle > 0.95 and not full_.guard and st.start <= 0 and st.stop <= 0 then
		if not st.nextGesture then st.nextGesture = st.time + lerp(ID.every[1], ID.every[2], math.random()) end
		if not st.gesture and st.time >= st.nextGesture then
			local n = math.random(1, #GESTURES - 1)
			if n >= (st.lastGesture or 99) then n += 1 end
			st.gesture, st.lastGesture, st.gestureT = GESTURES[n], n, 0
		end
	elseif st.gesture and st.gestureT < 1.7 then
		st.gestureT = math.max(st.gestureT, 1.7) -- interrupted: straight to the way out
	end
	if st.gesture then
		st.gestureT += dt
		local u = st.gestureT / 2.4
		local e = smooth(u / 0.3) * (1 - smooth((u - 0.7) / 0.3))
		local k = st.gesture(pose, u, e * idle, armed == "none" and 1 or 0)
		swayX += 0.12 * k * e * idle
		if k == -1 then stepR = math.sin(math.pi * math.clamp((u - 0.32) / 0.22, 0, 1)) * 0.17 * idle end
		if u >= 1 then st.gesture = nil st.nextGesture = st.time + lerp(ID.every[1], ID.every[2], math.random()) end
	end

	-- build flavour: stance width and chest carriage, at rest and on the move
	if fl then
		local on = (1 - st.air) * (1 - dw)
		add(pose, "W", fl.chest, 0, 0, on)
		sink += math.max(0, fl.stance) * 0.012 * on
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
	local hold = full_.hold
	local bladeR, bladeL = hold ~= nil and hold ~= "bow", hold == "shield" and "shield" or hold == "dual" or hold == "bow"
	local dashDrop, full = 0, 0
	local spots, spotK, spotMir -- where a dash that is not `full` puts the feet
	if st.dashT > 0 then
		local m, mir = dashMove(st.dashKind, st.dashF, st.dashS)
		if not m then
			dashDrop = DASH.lean(pose, dashU, f, s, dw, rArm, lArm)
		else
			local k = smooth(dashU * m.seconds / 0.08) * (1 - smooth((dashU - 0.8) / 0.2)) -- five frames in, whatever the weapon was doing
			local sinkTo = readMove(st.move, m, dashU, mir, bladeR, bladeL)
			if m.full then
				toward(pose, st.move, k)
				full = k
			else
				for _, key in ipairs({ "R", "W", "N" }) do local v = st.move[key] add(pose, key, v[1], v[2], v[3], k) end
				spots, spotK, spotMir = m, k, mir
			end
			dashDrop = sinkTo * k * scale
		end
	end

	-- parkour: the pose of the move takes the whole body, eased in and out ----------
	local pk = type(opts) == "table" and opts.parkour or nil
	if pk and not PK[pk] and not parkourMove(pk, 0) then pk = nil end
	if pk then
		if pk ~= st.pkState then
			-- one move runs into the next: what was shown fades out under it
			st.pkFrom, st.pkState, st.pkT = st.pkState, pk, 0
			st.pkFade = (st.pkW or 0) > 0.3 and 1 or 0
			if st.pkFade > 0 then
				for key, v in pairs(st.pkShown) do put(st.pkLast, key, v[1], v[2], v[3]) end
				st.pkLastDrop = st.pkDrop or 0
			end
		end
		st.pkT += dt
	end
	st.pkW = approach(st.pkW or 0, pk and 1 or 0, pk and 26 or 12, dt)
	if st.pkW < 0.01 and not pk then st.pkW, st.pkState = 0, nil end
	if st.pkState and st.pkW > 0 then
		local pw = st.pkW
		st.pkLean = approach(st.pkLean or 0, math.deg(type(opts) == "table" and tonumber(opts.lean) or 0), 14, dt)
		local shownPose = st.pkShown
		local d
		local m, mir, u = parkourMove(st.pkState, st.pkT or 0, st.pkFrom)
		if m then
			d = readMove(shownPose, m, u, mir, bladeR, bladeL) * scale
			if st.pkState == "slide" then
				-- the ground rattles through the body
				local rt = st.pkT * 23
				d += 0.03 * math.sin(rt)
				shownPose.W[1] += 1.2 * math.sin(rt + 0.8)
				shownPose.N[1] -= 0.8 * math.sin(rt + 1.4)
			end
		else
			for _, v in pairs(shownPose) do v[1], v[2], v[3] = 0, 0, 0 end
			d = PK[st.pkState](shownPose, st.pkT or 0, 0, 1, st.pkLean)
		end
		if (st.pkFade or 0) > 0 then
			st.pkFade = math.max(0, st.pkFade - dt / 0.09)
			local k = smooth(st.pkFade)
			toward(shownPose, st.pkLast, k)
			d += (st.pkLastDrop - d) * k
		end
		st.pkDrop = d
		toward(pose, shownPose, pw)
		dashDrop = dashDrop * (1 - pw) + d * pw
		full = math.max(full, pw)
	end

	-- feet off the ground: roughly in line with the shin ----------------------------
	for _, side in ipairs({ "R", "L" }) do
		local h, k = pose[side .. "H"], pose[side .. "K"]
		local hx, kx = h and h[1] or 0, k and k[1] or 0
		add(pose, side .. "A", -(hx + kx) * 0.55, 0, 0, (1 - a * 0.6) * (1 - full))
	end
	local stopE = st.stop > 0 and envelope(1 - st.stop, 0.2, 0.55) or 0
	sink += 0.34 * ls + 1.0 * lh + turnDrop + 0.24 * stopE
	if st.start > 0 then sink += 0.1 * envelope(1 - st.start, 0.25, 0.5) end
	local drop = sink * (1 - a) * (1 - full) * scale + dashDrop
	-- feet on the ground: solved from where they stand -------------------------------
	local own = (1 - full) * (spots and 1 or 1 - (st.dashKind and dw or 0)) * (1 - smooth(a * 1.3))
	if spots then own = math.max(own, spotK) end
	if own > 0.01 then
		local r, br = pose.R, full_.baseR
		local up_ = full_.upper or 1
		local pel = CFrame.Angles(math.rad(r[1] * up_), math.rad(r[2] * up_), math.rad(r[3] * up_))
		if full_.baseYaw and full_.baseYaw ~= 0 then pel *= CFrame.Angles(0, math.rad(full_.baseYaw), 0) end
		if br then pel *= CFrame.Angles(math.rad(br[1]), math.rad(br[2]), math.rad(br[3])) end
		local py = -(drop + (full_.sink or 0)) / scale
		local feet = full_.feet or ID.feet
		local wide = fl and fl.stance * 0.02 or 0
		local yaw = math.rad(st.open)
		local cy, sy = math.cos(yaw), math.sin(yaw)
		local tip = f >= 0 and lerp(0.35, 1, fa) or lerp(0.35, -0.5, fa)
		for _, side in ipairs({ "R", "L" }) do
			local sg = side == "R" and 1 or -1
			local ahead, along, up, toe = stride(side == "R" and uR or uL, duty, contact, g, tip)
			-- the stride turns with the opened hips; a run comes in under the middle
			local half = lerp(0.48, 0.4, run) * sg
			local gx, gz = half * cy + alongX * ahead - sy * along, -half * sy + alongZ * ahead - cy * along
			local home = feet[side]
			local ix, iz = home[1] + wide * sg, home[2]
			local iu = side == "R" and stepR or stepL
			-- a hard stop digs the front foot in ahead of the body, a sharp turn the outer one beside it
			if stopE > 0 then
				local lead = (st.stopLead or 1) * sg
				ix, iz = ix + alongX * (lead > 0 and 0.62 or -0.3) * stopE, iz + alongZ * (lead > 0 and 0.62 or -0.3) * stopE
			end
			if lh > 0 then iz += (sg > 0 and -0.5 or 0.42) * lh end
			if st.turn > 0 then gx += (sg == st.turnSide and 0.5 or 0.12) * sg * turnDrop / 0.35 end
			local x, z = lerp(ix, gx, w), lerp(iz, gz, w)
			local rise, tilt = lerp(iu, up, w), toe * w
			if spots then
				seek(spots, dashU)
				local spot = sg * spotMir > 0 and spots.footR or spots.footL
				x, z = lerp(x, chan(spot[1]) * spotMir, spotK), lerp(z, chan(spot[2]), spotK)
				rise, tilt = lerp(rise, chan(spot[3]), spotK), lerp(tilt, chan(spot[4]), spotK)
			end
			plant(pose, side, x, z, rise, tilt, pel, swayX, py, swayZ, own)
		end
	end
	-- head stabilisation: the neck takes back a share of what the body below it does
	local r, wst = pose.R, pose.W
	-- angles are wrapped first: a whole turn (roll, flip) ends at 360, which is no lean at all,
	-- and the share fades with `full` instead of switching, so the head never snaps as a move ends
	local hs = LC.HeadStable * (1 - full)
	local rx, ry, rz = wrapDeg(r[1]) * (1 - full), wrapDeg(r[2]), wrapDeg(r[3])
	add(pose, "N", -(rx + wst[1]) * hs, -(ry + wst[2]) * (hs + 0.1) + headLook, -(rz + wst[3]) * hs * 0.85, 1)

	weightsOut.move = math.max(move, dw)
	weightsOut.run = run
	weightsOut.air = st.air
	weightsOut.full = full
	weightsOut.phase = p
	weightsOut.swayX, weightsOut.swayZ = swayX * scale * (1 - a) * (1 - full), swayZ * scale * (1 - a) * (1 - full)
	weightsOut.legs = own
	weightsOut.land = math.max(ls, lh)
	return pose, drop, weightsOut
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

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
--   start, stop, turn   no poses of their own: springs carry the weight (Footwork), the
--              head turns first, then chest and hips, and the feet close with real steps
--   strafe     8 directions: the legs step along the way you move while the
--              body keeps facing where you look (lock-on, shift-lock)
--   backpedal  short, careful steps, weight back
--   jump       a leap off one leg on the run, off both from a stand; the legs reach for
--              the ground before they meet it and run on. Only a long fall lands hard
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
local FOOT = require(ReplicatedStorage:WaitForChild("Footwork"))
local BANK = require(ReplicatedStorage:WaitForChild("MoveBank"))
local LC = CFG.Loco
local LEG = KIN.Leg

local L = {}

local function lerp(a, b, t) return a + (b - a) * t end
local function approach(cur, target, rate, dt) return cur + (target - cur) * (1 - math.exp(-rate * dt)) end
local function smooth(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
local TAU = math.pi * 2
-- close to x while small, never past `most`
local function soft(x, most) return most * math.tanh(x / most) end
local function wrapDeg(a) return (a + 180) % 360 - 180 end
local function wrapRad(a) return (a + math.pi) % TAU - math.pi end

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
	-- upright at the side, the fist at the ribs so the butt clears the ground; levelled at the trail when running
	spear = { pose = { RS = { 24, 0, 12 }, RE = { 84, 0, 0 }, RW = { -30, 0, 0 } },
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
		phase = 0, speed = 0, pace = 0, air = 0, airT = 0,
		time = 0, sideS = 0, fwdS = 1, vy = 0, lastVy = 0,
		lead = 1, leap = 0, landHard = 0, landPow = 0, skid = 0, exert = 0, low = 0,
		dashT = 0, dashDur = 0.3, dashKind = nil, dashF = 1, dashS = 0,
		pkState = nil, pkT = 0, pkW = 0, pkOut = 0, pkSlow = 0,
		move = {}, pkShown = {}, pkLast = {}, moveArms = {}, pkArms = {}, -- poses reused every frame
		seed = math.random() * 40,
		fw = FOOT.new(),
		frame = { x = 0, y = 0, z = 0, yaw = 0, point = 0, face = 0, scale = 1, rx = 1, rz = 0, bx = 0, bz = 1, vx = 0, vz = 0, speed = 0, grounded = true, dashing = false, aim = 0, own = 1 },
		yield = {}, -- follow-through of each joint (carryOn)
		trail = 1,
		kneeOut = {}, -- how far each leg is turned out of the hip in a crouch (radians)
		gait = { phase = 0, duty = 0.5, swing = 0.2, alongX = 0, alongZ = -1, contact = 1, front = 0.5,
			R = { x = 0, z = 0, up = 0, toe = 0, u = 0, ahead = 0, homeX = 0, homeZ = 0, homeUp = 0 },
			L = { x = 0, z = 0, up = 0, toe = 0, u = 0, ahead = 0, homeX = 0, homeZ = 0, homeUp = 0 } },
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
local LAND_HARD = { R = { -20, 0, 0 }, W = { -20, 0, 0 }, N = { 18, 0, 0 },
	RS = { 20, 0, 26 }, RE = { 30, 0, 0 }, LS = { 58, 0, -10 }, LE = { 16, 0, 0 } }

-- In the air: how the body looks at these shares of a plain jump's speed (1 leaving the ground, 0 the
-- top, -1 meeting it again). Each row: hip, knee, ankle of the leading leg, the same of the trailing
-- one, chest, then the arm opposite the leading leg (shoulder, out, elbow) and the other arm.
local AIR_AT = { 1, 0.45, 0, -0.5, -1, -1.8 }
local LEAP = {
	{ 60, -74, 2, -36, -6, -46, -8, 56, 8, 64, -50, 12, 50 },
	{ 82, -42, -14, -40, -16, -48, 5, 66, 22, 40, -58, 26, 34 },
	{ 92, -100, -16, 46, -108, -34, -16, 44, 42, 46, -26, 46, 44 },
	{ 66, -40, -4, 34, -92, -28, -12, 30, 50, 40, -12, 52, 40 },
	{ 31, -15, 9, -4, -66, -22, -7, 26, 38, 44, -10, 36, 46 },
	{ 24, -26, 0, 2, -58, -20, -10, 52, 62, 34, 28, 66, 36 },
}
local HOP = {
	{ -6, -8, -40, -10, -6, -42, 5, 96, 12, 34, 84, 14, 40 },
	{ 2, -14, -46, -10, -12, -46, 8, 118, 20, 26, 104, 22, 30 },
	{ 62, -92, -20, 46, -88, -26, -13, 66, 38, 44, 56, 40, 48 },
	{ 40, -44, -6, 26, -42, -12, -9, 34, 50, 40, 26, 52, 42 },
	{ 16, -22, 4, 8, -22, 2, -3, 26, 38, 40, 20, 40, 40 },
	{ 26, -40, -4, 4, -34, -12, -8, 50, 64, 34, 44, 66, 36 },
}
local airRow = table.create(13, 0)
local function airAt(c, leap)
	local i = 1
	while i < #AIR_AT - 1 and c < AIR_AT[i + 1] do i += 1 end
	local t = math.clamp((AIR_AT[i] - c) / (AIR_AT[i] - AIR_AT[i + 1]), 0, 1)
	local i0, i3 = math.max(i - 1, 1), math.min(i + 2, #AIR_AT)
	local t2, t3 = t * t, t * t * t
	local w0, w1, w2, w3 = -0.5 * t3 + t2 - 0.5 * t, 1.5 * t3 - 2.5 * t2 + 1, -1.5 * t3 + 2 * t2 + 0.5 * t, 0.5 * t3 - 0.5 * t2
	for n = 1, 13 do
		local a = LEAP[i0][n] * w0 + LEAP[i][n] * w1 + LEAP[i + 1][n] * w2 + LEAP[i3][n] * w3
		local b = HOP[i0][n] * w0 + HOP[i][n] * w1 + HOP[i + 1][n] * w2 + HOP[i3][n] * w3
		airRow[n] = b + (a - b) * leap
	end
	return airRow
end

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
	MOVES[name] = { name = name, n = m.n, loop = m.loop, full = m.full, seconds = m.frames / CFG.FPS, y = tr.y or 0, R = three("R"), W = three("W"), N = three("N"),
		legR = m.full and limb("R"), legL = m.full and limb("L"),
		armR = { [false] = limb("r0", "arm"), [true] = limb("r1", "arm") }, armL = { [false] = limb("l0", "arm"), [true] = limb("l1", "arm"), shield = limb("l2", "arm") },
		footR = not m.full and { tr.rf1 or 0, tr.rf2 or 0, tr.rf3 or 0, tr.rf4 or 0 }, footL = not m.full and { tr.lf1 or 0, tr.lf2 or 0, tr.lf3 or 0, tr.lf4 or 0 } }
end
-- A long weapon (greatsword, polearm, staff) in a move that folds the body: the arm that holds it takes one pose for the
-- whole move, found by tools/animlab/long_arms.luau so that blade and shaft stay out of the legs, the chest and the
-- ground. Per move and carry class: shoulder x, y, out, elbow, wrist x, y, z. No row = the one-handed arm of the bank.
L.LongHold = { greatsword = true, spear = true, staff = true }
L.LongArm = { -- found by tools/animlab/long_arms.luau
	-- vaults: the weapon rests over the right shoulder, point back, elbow low, a hand's width from the neck (set by hand
	-- from the carry of a run; arm_probe.luau says where it lies). Slide: a greatsword trails behind the body with its
	-- point just over the ground, a shaft lies low along the outside of the hip, point ahead.
	vaultstep = { greatsword = { 40, 0, 28, 128, 68, 0, 0 }, spear = { 40, 0, 28, 128, 68, 0, 0 }, staff = { 40, 0, 28, 128, 68, 0, 0 }, shieldspear = { -90, 0, 15, 0, 150, 0, 0 } },
	vaultside = { greatsword = { 40, 0, 38, 128, 45, -30, 20 }, spear = { 40, 0, 38, 128, 45, -30, 20 }, staff = { 40, 0, 38, 128, 45, -30, 20 }, shieldspear = { -90, 0, 10, 0, 120, 0, 0 } },
	vault = { greatsword = { 50, 0, 30, 120, 72, 0, 0 }, spear = { 50, 0, 30, 120, 72, 0, 0 }, staff = { 50, 0, 30, 120, 72, 0, 0 }, shieldspear = { -100, 0, 0, 0, 180, -15, -35 } },
	slide = { greatsword = { -35, 0, 0, 30, 150, -20, 20 }, spear = { -60, 0, 10, 84, -30, 18, 0 }, staff = { -60, 0, 10, 84, -30, 18, 0 }, shieldspear = { -80, 0, 45, 0, 180, 0, 0 } },
	-- a roll: one pose for each quarter of it. Only the spear beside a shield has a clean one; greatsword, spear and
	-- staff keep the arm of the bank (every pose tried swept them through the ground between the quarters)
	roll = { shieldspear = { { -40, 0, 10, 30, 210, 0, 0 }, { 40, 0, 0, 30, 330, 0, 0 }, { 100, 0, 5, 30, 330, 0, 0 }, { 100, 0, 5, 30, 300, 0, 0 } } },
	airdash = { greatsword = { 40, 0, 28, 128, 68, 0, 0 }, -- trails behind the body, like in the slide
		spear = { -15, 0, 15, 90, -30, 0, 0 },
		staff = { 0, 0, 0, 80, -80, 0, 0 },
		shieldspear = { -28, 0, 14, 40, 182, 0, 0 } },
}
for name, rows in pairs(L.LongArm) do if MOVES[name] then MOVES[name].long = rows end end
-- Climbing takes both hands: a long weapon swings onto the back before the first grip and returns on top. The climb
-- never waits for it. weights.stow (0..1) says how far it is there; whoever welds the weapon shows it with L.stowed.
-- how the body answers each: follow = how fast the weapon follows the hand (20: it arrives some 3 frames late)
L.Heavy = {
	greatsword = { follow = 20, swing = 0, hips = 3.5, pull = 5, balance = 13 },
	spear = { follow = 34, swing = 7, hips = 1, pull = 0, balance = 5 },
	staff = { follow = 34, swing = 7, hips = 1, pull = 0, balance = 5 },
	shieldspear = { follow = 34, swing = 5, hips = 0, pull = 0, balance = 0 },
}
L.StowSeconds = 0.15
L.Stow = { -- where the grip lies on the chest: flat and slanted across the back, clear of the head and the arms: a sword's hilt at the right shoulder and its point down, a shaft past the left side of the head
	greatsword = CFrame.new(0.55, 0.6, 0.74) * CFrame.Angles(0, 0, math.rad(148)),
	spear = CFrame.new(-0.5, 0.5, 0.95) * CFrame.Angles(0, 0, math.rad(30)),
	staff = CFrame.new(-0.5, 0.5, 0.95) * CFrame.Angles(0, 0, math.rad(30)),
	shieldspear = CFrame.new(-0.5, 0.5, 0.95) * CFrame.Angles(0, 0, math.rad(30)),
}
-- held: the weapon's CFrame in the hand; chest: the UpperTorso's; w: weights.stow. The weapon's CFrame to show.
function L.stowed(class, chest, held, w)
	local at = L.Stow[class]
	if not at or w <= 0 then return held end
	-- on its way it swings out past the right shoulder, not through the chest
	local k = smooth(w)
	local c = held:Lerp(chest * at, k)
	return c + chest:VectorToWorldSpace(Vector3.new(1.3, 0.7, 0.3)) * math.sin(math.pi * k)
end
-- Empty hands on a wall swing in plain curves: fn(u, own) -> shoulder x, out, elbow, wrist. own: the arm on the side
-- the move was made for (the wall's side in a wall run).
MOVES.wallrun.swing = function(u, own)
	local c = math.cos(u * TAU)
	if own then return 22 - 38 * c, 8 + 4 * c, 60 - 14 * c, 12 end -- fingertips along the stone
	return -16 + 56 * c, 30 - 8 * c, 66 + 10 * c, 0 -- the free arm drives against the leading leg
end
-- A blade in the hand: low and back. On the wall's side it is carried along the body, tip and pommel clear of the
-- stone, and held still in the world while the body bounds: mean, cos, sin, cos 2, sin 2 of the shoulder (x, y, out),
-- the elbow and the wrist (x, y, z). The hands follow a breath late (MoveArms); these run that much ahead.
local TRAIL = { { -27.1, 3.9, -0.1, -1.4, 1.4 }, { 30.1, 10, -4.1, 0.2, 1 }, { -19.9, -0.4, 0.8, 0.3, -0.1 }, { 30.4, -7.3, 0.5, 1.6, -0.5 },
	{ 214.3, -2.1, 1.3, 3.8, 2.6 }, { 18.2, 4.8, -1.3, -1.7, -0.5 }, { 30.5, 2, -1.1, -0.5, 0.8 } }
MOVES.wallrun.trail = function(u, own)
	local c, s = math.cos(u * TAU), math.sin(u * TAU)
	if not own then return -34 - 10 * c, 22, 40 - 6 * c, 196, 0, 0, 0 end
	local c2, s2 = c * c - s * s, 2 * s * c
	local function at(i) local t = TRAIL[i] return t[1] + t[2] * c + t[3] * s + t[4] * c2 + t[5] * s2 end
	return at(1), at(3), at(4), at(5), at(2), at(6), at(7)
end
MOVES.climb.swing = function(u, own)
	local a = (u + (own and 0.5 or 0)) * TAU
	return 92 + 56 * math.cos(a), 13 + 5 * math.sin(a), 78 - 42 * math.cos(a - 0.35), 16 * math.sin(a)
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
			local long = sg > 0 and mir > 0 and m.long and m.long[blade]
			if blade and blade ~= "shield" then blade = true end
			local arm = (own and m.armR or m.armL)[blade] or m.armL[blade]
			-- arms are kept as angles of their own side: + is always outward
			if long then
				if type(long[1]) == "table" then
					-- one pose for each part of the move, run into each other
					local n = #long
					local x = math.clamp(u, 0, 1) * n - 0.5
					local i = math.clamp(math.floor(x), 0, n - 1)
					local a, b, t = long[math.max(i, 1)], long[math.min(i + 1, n)], smooth(x - i)
					put(out, "RS", lerp(a[1], b[1], t), lerp(a[2], b[2], t), lerp(a[3], b[3], t))
					put(out, "RE", lerp(a[4], b[4], t), 0, 0)
					put(out, "RW", a[5] + wrapDeg(b[5] - a[5]) * t, lerp(a[6], b[6], t), lerp(a[7], b[7], t))
				else
					put(out, "RS", long[1], long[2], long[3])
					put(out, "RE", long[4], 0, 0)
					put(out, "RW", long[5], long[6], long[7])
				end
			elseif m.swing and (not blade or blade == true and m.trail) then
				local x, z, e, h, y, hy, hz = (blade and m.trail or m.swing)(u, own)
				put(out, side .. "S", x, (y or 0) * sg, z * sg)
				put(out, side .. "E", e, 0, 0)
				put(out, side .. "W", h, (hy or 0) * sg, (hz or 0) * sg)
			else
				put(out, side .. "S", chan(arm[1]), chan(arm[2]) * sg, chan(arm[3]) * sg)
				put(out, side .. "E", chan(arm[4]), 0, 0)
				put(out, side .. "W", chan(arm[5]), chan(arm[7]) * sg, chan(arm[6]) * sg)
			end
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

-- The arms of a finished move, taken a breath later and rounder than they were solved: a hand that changes its grip
-- in two samples would flick. `store` keeps what was shown; fresh starts it over.
local ARMS = { "RS", "RE", "RW", "LS", "LE", "LW" }
local function soften(store, pose, dt, fresh)
	local k = 1 - math.exp(-LC.MoveArms * dt)
	for _, key in ipairs(ARMS) do
		local v = pose[key]
		if v then
			local q = store[key]
			if not q or fresh then
				q = q or {}
				store[key] = q
				for i = 1, 3 do q[i], q[i + 3] = v[i], v[i] end
			else
				for i = 1, 3 do
					q[i] += (v[i] - q[i]) * k
					q[i + 3] += (q[i] - q[i + 3]) * k
				end
			end
			v[1], v[2], v[3] = q[4], q[5], q[6]
		end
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
local PK_TIME = { vault = 0.36, vaultside = 0.3, vaultstep = 0.22, airdash = 0.35, kick = 0.43, roll = 0.45 }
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
	if state == "slide" then return m, 1, 0.36 * smooth(0.2 + t / 0.24) end -- down at once; the rest of the way as it slows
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
-- how high the foot is lifted (its roll not counted), the heel's lift in degrees.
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
	return a, up, toe * tip
end

-- Puts an ankle at (x, z) of root space, `up` above standing. pel: the hips' rotation;
-- px, py, pz: the hips' pivot. Writes the leg angles into out (weight w over what is there).
local REACH = LEG.Thigh + LEG.Shin - 0.015
local ANKLE = 30 -- degrees a standing foot may be turned against its shin before it gives way
local STAND = LEG.Thigh + LEG.Shin -- hip above a standing ankle
-- turn: degrees the foot points away from the hips; weight: 0..1, how far it stands on the ground.
local function plant(pose, side, x, z, up, toe, pel, px, py, pz, w, turn, weight, low, out, dt)
	local sg = side == "R" and 1 or -1
	local hip = pel * Vector3.new(LEG.HipX * sg, 0, 0)
	local dx, dy, dz = x - px - hip.X, -STAND + up - py - hip.Y, z - pz - hip.Z
	local flat = math.sqrt(dx * dx + dz * dz)
	-- in a deep crouch the foot has less room to swing under the hip; out beside it there is more
	dy = math.min(dy, -lerp(0.62, math.sqrt(math.max(0.02, 0.38 - flat * flat)), low or 0))
	local most = math.sqrt(math.max(0.01, REACH * REACH - dy * dy))
	if flat > most then
		-- too far: up on the toes first, then the foot comes along
		local rise = math.min((flat - most) * 0.8, 0.34)
		dy += rise
		toe += (math.max(toe, 0) + math.deg(math.asin(rise / 0.5)) * (1 - math.clamp(toe, 0, 50) / 80) - toe) * weight
		most = math.sqrt(math.max(0.01, REACH * REACH - dy * dy))
		if flat > most then dx, dz = dx * most / flat, dz * most / flat end
	end
	local l = pel:VectorToObjectSpace(Vector3.new(dx + hip.X, dy + hip.Y, dz + hip.Z))
	-- a folded leg hardly goes sideways: the whole leg turns out of the hip, as much as it takes and no more, and the knee points the way the foot is
	local hy, leg = 0, pel
	if low and low > 0 then
		local X, Z = (l.X - LEG.HipX * sg) * sg, -l.Z -- outward, ahead of the hip joint
		local fold = math.clamp((X * X + l.Y * l.Y + Z * Z - LEG.Thigh ^ 2 - LEG.Shin ^ 2) / (2 * LEG.Thigh * LEG.Shin), -1, 1)
		local lim, rho = math.max(LEG.Thigh + LEG.Shin * fold, 0.35) * LC.Crouch.Knee, math.sqrt(X * X + Z * Z)
		if math.abs(X) > lim then
			local at, to = math.atan2(Z, X), math.acos(math.sign(X) * lim / rho)
			local a, b = wrapRad(to - at), wrapRad(-to - at)
			hy = -sg * low * math.clamp(if math.abs(a) < math.abs(b) then a else b, -0.7, 1.15)
		end
	end
	if out then -- (a knee swings round, it never snaps from in to out)
		hy = approach(out[side] or 0, hy, LC.Crouch.TurnRate, dt)
		out[side] = hy
		if math.abs(hy) < 1e-3 then hy = 0 end
	end
	if hy ~= 0 then
		leg = pel * CFrame.Angles(0, hy, 0)
		local t = CFrame.Angles(0, -hy, 0) * Vector3.new(l.X - LEG.HipX * sg, l.Y, l.Z)
		l = Vector3.new(t.X + LEG.HipX * sg, t.Y, t.Z)
	end
	local hx, hz, k, ax, az = KIN.legIK(sg, l.X, l.Y + LEG.HipY, l.Z, leg, toe)
	-- A bent leg that is carried out to the side turns its shin, and the foot with it: stepping sideways a standing
	-- sole would twist on its spot by up to 60 degrees, and a heel lifted on a turned foot would roll it onto its edge.
	-- So the ankle is worked out from the foot itself: level, its toes where it was set down (`turn` from the hips),
	-- the heel lifted about its own width.
	local ay = turn
	do
		local shin = leg * CFrame.Angles(math.rad(hx), 0, math.rad(hz)) * CFrame.Angles(math.rad(k), 0, 0)
		local pl = pel.LookVector
		local a = shin:Inverse() * CFrame.Angles(0, math.atan2(-pl.X, -pl.Z) + math.rad(turn), 0) * CFrame.Angles(-math.rad(toe), 0, 0)
		if low and low > 0.5 then -- a folded shin lies almost flat: what is too much twist is taken from the foot's turn as a whole, its sole stays level
			local rest = CFrame.Angles(math.rad(ax), 0, math.rad(az))
			local far = math.acos(math.clamp((rest.LookVector:Dot(a.LookVector) + rest.RightVector:Dot(a.RightVector) + rest.UpVector:Dot(a.UpVector) - 1) / 2, -1, 1))
			if far > math.rad(LC.Crouch.Ankle) then a = rest:Lerp(a, math.rad(LC.Crouch.Ankle) / far) end
		end
		local back, rightV, upV = -a.LookVector, a.RightVector, a.UpVector -- Rx * Ry * Rz read back
		if low and low > 0.5 then
			ax, ay, az = math.deg(math.atan2(-back.Y, back.Z)), math.deg(math.asin(math.clamp(back.X, -1, 1))), math.deg(math.atan2(-upV.X, rightV.X))
		elseif math.abs(back.X) < 0.98 then
			local sx, sy, sz = math.deg(math.atan2(-back.Y, back.Z)), math.deg(math.asin(back.X)), math.deg(math.atan2(-upV.X, rightV.X))
			-- no ankle twists further than this: in a hard turn the foot comes round with the leg instead of snapping after it
			local past = math.max(0, math.abs(sy) - ANKLE)
			local give = math.min(1, past / 45)
			ax, az = sx + (ax - sx) * give, sz + (az - sz) * give
			ay = sy - math.sign(sy) * past * 0.7
		end
	end
	local hipY = 0
	if hy ~= 0 then -- turn, then swing, read back as the joint's own Rx * Ry * Rz
		local a = CFrame.Angles(0, hy, 0) * CFrame.Angles(math.rad(hx), 0, math.rad(hz))
		local bk, rt, up_ = -a.LookVector, a.RightVector, a.UpVector
		hx, hipY, hz = math.deg(math.atan2(-bk.Y, bk.Z)), math.deg(math.asin(math.clamp(bk.X, -1, 1))), math.deg(math.atan2(-up_.X, rt.X))
	end
	local v = 1 - w
	for i = 1, 3 do
		local key = side .. (i == 1 and "H" or i == 2 and "K" or "A")
		local p = pose[key]
		if not p then p = { 0, 0, 0 } pose[key] = p end
		p[1] = p[1] * v + (i == 1 and hx or i == 2 and k or ax) * w
		p[2] = p[2] * v + (i == 3 and ay or i == 1 and hipY or 0) * w
		p[3] = p[3] * v + (i == 1 and hz or i == 3 and az or 0) * w
	end
end

-- leans a joint forward or back after the turn it already has
local function pitch(pose, key, deg)
	local v = pose[key]
	if not v or math.abs(deg) < 0.05 then return end
	local a = CFrame.Angles(math.rad(v[1]), math.rad(v[2]), math.rad(v[3])) * CFrame.Angles(math.rad(deg), 0, 0)
	local bk, rt, up = -a.LookVector, a.RightVector, a.UpVector
	v[1], v[2], v[3] = math.deg(math.atan2(-bk.Y, bk.Z)), math.deg(math.asin(math.clamp(bk.X, -1, 1))), math.deg(math.atan2(-up.X, rt.X))
end

-- Follow-through. A stop, a turn or a landing changes what a joint should do within one frame, and a joint that simply obeys
-- looks like a switch. Each joint may gain or lose only so much speed per frame; what is too much goes into an offset that a
-- spring takes back, a looser one the further out the joint is: the chest answers first, then the arm, the forearm, the hand
-- and the head, and they swing a little past and settle. Even motion passes through untouched, so nothing lags behind a stride.
local function carryOn(st, pose, dt, keys, share, lively)
	local FL = LC.Follow
	local h = math.clamp(dt, 1 / 240, 1 / 20)
	for _, key in ipairs(keys) do
		local v, c, m = pose[key], FL[key], st.yield[key]
		if not v then v = { 0, 0, 0 } pose[key] = v end
		if not m then m = { v[1], v[2], v[3], 0, 0, 0, 0, 0, 0, 0, 0, 0 } st.yield[key] = m end -- last angle, its speed, offset, the offset's speed
		local most = c[1] * (1 + FL.Lively * lively) * h
		local wait = c[3] -- a joint further from the hips goes on as it was for a moment after a change, then is taken along
		if wait and st.turned then most *= 0.06 + 0.94 * math.clamp((st.turned - wait * st.trail) / 0.034, 0, 1) end
		for i = 1, 3 do
			local x = v[i]
			local speed = (x - m[i]) / h
			local gain = speed - m[i + 3]
			m[i], m[i + 3] = x, speed
			if share > 0 then m[i + 9] -= (gain - math.clamp(gain, -most, most)) * share end
			-- solved in two halves so it is as steady at 30 frames as at 144
			for _ = 1, 2 do
				m[i + 9] -= (c[2] * c[2] * m[i + 6] + 2 * FL.Damp * c[2] * m[i + 9]) * h / 2
				m[i + 6] += m[i + 9] * h / 2
			end
			if share <= 0 then
				m[i + 6] *= math.exp(-30 * h)
				m[i + 9] *= math.exp(-30 * h)
			end
			m[i + 6] = math.clamp(m[i + 6], -FL.Most, FL.Most)
			v[i] = x + m[i + 6]
		end
	end
end
local ZERO3 = { 0, 0, 0 }
local HIPS, UPPER_BODY = { "R" }, { "W", "RS", "LS", "RE", "LE", "RW", "LW", "N" }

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
local weightsOut = { stow = 0, long = false, dashing = false, move = 0, travel = 0, run = 0, air = 0, full = 0, carry = 0, phase = 0, land = 0 }

-- The body now lives in another space (it came aboard a ship, or left one): what it remembers of places is forgotten, its stride goes on.
function L.moved(st)
	FOOT.free(st.fw)
	st.fw.primed = false
	st.takeY = nil
end

-- st: state from L.new; root: HumanoidRootPart; grounded: bool.
-- opts: "none" | "one" | "two" (how busy the arms are; the old signature), or
--   { armed = "none"|"one"|"two", carry = L.Carry key or nil, hold = the weapon's Carry class or nil, build = "STR"|"DEX"|"MAG", load = 0..1 (heavy armour), frozen = bool,
--     parkour = a Parkour state name, or swing / hang / perch / reel, or nil;
--     lean = radians, for swing;
--     baseR = the LowerTorso angles, baseYaw = the turn (degrees), sink = the drop (studs) the
--       combat layer adds under this pose: the feet are solved for the sum;
--     feet = { R = { x, z }, L = { x, z } } where the stance's ankles stand;
--     quiet = 0..1, how far a clip owns the hips and legs; upper = share of this pose the torso keeps;
--     ground = fn(x, z, y) -> how much higher than y (its root) the body would stand there, normal; nil: flat floor (near characters only);
--     onFoot = fn(side, x, z, y, "step" | "push" | "land" | "skid" | "slide", strength 0..1), world studs, y as a root height;
--     deck = a DeckLegs State, on a moving ship: balance, stagger, brace, slide; wade = WaterEdge.wade(depth), standing in water;
--     skirt = bool (a long stiff skirt: see L.skirt);
--     guard = bool (ready stance: a light bounce, no gestures), scale = leg length over a stock body's }
-- Returns pose { key = { x, y, z } }, rootDrop (studs), weights
--   { move, travel (the same, kept through a jump), run, air, full (a dash pose owns the whole body), phase, land,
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
	local pkNow = full_.parkour
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local localV = root.CFrame:VectorToObjectSpace(flat)
	local speed = flat.Magnitude

	local fps = CFG.FPS
	st.pace = st.speed
	st.speed = approach(st.speed, speed, 18, dt)
	local dashing = st.dashT > 0
	local dirRate = dashing and 35 or LC.TurnRate or 14
	if speed > 1 then
		st.fwdS = approach(st.fwdS, -localV.Z / speed, dirRate, dt)
		st.sideS = approach(st.sideS, localV.X / speed, dirRate, dt)
	end
	st.vy = vel.Y
	-- (the burst of a dash is not a run: it leaves no long stride behind when it ends)
	if dashing and st.dashKind then st.speed = math.min(st.speed, LC.Gaits.run.speed) end
	local scale = full_.scale or 1
	local quiet = full_.quiet or 0
	local onFoot = full_.onFoot

	-- the body in the world, for the feet and the springs ---------------------
	local fw, fr = st.fw, st.frame
	local cf = root.CFrame
	local right, look, at = cf.RightVector, cf.LookVector, cf.Position
	fr.x, fr.y, fr.z, fr.scale = at.X, at.Y, at.Z, scale
	fr.yaw = math.atan2(-look.X, -look.Z)
	fr.rx, fr.rz, fr.bx, fr.bz = right.X, right.Z, -look.X, -look.Z
	fr.vx, fr.vz, fr.speed = vel.X, vel.Z, speed
	fr.grounded, fr.dashing = grounded, dashing or full_.parkour ~= nil
	fr.aim = math.max(quiet, full_.guard and 1 or 0)
	fr.ground, fr.onFoot = full_.ground, onFoot
	local deck = full_.deck -- a moving deck underfoot (DeckLegs): balance, brace, slide
	fr.tilts = deck ~= nil
	local wade = full_.wade -- water over the ground (WaterEdge.wade): { deep, lift }
	if wade and wade.deep <= 0 and wade.lift <= 0 then wade = nil end
	FOOT.weight(fw, dt, fr)
	local WT = LC.Weight

	-- air ------------------------------------------------------------------
	local wasAir = st.air > 0.5
	if not grounded and st.airT == 0 then
		-- the leg that is swinging through leads the leap, the standing one pushes off
		st.lead = (st.phase / TAU - 0.25) % 1 >= 0.5 and 1 or -1
		st.leap = smooth((speed - 3) / (LC.Jump.run - 3))
		st.takeY = at.Y
	end
	st.airT = grounded and 0 or st.airT + dt
	st.air = approach(st.air, grounded and 0 or 1, grounded and 45 or 17, dt)
	if grounded and wasAir and not st.down then
		-- meeting the ground: the knees take it, and on the run the leading foot steps right on
		local fall = -st.lastVy
		local moving = smooth((speed - 3) / 9)
		if fall > 6 and not pkNow then
			FOOT.touch(fw, fall * lerp(1, LC.Load.land, full_.load or 0), moving)
			if fall >= LC.LandHard then
				st.landHard = 1
				st.landPow = lerp(0.4, 1, math.clamp((fall - LC.LandHard) / (LC.LandWorst - LC.LandHard), 0, 1)) * (1 - 0.6 * moving)
			end
			if onFoot then onFoot(st.lead, at.X, at.Z, at.Y, "land", math.clamp(fall / LC.LandWorst, 0.1, 1)) end
		end
		st.phase = TAU * (st.lead > 0 and 0.27 or 0.77)
		FOOT.free(fw)
	end
	-- a new push, a stop, a turn, a take-off or a landing: from here the upper joints follow one after another (carryOn)
	local ax, az = (vel.X - (st.velX or vel.X)) / math.max(dt, 1e-3), (vel.Z - (st.velZ or vel.Z)) / math.max(dt, 1e-3)
	st.velX, st.velZ = vel.X, vel.Z
	local change = math.sqrt((ax - (st.accX or 0)) ^ 2 + (az - (st.accZ or 0)) ^ 2)
	local keep = math.exp(-20 * dt)
	st.accX, st.accZ = ax + ((st.accX or 0) - ax) * keep, az + ((st.accZ or 0) - az) * keep
	st.turned = math.min((st.turned or 1) + dt, 1)
	if st.turned > 0.2 and (change > LC.Follow.Push or st.down ~= grounded) then
		st.turned = 0
		st.trail = if grounded and not st.down and st.speed > 3 then -2 else 1 -- (no wait: into a run the arms are in the stride already)
		st.waking = grounded and st.speed < 3 -- off from a stand: the first swing of the arms is the follow-through
	end
	st.airArm = approach(st.airArm or 0, grounded and 0 or 1, grounded and 13 or 17, dt) -- the arms float down after the body
	st.down = grounded
	if not grounded then st.lastVy = vel.Y end
	st.landHard = math.max(0, st.landHard - dt * fps / LC.LandHardFrames)
	st.dashT = math.max(0, st.dashT - dt)
	-- braking hard scrapes the soles over the ground
	st.skid = math.max(0, st.skid - dt)
	if grounded and not dashing and st.skid <= 0 and st.pace > LC.Skid.speed and (st.pace - st.speed) / math.max(dt, 1e-3) > LC.Skid.brake then
		st.skid = 0.4
		if onFoot then onFoot(st.lead, at.X, at.Z, at.Y, "skid", math.clamp(st.pace / 30, 0.3, 1)) end
	end
	-- a long sprint is heard in the chest afterwards
	st.exert = math.clamp(st.exert + (speed > LC.Gaits.run.speed + 2 and dt / LC.Breath.after or -dt / LC.Breath.calm), 0, 1)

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
	-- heavy armour: the body stays more upright, drops deeper into every step and moves its arms less
	local LD, load = LC.Load, full_.load or 0
	cadMul, bobMul, leanMul, armMul = cadMul * lerp(1, LD.cadence, load), bobMul * lerp(1, LD.bob, load), leanMul * lerp(1, LD.lean, load), armMul * lerp(1, LD.arm, load)
	local going = math.clamp((st.speed - 0.6) / 3.4, 0, 1) * (1 - 0.9 * dw)
	local move = going * (1 - st.air)
	local run = math.clamp((st.speed - LC.Gaits.jog.speed) / (LC.Gaits.run.speed - LC.Gaits.jog.speed), 0, 1)
	local f, s = st.fwdS, st.sideS
	local fa, sa = math.abs(f), math.abs(s)
	local back = math.clamp(-f, 0, 1) -- 1 = straight backwards
	local BP, SF = LC.Backpedal, LC.Strafe
	-- a quicker cadence means a shorter stride at the same speed, and the other way round;
	-- small steps when creeping, sideways and backwards
	local short = lerp(1, SF.stride, sa * sa) * lerp(1, BP.stride, back) * lerp(0.5, 1, smooth(st.speed / LC.Gaits.walk.speed))
	if deck then short *= deck.short end
	if wade then
		-- in the shallows the feet come clear of the water; deeper they push through it in shorter steps
		short *= 1 - 0.24 * wade.deep
		g.lift += 0.62 * wade.lift * math.clamp(st.speed / 4, 0, 1)
	end
	-- crouched (opts.low 0..1): the hips stay down, so the steps are low and level and the feet go round the knees, not under them
	local low, CR = math.clamp(full_.low or 0, 0, 1), LC.Crouch
	if low > 0 then
		short *= lerp(1, lerp(CR.stride, CR.side, sa * sa), low)
		g.lift, g.toe, g.strike = lerp(g.lift, CR.lift, low), g.toe * lerp(1, CR.toe, low), g.strike * (1 - low)
		g.sink, g.bob, g.roll, g.sway = g.sink * (1 - low), g.bob * lerp(1, CR.bob, low), g.roll * lerp(1, CR.roll, low), g.sway * lerp(1, CR.sway, low)
	end
	local len = g.stride / cadMul * short
	local contact = math.min(len * g.duty, LC.MaxContact * lerp(1, 0.62, sa * sa))
	local duty = contact / len
	local alongX, alongZ = s, -f
	do local m = math.sqrt(s * s + f * f) local k = math.max(m, 0.5) alongX, alongZ = s / k, -f / k end -- (a reversal passes through small steps, never a jump)
	local gt = st.gait
	gt.duty, gt.contact, gt.front, gt.alongX, gt.alongZ = duty, contact, contact * LC.FootFront, alongX, alongZ
	gt.swing = (1 - duty) * len * scale / math.max(speed, 3)
	if grounded and fw.live and not fw.gait and speed > LC.Feet.GoSpeed and speed > fw.speed0 then
		st.phase = FOOT.startPhase(fw, fr, gt) -- off from the feet as they stand
	elseif grounded then
		-- (a foot in the air comes down even while the body hardly moves: a reversal is quick small steps)
		local pace = fw.gait and math.max(speed, LC.Feet.Least) or speed
		st.phase = (st.phase + dt * pace / scale / len * TAU * (1 - dw)) % TAU
	end
	local p = st.phase
	-- the right foot lands at phase 90 degrees, so its leg is furthest forward at sin = 1
	local uR = (p / TAU - 0.25) % 1
	local uL = (uR + 0.5) % 1
	local sR = math.sin(p)
	local mid = math.cos((uR - duty / 2) * TAU) -- 1 while the right leg carries, -1 while the left does
	local twice = math.cos((uR - duty / 2) * 2 * TAU) -- 1 over each standing leg

	local pose = {}
	local w = move

	-- hips and torso ---------------------------------------------------------
	local swayX, swayZ = g.sway * lerp(1, LD.sway, load) * mid * w * (1 - 0.6 * sa), 0
	local sink = (g.sink - g.bob * bobMul * twice) * w
	local twist = g.twist * w
	add(pose, "R", 0, sR * twist * f, 0, 1) -- the pelvis turns with the forward leg
	add(pose, "W", 0, -sR * twist * 1.9 * f, 0, 1) -- the shoulders counter-turn
	-- the hip of the swinging leg drops, the shoulders stay level
	add(pose, "R", 0, 0, g.roll * mid * w, 1)
	add(pose, "W", 0, 0, -g.roll * 1.35 * mid * w, 1)
	-- the hips open toward the way you travel, the chest stays on target
	local open = lerp(SF.open, CR.open, low) * s * (1 - 0.25 * fa) * w * (f > -0.25 and -1 or 1)
	if low > 0 then open -= ((full_.baseYaw or 0) + (full_.baseR and full_.baseR[2] or 0)) * low * w end -- (a guard that stands side-on brings its hips round for the crouch walk; the chest stays)
	st.open = approach(st.open or 0, open, 12, dt)
	add(pose, "R", 0, st.open, 0, 1)
	add(pose, "W", 0, -st.open * 0.8, 0, 1)
	local lean = (g.lean * leanMul * math.max(0, f) + BP.lean * back) * w
	-- the push of the legs: the body leans into every change of speed and swings back past it, the hips arrive last
	local free = (1 - quiet) * (1 - dw)
	local pushF = soft(-(fw.leanX * fr.bx + fw.leanZ * fr.bz), WT.LeanMost) * free
	local pushR = soft(fw.leanX * fr.rx + fw.leanZ * fr.rz, WT.LeanSide) * free
	-- a hard push is made from low hips
	sink += WT.Brace * smooth((math.sqrt(pushF * pushF + pushR * pushR) - 4) / 14) * (1 - st.air)
	local lagHip, lagChest = math.deg(wrapRad(fw.hip - fr.yaw)) * free, math.deg(wrapRad(fw.chest - fw.hip)) * free
	add(pose, "R", 0, lagHip, 0, 1)
	add(pose, "W", 0, lagChest, 0, 1)
	local across = math.cos(math.rad(lagHip))
	add(pose, "R", -lean * 0.6 - pushF * 0.6, 0, -pushR * 0.75 * across - s * 4 * w, 1)
	add(pose, "W", -lean * 0.4 - pushF * 0.4 + 2 * twice * run * w, 0, -pushR * 0.2 * across - s * 2 * w, 1)
	local most = WT.ShiftMost
	swayX += math.clamp((fw.shiftX * fr.rx + fw.shiftZ * fr.rz) / scale, -most, most) * free
	swayZ += math.clamp((fw.shiftX * fr.bx + fw.shiftZ * fr.bz) / scale, -most, most) * free

	if deck then
		-- hips first, chest after them; the neck keeps the eyes on the horizon
		local on = (1 - st.air) * (1 - dw)
		add(pose, "R", deck.tiltF * 0.45, 0, -deck.tiltR * 0.45, on)
		add(pose, "W", deck.tiltF * 0.55, 0, -deck.tiltR * 0.55, on)
		add(pose, "N", -deck.headF, 0, deck.headR, on) -- the head comes level last
		swayX += deck.hipX / scale * on
		swayZ += deck.hipZ / scale * on
		sink += deck.sink * on
	end

	-- arms: opposite arm and leg, a beat behind them; elbows fold as the pace rises -------
	local sw = carry and carry.swing or NONE
	local rArm = (armed == "none" and 1 or (carry and sw[1] or 0.25))
	local lArm = (armed == "two" and 0.2 or (carry and sw[2] or 1))
	local aR, eR = math.sin(p - LC.ArmLag), math.sin(p - LC.ArmLag * 2)
	local wa = going * (1 - st.airArm) -- (falling out of a jump they come back to the swing in their own time)
	local armAmp = g.arm * wa * armMul * lerp(1, BP.arm, back) * lerp(1, 0.55, sa)
	local elbow = g.elbow * wa * lerp(1, 0.75, sa)
	-- (the arm swings further back than forward at the elbow's height: the hand travels a curve)
	add(pose, "RS", -armAmp * aR - LC.ArmBack * run * wa, 0, (6 - 5 * math.max(0, -aR) * run) * wa, rArm)
	add(pose, "LS", armAmp * aR - LC.ArmBack * run * wa, 0, -(6 - 5 * math.max(0, aR) * run) * wa, lArm)
	add(pose, "RE", elbow - 8 * eR * wa, 0, 0, rArm)
	add(pose, "LE", elbow + 8 * eR * wa, 0, 0, lArm)
	if deck then
		-- out to both sides for balance, the one over the high side higher; a catching step flings the other one up
		local out, hi, fl = deck.arms, deck.high, deck.fling
		-- the arm on the high side goes up with a bent elbow, the other hangs low and long; on the steepest deck it is the other way round: down for the planks
		local downR, downL = deck.downR, deck.downL
		add(pose, "RS", (10 + 16 * hi) * out * (1 - downR) - 8 * deck.crouch + 12 * downR, 0, (38 * out + 44 * hi * out) * (1 - downR) + 44 * downR + 30 * downL - 42 * math.min(0, fl) + 14 * math.max(0, fl), rArm)
		add(pose, "LS", (10 - 16 * hi) * out * (1 - downL) - 8 * deck.crouch + 12 * downL, 0, -((38 * out - 44 * hi * out) * (1 - downL) + 44 * downL + 30 * downR + 42 * math.max(0, fl) - 14 * math.min(0, fl)), lArm)
		add(pose, "RE", (30 + 24 * hi) * out * (1 - downR) + 30 * deck.crouch, 0, 0, rArm)
		add(pose, "LE", (30 - 24 * hi) * out * (1 - downL) + 30 * deck.crouch, 0, 0, lArm)
	end
	if wade then
		-- the body leans into the water and turns from the hips; the arms are kept out of it, bent, and row along
		local on = wade.deep * (1 - st.air) * (1 - dw)
		local row = 14 * aR * w
		add(pose, "R", -7 * on * w, 0, 0, 1)
		add(pose, "W", -5 * on * w, 8 * aR * on * w, 0, 1)
		add(pose, "RS", 24 * on + (armAmp * aR * 0.6 + row) * on, 0, 46 * on, rArm)
		add(pose, "LS", 24 * on - (armAmp * aR * 0.6 + row) * on, 0, -46 * on, lArm)
		add(pose, "RE", 22 * on, 0, 0, rArm)
		add(pose, "LE", 22 * on, 0, 0, lArm)
	end
	-- they are the last to hear of a start or a stop
	local tuck = pushF * pushF / WT.LeanMost
	add(pose, "RS", -pushF * 1.3, 0, tuck * 0.5, rArm)
	add(pose, "LS", -pushF * 1.3, 0, -tuck * 0.5, lArm)
	add(pose, "RE", tuck * 0.8, 0, 0, rArm)
	add(pose, "LE", tuck * 0.8, 0, 0, lArm)
	add(pose, "RW", 8 * eR * w, 0, 0, armed == "none" and 1 or 0)
	add(pose, "LW", -8 * eR * w, 0, 0, lArm)

	-- idle: the weight rests on one leg, then the other; breathing --------------------------
	local idle = (1 - move) * (1 - st.air) * (1 - dw) * (1 - (full_.quiet or 0)) -- an attack brings its own hips
	local calm = full_.guard and 0.25 or 1
	local tm = st.time + st.seed
	st.breathT = (st.breathT or 0) + dt * lerp(1.7, 4.6, st.exert)
	local breath = math.sin(st.breathT + st.seed) * lerp(1, 2.6, st.exert)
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
	-- a living body never stands quite still: its weight goes round over the feet, the arms hang in slow rings of their own, the eyes wander
	-- (rings, because something on a ring has no turning point where it stops)
	local RING = ID.ring
	add(pose, "W", RING.chest * math.cos(tm * 1.07), 0, RING.chest * math.sin(tm * 1.07), idle)
	add(pose, "N", RING.head * math.sin(tm * 0.83), 0, RING.head * math.cos(tm * 0.83), idle)
	add(pose, "RS", RING.arm * math.sin(tm * 0.91), 0, RING.arm * math.cos(tm * 0.91), idle * rArm)
	add(pose, "LS", RING.arm * math.cos(tm * 1.19), 0, RING.arm * math.sin(tm * 1.19), idle * lArm)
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
	if idle > 0.95 and not full_.guard and not (deck and deck.rough > 0.2) and fw.R.step < 0 and fw.L.step < 0 then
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

	-- air: off one leg on the run, off both from a stand -----------------------------
	local a = st.air
	local aa = st.airArm
	if a > 0.001 or aa > 0.001 then
		local c = math.clamp(st.vy / LC.Jump.speed, -1.8, 1.15)
		local q = airAt(c, st.leap)
		-- a long fall: the limbs row slowly for balance
		local row = smooth((st.airT - 0.75) / 0.5)
		local r1, r2 = 9 * math.sin(st.time * 6.1) * row, 12 * math.sin(st.time * 5.3 + 1) * row
		local ld, tr = st.lead > 0 and "R" or "L", st.lead > 0 and "L" or "R"
		add(pose, ld .. "H", q[1] + r1, 0, 3 * st.lead, a)
		add(pose, ld .. "K", q[2] - math.abs(r1), 0, 0, a)
		add(pose, ld .. "A", q[3], 0, 0, a)
		add(pose, tr .. "H", q[4] - r1, 0, -3 * st.lead, a)
		add(pose, tr .. "K", q[5] + math.abs(r2) * 0.5, 0, 0, a)
		add(pose, tr .. "A", q[6], 0, 0, a)
		add(pose, "W", q[7], 0, 0, a)
		add(pose, "R", -4 * st.leap, 7 * st.lead * st.leap * math.clamp(c + 0.6, 0, 1), 0, a)
		add(pose, "W", 0, -12 * st.lead * st.leap * math.clamp(c + 0.6, 0, 1), 0, a)
		local mineR, mineL = armed == "none" and 1 or 0.08, armed == "two" and 0 or 1
		-- the arm across from the leading leg goes forward with it
		local rA, lA = st.lead > 0 and 11 or 8, st.lead > 0 and 8 or 11
		add(pose, "RS", q[rA] + r2, 0, q[rA + 1] + r1, aa * mineR)
		add(pose, "RE", q[rA + 2], 0, 0, aa * mineR)
		add(pose, "LS", q[lA] - r2, 0, -q[lA + 1] + r1, aa * mineL)
		add(pose, "LE", q[lA + 2], 0, 0, aa * mineL)
	end

	-- landings: the knees give, the chest and the arms come after, then all of it rises again --
	local dip = math.max(soft(fw.dip, WT.DipDeep), -0.1) * free
	local lh = st.landHard > 0 and envelope(1 - st.landHard, 0.14, 0.6) * st.landPow or 0
	addPose(pose, LAND_HARD, lh)
	st.fold = approach(st.fold or 0, dip, 15, dt) -- the knees first, then the back
	add(pose, "R", -8 * dip - 8 * st.fold, 0, 0, 1)
	add(pose, "W", -12 * st.fold - 0.5 * math.clamp(fw.dipV, -8, 8), 0, 0, 1)
	add(pose, "RS", 14 * dip, 0, 26 * dip, armed == "none" and 1 or 0.25)
	add(pose, "LS", 14 * dip, 0, -26 * dip, armed == "two" and 0 or 1)
	add(pose, "RE", 26 * dip, 0, 0, armed == "none" and 1 or 0)
	add(pose, "LE", 26 * dip, 0, 0, armed == "two" and 0 or 1)

	-- dash ------------------------------------------------------------------------
	local hold = full_.hold
	-- (a long weapon is named by its class, or by opts.long when a shield hand carries a spear beside it)
	local bladeR, bladeL = hold ~= nil and hold ~= "bow" and (full_.long or L.LongHold[hold] and hold or true), hold == "shield" and "shield" or hold == "dual" or hold == "bow"
	local dashDrop, full = 0, 0
	local stowing = type(opts) == "table" and (opts.parkour == "climb" or opts.parkour == "scale") and type(bladeR) == "string" and L.Stow[bladeR] ~= nil
	st.stow = math.clamp((st.stow or 0) + (stowing and dt or -dt) / L.StowSeconds, 0, 1)
	weightsOut.long, weightsOut.dashing = false, st.dashT > 0
	weightsOut.stow, weightsOut.stowClass = st.stow, stowing and bladeR or st.stow > 0 and weightsOut.stowClass or nil
	local spots, spotK, spotMir -- where a dash that is not `full` puts the feet
	if st.dashT > 0 then
		local m, mir = dashMove(st.dashKind, st.dashF, st.dashS)
		if not m then
			dashDrop = DASH.lean(pose, dashU, f, s, dw, rArm, lArm)
		else
			local k = smooth(dashU * m.seconds / 0.08) * (1 - smooth((dashU - 0.8) / 0.2)) -- five frames in, whatever the weapon was doing
			local sinkTo = readMove(st.move, m, dashU, mir, bladeR, bladeL)
			if m.full then
				soften(st.moveArms, st.move, dt, dashU * m.seconds <= dt * 1.5)
				toward(pose, st.move, k)
				full = k
				weightsOut.long = type(bladeR) == "string" and m.long ~= nil and m.long[bladeR] ~= nil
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
				st.pkLastDrop, st.pkNew = st.pkDrop or 0, true
			end
		end
		st.pkT += dt
	end
	-- (eased at both ends: no limb starts or stops with a jerk)
	-- a slide on the ground is got up from: its own way back onto the feet runs into the stride
	local rising = not pk and st.pkState == "slide" and grounded
	if rising then
		if st.pkOut == 0 then st.phase = TAU * 0.3 FOOT.free(fw) end
		st.pkOut += dt
	else
		st.pkOut = 0
	end
	st.pkW = math.clamp((st.pkW or 0) + (pk and dt / 0.12 or -dt / (rising and 0.36 or 0.2)), 0, 1)
	if st.pkW <= 0 and not pk then st.pkState = nil end
	if st.pkState and st.pkW > 0 then
		local pw = smooth(rising and st.pkW * 1.5 or st.pkW) -- (the hand has to finish its push)
		st.pkLean = approach(st.pkLean or 0, math.deg(type(opts) == "table" and tonumber(opts.lean) or 0), 14, dt)
		local shownPose = st.pkShown
		local d
		local m, mir, u = parkourMove(st.pkState, st.pkT or 0, st.pkFrom)
		if m then
			if st.pkState == "slide" then
				-- the slower it gets the further it sinks back; then up off the hand
				if pk then st.pkSlow = approach(st.pkT <= dt * 1.5 and 0 or st.pkSlow, 0.14 * (1 - math.clamp((speed - 16) / 13, 0, 1)), 9, dt) end
				u += st.pkSlow
				if rising then u += (0.86 - u) * smooth(st.pkOut / 0.3) end
			end
			d = readMove(shownPose, m, u, mir, stowing and false or bladeR, bladeL) * scale
			soften(st.pkArms, shownPose, dt, st.pkT <= dt * 1.5)
			-- the body answers a long weapon's weight. Control is back at once; only the weight follows.
			local heavy = not stowing and type(bladeR) == "string" and m.long and m.long[bladeR] and L.Heavy[bladeR]
			weightsOut.long = heavy ~= nil and heavy ~= false
			if heavy then
				local t, rw = st.pkT or 0, shownPose.RW
				-- the weapon arrives after the hand that carries it
				local q = st.longW
				if not q then q = { rw[1], rw[2], rw[3] } st.longW = q end
				local k = 1 - math.exp(-heavy.follow * dt)
				q[1] += wrapDeg(rw[1] - q[1]) * k q[2] += (rw[2] - q[2]) * k q[3] += (rw[3] - q[3]) * k
				rw[1], rw[2], rw[3] = q[1], q[2], q[3]
				rw[1] += heavy.swing * math.exp(-t * 9) * math.sin(t * 22) -- a light shaft swings along for a moment
				local w = smooth(t / 0.12)
				shownPose.R[3] += heavy.hips * w -- the hips lean against it
				shownPose.W[3] -= heavy.hips * 0.6 * w
				shownPose.RS[1] -= heavy.pull * w -- and it pulls its shoulder back
				shownPose.LS[3] -= heavy.balance * w -- the free arm balances
				shownPose.LS[1] += heavy.balance * 0.4 * w
			else
				st.longW = nil
			end
			if st.pkState == "slide" then
				st.rasp = (st.rasp or 0) - dt
				if onFoot and pk == "slide" and st.rasp <= 0 then
					st.rasp = 0.07
					onFoot(1, at.X, at.Z, at.Y, "slide", 0.8)
				end
				-- the ground rattles through the body
				local rt, hard = st.pkT * 27, math.clamp(speed / 28, 0, 1) * (rising and 0 or 1)
				d += (0.03 * math.sin(rt) + 0.02 * math.sin(rt * 1.73)) * hard
				shownPose.W[1] += (1.4 * math.sin(rt + 0.8) + 0.9 * math.sin(rt * 1.61)) * hard
				shownPose.N[1] -= 1.1 * math.sin(rt + 1.4) * hard
				shownPose.R[3] += 3.5 * math.sin(st.pkT * 5.3) * hard -- and it balances on its hip
				shownPose.W[2] += 5 * math.sin(st.pkT * 5.3 - 0.5) * hard
				shownPose.RS[1] += 12 * math.sin(st.pkT * 5.3 + 0.7) * hard
				shownPose.RS[3] += (5 + 5 * math.sin(st.pkT * 5.3 - 0.6)) * hard
			end
		else
			for _, v in pairs(shownPose) do v[1], v[2], v[3] = 0, 0, 0 end
			d = PK[st.pkState](shownPose, st.pkT or 0, 0, 1, st.pkLean)
		end
		if (st.pkFade or 0) > 0 then
			st.pkFade = math.max(0, st.pkFade - dt / (st.pkState == "kick" and 0.13 or 0.09))
			if st.pkNew then
				-- (a blade held behind reads the same a whole turn on: the wrist takes the short way over)
				st.pkNew = false
				for _, key in ipairs({ "RW", "LW" }) do
					local v, p = st.pkLast[key], shownPose[key]
					if v and p then v[1] = p[1] + wrapDeg(v[1] - p[1]) end
				end
			end
			local k = smooth(st.pkFade)
			local kb = st.pkState == "kick" and smooth(st.pkFade * 2.9 - 1.9) or k -- the push off a wall is short: legs and body show all of it, the arms swing over
			for key, v in pairs(st.pkLast) do
				local p = shownPose[key]
				if p then
					local e = L.CarryJoints[key] and k or kb
					p[1] += (v[1] - p[1]) * e
					p[2] += (v[2] - p[2]) * e
					p[3] += (v[3] - p[3]) * e
				end
			end
			k = kb
			d += (st.pkLastDrop - d) * k
		end
		st.pkDrop = d
		toward(pose, shownPose, pw)
		dashDrop = dashDrop * (1 - pw) + d * pw
		full = math.max(full, pw)
	end

	-- (a dash, a vault or a clip that owns the body has its own timing)
	local mine = full < 0.02 and st.dashT <= 0 and not pk and (st.pkW or 0) <= 0 and (1 - quiet) or 0
	carryOn(st, pose, dt, HIPS, mine, run)
	local neckR, neckW = pose.R, pose.W -- what the neck answers to
	if low > 0 and full_.baseR then
		-- hips turned to the side must not carry the stance's forward lean with them, or the body tips over its shoulder: the waist leans instead
		local give = -full_.baseR[1] * (1 - math.max(0, math.cos(math.rad(st.open)))) * low * (1 - full)
		local cr, cw = neckR or { 0, 0, 0 }, neckW or { 0, 0, 0 }
		neckR, neckW = { cr[1], cr[2], cr[3] }, { cw[1], cw[2], cw[3] } -- (the chest keeps its lean, so the head has nothing to answer)
		pitch(pose, "R", give)
		pitch(pose, "W", -give)
	end
	sink += dip + 0.55 * lh
	if full_.skirt then sink *= L.Skirt.Sink end -- legs that may not bend cannot let the hips down
	-- hips over uneven ground: low enough for the lower foot, and a stair is climbed, not jumped
	local R_, L_ = fw.R, fw.L
	local want = fw.live and math.min(0, R_.down and R_.ground or 0, L_.down and L_.ground or 0) or 0
	st.low = approach(st.low, want, 12, dt)
	local drop = (sink * scale - st.low * scale - fw.stairs) * (1 - a) * (1 - full) + dashDrop
	-- feet on the ground: solved from where they stand -------------------------------
	if grounded and (a < 0.03 or full > 0.5) then fw.come = nil end
	local own = (1 - full) * (spots and 1 or 1 - (st.dashKind and dw or 0)) * (if grounded and fw.come then 1 else 1 - smooth(a * 1.3)) -- (landing, the feet go on from where the air left them)
	if rising then own = math.max(own, smooth((1 - full) * 2.2)) end -- the feet find the ground before the body is all the way up
	if spots then own = math.max(own, spotK) end
	if own > 0.01 then
		local r, br = pose.R, full_.baseR
		local up_ = full_.upper or 1
		local pel = CFrame.Angles(math.rad(r[1] * up_), math.rad(r[2] * up_), math.rad(r[3] * up_))
		local base = (full_.baseYaw or 0) + (br and br[2] or 0)
		if full_.baseYaw and full_.baseYaw ~= 0 then pel *= CFrame.Angles(0, math.rad(full_.baseYaw), 0) end
		if br then pel *= CFrame.Angles(math.rad(br[1]), math.rad(br[2]), math.rad(br[3])) end
		local py = -(drop + (full_.sink or 0)) / scale
		local feet = full_.feet or ID.feet
		local wide = fl and fl.stance * 0.02 or 0
		local open = math.rad(st.open + lagHip)
		local cy, sy = math.cos(open), math.sin(open)
		local tip = f >= 0 and lerp(0.35, 1, fa) or lerp(0.35, -0.5, fa)
		local split = st.landHard > 0.3 and st.landPow or 0 -- a hard landing catches itself with one foot ahead
		gt.phase = p
		for sg = 1, -1, -2 do
			local wish, home = sg > 0 and gt.R or gt.L, sg > 0 and feet.R or feet.L
			local u = sg > 0 and uR or uL
			local ahead, up, toe = stride(u, duty, contact, g, tip)
			-- a run comes in under the middle
			up *= 1 - 0.6 * math.clamp(dip, 0, 1) -- (low hips leave the swinging foot less room)
			local half = lerp(0.48, 0.4, run) * sg
			if deck then half += deck.wide * 0.7 * sg end
			if low > 0 then half += low * (CR.wide + CR.round * math.sin(math.pi * math.clamp((u - duty) / (1 - duty), 0, 1))) * sg end
			wish.x, wish.z, wish.up, wish.toe, wish.u, wish.ahead = half * cy + alongX * ahead, -half * sy + alongZ * ahead, up, toe, u, ahead
			wish.homeX, wish.homeZ = home[1] + wide * sg, home[2] + (sg > 0 and -0.5 or 0.42) * split
			wish.homeUp = sg > 0 and stepR or stepL
			if deck then
				-- the foot on the side of the fall goes furthest; sliding, one leads down the deck and one trails
				local lead = (math.abs(deck.splitX) > 0.2 and (deck.splitX > 0 and 1 or -1) or 1) * sg
				wish.homeX += deck.wide * sg + deck.stepX * (deck.stepX * sg > 0 and 1 or 0.55) + deck.splitX * lead
				wish.homeZ += deck.stepZ + deck.splitZ * lead + (if sg > 0 then deck.downR else deck.downL) * deck.kneel -- (on the steepest deck the foot above is drawn back, room for the knee)
				wish.x += deck.stepX * 0.6
				wish.z += deck.stepZ * 0.4
			end
		end
		if grounded then
			fr.point, fr.face = fr.yaw + open + math.rad(base), fr.yaw + math.rad(base)
			-- under a clip that owns the legs, or a dash, the feet have no spot of their own
			if quiet > 0.6 and not fw.gait or spots or pkNow then FOOT.free(fw) end
			FOOT.feet(fw, dt, fr, gt)
		end
		for sg = 1, -1, -2 do
			local side, ft = sg > 0 and "R" or "L", sg > 0 and R_ or L_
			local wx, wz = (ft.x - fr.x) / scale, (ft.z - fr.z) / scale
			local toe, rise = ft.toe, ft.up + ft.ground
			if not fw.gait then
				-- a leg never crosses the other under a turning body
				local px, pz = wx * fr.rx + wz * fr.rz, wx * fr.bx + wz * fr.bz
				local over = LC.Feet.Apart - (px * cy - pz * sy) * sg
				if over > 0 then
					px, pz = over * sg * cy, -over * sg * sy
					wx, wz = wx + px * fr.rx + pz * fr.bx, wz + px * fr.rz + pz * fr.bz
				end
			end
			local turn = wrapRad(ft.yaw - fr.yaw)
			if not grounded then
				-- pushing off: the toes are the last to leave
				rise -= math.max(0, fr.y - (st.takeY or fr.y)) / scale
				toe = math.max(toe, 50 * smooth(a * 1.6))
			end
			local da, du = rolled(toe)
			local x = wx * fr.rx + wz * fr.rz - math.sin(turn) * da
			local z = wx * fr.bx + wz * fr.bz - math.cos(turn) * da
			rise += du
			local tilt = toe - ft.pitch * (1 - math.clamp(ft.up * 2, 0, 1))
			if spots then
				seek(spots, dashU)
				local spot = sg * spotMir > 0 and spots.footR or spots.footL
				x, z = lerp(x, chan(spot[1]) * spotMir, spotK), lerp(z, chan(spot[2]), spotK)
				rise, tilt = lerp(rise, chan(spot[3]), spotK), lerp(tilt, chan(spot[4]), spotK)
			end
			local away = math.clamp(wrapDeg(math.deg(turn) - r[2] * up_ - base), -LC.Feet.Turn, LC.Feet.Turn)
			plant(pose, side, x, z, rise, tilt, pel, swayX, py, swayZ, own, spots and 0 or away, spots and 1 or ft.load, if deck then math.max(low, deck.reach) else low, st.kneeOut, dt) -- (on a deck too steep to stand the legs fold as in a crouch)
			if deck then pose[side .. "A"][3] += math.deg(math.atan(deck.sideR)) * own * (1 - math.clamp(ft.up * 2, 0, 1)) end -- the sole lies on the slanting plank
		end
	end
	if rising and full > 0.01 then
		-- halfway between the slide and a stand a leg can point through the floor: the hips come up that much sooner
		local r = pose.R
		local pel = CFrame.new(0, -drop / scale, 0) * CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3]))
		local deep = 0
		for sg = 1, -1, -2 do
			local side = sg > 0 and "R" or "L"
			local h, k, an = pose[side .. "H"], pose[side .. "K"], pose[side .. "A"]
			local knee = pel * CFrame.new(LEG.HipX * sg, 0, 0) * CFrame.Angles(math.rad(h[1]), math.rad(h[2]), math.rad(h[3])) * CFrame.new(0, -LEG.Thigh, 0)
			local shin = knee * CFrame.Angles(math.rad(k and k[1] or 0), 0, 0) * CFrame.new(0, -LEG.Shin, 0)
			local ankle = shin * CFrame.Angles(math.rad(an and an[1] or 0), 0, 0)
			deep = math.max(deep, -STAND - 0.2 - (shin * CFrame.new(0, -0.12, 0.5)).Y, -STAND - 0.2 - (shin * CFrame.new(0, -0.12, -0.5)).Y,
				-STAND - 0.25 - (ankle * CFrame.new(0, -0.25, -0.5)).Y, -STAND - 0.25 - (ankle * CFrame.new(0, -0.25, 0.5)).Y)
		end
		drop -= deep * scale
	end
	if not grounded then
		-- where the feet are seen, for the stride they will land in
		local come = fw.come or { [1] = { 0, 0, 0, 0 }, [-1] = { 0, 0, 0, 0 } }
		fw.come = come
		local r, br = pose.R, full_.baseR
		local pel = CFrame.new(swayX, -(drop + (full_.sink or 0)) / scale, swayZ) * CFrame.Angles(math.rad(r[1]), math.rad(r[2] + (full_.baseYaw or 0)), math.rad(r[3]))
		if br then pel *= CFrame.Angles(math.rad(br[1]), math.rad(br[2]), math.rad(br[3])) end
		for sg = 1, -1, -2 do
			local side = sg > 0 and "R" or "L"
			local h, k, an = pose[side .. "H"] or ZERO3, pose[side .. "K"] or ZERO3, pose[side .. "A"] or ZERO3
			local ankle = pel * CFrame.new(LEG.HipX * sg, 0, 0) * CFrame.Angles(math.rad(h[1]), math.rad(h[2]), math.rad(h[3])) * CFrame.new(0, -LEG.Thigh, 0)
				* CFrame.Angles(math.rad(k[1]), 0, 0) * CFrame.new(0, -LEG.Shin, 0)
			local foot = ankle * CFrame.Angles(math.rad(an[1]), math.rad(an[2]), math.rad(an[3]))
			local q, p_ = come[sg], ankle.Position
			local toe = math.clamp(-math.deg(math.asin(math.clamp(foot.LookVector.Y, -1, 1))), -40, 60)
			local da, du = rolled(toe)
			q[1], q[2], q[3], q[4] = p_.X, p_.Z + da, p_.Y + STAND - du, toe
		end
	end
	-- head stabilisation: the neck takes back a share of what the body below it does
	local r, wst = neckR or pose.R, neckW or pose.W
	-- angles are wrapped first: a whole turn (roll, flip) ends at 360, which is no lean at all,
	-- and the share fades with `full` instead of switching, so the head never snaps as a move ends
	local hs = LC.HeadStable * (1 - full)
	local rx, ry, rz = wrapDeg(r[1]) * (1 - full), wrapDeg(r[2]), wrapDeg(r[3])
	add(pose, "N", -(rx + wst[1]) * hs, math.clamp(-(ry + wst[2]) * (hs + 0.1), -70, 70) + headLook, -(rz + wst[3]) * hs * 0.85, 1)

	-- momentum runs up the body: the chest swings after the hips, the arms after the chest, the head last, and each
	-- swings a little past before it rests (after a start, a stop, a turn and a landing; nothing of it while the pace holds)
	do
		local LT, lt = LC.Late, st.late
		local nowF, nowR = pushF + LT.Land * dip, pushR
		if not lt then lt = { nowF, nowF, nowF, 0, 0, 0, nowR, nowR, nowR, 0, 0, 0 } st.late = lt end
		for _ = 1, 2 do
			local h = math.clamp(dt, 1 / 240, 1 / 20) / 2
			for o = 0, 6, 6 do
				local to = o == 0 and nowF or nowR
				for i = 1, 3 do
					local rate = LT.Rate[i]
					lt[o + i + 3] += (rate * rate * (to - lt[o + i]) - 2 * LT.Damp * rate * lt[o + i + 3]) * h
					lt[o + i] += lt[o + i + 3] * h
					to = lt[o + i]
				end
			end
		end
		st.awake = approach(st.awake or 1, st.waking and st.turned < 0.3 and 0 or 1, 14, dt)
		local hand = (armed == "none" and 1 or LT.Armed) * mine * st.awake
		add(pose, "W", -(lt[1] - nowF) * LT.Chest, 0, -(lt[7] - nowR) * LT.Chest, mine)
		local swing, fore, out = -(lt[2] - nowF) * LT.Arm, (lt[2] - lt[3]) * LT.Fore, -(lt[8] - nowR) * LT.Arm * 0.5
		for sg = 1, -1, -2 do
			local side = sg > 0 and "R" or "L"
			add(pose, side .. "S", swing, 0, out, hand)
			add(pose, side .. "E", math.max(fore, 0), 0, 0, hand)
		end
		add(pose, "N", -(lt[3] - lt[1]) * LT.Head, 0, -(lt[9] - lt[7]) * LT.Head, mine)
	end
	carryOn(st, pose, dt, UPPER_BODY, mine, run)

	weightsOut.move = math.max(move, dw)
	st.travel = approach(st.travel or 0, math.max(going, st.air), 32, dt) -- (the arm with the weapon gathers speed too)
	weightsOut.travel = st.travel -- also off the ground: a carried weapon stays carried
	weightsOut.run = run
	weightsOut.air = st.air
	weightsOut.full = full
	if weightsOut.long or st.stow > 0 then st.longOut = 0.25 else st.longOut = math.max(0, (st.longOut or 0) - dt) end
	weightsOut.long = st.longOut > 0 and not stowing -- on the way out of the move as well
	weightsOut.phase = p
	weightsOut.swayX, weightsOut.swayZ = swayX * scale * (1 - a) * (1 - full), swayZ * scale * (1 - a) * (1 - full)
	weightsOut.legs = own
	weightsOut.land = math.max(dip, lh)
	return pose, drop, weightsOut
end

-- Long skirts: a character with the attribute LongSkirt takes shorter steps, so no leg comes through the cloth, and
-- the skirt turns a little with the stride. Call it after the joints are posed. Degrees; the limits fit the skirts of
-- roblox/models/items/npc_gear.py and are checked by roblox/tools/check_skirts.py.
L.Skirt = { Hip = { 4.5, 2, 1.5 }, Knee = 2, Ankle = 8, Twist = 2, Ease = 10, Sink = 0.3 }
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

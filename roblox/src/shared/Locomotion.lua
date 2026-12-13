-- Elysium: Ringbearers — procedural movement animation (shared)
-- Put this ModuleScript in ReplicatedStorage, named "Locomotion".
--
-- Replaces Roblox's stock walk/run/idle. Every frame it reads a character's
-- velocity and builds a pose for the legs, hips, torso, head and free arms:
--   idle    slow breathing, weight on the back foot
--   walk    heel-to-toe stride, counter-swinging arms, hip sway
--   run     longer stride, forward lean, high knees, pumping arms (sprint)
--   strafe  side steps when moving sideways (shift-lock fights)
--   air     tucked jump, open fall; a squash when landing hard
--   dash    a burst pose leaning into the dash direction
-- The stride is driven by distance travelled, so feet never skate.
-- Angles use the WeaponAnims convention (degrees, parent space).

local L = {}

local function lerp(a, b, t) return a + (b - a) * t end
local function approach(cur, target, rate, dt) return cur + (target - cur) * (1 - math.exp(-rate * dt)) end
local TAU = math.pi * 2

function L.new()
	return {
		phase = 0, speed = 0, prevSpeed = 0, accel = 0, air = 0, land = 0,
		dashT = 0, dashDur = 0.3, time = 0, sideS = 0, fwdS = 1, vy = 0,
	}
end

-- Starts the dash pose; it leans into whatever direction the body is moving.
function L.dash(st, duration)
	st.dashT = duration or 0.3
	st.dashDur = st.dashT
	st.time = st.time or 0
end

-- 0..1 weight of the dash pose: quick in, hold, ease out
local function dashWeight(st)
	if st.dashT <= 0 then return 0 end
	local t = 1 - st.dashT / st.dashDur
	return math.min(1, t / 0.12) * (t > 0.65 and (1 - t) / 0.35 or 1)
end

local function add(pose, key, x, y, z, w)
	if w == 0 then return end
	local p = pose[key]
	if not p then p = { 0, 0, 0 } pose[key] = p end
	p[1] += x * w
	p[2] += y * w
	p[3] += z * w
end

-- st: state from L.new; root: HumanoidRootPart; grounded: bool.
-- armed: "none" | "one" | "two" (how much the arms are busy with a weapon).
-- Returns pose {key = {x, y, z}}, rootDrop (studs), and weights.
function L.update(st, dt, root, grounded, armed)
	st.time += dt
	local vel = root.AssemblyLinearVelocity
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local localV = root.CFrame:VectorToObjectSpace(flat)
	local speed = flat.Magnitude

	st.prevSpeed = st.speed
	st.speed = approach(st.speed, speed, 12, dt)
	st.accel = approach(st.accel, (st.speed - st.prevSpeed) / math.max(dt, 1e-3), 6, dt)
	local dirRate = st.dashT > 0 and 35 or 10
	if speed > 1 then
		st.fwdS = approach(st.fwdS, -localV.Z / speed, dirRate, dt)
		st.sideS = approach(st.sideS, localV.X / speed, dirRate, dt)
	end
	st.vy = vel.Y

	local wasAir = st.air > 0.5
	st.air = approach(st.air, grounded and 0 or 1, grounded and 18 or 10, dt)
	if wasAir and grounded and st.lastVy and st.lastVy < -25 then st.land = 1 end
	st.lastVy = grounded and 0 or vel.Y
	st.land = math.max(0, st.land - dt * 4)
	st.dashT = math.max(0, st.dashT - dt)

	local dw = dashWeight(st)
	local move = math.clamp((st.speed - 0.6) / 6, 0, 1) * (1 - st.air) * (1 - 0.85 * dw)
	local run = math.clamp((st.speed - 18) / 6, 0, 1)
	local strideLen = lerp(5.2, 9, run)
	-- a dash is far faster than running: let the pose carry it, not the stride
	local strideSpeed = math.min(st.speed, 30)
	st.phase = (st.phase + dt * strideSpeed / strideLen * TAU * (1 - dw)) % TAU
	local p = st.phase
	local sR, sL = math.sin(p), math.sin(p + math.pi)
	local cR, cL = math.cos(p), math.cos(p + math.pi)
	local f, s = st.fwdS, st.sideS
	local fa = math.abs(f)

	local pose = {}
	local w = move

	-- legs ---------------------------------------------------------------
	local hipAmp = lerp(26, 48, run) * w
	local kneeBase = lerp(6, 16, run) * w
	local kneeLift = lerp(38, 85, run) * w
	add(pose, "RH", hipAmp * sR * f, 0, hipAmp * 0.55 * sR * s, 1)
	add(pose, "LH", hipAmp * sL * f, 0, hipAmp * 0.55 * sL * s, 1)
	-- the knee folds while the leg swings through (its cosine is positive)
	local kR = -(kneeBase + kneeLift * math.max(0, cR) ^ 1.5 * (0.35 + 0.65 * fa))
	local kL = -(kneeBase + kneeLift * math.max(0, cL) ^ 1.5 * (0.35 + 0.65 * fa))
	add(pose, "RK", kR, 0, 0, 1)
	add(pose, "LK", kL, 0, 0, 1)

	-- hips and torso -----------------------------------------------------
	local sway = lerp(5, 9, run) * w
	add(pose, "R", 0, sR * sway * f, 0, 1) -- the pelvis turns with the forward leg
	add(pose, "W", 0, -sR * sway * 1.6 * f, 0, 1) -- shoulders counter-turn
	local lean = lerp(4, 16, run) * w * f
	add(pose, "R", -lean - math.clamp(st.accel * 0.5, -8, 10), 0, s * 7 * w, 1)
	add(pose, "W", -4 * run * w, 0, 0, 1)

	-- arms (only the ones not busy with a weapon) -------------------------
	local armAmp = lerp(22, 62, run) * w
	local elbow = lerp(12, 85, run) * w
	local rArm = armed == "none" and 1 or 0.25
	local lArm = armed == "two" and 0.2 or 1
	add(pose, "RS", -armAmp * sR * f, 0, 6 * w, rArm)
	add(pose, "LS", -armAmp * sL * f, 0, -6 * w, lArm)
	add(pose, "RE", elbow + 10 * math.max(0, -sR) * run, 0, 0, rArm)
	add(pose, "LE", elbow + 10 * math.max(0, -sL) * run, 0, 0, lArm)

	-- idle: breathing and a relaxed stance -------------------------------
	local idle = (1 - move) * (1 - st.air) * (1 - dw)
	local breath = math.sin(st.time * 1.7)
	add(pose, "W", 1.5 * breath, 0, 0, idle)
	add(pose, "N", -1.2 * breath, 0, 0, idle)
	add(pose, "RS", 0, 0, 3 + 1.5 * breath, idle * (armed == "none" and 1 or 0))
	add(pose, "LS", 0, 0, -3 - 1.5 * breath, idle * (armed == "two" and 0 or 1))
	add(pose, "RH", 4, 0, 2, idle)
	add(pose, "LH", -3, 0, -2, idle)
	add(pose, "RK", -6, 0, 0, idle)
	add(pose, "LK", -2, 0, 0, idle)
	-- slow weight shifts, a lazy torso sway and the head looking around,
	-- on cycles that never line up so the idle never loops visibly
	local tm = st.time
	local shift = math.sin(tm * 0.85) * 0.7 + math.sin(tm * 0.31 + 1.7) * 0.3
	add(pose, "R", 0, 2 * math.sin(tm * 0.43), 3 * shift, idle)
	add(pose, "RH", 0, 0, -3 * shift, idle)
	add(pose, "LH", 0, 0, -3 * shift, idle)
	add(pose, "RK", -3 * math.max(0, -shift), 0, 0, idle)
	add(pose, "LK", -3 * math.max(0, shift), 0, 0, idle)
	add(pose, "W", 0, 3 * math.sin(tm * 0.57 + 0.8), -1.5 * shift, idle)
	local look = math.sin(tm * 0.37) * 0.6 + math.sin(tm * 0.13 + 2.1) * 0.4
	add(pose, "N", 1.5 * math.sin(tm * 0.29), 12 * look, 0, idle)

	-- air: tuck going up, open up coming down -----------------------------
	local up = math.clamp(st.vy / 30, 0, 1)
	local a = st.air
	add(pose, "RH", lerp(15, 45, up), 0, 4, a)
	add(pose, "LH", lerp(-5, 20, up), 0, -4, a)
	add(pose, "RK", lerp(-35, -75, up), 0, 0, a)
	add(pose, "LK", lerp(-15, -45, up), 0, 0, a)
	add(pose, "W", lerp(4, -6, up), 0, 0, a)
	add(pose, "RS", 25, 0, 28, a * (armed == "none" and 1 or 0.2))
	add(pose, "LS", 25, 0, -28, a * (armed == "two" and 0 or 1))

	-- landing squash --------------------------------------------------------
	local ld = st.land * st.land
	add(pose, "RH", 30, 0, 0, ld)
	add(pose, "LH", 30, 0, 0, ld)
	add(pose, "RK", -55, 0, 0, ld)
	add(pose, "LK", -55, 0, 0, ld)
	add(pose, "R", -12, 0, 0, ld)

	-- dash: lean into the burst ---------------------------------------------
	if dw > 0 then
		local df, ds = math.max(0, f), math.max(0, -f)
		local dr, dl = math.max(0, s), math.max(0, -s)
		-- forward: low lunge, arms swept back
		add(pose, "R", -28, 0, 0, dw * df)
		add(pose, "RH", 55, 0, 0, dw * df)
		add(pose, "RK", -60, 0, 0, dw * df)
		add(pose, "LH", -35, 0, 0, dw * df)
		add(pose, "LK", -25, 0, 0, dw * df)
		add(pose, "RS", -45, 0, 10, dw * df * rArm)
		add(pose, "LS", -45, 0, -10, dw * df * lArm)
		-- back: sit back, front leg pushes off
		add(pose, "R", 14, 0, 0, dw * ds)
		add(pose, "W", -10, 0, 0, dw * ds)
		add(pose, "RH", -25, 0, 0, dw * ds)
		add(pose, "LH", 40, 0, 0, dw * ds)
		add(pose, "LK", -55, 0, 0, dw * ds)
		add(pose, "RK", -15, 0, 0, dw * ds)
		-- sideways: lean into it, legs wide
		add(pose, "R", 0, 0, 22, dw * dr)
		add(pose, "RH", 0, 0, 28, dw * dr)
		add(pose, "LH", 0, 0, 18, dw * dr)
		add(pose, "LK", -35, 0, 0, dw * dr)
		add(pose, "R", 0, 0, -22, dw * dl)
		add(pose, "LH", 0, 0, -28, dw * dl)
		add(pose, "RH", 0, 0, -18, dw * dl)
		add(pose, "RK", -35, 0, 0, dw * dl)
		add(pose, "W", -8, 0, 0, dw)
	end

	-- feet roughly flat, head steady --------------------------------------
	for _, side in ipairs({ "R", "L" }) do
		local h, k = pose[side .. "H"], pose[side .. "K"]
		local hx, kx = h and h[1] or 0, k and k[1] or 0
		add(pose, side .. "A", -(hx + kx) * 0.55, 0, 0, 1 - a * 0.6)
	end
	local r, wst = pose.R or { 0, 0, 0 }, pose.W or { 0, 0, 0 }
	add(pose, "N", -(r[1] + wst[1]) * 0.55, -(r[2] + wst[2]) * 0.7, -(r[3] + wst[3]) * 0.5, 1)

	-- the body dips at each footfall when running, rises mid-step when walking
	local bob = lerp(0.07, 0.22, run) * w
	local drop = bob * (math.abs(cR) - 0.5) * (1 - 2 * run) + 0.35 * ld

	return pose, drop, { move = math.max(move, dw), run = run, air = st.air }
end

return L

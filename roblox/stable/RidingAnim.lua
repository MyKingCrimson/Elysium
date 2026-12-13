-- Elysium: Ringbearers — rider animation (shared)
-- The rider's seat, read from the horse's gait state every frame (MountClient
-- publishes it). Each gait has its own steady pose, mixed with the same
-- weights the horse uses, and each gait change plays its transition.
-- The rider's riding style (RideStyles, the rider's "RideStyle" attribute)
-- supplies those poses, how strongly the shared rhythms play, and its own
-- motion on top. Everything is a smooth function of the horse's stride phase
-- and the gait weights, so styles blend through gait changes without pops.
-- Angles use the WeaponAnims convention (degrees, parent space).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local S = require(ReplicatedStorage:WaitForChild("RideStyles"))

local A = {}
local seatLock, filter, fitLegs
local TAU = math.pi * 2

local function blend(out, p, w)
	if w <= 0 then return end
	for k, v in pairs(p) do
		if type(v) == "table" then
			local o = out[k]
			if not o then o = { 0, 0, 0 } out[k] = o end
			o[1] += v[1] * w
			o[2] += v[2] * w
			o[3] += v[3] * w
		end
	end
end
local function add(pose, key, x, y, z)
	local o = pose[key]
	if not o then o = { 0, 0, 0 } pose[key] = o end
	o[1] += x
	o[2] += y or 0
	o[3] += z or 0
end
local function toward(pose, key, target, f)
	local o = pose[key]
	if not o or f <= 0 then return end
	for i = 1, 3 do
		if target[i] then o[i] += (target[i] - o[i]) * f end
	end
end
local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- the rider on a horse: cache the saddle seat per horse
local seats = setmetatable({}, { __mode = "k" })
local function riderOf(horse)
	local seat = seats[horse]
	if not seat or seat.Parent == nil then
		seat = horse:FindFirstChild("Saddle Seat", true)
		seats[horse] = seat
	end
	local hum = seat and seat.Occupant
	return hum and hum.Parent
end

---------------------------------------------------------------------------
-- Style motion, layered over the blended pose
---------------------------------------------------------------------------
local FX = {}

-- rising trot: up out of the saddle on one beat, down on the next
function FX.post(pose, c, k)
	local w = (c.wW * 0.5 + c.wC) * k
	local r = smooth(0.5 + 0.5 * math.sin(c.p * 2))
	add(pose, "RK", 18 * r * w)
	add(pose, "LK", 18 * r * w)
	add(pose, "RH", -10 * r * w)
	add(pose, "LH", -10 * r * w)
	add(pose, "R", -5 * r * w)
	c.drop += -0.3 * r * w
end

-- hands push along the neck with each bound
function FX.armPump(pose, c, k)
	local a = math.sin(c.p - 0.4) * (c.wG + 0.4 * c.wC) * k
	add(pose, "RS", 20 * a)
	add(pose, "LS", 20 * a)
	add(pose, "RE", -26 * a)
	add(pose, "LE", -26 * a)
	add(pose, "N", -3 * a)
end

-- the body swings side to side with the stride: hips roll in the saddle (the
-- seat lock keeps the legs on the barrel), the chest follows a beat late and
-- the head stays level. Eased in, so it builds as the horse picks up.
function FX.sway(pose, c, k)
	local w = (c.wC + 0.65 * c.wG) * k
	if w <= 0 then return end
	local hip = math.sin(c.p)
	local chest = math.sin(c.p - 0.55)
	add(pose, "R", 0, 0, hip * 6 * w)
	add(pose, "W", 0, 0, (chest * 2.5 - hip * 6) * w)
	add(pose, "N", 0, 0, -chest * 2.5 * w)
end

-- the raised arm waves overhead at the gallop
function FX.wave(pose, c, k)
	local w = c.wG * k
	add(pose, "RS", 0, 0, math.sin(c.t * 5) * 18 * w)
	add(pose, "RE", (0.5 + 0.5 * math.sin(c.t * 5 + 0.7)) * 14 * w)
end

-- draw, hold, loose, on a steady cycle while running
function FX.bow(pose, c, k)
	local w = (c.wC + c.wG) * k
	if w <= 0 then return end
	local f = (c.t / 1.7) % 1
	local draw = f < 0.62 and smooth(f / 0.62) or (f < 0.72 and 1 or 1 - smooth((f - 0.72) / 0.1))
	add(pose, "RE", 22 * draw * w)
	add(pose, "RS", -6 * draw * w, 0, 10 * draw * w)
	add(pose, "LS", 4 * draw * w)
	-- the loose: a small kick back through the bow arm
	local snap = f > 0.72 and f < 0.82 and math.sin((f - 0.72) / 0.1 * math.pi) or 0
	add(pose, "LS", -8 * snap * w)
	add(pose, "W", 0, -4 * snap * w, 0)
end

-- a lazy wrist twirl while standing or walking
function FX.twirl(pose, c, k)
	local w = (c.wI + c.wW * 0.7) * k
	add(pose, "RS", math.sin(c.t * 7) * 7 * w, 0, math.cos(c.t * 7) * 7 * w)
	add(pose, "RE", math.sin(c.t * 7 + 1.2) * 10 * w)
end

-- the head nods in time with the bound
function FX.headBob(pose, c, k)
	add(pose, "N", math.sin(c.p * 2 + 0.5) * 4 * (c.wC + c.wG) * k)
end

-- dead legs: they hang and swing with the horse instead of gripping
function FX.dangle(pose, c, k)
	local m = (c.wW + c.wC + c.wG) * k
	local i = c.wI * k
	local sw = math.sin(c.t * 1.1) * 4 * i
	add(pose, "RH", math.sin(c.p) * 12 * m + sw)
	add(pose, "LH", math.sin(c.p + math.pi) * 12 * m - sw)
	add(pose, "RK", math.sin(c.p - 0.9) * 20 * m)
	add(pose, "LK", math.sin(c.p + math.pi - 0.9) * 20 * m)
	add(pose, "RA", math.sin(c.p - 1.6) * 10 * m)
	add(pose, "LA", math.sin(c.p + math.pi - 1.6) * 10 * m)
end

-- every so often, at rest, a finger levelled at something
function FX.point(pose, c, k)
	local f = (c.t / 7) % 1
	local env = smooth(f / 0.1) * (1 - smooth((f - 0.3) / 0.1))
	local w = env * (c.wI + c.wW * 0.6) * k
	toward(pose, "RS", { 88, 0, 6 }, w)
	toward(pose, "RE", { 4, 0, 0 }, w)
	toward(pose, "N", { nil, 0, nil }, w)
end

-- arms spread like wings, lifting and settling
function FX.wings(pose, c, k)
	local w = (c.wC + c.wG) * k
	local s = math.sin(c.t * 2.2)
	add(pose, "RS", 4 * s * w, 0, 10 * s * w)
	add(pose, "LS", 4 * s * w, 0, -10 * s * w)
	add(pose, "RE", (1 - s) * 6 * w)
	add(pose, "LE", (1 - s) * 6 * w)
end

function FX.stillHead() end

---------------------------------------------------------------------------
-- Leg fit: the thighs open just wide enough to clear this horse's barrel for
-- this rider's build, and the shins hang just outside its widest point, so the
-- legs sit neatly on the outside of the horse instead of through it. Styles
-- keep their character: a style posed wider or narrower than the base seat
-- (24 degrees) opens or closes by half that difference.
-- (On the R15 rig a positive Z opens the right hip and a negative Z the left.)
---------------------------------------------------------------------------
local fits = {}
local function legFit(horse, rider)
	local key = rider or horse
	local f = fits[key]
	if f and f.horse == horse and f.t > os.clock() then return f end
	local spread, flare = 34, 4
	local body = horse:FindFirstChild("Body", true)
	local lt = rider and rider:FindFirstChild("LowerTorso")
	local ul = rider and rider:FindFirstChild("RightUpperLeg")
	if body and lt and ul then
		local barrel = horse:GetAttribute("BarrelHalfWidth") or body.Size.X / 2
		local need = barrel + ul.Size.X * 0.5 - lt.Size.X * 0.25
		local s = math.clamp(need / math.max(ul.Size.Y, 0.5), 0.2, 0.85)
		spread = math.deg(math.asin(s))
		-- the shin carries on a touch wider than the thigh line, so the foot clears
		-- the widest part of the barrel by a few hundredths of a stud
		flare = 4
	end
	f = { horse = horse, spread = spread, flare = flare, t = os.clock() + 2 }
	fits[key] = f
	return f
end
-- Clearance check: run the rider's real leg joints forward from where the
-- pelvis sits on this horse and open the hip a little more while the knee,
-- shin or foot would still be inside the barrel. Crouched seats (short
-- stirrups, folded knees) need this most. Rechecked a few times a second;
-- the pose filter smooths any change.
local ANIM
local LEGJ = {
	[1] = { "RightUpperLeg", "RightHip", "RightLowerLeg", "RightKnee", "RightFoot", "RightAnkle" },
	[-1] = { "LeftUpperLeg", "LeftHip", "LeftLowerLeg", "LeftKnee", "LeftFoot", "LeftAnkle" },
}
local function clearance(horse, rider, side, h, k, open)
	if not ANIM then
		local ok, m = pcall(function() return require(game:GetService("ReplicatedStorage"):WaitForChild("WeaponAnims", 2)) end)
		ANIM = ok and m or false
	end
	if not ANIM then return 0 end
	local body = horse:FindFirstChild("Body", true)
	local lt = rider:FindFirstChild("LowerTorso")
	local n = LEGJ[side]
	local ul, ll, ft = rider:FindFirstChild(n[1]), rider:FindFirstChild(n[3]), rider:FindFirstChild(n[5])
	local hip = ul and ul:FindFirstChild(n[2])
	local knee = ll and ll:FindFirstChild(n[4])
	local ank = ft and ft:FindFirstChild(n[6])
	if not (body and lt and hip and knee and ank) then return 0 end
	local barrel = horse:GetAttribute("BarrelHalfWidth") or body.Size.X / 2
	local top = horse:GetAttribute("BarrelTop") or body.Size.Y / 2
	local bottom = horse:GetAttribute("BarrelBottom") or -body.Size.Y / 2
	local base = body.CFrame:ToObjectSpace(lt.CFrame)
	local kj = ANIM.toJoint(knee, k or { 0, 0, 0 })
	local function inside(p, half)
		return p.Y < top + 0.05 and p.Y > bottom and math.abs(p.X) - half < barrel + 0.03
	end
	for extra = 0, 39, 3 do
		local u = base * hip.C0 * ANIM.toJoint(hip, { h[1], h[2], side * (open + extra) }) * hip.C1:Inverse()
		local kp = u * knee.C0
		local l = kp * kj * knee.C1:Inverse()
		local fp = l * ank.C0 * ank.C1:Inverse()
		if not (inside(kp.Position, ul.Size.X * 0.4) or inside(l.Position, ll.Size.X * 0.42) or inside(fp.Position, ft.Size.X * 0.42)) then
			return extra
		end
	end
	return 39
end

fitLegs = function(pose, horse, rider)
	local f = legFit(horse, rider)
	local now = os.clock()
	local recheck = rider and (not f.next or now >= f.next)
	if recheck then f.next = now + 0.2 f.extra = f.extra or {} end
	for _, side in ipairs({ { "RH", "RK", 1 }, { "LH", "LK", -1 } }) do
		local h = pose[side[1]]
		if h then
			local open = math.max(f.spread + (math.abs(h[3]) - 24) * 0.5, 6)
			local k = pose[side[2]]
			if k then k[3] = side[3] * f.flare end
			if recheck then f.extra[side[3]] = clearance(horse, rider, side[3], h, k, open) end
			h[3] = side[3] * (open + (f.extra and f.extra[side[3]] or 0))
		end
	end
end
---------------------------------------------------------------------------
-- Seat lock: rocking and rolling the pelvis must not swing the legs through
-- the horse. Whatever the rhythms and style motion add to the root on top of
-- the style's own seat is taken back out at the hips, so the thighs stay
-- wrapped round the barrel and only the upper body rides the motion. Leg
-- motion a style asks for directly (posting, dangling) still plays.
---------------------------------------------------------------------------
seatLock = function(pose, base)
	local r = pose.R
	if not r then return end
	local dx, dz = r[1] - base[1], r[3] - base[3]
	if dx == 0 and dz == 0 then return end
	for _, h in ipairs({ "RH", "LH" }) do
		local o = pose[h]
		if o then
			o[1] -= dx
			o[3] -= dz
		end
	end
end

---------------------------------------------------------------------------
-- Smoothing: a short critically damped follow on every joint, per rider.
-- Steady motion passes through almost untouched; anything that would snap
-- (switching style, a transition starting, a gait weight jumping, network
-- steps on other players' horses) is eased over a few frames instead.
---------------------------------------------------------------------------
A.Rate = 22          -- per second; higher follows tighter
A.now = os.clock     -- tests can drive their own clock
local follow = {}
local lastSweep = 0
filter = function(key, horse, pose, drop)
	local now = A.now()
	local s = follow[key]
	if not s or s.horse ~= horse or now - s.t > 0.4 then
		s = { t = now, horse = horse, pose = {}, drop = drop }
		for k, v in pairs(pose) do s.pose[k] = { v[1], v[2], v[3] } end
		follow[key] = s
	else
		local dt = now - s.t
		s.t = now
		local a = 1 - math.exp(-dt * A.Rate)
		for k, v in pairs(pose) do
			local o = s.pose[k]
			if not o then
				o = { 0, 0, 0 }
				s.pose[k] = o
			end
			o[1] += (v[1] - o[1]) * a
			o[2] += (v[2] - o[2]) * a
			o[3] += (v[3] - o[3]) * a
		end
		for k, o in pairs(s.pose) do
			if not pose[k] then
				o[1] -= o[1] * a
				o[2] -= o[2] * a
				o[3] -= o[3] * a
			end
		end
		s.drop += (drop - s.drop) * a
	end
	-- forget riders that left the game (strong keys: see the weak-table gotcha)
	if now - lastSweep > 5 then
		lastSweep = now
		for k in pairs(follow) do
			if k.Parent == nil then follow[k] = nil end
		end
		for k in pairs(fits) do
			if k.Parent == nil then fits[k] = nil end
		end
	end
	local out = {}
	for k, o in pairs(s.pose) do out[k] = { o[1], o[2], o[3] } end
	return out, s.drop
end

---------------------------------------------------------------------------
-- horse: the mount model. rider (optional): the character in the saddle.
-- Returns pose and rootDrop (studs; negative rises).
---------------------------------------------------------------------------
function A.pose(horse, rider)
	rider = rider or riderOf(horse)
	local st = S.get(rider and rider:GetAttribute("RideStyle"))
	local amp = st.amp
	local p = (horse:GetAttribute("GaitPhase") or 0) * TAU
	local wI = horse:GetAttribute("W_Idle") or 1
	local wW = horse:GetAttribute("W_Walk") or 0
	local wC = horse:GetAttribute("W_Canter") or 0
	local wG = horse:GetAttribute("W_Gallop") or 0
	-- the trot sits between the walk and canter seats, with a rise every beat
	local wT = horse:GetAttribute("W_Trot") or 0
	wW += wT * 0.5
	wC += wT * 0.5
	-- over a jump the rider rises into the forward two-point seat (the gallop crouch)
	local wA = horse:GetAttribute("W_Air") or 0
	if wA > 0 then
		local keep = 1 - wA
		wI, wW, wC, wG = wI * keep, wW * keep, wC * keep, wG * keep + wA
	end
	local pose = {}
	blend(pose, st.pose.Idle, wI)
	blend(pose, st.pose.Walk, wW)
	blend(pose, st.pose.Canter, wC)
	blend(pose, st.pose.Gallop, wG)
	if not st.noFit then fitLegs(pose, horse, rider) end
	-- the seat the style was posed with: legs are authored against this
	local base = pose.R and { pose.R[1], pose.R[2], pose.R[3] } or { 0, 0, 0 }

	-- idle: breathing and a slow look around
	local t = os.clock()
	add(pose, "W", math.sin(t * 1.6) * 1.2 * wI)
	add(pose, "N", 0, math.sin(t * 0.33) * 18 * wI * amp.look)
	-- walk: pelvis rolls side to side, shoulders follow late
	local roll = math.sin(p) * 5 * wW * amp.roll
	add(pose, "R", math.sin(p * 2) * 2 * wW * amp.roll, 0, roll)
	add(pose, "W", 0, 0, -roll * 0.6)
	-- canter: the seat rocks fore and aft with each bound
	local rock = math.sin(p) * 7 * wC * amp.rock
	add(pose, "R", rock)
	add(pose, "W", -rock * 0.5)
	add(pose, "N", -rock * 0.5)
	-- gallop: legs pump to keep the body level while the horse bounds
	local pump = math.sin(p) * 10 * wG * amp.pump
	add(pose, "RK", -pump)
	add(pose, "LK", -pump)
	add(pose, "RH", pump * 0.5)
	add(pose, "LH", pump * 0.5)
	add(pose, "N", -math.sin(p) * 3 * wG * amp.bob)
	-- trot: the rider rises and sits with every other beat (a posting trot)
	local post = math.max(0, math.sin(p * 2)) * wT
	add(pose, "RK", -post * 14 * amp.pump)
	add(pose, "LK", -post * 14 * amp.pump)
	add(pose, "RH", post * 7 * amp.pump)
	add(pose, "LH", post * 7 * amp.pump)
	add(pose, "W", post * 4)
	-- elbows give with the horse's head nod
	local give = (math.sin(p + 0.8) * 8 * (wC + wG) + math.sin(p * 2 + 0.8) * 3 * wW) * amp.give
	add(pose, "RS", give)
	add(pose, "LS", give)
	add(pose, "RE", -give * 0.6)
	add(pose, "LE", -give * 0.6)

	-- the horse's body pitch is carried by the saddle; keep the head level
	add(pose, "N", -(horse:GetAttribute("SpinePitch") or 0) * 0.6)

	local c = {
		p = p, t = t, wI = wI, wW = wW, wC = wC, wG = wG,
		drop = -0.16 * post + 0.12 * math.max(0, math.sin(p)) * wC + (-0.45 + 0.08 * math.sin(p)) * wG
			+ st.pose.Idle.drop * wI + st.pose.Walk.drop * wW + st.pose.Canter.drop * wC + st.pose.Gallop.drop * wG,
	}
	for name, k in pairs(st.fx) do
		local f = FX[name]
		if f then f(pose, c, k) end
	end

	seatLock(pose, base)

	local tn = horse:GetAttribute("Trans")
	local tr = tn and st.tr[tn]
	if tr then
		local b = math.sin(math.pi * math.clamp(horse:GetAttribute("TransT") or 0, 0, 1))
		for k, v in pairs(tr) do
			if k == "drop" then c.drop += v * b else add(pose, k, v[1] * b, v[2] * b, v[3] * b) end
		end
	end
	return filter(rider or horse, horse, pose, c.drop)
end

A.Styles = S
return A

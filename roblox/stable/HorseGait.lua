-- Elysium: Ringbearers - horse locomotion and life (client)
-- One controller per horse, run every frame for every horse near the camera.
-- No gait loops: the gaits are blended by ground speed, and the stride clock
-- runs at speed / stride length, so the hooves keep pace with the ground.
--   Idle  Walk  Trot  Canter  Gallop       blended by speed
--   Start Halt Rear Pivot                  one-shot shapes laid on top
-- Publishes for the rider (RidingAnim) and the effects (HorseFX):
--   GaitPhase, Gait, W_Idle, W_Walk, W_Trot, W_Canter, W_Gallop, Trans, TransT,
--   SpinePitch, Lean
-- and fires G.Footfall(horse, leg, "plant" | "lift", worldPosition, gait).
local Lighting = game:GetService("Lighting")

local G = {}

---------------------------------------------------------------------------
-- Config
---------------------------------------------------------------------------
G.Config = {
	range = 150,          -- studs from the camera: horses further away are not animated
	lifeRange = 80,       -- ears, idle habits and breath only within this range
	-- speed (studs/s) at which each gait is fully reached; canter and gallop
	-- come from the horse's own CanterSpeed / GallopSpeed attributes
	walkSpeed = 7, trotSpeed = 15,
	-- stride length in studs for a horse of build size 1 (scaled by the model's
	-- size), so cadence = speed / stride
	stride = { Walk = 4.4, Trot = 6.2, Canter = 8.6, Gallop = 12.5 },
	minCadence = 0.7,     -- strides per second once the feet start moving
	-- share of each stride a hoof spends on the ground. While it is down the leg
	-- sweeps back at exactly ground speed (no skating), then swings forward in the air.
	duty = { Walk = 0.62, Trot = 0.46, Canter = 0.4, Gallop = 0.32 },
	slipCheck = true,
	-- jumping
	takeoffTime = 0.16,   -- crouch before the hind legs push off (the rider's own horse cues it)
	jumpRiseRef = 18,     -- vertical speed (studs/s) that counts as fully rising / falling
	landAfter = 0.3,      -- seconds in the air before a touchdown plays the landing
	airGap = 1.2,         -- studs of daylight under the hooves that count as airborne
	hindKneeSign = -1,    -- which way the hock folds on this rig     -- stride length worked out from the real leg length, so planted hooves stay put
	strideScaleAttr = "Size",  -- model attribute: overall size multiplier (HorseLook sets it)
	lean = 0.025,         -- degrees of lean per (deg/s of turning x studs/s), capped below
	leanMax = 6,
	transDur = { Start = 0.55, Halt = 0.9, Rear = 1.5, Pivot = 0.6, Land = 0.45 },
	rearChance = 0.3,     -- a hard halt from a full gallop rears this often
	grazeAfter = 7,       -- seconds standing on grass before grazing
	breathClock = { 19.5, 7.5 }, -- breath shows from dusk to dawn (Lighting.ClockTime)
	coldAttr = "Temperature",    -- workspace attribute (degrees C) if a weather system sets one
	coldBelow = 6,
	-- weather (ReplicatedStorage.WeatherData from the world system): these states soak
	-- a horse out in the open; it shakes the water off when it stands still
	wetStates = { Rain = true, Storm = true, Snow = true },
	coldStates = { Snow = true },   -- breath shows all day in these
	soakSecs = 25,        -- seconds out in the weather to be soaked through
	dripSecs = 60,        -- seconds to dry off once it stops
	shakeEvery = { 18, 35 },  -- a soaked horse standing in the rain shakes this often (s)
	coverHeight = 60,     -- anything this far overhead (a roof) keeps it dry
}
local C = G.Config

local TAU = math.pi * 2
local rad = math.rad
local GAITS = { "Idle", "Walk", "Trot", "Canter", "Gallop" }

-- Per gait: offs = when each hoof leaves the ground within the stride (0..1),
-- swing = hip arc, lift = knee fold in the swing, reach = extra fore reach,
-- pitch / bob = body rock, nod = head swing, tail = tail carriage.
-- M legs are the middle pair of a six-legged horse.
G.Gaits = {
	Walk = { offs = { FL = 0.5, FR = 0.0, BL = 0.75, BR = 0.25, ML = 0.0, MR = 0.5 }, swing = 18, lift = 30, reach = 0, pitch = 0.6, bob = 0.04, nod = 5, nodRate = 2, tail = 5 },
	Trot = { offs = { FL = 0.0, BR = 0.0, FR = 0.5, BL = 0.5, ML = 0.5, MR = 0.0 }, swing = 24, lift = 52, reach = 4, pitch = 0.8, bob = 0.16, nod = 3, nodRate = 2, tail = 10 },
	Canter = { offs = { BR = 0.0, BL = 0.28, FR = 0.28, FL = 0.56, MR = 0.14, ML = 0.42 }, swing = 30, lift = 58, reach = 6, pitch = 3.5, bob = 0.14, nod = 7, nodRate = 1, tail = 9 },
	Gallop = { offs = { BR = 0.0, BL = 0.1, FR = 0.42, FL = 0.52, MR = 0.2, ML = 0.3 }, swing = 44, lift = 80, reach = 12, pitch = 2.5, bob = 0.18, nod = 9, nodRate = 1, tail = 12, stretch = -12 },
}
local D = G.Gaits

-- one-shot shapes: spine pitch (+ nose up), bob, front/hind hip and knee, neck, tail
G.Trans = {
	Start = { pitch = 5, bob = -0.16, fHip = 12, fKnee = -25, hHip = 20, hKnee = -22, neck = -10, tail = 10 },
	-- weight back, hind legs under, front legs braced: a sliding stop
	Halt = { pitch = 9, bob = -0.32, fHip = 26, fKnee = 12, hHip = 34, hKnee = -46, neck = 18, tail = 22, hold = 0.55 },
	Rear = { pitch = 38, bob = -0.2, fHip = -40, fKnee = -95, hHip = 30, hKnee = -30, neck = 24, tail = 30, hold = 0.5 },
	-- touching down after a jump: front legs take it, then the quarters
	Land = { pitch = -6, bob = -0.3, fHip = 12, fKnee = 6, hHip = 24, hKnee = -36, neck = 10, tail = 12, hold = 0.25 },
	Pivot = { pitch = 1, bob = -0.05, fHip = 10, fKnee = -30, hHip = 6, hKnee = -10, neck = 6, tail = 6 },
}

local footfall = Instance.new("BindableEvent")
G.Footfall = footfall.Event

---------------------------------------------------------------------------
local state = {}
function G.forget(horse) state[horse] = nil end

local function smooth(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
-- a shape that rises, holds, then settles
local function envelope(t, hold)
	hold = hold or 0
	local a = (1 - hold) / 2
	if t < a then return smooth(t / a) end
	if t < a + hold then return 1 end
	return 1 - smooth((t - a - hold) / a)
end

-- One leg through a stride. f = 0..1 of the stride (0.25 = hoof lands).
-- Returns the hip swing (-1 back .. +1 forward) and how far the hoof is lifted (0..1).
-- On the ground the leg sweeps back in a straight line, so the hoof stays planted.
local function legWave(f, duty)
	local u = (f - 0.25) % 1
	if u < duty then
		return 1 - 2 * (u / duty), 0
	end
	local s = (u - duty) / (1 - duty)
	return -1 + 2 * (s * s * (3 - 2 * s)), math.sin(s * math.pi)
end

-- daylight under the hooves?
local airParams = RaycastParams.new()
airParams.FilterType = Enum.RaycastFilterType.Exclude
local function airborne(horse, root)
	local hh = horse:FindFirstChildOfClass("Humanoid")
	if not hh then return false end
	local skip = { horse }
	for _, pl in ipairs(game:GetService("Players"):GetPlayers()) do
		if pl.Character then table.insert(skip, pl.Character) end
	end
	airParams.FilterDescendantsInstances = skip
	local reach = hh.HipHeight + root.Size.Y / 2 + C.airGap
	return workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), airParams) == nil
end

local function setup(horse)
	local st = { phase = 0, time = math.random() * 10, motors = {}, speed = 0, yaw = 0, w = {}, lastQ = {},
		lean = 0, idleT = 0, ear = { 0, 0 }, earFlick = 0, habit = nil, habitT = 0, nextHabit = 4 + math.random() * 6 }
	for _, g in ipairs(GAITS) do st.w[g] = g == "Idle" and 1 or 0 end
	for _, m in ipairs(horse:GetDescendants()) do
		if m:IsA("Motor6D") then st.motors[m.Name] = m end
	end
	st.legs = {}
	for _, leg in ipairs({ "FL", "FR", "BL", "BR", "ML", "MR" }) do
		if st.motors[leg .. "Hip"] then table.insert(st.legs, leg) end
	end
	local root = horse:FindFirstChild("HumanoidRootPart")
	st.yaw = root and select(2, root.CFrame:ToEulerAnglesYXZ()) or 0
	-- the lowest point of each lower leg, for where a hoof meets the ground
	st.hoof = {}
	for _, leg in ipairs(st.legs) do
		st.hoof[leg] = horse:FindFirstChild(leg .. "Lower")
	end
	st.breath = horse:FindFirstChild("Breath", true)
	-- leg length (hip joint to ground), measured at rest, so the stride matches the leg
	local hh = horse:FindFirstChildOfClass("Humanoid")
	local hm = st.motors.FLHip
	if root and hh and hm and hm.Part0 then
		local ground = root.Position.Y - hh.HipHeight - root.Size.Y / 2
		local hipY = (hm.Part0.CFrame * hm.C0).Position.Y
		if hipY - ground > 0.5 then st.legLen = hipY - ground end
	end
	state[horse] = st
	return st
end

-- weights of the five gaits for a ground speed: neighbours blend, nothing pops
local function weights(speed, cs, gs)
	local anchors = { 0, C.walkSpeed, C.trotSpeed, cs, gs }
	local x = 4
	for i = 1, 4 do
		if speed <= anchors[i + 1] then
			x = (i - 1) + (speed - anchors[i]) / math.max(anchors[i + 1] - anchors[i], 1e-3)
			break
		end
	end
	x = math.clamp(x, 0, 4)
	local w = {}
	for i, g in ipairs(GAITS) do w[g] = math.max(0, 1 - math.abs(x - (i - 1))) end
	return w, x
end

local function startTrans(st, name)
	st.trans, st.transT = name, 0
end

local function onGrass(root)
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -12, 0))
	return hit and (hit.Material == Enum.Material.Grass or hit.Material == Enum.Material.LeafyGrass)
end

-- the weather, read once a second
local okW, WeatherData = pcall(function()
	local m = game:GetService("ReplicatedStorage"):FindFirstChild("WeatherData")
	return m and require(m)
end)
if not okW then WeatherData = nil end
local weather = { name = "Clear", wet = false, at = -1 }
local function readWeather()
	local now = os.clock()
	if now - weather.at < 1 then return weather end
	weather.at = now
	if WeatherData then
		local ok, w = pcall(WeatherData.current)
		if ok and w then
			weather.name = w.name
			weather.wet = C.wetStates[w.name] == true or (w.Rain or 0) > 0.3
		end
	end
	return weather
end

local function cold()
	local t = Lighting.ClockTime
	local b = C.breathClock
	local temp = workspace:GetAttribute(C.coldAttr)
	return t >= b[1] or t <= b[2] or (temp ~= nil and temp < C.coldBelow) or C.coldStates[readWeather().name] == true
end

-- soaking and drying; sets the Wet attribute when it is time for a shake
local coverParams = RaycastParams.new()
coverParams.FilterType = Enum.RaycastFilterType.Exclude
local function soak(horse, st, root, dt, idle)
	local w = readWeather()
	st.coverT = (st.coverT or 0) - dt
	if st.coverT <= 0 then
		st.coverT = 1.5
		local skip = { horse }
		for _, pl in ipairs(game:GetService("Players"):GetPlayers()) do
			if pl.Character then table.insert(skip, pl.Character) end
		end
		coverParams.FilterDescendantsInstances = skip
		st.covered = workspace:Raycast(root.Position, Vector3.new(0, C.coverHeight, 0), coverParams) ~= nil
	end
	local raining = w.wet and not st.covered
	st.wetness = math.clamp((st.wetness or 0) + (raining and dt / C.soakSecs or -dt / C.dripSecs), 0, 1)
	st.shakeT = (st.shakeT or C.shakeEvery[1]) - dt
	-- shake when soaked: as soon as it is out of the rain, or now and then while it pours
	if idle and st.wetness > 0.5 and (not raining or st.shakeT <= 0) then
		st.shakeT = C.shakeEvery[1] + math.random() * (C.shakeEvery[2] - C.shakeEvery[1])
		st.wetness *= raining and 0.7 or 0.35
		horse:SetAttribute("Wet", true)
	end
	horse:SetAttribute("Wetness", st.wetness)
end

---------------------------------------------------------------------------
-- step(horse, dt, near): near = distance to the camera
---------------------------------------------------------------------------
function G.step(horse, dt, dist)
	local root = horse:FindFirstChild("HumanoidRootPart")
	if not root or dist > C.range then return end
	local st = state[horse] or setup(horse)
	local life = dist <= C.lifeRange
	st.time += dt

	-- ground speed and turning, from the body itself (the same on every client)
	local v = root.AssemblyLinearVelocity
	local raw = Vector3.new(v.X, 0, v.Z).Magnitude
	local prev = st.speed
	st.speed += (raw - st.speed) * (1 - math.exp(-10 * dt))
	local decel = (prev - st.speed) / math.max(dt, 1e-3)
	local _, yaw = root.CFrame:ToEulerAnglesYXZ()
	local dyaw = math.atan2(math.sin(yaw - st.yaw), math.cos(yaw - st.yaw))
	st.yaw = yaw
	local yawRate = math.deg(dyaw) / math.max(dt, 1e-3)
	st.yawRate = (st.yawRate or 0) + (yawRate - (st.yawRate or 0)) * (1 - math.exp(-8 * dt))

	local cs = horse:GetAttribute("CanterSpeed") or 26
	local gs = horse:GetAttribute("GallopSpeed") or 44
	local W, gx = weights(st.speed, cs, gs)
	st.gx = gx

	-- one-shot shapes
	if not st.trans then
		if prev < 1 and st.speed >= 1 then startTrans(st, "Start")
		elseif (horse:GetAttribute("Halting") or decel > 34) and prev > (cs + gs) / 2 then
			startTrans(st, (prev > gs * 0.85 and math.random() < C.rearChance) and "Rear" or "Halt")
		elseif st.speed < 1.5 and math.abs(st.yawRate) > 40 then startTrans(st, "Pivot") end
	end
	if st.trans then
		st.transT += dt / C.transDur[st.trans]
		if st.transT >= 1 then st.trans = nil end
	end
	local tr = st.trans and G.Trans[st.trans]
	local tb = tr and envelope(st.transT, tr.hold) or 0
	-- a turn on the spot steps the feet a little
	local pivot = st.trans == "Pivot" and tb or 0

	-- jumping: the takeoff crouch, the shape in the air, and the landing
	local air = airborne(horse, root)
	st.air = (st.air or 0) + ((air and 1 or 0) - (st.air or 0)) * (1 - math.exp(-(air and 14 or 10) * dt))
	if air then
		st.airT = (st.airT or 0) + dt
	else
		if (st.airT or 0) > C.landAfter then startTrans(st, "Land") tr = G.Trans.Land tb = 0 end
		st.airT = 0
	end
	local cue = horse:GetAttribute("JumpCue")
	local crouch = 0
	if cue and not air then
		local k = (os.clock() - cue) / C.takeoffTime
		if k >= 0 and k < 1 then crouch = math.sin(k * math.pi) end
	end
	local A = st.air
	if A > 0.01 or crouch > 0.01 then
		local r = math.clamp(v.Y / C.jumpRiseRef, -1, 1)
		local up, fall = math.max(0, r), math.max(0, -r)
		local HK = C.hindKneeSign
		local J = {
			pitch = A * (14 * up - 12 * fall) + crouch * 8,
			bob = -0.25 * crouch,
			fHip = A * (45 - 30 * fall) + crouch * 10,       -- fore legs fold up, then reach for the ground
			fKnee = A * (-115 + 95 * fall) - crouch * 30,
			hHip = A * (-28 - 12 * up + 30 * fall) + crouch * 18,  -- hind legs trail, then come under
			hKnee = HK * (A * (18 + 22 * fall) + crouch * 30),
			neck = A * -14 - crouch * 8,                      -- the head stretches out over the jump
			tail = A * 18,
		}
		local mixed = {}
		for k, val in pairs(J) do mixed[k] = (tr and (tr[k] or 0) * tb or 0) + val end
		tr, tb = mixed, 1
	end
	horse:SetAttribute("W_Air", A)

	-- stride clock: as fast as the ground goes by
	local size = horse:GetAttribute(C.strideScaleAttr) or 1
	local strideLen = 0
	local moving = 0
	for g, L in pairs(C.stride) do
		if C.slipCheck and st.legLen then
			-- hoof sweep while planted = 2 x leg x sin(swing); that sweep covers duty of a stride
			L = 2 * st.legLen * math.sin(rad(D[g].swing)) / C.duty[g]
		else
			L *= size
		end
		strideLen += L * W[g]
		moving += W[g]
	end
	local cadence = 0
	if moving > 1e-3 then
		cadence = math.max(st.speed / (strideLen / moving), C.minCadence * math.min(1, st.speed / 1.5))
	end
	cadence += pivot * 1.4
	st.phase = (st.phase + dt * cadence) % 1
	local p = st.phase

	-- the leading gait decides the footfalls
	local lead, leadW = nil, 0
	for g, d in pairs(D) do
		if W[g] > leadW then lead, leadW = g, W[g] end
	end
	if pivot > 0.3 then lead = "Walk" end

	-- legs
	for _, leg in ipairs(st.legs) do
		local front = leg:sub(1, 1) ~= "B"
		local hipA, kneeA = 0, 0
		for g, d in pairs(D) do
			local w = (W[g] + (g == "Walk" and pivot * 0.5 or 0)) * (1 - (st.air or 0))
			if w > 0 then
				local sw = d.swing * (g == "Walk" and pivot > 0 and math.max(W.Walk, 0.4) or 1)
				local a, up = legWave((p + d.offs[leg]) % 1, C.duty[g] or 0.5)
				hipA += (a * sw + (front and d.reach or 0) * up) * w
				kneeA += -up * d.lift * (front and 1 or 0.8) * w
			end
		end
		-- standing: rest a hind leg now and then
		if leg == "BR" then
			local rest = W.Idle * math.clamp(math.sin(st.time * 0.15) * 3 - 1.5, 0, 1)
			hipA += 4 * rest
			kneeA -= 14 * rest
		end
		-- pawing at the ground
		if leg == "FL" and st.habit == "paw" then
			local k = math.sin(math.clamp(st.habitT / 2.4, 0, 1) * math.pi)
			hipA += (12 + math.sin(st.habitT * 9) * 14) * k
			kneeA -= 60 * k
		end
		if tr then
			hipA += (front and tr.fHip or tr.hHip) * tb
			kneeA += (front and tr.fKnee or tr.hKnee) * tb
		end
		local hip = st.motors[leg .. "Hip"]
		local knee = st.motors[leg .. "KneeJoint"]
		if hip then hip.Transform = CFrame.Angles(rad(hipA), 0, 0) end
		if knee then knee.Transform = CFrame.Angles(rad(kneeA), 0, 0) end

		-- footfalls of the leading gait: plant at the front of the arc, lift at the back
		if lead and st.speed > 0.8 or (pivot > 0.3) then
			local fq = (p + D[lead or "Walk"].offs[leg]) % 1
			local last = st.lastQ[leg]
			if last then
				local function crossed(at) return (last < at and fq >= at) or (last > fq and (last < at or fq >= at)) end
				local ev = (crossed(0.25) and "plant") or (crossed((0.25 + (C.duty[lead or "Walk"] or 0.5)) % 1) and "lift") or nil
				if ev and life then
					local lower = st.hoof[leg]
					local pos = lower and (lower.CFrame * CFrame.new(0, -lower.Size.Y / 2, 0)).Position or root.Position
					footfall:Fire(horse, leg, ev, pos, lead)
				end
			end
			st.lastQ[leg] = fq
		else
			st.lastQ[leg] = nil
		end
	end

	-- body: rock, bob, breathe, and lean into turns
	local pitch, bob = 0, 0
	for g, d in pairs(D) do
		local w = W[g]
		if w > 0 then
			pitch += math.sin(p * TAU) * d.pitch * w
			bob += math.abs(math.sin(p * TAU)) * d.bob * w
		end
	end
	local winded = horse:GetAttribute("Winded")
	local breathRate = winded and 4.2 or 1.6
	bob += math.sin(st.time * breathRate) * (winded and 0.05 or 0.025) * (W.Idle + (winded and W.Walk or 0))
	if tr then
		pitch += tr.pitch * tb
		bob += tr.bob * tb
	end
	if st.habit == "shake" then
		local k = math.sin(math.clamp(st.habitT / 1.6, 0, 1) * math.pi)
		st.shakeRoll = math.sin(st.habitT * 26) * 7 * k
	else
		st.shakeRoll = 0
	end
	local leanT = math.clamp(-st.yawRate * st.speed * C.lean / 10, -C.leanMax, C.leanMax)
	st.lean += (leanT - st.lean) * (1 - math.exp(-5 * dt))
	local spine = st.motors.Spine
	if spine then spine.Transform = CFrame.new(0, bob, 0) * CFrame.Angles(rad(pitch), 0, rad(st.lean + st.shakeRoll)) end

	-- idle habits: snort and head toss, pawing, grazing, shaking off water
	soak(horse, st, root, dt, W.Idle > 0.9 and not st.habit)
	if life then
		if W.Idle > 0.9 and not st.trans then st.idleT += dt else st.idleT = 0 end
		if st.habit then
			st.habitT += dt
			if st.habitT > ({ toss = 1.1, paw = 2.4, shake = 1.6, graze = 9 })[st.habit] or (st.habit ~= "shake" and W.Idle < 0.6) then
				st.habit = nil
			end
		elseif W.Idle > 0.9 then
			st.nextHabit -= dt
			if horse:GetAttribute("Wet") then
				horse:SetAttribute("Wet", nil)
				st.habit, st.habitT = "shake", 0
			elseif st.nextHabit <= 0 then
				st.nextHabit = 5 + math.random() * 9
				local r = math.random()
				if st.idleT > C.grazeAfter and r < 0.5 and onGrass(root) then st.habit = "graze"
				elseif r < 0.75 then st.habit = "toss"
				else st.habit = "paw" end
				st.habitT = 0
				if st.habit == "toss" then horse:SetAttribute("Snort", (horse:GetAttribute("Snort") or 0) + 1) end
			end
		end
	end

	-- head and neck
	local neck = st.motors.NeckJoint
	if neck then
		local n, nyaw = 0, 0
		for g, d in pairs(D) do
			local w = W[g]
			if w > 0 then n += math.sin(p * TAU * d.nodRate + 0.8) * d.nod * w + (d.stretch or 0) * w end
		end
		-- looks around while standing, into the turn while moving
		nyaw += W.Idle * math.sin(st.time * 0.37) * 12 + math.clamp(-st.yawRate * 0.06, -14, 14) * (1 - W.Idle)
		if st.habit == "graze" then
			local k = smooth(st.habitT / 1.2) * (1 - smooth((st.habitT - 7.8) / 1.2))
			n -= 48 * k
			nyaw += math.sin(st.time * 0.8) * 6 * k
		elseif st.habit == "toss" then
			local k = math.sin(math.clamp(st.habitT / 1.1, 0, 1) * math.pi)
			n += math.sin(st.habitT * 11) * 16 * k + 8 * k
		end
		if winded then n -= 8 + math.sin(st.time * 4.2) * 3 end
		if tr then n += tr.neck * tb end
		neck.Transform = CFrame.Angles(rad(n), rad(nyaw), 0)
	end

	-- ears: forward toward the way it's going, pinned back at a flat gallop,
	-- swivel and flick while standing
	if life then
		st.earFlick -= dt
		if st.earFlick <= 0 then
			st.earFlick = 1.5 + math.random() * 4
			st.earTarget = { (math.random() - 0.5) * 60, (math.random() - 0.5) * 60 }
			st.flickT = 0
		end
		st.flickT = (st.flickT or 0) + dt
		for i, side in ipairs({ "L", "R" }) do
			local m = st.motors["Ear" .. side .. "Joint"]
			if m then
				local s = i == 1 and 1 or -1
				local turnTo = math.clamp(-st.yawRate * 0.15, -35, 35)
				local wantYaw = W.Idle * st.earTarget[i] + (1 - W.Idle) * turnTo
				local back = -28 * W.Gallop + (winded and -15 or 0)
				st.ear[i] += (wantYaw - st.ear[i]) * (1 - math.exp(-6 * dt))
				local flick = st.flickT < 0.25 and math.sin(st.flickT / 0.25 * math.pi) * 18 or 0
				m.Transform = CFrame.Angles(rad(back - flick), rad(st.ear[i] * s), rad(-flick * 0.4 * s))
			end
		end
	end

	-- tail carriage (the hair springs swing it from here)
	local tail = st.motors.TailJoint
	do
		local lift, sway = 0, 0
		for g, d in pairs(D) do
			local w = W[g]
			if w > 0 then
				-- the dock rises and settles once a stride, with the back
				lift += d.tail * w * (0.7 + 0.3 * math.sin(p * TAU + 1.2))
				-- a walk swings the tail side to side; faster gaits carry it straight
				sway += math.sin(p * TAU) * (g == "Walk" and 5 or g == "Trot" and 2.5 or 1.2) * w
			end
		end
		-- swishes at flies while standing
		sway += W.Idle * (math.sin(st.time * 1.3) * 6 + math.max(0, math.sin(st.time * 0.4) * 4 - 3) * 12 * math.sin(st.time * 9))
		if tr then lift += tr.tail * tb end
		-- v2 bodies have no TailJoint: the hair springs carry the dock from these
		if tail then tail.Transform = CFrame.Angles(rad(-lift), 0, rad(sway)) end
		horse:SetAttribute("TailLift", lift)
		horse:SetAttribute("TailSway", sway)
	end

	-- breath vapour at night, in the cold, and in heavy breaths when winded
	if st.breath then
		local show = life and (cold() or winded)
		st.breath.Enabled = show and true or false
		if show then st.breath.Rate = winded and 6 or 1.2 end
	end

	-- for the rider and the effects
	horse:SetAttribute("GaitPhase", p)
	horse:SetAttribute("Gait", lead or "Idle")
	horse:SetAttribute("W_Idle", W.Idle)
	horse:SetAttribute("W_Walk", W.Walk)
	horse:SetAttribute("W_Trot", W.Trot)
	horse:SetAttribute("W_Canter", W.Canter)
	horse:SetAttribute("W_Gallop", W.Gallop)
	horse:SetAttribute("Trans", st.trans or "")
	horse:SetAttribute("TransT", st.trans and st.transT or 0)
	horse:SetAttribute("SpinePitch", pitch)
	horse:SetAttribute("Lean", st.lean)
	horse:SetAttribute("GroundSpeed", st.speed)
	return st
end

function G.get(horse) return state[horse] end

return G

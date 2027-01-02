-- Elysium: installer of the crouch walk's legs (Locomotion, opts.low). Goes in after install_climbing.lua.
-- Built by roblox/movement/rigging/build.py --set movement/crouch: do not edit. Runs in Edit mode, uploads nothing, can be run again.
--   MODE "check"    changes nothing: says for every place whether it fits, is already there, or doesn't fit
--   MODE "install"  only if every place fits; keeps a copy of each script first (ServerStorage.CrouchInstallBackup)
--   MODE "undo"     takes exactly these changes out again and leaves what others changed since
local MODE = "check"

local PATCHES, NEW, report = {}, {}, {}
table.insert(PATCHES, { path = "ReplicatedStorage.AnimConfig", hunks = {
{ [=[
	ArmBack = 22,]=], [=[
	Crouch = { stride = 0.9, side = 0.85, lift = 0.16, toe = 0.6, bob = 0.3, roll = 0.3, sway = 0.5, open = 72, wide = 0.12, round = 0.3, TurnRate = 14, Knee = 0.5, Ankle = 45 }, -- walking with the hips at knee height: multipliers on the gait; lift, wide (feet apart) and round (how far a foot swings out past the knee) in studs, open in degrees
	-- follow-through (Locomotion, carryOn): { the most speed a joint may gain in a second (degrees/s per s), its spring's rate, seconds it waits after a change }; Push: studs/s2 that count as one; Lively: how much more at a full run
	Follow = { Damp = 0.62, Most = 90, Lively = 2, Push = 90,
		R = { 7000, 26 }, W = { 3500, 20, 0.008 }, N = { 2500, 14, 0.042 }, RS = { 4000, 17, 0.025 }, LS = { 4000, 17, 0.025 }, RE = { 2600, 14, 0.042 }, LE = { 2600, 14, 0.042 }, RW = { 2600, 12, 0.05 }, LW = { 2600, 12, 0.05 } },
	-- momentum after a start, stop, turn or landing: spring rates of chest, arms, head; degrees of each per degree of lean it runs behind; Land: lean a landing counts as
	Late = { Rate = { 18, 17, 15 }, Damp = 0.5, Chest = 0.35, Arm = 1, Fore = 1.2, Head = 0.4, Armed = 0.55, Land = 14 },
	ArmBack = 22,]=] },
{ [=[
every = { 7, 13 } }]=], [=[
every = { 7, 13 }, ring = { chest = 1.1, head = 0.9, arm = 1.6 } }]=] },
{ [=[
		DipRate = 16,]=], [=[
		DipSoft = 45, DipRate = 16,]=] },
{ [=[
	CarryRate = 16,]=], [=[
	CarryRate = 22,]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Footwork", hunks = {
{ [=[
	shiftX: number, shiftZ: number, shiftVX: number, shiftVZ: number, -- world, studs the hips trail the body
	dip: number, dipV: number, -- studs the knees give
	hip: number, hipV: number, chest: number, chestV: number, -- headings (world, radians)
	lastVX: number, lastVZ: number, lastAX: number, lastAZ: number, lastRootY: number?, stairs: number, primed: boolean, speed0: number,
}
]=], [=[
	shiftX: number, shiftZ: number, shiftVX: number, shiftVZ: number, -- world, studs the hips trail the body
	dip: number, dipV: number, push: number, -- studs the knees give
	hip: number, hipV: number, chest: number, chestV: number, -- headings (world, radians)
	lastVX: number, lastVZ: number, lastAX: number, lastAZ: number, lastRootY: number?, stairs: number, primed: boolean, speed0: number, push: number, stood: boolean,
	come: { [number]: { number } }?, -- where the feet were seen in the air, for the landing: right, back (studs from the body), up, heel (degrees)
}
]=] },
{ [=[
		leanX = 0, leanZ = 0, leanVX = 0, leanVZ = 0, shiftX = 0, shiftZ = 0, shiftVX = 0, shiftVZ = 0,
		dip = 0, dipV = 0, hip = 0, hipV = 0, chest = 0, chestV = 0,
		lastVX = 0, lastVZ = 0, lastAX = 0, lastAZ = 0, lastRootY = nil, stairs = 0, primed = false, speed0 = 0 }
end
]=], [=[
		leanX = 0, leanZ = 0, leanVX = 0, leanVZ = 0, shiftX = 0, shiftZ = 0, shiftVX = 0, shiftVZ = 0,
		dip = 0, dipV = 0, push = 0, hip = 0, hipV = 0, chest = 0, chestV = 0,
		lastVX = 0, lastVZ = 0, lastAX = 0, lastAZ = 0, lastRootY = nil, stairs = 0, stood = false, primed = false, speed0 = 0 }
end
]=] },
{ [=[
function Footwork.touch(s: State, impact: number, moving: number)
	s.dipV += math.min(impact, WC.DipMost) * WC.DipKick * (1 - WC.DipMoving * moving)
end
]=], [=[
function Footwork.touch(s: State, impact: number, moving: number)
	s.push += math.min(impact, WC.DipMost) * WC.DipKick * (1 - WC.DipMoving * moving)
end
]=] },
{ [=[
		s.shiftZ += s.shiftVZ * h
		s.dipV -= (dw * dw * s.dip + 2 * dz * dw * s.dipV) * h
]=], [=[
		s.shiftZ += s.shiftVZ * h
		local part = s.push * (1 - math.exp(-WC.DipSoft * h)) -- the ground takes a few hundredths of a second to push back, not one frame
		s.push -= part
		s.dipV += part
		s.dipV -= (dw * dw * s.dip + 2 * dz * dw * s.dipV) * h
]=] },
{ [=[
	local last = s.lastRootY
	if last and f.grounded and not f.dashing then
		local hop = f.y - last
]=], [=[
	local last = s.lastRootY
	if last and f.grounded and s.stood and not f.dashing then -- (coming out of the air is a landing, no step)
		local hop = f.y - last
]=] },
{ [=[
	end
	s.lastRootY = f.y
	s.stairs *= math.exp(-WC.StairRate * dt)
]=], [=[
	end
	s.lastRootY, s.stood = f.y, f.grounded
	s.stairs *= math.exp(-WC.StairRate * dt)
]=] },
{ [=[
			ft.x, ft.z = if gait then gx else hx, if gait then gz else hz
			ft.up, ft.toe, ft.step, ft.due, ft.yaw = 0, 0, -1, 0, if gait then f.point else f.face
			ft.down = if gait then w.u < g.duty else true
]=], [=[
			ft.x, ft.z = if gait then gx else hx, if gait then gz else hz
			local a = if s.come then s.come[ft.side] else nil
			if a and not gait then
				ft.x = math.clamp(f.x + f.rx * a[1] + f.bx * a[2], hx - 0.4 * sc, hx + 0.4 * sc)
				ft.z = math.clamp(f.z + f.rz * a[1] + f.bz * a[2], hz - 0.4 * sc, hz + 0.4 * sc)
			elseif a then -- out of the air: the stride begins with the foot where it is seen, not where it ought to be
				ft.ox = math.clamp(f.x + f.rx * a[1] + f.bx * a[2] - gx, -FC.Slack * sc, FC.Slack * sc)
				ft.oz = math.clamp(f.z + f.rz * a[1] + f.bz * a[2] - gz, -FC.Slack * sc, FC.Slack * sc)
				ft.x, ft.z = gx + ft.ox, gz + ft.oz
				ft.ou, ft.ot = math.clamp(a[3], 0, 0.8) - w.up, a[4] - w.toe
			end
			ft.up, ft.toe, ft.step, ft.due, ft.yaw = if a then math.clamp(a[3], 0, 0.8) else 0, if a then a[4] else 0, -1, 0, if gait then f.point else f.face
			ft.down = if gait then w.u < g.duty else true
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Locomotion", hunks = {
{ [=[
		frame = { x = 0, y = 0, z = 0, yaw = 0, point = 0, face = 0, scale = 1, rx = 1, rz = 0, bx = 0, bz = 1, vx = 0, vz = 0, speed = 0, grounded = true, dashing = false, aim = 0, own = 1 },
		gait = { phase = 0, duty = 0.5, swing = 0.2, alongX = 0, alongZ = -1, contact = 1, front = 0.5,
]=], [=[
		frame = { x = 0, y = 0, z = 0, yaw = 0, point = 0, face = 0, scale = 1, rx = 1, rz = 0, bx = 0, bz = 1, vx = 0, vz = 0, speed = 0, grounded = true, dashing = false, aim = 0, own = 1 },
		yield = {}, -- follow-through of each joint (carryOn)
		trail = 1,
		kneeOut = {}, -- how far each leg is turned out of the hip in a crouch (radians)
		gait = { phase = 0, duty = 0.5, swing = 0.2, alongX = 0, alongZ = -1, contact = 1, front = 0.5,
]=] },
{ [=[
-- turn: degrees the foot points away from the hips; weight: 0..1, how far it stands on the ground.
local function plant(pose, side, x, z, up, toe, pel, px, py, pz, w, turn, weight)
	local sg = side == "R" and 1 or -1
]=], [=[
-- turn: degrees the foot points away from the hips; weight: 0..1, how far it stands on the ground.
local function plant(pose, side, x, z, up, toe, pel, px, py, pz, w, turn, weight, low, out, dt)
	local sg = side == "R" and 1 or -1
]=] },
{ [=[
	local dx, dy, dz = x - px - hip.X, -STAND + up - py - hip.Y, z - pz - hip.Z
	dy = math.min(dy, -0.62) -- in a deep crouch the foot has less room to swing under the hip
	local flat = math.sqrt(dx * dx + dz * dz)
	local most = math.sqrt(math.max(0.01, REACH * REACH - dy * dy))
]=], [=[
	local dx, dy, dz = x - px - hip.X, -STAND + up - py - hip.Y, z - pz - hip.Z
	local flat = math.sqrt(dx * dx + dz * dz)
	-- in a deep crouch the foot has less room to swing under the hip; out beside it there is more
	dy = math.min(dy, -lerp(0.62, math.sqrt(math.max(0.02, 0.38 - flat * flat)), low or 0))
	local most = math.sqrt(math.max(0.01, REACH * REACH - dy * dy))
]=] },
{ [=[
	local l = pel:VectorToObjectSpace(Vector3.new(dx + hip.X, dy + hip.Y, dz + hip.Z))
	local hx, hz, k, ax, az = KIN.legIK(sg, l.X, l.Y + LEG.HipY, l.Z, pel, toe)
	-- A bent leg that is carried out to the side turns its shin, and the foot with it: stepping sideways a standing
]=], [=[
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
]=] },
{ [=[
	do
		local shin = pel * CFrame.Angles(math.rad(hx), 0, math.rad(hz)) * CFrame.Angles(math.rad(k), 0, 0)
		local pl = pel.LookVector
]=], [=[
	do
		local shin = leg * CFrame.Angles(math.rad(hx), 0, math.rad(hz)) * CFrame.Angles(math.rad(k), 0, 0)
		local pl = pel.LookVector
]=] },
{ [=[
		local a = shin:Inverse() * CFrame.Angles(0, math.atan2(-pl.X, -pl.Z) + math.rad(turn), 0) * CFrame.Angles(-math.rad(toe), 0, 0)
		local back, rightV, upV = -a.LookVector, a.RightVector, a.UpVector -- Rx * Ry * Rz read back
		if math.abs(back.X) < 0.98 then
			local sx, sy, sz = math.deg(math.atan2(-back.Y, back.Z)), math.deg(math.asin(back.X)), math.deg(math.atan2(-upV.X, rightV.X))
]=], [=[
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
]=] },
{ [=[
		end
	end
	local v = 1 - w
	for i = 1, 3 do
]=], [=[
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
]=] },
{ [=[
		p[1] = p[1] * v + (i == 1 and hx or i == 2 and k or ax) * w
		p[2] = p[2] * v + (i == 3 and ay or 0) * w
		p[3] = p[3] * v + (i == 1 and hz or i == 3 and az or 0) * w
]=], [=[
		p[1] = p[1] * v + (i == 1 and hx or i == 2 and k or ax) * w
		p[2] = p[2] * v + (i == 3 and ay or i == 1 and hipY or 0) * w
		p[3] = p[3] * v + (i == 1 and hz or i == 3 and az or 0) * w
]=] },
{ [=[
end

-- Small things a body does when nothing happens, one at a time, seconds apart. Each adds
]=], [=[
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
]=] },
{ [=[
		FOOT.free(fw)
	end
	st.airArm = approach(st.airArm or 0, grounded and 0 or 1, grounded and 13 or 17, dt) -- the arms float down after the body
	st.down = grounded
]=], [=[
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
]=] },
{ [=[
		g.lift += 0.62 * wade.lift * math.clamp(st.speed / 4, 0, 1)
	end
	local len = g.stride / cadMul * short
	local contact = math.min(len * g.duty, LC.MaxContact * lerp(1, 0.62, sa * sa))
]=], [=[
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
]=] },
{ [=[
	-- the hips open toward the way you travel, the chest stays on target
	local open = SF.open * s * (1 - 0.25 * fa) * w * (f > -0.25 and -1 or 1)
	st.open = approach(st.open or 0, open, 12, dt)
]=], [=[
	-- the hips open toward the way you travel, the chest stays on target
	local open = lerp(SF.open, CR.open, low) * s * (1 - 0.25 * fa) * w * (f > -0.25 and -1 or 1)
	if low > 0 then open -= ((full_.baseYaw or 0) + (full_.baseR and full_.baseR[2] or 0)) * low * w end -- (a guard that stands side-on brings its hips round for the crouch walk; the chest stays)
	st.open = approach(st.open or 0, open, 12, dt)
]=] },
{ [=[
		add(pose, "W", deck.tiltF * 0.55, 0, -deck.tiltR * 0.55, on)
		swayX += deck.hipX / scale * on
]=], [=[
		add(pose, "W", deck.tiltF * 0.55, 0, -deck.tiltR * 0.55, on)
		add(pose, "N", -deck.headF, 0, deck.headR, on) -- the head comes level last
		swayX += deck.hipX / scale * on
]=] },
{ [=[
		local out, hi, fl = deck.arms, deck.high, deck.fling
		add(pose, "RS", 10 * out - 8 * deck.crouch, 0, 38 * out + 26 * hi * out - 42 * math.min(0, fl) + 14 * math.max(0, fl), rArm)
		add(pose, "LS", 10 * out - 8 * deck.crouch, 0, -(38 * out - 26 * hi * out + 42 * math.max(0, fl) - 14 * math.min(0, fl)), lArm)
		add(pose, "RE", 26 * out + 30 * deck.crouch, 0, 0, rArm)
		add(pose, "LE", 26 * out + 30 * deck.crouch, 0, 0, lArm)
	end
]=], [=[
		local out, hi, fl = deck.arms, deck.high, deck.fling
		-- the arm on the high side goes up with a bent elbow, the other hangs low and long; on the steepest deck it is the other way round: down for the planks
		local downR, downL = deck.downR, deck.downL
		add(pose, "RS", (10 + 16 * hi) * out * (1 - downR) - 8 * deck.crouch + 12 * downR, 0, (38 * out + 44 * hi * out) * (1 - downR) + 44 * downR + 30 * downL - 42 * math.min(0, fl) + 14 * math.max(0, fl), rArm)
		add(pose, "LS", (10 - 16 * hi) * out * (1 - downL) - 8 * deck.crouch + 12 * downL, 0, -((38 * out - 44 * hi * out) * (1 - downL) + 44 * downL + 30 * downR + 42 * math.max(0, fl) - 14 * math.min(0, fl)), lArm)
		add(pose, "RE", (30 + 24 * hi) * out * (1 - downR) + 30 * deck.crouch, 0, 0, rArm)
		add(pose, "LE", (30 - 24 * hi) * out * (1 - downL) + 30 * deck.crouch, 0, 0, lArm)
	end
]=] },
{ [=[
	add(pose, "N", 0, 0, 1.4 * shift, idle)
	local glance = math.sin(tm * 0.37) * 0.6 + math.sin(tm * 0.13 + 2.1) * 0.4
]=], [=[
	add(pose, "N", 0, 0, 1.4 * shift, idle)
	-- a living body never stands quite still: its weight goes round over the feet, the arms hang in slow rings of their own, the eyes wander
	-- (rings, because something on a ring has no turning point where it stops)
	local RING = ID.ring
	add(pose, "W", RING.chest * math.cos(tm * 1.07), 0, RING.chest * math.sin(tm * 1.07), idle)
	add(pose, "N", RING.head * math.sin(tm * 0.83), 0, RING.head * math.cos(tm * 0.83), idle)
	add(pose, "RS", RING.arm * math.sin(tm * 0.91), 0, RING.arm * math.cos(tm * 0.91), idle * rArm)
	add(pose, "LS", RING.arm * math.cos(tm * 1.19), 0, RING.arm * math.sin(tm * 1.19), idle * lArm)
	local glance = math.sin(tm * 0.37) * 0.6 + math.sin(tm * 0.13 + 2.1) * 0.4
]=] },
{ [=[
	addPose(pose, LAND_HARD, lh)
	add(pose, "R", -16 * dip, 0, 0, 1)
	add(pose, "W", -12 * dip - 0.5 * math.clamp(fw.dipV, -8, 8), 0, 0, 1)
	add(pose, "RS", 14 * dip, 0, 26 * dip, armed == "none" and 1 or 0.25)
]=], [=[
	addPose(pose, LAND_HARD, lh)
	st.fold = approach(st.fold or 0, dip, 15, dt) -- the knees first, then the back
	add(pose, "R", -8 * dip - 8 * st.fold, 0, 0, 1)
	add(pose, "W", -12 * st.fold - 0.5 * math.clamp(fw.dipV, -8, 8), 0, 0, 1)
	add(pose, "RS", 14 * dip, 0, 26 * dip, armed == "none" and 1 or 0.25)
]=] },
{ [=[
	end

	sink += dip + 0.55 * lh
	if full_.skirt then sink *= L.Skirt.Sink end -- legs that may not bend cannot let the hips down
]=], [=[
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
]=] },
{ [=[
	-- feet on the ground: solved from where they stand -------------------------------
	local own = (1 - full) * (spots and 1 or 1 - (st.dashKind and dw or 0)) * (1 - smooth(a * 1.3))
	if rising then own = math.max(own, smooth((1 - full) * 2.2)) end -- the feet find the ground before the body is all the way up
]=], [=[
	-- feet on the ground: solved from where they stand -------------------------------
	if grounded and (a < 0.03 or full > 0.5) then fw.come = nil end
	local own = (1 - full) * (spots and 1 or 1 - (st.dashKind and dw or 0)) * (if grounded and fw.come then 1 else 1 - smooth(a * 1.3)) -- (landing, the feet go on from where the air left them)
	if rising then own = math.max(own, smooth((1 - full) * 2.2)) end -- the feet find the ground before the body is all the way up
]=] },
{ [=[
			if deck then half += deck.wide * 0.7 * sg end
			wish.x, wish.z, wish.up, wish.toe, wish.u, wish.ahead = half * cy + alongX * ahead, -half * sy + alongZ * ahead, up, toe, u, ahead
]=], [=[
			if deck then half += deck.wide * 0.7 * sg end
			if low > 0 then half += low * (CR.wide + CR.round * math.sin(math.pi * math.clamp((u - duty) / (1 - duty), 0, 1))) * sg end
			wish.x, wish.z, wish.up, wish.toe, wish.u, wish.ahead = half * cy + alongX * ahead, -half * sy + alongZ * ahead, up, toe, u, ahead
]=] },
{ [=[
				wish.homeX += deck.wide * sg + deck.stepX * (deck.stepX * sg > 0 and 1 or 0.55) + deck.splitX * lead
				wish.homeZ += deck.stepZ + deck.splitZ * lead
				wish.x += deck.stepX * 0.6
]=], [=[
				wish.homeX += deck.wide * sg + deck.stepX * (deck.stepX * sg > 0 and 1 or 0.55) + deck.splitX * lead
				wish.homeZ += deck.stepZ + deck.splitZ * lead + (if sg > 0 then deck.downR else deck.downL) * deck.kneel -- (on the steepest deck the foot above is drawn back, room for the knee)
				wish.x += deck.stepX * 0.6
]=] },
{ [=[
			local away = math.clamp(wrapDeg(math.deg(turn) - r[2] * up_ - base), -LC.Feet.Turn, LC.Feet.Turn)
			plant(pose, side, x, z, rise, tilt, pel, swayX, py, swayZ, own, spots and 0 or away, spots and 1 or ft.load)
			if deck then pose[side .. "A"][3] += math.deg(math.atan(deck.sideR)) * own * (1 - math.clamp(ft.up * 2, 0, 1)) end -- the sole lies on the slanting plank
]=], [=[
			local away = math.clamp(wrapDeg(math.deg(turn) - r[2] * up_ - base), -LC.Feet.Turn, LC.Feet.Turn)
			plant(pose, side, x, z, rise, tilt, pel, swayX, py, swayZ, own, spots and 0 or away, spots and 1 or ft.load, if deck then math.max(low, deck.reach) else low, st.kneeOut, dt) -- (on a deck too steep to stand the legs fold as in a crouch)
			if deck then pose[side .. "A"][3] += math.deg(math.atan(deck.sideR)) * own * (1 - math.clamp(ft.up * 2, 0, 1)) end -- the sole lies on the slanting plank
]=] },
{ [=[
	end
	-- head stabilisation: the neck takes back a share of what the body below it does
	local r, wst = pose.R, pose.W
	-- angles are wrapped first: a whole turn (roll, flip) ends at 360, which is no lean at all,
]=], [=[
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
]=] },
{ [=[

	weightsOut.move = math.max(move, dw)
	weightsOut.travel = math.max(going, st.air) -- also off the ground: a carried weapon stays carried
	weightsOut.run = run
]=], [=[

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
]=] }
} })
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local BACKUP = "CrouchInstallBackup"
local function log(line) table.insert(report, line) print("[Crouch] " .. line) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
-- how often a piece is in a script: 0, 1 or 2 (more than once)
local function times(src, piece)
	local at = string.find(src, piece, 1, true)
	if not at then return 0 end
	return string.find(src, piece, at + 1, true) and 2 or 1, at
end

assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
assert(not RunService:IsRunning(), "Stop the play test first: this changes the place itself")
local back = MODE == "undo"
local planned, wrong, there, todo = {}, 0, 0, 0
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	if not (s and s:IsA("LuaSourceContainer")) then
		wrong += 1
		log("MISSING script " .. p.path)
		continue
	end
	local src, done = string.gsub(s.Source, "\r\n", "\n"), 0
	for i = 1, #p.hunks do
		local h = p.hunks[back and #p.hunks + 1 - i or i]
		local o = 0 -- a place with two forms (another installer writes the second): the one that stands here counts
		if h[3] and times(src, h[1]) == 0 and times(src, h[2]) == 0 then o = 2 end
		local from, to = h[o + (back and 2 or 1)], h[o + (back and 1 or 2)]
		local n, at = times(src, from)
		if #to > #from and string.find(to, from, 1, true) and times(src, to) == 1 then -- (the new lines stand around the old ones)
			there += 1
		elseif n == 1 then
			src = string.sub(src, 1, at - 1) .. to .. string.sub(src, at + #from)
			done += 1
		elseif n == 0 and times(src, to) == 1 then
			there += 1
		else
			wrong += 1
			log(("DOES NOT FIT: %s, place %d (found %d times): %s"):format(p.path, i, n, string.sub(from, 1, 160)))
		end
	end
	todo += done
	if done > 0 then table.insert(planned, { script = s, source = src, path = p.path, places = done }) end
end
for _, n in ipairs(NEW) do
	if not find(string.match(n.path, "^(.*)%.[^%.]+$")) then
		wrong += 1
		log("MISSING place for " .. n.path)
	end
end
log(("%s: %d places to change in %d scripts, %d already done, %d don't fit, %d modules of its own"):format(MODE, todo, #planned, there, wrong, #NEW))
--COUNT--
if MODE == "check" or wrong > 0 then
	log(wrong > 0 and "STOPPED, nothing was changed" or "everything fits, nothing was changed")
	return table.concat(report, "\n")
end

--BEFORE--
local backup = ServerStorage:FindFirstChild(BACKUP)
if not back then
	if not backup then
		backup = Instance.new("Folder")
		backup.Name = BACKUP
		backup.Parent = ServerStorage
	end
	for _, p in ipairs(planned) do
		if not backup:FindFirstChild(p.path) then
			local copy = p.script:Clone()
			copy.Name = p.path
			if copy:IsA("BaseScript") then copy.Disabled = true end
			copy.Parent = backup
		end
	end
	for _, n in ipairs(NEW) do
		local parentPath, name = string.match(n.path, "^(.*)%.([^%.]+)$")
		local parent = find(parentPath)
		local s = parent:FindFirstChild(name)
		if not s then
			s = Instance.new("ModuleScript")
			s.Name = name
			s.Parent = parent
		end
		s.Source = n.source
	end
end
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("%s: %d places (%d characters)"):format(p.path, p.places, #p.source))
end
if back then -- its own modules last: nobody asks for them any more
	for i = #NEW, 1, -1 do
		local s = find(NEW[i].path)
		if s then s:Destroy() end
	end
end
-- read again what was written
for _, p in ipairs(planned) do assert(p.script.Source == p.source, "not written whole: " .. p.path) end
for _, n in ipairs(NEW) do
	local s = find(n.path)
	assert(back and not s or not back and s and s.Source == n.source, "not written whole: " .. n.path)
end
--AFTER--
log(back and "taken out again" or "installed and read back; play it before you save")
return table.concat(report, "\n")

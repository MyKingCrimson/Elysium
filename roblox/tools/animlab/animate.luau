-- The animator: turns every move of every moveset into finished motion and writes
-- combat/clipbank/<Moveset>.lua. Run it with bank.py after changing a moveset.
--
-- A moveset gives the key poses (wind-up, strike, follow-through) and the frame data.
-- Clips.bake blends those with every joint starting and stopping together. Here the
-- same poses are re-timed the way a body really moves, and nothing about the fight
-- changes: startup, active and recovery frames, lunge and the contact pose all stay.
--   * the hips lead, then the waist, shoulder, elbow and wrist: a whip, not a hinge
--   * the wind-up keeps settling back until the hips start to turn: no frozen hold
--   * the cut accelerates through the active frames and carries on past them
--   * the return to guard is one arc that slightly passes the guard and settles
--   * the feet stand in the world: the front foot steps and lands with the blow, the
--     back foot pushes off its toes and is drawn up in the recovery (two-bone leg IK)
--   * the pelvis sinks into the step and rises out of it, the head stays on the enemy
--   * thrusts run down the weapon's own line, cuts lead with the edge, points stay off the floor
-- With ARGS[2] = "master" or "adept" it makes those versions (combat/clipbank/<grade>): the same
-- blows, with the leaps, deep lunges and bends that master.luau asks for.
--!nocheck
local R_ = function(n) return require({ __mod = n }) end
local KIN, CLIPS, MOVESETS, WEAPONS, ACFG = R_("Kinematics"), R_("Clips"), R_("Movesets"), R_("WeaponData"), R_("AnimConfig")
local K = ACFG.Keying
local RIG = KIN.stockRig(1)
local V3 = Vector3.new
local GROUND = -K.FloorDepth + KIN.Leg.Ankle -- height of a standing ankle
local ONLY = ARGS[1]
local MASTER = ARGS[2] == "master" or ARGS[2] == "adept"

local JOINTS = { "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }
local function clampn(x, a, b) return math.clamp(x, a, b) end
local function smooth(t) t = clampn(t, 0, 1) return t * t * (3 - 2 * t) end
local function round(x) return math.floor(x + 0.5) end

-- Tuning. off = frames each part of the body is ahead (-) or behind (+) of the blow.
local OFF = {
	R = { wind = -1.5, go = -2.0, hit = -0.7, follow = 1, back = 0.0, home = 0.78 },
	W = { wind = -0.8, go = -0.9, hit = -0.3, follow = 2, back = 0.05, home = 0.84 },
	S = { wind = 0, go = 0, hit = 0, follow = 3, back = 0.11, home = 0.9 },
	E = { wind = 0.4, go = 0.4, hit = 0, follow = 3.5, back = 0.09, home = 0.92 },
	H = { wind = 1, go = 0.8, hit = 0.25, follow = 5, back = 0.13, home = 0.95 },
	F = { wind = 1.2, go = -0.5, hit = 0.8, follow = 5, back = 0.04, home = 0.92 }, -- the free arm
}
local HEADPITCH, HEADTURN = 0.62, 0.8 -- share of the body's tilt and turn the neck takes back
local SHIFT = 0.35 -- share of the waist's twist that belongs to the hips
local REACH = KIN.Leg.Thigh + KIN.Leg.Shin - 0.05

-- monotone cubic through (t, v): never overshoots a key, no corner in the speed
local function curve(pts)
	table.sort(pts, function(a, b) return a[1] < b[1] end)
	local p = {}
	for _, q in ipairs(pts) do
		if #p > 0 and q[1] - p[#p][1] < 0.05 then p[#p][2] = q[2] else table.insert(p, { q[1], q[2] }) end
	end
	local n = #p
	if n == 1 then return function() return p[1][2] end end
	local h, d, m = {}, {}, {}
	for i = 1, n - 1 do h[i] = p[i + 1][1] - p[i][1] d[i] = (p[i + 1][2] - p[i][2]) / h[i] end
	m[1], m[n] = 0, 0
	for i = 2, n - 1 do
		if d[i - 1] * d[i] <= 0 then m[i] = 0 else
			local w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
			m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
		end
	end
	return function(t)
		if t <= p[1][1] then return p[1][2] end
		if t >= p[n][1] then return p[n][2] end
		local i = 1
		while t > p[i + 1][1] do i += 1 end
		local u = (t - p[i][1]) / h[i]
		local u2, u3 = u * u, u * u * u
		return (2 * u3 - 3 * u2 + 1) * p[i][2] + (u3 - 2 * u2 + u) * h[i] * m[i] + (3 * u2 - 2 * u3) * p[i + 1][2] + (u3 - u2) * h[i] * m[i + 1]
	end
end

local function comp(pose, key, c) local v = pose[key] return v and v[c] or 0 end
local function ankleOf(pose, key) return KIN.part(RIG, pose, key) * V3(0, 0.1, 0) end

-- take: { shift = frames the blow is held back, lead = how far the hips run ahead, arc = solve the cut as one plane }
local function animate(name, wdef, set, move, take)
	local old = CLIPS.bake(move, set.Guard, wdef)
	local guard = set.Guard or {}
	local su, ac, re = move.f[1], move.f[2], move.f[3]
	local len = su + ac + re
	local hitAt = su + math.max(1, round(ac * K.HitAt))
	local windAt = math.max(2, round(su * K.WindAt))
	local function at(f)
		local o = {}
		for k, v in pairs((CLIPS.sample(old, f, {}))) do o[k] = { v[1], v[2], v[3] } end
		return o
	end
	local pW, pH, pF = at(windAt), at(hitAt), at(su + ac + K.FollowFrames)
	local left = move.src == "L"
	local strike = move.type == "strike"
	local heavy = clampn((su - 10) / 20, 0, 1) -- 0 for a quick light, 1 for a long heavy
	local lead = (1 + heavy * 0.7) * take.lead
	local air = move.kind == "air"
	local kick = ({ RFoot = "R", RKnee = "R", LFoot = "L", LKnee = "L" })[move.src or ""]
	local spun = move.spin and move.spin ~= 0
	local ma = MASTER and Master(set, move, ARGS[2]) or nil
	local role = { R = "R", W = "W", N = "W" }
	for _, s in ipairs({ "R", "L" }) do
		local main = (s == "L") == left
		role[s .. "S"], role[s .. "E"], role[s .. "W"] = main and "S" or "F", main and "E" or "F", main and "H" or "F"
	end
	if strike and not (move.src == "Butt" or move.src == nil) then for _, k in ipairs({ "RW", "LW" }) do role[k] = "E" end end

	local keyed = {} -- extra keys of the move, as frames
	for _, p in ipairs(move.pre or {}) do table.insert(keyed, { f = math.max(1, round(windAt * p.at)), pose = p.pose }) end
	local posts = {}
	local lastPost = su + ac + K.FollowFrames
	local shown = {}
	for _, p in ipairs(ma and ma.post or {}) do -- names only what it moves: the rest stands on guard
		local pose = {}
		for k, v in pairs(guard) do pose[k] = v end
		for k, v in pairs(p.pose) do pose[k] = v end
		table.insert(shown, { at = p.at, pose = pose })
	end
	for _, p in ipairs(#shown > 0 and shown or move.post or {}) do
		local f = su + ac + math.max(K.FollowFrames + 1, round(re * p.at))
		if f > lastPost and f < len - 2 then table.insert(posts, { f = f, pose = p.pose }) lastPost = f end
	end

	local tracks = {}
	for _, key in ipairs({ "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW" }) do
		local o = OFF[role[key]]
		local tr = {}
		for c = 1, 3 do
			local g, w, h, fo = comp(guard, key, c), comp(pW, key, c), comp(pH, key, c), comp(pF, key, c)
			-- a master's body and free arm coil further and are thrown further than the weapon needs
			if ma and (key == "R" or key == "W" or role[key] == "F") then
				local far = role[key] == "F" and 46 or key == "W" and 24 or 14
				w += clampn((w - g) * ma.push * take.push, -far, far)
				fo += clampn(((fo - g) * 0.6 + (fo - h)) * ma.push * take.push, -far, far)
				if key == "W" and c == 1 then w += ma.arch * take.push fo -= ma.arch * 0.6 * take.push end
			end
			local pts = { { 0, g } }
			for _, p in ipairs(keyed) do table.insert(pts, { p.f, comp(p.pose, key, c) }) end
			local tw = clampn(windAt + 1 + heavy * 3 + o.wind * lead, 2, su - 3)
			-- the coil keeps drawing back until this part of the body lets go
			local go = math.max(tw + 1, su - 0.6 + take.shift + o.go * lead)
			table.insert(pts, { tw, w - (w - g) * 0.07 })
			table.insert(pts, { go, w })
			local hit = math.min(hitAt + take.shift + o.hit * lead, su + ac + 0.5)
			table.insert(pts, { hit, h })
			-- through the target and beyond: the follow pose is passed at speed, then runs out
			local tf = su + ac + take.shift * 0.5 + 0.5 + o.follow * (0.8 + heavy * 0.4)
			table.insert(pts, { tf, fo + (fo - h) * 0.12 })
			local from = math.max(tf + 1, su + ac + re * (0.26 + o.back))
			local lastV = fo + (fo - h) * 0.03
			for i, p in ipairs(posts) do
				local pf = p.f + math.max(-1, o.follow * 0.5 - 1)
				if pf > tf + 1 then
					lastV = comp(p.pose, key, c)
					table.insert(pts, { pf, lastV })
					if pf + 2 > from then from = pf + 1.5 end
				end
			end
			if from < len - 6 then table.insert(pts, { from, lastV }) end
			-- home: a touch past the guard, then settled
			local home = su + ac + re * o.home
			if home > from + 2 and home < len - 1.5 then
				table.insert(pts, { home, g + clampn((g - lastV) * 0.05, -4, 4) })
			end
			table.insert(pts, { len, g })
			tr[c] = curve(pts)
		end
		tracks[key] = tr
	end

	-- turn of the whole body: spins, or the shoulder brought in behind the blow
	local yawAt
	if move.spin and move.spin ~= 0 then
		local from = move.spinFrom and round(su * move.spinFrom) or (su - 2)
		from = math.max(2, from - 2)
		local full = move.spin % 360 == 0
		local pts = { { 0, 0 }, { from, -math.sign(move.spin) * 7 }, { su + ac + 3, move.spin * (full and 1.02 or 1) } }
		table.insert(pts, { su + ac + re * 0.5, move.spin })
		table.insert(pts, { len, full and move.spin or 0 })
		yawAt = curve(pts)
	else
		local aim = old.fix.aim or 0
		yawAt = curve({ { 0, 0 }, { su * 0.35, -aim * 0.12 }, { su + 0.5, aim }, { su + ac + 3, aim }, { len - re * 0.12, 0 }, { len, 0 } })
	end

	-- the lunge, exactly the studs and frames the fight uses
	local function moved(f) return CLIPS.track(old.move, f) end

	local step = 0.5
	local N = len / step
	local F = {} -- F[i] = pose at frame i * step
	for i = 0, N do
		local f = i * step
		local p = { yaw = yawAt(f) }
		for key, tr in pairs(tracks) do p[key] = { tr[1](f), tr[2](f), tr[3](f) } end
		-- part of the twist comes from the hips
		if not spun then
			local extra = (p.W[2] - comp(guard, "W", 2)) * SHIFT
			p.R[2] += extra
			p.W[2] -= extra
		end
		F[i] = p
	end

	-- legs --------------------------------------------------------------------
	local legTr = {}
	local function authored(key)
		local tr = {}
		for c = 1, 3 do
			local g, w, h, fo = comp(guard, key, c), comp(pW, key, c), comp(pH, key, c), comp(pF, key, c)
			local isKnee = string.sub(key, 2) ~= "H"
			local pts = { { 0, g }, { windAt - 1, w }, { su - 1.6 + (isKnee and 0.4 or -0.6), w }, { hitAt, h }, { su + ac + 2, fo } }
			for _, p in ipairs(posts) do table.insert(pts, { p.f, comp(p.pose, key, c) }) end
			if #posts == 0 then table.insert(pts, { su + ac + re * 0.25, fo }) end
			table.insert(pts, { len, g })
			tr[c] = curve(pts)
		end
		return tr
	end
	for _, s in ipairs({ "R", "L" }) do for _, j in ipairs({ "H", "K", "A" }) do legTr[s .. j] = authored(s .. j) end end
	-- the leap: up in the wind-up, down with the blow. A turn or a kick is taken in the air
	local jump, aloft = {}, {}
	local off_, on_ = math.max(2, su * 0.32), su + 0.4
	if spun then off_, on_ = math.max(2, su - 7), su + ac + 2 elseif kick then off_, on_ = su * 0.35, su + ac + 3 end
	local leap = ma and not air and ma.leap or 0
	if leap > 0 then
		if spun then leap = clampn(leap, 0.5, 0.9) elseif kick then leap = math.min(leap, 1.3) end
		leap = math.min(leap, 196 * ((on_ - off_) / 60) ^ 2 / 8 * 1.5) -- hardly higher than gravity would bring back in time
	end
	local hopA, hopB = su + ac + re * 0.42, su + ac + re * 0.86
	for i = 0, N do
		local f = i * step
		local u, v = clampn((f - off_) / (on_ - off_), 0, 1), clampn((f - hopA) / (hopB - hopA), 0, 1)
		aloft[i] = math.max(leap > 0.1 and smooth(u / 0.3) * smooth((1 - u) / 0.45) or 0, smooth(v / 0.3) * smooth((1 - v) / 0.3) * (ma and ma.hop > 0 and 0.8 or 0))
		jump[i] = leap * (1 - math.abs(2 * u - 1) ^ 2.4) + -- he hangs a moment longer than he should
			(ma and not air and ma.hop or 0) * 4 * v * (1 - v)
	end
	local drop = {}
	local function oldLift(pose) -- how far a pose must sink for its lower foot to stand
		local low = math.huge
		for _, k in ipairs({ "RA", "LA" }) do low = math.min(low, ankleOf(pose, k).Y) end
		return math.max(0, low - GROUND)
	end
	local g0 = oldLift(guard)
	if air then
		for i = 0, N do
			local f = i * step
			for key, tr in pairs(legTr) do F[i][key] = { tr[1](f), tr[2](f), tr[3](f) } end
			drop[i] = 0
		end
		-- the clip of a falling blow lands: its last frames stand like the guard does
		for i = 0, N do drop[i] = g0 * (1 - smooth(i * step / su) + smooth((i * step - su - ac) / re)) end
	else
		local lunge = moved(len)
		local top = math.max(moved(su + ac), lunge)
		local dW, dH = oldLift(pW), oldLift(pH)
		local sinkHit = clampn(math.max(dH, g0 + 0.12 + 0.05 * math.min(top, 5) + 0.12 * heavy), 0, 0.95)
		if ma then sinkHit = clampn(sinkHit + ma.deep, 0, 1.12) end
		local sinkWind = clampn(math.max(dW * 0.8, g0 + 0.07 + 0.14 * heavy), 0, 0.8)
		local dropAt = curve({ { 0, g0 }, { windAt, sinkWind }, { su - 1.5, sinkWind + 0.03 }, { hitAt + 0.5, sinkHit }, { su + ac + 4, sinkHit * 0.94 },
			{ su + ac + re * 0.3, sinkHit * 0.86 }, { su + ac + re * 0.82, math.max(0, g0 - 0.04) }, { len, g0 } })
		-- where the feet stand: guard, blow, guard again (world: the lunge moves the body, not a planted foot)
		local plan = {}
		for si, s in ipairs({ "R", "L" }) do
			local gp, hp = ankleOf(guard, s .. "A"), ankleOf(pH, s .. "A")
			plan[s] = { g = V3(gp.X, 0, gp.Z), h = V3(hp.X, 0, hp.Z) }
		end
		if ma then
			local mid = (plan.R.h.Z + plan.L.h.Z) / 2
			for _, p in pairs(plan) do p.h = V3(p.h.X * (1 + (ma.wide - 1) * 0.4), 0, mid + (p.h.Z - mid) * ma.wide) end
		end
		local front = plan.R.h.Z <= plan.L.h.Z and "R" or "L"
		if kick then front = kick end
		if leap > 0.1 then -- crouch, spring, and the landing swallows the fall
			dropAt = curve({ { 0, g0 }, { off_ - 0.5, clampn(g0 + 0.2 + leap * 0.12, 0, 0.8) }, { off_ + (on_ - off_) * 0.4, g0 }, { on_ - 1, sinkHit * 0.55 }, { on_ + 2.5, sinkHit },
				{ su + ac + re * 0.24, sinkHit * 0.94 }, { su + ac + re * 0.82, math.max(0, g0 - 0.04) }, { len, g0 } })
		end
		for i = 0, N do drop[i] = dropAt(i * step) - jump[i] end
		for s, p in pairs(plan) do
			local isFront = s == front
			local steps
			local land = p.h - V3(0, 0, moved(hitAt)) -- where the blow's stance puts it in the world
			local home = p.g - V3(0, 0, lunge)
			if isFront then
				local d = (land - p.g).Magnitude
				local off = leap > 0.1 and off_ or math.max(windAt - 2, su * 0.45)
				steps = { { off, leap > 0.1 and on_ or hitAt - 0.6, land, d > 0.12 and clampn(0.16 + d * 0.12, 0, 0.6) or 0 },
					{ su + ac + re * 0.5, su + ac + re * 0.84, home, (home - land).Magnitude > 0.12 and 0.2 or 0 } }
			else
				-- the back foot stays, is pulled when the body has gone too far, and is drawn up after
				steps = { { su + ac + re * 0.2, su + ac + re * 0.56, home, clampn(0.1 + (home - p.g).Magnitude * 0.12, 0, 0.42) } }
				if leap > 0.1 then table.insert(steps, 1, { off_, on_, land, 0.1 }) end
			end
			for i = 0, N do
				local f = i * step
				local pos, up = p.g, 0
				for _, st in ipairs(steps) do
					if f >= st[1] then
						local u = clampn((f - st[1]) / math.max(st[2] - st[1], 1), 0, 1)
						local e = u * u * (3 - 2 * u)
						pos = pos:Lerp(st[3], e)
						up = math.max(up, st[4] * math.sin(math.pi * math.min(1, u ^ 0.8)))
					end
				end
				local pose = F[i]
				local rel = V3(pos.X, 0, pos.Z + moved(f)) -- the body has gone forward: the foot falls behind (+Z)
				if spun then
					-- turning on the balls of the feet: the stance goes round with the hips, each foot lifting in turn
					local u = clampn((yawAt(f) / move.spin), 0, 1)
					local stand = p.g:Lerp(p.h, smooth((f - su + 3) / 5) * (1 - smooth((f - su - ac - re * 0.3) / (re * 0.5))))
					rel = CFrame.Angles(0, math.rad(pose.yaw), 0) * stand
					up = (u > 0.02 and u < 0.98) and 0.16 * math.max(0, math.sin(u * math.pi * 4 + (s == "R" and 0 or math.pi))) or 0
				end
				local pel = KIN.part(RIG, { R = pose.R, yaw = pose.yaw, drop = drop[i] }, "R")
				local hip = pel * V3((s == "R" and 1 or -1) * KIN.Leg.HipX, KIN.Leg.HipY, 0)
				-- flat reach the leg has at this height
				local h = hip.Y - GROUND
				local toe = 0
				local flat = V3(rel.X - hip.X, 0, rel.Z - hip.Z)
				local max = math.sqrt(math.max(0.01, REACH * REACH - h * h))
				if flat.Magnitude > max and not isFront or flat.Magnitude > max * 1.0 then
					-- up on the toes first (the ankle rises), then the foot is dragged along
					local raise = isFront and 0.12 or 0.42
					local need = clampn((flat.Magnitude - max) / 0.9, 0, 1) * raise
					local h2 = h - need
					max = math.sqrt(math.max(0.01, REACH * REACH - h2 * h2))
					up = math.max(up, need)
					toe = math.deg(math.asin(clampn(need / 0.55, 0, 0.9)))
					if flat.Magnitude > max then flat = flat.Unit * max end
				end
				if up > 0 and toe == 0 then toe = up * 38 * (isFront and (f < hitAt and 0.4 or 1) or 1) end
				local target = V3(hip.X + flat.X, GROUND + up, hip.Z + flat.Z)
				if aloft[i] > 0 then -- off the ground the legs take their own shape
					local w = aloft[i]
					local a = AIRLEGS[leap > 0.1 and f < on_ and ma.legs or "tuck"][isFront and 1 or 2]
					local mul = f < on_ and 1 or 0.4
					local p = ankleOf({ R = pose.R, yaw = pose.yaw, drop = drop[i], [s .. "H"] = { a[1] * mul, 0, 0 }, [s .. "K"] = { a[2] * mul, 0, 0 } }, s .. "A")
					target = target:Lerp(V3(p.X, math.max(p.Y, GROUND), p.Z), w)
					toe += (26 - toe) * w
				end
				if kick == s then
					for _, j in ipairs({ "H", "K", "A" }) do local tr = legTr[s .. j] pose[s .. j] = { tr[1](f), tr[2](f), tr[3](f) } end
				else
					local l = pel:PointToObjectSpace(target)
					local hx, hz, k, ax, az = KIN.legIK(s == "R" and 1 or -1, l.X, l.Y, l.Z, pel, toe)
					pose[s .. "H"], pose[s .. "K"], pose[s .. "A"] = { hx, 0, hz }, { k, 0, 0 }, { ax, 0, az }
				end
			end
		end
	end

	-- the weapon ---------------------------------------------------------------
	local w = (left and wdef.OffHand and wdef.OffHand.Weapon) or wdef
	local arm = left and "L" or "R"
	local S, E, H = arm .. "S", arm .. "E", arm .. "W"
	local function world(i) return V3(0, -drop[i], -moved(i * step)) end
	local function blade(i, roll)
		local p = F[i]
		p.drop = nil
		return KIN.blade(RIG, p, w, arm, roll or 0)
	end
	local armed = not strike and (move.src == nil or move.src == "R" or left or move.src == "Butt")
	-- Gauss-Newton on the arm: err(i) returns a list of numbers to bring to zero
	local VARS = { { S, 1, 1 }, { S, 2, 1.6 }, { S, 3, 1 }, { E, 1, 1 }, { H, 1, 0.6 }, { H, 2, 1 } }
	local function solve(i, err, ref, iters)
		local p = F[i]
		local x, x0 = {}, {}
		for v, d in ipairs(VARS) do x[v] = p[d[1]][d[2]] x0[v] = ref and ref[v] or x[v] end
		local function set_() for v, d in ipairs(VARS) do p[d[1]][d[2]] = x[v] end end
		local function resid()
			set_()
			local r = err(i)
			for v, d in ipairs(VARS) do table.insert(r, (x[v] - x0[v]) * 0.004 * d[3]) end
			table.insert(r, math.max(0, -x[4]) * 0.2)
			table.insert(r, math.max(0, x[4] - 150) * 0.2)
			return r
		end
		for _ = 1, iters or 12 do
			local r = resid()
			local J = {}
			for v in ipairs(VARS) do
				x[v] += 0.5
				local r2 = resid()
				x[v] -= 0.5
				J[v] = {}
				for k = 1, #r do J[v][k] = (r2[k] - r[k]) / 0.5 end
			end
			local n = #VARS
			local M = {}
			for a = 1, n do
				M[a] = {}
				for b = 1, n do local s = 0 for k = 1, #r do s += J[a][k] * J[b][k] end M[a][b] = s end
				M[a][a] += 1e-5
				local s = 0
				for k = 1, #r do s += J[a][k] * r[k] end
				M[a][n + 1] = -s
			end
			for a = 1, n do
				local q = a
				for b = a + 1, n do if math.abs(M[b][a]) > math.abs(M[q][a]) then q = b end end
				M[a], M[q] = M[q], M[a]
				for b = 1, n do
					if b ~= a then local m = M[b][a] / M[a][a] for c = a, n + 1 do M[b][c] -= m * M[a][c] end end
				end
			end
			local big = 0
			-- take the step, or as much of it as still helps
			local was, from = 0, table.clone(x)
			for k = 1, #r do was += r[k] * r[k] end
			local size = 1
			for try = 1, 4 do
				big = 0
				for a = 1, n do local dx = clampn(M[a][n + 1] / M[a][a], -25, 25) * size x[a] = from[a] + dx big = math.max(big, math.abs(dx)) end
				local now = 0
				for _, v in ipairs(resid()) do now += v * v end
				if now <= was then break end
				if try == 4 then for a = 1, n do x[a] = from[a] end big = 0 end
				size *= 0.4
			end
			if big < 0.02 then break end
		end
		set_()
		return x
	end
	-- apply err on frames a..b (weight ramps outside), then spread the change over the neighbours
	local function fix(a, b, err, spread)
		local before = {}
		for i = 0, N do before[i] = {} for v, d in ipairs(VARS) do before[i][v] = F[i][d[1]][d[2]] end end
		local delta = {}
		for i = 0, N do delta[i] = { 0, 0, 0, 0, 0, 0 } end
		local prev
		local mid = clampn(round(hitAt / step), a, b)
		local function go(i)
			local ref
			if prev then ref = {} for v in ipairs(VARS) do ref[v] = before[i][v] + prev[v] end for v, d in ipairs(VARS) do F[i][d[1]][d[2]] = ref[v] end end
			local x = solve(i, err, nil)
			prev = {}
			for v in ipairs(VARS) do prev[v] = x[v] - before[i][v] delta[i][v] = prev[v] end
		end
		prev = nil
		for i = mid, b do go(i) end
		prev = {}
		for v in ipairs(VARS) do prev[v] = delta[mid][v] end
		for i = mid - 1, a, -1 do go(i) end
		local n = math.max(1, round((spread or 5) / step))
		for i = 0, N do
			local q
			if i < a then q = smooth(1 - (a - i) / math.min(n * 1.4, a + 0.01)) for v in ipairs(VARS) do delta[i][v] = delta[a][v] * q end
			elseif i > b then q = smooth(1 - (i - b) / math.min(n * 2.4, N - b + 0.01)) for v in ipairs(VARS) do delta[i][v] = delta[b][v] * q end end
			for v, d in ipairs(VARS) do F[i][d[1]][d[2]] = before[i][v] + delta[i][v] end
		end
	end
	local hi = round(hitAt / step)
	if armed and old.type == "thrust" and w.EdgeMode then
		local sgn = move.src == "Butt" and -1 or 1
		-- the line: the weapon as it stands at the contact, level enough to hit what is in front
		local op = pH op.yaw = CLIPS.track(old.yaw, hitAt)
		local ob = KIN.blade(RIG, op, w, arm, 0)
		local line = ob.axis * sgn
		local oshift = V3(0, -CLIPS.track(old.drop, hitAt), -moved(hitAt))
		local through = ob.grip.Position + oshift
		op.yaw = nil
		if not air then line = V3(line.X * 0.6, clampn(line.Y, -0.3, 0.3), line.Z).Unit end
		-- the hand comes to the old contact point; the lowered body is made up for by the arm
		fix(round((su - 2) / step), round((su + ac + 1) / step), function(i)
			local b = blade(i)
			local ax = b.axis * sgn
			local hand = b.grip.Position + world(i)
			local rel = hand - through
			local offl = rel - line * rel:Dot(line)
			local f = i * step
			local ww = 0.35 + 0.65 * smooth((f - su + 2) / 2)
			local c = ax:Cross(line)
			return { c.X * 3, c.Y * 3, c.Z * 3, (ax:Dot(line) < 0) and 3 or 0, offl.X * ww, offl.Y * ww, offl.Z * ww }
		end, 5)
	end
	-- a cut is one arc: between the wind-up and the blow the blade turns in the plane of
	-- the cut, instead of wherever the blend of two arm poses happens to carry it
	if take.arc and armed and old.type ~= "thrust" and move.src ~= "Butt" and w.EdgeMode ~= "point" then
		local function axisOf(i) return CFrame.Angles(0, -math.rad(F[i].yaw), 0):VectorToWorldSpace(blade(i).axis) end
		local i0, i2 = round((su - 1) / step), round((su + ac + 3) / step)
		local aW, aH, aF = axisOf(i0), axisOf(hi), axisOf(i2)
		local n = KIN.angle(aH, aF) > 10 and aH:Cross(aF) or axisOf(hi - 1):Cross(aH)
		if n.Magnitude > 1e-3 then
			n = n.Unit
			local function flatAng(a) -- angle in the plane, 0 at the blow, negative before it
				local x, y = a:Dot(aH), a:Dot(n:Cross(aH))
				return math.deg(math.atan2(y, x))
			end
			local a0, a2 = flatAng(aW), flatAng(aF)
			if a0 > 60 then a0 -= 360 end
			local e0 = math.deg(math.asin(clampn(aW:Dot(n), -1, 1)))
			if a0 < -25 and a0 > -285 and math.abs(e0) < 65 then
				local ang = curve({ { i0 * step, a0 }, { hitAt + take.shift, 0 }, { i2 * step, math.max(a2, 4) } })
				local out = curve({ { i0 * step, e0 }, { hitAt + take.shift - 0.4, 0 }, { i2 * step, 0 } })
				local hands = {}
				for i = 0, N do hands[i] = blade(i).grip.Position end
				fix(i0, i2, function(i)
					local f = i * step
					local t, e = math.rad(ang(f)), math.rad(out(f))
					local dir = (aH * math.cos(t) + n:Cross(aH) * math.sin(t)) * math.cos(e) + n * math.sin(e)
					dir = CFrame.Angles(0, math.rad(F[i].yaw), 0):VectorToWorldSpace(dir)
					local b = blade(i)
					local d, h = b.axis - dir, b.grip.Position - hands[i]
					return { d.X * 1.6, d.Y * 1.6, d.Z * 1.6, h.X * 0.45, h.Y * 0.45, h.Z * 0.45 }
				end, 4)
			end
		end
	end
	-- keep the point out of the floor
	if armed and not air and move.src ~= "Butt" then
		local floorY = -K.FloorDepth + K.FloorClear + 0.05
		-- a low blow and a later low pose are eased apart, so they do not pull on each other
		for pass = 1, 2 do
		local dips = {}
		for i = 0, N do
			if (blade(i).tip + world(i)).Y < floorY then
				local last = dips[#dips]
				if last and (pass == 2 or i - last[2] <= 14) then last[2] = i else table.insert(dips, { i, i }) end
			end
		end
		for _, d in ipairs(dips) do
			fix(d[1], d[2], function(i)
				local y = (blade(i).tip + world(i)).Y
				return { math.log(1 + math.exp(math.min(12 * (floorY + 0.06 - y), 60))) / 6 }
			end, 6)
		end
		end
	end
	-- the edge leads the cut
	local rollAt = function() return 0 end
	if armed and old.type ~= "thrust" and w.EdgeMode ~= "blunt" and w.EdgeMode ~= "point" and move.src ~= "Butt" then
		local double = w.EdgeMode == "double"
		local per = double and 180 or 360
		local a, b = round((su - 1.5) / step), round((su + ac + 3) / step)
		local raw, spd, peak = {}, {}, 0
		for i = a, b do
			local b0, b1, bm = blade(i - 1), blade(i + 1), blade(i)
			local vel = (b1.tip + world(i + 1)) - (b0.tip + world(i - 1))
			local across = vel - bm.axis * vel:Dot(bm.axis)
			spd[i] = across.Magnitude
			peak = math.max(peak, spd[i])
			raw[i] = KIN.edgeRoll(bm.axis, bm.edge, vel, double)
		end
		-- start where the blade is fastest and walk out, never flipping sides
		local fast = a
		for i = a, b do if spd[i] > spd[fast] then fast = i end end
		if double then raw[fast] = (raw[fast] + 90) % 180 - 90 end
		local ang = { [fast] = raw[fast] }
		for dir = -1, 1, 2 do
			local last = raw[fast]
			local i = fast + dir
			while i >= a and i <= b do
				local v = raw[i]
				if spd[i] < peak * 0.12 then v = last else
					v = last + (v - last + per / 2) % per - per / 2
				end
				ang[i] = v
				last = v
				i += dir
			end
		end
		local pts = { { 0, 0 }, { math.max(1, windAt - 3), 0 } }
		for i = a, b do table.insert(pts, { i * step, ang[i] }) end
		table.insert(pts, { su + ac + re * 0.35, ang[b] })
		table.insert(pts, { len - re * 0.12, 0 })
		table.insert(pts, { len, 0 })
		rollAt = curve(pts)
	end

	-- the head keeps its eyes on the enemy; a full turn is taken with the body
	for i = 0, N do
		local p = F[i]
		local yaw = spun and 0 or p.yaw
		local n = comp(guard, "N", 1)
		p.N = { clampn(n * 0.5 + p.N[1] * 0.5 - (p.R[1] + p.W[1]) * HEADPITCH, -45, 40),
			clampn(-(p.R[2] + p.W[2] + yaw) * HEADTURN, -75, 75), clampn(p.N[3] - (p.R[3] + p.W[3]) * 0.6, -25, 25) }
	end
	-- the clip starts and ends on the guard as the stance shows it: ease the head there
	for i = 0, N do
		local f = i * step
		local q = math.max(1 - smooth(f / math.min(6, windAt)), smooth((f - (len - re * 0.35)) / (re * 0.35)))
		for c = 1, 3 do
			F[i].N[c] += (comp(guard, "N", c) - F[i].N[c]) * q
			for _, s in ipairs({ "RH", "RK", "RA", "LH", "LK", "LA" }) do F[i][s][c] += (comp(guard, s, c) - F[i][s][c]) * smooth((f - len + 4) / 4) end
		end
	end

	-- knots: every half frame through the blow, sparser where the body moves slowly
	local knots = {}
	local f = 0
	while f < len do
		table.insert(knots, f)
		if f >= su - 3 and f < su + ac + 1 then f += 0.5 elseif f >= su + ac + 1 and f < su + ac + 6 then f += 1 else
			f += 2
			if f > su - 3 and knots[#knots] < su - 3 then f = su - 3 end
		end
	end
	if len - knots[#knots] < 1 then knots[#knots] = nil end
	table.insert(knots, len)
	-- where the blow lands is the fight's, not the picture's: the server keeps sweeping the
	-- path of the key-pose bake, stored finished (eighths of a frame through the active window)
	local hit = { knots = {}, pose = {}, roll = {}, yaw = {} }
	for q = 0, ac * 8 do
		local p, ro, ya = CLIPS.sample(old, su + q / 8, {})
		table.insert(hit.knots, su + q / 8) table.insert(hit.roll, ro) table.insert(hit.yaw, ya)
		local c = {}
		for key, v in pairs(p) do c[key] = { v[1], v[2], v[3] } end
		table.insert(hit.pose, c)
	end
	return { hit = hit, F = F, step = step, knots = knots, drop = drop, rollAt = rollAt, yawAt = yawAt, old = old, len = len, move = move, su = su, ac = ac, re = re }
end

-- writing -------------------------------------------------------------------------
local ALPHA = CLIPS.Alphabet
local HALF = CLIPS.PackHalf
local function pack(v) -- two printable characters a value: tenths of a degree, thousandths of a stud
	local q = clampn(round(v), -HALF, HALF) + HALF
	local n = #ALPHA
	local a, b = math.floor(q / n) + 1, q % n + 1
	return string.sub(ALPHA, a, a) .. string.sub(ALPHA, b, b)
end
local function channel(list, tol)
	tol = tol or 2.5
	local lo, hi = math.huge, -math.huge
	for _, v in ipairs(list) do lo, hi = math.min(lo, v), math.max(hi, v) end
	if hi - lo < tol then return (math.abs((lo + hi) / 2) < tol) and "0" or string.format("%d", round((lo + hi) / 2)) end
	local s = {}
	for _, v in ipairs(list) do table.insert(s, pack(v)) end
	return '"' .. table.concat(s) .. '"'
end

-- one move as the text of its bank entry
local function entryText(nm, wdef, set, move, take)
	local a = animate(nm, wdef, set, move, take)
	local line = {}
	for _, key in ipairs(JOINTS) do
		local chans, any = {}, false
		for c = 1, 3 do
			local list = {}
			for _, f in ipairs(a.knots) do table.insert(list, a.F[round(f / a.step)][key][c] * 10) end
			chans[c] = channel(list)
			if chans[c] ~= "0" then any = true end
		end
		if any then table.insert(line, key .. "={" .. table.concat(chans, ",") .. "}") end
	end
	local ro, ya, dr, kn = {}, {}, {}, {}
	for _, f in ipairs(a.knots) do
		table.insert(ro, a.rollAt(f) * 10) table.insert(ya, a.yawAt(f) * 5) table.insert(dr, a.drop[round(f / a.step)] * 1000)
		table.insert(kn, string.format("%g", f))
	end
	-- the joints the striking part hangs from
	local need, k = {}, ({ L = "LW", Shield = "LE", RFist = "RW", LFist = "LW", RFoot = "RA", LFoot = "LA", RKnee = "RK", LKnee = "LK", RElbow = "RE", LElbow = "LE", Head = "N", Shoulder = "RS", Body = "W" })[move.src or "R"] or "RW"
	while k do need[k] = true k = KIN.Chain[k][3] end
	local hl = {}
	for _, key in ipairs(JOINTS) do
		if need[key] then
			local chans, any = {}, false
			for c = 1, 3 do
				local list = {}
				for _, p in ipairs(a.hit.pose) do table.insert(list, (p[key] and p[key][c] or 0) * 10) end
				chans[c] = channel(list, 0.4)
				if chans[c] ~= "0" then any = true end
			end
			if any then table.insert(hl, key .. "={" .. table.concat(chans, ",") .. "}") end
		end
	end
	local hr, hy = {}, {}
	for q in ipairs(a.hit.knots) do hr[q], hy[q] = a.hit.roll[q] * 10, a.hit.yaw[q] * 5 end
	if MASTER then hl = nil end -- the hit path is the beginner's
	if hl then table.insert(line, string.format("} }, hit = { roll = %s, yaw = %s, pose = { %s", channel(hr, 0.4), channel(hy, 0.4), table.concat(hl, ", "))) end
	if MASTER then
		return string.format("\t%s = { sig = %q, knots = {%s}, roll = %s, yaw = %s, drop = %s,\n\t\tpose = { %s } },\n",
			move.id, CLIPS.signature(move, set.Guard, wdef), table.concat(kn, ","), channel(ro), channel(ya), channel(dr), table.concat(line, ", "))
	end
	return string.format("\t%s = { sig = %q, knots = {%s}, roll = %s, yaw = %s, drop = %s,\n\t\tpose = { %s } } },\n",
		move.id, CLIPS.signature(move, set.Guard, wdef), table.concat(kn, ","), channel(ro), channel(ya), channel(dr), (string.gsub(table.concat(line, ", "), ", } }, hit", " }, hit")))
end

local TAKES = {}
for _, arc in ipairs({ true, false }) do
	for _, shift in ipairs({ 0, 0.6, 1.2, 2 }) do
		for _, lead in ipairs({ 1, 0.5 }) do table.insert(TAKES, { arc = arc, shift = shift, lead = lead }) end
	end
end
if MASTER then
	TAKES = {}
	for _, push in ipairs({ 1, 0.6 }) do for _, arc in ipairs({ true, false }) do for _, shift in ipairs({ 0, 1.2 }) do for _, lead in ipairs({ 1, 0.5 }) do
		table.insert(TAKES, { arc = arc, shift = shift, lead = lead, push = push })
	end end end end
end
local function spots(list) local t = {} for _, s in ipairs(list) do local i, f = string.match(s, "(%d+):(.+)") t[i] = tonumber(f) end return t end
-- lower is better: the picture must agree with the hit first, then be clean, then be full
local function cost(r, ref, take)
	local hits, look = spots(ref.look), spots(r.look)
	local n, both, dt, both1 = 0, 0, 0, 0
	for i, f in pairs(hits) do n += 1 if look[i] then both += 1 dt += look[i] - f end end
	for _ in pairs(look) do both1 += 1 end
	dt = both > 0 and dt / both or 3
	return math.max(0, math.abs(dt) - 0.3) * 6 + (n > 0 and (1 - both / n) * 12 + math.max(0, both1 / n - 1.1) * 8 or 0)
		+ math.max(0, r.edge - 8) * 0.25 + math.max(0, r.thrust - 6) * 0.3 + math.max(0, r.through - ref.through * 0.5) * 0.9
		+ math.max(0, r.dip - 0.08) * 7 + math.max(0, r.pop - 35) * 0.1 + r.skate * 0.15
		+ (take.lead < 1 and 0.8 or 0) + (take.arc and 0 or 0.4) + (MASTER and (1 - take.push) * 2.5 or 0)
end

local byName = {}
for _, nm in ipairs(WEAPONS.All) do byName[WEAPONS[nm].Moveset] = byName[WEAPONS[nm].Moveset] or nm end
for _, id in ipairs(MOVESETS.Order) do
	if not byName[id] and MOVESETS.Sets[id].fists then byName[id] = "Fists" end
end
for _, id in ipairs(MOVESETS.Order) do
	local nm = byName[id]
	if nm and (not ONLY or ONLY == "" or ONLY == id) then
		local wdef, set = WEAPONS[nm], MOVESETS.Sets[id]
		local out = {}
		for _, move in ipairs(MOVESETS.moves(set)) do
			if ARGS[2] == "adept" and (move.kind == "light" or move.kind == "air") then continue end
			local ref = scoreMove(KIN, CLIPS, nm, wdef, move, CLIPS.bake(move, set.Guard, wdef))
			local best, text
			for _, take in ipairs(TAKES) do
				local t = entryText(nm, wdef, set, move, take)
				local c = cost(scoreMove(KIN, CLIPS, nm, wdef, move, CLIPS.fromBank(loadstring("return {" .. t .. "}")()[move.id], move)), ref, take)
				if not best or c < best then best, text = c, t end
				if best < 1.2 then break end -- as good as it gets: the other takes are only for the difficult moves
			end
			table.insert(out, text)
		end
		print("@@" .. id .. "\n" .. table.concat(out))
	end
end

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
-- blows, with the deep lunges and bends that master.luau asks for, or, where it has a technique for
-- the move, choreography of its own: every step, the scabbard, the free hand. In a technique the
-- weapon still takes the beginner's path through the active frames; the body is free around it.
--!nocheck
local R_ = function(n) return require({ __mod = n }) end
local KIN, CLIPS, MOVESETS, WEAPONS, ACFG = R_("Kinematics"), R_("Clips"), R_("Movesets"), R_("WeaponData"), R_("AnimConfig")
local K = ACFG.Keying
local RIG = KIN.stockRig(1)
local V3 = Vector3.new
local GROUND = -K.FloorDepth + KIN.Leg.Ankle -- height of a standing ankle
local ONLY, MOVE = ARGS[1], ARGS[3] -- one moveset, and one move of it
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
local SAYA = CFrame.new(-0.8, 0.15, -0.72) * CFrame.Angles(math.rad(121), 0, math.rad(17)) -- as CombatServer hangs it (SHEATH_C0)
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
local function animate(name, wdef, set, move, take, final)
	local guard = set.Guard or {}
	-- the fight's own path is baked from the guard as it was authored
	local before = set.Authored and table.clone(guard) or guard
	if set.Authored then for _, k in ipairs({ "RS", "RE", "RW", "LS", "LE", "LW" }) do before[k] = set.Authored[k] end end
	local old = CLIPS.bake(move, before, wdef)
	local su, ac, re = move.f[1], move.f[2], move.f[3]
	local len = su + ac + re
	local hitAt = su + math.max(1, round(ac * K.HitAt))
	local windAt = CLIPS.windAt(move)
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
	local tech = ma and ma.tech
	-- a technique's clock: 0 to 1 is the wind-up, 1 the blow, 1 to 2 the recovery
	local function clock(t) return t < 1 and t * su or t == 1 and hitAt or su + ac + (t - 1) * re end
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
	for _, p in ipairs(move.post or {}) do
		local f = su + ac + math.max(K.FollowFrames + 1, round(re * p.at))
		if f > lastPost and f < len - 2 then table.insert(posts, { f = f, pose = p.pose }) lastPost = f end
	end

	local tracks = {}
	local arm = left and "L" or "R"
	for _, key in ipairs({ "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW" }) do
		local o = OFF[role[key]]
		local tr = {}
		for c = 1, 3 do
			local g, w, h, fo = comp(guard, key, c), comp(pW, key, c), comp(pH, key, c), comp(pF, key, c)
			-- a master's body and free arm coil further and are thrown further than the weapon needs
			if ma and (key == "R" or key == "W" or role[key] == "F") then
				local coil = move.plant and 0.3 or 1 -- on one leg there is little to coil against
				local far = role[key] == "F" and 46 or key == "W" and 24 or 14
				w += clampn((w - g) * ma.push * take.push * coil, -far, far)
				fo += clampn(((fo - g) * 0.6 + (fo - h)) * ma.push * take.push * coil, -far, far)
				if key == "W" and c == 1 then w += ma.arch * take.push * coil fo -= ma.arch * 0.6 * take.push * coil end
			end
			local pts = { { 0, g } }
			for _, p in ipairs(keyed) do table.insert(pts, { p.f, comp(p.pose, key, c) }) end
			local tw = clampn(windAt + (move.pause and 0 or 1 + heavy * 3) + o.wind * lead, 2, su - 3)
			-- the coil keeps drawing back until this part of the body lets go
			local go = math.max(tw + 1, su - 0.6 + take.shift + o.go * lead)
			table.insert(pts, { tw, w - (w - g) * 0.07 })
			table.insert(pts, { go, w })
			local hit = math.min(hitAt + take.shift + o.hit * lead, su + ac + 0.5)
			table.insert(pts, { hit, h })
			-- through the target and beyond: the follow pose is passed at speed, then runs out
			local tf = su + ac + take.shift * 0.5 + 0.5 + o.follow * (0.8 + heavy * 0.4)
			table.insert(pts, { tf, fo + (fo - h) * 0.12 })
			local from = math.max(tf + 1, su + ac + re * (0.26 + o.back), move.rest and su + ac + move.rest + re * o.back or 0)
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
			if tech then
				pts = { { 0, g } }
				local now, ahead = g, (key == "R" or key == "W") and -0.8 or role[key] == "F" and 0.9 or role[key] == "H" and 0.5 or 0
				local weapon = key == arm .. "S" or key == arm .. "E" or key == arm .. "W" or ((tech.both or strike) and #key == 2 and role[key])
				local POSE = { guard = guard, wind = pW, hit = pH, follow = pF }
				for n, k in ipairs(tech.keys) do
					if k[2][key] then now = k[2][key][c] or 0
					elseif weapon and k[3] then now = comp(POSE[k[3]], key, c)
					elseif weapon and k[1] == 1 then now = h -- unless told otherwise the weapon arm strikes and follows through
					elseif weapon and tech.keys[n - 1] and tech.keys[n - 1][1] == 1 then now = fo end
					table.insert(pts, { math.max(0.3, clock(k[1]) + ahead), now })
				end
				table.insert(pts, { len, g })
			end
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
		-- a kick stands tall on the other leg, and comes down onto its foot again: move.plant = { at, ahead }
		local down = kick and move.plant and { from = su + ac + re * (move.plant.at - 0.22), at = su + ac + re * move.plant.at, ahead = move.plant.ahead or 0 }
		if down then sinkHit = math.min(sinkHit, g0 + 0.1) end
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
		if tech then
			local pts = { { 0, g0 }, { len, g0 } }
			for _, k in ipairs(tech.sink) do table.insert(pts, { clock(k[1]), k[2] }) end
			dropAt = curve(pts)
		end
		for i = 0, N do drop[i] = dropAt(i * step) end
		-- the standing leg pushes off: the body leaves the ground for a moment (move.hop, studs)
		local hopAt = curve({ { su - 2, 0 }, { hitAt, move.hop or 0 }, { su + ac + 1, (move.hop or 0) * 0.7 }, { su + ac + 4, 0 } })
		for i = 0, N do drop[i] -= hopAt(i * step) end
		for s, p in pairs(plan) do
			local isFront = s == front
			local steps
			local land = p.h - V3(0, 0, moved(hitAt)) -- where the blow's stance puts it in the world
			local home = p.g - V3(0, 0, lunge)
			if isFront then
				local d = (land - p.g).Magnitude
				local off = math.max(windAt - 2, su * 0.45)
				steps = { { off, hitAt - 0.6, land, d > 0.12 and clampn(0.16 + d * 0.12, 0, 0.6) or 0 },
					{ su + ac + re * 0.5, su + ac + re * 0.84, home, (home - land).Magnitude > 0.12 and 0.2 or 0 } }
			else
				-- the back foot stays, is pulled when the body has gone too far, and is drawn up after
				steps = { { su + ac + re * 0.2, su + ac + re * 0.56, home, clampn(0.1 + (home - p.g).Magnitude * 0.12, 0, 0.42) } }
			end
			if down and s == kick then
				steps = { { 0, 1, home - V3(0, 0, down.ahead), 0 } }
				if down.ahead > 0 then table.insert(steps, { su + ac + re * 0.72, su + ac + re * 0.94, home, 0.16 }) end
			elseif down then -- it stands until the other foot is down
				steps = { { down.at + 0.5, down.at + re * 0.3, home, 0.18 } }
				if move.hop then table.insert(steps, 1, { su - 2, su + ac + 4, V3(p.g.X, 0, 0.55 - moved(su + ac + 4)), 0 }) end
			end
			if tech then -- { foot, from, to, x, z, lift }: x and z from the middle of the body at the end of the step
				steps = {}
				for _, k in ipairs(tech.feet) do
					if k[1] == s then
						local to = clock(k[3])
						table.insert(steps, { clock(k[2]), to, V3(k[4], 0, k[5] - moved(to)), k[6] or 0.15 })
					end
				end
				table.insert(steps, { clock(tech.home and tech.home[s] or 1.78), len - 1, home, 0.18 })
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
				if down and s ~= kick then up = math.max(up, hopAt(f) * 1.7) end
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
				local stood = 0 -- the kicking leg: 0 as its poses say, 1 standing on its spot
				if kick == s then
					for _, j in ipairs({ "H", "K", "A" }) do local tr = legTr[s .. j] pose[s .. j] = { tr[1](f), tr[2](f), tr[3](f) } end
					stood = down and smooth((f - down.from) / (down.at - down.from)) or 0
				end
				if kick ~= s or stood > 0 then
					local l = pel:PointToObjectSpace(target)
					local side = s == "R" and 1 or -1
					if l.X * side < 0.44 then l = V3(0.44 * side, l.Y, l.Z) end -- the legs do not go through each other
					local hx, hz, k, ax, az = KIN.legIK(s == "R" and 1 or -1, l.X, l.Y, l.Z, pel, toe)
					local stand = { H = { hx, 0, hz }, K = { k, 0, 0 }, A = { ax, 0, az } }
					for j, v in pairs(stand) do
						local q = stood > 0 and pose[s .. j]
						pose[s .. j] = q and { q[1] + (v[1] - q[1]) * stood, q[2] + (v[2] - q[2]) * stood, q[3] + (v[3] - q[3]) * stood } or v
					end
				end
			end
		end
	end

	-- the weapon ---------------------------------------------------------------
	local w = (left and wdef.OffHand and wdef.OffHand.Weapon) or wdef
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
	local function pull(i, axis, spot) -- brings the weapon to an axis and its grip to a spot (root space)
		local b = blade(i)
		local d, h = b.axis - axis, b.grip.Position - spot
		return { d.X * 2, d.Y * 2, d.Z * 2, h.X, h.Y, h.Z }
	end
	-- the scabbard hangs from the hips; depth = studs of blade still showing at its mouth
	local function saya(i) return KIN.part(RIG, F[i], "R") * SAYA end
	local home_ = {} -- per frame: how much the blade belongs to the scabbard
	if tech then
		if armed and old.type ~= "thrust" then
			-- through the blow the weapon is where a beginner has it
			local plain = CLIPS.fromBank(R_("ClipBank." .. set.id)[move.id], move)
			local a, b = round(su / step), round((su + ac) / step)
			local want = {}
			for i = a, b do
				local p, _, ya = CLIPS.sample(plain, i * step, {})
				p.yaw = ya
				local o = KIN.blade(RIG, p, w, arm, 0)
				want[i] = { o.axis, o.grip.Position + V3(0, -CLIPS.track(plain.drop, i * step), -moved(i * step)) }
			end
			fix(a, b, function(i) return pull(i, want[i][1], want[i][2] - world(i)) end, tech.spread or 4)
		end
		for _, q in ipairs(tech.aim or {}) do
			local a, b = round(clock(q[1]) / step), round(clock(q[2]) / step)
			local hands = {}
			for i = a, b do hands[i] = blade(i).grip.Position end
			fix(a, b, function(i)
				local r = pull(i, q[3], hands[i])
				for k = 4, 6 do r[k] *= 0.4 end
				return r
			end, 3)
		end
		for _, draw in ipairs(tech.saya or {}) do
			local pts = {}
			for _, k in ipairs(draw) do table.insert(pts, { clock(k[1]), k[2] }) end
			local a, b = round(pts[1][1] / step), round(pts[#pts][1] / step)
			local depth = curve(pts)
			for i = a, b do home_[i] = true end
			fix(a, b, function(i)
				local s = saya(i)
				return pull(i, s.UpVector, s * V3(0, -depth(i * step) - 0.3, 0))
			end, draw.ease or 3)
		end
	end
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
		fix(round((su - (tech and 0.5 or 2)) / step), round((su + ac + 1) / step), function(i)
			local b = blade(i)
			local ax = b.axis * sgn
			local hand = b.grip.Position + world(i)
			local rel = hand - through
			local offl = rel - line * rel:Dot(line)
			local f = i * step
			local ww = 0.35 + 0.65 * smooth((f - su + 2) / 2)
			local c = ax:Cross(line)
			return { c.X * 3, c.Y * 3, c.Z * 3, (ax:Dot(line) < 0) and 3 or 0, offl.X * ww, offl.Y * ww, offl.Z * ww }
		end, tech and 2.5 or 5)
	end
	-- a cut is one arc: between the wind-up and the blow the blade turns in the plane of
	-- the cut, instead of wherever the blend of two arm poses happens to carry it
	if not tech and take.arc and armed and old.type ~= "thrust" and move.src ~= "Butt" and w.EdgeMode ~= "point" then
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
			if not home_[i] and (blade(i).tip + world(i)).Y < floorY then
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
	-- the free hand: on the hilt, at the mouth of the scabbard or flat on the ground
	if tech and tech.left then
		local LV = { { "LS", 1 }, { "LS", 2 }, { "LS", 3 }, { "LE", 1 } }
		local function spot(i, what)
			if what == "saya" then return (saya(i) * CFrame.new(-0.05, 0.25, 0)).Position end
			if what == "hilt" then local b = blade(i) return b.grip.Position + b.axis * (w.LeftHand[1] + w.LeftHand[2]) / 2 end
			return V3(what.X, -K.FloorDepth + 0.3 + drop[i], what.Z + 0) -- the ground beside him
		end
		for _, hold in ipairs(tech.left) do
			local a, b = round(clock(hold[1]) / step), round(clock(hold[2]) / step)
			local ramp = (hold[4] or 4) / step
			local last
			for i = math.max(0, a - ramp), math.min(N, b + ramp) do
				local ww = smooth(math.min((i - a + ramp) / ramp, (b + ramp - i) / ramp, 1))
				local goal = spot(i, hold[3])
				local p, x0, x = F[i], {}, {}
				for v, d in ipairs(LV) do x0[v] = p[d[1]][d[2]] x[v] = last and last[v] or x0[v] end
				local function set_() for v, d in ipairs(LV) do p[d[1]][d[2]] = x[v] end end
				local function err() set_()
					local h = KIN.part(RIG, p, "LW") * V3(0, -0.1, 0) - goal
					return h:Dot(h) + 2e-5 * ((x[1] - x0[1]) ^ 2 + (x[3] - x0[3]) ^ 2) * 0.1 + 6e-5 * x[2] ^ 2 + (x[4] < 4 and (4 - x[4]) ^ 2 * 0.01 or x[4] > 140 and (x[4] - 140) ^ 2 * 0.01 or 0)
				end
				local size, e = last and 3 or 12, err()
				while size > 0.05 do
					local better = false
					for v = 1, 4 do for sg = -1, 1, 2 do
						local was = x[v]
						x[v] = was + sg * size
						local n = err()
						if n < e - 1e-9 then e = n better = true else x[v] = was end
					end end
					if not better then size *= 0.5 end
				end
				last = table.clone(x)
				for v in ipairs(LV) do x[v] = x0[v] + (x[v] - x0[v]) * ww end
				set_()
			end
		end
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

	-- the arms and the weapon stay out of the body
	if final then
		for i = 0, N do F[i].drop = drop[i] end
		local grabs = {}
		for _, q in ipairs(tech and tech.left or {}) do for i = round(clock(q[1]) / step), round(clock(q[2]) / step) do grabs[i] = true end end
		Unclip(KIN, F, N, { wdef = wdef, src = move.src, air = air, pin = true,
			hold = not (move.lhFree or (tech and tech.left)),
			grab = function(i) return grabs[i] end,
			sheathed = function(i) return home_[i] end,
			line = old.type == "thrust" and move.src ~= "Butt" and 8 or 1, -- a point has to stay on its line
			keep = function(i)
				local f = i * step
				return math.max(0.12, smooth(math.min((f - su + 4) / 4, (su + ac + 5 - f) / 4)))
			end })
		for i = 0, N do F[i].drop = nil end
	end

	-- where the fight's own path meets someone straight ahead, the eye has to see it meet him too: a blow that would pass
	-- in front of him is reached out to his body, at the moment it is nearest (last, because keeping clear of the own body is what often draws the blow back)
	if final and (armed or move.src == "RFist" or move.src == "LFist") then
		local HIT = require({ __mod = "HitboxData" })
		local wide = HIT.radius(w.Name or "", move.src)
		local function gapTo(pose, D)
			local base, tip, b = KIN.striker(RIG, pose, wdef, move.src, 0)
			if not base then return 0 end
			if old.type == "thrust" and b and b.grip and move.src ~= "Butt" then base = b.grip.Position + b.axis * math.min(0.5, (tip - b.grip.Position).Magnitude) end
			return HIT.bodyGap(KIN.segDist, CFrame.new(0, 0, -D), 1, "stand", base, tip) - wide, tip
		end
		local far -- the furthest standing body (from its middle, studs) that the path touches
		for _, D in ipairs({ 3, 3.5, 4 }) do
			local last
			for q = 0, ac * 8 do
				local pose, _, ya = CLIPS.sample(old, su + q / 8, {})
				pose.yaw = ya
				local gap, tip = gapTo(pose, D)
				-- (as the server: also what the point passes between two looks)
				if gap <= 0 or last and HIT.bodyGap(KIN.segDist, CFrame.new(0, 0, -D), 1, "stand", last, tip) <= wide then far = D break end
				last = tip
			end
		end
		if far then
			local best, near = math.huge, 0
			for i = round(su / step) + 1, round((su + ac) / step) - 1 do
				local d = (gapTo(F[i], far))
				if d < best then best, near = d, i end
			end
			if best > -0.1 then
				local was = {}
				for i = near - 1, near + 1 do was[i] = blade(i) end
				fix(near - 1, near + 1, function(i)
					local r = { math.max(0, (gapTo(F[i], far)) + 0.15) * 3 }
					if armed then
						local d, h = blade(i).axis - was[i].axis, blade(i).grip.Position - was[i].grip.Position
						for _, v in ipairs({ d.X * 0.5, d.Y * 0.5, d.Z * 0.5, h.X * 0.25, h.Y * 0.25, h.Z * 0.25 }) do table.insert(r, v) end
					end
					return r
				end, 4)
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
		local flat = {} -- in the scabbard the blade lies the way the scabbard is bent
		for i = 0, N do
			if home_[i] then
				local b, s = blade(i), saya(i)
				local e, z = -b.grip.LookVector, -s.LookVector
				flat[i] = math.deg(math.atan2(b.axis:Dot(e:Cross(z)), e:Dot(z)))
			end
		end
		for i = 0, N, 2 do
			local v = flat[i]
			if v and (i * step < su - 2 or i * step > su + ac + 4) then
				local near = i * step < su and ang[a] or ang[b]
				table.insert(pts, { i * step, near + (v - near + 180) % 360 - 180 })
			end
		end
		if not (tech and tech.saya and #tech.saya > 1) then table.insert(pts, { su + ac + re * 0.35, ang[b] }) end
		table.insert(pts, { len - re * 0.12, 0 })
		table.insert(pts, { len, 0 })
		rollAt = curve(pts)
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
	return { free = tech and tech.left ~= nil, tech = tech ~= nil, hit = hit, F = F, step = step, knots = knots, drop = drop, rollAt = rollAt, yawAt = yawAt, old = old, len = len, move = move, su = su, ac = ac, re = re }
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
local function entryText(nm, wdef, set, move, take, final)
	local a = animate(nm, wdef, set, move, take, final)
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
		return string.format("\t%s = { sig = %q,%s knots = {%s}, roll = %s, yaw = %s, drop = %s,\n\t\tpose = { %s } },\n",
			move.id, CLIPS.signature(move, set.Guard, wdef), a.free and " free = true," or "", table.concat(kn, ","), channel(ro), channel(ya), channel(dr), table.concat(line, ", ")), a.tech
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

-- what the eye sees of a finished clip: how far the blade is from the path it hits along (degrees), and the
-- sharpest change of speed of the blade and of any arm or body joint (degrees a frame, frame to frame)
local function seen(nm, wdef, move, clip)
	local arm = move.src == "L" and "L" or "R"
	local w = arm == "L" and wdef.OffHand and wdef.OffHand.Weapon or wdef
	local function axis(c, f)
		local p, _, ya = CLIPS.sample(c, f, {})
		p.yaw = ya
		return KIN.blade(RIG, p, w, arm, 0).axis, p
	end
	local su, e = clip.marks.HitStart, clip.marks.HitEnd
	local off, n = 0, 0
	if move.type ~= "strike" and not wdef.NoModel and clip.hit then
		for f = su, e, 0.5 do
			local a, best = axis(clip, f), 180
			for g = math.max(su, f - 1.5), math.min(e, f + 1.5), 0.25 do best = math.min(best, KIN.angle(a, (axis(clip.hit, g)))) end
			off += best * best n += 1
		end
	end
	local jerk = 0
	local last, turn = {}, {}
	for f = 0, clip.len do
		local a, p = axis(clip, f)
		if not wdef.NoModel and move.type ~= "strike" then
			if last.a then
				local v = last.a:Cross(a)
				v = v.Magnitude > 1e-4 and v.Unit * KIN.angle(last.a, a) or V3(0, 0, 0)
				if turn.a then jerk = math.max(jerk, (v - turn.a).Magnitude) end
				turn.a = v
			end
			last.a = a
		end
		for _, k in ipairs({ "RS", "LS", "RE", "LE", "W" }) do
			local d = KIN.part(RIG, p, k).UpVector
			if last[k] then
				local v = last[k]:Cross(d)
				v = v.Magnitude > 1e-4 and v.Unit * KIN.angle(last[k], d) or V3(0, 0, 0)
				if turn[k] then jerk = math.max(jerk, (v - turn[k]).Magnitude) end
				turn[k] = v
			end
			last[k] = d
		end
	end
	return n > 0 and math.sqrt(off / n) or 0, jerk
end

local byName = {}
for _, nm in ipairs(WEAPONS.All) do byName[WEAPONS[nm].Moveset] = byName[WEAPONS[nm].Moveset] or nm end
for _, id in ipairs(MOVESETS.Order) do
	if not byName[id] and MOVESETS.Sets[id].fists then byName[id] = "Fists" end
end
if MOVE == "list" then -- the names bank.py shares out over the processors
	for _, move in ipairs(MOVESETS.moves(MOVESETS.Sets[ONLY])) do
		if not (ARGS[2] == "adept" and (move.kind == "light" or move.kind == "air")) then print("@" .. move.id) end
	end
	MOVESETS.Order = {}
end
for _, id in ipairs(MOVESETS.Order) do
	local nm = byName[id]
	if nm and (not ONLY or ONLY == "" or ONLY == id) then
		local wdef, set = WEAPONS[nm], MOVESETS.Sets[id]
		local out = {}
		for _, move in ipairs(MOVESETS.moves(set)) do
			if MOVE and move.id ~= MOVE or ARGS[2] == "adept" and (move.kind == "light" or move.kind == "air") then continue end
			local ref = scoreMove(KIN, CLIPS, nm, wdef, move, CLIPS.bake(move, set.Guard, wdef))
			local tries = {}
			local function judge(t, take)
				local clip = CLIPS.fromBank(loadstring("return {" .. t .. "}")()[move.id], move)
				if MASTER then clip.hit = CLIPS.fromBank(R_("ClipBank." .. id)[move.id], move).hit end
				local off, jerk = seen(nm, wdef, move, clip)
				return cost(scoreMove(KIN, CLIPS, nm, wdef, move, clip), ref, take) + math.max(0, off - 9) * 0.18 + math.max(0, jerk - 50) * 0.06
			end
			for _, take in ipairs(TAKES) do
				local t, tech = entryText(nm, wdef, set, move, take)
				table.insert(tries, { cost = judge(t, take), take = take })
				if tries[#tries].cost < 1.2 or tech then break end -- as good as it gets: the other takes are only for the difficult moves
			end
			table.sort(tries, function(a, b) return a.cost < b.cost end)
			-- a hold with two hands is changed most by keeping it out of the body: the best few are finished and judged again
			local best, text
			for k = 1, wdef.TwoHanded and wdef.LeftHand and 3 or 1 do
				if tries[k] and tries[k].cost < tries[1].cost + 3 then
					local t = entryText(nm, wdef, set, move, tries[k].take, true)
					local c = tries[2] and judge(t, tries[k].take) or 0
					if not best or c < best then best, text = c, t end
				end
			end
			table.insert(out, text)
		end
		print("@@" .. id .. "\n" .. table.concat(out))
	end
end

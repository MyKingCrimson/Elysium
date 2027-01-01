-- On a storm cutter: up the shrouds, a lookout, down a rope; or lashed to another ship: the leap to her deck, or to her rail. Run with water.py.
-- Args: climb | board, rough speed heading t0 seconds x0 z0, gap between the two sides (board), debug
local SEA, SIMS, DK, RIG, LEAP = require({ __mod = "Sea" }), require({ __mod = "ShipSim" }), require({ __mod = "ShipDeck" }), require({ __mod = "RigClimb" }), require({ __mod = "BoardLeap" })
local ANIMS2 = require({ __mod = "WeaponAnims" })
local what, rough, speed, a, T0, long, X0, Z0, gap = ARGS[1], tonumber(ARGS[2]), tonumber(ARGS[3]), tonumber(ARGS[4]), tonumber(ARGS[5]), tonumber(ARGS[6]), tonumber(ARGS[7]), tonumber(ARGS[8]), tonumber(ARGS[9] or 12)
SEA.setClock(0, 1) SEA.setRough(rough, rough, 0, 1)
local sea = { height = function(x, z, t) return (SEA.height(x, z, t)) end, ground = function() return -500 end }
local c, n = math.cos(a), math.sin(a)
local HULL, DECK, RAIL, SIDE = "Bulwark", 3.51, 5.9, 7.72
local OTHER = 2 * SIDE + gap -- her middle, to starboard
local early = 12
local yaw0 = a + math.pi * 1.5
local function boat(side)
	local s = SIMS.new(HULL, X0, Z0, yaw0, T0 - early)
	s.steps, s.side = 0, side
	return s
end
local function sail(s, count)
	for _ = 1, count do
		SIMS.step(s, { sail = speed > 0 and 1 or 0, rudder = 0, brace = false }, sea, { x = c, z = -n, strength = 0.35 }, 1 / 120)
		s.steps += 1
		local at = speed * (s.steps / 120 - early)
		s.u = speed
		s.x, s.z, s.yaw, s.r, s.w = X0 + c * at + s.side * math.cos(yaw0), Z0 - n * at - s.side * math.sin(yaw0), yaw0, 0, 0
	end
end
local A, B = boat(0), what == "board" and boat(OTHER) or nil
A.y = SEA.height(A.x, A.z, A.t)
sail(A, (early - 2) * 120)
if B then B.y = A.y sail(B, (early - 2) * 120) end
local function frame(s)
	local x0, y0, z0 = SIMS.toWorld(s, 0, 0, 0)
	local function axis(x, y, z) local p, q, r = SIMS.toWorld(s, x, y, z) return Vector3.new(p - x0, q - y0, r - z0) end
	return CFrame.fromMatrix(Vector3.new(x0, y0, z0), axis(1, 0, 0), axis(0, 1, 0), axis(0, 0, 1))
end
local P, on = Aboard.new(HULL, 5.0, 13.5, 0), A
if B then P = Aboard.new(HULL, -5, 0.6, -1.3) end
P.holds = {}
local ladder = RIG.ladders("Bulwark")[1]
local WALK = if B then { { 0.5, { -1, 0.2 }, 9 }, { 0.8, { 60, 0 }, 18 } } else { { 0.6, { 5.3, 6 }, 13 }, { 1.0, { 5.9, 0.4 }, 14 } }
local act, st, done, fade, after = nil, nil, false, 0, 0
local kept = {} -- the last pose, to go over from one way of moving to the next
local LOOKS = if B then { { -9, -1.42 }, { 0.6, -1.55 }, { if gap > 13 then 3.7 else 2.0, -0.7 } } else { { -9, 0.35 }, { 0.9, 0.75 }, { 3.4, 0.75, 1.5 }, { 5.0, 0.7, 5 }, { 6.0, 0.15, 7.5 }, { 7.6, -0.15, 5 }, { 9.3, 0.75, 6 }, { 11.2, 0.8, 2.6 }, { 12.8, 0.3 } }
local look, lookV, high, highV = LOOKS[1][2], 0, 2.6, 0 -- where the camera stands: round the body, and over it
local out, worst, lastAt, dbg = {}, {}, {}, {}
local function pose(cf, s)
	local b = P.body
	b.root.CFrame = cf * s.root
	for _, k in b.ORDER do b.joints[k].Transform = ANIMS2.toJoint(b.joints[k], s.pose[k] or { 0, 0, 0 }) end
	if fade > 0 then for _, k in b.ORDER do if kept[k] then b.joints[k].Transform = b.joints[k].Transform:Lerp(kept[k], fade) end end end
	b:solve()
	for _, right in { true, false } do
		local q, sg = right and "R" or "L", s["onHand" .. (right and "R" or "L")] or s.hands
		if sg > 0 then
			local x, y = ANIMS2.armTo(b.char, right, cf * s["hand" .. q], b.parts.W.CFrame)
			if x then local S, E = b.joints[q .. "S"], b.joints[q .. "E"] S.Transform, E.Transform = S.Transform:Lerp(x, sg), E.Transform:Lerp(y, sg) end
		end
		local w = s["onFoot" .. q]
		if w > 0 then
			local h, k = ANIMS2.legTo(b.char, right, cf * s["foot" .. q], b.parts.R.CFrame, act == "rig" and 0.55 or 0.1)
			if h then local H, K = b.joints[q .. "H"], b.joints[q .. "K"] H.Transform, K.Transform = H.Transform:Lerp(h, w), K.Transform:Lerp(k, w) end
		end
	end
	b:solve()
end
local at = Vector3.zero -- the middle of the body in A's space
for f = -2 * 24, long * 24 - 1 do
	if f >= 0 then
		local fa = frame(A)
		local q = ""
		if B then local r = fa:Inverse() * frame(B) local w, x, y, z = QuatOf(r) q = string.format(',"q":[%.4f,%.4f,%.4f,%.6f,%.6f,%.6f,%.6f]', r.X, r.Y, r.Z, w, x, y, z) end
		table.insert(out, string.format('{"b":%s,"s":[%.3f,%.4f,%.4f],"p":[%.3f,%.3f,0,%.3f,%.4f,0,%.3f]%s}', P:record(A), A.y, A.pitch, A.roll, at.X, at.Z, at.Y - DECK - 3, look, high, q))
		if f % 6 == 0 then table.insert(dbg, string.format("%5.2f %s %s %5.1f %5.1f %5.1f  roll %.1f", f / 24, act or "walk", st and st.mode or "", at.X, at.Y, at.Z, math.deg(A.roll))) end
	end
	for sub = 1, 5 do
		sail(A, 1) if B then sail(B, 1) end
		local t, dt = f / 24 + sub / 120, 1 / 120
		fade = math.max(0, fade - dt / 0.22)
		local fa = frame(A)
		if not act then
			local ask = { x = 0, z = 0, yaw = P.yaw }
			local list = if done then (if B then { { 0, { OTHER, 0 }, 17 } } else { { after + 0.1, { 1.5, -9 }, 13 } }) else WALK
			for _, w in list do if t >= w[1] then local dx, dz = w[2][1] - P.x, w[2][2] - P.z local far = math.sqrt(dx * dx + dz * dz)
				if done and B then dx, dz, far = if gap > 13 then -0.5 else 0.12, -1, 1.06 if t > after + 0.75 then w[3] = 0 end end
				if far > 0.8 then ask = { x = dx / far * w[3], z = dz / far * w[3], yaw = if w[3] > 0 then math.atan2(-dx, -dz) else P.yaw } else ask.yaw = P.yaw end end end
			P:step(dt, on, DK.felt(HULL, on, sea), ask)
			if fade > 0 then for _, k in P.body.ORDER do if kept[k] then P.body.joints[k].Transform = P.body.joints[k].Transform:Lerp(kept[k], fade) end end P.body:solve() end
			at = (fa:Inverse() * P.body.root.CFrame).Position
			if t > 0 and not done then
				local go
				if B then go = P.x > SIDE - 4.2 else go = true end
				if go then
					local from = (fa:Inverse() * P.body.root.CFrame).Position
					for _, k in P.body.ORDER do kept[k] = P.body.joints[k].Transform end
					fade = 1
					if B then act = "leap" st = LEAP.new(from, gap, 0, 3) st.z = P.z else act = "rig" st = RIG.new(ladder, if ladder.wall then ladder.wall.foot + Vector3.new(-ladder.side * 2.4, 3, 0) else (ladder.foot + ladder.along * ladder.gate) + Vector3.new(-ladder.side * 1.7, 2.9, 1.6 * ladder.entry), if ladder.wall then -ladder.side * math.pi / 2 else 0, Vector3.zero) end
				end
			end
		end
		if act then
			local s
			if act == "rig" then
				s = RIG.step(st, dt, { climb = t < 9.4 and 1 or 0, fast = t > 2.6, look = st.s >= ladder.last - 0.05 and t < 9.2, slide = t > 9.6, off = t > 10, roll = A.roll })
				if st.s >= ladder.last - 0.05 and t < 9.2 then st.v = 0 end
			else
				local lip = fa:Inverse() * (frame(B) * Vector3.new(-SIDE, RAIL, st.z))
				local under = frame(B):Inverse() * (fa * at)
				local low = fa:Inverse() * (frame(B) * Vector3.new(math.max(under.X, -SIDE + 3.4), DECK, st.z))
				s = LEAP.step(st, dt, { rail = Vector3.new(SIDE, RAIL, st.z), lip = lip, into = Vector3.new(1, 0, 0), deck = low.Y }, 1)
			end
			pose(fa, s)
			at = s.root.Position
			if s.done then
				for _, k in P.body.ORDER do kept[k] = P.body.joints[k].Transform end
				fade, done, after = 1, true, t
				if B then on = B end
				local here = frame(on):Inverse() * (fa * s.root)
				local yaw = math.atan2(-here.LookVector.X, -here.LookVector.Z)
				local go = s.speed or 0
				P.x, P.z, P.yaw, P.vx, P.vz, P.last, P.seen, P.up, P.vy = here.X, here.Z, yaw, -math.sin(yaw) * go, -math.cos(yaw) * go, nil, 0, math.max(0, here.Y - DECK - 3), 0
				act = nil
				if ARGS[10] then print("done", t, here.X, here.Z, yaw) end
			end
		end
		if f >= 0 then for _, k in P.body.ORDER do local v = (fa:Inverse() * P.body.parts[k].CFrame).Position - at if lastAt[k] then local d = (v - lastAt[k]).Magnitude if d > (worst[k] and worst[k][1] or 0) then worst[k] = { d, t } end end lastAt[k] = v end
			if lastAt.at then local d = (at - lastAt.at).Magnitude if d > (worst.at and worst.at[1] or 0) then worst.at = { d, t } end end lastAt.at = at end
		local to, rise = LOOKS[1][2], 2.6
		for _, l in LOOKS do if t >= l[1] then to, rise = l[2], l[3] or 2.6 end end
		lookV += (9 * (to - look) - 6 * lookV) / 120
		look += lookV / 120
		highV += (6 * (rise - high) - 4.9 * highV) / 120
		high += highV / 120
	end
end
if ARGS[10] then print(table.concat(dbg, "\n")) for k, v in worst do print(k, string.format("%.3f at %.2f", v[1], v[2])) end else print('{"frames":[' .. table.concat(out, ",") .. "]}") end

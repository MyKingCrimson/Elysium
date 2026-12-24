-- Moves the arms and what they hold out of the body. Read by animate.luau (whole moves) and stances.luau (still poses).
-- Unclip(frames, o) changes RS RE RW LS LE LW of the poses in place.
--   frames[0..n]  poses with yaw and drop filled in
--   o = { wdef, src (the striking part), air, keep(i) = 0..1 how firmly the weapon holds its line,
--         sheathed(i), hold = false (left hand not on the hilt), pin = true (first and last pose stay) }
-- Every frame is solved on its own, the changes are smoothed over time, and that is repeated until both agree.
--!nocheck
local HALF = { R = { 1, 0.2, 0.5 }, W = { 1, 0.8, 0.5 }, N = { 0.6, 0.6, 0.6 }, S = { 0.5, 0.58, 0.5 }, E = { 0.5, 0.52, 0.5 }, W_ = { 0.5, 0.15, 0.5 },
	H = { 0.5, 0.61, 0.5 }, K = { 0.5, 0.59, 0.5 }, A = { 0.5, 0.15, 0.5 } }
local SHIELD_AT = CFrame.new(-0.15, -0.3, 0.3) * CFrame.Angles(math.rad(-134), 0, 0) * CFrame.new(0, 0, -0.5) -- CombatServer SHIELD_C0
local LIMB, BLADE = 0.36, 0.07 -- radius of a forearm's core and of a blade
local FLOOR = -2.95

local function unclip(KIN, frames, n, o)
	local RIG, V3 = KIN.stockRig(1), Vector3.new
	local wdef = o.wdef
	local off = wdef and wdef.OffHand
	local shieldHalf = off and off.Kind == "shield" and ((off.Model == "Scutum") and { 1.15, 1.6 } or { 1.3, 1.3 })
	local two = wdef and wdef.TwoHanded and wdef.LeftHand
	local function boxOf(p, key)
		local h = HALF[key] or HALF[string.sub(key, 2) == "W" and "W_" or string.sub(key, 2)]
		local c = KIN.part(RIG, p, key)
		return { c.X, c.Y, c.Z, c.a, c.b, c.c, c.d, c.e, c.f, c.g, c.h, c.i, h[1], h[2], h[3], key = key }
	end
	-- how deep a ball sits in a box
	local function pen(x, y, z, r, b)
		local dx, dy, dz = x - b[1], y - b[2], z - b[3]
		local px = math.abs(dx * b[4] + dy * b[7] + dz * b[10]) - b[13]
		if px > r then return 0 end
		local py = math.abs(dx * b[5] + dy * b[8] + dz * b[11]) - b[14]
		if py > r then return 0 end
		local pz = math.abs(dx * b[6] + dy * b[9] + dz * b[12]) - b[15]
		if pz > r then return 0 end
		local m = math.max(px, py, pz)
		if m <= 0 then return r - m end
		local ax, ay, az = math.max(px, 0), math.max(py, 0), math.max(pz, 0)
		return math.max(0, r - math.sqrt(ax * ax + ay * ay + az * az))
	end
	local FAR = math.sqrt(0.5 ^ 2 + (0.72 + 1.01) ^ 2) - 0.01 -- a straight arm
	local ANIM = require({ __mod = "WeaponAnims" })
	local function hilt(p, b) -- where the runtime puts the left hand (WeaponAnims.leftArmIK)
		local t = KIN.part(RIG, p, "W")
		local s = t * V3(-1, 0.56, 0)
		local rest = s + t.LookVector * 1.6 - t.UpVector * 0.6 + t.RightVector * 0.4
		return b.grip.Position + b.axis * ANIM.leftHold(b.grip.Position, b.axis, s, rest, FAR * 0.94, two), s
	end
	-- one arm at one frame: returns the wanted change of its six angles
	local function solve(arm, i, p, was, first)
		local S, E, W = arm .. "S", arm .. "E", arm .. "W"
		local other = arm == "R" and "L" or "R"
		local w = arm == "R" and wdef and not wdef.NoModel and wdef or arm == "L" and off and off.Kind == "weapon" and (off.Weapon or wdef) or nil
		local shield = arm == "L" and shieldHalf
		local sheathed = arm == "R" and o.sheathed and o.sheathed(i)
		local body = {}
		for _, k in ipairs({ "W", "N", "R", "RH", "LH" }) do table.insert(body, boxOf(p, k)) end
		local all = table.clone(body)
		for _, k in ipairs({ "RK", "LK", "RA", "LA" }) do table.insert(all, boxOf(p, k)) end
		if not first then
			for _, k in ipairs({ other .. "S", other .. "E", other .. "W" }) do
				local b = boxOf(p, k)
				for q = 13, 15, 2 do b[q] -= 0.12 end
				table.insert(body, b)
				table.insert(all, b)
			end
		end
		local keep = o.keep and o.keep(i) or 0
		if arm == "L" and not w and not shield and o.src ~= "LFist" and o.src ~= "LElbow" then keep = 0 end
		local firm = keep * (o.line or 1)
		local kA, kP = (o.soft or 0.4) + firm * 1.2, (o.loose or 0.3) + firm * 0.9
		if sheathed then kA, kP = 3, 3 end
		if arm == "L" and o.grab and o.grab(i) then kP = 2.5 end
		local axis0, spot0
		if w then local b = KIN.blade(RIG, was, w, arm, 0) axis0, spot0 = arm == "R" and o.axis or b.axis, b.grip.Position + (o.shift or V3()) * keep
		else spot0 = KIN.part(RIG, was, W) * V3(0, -0.25, 0) end
		local VARS = { { S, 1 }, { S, 2 }, { S, 3 }, { E, 1 }, { W, 1 }, { W, 2 } }
		local nv = w and 6 or 4
		local function resid()
			local r, m = {}, 0
			local function put(v) m += 1 r[m] = v end
			local cache = {}
			local e, h = KIN.part(RIG, p, E), KIN.part(RIG, p, W)
			for _, q in ipairs({ e * V3(0, 0.12, 0), e * V3(0, -0.22, 0), h * V3(0, -0.02, 0) }) do
				for _, b in ipairs(body) do put(pen(q.X, q.Y, q.Z, LIMB, b) * 3) end
			end
			local u = KIN.part(RIG, p, S) * V3(0, -0.2, 0)
			put(pen(u.X, u.Y, u.Z, LIMB, body[2]) * 3)
			if w then
				local b = KIN.blade(RIG, p, w, arm, 0)
				local g, a = b.grip.Position, b.axis
				local d = a - axis0
				put(d.X * kA) put(d.Y * kA) put(d.Z * kA)
				d = g - spot0
				put(d.X * kP) put(d.Y * kP) put(d.Z * kP)
				if not sheathed then
					local up = boxOf(p, S)
					for t = -(w.Butt or 0.4) + 0.1, w.Reach, 0.28 do
						local x, y, z = g.X + a.X * t, g.Y + a.Y * t, g.Z + a.Z * t
						for _, q in ipairs(all) do put(pen(x, y, z, BLADE, q) * 3) end
						if t > 0.7 or t < -0.6 then put(pen(x, y, z, BLADE, up) * 3) end
						put(o.air and 0 or math.max(0, FLOOR + 0.04 - y) * 3)
					end
				end
			elseif shield then
				local c = e * SHIELD_AT
				for u = -1, 1, 0.5 do for v = -1, 1, 0.5 do
					if u * u + v * v < 1.6 then
						local q = c * V3(u * shieldHalf[1], v * shieldHalf[2], -0.1)
						for _, b in ipairs(all) do put(pen(q.X, q.Y, q.Z, 0.12, b) * 4) end
						put(o.air and 0 or math.max(0, FLOOR + 0.04 - q.Y) * 2)
					end
				end end
				local d = c.LookVector - (KIN.part(RIG, was, E) * SHIELD_AT).LookVector
				put(d.X * 0.4) put(d.Y * 0.4) put(d.Z * 0.4)
			end
			if not w then
				local d = h * V3(0, -0.25, 0) - spot0
				local k = kP
				put(d.X * k) put(d.Y * k) put(d.Z * k)
				if h.Y < FLOOR + 0.2 then put((FLOOR + 0.2 - h.Y) * 3) else put(0) end
			end
			return r, m
		end
		local x0 = {}
		for v = 1, nv do x0[v] = p[VARS[v][1]][VARS[v][2]] end
		local reg = o.reg or 0.004
		local x = table.clone(x0)
		local function set_(y) for v = 1, nv do p[VARS[v][1]][VARS[v][2]] = y[v] end end
		local function extra(y) -- stay near the authored arm, inside what an elbow can do
			local s = 0
			for v = 1, nv do local d = (y[v] - was[VARS[v][1]][VARS[v][2]]) * reg s += d * d end
			local lo, hi = math.max(0, 2 - y[4]) * 0.1, math.max(0, y[4] - 145) * 0.1
			return s + lo * lo + hi * hi
		end
		local cost = 0
		for it = 1, o.iters or 4 do
			local r, m = resid()
			local e0 = extra(x)
			for k = 1, m do e0 += r[k] * r[k] end
			local J = {}
			for v = 1, nv do
				local y = table.clone(x) y[v] += 1 set_(y)
				J[v] = resid()
				for k = 1, m do J[v][k] -= r[k] end
			end
			local M = {}
			for a = 1, nv do
				M[a] = {}
				for b = 1, nv do local s, ja, jb = 0, J[a], J[b] for k = 1, m do s += ja[k] * jb[k] end M[a][b] = s end
				M[a][a] += reg * reg + 2e-6
				local s, ja = 0, J[a]
				for k = 1, m do s += ja[k] * r[k] end
				s += (x[a] - was[VARS[a][1]][VARS[a][2]]) * reg * reg
				if a == 4 then
					if x[4] < 2 then M[4][4] += 0.01 s -= (2 - x[4]) * 0.01 elseif x[4] > 145 then M[4][4] += 0.01 s += (x[4] - 145) * 0.01 end
				end
				M[a][nv + 1] = -s
			end
			for a = 1, nv do
				local q = a
				for b = a + 1, nv do if math.abs(M[b][a]) > math.abs(M[q][a]) then q = b end end
				M[a], M[q] = M[q], M[a]
				for b = 1, nv do if b ~= a then local f = M[b][a] / M[a][a] for c = a, nv + 1 do M[b][c] -= f * M[a][c] end end end
			end
			local size, done = 1, true
			for _ = 1, 4 do
				local y, big = {}, 0
				for a = 1, nv do local d = math.clamp(M[a][nv + 1] / M[a][a], -20, 20) * size y[a] = x[a] + d big = math.max(big, math.abs(d)) end
				set_(y)
				local r2, m2 = resid()
				local e = extra(y)
				for k = 1, m2 do e += r2[k] * r2[k] end
				cost = math.min(e, e0)
				if e < e0 then x = y done = big < 0.15 or e0 - e < 1e-5 break end
				size *= 0.35
			end
			set_(x)
			if done then break end
		end
		set_(x0)
		local d = {}
		for v = 1, 6 do d[v] = v <= nv and x[v] - x0[v] or 0 end
		return d, cost
	end

	-- The left arm that holds the hilt of a two-handed weapon has one freedom left: how far the elbow swings
	-- round the line from shoulder to hand (phi, 0 = down and out). The rest follows WeaponAnims.leftArmIK.
	local L1, L2 = V3(-0.5, -0.72, 0).Magnitude, 1.01
	local function ring(t, s, at) -- the circle the elbow can stand on
		local to = at - s
		local far = to.Magnitude
		local dir = to.Unit
		local d = math.clamp(far, math.abs(L1 - L2) + 0.05, FAR)
		local c = math.clamp((L1 * L1 + d * d - L2 * L2) / (2 * L1 * d), -1, 1)
		local a = t:VectorToWorldSpace(V3(-0.6, -1, 0.2))
		a = a - dir * a:Dot(dir)
		a = a.Magnitude > 1e-3 and a.Unit or t.RightVector * -1
		return { s = s, dir = dir, d = d, far = far, mid = s + dir * (c * L1), r = math.sqrt(1 - c * c) * L1, a = a, b = dir:Cross(a) }
	end
	local function leftArm(t, g, phi)
		local q = math.rad(phi)
		local elbow = g.mid + g.a * (math.cos(q) * g.r) + g.b * (math.sin(q) * g.r)
		local u, f = (elbow - g.s).Unit, (g.s + g.dir * g.d - elbow).Unit
		local side = u - f * u:Dot(f)
		local x = t.RightVector
		if side.Magnitude > 1e-3 then
			local want = math.clamp(-0.5 / L1 / side.Magnitude, -1, 1)
			side = side.Unit
			local up = f:Cross(side)
			x = side * want - up * math.sqrt(1 - want * want)
		end
		local across = u * L1 + x * 0.5
		local ua = CFrame.fromMatrix(V3(0, 0, 0), x, (across - x * across:Dot(x)).Unit * -1)
		local up = f * -1
		local lx = x - up * x:Dot(up)
		local la = CFrame.fromMatrix(V3(0, 0, 0), lx.Unit, up)
		return CFrame.new(g.s - ua:VectorToWorldSpace(V3(0.5, 0.39, 0))) * ua, CFrame.new(elbow + f * 0.26) * la, CFrame.new(elbow + f * 0.885) * la, elbow
	end
	-- the pose angles that put the elbow there (the runtime only reads the side it is on): no sideways sweep, so nothing flips over
	local function poseOf(t, s, elbow)
		local e = t:VectorToObjectSpace(elbow - s)
		local x = math.acos(math.clamp(-e.Y / 0.72, -1, 1))
		local y = math.atan2(-e.X, -e.Z) - math.atan2(0.5, 0.72 * math.sin(x))
		return math.deg(x), math.deg(y)
	end
	local function phiOf(p) -- where the pose has the elbow now
		local t = KIN.part(RIG, p, "W")
		local at, s = hilt(p, KIN.blade(RIG, p, wdef, "R", 0))
		local g = ring(t, s, at)
		local e = KIN.part(RIG, p, "LS") * V3(0, -0.33, 0) - s
		return math.deg(math.atan2(e:Dot(g.b), e:Dot(g.a)))
	end
	local function asBox(c, h) return { c.X, c.Y, c.Z, c.a, c.b, c.c, c.d, c.e, c.f, c.g, c.h, c.i, h[1] - 0.12, h[2], h[3] - 0.12 } end
	local RIGHT = { { "RS", 1 }, { "RS", 2 }, { "RS", 3 }, { "RE", 1 }, { "RW", 1 }, { "RW", 2 } }
	-- both arms at one frame: six angles of the right arm and phi
	local function both(i, p, was)
		local t = KIN.part(RIG, p, "W")
		local body, legs = {}, {}
		for _, k in ipairs({ "W", "N", "R", "RH", "LH" }) do table.insert(body, boxOf(p, k)) end
		for _, k in ipairs({ "RK", "LK", "RA", "LA" }) do table.insert(legs, boxOf(p, k)) end
		local keep = o.keep and o.keep(i) or 0
		local firm = keep * (o.line or 1)
		local kA, kP = (o.soft or 0.4) + firm * 1.2, (o.loose or 0.3) + firm * 0.7
		local b0 = KIN.blade(RIG, was, wdef, "R", 0)
		local axis0, spot0 = o.axis or b0.axis, b0.grip.Position + (o.shift or V3()) * keep
		local reg = o.reg or 0.004
		local home = {}
		for v, j in ipairs(RIGHT) do home[v] = was[j[1]][j[2]] end
		local ROOM = LIMB + 0.06
		local B = {}
		local function arm(r, m, ua, la, ha)
			local balls = { la * V3(0, 0.12, 0), la * V3(0, -0.22, 0), ha * V3(0, -0.02, 0) }
			for _, q in ipairs(balls) do
				for _, b in ipairs(body) do m += 1 r[m] = pen(q.X, q.Y, q.Z, ROOM, b) * 3 end
			end
			local q = ua * V3(0, -0.2, 0)
			m += 1 r[m] = pen(q.X, q.Y, q.Z, ROOM, body[2]) * 3
			return m, balls
		end
		-- the right arm and the weapon
		function B.right()
			local r = {}
			local ua, la, ha = KIN.part(RIG, p, "RS"), KIN.part(RIG, p, "RE"), KIN.part(RIG, p, "RW")
			local m = arm(r, 0, ua, la, ha)
			local function put(v) m += 1 r[m] = v end
			local b = KIN.blade(RIG, p, wdef, "R", 0)
			local g, a = b.grip.Position, b.axis
			local d = a - axis0
			put(d.X * kA) put(d.Y * kA) put(d.Z * kA)
			d = g - spot0
			put(d.X * kP) put(d.Y * kP) put(d.Z * kP)
			local own = { asBox(ua, HALF.S), asBox(la, HALF.E), asBox(ha, HALF.W_) }
			local pts = {}
			for q = -(wdef.Butt or 0.4) + 0.1, wdef.Reach, 0.28 do
				local x, y, z = g.X + a.X * q, g.Y + a.Y * q, g.Z + a.Z * q
				table.insert(pts, { x, y, z })
				for _, k in ipairs(body) do put(pen(x, y, z, BLADE, k) * 3) end
				for _, k in ipairs(legs) do put(pen(x, y, z, BLADE, k) * 3) end
				local free = q > 0.7 or q < -0.6
				put(free and pen(x, y, z, BLADE, own[1]) * 3 or 0)
				put(free and pen(x, y, z, BLADE, own[2]) * 3 or 0)
				put(o.air and 0 or math.max(0, FLOOR + 0.04 - y) * 3)
			end
			local at, s = hilt(p, b)
			for _, k in ipairs(body) do put(pen(at.X, at.Y, at.Z, 0.36, k) * 3) end
			put(math.max(0, (at - s).Magnitude - 1.68) * 5) put(math.max(0, (at - s).Magnitude - 1.76) * 14) -- a straight arm snaps: always leave some bend
			for v = 1, 6 do put((p[RIGHT[v][1]][RIGHT[v][2]] - home[v]) * reg) end
			local e = p.RE[1]
			put(math.max(0, 2 - e) * 0.1) put(math.max(0, e - 145) * 0.1)
			local x = p.RS[1]
			put(math.max(0, -25 - x, x - 190) * 0.05)
			return { r = r, m = m, pts = pts, at = at, own = own, ring = ring(t, s, at) }
		end
		-- the left arm for one phi
		function B.left(R, phi, r, m)
			local ua, la, ha = leftArm(t, R.ring, phi)
			local balls
			m, balls = arm(r, m, ua, la, ha)
			for k = 1, 2 do local q = balls[k] for j = 1, 3 do m += 1 r[m] = pen(q.X, q.Y, q.Z, LIMB - 0.06, R.own[j]) * 2 end end
			local q = balls[3]
			m += 1 r[m] = pen(q.X, q.Y, q.Z, LIMB - 0.06, R.own[1]) * 2
			local own = { asBox(ua, HALF.S), asBox(la, HALF.E) }
			for _, w in ipairs(R.pts) do
				local x, y, z = w[1] - R.at.X, w[2] - R.at.Y, w[3] - R.at.Z
				local far = x * x + y * y + z * z > 0.36
				for j = 1, 2 do m += 1 r[m] = far and pen(w[1], w[2], w[3], BLADE, own[j]) * 3 or 0 end
			end
			local w = (phi + 180) % 360 - 180
			m += 1 r[m] = w * 0.004 -- elbows hang
			m += 1 r[m] = math.max(0, w - 130, -60 - w) * 0.06 -- and a shoulder only turns so far
			return m
		end
		return B
	end
	local function sum2(r, a, m) local s = 0 for k = a, m do s += r[k] * r[k] end return s end
	local function solveBoth(i, p, was, phi, iters, near)
		local B = both(i, p, was)
		local x0 = {}
		for v, j in ipairs(RIGHT) do x0[v] = p[j[1]][j[2]] end
		x0[7] = phi
		local function set_(y) for v, j in ipairs(RIGHT) do p[j[1]][j[2]] = y[v] end end
		local function all(y)
			set_(y)
			local R = B.right()
			local m = B.left(R, y[7], R.r, R.m)
			if near then -- in step with the frames around it: no sharper a turn than the authored one
				for v = 1, 7 do
					local d, w = y[v] - near[v], near[v + 7]
					R.r[m + v] = (d - math.clamp(d, math.min(0, w), math.max(0, w))) * (v == 7 and 0.02 or 0.032)
				end
				m += 7
			end
			return R.r, m, R
		end
		local x = table.clone(x0)
		local r, m, R = all(x)
		local e = sum2(r, 1, m)
		for _ = 1, iters do
			local J = {}
			for v = 1, 6 do local y = table.clone(x) y[v] += 1 J[v] = all(y) end
			J[7] = table.create(m, 0)
			for k = 1, m do J[7][k] = r[k] end
			do
				local q = B.left(R, x[7] + 2, J[7], R.m)
				if near then J[7][q + 7] += J[7][q + 7] ~= 0 and 0.02 or 0 end
			end
			for v = 1, 7 do for k = 1, m do J[v][k] -= r[k] end end
			for k = 1, m do J[7][k] /= 2 end
			local M = {}
			for a = 1, 7 do M[a] = {} end
			for a = 1, 7 do
				local u = J[a]
				for b = a, 7 do local s, w = 0, J[b] for k = 1, m do s += u[k] * w[k] end M[a][b], M[b][a] = s, s end
				M[a][a] += 1e-5
				local s = 0
				for k = 1, m do s += u[k] * r[k] end
				M[a][8] = -s
			end
			for a = 1, 7 do
				local q = a
				for b = a + 1, 7 do if math.abs(M[b][a]) > math.abs(M[q][a]) then q = b end end
				M[a], M[q] = M[q], M[a]
				for b = 1, 7 do if b ~= a then local f = M[b][a] / M[a][a] for c = a, 8 do M[b][c] -= f * M[a][c] end end end
			end
			local size, done = 1, true
			for _ = 1, 4 do
				local y, big = {}, 0
				for a = 1, 7 do local d = math.clamp(M[a][8] / M[a][a], -20, 20) * size y[a] = x[a] + d big = math.max(big, math.abs(d)) end
				local r2, m2, R2 = all(y)
				local e2 = sum2(r2, 1, m2)
				if e2 < e then done = big < 0.15 or e - e2 < 1e-5 x, e, r, m, R = y, e2, r2, m2, R2 break end
				size *= 0.35
			end
			if done then break end
		end
		set_(x0)
		local d = {}
		for v = 1, 7 do d[v] = x[v] - x0[v] end
		return d, e
	end
	-- the elbow's best way through the whole move: every frame tries 24 places. What a jump costs is measured on
	-- the upper arm itself, as the eye sees it: how far it turns against the chest from one frame to the next
	local function elbowPath(frames, was, n, stride, first, last)
		local K = 24
		local cost, from, at = {}, {}, {}
		local before
		for i = 0, n, stride do table.insert(at, i) end
		for a, i in ipairs(at) do
			local B = both(i, frames[i], was[i])
			local R = B.right()
			cost[a], from[a] = {}, {}
			local t = KIN.part(RIG, frames[i], "W")
			local arms = {}
			for k = 1, K do
				local ua = t:Inverse() * (leftArm(t, R.ring, (k - 1) * 360 / K))
				arms[k] = { ua.RightVector, ua.UpVector, ua.LookVector }
			end
			for k = 1, K do
				local r = {}
				local phi = (k - 1) * 360 / K
				local m = B.left(R, phi, r, 0)
				local c = sum2(r, 1, m)
				local pinned = a == 1 and first or a == #at and last
				if pinned then local d = (phi - pinned + 180) % 360 - 180 c += (d / 15) ^ 2 end
				if a > 1 then
					local best
					for q = 1, K do
						local d = math.abs((q + K / 2 - 1) % K - (k + K / 2 - 1) % K) -- never round the back
						local u, w = before[q], arms[k]
						local turn = math.acos(math.clamp((u[1]:Dot(w[1]) + u[2]:Dot(w[2]) + u[3]:Dot(w[3]) - 1) / 2, -1, 1)) -- radians
						local v = cost[a - 1][q] + d * d * 0.03 + turn * turn * 2 / stride
						if not best or v < best then best = v from[a][k] = q end
					end
					c += best
				end
				cost[a][k] = c
			end
			before = arms
		end
		local k, out = 1, {}
		for q = 2, K do if cost[#at][q] < cost[#at][k] then k = q end end
		for a = #at, 1, -1 do out[at[a]] = (k - 1) * 360 / K k = from[a][k] end
		for _, i in ipairs(at) do out[i] = (out[i] + 180) % 360 - 180 end
		if first then out[0] = first end
		if last then out[at[#at]] = last end
		return out
	end
	local function holdBoth()
		for i = 0, n do for _, k in ipairs({ "RS", "RE", "RW", "LS", "LE", "LW" }) do frames[i][k] = frames[i][k] or { 0, 0, 0 } end end
		local was = {}
		for i = 0, n do was[i] = {} for k, v in pairs(frames[i]) do was[i][k] = type(v) == "table" and table.clone(v) or v end end
		local total = 0
		local function write(phi)
			local last
			for i = 0, n do
				local p = frames[i]
				local t = KIN.part(RIG, p, "W")
				local at, s = hilt(p, KIN.blade(RIG, p, wdef, "R", 0))
				local g = ring(t, s, at)
				local _, _, _, elbow = leftArm(t, g, phi[i])
				local x, y = poseOf(t, s, elbow)
				y = last and last + (y - last + 180) % 360 - 180 or (y + 180) % 360 - 180
				last = y
				p.LS = { x, y, 0 }
				p.LE = { math.deg(math.acos(math.clamp((elbow - s).Unit:Dot((s + g.dir * g.d - elbow).Unit), -1, 1))), 0, 0 }
			end
		end
		if n == 0 then
			local phi = elbowPath(frames, was, 0, 1)
			local d
			for _ = 1, 3 do
				d, total = solveBoth(0, frames[0], was[0], phi[0], 6)
				for v, j in ipairs(RIGHT) do frames[0][j[1]][j[2]] += d[v] end
				phi[0] += d[7]
			end
			write(phi)
			return total
		end
		-- D[i] = what frame i adds to the seven authored values; the elbow starts on its best path
		local ends = { phiOf(frames[0]), phiOf(frames[n]) }
		local base = elbowPath(frames, was, n, 1, o.pin and ends[1], o.pin and ends[2])
		local D, left, from = {}, {}, o.pin and 1 or 0
		for i = 0, n do D[i] = table.create(7, 0) end
		local function old(i, v) if v == 7 then return base[i] end return was[i][RIGHT[v][1]][RIGHT[v][2]] end
		-- between two frames: follow the authored motion where both add much the same, else go straight from one to the other
		local function between(i, v, u, w)
			local d = (D[u][v] + D[w][v]) / 2
			local q = math.clamp((math.abs(D[u][v] - D[w][v]) - 6) / 14, 0, 1)
			return d + ((old(u, v) + old(w, v)) / 2 - old(i, v)) * q
		end
		local function at(i, d)
			for v, j in ipairs(RIGHT) do frames[i][j[1]][j[2]] = was[i][j[1]][j[2]] + d[v] end
			return base[i] + d[7]
		end
		local function try(i, start, iters, alone)
			local near
			if not alone then
				near = {}
				local a, b = D[math.max(i - 2, 0)], D[math.min(i + 2, n)]
				for v = 1, 7 do
					local u, w = old(math.max(i - 2, 0), v), old(math.min(i + 2, n), v)
					near[v] = (u + w + a[v] + b[v]) / 2
					near[v + 7] = old(i, v) - (u + w) / 2
				end
			end
			local d, c = solveBoth(i, frames[i], was[i], at(i, start), iters, near)
			for v = 1, 7 do d[v] += start[v] end
			return d, c
		end
		-- Often two quite different pairs of arms fit a frame. Each frame collects what it finds from several
		-- starts, then the smoothest and cleanest chain through all of them is taken.
		local HANDS = { { 80, -13, -60, 33, -65, -37, 55 }, { 120, 0, -40, 50, -40, -20, 40 }, { 165, 0, -30, 40, -20, -20, -20 } }
		local list, tried = {}, {}
		for i = from, n - from, 2 do table.insert(list, i) end
		local function adder(got)
			return function(d, c)
				for _, g in ipairs(got) do
					local far = 0
					for v = 1, 7 do far = math.max(far, math.abs(g.d[v] - d[v])) end
					if far < 18 then -- the same way of holding it: keep the better one, so that every other way keeps its place
						if c < g.c then g.d, g.c = d, c end
						return
					end
				end
				table.insert(got, { d = d, c = c })
			end
		end
		for a, i in ipairs(list) do
			local got = {}
			local add = adder(got)
			add(try(i, table.create(7, 0), 5, true))
			if a > 1 then for _, g in ipairs(tried[a - 1]) do add(try(i, g.d, 4, true)) end end
			if got[1].c > 0.4 or a % 4 == 0 then
				for _, h in ipairs(HANDS) do
					local q = {}
					for v = 1, 7 do q[v] = h[v] - old(i, v) end
					add(try(i, q, 6, true))
					q[5], q[6] = 0, 0
					add(try(i, q, 6, true))
				end
			end
			table.sort(got, function(x, y) return x.c < y.c end)
			for k = #got, 7, -1 do got[k] = nil end
			tried[a] = got
		end
		for a = #list - 1, 1, -1 do -- and back again: a way out found late may have been open all along
			local got = tried[a]
			local add = adder(got)
			for _, g in ipairs(table.clone(tried[a + 1])) do if g.c < 8 then add(try(list[a], g.d, 3, true)) end end
			table.sort(got, function(x, y) return x.c < y.c end)
			for k = #got, 9, -1 do got[k] = nil end
		end
		local function jump(i, x, k, y, stride)
			local s = 0
			for v = 1, 7 do
				local a, b = old(i, v), old(k, v)
				local d = math.max(0, math.abs(b + y[v] - a - x[v]) - math.abs(b - a) - 5 * stride)
				s += (d * (v == 7 and 0.05 or 0.09)) ^ 2
			end
			return s
		end
		local zero = table.create(7, 0)
		for a, got in ipairs(tried) do
			for _, g in ipairs(got) do
				g.sum = g.c
				if a == 1 then
					if from == 1 then g.sum += jump(0, zero, 1, g.d, 1) end
				else
					local best
					for q, h in ipairs(tried[a - 1]) do
						local v = h.sum + jump(list[a - 1], h.d, list[a], g.d, 2)
						if not best or v < best then
							local far, mid, i = 0, {}, list[a] - 1
							for k = 1, 7 do
								local u, w = old(i - 1, k) + h.d[k], old(i + 1, k) + g.d[k]
								far = math.max(far, math.abs(u - w))
								mid[k] = (u + w) / 2 - old(i, k)
							end
							if far > 30 then -- what lies between the two: arms cannot change sides through the chest
								local _, c = solveBoth(i, frames[i], was[i], at(i, mid), 0)
								v += c
							end
							if not best or v < best then best = v g.from = q end
						end
					end
					g.sum += best
				end
				if a == #tried and o.pin then g.sum += jump(list[a], g.d, n, zero, n - list[a]) end
			end
		end
		do
			local k = 1
			local last = tried[#tried]
			for q, g in ipairs(last) do if g.sum < last[k].sum then k = q end end
			for a = #tried, 1, -1 do local g = tried[a][k] D[list[a]] = g.d k = g.from end
		end
		for pass = 1, o.passes or 4 do
			total = 0
			for a = 1, #list do
				local i = list[pass % 2 == 0 and #list + 1 - a or a]
				local d, c = try(i, D[i], 3)
				D[i] = d
				total += c
			end
		end
		for i = 1, n - 1 do if (i - from) % 2 == 1 then for v = 1, 7 do D[i][v] = between(i, v, i - 1, math.min(i + 1, n)) end end end
		local phi = {}
		for _ = 1, 2 do
			local E = {}
			for i = 0, n do
				E[i] = {}
				for v = 1, 7 do E[i][v] = (i == 0 or i == n) and D[i][v] or (D[i][v] + between(i, v, i - 1, i + 1)) / 2 end
			end
			D = E
		end
		if (o.line or 1) > 1 then -- smoothing angles bends a straight line: put every frame of the stab back on it
			for i = from, n - from do
				local q = math.clamp((o.keep(i) - 0.15) / 0.6, 0, 1)
				if q > 0 then local d = try(i, D[i], 4, true) for v = 1, 7 do D[i][v] += (d[v] - D[i][v]) * q end end
			end
		end
		-- the right arm is settled: once more the elbow's best way, now round the weapon where it really is
		for i = 0, n do at(i, D[i]) end
		phi = elbowPath(frames, frames, n, 1, o.pin and ends[1], o.pin and ends[2])
		for _ = 1, 3 do
			local e = { [0] = phi[0], [n] = phi[n] }
			for i = 1, n - 1 do e[i] = (phi[i - 1] + 2 * phi[i] + phi[i + 1]) / 4 end
			phi = e
		end
		write(phi)
		if UNCLIP_DEBUG then
			for i = 0, n, 2 do
				local _, c = solveBoth(i, frames[i], was[i], phi[i], 0)
				local at, s = hilt(frames[i], KIN.blade(RIG, frames[i], wdef, "R", 0))
				local t = {}
				for _, k in ipairs({ "RS", "RE", "RW", "LS", "LE" }) do local a, b = frames[i][k], was[i][k] table.insert(t, k .. string.format("(%.0f %.0f %.0f)<%.0f %.0f %.0f>", a[1], a[2] or 0, a[3] or 0, b[1], b[2] or 0, b[3] or 0)) end
				print(string.format("## %d cost %.2f far %.2f phi %.0f %s", i, c, (at - s).Magnitude, phi[i], table.concat(t, " ")))
			end
		end
		return total
	end

	local JOBS = { "S", "S", "S", "E", "W", "W" }
	local AX = { 1, 2, 3, 1, 1, 2 }
	local total = 0 -- grab(i): the free hand is holding something there
	local main = (o.src == "L" or o.src == "LFist" or o.src == "LElbow") and "L" or "R"
	if two then main = "R" end
	if two and o.hold ~= false then return holdBoth() end
	local firstWas
	for _, arm in ipairs({ main, main == "R" and "L" or "R" }) do
		local was = {}
		for i = 0, n do was[i] = {} for k, v in pairs(frames[i]) do was[i][k] = type(v) == "table" and table.clone(v) or v end end
		for i = 0, n do for _, k in ipairs({ "S", "E", "W" }) do frames[i][arm .. k] = frames[i][arm .. k] or { 0, 0, 0 } was[i][arm .. k] = was[i][arm .. k] or { 0, 0, 0 } end end
		if arm == main then firstWas = was end
		local passes = n == 0 and 12 or (o.passes or 5)
		for pass = 1, passes do
			local d = {}
			local sum = 0
			for i = 0, n, 2 do local c d[i], c = solve(arm, i, frames[i], was[i], arm == main) sum += c end
			if pass == passes then total += sum end
			for i = 1, n - 1, 2 do d[i] = {} for v = 1, 6 do d[i][v] = (d[i - 1][v] + d[i + 1][v]) / 2 end end
			if n % 2 == 1 then d[n] = d[n - 1] end
			local wide = n == 0 and 0 or pass < passes - 1 and 5 or pass < passes and 3 or 2
			for i = 0, n do
				local q = 1
				if o.pin and n > 0 then q = math.clamp(math.min(i, n - i) / 6, 0, 1) q = q * q * (3 - 2 * q) end
				for v = 1, 6 do
					local s, ws = 0, 0
					for k = -wide, wide do
						local e = d[math.clamp(i + k, 0, n)]
						local g = wide + 1 - math.abs(k)
						s += e[v] * g ws += g
					end
					frames[i][arm .. JOBS[v]][AX[v]] += s / ws * q
				end
			end
		end
	end
	if (o.line or 1) > 1 then
		local arm = main
		for i = 1, n - 1 do
			local q = math.clamp((o.keep(i) - 0.15) / 0.6, 0, 1)
			if q > 0 then
				local d = solve(arm, i, frames[i], firstWas[i], true)
				for v = 1, 6 do frames[i][arm .. JOBS[v]][AX[v]] += d[v] * q end
			end
		end
	end
	return total -- what is left of the trouble
end

-- A stab must travel along its own line. It is solved twice: first freely, to find where beside the authored
-- line the arms are comfortable, then on that line, moved over as a whole and held firmly.
function Unclip(KIN, frames, n, o)
	if not o.line or o.line == 1 then return unclip(KIN, frames, n, o) end
	local RIG, V3 = KIN.stockRig(1), Vector3.new
	local arm = (o.src == "L" and not (o.wdef.TwoHanded and o.wdef.LeftHand)) and "L" or "R"
	local w = arm == "L" and o.wdef.OffHand and o.wdef.OffHand.Weapon or o.wdef
	local line = o.line
	local try = {}
	for i = 0, n do try[i] = {} for k, v in pairs(frames[i]) do try[i][k] = type(v) == "table" and table.clone(v) or v end end
	o.line = 1
	unclip(KIN, try, n, o)
	local sum, count = V3(), 0
	for i = 0, n do
		if o.keep(i) > 0.9 then
			sum += KIN.blade(RIG, try[i], w, arm, 0).grip.Position - KIN.blade(RIG, frames[i], w, arm, 0).grip.Position
			count += 1
		end
	end
	o.line, o.shift = line, sum / math.max(1, count)
	return unclip(KIN, frames, n, o)
end

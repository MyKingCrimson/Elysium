-- The choreographer: whole exchanges written as pictures, not as joint angles. A pose names where the fist is, where the
-- blade points, how the body is turned and where the feet stand; both arms and both legs are solved for it. Used to try out
-- a weapon's way of fighting on film before it becomes a moveset (scenes in fights.luau).
--   Space of a pose: the root part, right +X, up +Y, ahead -Z, studs (head 1.5 up, shoulders 0.8, hips -1).
--   h fist, d blade, W and R = { lean back, turn left, tilt } in degrees, s = studs the hips have sunk, l = the free fist,
--   e = where the elbow is drawn to, from the shoulder.
--!nocheck
local R_ = function(n) return require({ __mod = n }) end
local KIN, ANIM, WEAPONS = R_("Kinematics"), R_("WeaponAnims"), R_("WeaponData")
local RIG, V3 = KIN.stockRig(1), Vector3.new
local ANKLE = -3 + KIN.Leg.Ankle
local SAYA = CFrame.new(-0.8, 0.15, -0.72) * CFrame.Angles(math.rad(121), 0, math.rad(17)) -- as CombatServer hangs it
local function smooth(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end

local function curve(p) -- monotone cubic through { t, v }: rests stay still, nothing overshoots
	local n = #p
	local h, d, m = {}, {}, { 0 }
	for i = 1, n - 1 do h[i] = p[i + 1][1] - p[i][1] d[i] = (p[i + 1][2] - p[i][2]) / h[i] end
	for i = 2, n - 1 do
		if d[i - 1] * d[i] <= 0 then m[i] = 0 else
			local a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
			m[i] = (a + b) / (a / d[i - 1] + b / d[i])
		end
	end
	m[n] = 0
	return function(t)
		if n == 1 or t <= p[1][1] then return p[1][2] end
		if t >= p[n][1] then return p[n][2] end
		local i = 1
		while t > p[i + 1][1] do i += 1 end
		local u = (t - p[i][1]) / h[i]
		local u2, u3 = u * u, u * u * u
		return (2 * u3 - 3 * u2 + 1) * p[i][2] + (u3 - 2 * u2 + u) * h[i] * m[i] + (3 * u2 - 2 * u3) * p[i + 1][2] + (u3 - u2) * h[i] * m[i + 1]
	end
end

-- how many frames each part is ahead of (-) or behind (+) the blow and its follow-through: hips first, blade last
local LAG = { hit = { R = -1, s = -0.8, W = -0.5, h = 0, d = 0.2, l = 0.6 }, follow = { R = 0, s = 0, W = 0.8, h = 1.2, d = 2, l = 2.4 }, out = { R = 0, s = 0, W = 1, h = 2, d = 3, l = 3 } }

Choreo = {}
Choreo.__index = Choreo
function Choreo.new(weapon, guard, feet)
	local c = setmetatable({ wdef = WEAPONS[weapon], t = 0, tr = {}, guard = guard, marks = {}, hits = {}, steps = { R = {}, L = {} }, rolls = {}, root = { { 0, 0, 0, 0 } }, stand = feet, foe = 1e9 }, Choreo)
	c:key(0, guard)
	c:key(0, { lw = { c.wdef.TwoHanded and 0 or 1, 0, 0 }, l = not guard.l and { -1.3, 0.3, -1.2 } or nil })
	return c
end
function Choreo:key(t, pose, kind)
	for f, v in pairs(pose) do
		local tr = self.tr[f]
		if not tr then tr = {} self.tr[f] = tr end
		local at = t + ((kind and LAG[kind] or {})[f] or 0)
		local last = tr[#tr]
		if last and at <= last[1] + 0.3 then at = last[1] + 0.3 end
		table.insert(tr, { at, v })
	end
end
function Choreo:at(field, t) return self.now and self.now[field] and self.now[field](t) end
function Choreo:rootNow() return self.root[#self.root] end
-- a rest: whatever was set last still holds at t
local OWN = { g = true, k = true, kw = true } -- the scabbard and the kicking foot keep their own time
function Choreo:still(t) for f, tr in pairs(self.tr) do local l = tr[#tr] if t > l[1] + 0.3 and not OWN[f] then table.insert(tr, { t, l[2] }) end end end

--[[ m = { id, travel, hold, active, rec, rest, at = share of the active window in which it lands, pause, hit, follow, out (nil: guard),
     via = { { frame, pose } } on the way to the pause, mid = { { frames after the hold, pose } } between pause and blow,
     go = studs ahead, side, turn (degrees to the left), when = { from, to }; feet = { { foot, from, to, x, z, lift } } seen from the body at the end of the step ]]
function Choreo:move(m)
	local t0 = self.t
	local P, H = t0 + m.travel, t0 + m.travel + m.hold
	local hitAt = H + m.active * (m.at or 0.5)
	local E = H + m.active
	local len = m.travel + m.hold + m.active + m.rec
	self:still(t0)
	for _, v in ipairs(m.via or {}) do self:key(t0 + v[1], v[2]) end
	self:key(P, m.pause)
	-- the pause breathes: the trunk draws back two degrees more, nothing else moves
	local w = m.pause.W or self.tr.W[#self.tr.W][2]
	local toward = m.hit.W and w[2] - m.hit.W[2] or 1
	self:still(H - 0.6)
	self.tr.W[#self.tr.W][2] = { w[1] + 1.2, w[2] + math.sign(toward) * 2, w[3] }
	for _, v in ipairs(m.mid or {}) do self:key(H + v[1], v[2]) end
	self:key(hitAt, m.hit, "hit")
	self:key(E + 1, m.follow, "follow")
	if m.rest and m.rest > 0 then self:still(E + 1 + m.rest) end
	for _, v in ipairs(m.after or {}) do self:key(E + v[1], v[2]) end
	local out = m.out or self.guard
	self:key(t0 + len - (m.settle or 1), out, "out")
	-- the way of the body
	local r = self:rootNow()
	local go = m.free and m.go or math.min(m.go or 0, math.max(0, self.foe - (self.near or 3) + r[3]))
	local a, b = t0 + (m.when and m.when[1] or m.travel + m.hold - 1), t0 + (m.when and m.when[2] or m.travel + m.hold + m.active)
	table.insert(self.root, { a, r[2], r[3], r[4] })
	local y = math.rad(r[4])
	local function put(t, x, z, turn) table.insert(self.root, { t, r[2] + math.cos(y) * x + math.sin(y) * -z, r[3] - math.sin(y) * x - math.cos(y) * z, r[4] + turn }) end
	if m.path then for _, p in ipairs(m.path) do put(t0 + p[1], p[2], p[3], p[4]) end else put(b, m.side or 0, go, m.turn or 0) end
	for _, f in ipairs(m.feet or {}) do table.insert(self.steps[f[1]], { t0 + f[2], t0 + f[3], f[4], f[5], f[6] or 0.18 }) end
	table.insert(self.marks, { t0, m.id, P = P, H = H, hit = hitAt, E = E, stop = m.stop or 3, react = m.react })
	if m.blade ~= false then table.insert(self.rolls, { a = P, b = E + 2, from = H, to = E }) end
	for _, v in ipairs(m.sheath or {}) do self:key(t0 + v[1], { g = { v[2], v[3], v[4] or 0 } }) end -- { weight in the scabbard, studs drawn, hand open }
	for _, v in ipairs(m.lift or {}) do self:key(t0 + v[1], { k = { v[2], v[3], v[4] }, kw = { v[5], v[6] or 0, 0 } }) end -- the kicking foot, its weight and tilt
	self.t = t0 + len
end

local function rot(p, y) return V3(math.cos(y) * p.X + math.sin(y) * p.Z, p.Y, -math.sin(y) * p.X + math.cos(y) * p.Z) end

-- An arm: the fist goes to `spot`, the weapon lies along `ax` (firm 0..1: how much the wrist cares), the elbow is drawn to `hint`.
-- Two bones and a hinge, solved in one step, so the same picture always gives the same arm. Returns the hand and what it falls short.
local PALM = 0.375
local UP, LOW, OUT = 0.72, 0.76, 0.5
local function frame(x, y) -- a rotation from a first direction and one roughly beside it
	x = x.Unit
	y = (y - x * x:Dot(y)).Unit
	return CFrame.fromMatrix(V3(0, 0, 0), x, y, x:Cross(y))
end
local function arm(chest, side, spot, ax, firm, hint, swing, held, was)
	local sg = side == "R" and 1 or -1
	local S = chest * V3(sg, 0.56, 0)
	hint = V3(hint.X * sg, hint.Y, hint.Z).Unit
	was = was and was[side] -- a joint near a dead point goes on the way it was going
	if was then hint += was.elbow * 0.7 end
	local wrist = was and spot + was.up * held or spot + (S - spot).Unit * held
	local e0 = V3(sg * OUT, -UP, 0)
	local U, bend, H, at, elbow, fore
	for _ = 1, 14 do
		local to = wrist - S
		local d = math.clamp(to.Magnitude, 0.62, 1.555)
		bend = math.acos(math.clamp((d * d - OUT * OUT - UP * UP - LOW * LOW) / (2 * UP * LOW), -0.8, 0.9995))
		local w0 = e0 + V3(0, -math.cos(bend), -math.sin(bend)) * LOW
		local dir = CFrame.fromAxisAngle(to.Unit, math.rad(swing)):VectorToWorldSpace(hint - to.Unit * to.Unit:Dot(hint))
		U = frame(to, dir) * frame(w0, e0):Inverse()
		elbow, at = S + U * e0, S + U * w0
		fore = U * CFrame.Angles(bend, 0, 0)
		-- the hand lies across the weapon, and as straight on the forearm as that allows
		local along = fore.UpVector + fore.LookVector * 0.35
		if was then along += was.up * 0.9 end
		local up = along - ax * ax:Dot(along)
		H = fore:Lerp(CFrame.fromMatrix(V3(0, 0, 0), up.Unit:Cross(-ax), up.Unit, -ax), firm)
		wrist = wrist:Lerp(spot + H.UpVector * held, 0.5)
	end
	local hand = CFrame.new(at) * H * CFrame.new(0, -0.125, 0)
	return {
		hand = hand, short = (hand * V3(0, 0.125 - held, 0) - spot).Magnitude,
		rot = { chest.Rotation:Inverse() * U, CFrame.Angles(bend, 0, 0), fore:Inverse() * H },
		was = { elbow = (elbow - S).Unit, up = H.UpVector },
		pts = { elbow + fore.UpVector * -0.05, elbow:Lerp(at, 0.55), at, hand.Position }, up = S:Lerp(elbow, 0.75) + U.RightVector * sg * 0.12,
	}
end

local function deep(cf, hx, hy, hz, p, r) -- how far a ball sinks into a box
	local q = cf:PointToObjectSpace(p)
	local x, y, z = math.abs(q.X) - hx, math.abs(q.Y) - hy, math.abs(q.Z) - hz
	local out = V3(math.max(x, 0), math.max(y, 0), math.max(z, 0)).Magnitude
	return math.max(0, r - (out > 0 and out or math.max(x, y, z)))
end

-- Gauss-Newton with a step that is halved until it helps
local function settle(x, step, resid, iters)
	local n = #x
	local function cost(r) local s = 0 for _, v in ipairs(r) do s += v * v end return s end
	local r = resid(x)
	for _ = 1, iters do
		local J, M = {}, {}
		for a = 1, n do x[a] += step[a] local q = resid(x) x[a] -= step[a] J[a] = {} for k = 1, #r do J[a][k] = q[k] - r[k] end end
		for a = 1, n do M[a] = {} for b = 1, n do local s = 0 for k = 1, #r do s += J[a][k] * J[b][k] end M[a][b] = s end M[a][a] += 1e-6 local s = 0 for k = 1, #r do s += J[a][k] * r[k] end M[a][n + 1] = -s end
		for a = 1, n do
			local q = a for b = a + 1, n do if math.abs(M[b][a]) > math.abs(M[q][a]) then q = b end end
			M[a], M[q] = M[q], M[a]
			for b = 1, n do if b ~= a then local m = M[b][a] / M[a][a] for c = a, n + 1 do M[b][c] -= m * M[a][c] end end end
		end
		local size, was, done = 1, cost(r), true
		for _ = 1, 4 do
			local y = {} for a = 1, n do y[a] = x[a] + math.clamp(M[a][n + 1] / M[a][a], -12, 12) * step[a] * size end
			local q = resid(y)
			if cost(q) < was then x, r, done = y, q, cost(q) > was * 0.995 break end
			size *= 0.4
		end
		if done then break end
	end
	return x
end

function Choreo:build(tail)
	local N = math.ceil(self.t + (tail or 30))
	local now = {}
	for f, tr in pairs(self.tr) do
		local c = {}
		for k = 1, (type(tr[1][2]) == "table" and 3 or 1) do
			local p = {}
			for _, q in ipairs(tr) do table.insert(p, { q[1], type(q[2]) == "table" and q[2][k] or type(q[2]) == "number" and q[2] or 0 }) end
			c[k] = curve(p)
		end
		now[f] = c
	end
	local function get(f, t) local c = now[f] if not c then return nil end return c[3] and V3(c[1](t), c[2](t), c[3](t)) or c[1](t) end
	local rootC = {}
	for k = 2, 4 do local p = {} for _, q in ipairs(self.root) do
		if #p > 0 and q[1] <= p[#p][1] + 0.05 then p[#p][2] = q[k] else table.insert(p, { q[1], q[k] }) end end rootC[k] = curve(p) end
	local function root(t) return CFrame.new(rootC[2](t), 3, rootC[3](t)) * CFrame.Angles(0, math.rad(rootC[4](t)), 0) end
	-- feet: spots on the ground, kept until the next step
	local spots = {}
	for s, list in pairs(self.steps) do
		table.sort(list, function(a, b) return a[1] < b[1] end)
		local at = V3(self.stand[s][1], ANKLE + 3, self.stand[s][2])
		spots[s] = { first = at }
		for _, q in ipairs(list) do table.insert(spots[s], { q[1], q[2], root(q[2]) * V3(q[3], ANKLE, q[4]), q[5] }) end
	end
	local wdef = self.wdef
	local two = wdef.TwoHanded and wdef.LeftHand
	local held = 0.125 - KIN.held(wdef).Y
	local F = {}
	local prev
	for i = 0, N do
		local p = {}
		local W, R, s = get("W", i), get("R", i), get("s", i) or 0
		p.R, p.W = { R.X, R.Y, R.Z }, { W.X, W.Y, W.Z }
		p.drop, p.yaw = s, 0
		local rcf = root(i)
		-- legs
		local pel = KIN.part(RIG, { R = p.R, drop = s }, "R")
		for _, side in ipairs({ "R", "L" }) do
			local pos, up = spots[side].first, 0
			for _, q in ipairs(spots[side]) do
				if i >= q[1] then
					local u = math.clamp((i - q[1]) / math.max(1, q[2] - q[1]), 0, 1)
					pos = pos:Lerp(q[3], u * u * (3 - 2 * u))
					up = u < 1 and q[4] * math.sin(math.pi * u ^ 0.8) or 0
				end
			end
			local g = rcf:PointToObjectSpace(V3(pos.X, 3 + ANKLE + up, pos.Z))
			local toe = up * 30
			local kw = side == "R" and get("kw", i)
			if kw and kw.X > 0 then g = g:Lerp(get("k", i), kw.X) toe += (kw.Y - toe) * kw.X end
			local sg = side == "R" and 1 or -1
			local hip = pel * V3(sg * KIN.Leg.HipX, KIN.Leg.HipY, 0)
			local far = KIN.Leg.Thigh + KIN.Leg.Shin - 0.03
			if (g - hip).Magnitude > far and not (kw and kw.X > 0.5) then -- the heel comes up when the hips have gone too far
				local flat = V3(g.X - hip.X, 0, g.Z - hip.Z)
				local need = math.clamp((flat.Magnitude - math.sqrt(math.max(0.01, far * far - (hip.Y - g.Y) ^ 2))) * 0.6, 0, 0.5)
				g += V3(0, need, 0) toe += need * 75
				local h = hip.Y - g.Y
				local max = math.sqrt(math.max(0.01, far * far - h * h))
				flat = V3(g.X - hip.X, 0, g.Z - hip.Z)
				if flat.Magnitude > max then flat = flat.Unit * max g = V3(hip.X + flat.X, g.Y, hip.Z + flat.Z) end
			end
			local l = pel:PointToObjectSpace(g)
			local hx, hz, k, ax, az = KIN.legIK(sg, l.X, l.Y, l.Z, pel, toe)
			p[side .. "H"], p[side .. "K"], p[side .. "A"] = { hx, 0, hz }, { k, 0, 0 }, { ax, 0, az }
		end
		-- the head keeps its eyes on the opponent
		local look = get("look", i)
		p.N = { math.clamp(-(R.X + W.X) * 0.75, -40, 42), math.clamp(-(R.Y + W.Y) * 0.92 + (look or 0), -80, 80), math.clamp(-(R.Z + W.Z) * 0.6, -25, 25) }
		-- the weapon
		local shift = V3(0, -s, 0)
		local goal, axis = get("h", i) + shift, get("d", i).Unit
		local g = get("g", i)
		local saya = KIN.part(RIG, p, "R") * SAYA
		local open = g and g.Z or 0
		if g and g.X > 0 then
			local at = saya * V3(0, -g.Y - 0.3, 0)
			goal, axis = goal:Lerp(at, g.X), axis:Lerp(saya.UpVector, g.X).Unit
		end
		local fist = goal
		if open > 0 then fist = goal + (saya.UpVector * -0.35 + V3(0.45, 0.28, -0.25)) * open end
		local chest, head, hips = KIN.part(RIG, p, "W"), KIN.part(RIG, p, "N"), KIN.part(RIG, p, "R")
		local thighs = { KIN.part(RIG, p, "RH"), KIN.part(RIG, p, "LH") }
		local lw = get("lw", i).X -- 1 = the free hand is where l says, 0 = on the hilt
		local told = get("l", i) + shift
		local eR, eL = get("e", i) or V3(0.55, -0.75, 0.1), get("le", i) or V3(0.5, -0.8, 0.1)
		local home = g and math.clamp(g.X, 0, 1) or 0
		local R, L, b
		local function solve(x) -- x: the fist pushed out of the way, both elbows swung, the free hand pushed
			R = arm(chest, "R", fist + V3(x[1], x[2], x[3]), axis, 1 - open * 0.4, eR, x[4], held, prev and prev.was)
			local gf = R.hand * KIN.held(wdef) * CFrame.Angles(0, math.rad(wdef.GripRoll or 0), 0)
			b = { grip = gf, axis = gf.UpVector, edge = gf:VectorToWorldSpace(wdef.Edge or V3(0, 0, -1)), tip = gf * V3(0, wdef.Reach, 0) }
			local spot = told
			if two and lw < 1 then
				local sh = chest * V3(-1, 0.56, 0)
				local sum, n = V3(0, 0, 0), 0 -- anywhere along the hilt, rather where the arm reaches it easily
				for q = 0, 8 do local c = gf.Position + gf.UpVector * (two[1] + (two[2] - two[1]) * q / 8) local w = math.exp(-8 * math.max(0, (c - sh).Magnitude - 1.6) - q * 0.12) sum += c * w n += w end
				spot = (sum / n):Lerp(told, lw)
			end
			local on = 1 - lw
			if home > 0 and two then spot = spot:Lerp((saya * CFrame.new(-0.05, 0.25, 0)).Position, math.min(1, home * 1.5)) on = 0.6 end
			L = arm(chest, "L", spot + V3(x[6], x[7], x[8]), b.axis, on, eL, x[5], PALM, prev and prev.was)
		end
		local was = prev and prev.x
		local free = math.max(lw, home)
		local function resid(x)
			solve(x)
			local r = {}
			for _, a in ipairs({ R, L }) do
				for k = 1, 4 do
					table.insert(r, 3 * deep(chest, 1, 0.8, 0.5, a.pts[k], k == 4 and 0.45 or 0.48)) table.insert(r, 2.5 * deep(head, 0.6, 0.6, 0.6, a.pts[k], 0.45))
				end
				table.insert(r, 1 * deep(head, 0.6, 0.6, 0.6, a.up, 0.4))
				table.insert(r, 8 * a.short)
				table.insert(r, 2 * deep(hips, 1, 0.2, 0.5, a.pts[4], 0.4)) table.insert(r, 2 * deep(hips, 1, 0.2, 0.5, a.pts[2], 0.4))
				for _, t in ipairs(thighs) do table.insert(r, 1.5 * deep(t, 0.5, 0.6, 0.5, a.pts[4], 0.4)) end
			end
			-- forearms through each other: only where they cross away from the hands
			for q = 1, 2 do for k = 1, 2 do table.insert(r, 1.5 * math.max(0, 0.85 - (R.pts[q] - L.pts[k]).Magnitude)) end end
			for k = 1, 2 do table.insert(r, 1.5 * math.max(0, 0.85 - (L.pts[4] - (k == 1 and R.up or R.pts[1])).Magnitude)) table.insert(r, 1.5 * math.max(0, 0.85 - (R.pts[4] - (k == 1 and L.up or L.pts[1])).Magnitude)) end
			local reach, butt = wdef.Reach, -(wdef.Butt or 0.4)
			for q = 0, 9 do
				local c = b.grip * V3(0, butt + (reach - butt) * (q / 9) ^ 1.6, 0)
				table.insert(r, 5 * (1 - home) * deep(chest, 1, 0.8, 0.5, c, 0.16)) table.insert(r, 4 * (1 - home) * deep(head, 0.6, 0.6, 0.6, c, 0.16))
				for _, t in ipairs(thighs) do table.insert(r, 1.5 * (1 - home) * deep(t, 0.5, 0.6, 0.5, c, 0.1)) end
			end
			for k = 1, 3 do table.insert(r, x[k] * (0.6 + home * 6)) table.insert(r, x[k + 5] * (0.5 + (1 - free) * 6 + home * 3)) end
			table.insert(r, x[4] * 0.0065) table.insert(r, x[5] * 0.0065)
			if was then for k = 1, 8 do table.insert(r, (x[k] - was[k]) * ((k == 4 or k == 5) and 0.006 or 0.5)) end end
			return r
		end
		p.x = settle(was and table.clone(was) or { 0, 0, 0, 0, 0, 0, 0, 0 }, { 0.03, 0.03, 0.03, 4, 4, 0.03, 0.03, 0.03 }, resid, was and 6 or 25)
		solve(p.x)
		p.rot = { RS = R.rot[1], RE = R.rot[2], RW = R.rot[3], LS = L.rot[1], LE = L.rot[2], LW = L.rot[3] }
		p.was = { R = R.was, L = L.was }
		local off = { R = R.short, L = L.short }
		if CHECK then -- how far the hands are from what was asked, and the fastest turn of a joint in this frame
			local jump, who = 0, ""
			for k, r in pairs(p.rot) do if prev then local _, a = (prev.rot[k]:Inverse() * r):ToAxisAngle() a = math.deg(math.abs(a)) if a > jump then jump, who = a, k end end end
			table.insert(CHECK, { i, off.R, off.L, jump, who })
		end
		p.root, p.b, p.open = rcf, b, open
		p.home = g and g.X > 0.97 and g.Y + 0.3 or nil
		F[i], prev = p, p
	end
	-- the edge leads every cut, and lies ready for it in the pause before
	local double = wdef.EdgeMode == "double"
	local pts = { { 0, 0 } }
	for _, q in ipairs(self.rolls) do
		local sum, n, ref = 0, 0, nil
		for i = math.floor(q.from), math.ceil(q.to) do
			local a, c, m = F[i], F[i + 1], F[i]
			local vel = c.root:PointToWorldSpace(c.b.tip) - a.root:PointToWorldSpace(a.b.tip)
			local v = m.root:VectorToObjectSpace(vel)
			local ang, sp = KIN.edgeRoll(m.b.axis, m.b.edge, v, double)
			local per = double and 180 or 360
			if sp > 0.15 then ref = ref or ang ang = ref + (ang - ref + per / 2) % per - per / 2 sum += ang * sp n += sp end
		end
		local ang = n > 0 and sum / n or 0
		local last = pts[#pts][2]
		local per = double and 180 or 360
		ang = last + (ang - last + per / 2) % per - per / 2
		if q.a > pts[#pts][1] + 1 then table.insert(pts, { q.a, ang }) end
		table.insert(pts, { q.b, ang })
	end
	table.insert(pts, { N + 1, pts[#pts][2] })
	local rollAt = curve(pts)
	for i = 0, N do F[i].roll = rollAt(i) end
	self.F, self.N = F, N
	return self
end

-- the arms of frame i as the game's joint angles (near the horizontal a shoulder has no twist there: only good enough to blend away from)
function Choreo:angles(i)
	local p, out = self.F[i], {}
	for _, key in ipairs(Body.ORDER) do
		local r = p.rot[key]
		if not r then out[key] = table.clone(p[key]) else
			local x, y, z
			if key == "RS" or key == "LS" then
				x, y, z = r:ToEulerAnglesYXZ()
				local s = math.clamp(math.sin(x), 0, 0.8)
				z = z / (1 - s)
				y += z * s
			else x, y, z = r:ToEulerAnglesXYZ() end
			out[key] = { math.deg(x), math.deg(y), math.deg(z) }
		end
	end
	return out
end

-- puts frame i on a body of body.luau
function Choreo:show(b, i)
	local p = self.F[math.min(i, self.N)]
	b.pos, b.root.CFrame = p.root.Position, p.root
	for _, key in ipairs(Body.ORDER) do
		local j = b.joints[key]
		if p.rot[key] then
			local f = j.C0.Rotation
			j.Transform = f:Inverse() * p.rot[key] * f
		else j.Transform = ANIM.toJoint(j, p[key]) end
		if key == "R" then j.Transform = ANIM.offset(j, V3(0, -p.drop, 0)) * j.Transform end
	end
	b.move, b.roll = nil, p.roll
	b:solve()
	if p.home then b.grip.CFrame = b.parts.R.CFrame * SAYA * CFrame.new(0, -p.home, 0) end -- in the scabbard, whatever the hand does
end

-- Solves the keys of moveplan.luau into joint angles and prints src/shared/MoveBank.lua. Run by moves_bake.py.
-- ARGS[1] = one move (a trial) or "".
--!nocheck
local KIN = require({ __mod = "Kinematics" })
local RIG = KIN.stockRig(1)
local V3, rad, deg = Vector3.new, math.rad, math.deg
local J = RIG.joints
local FLOOR = -3
local HALF = { R = { 1, 0.2, 0.5 }, W = { 1, 0.8, 0.5 }, N = { 0.6, 0.6, 0.6 }, S = { 0.5, 0.58, 0.5 }, E = { 0.5, 0.52, 0.5 }, HA = { 0.5, 0.15, 0.5 }, H = { 0.5, 0.61, 0.5 }, K = { 0.5, 0.59, 0.5 }, A = { 0.5, 0.15, 0.5 } }
local BLADE = 3.6
local SHIELD_AT = CFrame.new(-0.15, -0.3, 0.3) * CFrame.Angles(math.rad(-134), 0, 0) * CFrame.new(0, 0, -0.5) -- CombatServer SHIELD_C0
local RIM = { V3(0, 0, 0) }
for a = 0, 315, 45 do table.insert(RIM, V3(1.2 * math.cos(math.rad(a)), 1.2 * math.sin(math.rad(a)), 0)) end
local function v3(t) return V3(t[1], t[2], t[3]) end
local function unit(t) return v3(t).Unit end
local function step(parent, key, a) local j = J[key] return parent * j.p0 * KIN.rotation(key, a) * j.fix end

-- the trunk of a pose
local function trunk(p)
	local R = CFrame.new(0, -(p.y or 0), 0) * step(CFrame.identity, "R", p.R)
	local W = step(R, "W", p.W)
	return R, W, step(W, "N", p.N)
end

-- how deep a point sits in a box grown by r
local function pen(q, cf, h, r)
	local o = cf:PointToObjectSpace(q)
	local a, b, c = h[1] + r - math.abs(o.X), h[2] + r - math.abs(o.Y), h[3] + r - math.abs(o.Z)
	if a <= 0 or b <= 0 or c <= 0 then return 0 end
	return math.min(a, b, c)
end

-- downhill search on a short list of numbers
local function descend(x, lo, hi, cost, steps, rounds)
	local best = cost(x)
	local n = #x
	local st = table.clone(steps)
	for _ = 1, rounds do
		local moved = false
		for i = 1, n do
			local was = x[i]
			for _, d in ipairs({ st[i], -st[i] }) do
				x[i] = math.clamp(was + d, lo[i], hi[i])
				local c = cost(x)
				if c < best - 1e-9 then best = c moved = true break end
				x[i] = was
			end
		end
		-- pairs that work against each other, once no single angle helps
		if not moved then for i = 1, n - 1 do for k = i + 1, n do
			local a, b = x[i], x[k]
			local done = false
			for _, d in ipairs({ 1, -1 }) do for _, e in ipairs({ 1, -1 }) do
				if not done then
					x[i], x[k] = math.clamp(a + d * st[i], lo[i], hi[i]), math.clamp(b + e * st[k], lo[k], hi[k])
					local c = cost(x)
					if c < best - 1e-9 then best = c moved = true done = true else x[i], x[k] = a, b end
				end
			end end
		end end end
		if not moved then
			local small = true
			for i = 1, n do st[i] *= 0.5 if st[i] > 0.4 then small = false end end
			if small then break end
		end
	end
	return best
end

-- every start gets a short run, the two best are finished
local function search(starts, lo, hi, cost, steps)
	local tries = {}
	for i, x0 in ipairs(starts) do
		local x = table.clone(x0)
		for k = 1, #x do x[k] = math.clamp(x[k], lo[k], hi[k]) end
		tries[i] = { x, #starts > 2 and descend(x, lo, hi, cost, steps, 7) or 0 }
	end
	table.sort(tries, function(a, b) return a[2] < b[2] end)
	local best, bx
	for i = 1, math.min(2, #tries) do
		local c = descend(tries[i][1], lo, hi, cost, steps, 60)
		if not best or c < best then best, bx = c, tries[i][1] end
	end
	return bx, best
end

local ARMLO, ARMHI = { -80, -70, -60, 2, -80, -45, -70 }, { 195, 70, 85, 148, 260, 45, 70 }
-- side 1 right, -1 left (solved as angles of its own side). want = { at (root space), dir or nil, fing or nil }
local solveArm
function solveArm(side, R, W, N, legs, want, seed, blade, floorY, tight, near)
	local S, E, H = side > 0 and "RS" or "LS", side > 0 and "RE" or "LE", side > 0 and "RW" or "LW"
	local shield = blade == "shield"
	if shield then blade = false end
	local at, dir, fing = want.at, blade and want.dir, not shield and want.fing or nil
	local function mk(x) return { x[1], x[2] * side, x[3] * side }, { x[4], 0, 0 }, { x[5], x[7] * side, x[6] * side } end
	local wfree = not blade
	local function cost(x)
		local a, b, c = mk(x)
		local s = step(W, S, a) local e = step(s, E, b) local h = step(e, H, c)
		local tip = h * V3(0, -0.15, 0)
		local d = tip - at
		local v = d:Dot(d) * (shield and 1.5 or want.pad and 40 or 14)
		if shield then
			local c = e * SHIELD_AT
			for _, q in ipairs(RIM) do
				local pt = c * q
				v += (pen(pt, W, HALF.W, 0.15) + pen(pt, R, HALF.R, 0.15) + pen(pt, N, HALF.N, 0.15)) * 1.6
				for _, l in ipairs(legs) do v += pen(pt, l[1], l[2], 0.12) * 1.6 end
				if floorY and pt.Y < floorY then v += (floorY - pt.Y) ^ 2 * 5 end
			end
		end
		if dir then
			local ax = h.LookVector
			v += (1 - ax:Dot(dir)) * 7
			if fing then v += (1 - -h.UpVector:Dot(fing)) * 0.25 end
			local g = h * V3(0, -0.25, 0)
			for q = -2.4, BLADE, 0.45 do
				local pt = g + ax * q
				if floorY and pt.Y < floorY + 0.1 then v += (floorY + 0.1 - pt.Y) ^ 2 * 3 end
				-- behind the grip: every weapon has a hilt, only some a long shaft
				local much = q > -0.9 and 1.6 or 0.4
				if q > 0.9 then v += pen(pt, s, HALF.S, 0.06) * 1.6 end
				v += (pen(pt, W, HALF.W, 0.1) + pen(pt, R, HALF.R, 0.1) + pen(pt, N, HALF.N, 0.12)) * much
				for _, l in ipairs(legs) do v += pen(pt, l[1], l[2], 0.08) * much * 0.75 end
			end
		elseif fing then
			v += (1 - -h.UpVector:Dot(fing)) * 1.1
		end
		for _, q in ipairs({ e * V3(0, 0.2, 0), e * V3(0, -0.4, 0), tip }) do
			v += (pen(q, W, HALF.W, 0.36) + pen(q, R, HALF.R, 0.34) + pen(q, N, HALF.N, 0.34)) ^ 2 * 9
			for _, l in ipairs(legs) do v += pen(q, l[1], l[2], 0.34) ^ 2 * 7 end
			if floorY and q.Y < floorY then v += (floorY - q.Y) ^ 2 * 12 end
		end
		v += (x[2] * x[2] * 1.2 + x[3] * x[3] * 0.5 + x[7] * x[7] * 0.8) * 1e-5
		if wfree then v += (x[5] * x[5] + x[6] * x[6] * 2 + x[7] * x[7] * 3) * 6e-5 else v += (x[6] * x[6]) * 2e-5 end
		if seed then for i = 1, 7 do v += (x[i] - seed[i]) ^ 2 * (tight or 1.5e-5) end end
		return v
	end
	local best, bx
	local starts = {}
	if seed then table.insert(starts, seed) end
	if not tight and not (near and seed) then
		for _, a in ipairs({ 10, 70, 140 }) do for _, z in ipairs({ 5, 45 }) do for _, w in ipairs(blade and { -10, 90, 180 } or { 0 }) do table.insert(starts, { a, 0, z, 60, w, 0, 0 }) end end end
	end
	bx, best = search(starts, ARMLO, ARMHI, cost, tight and { 6, 6, 6, 6, 8, 5, 5 } or { 24, 14, 20, 24, 30, 14, 14 })
	if near and seed and best > 1 then return solveArm(side, R, W, N, legs, want, seed, blade, floorY) end
	local a, b, c = mk(bx)
	return { a, b, c }, bx, best
end

local LEGLO, LEGHI = { -50, -30, -40, -148, -65, -40 }, { 135, 30, 60, -3, 45, 40 }
-- want = { at = middle of the foot in root space, up = the sole's normal, look = where the toes point }
local function solveLeg(side, R, want, seed, tight)
	local H, K, A = side > 0 and "RH" or "LH", side > 0 and "RK" or "LK", side > 0 and "RA" or "LA"
	local function mk(x) return { x[1], x[2] * side, x[3] * side }, { x[4], 0, 0 }, { x[5], 0, x[6] * side } end
	local function cost(x)
		local a, b, c = mk(x)
		local f = step(step(step(R, H, a), K, b), A, c)
		local d = f.Position - want.at
		local v = d:Dot(d) * 30 + (1 - f.UpVector:Dot(want.up)) * 1.6 + (1 - f.LookVector:Dot(want.look)) * 0.5
		v += (x[2] * x[2] * 3 + x[3] * x[3] * 0.3 + x[6] * x[6]) * 2e-5
		if seed then for i = 1, 6 do v += (x[i] - seed[i]) ^ 2 * (tight or 1.5e-5) end end
		return v
	end
	local best, bx
	local starts = seed and { seed } or {}
	if not tight then for _, a in ipairs({ -10, 40, 90 }) do for _, k in ipairs({ -20, -90 }) do table.insert(starts, { a, 0, 4, k, 0, 0 }) end end end
	bx, best = search(starts, LEGLO, LEGHI, cost, tight and { 6, 4, 4, 6, 6, 4 } or { 22, 10, 12, 22, 16, 10 })
	local a, b, c = mk(bx)
	return { a, b, c }, bx, best
end

-- a foot flat on the floor, turned about its ball (toe > 0) or its heel
local function floorFoot(x, z, up, toe)
	local r = rad(math.abs(toe or 0))
	local s = (toe or 0) < 0 and -1 or 1
	local y = 0.15 * math.cos(r) + 0.5 * math.sin(r)
	local fwd = (0.5 * (1 - math.cos(r)) + 0.15 * math.sin(r)) * s -- the middle goes toward the edge that stays
	local cf = CFrame.Angles(-r * s, 0, 0)
	return { at = V3(x, FLOOR + y + (up or 0), z - fwd), up = cf.UpVector, look = cf.LookVector }
end
local function soleFoot(f)
	local up = unit(f.sole)
	local look = V3(0, 0, -1)
	if math.abs(up.Z) > 0.5 then look = V3(0, up.Z < 0 and -1 or 1, 0) if up.Z < 0 then look = V3(0, 0, -1) end end
	look = (look - up * look:Dot(up)).Unit
	return { at = v3(f.at), up = up, look = look }
end

-- cubic through uneven knots, as the game samples it (ends at rest unless the move loops)
local function spline(ts, vs, t, loop)
	local n = #ts
	local i = 1
	while i < n - 1 and ts[i + 1] <= t do i += 1 end
	local a, b = ts[i], ts[i + 1]
	local h = b - a
	local u = math.clamp((t - a) / h, 0, 1)
	local p0, p1, p2, p3, t0, t3 = nil, vs[i], vs[i + 1], nil, nil, nil
	if i > 1 then p0, t0 = vs[i - 1], ts[i - 1] elseif loop then p0, t0 = vs[n - 1], ts[n - 1] - 1 end
	if i + 2 <= n then p3, t3 = vs[i + 2], ts[i + 2] elseif loop then p3, t3 = vs[2], 1 + ts[2] end
	-- slopes that never overshoot a key (Fritsch-Butland)
	local d = (p2 - p1) / h
	local function slope(dl, hl, dr, hr) if dl * dr <= 0 then return 0 end return 3 * (hl + hr) / ((2 * hr + hl) / dl + (hr + 2 * hl) / dr) end
	local m1 = p0 and slope((p1 - p0) / (a - t0), a - t0, d, h) or d * 0.6
	local m2 = p3 and slope(d, h, (p3 - p2) / (t3 - b), t3 - b) or d * 0.6
	local u2, u3 = u * u, u * u * u
	return (2 * u3 - 3 * u2 + 1) * p1 + (u3 - 2 * u2 + u) * h * m1 + (3 * u2 - 2 * u3) * p2 + (u3 - u2) * h * m2
end

local function lowest(R, W, N, limbs)
	local low = math.huge
	local function box(cf, h) low = math.min(low, cf.Y - math.abs(cf.RightVector.Y) * h[1] - math.abs(cf.UpVector.Y) * h[2] - math.abs(cf.LookVector.Y) * h[3]) end
	box(R, HALF.R) box(W, HALF.W) box(N, HALF.N)
	for _, l in ipairs(limbs) do box(l[1], l[2]) end
	return low
end
local function legParts(R, s, ang) local h = step(R, s .. "H", ang[1]) local k = step(h, s .. "K", ang[2]) local a = step(k, s .. "A", ang[3]) return { h, HALF.H }, { k, HALF.K }, { a, HALF.A } end
local function armParts(W, s, ang) local h = step(W, s .. "S", ang[1]) local e = step(h, s .. "E", ang[2]) local w = step(e, s .. "W", ang[3]) return { h, HALF.S }, { e, HALF.E }, { w, HALF.HA } end

local function angles9(a) return { a[1][1], a[1][2], a[1][3], a[2][1], a[3][1], a[3][2], a[3][3] } end
local function un9(v) return { { v[1], v[2], v[3] }, { v[4], 0, 0 }, { v[5], v[6], v[7] } } end

local function bake(name, P)
	local keys, n = P.keys, #P.keys
	local floorY = P.floor ~= false and FLOOR or nil
	local ts = {}
	for i, k in ipairs(keys) do ts[i] = k.u k.trav = v3(P.travel(k.u)) end
	-- a shield stays above the edge the body goes over
	local top
	for _, k in ipairs(keys) do if P.edge and k.l.pad then top = k.l[2] + k.trav.Y break end end
	local function under(what, trav) if what == "shield" and top then return top - trav.Y end return floorY end
	local STEP = 2 -- frames between samples
	local count = math.floor(P.frames / STEP + 0.5)
	local out = { n = count, tr = {} }
	local function track(id, i, v) out.tr[id] = out.tr[id] or {} out.tr[id][i] = v end
	local worst = {}
	local function note(what, c) worst[what] = math.max(worst[what] or 0, c) end

	-- where the feet stand at every key, in the root space of that key
	for _, s in ipairs({ "rf", "lf" }) do
		local base -- { x, z, up } in the world
		for i, k in ipairs(keys) do
			local f = k[s]
			if f[1] or f.hold then
				if f.hold then f[1], f[2] = base[1] - k.trav.X, base[2] - k.trav.Z else base = { f[1] + k.trav.X, f[2] + k.trav.Z } end
				f.ground = true
			end
		end
	end
	if P.feet then -- only the trunk and the spots of the feet
		for q = 0, count do
			local u = q / count
			local tv = v3(P.travel(u))
			for _, id in ipairs({ "R", "W", "N" }) do for c = 1, 3 do
				local vs = {} for i, k in ipairs(keys) do vs[i] = k[id][c] end
				track(id .. c, q + 1, spline(ts, vs, u))
			end end
			local vs = {} for i, k in ipairs(keys) do vs[i] = k.y end
			track("y", q + 1, spline(ts, vs, u))
			for _, s in ipairs({ "rf", "lf" }) do
				local i = 1
				while i < n - 1 and ts[i + 1] <= u do i += 1 end
				local a, b = keys[i][s], keys[i + 1][s]
				local xs, zs, us, os = {}, {}, {}, {}
				for m, k in ipairs(keys) do local f = k[s] xs[m], zs[m], us[m], os[m] = f[1], f[2], f.up or 0, f.toe or 0 end
				local x, z
				if b.hold then -- it stands: fixed to the ground
					x, z = keys[i].trav.X + a[1] - tv.X, keys[i].trav.Z + a[2] - tv.Z
				else x, z = spline(ts, xs, u), spline(ts, zs, u) end
				track(s .. "1", q + 1, x) track(s .. "2", q + 1, z)
				track(s .. "3", q + 1, spline(ts, us, u)) track(s .. "4", q + 1, spline(ts, os, u))
			end
		end
		return out, worst
	end

	-- 1. the keys: legs, then the sink, then the arms
	local LEGS, ARMS = { { "R", "rf", 1 }, { "L", "lf", -1 } }, { { "R", "r", 1, false }, { "R", "r", 1, true }, { "L", "l", -1, false }, { "L", "l", -1, true }, { "L", "l", -1, "shield" } }
	local seeds = {}
	local function footWant(f) if f.ground then return floorFoot(f[1], f[2], f.up, f.toe) elseif f.at then return soleFoot(f) end end
	for i, k in ipairs(keys) do
		k.leg, k.arm = {}, {}
		local g = k.y == "g"
		if g then k.y = 0 end
		local R, W, N = trunk(k)
		for _, L in ipairs(LEGS) do
			local f = k[L[2]]
			local want = footWant(f)
			if want then
				if g then error(name .. ": a foot on the floor needs a sink in studs, key " .. i) end
				local c
				k.leg[L[1]], seeds[L[2]], c = solveLeg(L[3], R, want, seeds[L[2]])
				note(L[2], c)
			else
				k.leg[L[1]] = { f.h, { f.k, 0, 0 }, { f.a[1] or 0, 0, f.a[3] or 0 } }
				seeds[L[2]] = { f.h[1], (f.h[2]) * L[3], f.h[3] * L[3], f.k, f.a[1] or 0, (f.a[3] or 0) * L[3] }
			end
		end
		if g then
			local limbs = {}
			for _, L in ipairs(LEGS) do for _, l in ipairs({ legParts(R, L[1], k.leg[L[1]]) }) do table.insert(limbs, l) end end
			k.y = lowest(R, W, N, limbs) - FLOOR
			k.g = true
			R, W, N = trunk(k)
		end
	end
	-- the spot of a hand at a key in root space
	local function spec(k, id, blade)
		local s = blade == "shield" and k[id .. "2"] or blade == true and k[id .. "1"] or k[id]
		return s
	end
	for _, A in ipairs(ARMS) do
		local tag = A[2] .. (A[4] == "shield" and "2" or A[4] and "1" or "0")
		local base
		for i, k in ipairs(keys) do
			local s = spec(k, A[2], A[4])
			local R, W, N = trunk(k)
			local limbs = {}
			for _, L in ipairs(LEGS) do for _, l in ipairs({ legParts(R, L[1], k.leg[L[1]]) }) do table.insert(limbs, l) end end
			local want
			if s.hold then want = table.clone(base) want.at = base.world - k.trav want.hold = true
			else
				local at, d, f = v3(s), s.dir and unit(s.dir), s.fing and unit(s.fing)
				if s.sp == "W" then at, d, f = W * at, d and (s.flat and d or W:VectorToWorldSpace(d)), f and W:VectorToWorldSpace(f) end
				want = { at = at, dir = d, fing = f, pad = s.pad }
			end
			want.world = want.at + k.trav
			base = want
			local c
			k.arm[tag], seeds[tag], c = solveArm(A[3], R, W, N, limbs, want, seeds[tag], A[4], under(A[4], k.trav), nil, P.loop or P.grip and A[4] == true)
			k.want = k.want or {} k.want[tag] = want
			k["s" .. tag] = seeds[tag]
			note(tag, c)
			if ARGS[2] == "v" then print(string.format("-- %s key %d %s cost %.2f", name, i, tag, c)) end
		end
	end
	-- 2. every sample: trunk, legs, floor, arms
	for q = 0, count do
		local u = q / count
		local tv = v3(P.travel(u))
		local i = 1
		while i < n - 1 and ts[i + 1] <= u do i += 1 end
		local k0, k1 = keys[i], keys[i + 1]
		local p = {}
		local function ch(get) local vs = {} for m, k in ipairs(keys) do vs[m] = get(k) end return spline(ts, vs, u, P.loop) end
		for _, id in ipairs({ "R", "W", "N" }) do p[id] = {} for c = 1, 3 do p[id][c] = ch(function(k) return k[id][c] end) end end
		p.y = ch(function(k) return k.y end)
		local legs = {}
		local R, W, N
		local function solveLegs()
			R, W, N = trunk(p)
			for _, L in ipairs(LEGS) do
				local a, b = k0[L[2]], k1[L[2]]
				local guess = {}
				for c = 1, 7 do guess[c] = ch(function(k) return angles9(k.leg[L[1]])[c] end) end
				local want
				if a.ground and b.hold then
					local toe = ch(function(k) return k[L[2]].toe or 0 end)
					want = floorFoot(k0.trav.X + a[1] - tv.X, k0.trav.Z + a[2] - tv.Z, 0, toe)
				end
				if want then
					local s = { guess[1], guess[2] * L[3], guess[3] * L[3], guess[4], guess[5], guess[7] * L[3] }
					legs[L[1]] = solveLeg(L[3], R, want, s, 2e-6)
				else legs[L[1]] = un9(guess) end
			end
		end
		solveLegs()
		local limbs = {}
		for _, L in ipairs(LEGS) do for _, l in ipairs({ legParts(R, L[1], legs[L[1]]) }) do table.insert(limbs, l) end end
		if floorY then
			local low = lowest(R, W, N, limbs) - FLOOR
			if low < -0.01 or (k0.g and k1.g) then
				p.y += low
				solveLegs()
				limbs = {}
				for _, L in ipairs(LEGS) do for _, l in ipairs({ legParts(R, L[1], legs[L[1]]) }) do table.insert(limbs, l) end end
			end
		end
		for _, id in ipairs({ "R", "W", "N" }) do for c = 1, 3 do track(id .. c, q + 1, p[id][c]) end end
		track("y", q + 1, p.y)
		for s, a in pairs(legs) do
			track(s .. "H1", q + 1, a[1][1]) track(s .. "H2", q + 1, a[1][2]) track(s .. "H3", q + 1, a[1][3])
			track(s .. "K1", q + 1, a[2][1]) track(s .. "A1", q + 1, a[3][1]) track(s .. "A3", q + 1, a[3][3])
		end
		for _, A in ipairs(ARMS) do
			local tag = A[2] .. (A[4] == "shield" and "2" or A[4] and "1" or "0")
			local g = {}
			for c = 1, 7 do g[c] = ch(function(k) return k["s" .. tag][c] end) end
			-- the spot between the keys keeps the arm honest: out of the body, and still where it leans
			local a, b = k0.want[tag], k1.want[tag]
			local f = (u - k0.u) / (k1.u - k0.u)
			local want
			if b.hold and (a.pad or b.pad) then want = table.clone(a) want.at = a.world - tv
			else
				local a7, b7 = un9(g), nil
				-- free: follow the angles, only pushed out of what is in the way
				local m = un9({ g[1], g[2] * A[3], g[3] * A[3], g[4], g[5], g[7] * A[3], g[6] * A[3] })
				local h = step(step(step(W, A[1] .. "S", m[1]), A[1] .. "E", m[2]), A[1] .. "W", m[3])
				want = { at = h * V3(0, -0.15, 0), dir = h.LookVector, fing = -h.UpVector }
			end
			local ang, x = solveArm(A[3], R, W, N, limbs, want, g, A[4], under(A[4], tv), 4e-6)
			for c = 1, 7 do track(tag .. c, q + 1, x[c]) end
		end
	end
	return out, worst
end

local IDS = { "R1", "R2", "R3", "W1", "W2", "W3", "N1", "N2", "N3", "y" }
local LEGIDS = { "RH1", "RH2", "RH3", "RK1", "RA1", "RA3", "LH1", "LH2", "LH3", "LK1", "LA1", "LA3" }
local names = {}
for nm in pairs(MovePlan) do table.insert(names, nm) end
table.sort(names)
for _, nm in ipairs(names) do
	if not ARGS[1] or ARGS[1] == "" or ARGS[1] == nm then
		local P = MovePlan[nm]
		local o, worst = bake(nm, P)
		local w = {}
		for k, v in pairs(worst) do table.insert(w, string.format("%s %.2f", k, v)) end
		table.sort(w)
		print("-- " .. nm .. " worst key costs: " .. table.concat(w, ", "))
		local parts = {}
		for id, list in pairs(o.tr) do
			local t = {}
			for i, v in ipairs(list) do t[i] = string.format(string.sub(id, 1, 1) == "y" and "%.3f" or (P.feet and (string.find(id, "^[rl]f[123]"))) and "%.3f" or "%.2f", v) end
			table.insert(parts, '"' .. id .. '":[' .. table.concat(t, ",") .. "]")
		end
		table.sort(parts)
		print(string.format('{"name":"%s","frames":%d,"n":%d,"loop":%s,"full":%s,"tr":{%s}}', nm, P.frames, o.n, tostring(P.loop == true), tostring(P.full == true), table.concat(parts, ",")))
	end
end

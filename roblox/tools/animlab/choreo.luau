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
-- turned in the belt by the left hand: sy = { hilt to the right, hilt up } in degrees, sp = how far it is lifted out
local function belt(sy, sp) return not sy and SAYA or CFrame.new(SAYA.Position + sp) * CFrame.Angles(math.rad(sy.Y), -math.rad(sy.X), 0) * SAYA.Rotation end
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

-- the weapons' blocks as clip.py knows them: { from, to, half x, half z, steps }; wide = clearance until the turn of the edge is known
local BLADES = {
	Greatsword = { { -1.41, -1.19, 0.11, 0.11, 1 }, { -0.95, 0.3, 0.05, 0.05, 3 }, { 0.36, 0.42, 0.75, 0.05, 1 }, { 1.1, 1.15, 0.35, 0.03, 1 }, { 0.6, 5.05, 0.18, 0.03, 10 }, wide = 0.12 },
	Katana = { { -0.7, 0.25, 0.05, 0.05, 4 }, { 0.3, 0.33, 0.18, 0.18, 1 }, { 0.5, 3.6, 0.085, 0.03, 9 }, wide = 0.06 },
	Sword = { { -0.9, 0.15, 0.1, 0.1, 4 }, { 0.18, 0.32, 0.5, 0.1, 1 }, { 0.4, 3.45, 0.17, 0.04, 9 }, wide = 0.08 },
	Spear = { { -3.4, 4.3, 0.075, 0.075, 18 }, { 4.3, 5.1, 0.17, 0.04, 3 }, wide = 0.05 },
	Rapier = { { -0.5, 0.15, 0.09, 0.09, 3 }, { 0.14, 0.3, 0.45, 0.2, 1 }, { 0.35, 3.95, 0.045, 0.03, 10 }, wide = 0.04 },
	Longsword = { { -1.05, 0.25, 0.1, 0.1, 4 }, { 0.27, 0.38, 0.55, 0.08, 1 }, { 0.4, 4.1, 0.13, 0.035, 10 }, wide = 0.07 },
	Mace = { { -0.5, 1.7, 0.07, 0.07, 8 }, { 1.75, 2.4, 0.36, 0.36, 3 }, wide = 0.05 },
	Sabre = { { -0.5, 0.2, 0.09, 0.09, 3 }, { 0.2, 0.32, 0.3, 0.08, 1 }, { 0.4, 3.4, 0.15, 0.035, 9 }, wide = 0.08 },
	Greataxe = { { -2, 2.2, 0.085, 0.085, 14 }, { 2.2, 3.3, 0.95, 0.05, 4 }, wide = 0.1 },
	Bo = { { -3.2, 3.2, 0.07, 0.07, 20 }, wide = 0.05 },
	Dagger = { { -0.4, 0.2, 0.08, 0.08, 3 }, { 0.25, 1.42, 0.12, 0.03, 6 }, wide = 0.04 },
	Battleaxe = { { -2, 2.2, 0.085, 0.085, 14 }, { 2.2, 3.3, 0.95, 0.05, 4 }, wide = 0.1 },
	Qiang = { { -3, 4.7, 0.065, 0.065, 18 }, { 4.7, 5.05, 0.17, 0.17, 1 }, { 5.05, 5.75, 0.03, 0.1, 2 }, wide = 0.05 },
	Karambit = { { -0.45, 0.25, 0.08, 0.08, 3 }, { 0.25, 1.0, 0.12, 0.03, 5 }, wide = 0.04 },
	Gladius = { { -0.5, 0.2, 0.09, 0.09, 3 }, { 0.2, 0.32, 0.3, 0.08, 1 }, { 0.4, 2.4, 0.16, 0.04, 8 }, wide = 0.07 },
	Hoplite = { { -3.0, 3.7, 0.07, 0.07, 17 }, { 3.7, 4.4, 0.15, 0.04, 3 }, wide = 0.05 },
	VikingAxe = { { -0.7, 1.5, 0.07, 0.07, 8 }, { 1.4, 2.0, 0.45, 0.05, 3 }, wide = 0.06 },
	Kali = { { -0.5, 2.0, 0.065, 0.065, 9 }, wide = 0.04 },
	TwinBlades = { { -0.5, 0.25, 0.08, 0.08, 3 }, { 0.3, 2.7, 0.12, 0.03, 9 }, wide = 0.05 },
	Twinsun = { { -1.5, 0.5, 0.07, 0.07, 8 }, { 0.6, 5.4, 0.3, 0.05, 10 }, wide = 0.12 },
	Fists = { { 0, 0.05, 0.02, 0.02, 1 }, wide = 0 }, -- bare hands: nothing to keep out of the way but the arms themselves
	Moonglaive = { { -2.7, 4.5, 0.07, 0.07, 18 }, { 4.4, 5.6, 0.42, 0.04, 4 }, wide = 0.08 },
}

-- how many frames each part is ahead of (-) or behind (+) the blow and its follow-through: hips first, blade last
local LAG = { hit = { R = -1, s = -0.8, W = -0.5, h = 0, d = 0.2, l = 0.6 }, follow = { R = 0, s = 0, W = 0.8, h = 1.2, d = 2, l = 2.4 }, out = { R = 0, s = 0, W = 1, h = 2, d = 3, l = 3 } }

-- the free arm (Choreo:hang): spring in rest and in a blow (rad/s), damping, how far its wish turns with the chest, how much of the body's own push it feels,
-- rounds of smoothing against the chest, breath (studs, frames), hanging of the hand (degrees), wrist trailing (degrees per stud/s, most)
local SOFT = { calm = 9.5, blow = 15, damp = 0.78, follow = 0.6, drag = 0.45, even = 4, breath = 0.05, breathe = 130, droop = 10, wrist = 2.6, bend = 38 }
-- a blow runs through the body from the ground up: so many frames before the hold ends each part starts (never more than its share of the hold; point: a thrust is there sooner, so it starts later), and so many later than told the follow-through ends
local LEAD = { R = 6, s = 6, W = 4.6, h = 3.4, d = 2.6, share = 0.7, point = 0.7 }
local THROUGH = { R = 1, s = 2, W = 3, h = 3.5, d = 4.5 }
-- the ground first: the front foot of a big blow stands so many frames before the contact, its step lasts so long; the body falls forward so many frames before the foot lifts and is over it so many before the contact; how high the back foot then drags along; how far the step swings out round the other leg
local PLANT = { firm = 3.4, step = 7, first = 1.5, over = 1.8, drag = 0.07, bow = 0.42 }
-- a flowing blow (self.flow): `gather` frames long, fastest where it lands (the way done grows with time ^ power); each part starts and lands so many frames earlier (-);
-- in the pause the weight keeps sinking: fist (studs) and blade (degrees) go further back, the chest and the hips wind on (degrees), the hips sink (studs); after it the weapon draws the body along: each part needs so many frames to run out
local SWING = { gather = 9, power = { R = 1.9, s = 1.7, W = 2.1, h = 2.4, d = 2.7 }, start = { R = -3, s = -3, W = -1.5, h = 0, d = 0.6 }, land = { R = -1, s = -0.8, W = -0.4, h = 0, d = 0 },
	back = 0.3, tilt = 9, wind = 6, hips = 5, sink = 0.16, run = { h = 8, d = 9, W = 12, R = 11, s = 14 } }
Choreo = {}
Choreo.__index = Choreo
local BARE = { hit = 0, follow = 1.2, LEAD = 3.4, THROUGH = 3.5, power = 2.4, start = 0, land = 0, run = 8 } -- with bare hands the left one strikes as well: it keeps the same time as the right one
if ARGS[1] == "Fists" then
	LAG.hit.l, LAG.follow.l, LEAD.l, THROUGH.l, SWING.power.l, SWING.start.l, SWING.land.l, SWING.run.l = BARE.hit, BARE.follow, BARE.LEAD, BARE.THROUGH, BARE.power, BARE.start, BARE.land, BARE.run
end
function Choreo.new(weapon, guard, feet)
	local c = setmetatable({ weapon = weapon, wdef = WEAPONS[weapon], t = 0, tr = {}, guard = guard, marks = {}, hits = {}, steps = { R = {}, L = {} }, rolls = {}, root = { { 0, 0, 0, 0 } }, stand = feet, foe = 1e9 }, Choreo)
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
local OWN = { g = true, sy = true, sp = true, k = true, kw = true } -- the scabbard and the kicking foot keep their own time
function Choreo:still(t) for f, tr in pairs(self.tr) do local l = tr[#tr] if t > l[1] + 0.3 and not OWN[f] then table.insert(tr, { t, l[2] }) end end end

-- a blow struck from the ground: the step that carries it is put before the blow, and the body's way with it. Returns true if the blow has such a step
function Choreo:plant(m, hit, go)
	local H, E = m.travel + m.hold, m.travel + m.hold + m.active
	local feet, front = table.clone(m.feet or {}), nil
	for i, f in ipairs(feet) do if not front and f[5] < -0.5 and f[2] >= H - 5 and f[2] < E and f[3] > H - 1 then front = i end end
	if not front then return false end
	local f = feet[front]
	local down = hit - PLANT.firm
	local up = math.max(down - PLANT.step, m.travel - 1)
	local path, late, off = {}, false, up
	for _, p in ipairs(m.path or { { 0, 0, 0, 0 }, { H - 1, 0, 0, 0 }, { E, m.side or 0, go, m.turn or 0 } }) do table.insert(path, table.clone(p)) end
	for i, p in ipairs(path) do
		if p[1] >= H - 3 and p[1] <= H + 1 then p[1] = math.max(up - PLANT.first, i > 1 and path[i - 1][1] + 0.1 or 0) off = p[1]
		elseif p[1] > H + 1 and not late then late = true p[1] = hit - PLANT.over end
	end
	f = { f[1], up, down, f[4], f[5], f[6], at = hit, bow = f.bow or PLANT.bow }
	feet[front] = f
	for i, q in ipairs(feet) do if q[1] ~= f[1] and q[2] > H and q[2] < E + 10 then q = table.clone(q) q[6] = PLANT.drag feet[i] = q
	elseif q[1] ~= f[1] and q[3] > off and q[3] <= H then q = table.clone(q) q.at = off feet[i] = q end end -- the other foot was set down before the body fell forward
	m.path, m.feet = path, feet
	return true
end

local function between(a, b, u, round) -- on the straight line, or (a direction) on the arc; past the end too
	if not round then local v = {} for k = 1, 3 do v[k] = (a[k] or 0) + ((b[k] or 0) - (a[k] or 0)) * u end return v end
	local p, q = V3(a[1], a[2], a[3]).Unit, V3(b[1], b[2], b[3]).Unit
	local angle = math.acos(math.clamp(p:Dot(q), -1, 1))
	if angle < 0.02 then return b end
	local v = CFrame.fromAxisAngle(p:Cross(q).Unit, angle * u) * p
	return { v.X, v.Y, v.Z }
end
function Choreo:flows(m, H, hitAt, E, load)
	local long = m.hold * 0.85 + hitAt - H
	local big, point = string.find(m.id, "^[HC]") ~= nil, m.blade == false -- a heavy blow or a critical shoots out harder than any light one, a thrust has a shorter way
	local gather, harder = m.gather or big and (point and 7 or self.punch and 8.5 or 9.5) or point and 7.5 or SWING.gather, m.power or big and (self.punch or point and 1.35 or 1.2) or 1
	for f, power in pairs(SWING.power) do
		local tr = self.tr[f]
		local one, round = f == "s", f == "d"
		local last = tr[#tr]
		if last[1] > H - m.hold * 0.5 and #tr > 1 then table.remove(tr) end -- what :still has set
		last = tr[#tr]
		local function val(v) return one and { v, 0, 0 } or v end
		local function put(t, v) if t > tr[#tr][1] + 0.3 then table.insert(tr, { t, one and v[1] or v }) end end
		local a, b, c = val(m.pause[f] or last[2]), val(m.hit[f] or last[2]), val(m.follow[f] or m.hit[f] or last[2])
		local land = math.ceil(hitAt + (m.late or 0)) + 0.2 + SWING.land[f]
		local from = math.max(land - math.min(gather, long) + SWING.start[f] * math.min(1, long / 9), last[1] + 0.4)
		-- the pause
		if load > 0 then
			if f == "h" then local v = V3(a[1] - b[1], (a[2] - b[2]) * 0.5, a[3] - b[3]) if v.Magnitude > 0.1 then v = v.Unit * SWING.back * load * (m.drift or 1) a = { a[1] + v.X, a[2] + v.Y, a[3] + v.Z } end
			elseif f == "d" then local w = math.deg(math.acos(math.clamp(V3(a[1], a[2], a[3]).Unit:Dot(V3(b[1], b[2], b[3]).Unit), -1, 1))) if w > 8 and w < 150 then a = between(a, b, -SWING.tilt * load * (m.drift or 1) / w, true) end
			elseif one then a = { a[1] + SWING.sink * load, 0, 0 }
			else a = { a[1] + (f == "W" and 1.5 or 0.5) * load, a[2] + math.sign(a[2] - b[2]) * (f == "W" and SWING.wind or SWING.hips) * load, a[3] } end
			put(from, a)
		else from = last[1] a = val(last[2]) end
		-- the blow
		local n = math.max(3, math.ceil((land - from) / 1.5))
		for k = 1, n do local u = k / n put(from + (land - from) * u, between(a, b, u ^ (power * harder), round)) end
		-- and out of it: the speed runs out, never a stop
		local run = SWING.run[f] * (m.run or 1)
		local out = E - 0.5 + SWING.land[f]
		if round and m.spring then -- a long shaft goes on swinging
			for t = 1, 18, 1.5 do local v = between(b, c, 1 - (1 - math.min(1, t / run)) ^ 2.2, true) put(out + t, { v[1], v[2] + math.tan(math.rad(m.spring)) * math.sin(t / 7 * 2 * math.pi) * math.exp(-t / 7), v[3] }) end
		else for _, u in ipairs({ 0.15, 0.32, 0.55, 0.8, 1 }) do put(out + run * u, between(b, c, 1 - (1 - u) ^ 2.2, round)) end end
	end
end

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
	self:key(P - (m.early or 0), m.pause) -- early: the pose of a blow that opens a string stands before the pause begins
	-- the pause breathes: the trunk draws back a little more
	local w = m.pause.W or self.tr.W[#self.tr.W][2]
	local toward = m.hit.W and w[2] - m.hit.W[2] or 1
	local led, flow = {}, self.flow and m.flow ~= false and m.hit.h and not m.pin and (self.flow ~= "pauses" or m.hold >= 10) -- "pauses": only out of a held pose, the quick links of a string stay short
	if self.unwind and not flow then for f, by in pairs(LEAD) do local tr = #f == 1 and self.tr[f] if tr then -- hips first, then the chest, the fist, the blade last
		local at, l = H - (m.lead and m.lead[f] or math.min(by, m.hold * LEAD.share * by / LEAD.R) * (m.snap or m.blade == false and LEAD.point or 1)), tr[#tr] -- lead: a part that starts sooner than that
		if at > l[1] + 0.3 then table.insert(tr, { at, l[2] }) end
		led[f] = #tr
	end end end
	self:still(H - 0.6)
	for f, n in pairs(led) do while #self.tr[f] > n do table.remove(self.tr[f]) end end
	local load = math.clamp((m.hold - 8) / 12, 0, 1) -- a longer pause keeps loading: the trunk winds further, the fist draws back, the hips sink. Never a dead stop
	if flow then self:flows(m, H, hitAt, E, load) end
	if not flow then self.tr.W[#self.tr.W][2] = { w[1] + 1.2 + load, w[2] + math.sign(toward) * (2 + 2.5 * load), w[3] } end
	if not flow and load > 0 and m.pause.h and m.hit.h then
		local a, b = m.pause.h, m.hit.h
		local back = V3(a[1] - b[1], (a[2] - b[2]) * 0.5, a[3] - b[3])
		if back.Magnitude > 0.1 then back = back.Unit * 0.16 * load else back = V3(0, 0, 0) end
		self.tr.h[#self.tr.h][2] = { a[1] + back.X, a[2] + back.Y, a[3] + back.Z }
		if m.pause.s then self.tr.s[#self.tr.s][2] = m.pause.s + 0.05 * load end
	end
	for _, v in ipairs(not flow and m.mid or {}) do self:key(H + v[1], v[2]) end
	if m.snap and not flow then for f, power in pairs({ W = 2, h = 2.2, d = 2.6, l = self.wdef.Class == "fists" and 2.2 or nil }) do -- (sharp: above 1 it holds back longer and shoots out later) a heavy blow gathers speed all the way and is fastest where it lands
		local from, to = self.tr[f][#self.tr[f]], m.hit[f]
		local at, land = from[1], math.ceil(hitAt + (m.late or 0)) + 0.2 -- a whole frame: the hit stop holds what stands there
		for _, u in ipairs({ 0.45, 0.75 }) do local v = {} for k = 1, 3 do v[k] = from[2][k] + (to[k] - from[2][k]) * u ^ (power * (m.sharp or 1)) end table.insert(self.tr[f], { at + (land - at) * u, v }) end
		table.insert(self.tr[f], { land, to })
	end end
	local hit = m.hit
	if m.snap or flow then hit = table.clone(hit) hit.W, hit.h, hit.d = nil, nil, nil if self.wdef.Class == "fists" then hit.l = nil end if flow then hit.R, hit.s = nil, nil end end
	self:key(hitAt + (m.late or 0), hit, "hit") -- late: a long blow meets him before the middle of its window, so its pose stands later
	if flow then for f, v in pairs(m.follow) do if not SWING.run[f] then self:key(E + 1, { [f] = v }, "follow") end end
	elseif self.unwind and not m.pin then
		for f, v in pairs(m.follow) do self:key(E + 1 + (THROUGH[f] or 0) * (m.snap or 1), { [f] = v }, "follow") end
	else self:key(E + 1, m.follow, "follow") end
	if m.rest and m.rest > 0 then self:still(E + 1 + m.rest) end
	for _, v in ipairs(m.after or {}) do self:key(E + v[1], v[2]) end
	local out = m.out or self.guard
	if not m.link then self:key(t0 + len - (m.settle or 1), out, "out") end -- link: the next blow of the string takes over, no way back to the guard
	-- the way of the body
	local r = self:rootNow()
	local go = m.free and m.go or math.min(m.go or 0, math.max(0, self.foe - (m.near or self.near or 3) + r[3]))
	local a, b = t0 + (m.when and m.when[1] or m.travel + m.hold - 1), t0 + (m.when and m.when[2] or m.travel + m.hold + m.active)
	if m.sway and m.sway ~= 0 then -- the wind-up steps out beside the line, turned to the other one, where his own body does not hide it. The blow brings him half the way back, the recovery the rest
		local w, H0, E0 = m.sway, m.travel + m.hold, m.travel + m.hold + m.active
		local was = m.path or { { 0, 0, 0, 0 }, { m.travel, 0, 0, 0 }, { H0 - 1, 0, 0, 0 }, { E0, 0, go, 0 } }
		local path, back = {}, nil
		local stay = m.blade == false and 0.2 or 0.55 -- a point has to come back onto the line, an edge sweeps across it
		for i, p in ipairs(was) do
			local share = p[1] < m.travel - 4 and 0 or p[1] <= H0 + 1 and 1 or not back and stay or 0
			table.insert(path, { p[1], p[2] + w * share, p[3], p[4] + (m.path and 4 or 11) * w * share })
			if share == stay then back = p end
		end
		if back == was[#was] then table.insert(path, { math.max(len - 1, back[1] + 4), back[2], back[3], back[4] }) end
		m.path = path
		local early = false
		for _, f in ipairs(m.feet or {}) do early = early or f[3] <= m.travel + 1 end
		if not early then
			local function put(foot, from, to)
				local last = self.steps[foot][#self.steps[foot]]
				local x, z = last and last[3] or self.stand[foot][1], last and last[4] or self.stand[foot][2]
				x = math.sign(x) * math.max(math.abs(x), 0.62)
				local rear = (foot == "R") == (w > 0) -- the foot on the side he winds up to stands behind
				return { foot, from, to, x, rear and math.clamp(z, 0.35, 0.7) or math.clamp(z, -0.6, -0.15), 0.13 }
			end
			local first, second = w > 0 and "R" or "L", w > 0 and "L" or "R"
			local f = { put(first, 0, m.travel * 0.62), put(second, m.travel * 0.4, m.travel + 1) }
			for _, q in ipairs(m.feet or {}) do table.insert(f, q) end
			m.feet = f
		end
	end
	if self.unwind and not m.glide then self:plant(m, hitAt - t0, go) end
	table.insert(self.root, { m.path and t0 or a, r[2], r[3], r[4] })
	local y = math.rad(r[4])
	local function put(t, x, z, turn) table.insert(self.root, { t, r[2] + math.cos(y) * x + math.sin(y) * -z, r[3] - math.sin(y) * x - math.cos(y) * z, r[4] + turn }) end
	if m.path then for _, p in ipairs(m.path) do put(t0 + p[1], p[2], p[3], p[4]) end else put(b, m.side or 0, go, m.turn or 0) end
	for _, f in ipairs(m.feet or {}) do table.insert(self.steps[f[1]], { t0 + f[2], t0 + f[3], f[4], f[5], f[6] or 0.18, f.at and t0 + f.at, f.bow }) end
	for _, q in ipairs(m.off or {}) do -- the free hand: { "P" | "H" | "E", frames after it, where it would like to be, how far that turns with the chest (0: towards the opponent, however he is turned) }
		self.loose = self.loose or {}
		table.insert(self.loose, { ({ P = P, H = H, E = E, T = t0 + len })[q[1]] + q[2], q[3], q[4] or SOFT.follow })
	end
	table.insert(self.marks, { t0, m.id, P = P, H = H, hit = hitAt, E = E, stop = m.stop or 3, react = m.react, flow = flow })
	if m.blade ~= false then table.insert(self.rolls, { a = P, b = E + 2, from = H, to = E, flat = m.flat }) end
	for _, v in ipairs(m.sheath or {}) do self:key(t0 + v[1], { g = { v[2], v[3], v[4] or 0 } }) end
	for _, v in ipairs(m.belt or {}) do self:key(t0 + v[1], { sy = { v[2], v[3], 0 }, sp = { v[5] or 0, v[4] or 0, -(v[6] or 0) } }) end -- { weight in the scabbard, studs drawn, hand open }
	for _, v in ipairs(m.lift or {}) do self:key(t0 + v[1], { k = { v[2], v[3], v[4] }, kw = { v[5], v[6] or 0, 0 } }) end -- the kicking foot, its weight and tilt
	self.t = t0 + len
end

local function rot(p, y) return V3(math.cos(y) * p.X + math.sin(y) * p.Z, p.Y, -math.sin(y) * p.X + math.cos(y) * p.Z) end

-- An arm: the fist goes to `spot`, the weapon lies along `ax` (firm 0..1: how much the wrist cares), the elbow is drawn to `hint`.
-- Two bones and a hinge, solved in one step, so the same picture always gives the same arm. Returns the hand and what it falls short.
local PALM = 0.375
local HARD, FLOW, ROUNDS = 9, 0.7, 16 -- how much passing through a body costs, how much an elbow keeps its way, how often the whole is smoothed
local LEAP = 8 -- what it costs when an elbow travels more than a quarter stud in a frame
local CALM, MENDS = 4, 16 -- a frame that costs more than this is looked at again, and how many such moments at most
local TIE = 1 -- how firmly a pose is tied to the one before and after
local TWIST = 16 -- degrees a frame the wrist may turn the edge while it cuts
local SUDDEN = 24 -- degrees in one frame that are too sudden for an arm outside a blow
local STEP = { 0.03, 0.03, 0.03, 4, 4, 0.03, 0.03, 0.03, 2, 2, 2, 2 }
local DIM = #STEP
local ANGLE = { [4] = 0.0065, [5] = 0.0065, [9] = 0.014, [10] = 0.014, [11] = 0.02, [12] = 0.02 } -- the price of a degree: elbows swung, chest turned and leaned, blade turned and raised otherwise than asked
local UP, LOW, OUT = 0.72, 0.76, 0.5
local function frame(x, y) -- a rotation from a first direction and one roughly beside it
	x = x.Unit
	y = (y - x * x:Dot(y)).Unit
	return CFrame.fromMatrix(V3(0, 0, 0), x, y, x:Cross(y))
end
local REST = V3(0, -0.447, -0.894) -- the way an arm hangs ready. The elbow's side is carried from here to wherever the arm points, so it never flips over
local WRIST = math.rad(75) -- further than this a wrist does not like to bend
local function arm(chest, side, spot, ax, firm, hint, swing, held)
	local sg = side == "R" and 1 or -1
	local S = chest * V3(sg, 0.56, 0)
	hint = V3(hint.X * sg, hint.Y, hint.Z)
	hint = (hint - REST * REST:Dot(hint)).Unit
	local wrist = spot + (S - spot).Unit * held
	local e0 = V3(sg * OUT, -UP, 0)
	local U, bend, H, at, elbow, fore, tilt
	for n = 1, 8 do
		local to = wrist - S
		local d = math.clamp(to.Magnitude, 0.62, 1.555)
		bend = math.acos(math.clamp((d * d - OUT * OUT - UP * UP - LOW * LOW) / (2 * UP * LOW), -0.8, 0.9995))
		local w0 = e0 + V3(0, -math.cos(bend), -math.sin(bend)) * LOW
		local t = to.Unit
		local v = REST:Cross(t)
		local dir = hint + v:Cross(hint) + v:Cross(v:Cross(hint)) / math.max(0.05, 1 + REST:Dot(t)) -- the shortest turn from REST to t
		dir = CFrame.fromAxisAngle(t, math.rad(swing)):VectorToWorldSpace(dir)
		U = frame(to, dir) * frame(w0, e0):Inverse()
		elbow, at = S + U * e0, S + U * w0
		fore = U * CFrame.Angles(bend, 0, 0)
		-- the hand lies across the weapon, and as straight on the forearm as that allows
		local along = fore.UpVector + fore.LookVector * 0.35
		local up = along - ax * ax:Dot(along)
		local full = CFrame.fromMatrix(V3(0, 0, 0), up.Unit:Cross(-ax), up.Unit, -ax)
		local _, angle = (fore:Inverse() * full):ToAxisAngle()
		tilt = math.abs(angle) * firm
		H = fore:Lerp(full, firm)
		wrist = wrist:Lerp(spot + H.UpVector * held, n < 4 and 0.5 or 0.3)
	end
	local hand = CFrame.new(at) * H * CFrame.new(0, -0.125, 0)
	return {
		hand = hand, tilt = math.max(0, tilt - WRIST), short = (hand * V3(0, 0.125 - held, 0) - spot).Magnitude,
		rot = { chest.Rotation:Inverse() * U, CFrame.Angles(bend, 0, 0), fore:Inverse() * H },
		elbow = chest:PointToObjectSpace(elbow), up = chest:VectorToObjectSpace(H.UpVector), out = chest:VectorToObjectSpace(U.RightVector),
		fore = CFrame.new(elbow) * fore * RIG.joints.RE.fix, upper = CFrame.new(S) * U * RIG.joints[side .. "S"].fix,
	}
end

-- What may not pass through what, measured as clip.py does: points of one block against another. HALF = half the size of a part.
local HALF = { R = V3(1, 0.2, 0.5), W = V3(1, 0.8, 0.5), N = V3(0.6, 0.6, 0.6), S = V3(0.5, 0.585, 0.5), E = V3(0.5, 0.525, 0.5), T = V3(0.5, 0.61, 0.5), K = V3(0.5, 0.595, 0.5) }
local function block(x, y, z, n) -- the rounded core of a limb: its long edges and its middle line
	local out = {}
	for k = 0, n do
		local h = -y + 2 * y * k / n
		for _, q in ipairs({ { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 }, { 0, 0 } }) do table.insert(out, V3(q[1] * x, h, q[2] * z)) end
	end
	return out
end
local FORE, FIST, SKULL = block(0.35, 0.375, 0.35, 3), block(0.35, 0.02, 0.35, 1), block(0.45, 0.45, 0.45, 2)
local REACH_OF, ENDS = {}, {}
for _, l in ipairs({ FORE, FIST, SKULL }) do local m = 0 for _, q in ipairs(l) do m = math.max(m, q.Magnitude) end REACH_OF[l] = m end
local THIGH = {} for _, q in ipairs(block(0.35, 0.455, 0.35, 3)) do if q.Y < 0.05 then table.insert(THIGH, q) end end -- a raised thigh always folds against the hips
REACH_OF[THIGH] = 0.7
local EASE = 0.06 -- studs of air asked for
local function sink(cf, half, pts, from, r) -- how far `pts` (in the space of `from`) lie in a block
	local rel = cf:Inverse() * from
	local far = half.Magnitude + (REACH_OF[pts] or 0)
	if ENDS[pts] then
		local c, e = from:PointToObjectSpace(cf.Position), ENDS[pts]
		if V3(c.X, c.Y - math.clamp(c.Y, e[1], e[2]), c.Z).Magnitude > half.Magnitude + e[3] then return 0 end
	elseif rel.Position.Magnitude > far then return 0 end
	local sum = 0
	for _, p in ipairs(pts) do
		local q = rel * p
		local d = math.min(half.X - math.abs(q.X), half.Y - math.abs(q.Y), half.Z - math.abs(q.Z))
		if d > -(r or 0) - EASE then sum += (d + (r or 0) + EASE) ^ 2 end
	end
	return math.sqrt(sum) -- all the points that are inside count: one alone jumps from corner to corner
end

-- Gauss-Newton with a step that is halved until it helps
local function settle(x, step, resid, iters)
	local n = #x
	local function cost(r) local s = 0 for _, v in ipairs(r) do s += v * v end return s end
	local r = resid(x)
	for _ = 1, iters do
		local J, M = {}, {}
		for a = 1, n do x[a] += step[a] local q = resid(x) x[a] -= step[a] J[a] = {} for k = 1, #r do J[a][k] = q[k] - r[k] end end
		for a = 1, n do M[a] = {} for b = 1, n do local s = 0 for k = 1, #r do s += J[a][k] * J[b][k] end M[a][b] = s end M[a][a] = M[a][a] * 1.03 + 1e-3 local s = 0 for k = 1, #r do s += J[a][k] * r[k] end M[a][n + 1] = -s end
		for a = 1, n do
			local q = a for b = a + 1, n do if math.abs(M[b][a]) > math.abs(M[q][a]) then q = b end end
			M[a], M[q] = M[q], M[a]
			for b = 1, n do if b ~= a then local m = M[b][a] / M[a][a] for c = a, n + 1 do M[b][c] -= m * M[a][c] end end end
		end
		local size, was, done = 1, cost(r), true
		for _ = 1, 6 do
			local y = {} for a = 1, n do y[a] = x[a] + math.clamp(M[a][n + 1] / M[a][a], -12, 12) * step[a] * size end
			local q = resid(y)
			if cost(q) < was then x, r, done = y, q, cost(q) > was * 0.995 break end
			size *= 0.35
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
		for _, q in ipairs(list) do table.insert(spots[s], { q[1], q[2], root(q[6] or q[2]) * V3(q[3], ANKLE, q[4]), q[5], math.abs(rootC[4](q[2]) - rootC[4](q[1])) > 50 and V3(q[3], ANKLE, q[4]), root(q[2]).RightVector * (s == "R" and 1 or -1) * (q[7] or 0) }) end
	end
	local wdef = self.wdef
	local two = wdef.TwoHanded and wdef.LeftHand
	local held = 0.125 - KIN.held(wdef).Y
	-- the weapon as points: butt, hilt, the ends of the guard, both edges
	local B = BLADES[self.weapon]
	self.blade, self.bladeFar, self.wide = {}, {}, B.wide
	for _, q in ipairs(B) do for k = 0, q[5] do
		local y = q[1] + (q[2] - q[1]) * k / q[5]
		for _, e in ipairs({ { q[3], q[4] }, { -q[3], -q[4] } }) do table.insert(self.blade, V3(e[1], y, e[2])) if y > 0.75 or y < -1.5 then table.insert(self.bladeFar, V3(e[1], y, e[2])) end end
	end end
	ENDS[self.blade], ENDS[self.bladeFar] = { B[1][1], B[#B][2], self.weapon == "Greatsword" and 0.76 or 0.3 }, { B[1][1] < -1.5 and B[1][1] or 0.75, math.max(B[#B][2], 0.75), 0.4 }
	local F = {}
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
					u = u * u * (3 - 2 * u)
					if q[5] then pos = rcf * (root(q[1]):PointToObjectSpace(pos)):Lerp(q[5], u) -- in a full turn the foot in the air goes round with the body
					else pos = pos:Lerp(q[3], u) end
					u = math.clamp((i - q[1]) / math.max(1, q[2] - q[1]), 0, 1)
					if u < 1 then pos += q[6] * math.sin(math.pi * u) end
					if q[5] and u >= 1 then pos = q[3] end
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
				g += V3(0, need, 0) toe += need * 105 -- far enough that the toes stay on the ground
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
		local function trunk(x)
			local lean, turn = W.X + x[10], W.Y + x[9]
			local q = { R = p.R, drop = s, W = { lean, turn, W.Z }, N = { math.clamp(-(R.X + lean) * 0.75, -40, 42), math.clamp(-(R.Y + turn) * 0.92 + (look or 0), -80, 80), math.clamp(-(R.Z + W.Z) * 0.6, -25, 25) } }
			return q, KIN.part(RIG, q, "W"), KIN.part(RIG, q, "N")
		end
		p.trunk = trunk
		-- the weapon
		local shift = V3(0, -s, 0)
		local goal, axis = get("h", i) + shift, get("d", i).Unit
		local g = get("g", i)
		p.saya = belt(get("sy", i), get("sp", i))
		local saya = KIN.part(RIG, p, "R") * p.saya
		local open = g and g.Z or 0
		if g and g.X > 0 then
			local at = saya * V3(0, -g.Y - 0.3, 0)
			goal, axis = goal:Lerp(at, g.X), axis:Lerp(saya.UpVector, g.X).Unit
		end
		local fist = goal
		if open > 0 then fist = goal + (saya.UpVector * -0.35 + V3(0.45, 0.28, -0.25)) * open end
		local hips = KIN.part(RIG, p, "R")
		local legs = { { KIN.part(RIG, p, "RH"), HALF.T }, { KIN.part(RIG, p, "LH"), HALF.T }, { KIN.part(RIG, p, "RK"), HALF.K }, { KIN.part(RIG, p, "LK"), HALF.K } }
		local lw = get("lw", i).X -- 1 = the free hand is where l says, 0 = on the hilt
		local told = get("l", i) + shift
		local eR, eL = get("e", i) or V3(0.55, -0.75, 0.1), get("le", i) or V3(0.5, -0.8, 0.1)
		local home = g and math.clamp(g.X, 0, 1) or 0
		local free = math.max(lw, home)
		local function solve(x) -- x: the fist pushed out of the way, both elbows swung, the free hand pushed, the chest turned and leaned
			local _, chest, head = trunk(x)
			local ax = axis
			if home < 1 then
				local flat = V3(ax.X, 0, ax.Z)
				-- a blade that stands nearly upright has no side to be raised over: there it tips forward, and the one passes into the other
				local u = math.clamp((flat.Magnitude - 0.15) / 0.35, 0, 1) u = u * u * (3 - 2 * u)
				local over = V3(1 - u, 0, 0) + (u > 0 and V3(-flat.Z, 0, flat.X).Unit * u or V3(0, 0, 0))
				if over.Magnitude > 0.001 then ax = CFrame.fromAxisAngle(over.Unit, math.rad(x[12] * (1 - home) * over.Magnitude)) * ax end
				ax = CFrame.Angles(0, math.rad(x[11] * (1 - home)), 0) * ax
			end
			local R = arm(chest, "R", fist + V3(x[1], x[2], x[3]), ax, wdef.Class == "fists" and 0 or 1 - open * 0.4, eR, x[4], held) -- (a bare fist lies straight on its forearm)
			local gf = R.hand * KIN.held(wdef) * CFrame.Angles(0, math.rad(wdef.GripRoll or 0), 0)
			local b = { grip = gf, axis = gf.UpVector, edge = gf:VectorToWorldSpace(wdef.Edge or V3(0, 0, -1)), tip = gf * V3(0, wdef.Reach, 0) }
			local spot = told
			if two and lw < 1 then
				local sh = chest * V3(-1, 0.56, 0)
				local sum, n = V3(0, 0, 0), 0 -- anywhere along the hilt, rather where the arm reaches it easily
				for q = 0, 8 do local c = gf.Position + gf.UpVector * (math.max(two[1], -0.95) + (two[2] - math.max(two[1], -0.95)) * q / 8) local w = math.exp(-8 * math.max(0, (c - sh).Magnitude - 1.6) - q * (self.apart and -0.3 or 0.12)) sum += c * w n += w end
				spot = (sum / n):Lerp(told, lw)
			end
			local on = 1 - lw
			if home > 0 and two then spot = spot:Lerp((saya * CFrame.new(-0.05, 0.25, 0)).Position, math.min(1, home * 1.5)) end
			-- on the scabbard the thumb lies towards the guard, on the hilt towards the blade; in between the hand lets go
			local way = b.axis
			if home > 0.5 then way, on = -way, 0.7 * (2 * home - 1) else on *= 1 - 2 * home end
			return R, arm(chest, "L", spot + V3(x[6], x[7], x[8]), way, on, eL, x[5], PALM), b, chest, head
		end
		p.solve = solve
		-- near: the neighbours in time { x, R, L } the arms should flow from and to
		function p.resid(x, near)
			local R, L, b, chest, head = solve(x)
			local r = {}
			local function out(v) table.insert(r, HARD * v) end
			for k, a in ipairs({ R, L }) do
				local o = k == 1 and L or R
				local fore, hand = a.fore, a.hand
				out(sink(chest, HALF.W, FORE, fore)) out(sink(chest, HALF.W, FIST, hand))
				out(sink(head, HALF.N, FORE, fore)) out(sink(head, HALF.N, FIST, hand))
				out(sink(hips, HALF.R, FORE, fore)) out(sink(hips, HALF.R, FIST, hand))
				out(sink(o.upper, HALF.S, FORE, fore)) out(sink(o.upper, HALF.S, FIST, hand))
				out(sink(o.fore, HALF.E, FORE, fore)) if lw > 0.5 or not two then out(sink(o.fore, HALF.E, FIST, hand)) else table.insert(r, 0) end
				out(sink(a.upper, HALF.S, SKULL, head))
				for _, l in ipairs(legs) do out(sink(l[1], l[2], FORE, fore)) out(sink(l[1], l[2], FIST, hand)) end
				out(sink(chest, HALF.W, THIGH, legs[k][1]))
				table.insert(r, 8 * a.short)
				table.insert(r, 1.5 * a.tilt)
			end
			local gf, wide = b.grip, self.wide
			if p.roll then gf = gf * CFrame.Angles(0, math.rad(p.roll), 0) wide = 0 end
			local k = 1 - home
			local pts, far = self.blade, self.bladeFar
			for _, q in ipairs({ { chest, HALF.W, pts }, { head, HALF.N, pts }, { hips, HALF.R, pts }, { L.upper, HALF.S, pts }, { L.fore, HALF.E, pts }, { R.upper, HALF.S, far }, { R.fore, HALF.E, far } }) do out(k * sink(q[1], q[2], q[3], gf, wide)) end
			for _, l in ipairs(legs) do out(k * sink(l[1], l[2], pts, gf, wide)) end
			local low = 0 -- the ground
			for _, y in ipairs({ -(wdef.Butt or 0.4), wdef.Reach }) do low = math.max(low, 0.05 - 3 - (gf * V3(0, y, 0)).Y) end
			out(k * low)
			for k = 1, 3 do table.insert(r, x[k] * (0.6 * p.told + home * 6)) table.insert(r, x[k + 5] * (0.5 + (1 - free) * 6 + home * 1.2)) end
			local quick = p.blow -- a blow may be fast
			for k, w in pairs(ANGLE) do table.insert(r, x[k] * w * (k > 8 and p.told or 1)) end
			for k = 9, 10 do table.insert(r, 0.12 * math.max(0, math.abs(x[k]) - 18)) end -- the back bends only so far to please a hand
			for _, q in ipairs(near or {}) do
				for k = 1, DIM do table.insert(r, TIE * (x[k] - q.x[k]) * (k > 8 and 0.25 or ANGLE[k] and 0.003 or 0.5)) end
				for _, v in ipairs({ (R.elbow - q.right.elbow) * FLOW, (L.elbow - q.left.elbow) * FLOW, (R.up - q.right.up) * FLOW * 0.4, (L.up - q.left.up) * FLOW * 0.4 }) do table.insert(r, v.X) table.insert(r, v.Y) table.insert(r, v.Z) end
				for _, a in ipairs({ { R, q.right }, { L, q.left } }) do -- no arm gets anywhere in a single frame
					table.insert(r, LEAP * math.max(0, (a[1].elbow - a[2].elbow).Magnitude - (quick and 0.5 or 0.25))) table.insert(r, LEAP * math.max(0, (a[1].up - a[2].up).Magnitude - (quick and 0.6 or 0.35))) table.insert(r, LEAP * math.max(0, (a[1].out - a[2].out).Magnitude - (quick and 0.6 or 0.35)))
				end
			end
			return r
		end
		p.root, p.open = rcf, open
		p.told = 1 -- in the pause and in the blow the body and the blade are where they were told to be: that is what the other one reads
		for _, m in ipairs(self.marks) do
			local from = m.flow and m.hit - SWING.gather + 1 or m.H - (self.unwind and 3 or 0.5)
			if i > from and i < m.E + 2 then p.blow, p.told = true, m.flow and math.min(3, 1 + (i - from) * 0.5) or 3 p.fast = not m.flow or i > m.hit - 5 end -- fast: here nothing is smoothed any more
			if i > m.P - 3 and i <= m.H then p.told = math.max(p.told, 1 + 3 * math.min(1, (i - m.P + 3) / 3)) end
		end
		p.home = g and g.X > 0.97 and g.Y + 0.3 or nil
		F[i] = p
	end
	local function keep(p, x) p.x = x p.right, p.left, p.b = p.solve(x) local q = p.trunk(x) p.W, p.N = q.W, q.N end
	-- quick: legs and trunk only, to look at the steps; WARM: go on from the arms of an earlier run
	if self.quick then for i = 0, N do keep(F[i], table.create(DIM, 0)) end
	elseif WARM then for i = 0, N do keep(F[i], table.clone(WARM[math.min(i + 1, #WARM)])) end
	else self:route(F, N, keep) end
	self:edges(F, N)
	local function near(i) local l = {} if i > 0 then table.insert(l, F[i - 1]) end if i < N then table.insert(l, F[i + 1]) end return l end
	local function cost(i, x, by) local c = 0 for _, v in ipairs(F[i].resid(x or F[i].x, by or near(i))) do c += v * v end return c end
	local function relax(i, iters) keep(F[i], settle(F[i].x, STEP, function(x) return F[i].resid(x, near(i)) end, iters)) end
	for round = (self.quick or self.polish or self.asis) and 99 or WARM and 7 or 1, ROUNDS do
		HARD, EASE = round > 7 and 60 or round > 3 and 25 or 9, round > 7 and 0.1 or 0.06 -- first the calm way, then no exceptions
		for q = 0, N do
			local i = round % 2 == 1 and N - q or q
			local p = F[i]
			if (round == 2 or round == 3) and cost(i) > 1.5 then -- stuck: try again from the frame before it and from other elbows
				local from = round == 2 and F[i - 1] or F[i + 1]
				local by = { from, from }
				local best, least = nil, 1e9
				for k = 0, 5 do
					local x = table.clone(from and from.x or p.x)
					if k == 1 then x = table.clone(p.x) elseif k > 1 then x[5] = ({ -60, 20, 90, 150 })[k - 1] for _, q in ipairs({ 1, 2, 3, 11, 12 }) do x[q] = 0 end end
					x = settle(x, STEP, function(y) return p.resid(y, by) end, 6)
					local c = cost(i, x, by) if c < least then least, best = c, x end
				end
				keep(p, best)
			elseif round < 9 or cost(i) > CALM then relax(i, round > 7 and 4 or 2) end
		end
		self:edges(F, N)
	end
	if not self.quick and not self.asis then
		if not self.polish then self:mend(F, N, keep, cost, relax) end
		-- the last tremble goes: every pose moves to the middle of its neighbours, and only where that touches something it is pushed back out
		HARD, EASE, TIE = 60, 0.1, 8
		local function way(a, b) -- what both arms do between two frames
			local out = {}
			for _, side in ipairs({ "right", "left" }) do for _, k in ipairs({ "elbow", "up", "out" }) do table.insert(out, F[b][side][k] - F[a][side][k]) end end
			return out
		end
		for _ = 1, 16 do
			for i = 1, N - 1 do -- there and straight back again is never meant, not in a blow either
				local go, back = way(i - 1, i), way(i, i + 1)
				local twitch = false
				for k, v in ipairs(go) do if v:Dot(back[k]) < 0 and math.min(v.Magnitude, back[k].Magnitude) > 0.15 then twitch = true end end
				if twitch then local x = {} for k = 1, DIM do x[k] = (F[i - 1].x[k] + F[i + 1].x[k]) / 2 end keep(F[i], x) end
			end
			local new = {}
			for i = 1, N - 1 do if not F[i].blow then
				local x = {} for k = 1, DIM do x[k] = (F[i - 1].x[k] + 2 * F[i].x[k] + F[i + 1].x[k]) / 4 end new[i] = x
			end end
			for i, x in pairs(new) do keep(F[i], x) end
			for i = 0, N do
				local with = cost(i) HARD = 0 local free = cost(i) HARD = 60
				if with - free > 45 then relax(i, 2) end
			end
		end
		self:edges(F, N)
		for i = 0, N do -- what is still in contact, whatever else it costs
			HARD = 60 local with = cost(i) HARD = 0 local free = cost(i) HARD = 120
			if with - free > 110 then relax(i, 3) end
		end
		TIE = 1
	end
	for i = 0, N do
		local R, L = F[i].right, F[i].left
		F[i].rot = { RS = R.rot[1], RE = R.rot[2], RW = R.rot[3], LS = L.rot[1], LE = L.rot[2], LW = L.rot[3] }
	end
	local function turn(a, b) local _, t = (a:Inverse() * b):ToAxisAngle() return math.deg(math.abs(t)) end
	-- an arm that gets somewhere in one frame between two blows (a hand that lets go of the hilt, an elbow that changes sides)
	-- shares that turn with the frames around it
	for _ = 1, self.quick and 0 or 24 do
		for _, arm in ipairs({ { "RS", "RE", "RW" }, { "LS", "LE", "LW" } }) do
			local ease = {}
			for i = 1, N do
				if not F[i].fast then
					local most = 0
					for _, k in ipairs(arm) do most = math.max(most, turn(F[i - 1].rot[k], F[i].rot[k])) end
					if most > SUDDEN then for q = i - 3, i + 2 do if q > 0 and q < N and not F[q].fast then ease[q] = true end end end
				end
			end
			local new = {}
			for i in pairs(ease) do
				new[i] = {}
				for _, k in ipairs(arm) do new[i][k] = F[i].rot[k]:Lerp(F[i - 1].rot[k]:Lerp(F[i + 1].rot[k], 0.5), 0.5) end
			end
			for i, r in pairs(new) do for k, v in pairs(r) do F[i].rot[k] = v end end
		end
	end
	-- where that brings the left arm into the blade or the body, the arm is lifted out of the way, a little before and a little after too
	local function limb(chest, side, rot)
		local sg = side == "R" and 1 or -1
		local U = chest.Rotation * rot[1]
		local elbow = chest * V3(sg, 0.56, 0) + U * V3(sg * OUT, -UP, 0)
		local fore = U * rot[2]
		local hand = CFrame.new(elbow + fore * V3(0, -LOW, 0)) * (fore * rot[3]) * CFrame.new(0, -0.125, 0)
		return CFrame.new(chest * V3(sg, 0.56, 0)) * U * RIG.joints[side .. "S"].fix, CFrame.new(elbow) * fore * RIG.joints.RE.fix, hand
	end
	local function touch(p, lift)
		local _, chest, head = p.trunk(p.x)
		local r = p.rot
		local _, _, held = limb(chest, "R", { r.RS, r.RE, r.RW })
		local upper, fore, hand = limb(chest, "L", { lift * r.LS, r.LE, r.LW })
		local gf = held * KIN.held(self.wdef) * CFrame.Angles(0, math.rad((self.wdef.GripRoll or 0) + (p.roll or 0)), 0)
		local c = sink(chest, HALF.W, FORE, fore) + sink(head, HALF.N, FORE, fore) + sink(head, HALF.N, FIST, hand) + sink(upper, HALF.S, SKULL, head)
		if not p.home then c += sink(fore, HALF.E, self.blade, gf, 0) + sink(upper, HALF.S, self.blade, gf, 0) end
		return c
	end
	EASE = 0
	for _ = 1, self.quick and 0 or 3 do
		for i = 1, N - 1 do
			local p = F[i]
			local least = p.blow and 0 or touch(p, CFrame.identity)
			if least > 0.1 then
				local first, by, turned = least, nil, 0
				for deg = 4, 28, 4 do
					for _, ax in ipairs({ V3(1, 0, 0), V3(-1, 0, 0), V3(0, 1, 0), V3(0, -1, 0), V3(0, 0, 1), V3(0, 0, -1) }) do
						local c = touch(p, CFrame.fromAxisAngle(ax, math.rad(deg)))
						if c < least - 0.02 then least, by, turned = c, ax, deg end
					end
					if least < 0.05 then break end
				end
				if by and least < first then
					for q = -4, 4 do
						local f = F[i + q]
						if f and not f.blow then f.rot.LS = CFrame.fromAxisAngle(by, math.rad(turned * (0.5 + 0.5 * math.cos(math.pi * q / 5)))) * f.rot.LS end
					end
				end
			end
		end
	end
	EASE = 0.1
	-- a single frame in which an arm still jerks there and back takes the middle of its neighbours
	for _ = 1, self.quick and 0 or 6 do
		for i = 1, N - 1 do
			local a, b, c = F[i - 1].rot, F[i].rot, F[i + 1].rot
			for _, arm in ipairs({ { "RS", "RE", "RW" }, { "LS", "LE", "LW" } }) do
				local jerk = false
				for _, k in ipairs(arm) do local x, y = turn(a[k], b[k]), turn(b[k], c[k]) if math.min(x, y) > 10 and turn(a[k], c[k]) < 0.6 * math.max(x, y) then jerk = true end end
				if jerk then for _, k in ipairs(arm) do b[k] = a[k]:Lerp(c[k], 0.5) end end
			end
		end
	end
	if not self.quick then self:clear(F, N, limb) end
	if self.loose then self:hang(F, N, root) end
	for i = 0, N do
		local p, was = F[i], F[i - 1]
		local R, L = p.right, p.left
		if CHECK then -- how far the hands are from what was asked, and the fastest turn of a joint in this frame
			local jump, who = 0, ""
			for k, r in pairs(p.rot) do if was then local _, a = (was.rot[k]:Inverse() * r):ToAxisAngle() a = math.deg(math.abs(a)) if a > jump then jump, who = a, k end end end
			table.insert(CHECK, { i, R.short, L.short, jump, who })
		end
	end
	self.F, self.N = F, N
	return self
end

-- What still brushes in a frame or two after all the smoothing: the shoulder or the wrist gives way by a few degrees, and the frames around it with it.
function Choreo:clear(F, N, limb)
	local AX = { V3(1, 0, 0), V3(-1, 0, 0), V3(0, 1, 0), V3(0, -1, 0), V3(0, 0, 1), V3(0, 0, -1) }
	local loose = self.loose ~= nil -- a free arm finds its own way later
	local fine, far, long = {}, {}, block(0.35, 0.375, 0.35, 5) -- points as close together as clip.py has them
	for _, q in ipairs(BLADES[self.weapon]) do
		local n = math.ceil((q[2] - q[1]) / 0.16) + 1
		for k = 0, n do for _, u in ipairs({ -1, 0, 1 }) do for _, w in ipairs({ -1, 1 }) do
			local v = V3(q[3] * u, q[1] + (q[2] - q[1]) * k / n, q[4] * w)
			table.insert(fine, v) if v.Y > 0.75 or v.Y < -1.5 then table.insert(far, v) end
		end end end
	end
	REACH_OF[long], ENDS[fine], ENDS[far] = REACH_OF[FORE], ENDS[self.blade], ENDS[self.bladeFar]
	local function hurt(p, key, turn)
		local r = p.rot
		local function of(k) return k == key and turn * r[k] or r[k] end
		local _, chest, head = p.trunk(p.x)
		local ru, rf, rh = limb(chest, "R", { of("RS"), r.RE, of("RW") })
		local gf = rh * KIN.held(self.wdef) * CFrame.Angles(0, math.rad((self.wdef.GripRoll or 0) + (p.roll or 0)), 0)
		local hips = KIN.part(RIG, p, "R")
		local solid = { { chest, HALF.W }, { head, HALF.N }, { hips, HALF.R } }
		for _, k in ipairs({ "RH", "LH", "RK", "LK" }) do table.insert(solid, { KIN.part(RIG, p, k), k:sub(2) == "H" and HALF.T or HALF.K }) end
		local c = 0
		for _, q in ipairs(solid) do c += sink(q[1], q[2], long, rf) + sink(q[1], q[2], FIST, rh) if not p.home then c += sink(q[1], q[2], fine, gf) end end
		if not p.home then c += sink(ru, HALF.S, far, gf) + sink(rf, HALF.E, far, gf) end
		if not loose then
			local lu, lf, lh = limb(chest, "L", { of("LS"), r.LE, of("LW") })
			for _, q in ipairs(solid) do c += sink(q[1], q[2], long, lf) + sink(q[1], q[2], FIST, lh) end
			c += sink(rf, HALF.E, long, lf) + sink(lu, HALF.S, long, rf) + sink(lu, HALF.S, SKULL, head)
			if not p.home then c += sink(lu, HALF.S, fine, gf) + sink(lf, HALF.E, fine, gf) end
		end
		return c
	end
	EASE = 0 -- clip.py counts from a tenth of a stud, with more points than there are here
	for _ = 1, 3 do
		for i = 1, N do
			local p = F[i]
			local first = hurt(p)
			if first > 0.03 then
				local least, best, key, turned = first, nil, nil, 0
				for deg = 3, 15, 3 do
					for _, k in ipairs(loose and { "RS", "RW" } or { "RS", "RW", "LS", "LW" }) do for _, ax in ipairs(AX) do
						local c = hurt(p, k, CFrame.fromAxisAngle(ax, math.rad(deg))) + deg * 0.001
						if c < least then least, best, key, turned = c, ax, k, deg end
					end end
				end
				if best then for q = -4, 4 do
					local f = F[i + q]
					if f then f.rot[key] = CFrame.fromAxisAngle(best, math.rad(turned * (0.5 + 0.5 * math.cos(math.pi * q / 5)))) * f.rot[key] end
				end end
			end
		end
	end
	EASE = 0.1
end

-- A free arm has weight. Its hand is drawn to where it would like to be by a soft spring, so it trails when the body turns,
-- swings past and settles; the wrist trails the hand. Nothing here is a pose: the keys only say where it is drawn to.
-- throw: how much harder than usual the hand is thrown out during a blow (a counterweight has to be there when the blow lands)
function Choreo:hang(F, N, root)
	local keys = {}
	table.insert(self.loose, 1, { 0, self.rest, SOFT.follow })
	for k = 1, 3 do local p = {} for _, q in ipairs(self.loose) do
		if #p > 0 and q[1] <= p[#p][1] + 0.5 then p[#p][2] = q[2][k] else table.insert(p, { q[1], q[2][k] }) end end keys[k] = curve(p) end
	local mix = {} for _, q in ipairs(self.loose) do if #mix > 0 and q[1] <= mix[#mix][1] + 0.5 then mix[#mix][2] = q[3] else table.insert(mix, { q[1], q[3] }) end end
	mix = curve(mix)
	local SH = V3(-1, 0.56, 0)
	local chests, heads, shoulder = {}, {}, {}
	for i = 0, N do
		local _, chest, head = F[i].trunk(F[i].x)
		chests[i], heads[i], shoulder[i] = chest, head, F[i].root * (chest * SH)
	end
	local function wish(i, t)
		local turned = F[i].root.Rotation * CFrame.identity:Lerp(chests[i].Rotation, mix(t))
		local air = math.sin(t / SOFT.breathe * 2 * math.pi) * SOFT.breath
		return turned * (V3(keys[1](t), keys[2](t) + air, keys[3](t)) - SH)
	end
	local at, v, free = wish(0, 0), V3(0, 0, 0), {}
	local w = SOFT.calm
	local speed = {}
	for i = 0, N do
		local a, b = i > 0 and wish(i - 1, i - 1) or wish(0, 0), wish(i, i)
		local push = i > 0 and i < N and (shoulder[i + 1] - 2 * shoulder[i] + shoulder[i - 1]) * 3600 * SOFT.drag or V3(0, 0, 0)
		if push.Magnitude > 90 then push = push.Unit * 90 end
		for s = 1, 8 do
			w += ((F[i].blow and SOFT.blow * (self.throw or 1) or SOFT.calm) - w) * 0.03
			v += ((a:Lerp(b, s / 8) - at) * w * w - v * 2 * SOFT.damp * w - push) / 480
			at += v / 480
			local d = at.Magnitude -- an arm is only so long, and does not fold into itself
			local to = math.clamp(d, 1.5, 1.925)
			if to ~= d then local n = at.Unit at = n * to local out = v:Dot(n) if (d > to) == (out > 0) then v -= n * out end end
		end
		free[i], speed[i] = at, v
	end
	-- the turn of the trunk is over in two frames; seen from the chest the hand takes several for it, before and after
	local seen = {} for i = 0, N do seen[i] = (F[i].root.Rotation * chests[i].Rotation):Inverse() * free[i] end
	for _ = 1, SOFT.even do local new = {} for i = 0, N do new[i] = (seen[math.max(i - 1, 0)] + 2 * seen[i] + seen[math.min(i + 1, N)]) / 4 end seen = new end
	for i = 0, N do local long = (free[i].Magnitude + seen[i].Magnitude) / 2 free[i] = F[i].root.Rotation * chests[i].Rotation * seen[i].Unit * long end
	-- out of the body, the legs and the blade: pushed aside softly, the frames around it with it
	local by = {} for i = 0, N do by[i] = V3(0, 0, 0) end
	local function limbs(i, off)
		local chest = chests[i]
		local spot = chest * SH + F[i].root:VectorToObjectSpace(free[i]) + chest:VectorToWorldSpace(off)
		return arm(chest, "L", spot, V3(0, 0, -1), 0, V3(0.6, -0.75, 0.1), 0, PALM)
	end
	local function hurt(i, off)
		local p = F[i]
		local L = limbs(i, off)
		local gf = p.b.grip * CFrame.Angles(0, math.rad(p.roll or 0), 0)
		local hips = KIN.part(RIG, p, "R")
		local c = 0
		for _, q in ipairs({ { L.fore, FORE }, { L.hand, FIST } }) do
			c += sink(chests[i], HALF.W, q[2], q[1]) + sink(heads[i], HALF.N, q[2], q[1]) + sink(hips, HALF.R, q[2], q[1]) + sink(p.right.fore, HALF.E, q[2], q[1]) + sink(p.right.upper, HALF.S, q[2], q[1])
			for _, k in ipairs({ "RH", "LH", "RK", "LK" }) do c += sink(KIN.part(RIG, p, k), k:sub(2) == "H" and HALF.T or HALF.K, q[2], q[1]) end
		end
		return c + sink(L.upper, HALF.S, SKULL, heads[i]) + sink(L.fore, HALF.E, self.blade, gf, 0.05) + sink(L.hand, V3(0.5, 0.15, 0.5), self.blade, gf, 0.05)
	end
	EASE = 0.14
	for round = 1, 12 do
		for i = 0, N do
			local c = hurt(i, by[i])
			for _ = 1, 6 do
				if c < 0.02 then break end
				local g = V3(0, 0, 0)
				for _, ax in ipairs({ V3(1, 0, 0), V3(0, 1, 0), V3(0, 0, 1) }) do g += ax * (hurt(i, by[i] + ax * 0.03) - hurt(i, by[i] - ax * 0.03)) end
				if g.Magnitude < 1e-5 then break end
				local to = by[i] - g.Unit * 0.05
				local d = hurt(i, to)
				if d >= c then break end
				by[i], c = to, d
			end
		end
		if round < 12 then for _ = 1, 3 do local new = {} for i = 0, N do new[i] = (by[math.max(i - 1, 0)] + 2 * by[i] + by[math.min(i + 1, N)]) / 4 end by = new end end
	end
	EASE = 0.1
	local lag = V3(0, 0, 0)
	for i = 0, N do
		local L = limbs(i, by[i])
		lag = lag:Lerp(speed[i], 0.35)
		local hand = F[i].root.Rotation * L.hand.Rotation -- the wrist trails: the fingers point back along the way it came
		local go = hand:VectorToObjectSpace(lag)
		local bend = V3(-go.Z, 0, go.X) -- turns the hanging hand (-Y) against the way it goes
		local deg = math.min(SOFT.bend, bend.Magnitude * SOFT.wrist)
		local swing = deg > 0.1 and CFrame.fromAxisAngle(bend.Unit, math.rad(deg)) or CFrame.identity
		F[i].left = L
		F[i].rot.LS, F[i].rot.LE, F[i].rot.LW = L.rot[1], L.rot[2], L.rot[3] * CFrame.Angles(math.rad(SOFT.droop), 0, 0) * swing
	end
	-- behind the back an elbow changes sides within a frame: the frames around it share that turn
	for _ = 1, 10 do
		local ease = {}
		for i = 1, N do
			local _, t = (F[i - 1].rot.LS:Inverse() * F[i].rot.LS):ToAxisAngle()
			if math.deg(math.abs(t)) > SUDDEN then for q = math.max(1, i - 3), math.min(N - 1, i + 2) do ease[q] = true end end
		end
		local new = {}
		for i in pairs(ease) do new[i] = {} for _, k in ipairs({ "LS", "LE", "LW" }) do new[i][k] = F[i].rot[k]:Lerp(F[i - 1].rot[k]:Lerp(F[i + 1].rot[k], 0.5), 0.5) end end
		for i, r in pairs(new) do for k, v in pairs(r) do F[i].rot[k] = v end end
	end
end

-- Every frame has several ways to bend two elbows. Each is worked out, then the calmest way through all frames is taken.
function Choreo:route(F, N, keep)
	local seeds = {}
	for _, a in ipairs({ 0, 60 }) do for _, b in ipairs({ -60, 20, 90 }) do for _, c in ipairs({ -15, 25 }) do table.insert(seeds, { 0, 0, 0, a, b, 0, 0, 0, c, 0, 0, 0 }) end end end
	local all, SKIP = {}, 3
	local last = math.ceil(N / SKIP)
	for n = 0, last do
		local i, c = math.min(n * SKIP, N), {}
		for k, s in ipairs(seeds) do
			local x = settle(table.clone(s), STEP, F[i].resid, 4)
			local cost = 0 for _, v in ipairs(F[i].resid(x)) do cost += v * v end
			local R, L = F[i].solve(x)
			c[k] = { x = x, R = R, L = L, cost = cost, sum = 1e18 }
		end
		for _, a in ipairs(c) do
			if n == 0 then a.sum = a.cost else for _, b in ipairs(all[n - 1]) do
				local d = (a.R.elbow - b.R.elbow).Magnitude ^ 2 + (a.L.elbow - b.L.elbow).Magnitude ^ 2 + 0.3 * ((a.R.up - b.R.up).Magnitude ^ 2 + (a.L.up - b.L.up).Magnitude ^ 2)
				local far = math.max(0, math.max((a.R.elbow - b.R.elbow).Magnitude, (a.L.elbow - b.L.elbow).Magnitude) - 0.6)
				local sum = b.sum + a.cost + 2 * d + 40 * far * far
				if sum < a.sum then a.sum, a.from = sum, b end
			end end
		end
		all[n] = c
	end
	local best = all[last][1]
	for _, a in ipairs(all[last]) do if a.sum < best.sum then best = a end end
	local x = {}
	for n = last, 0, -1 do x[n] = best.x best = best.from end
	for i = 0, N do
		local a, b, u = x[i // SKIP], x[math.min(i // SKIP + 1, last)], i % SKIP / SKIP
		local y = {} for k = 1, DIM do y[k] = a[k] + (b[k] - a[k]) * u end
		keep(F[i], y)
	end
end

-- The few moments that are still bad (something passes through, or an arm changes its mind within a frame) are done again as a whole:
-- from before to after in a straight line, or as it was before, or as it is after, whichever comes out calmest.
function Choreo:mend(F, N, keep, cost, relax)
	local tried = {}
	for _ = 1, MENDS do
		local worst, at = CALM, nil
		for i = 0, N do if not tried[i] then local c = cost(i) if c > worst then worst, at = c, i end end end
		if not at then break end
		local a, b = at, at
		while a > 0 and at - a < 14 and cost(a) > CALM do a -= 1 end
		while b < N and b - at < 14 and cost(b) > CALM do b += 1 end
		a, b = math.max(0, a - 4), math.min(N, b + 4)
		local function total() local c = 0 for i = a, b do c += cost(i) end return c end
		local old, least, best = {}, total(), nil
		local first = least
		for i = a, b do old[i] = F[i].x end
		for way = 1, 3 do
			for i = a, b do
				local u = way == 1 and (i - a) / (b - a) or way - 2
				if way > 1 then local d = way == 2 and b - i or i - a if d < 4 then u += (way == 2 and 1 or -1) * (4 - d) / 4 end end
				local x = {} for k = 1, DIM do x[k] = old[a][k] + (old[b][k] - old[a][k]) * u end
				keep(F[i], x)
			end
			for round = 1, 9 do
				HARD, EASE = round > 5 and 60 or round > 2 and 25 or 9, round > 5 and 0.1 or 0.06
				for q = a, b do relax(round % 2 == 1 and a + b - q or q, 2) end
			end
			local c = total()
			if c < least then least, best = c, {} for i = a, b do best[i] = F[i].x end end
		end
		for i = a, b do keep(F[i], (best or old)[i]) end
		if not best or least > first * 0.8 then for i = at - 2, at + 2 do tried[i] = true end end
	end
end

function Choreo:edges(F, N)
	local wdef = self.wdef
	-- the edge leads every cut, and lies ready for it in the pause before
	local double = wdef.EdgeMode == "double"
	local per = double and 180 or 360
	local pts = { { 0, 0 } }
	for _, q in ipairs(self.rolls) do
		local seen, near = {}, pts[#pts][2]
		for i = math.max(1, math.floor(q.from)), math.min(N - 1, math.ceil(q.to)) do
			local a, c, m = F[i - 1], F[i + 1], F[i]
			local v = m.root:VectorToObjectSpace(c.root:PointToWorldSpace(c.b.tip) - a.root:PointToWorldSpace(a.b.tip)) / 2
			local ang = KIN.edgeRoll(m.b.axis, m.b.edge, v, double)
			local sp = (v - m.b.axis * v:Dot(m.b.axis)).Magnitude
			if sp > 0.15 then
				ang = near + (ang - near + per / 2) % per - per / 2
				-- a cut is an arc: the wrist goes on turning the edge along it, a few degrees a frame, most exactly where the blade is fastest
				table.insert(seen, { i, ang, sp }) near = ang
			end
		end
		if #seen > 0 then
			local want = {}
			for k, p in ipairs(seen) do want[k] = p[2] end
			for _ = 1, 200 do -- nearest to every frame's own angle, by the blade's speed, that a wrist can still follow
				for k, p in ipairs(seen) do p[2] += (want[k] - p[2]) * 0.3 * math.min(1, p[3]) end
				for k = 2, #seen do
					local a, b = seen[k - 1], seen[k]
					local over = math.abs(b[2] - a[2]) - TWIST * (b[1] - a[1])
					if over > 0 then
						local share = math.sign(b[2] - a[2]) * over / (a[3] + b[3])
						a[2] += share * b[3] b[2] -= share * a[3]
					end
				end
			end
			if q.a > pts[#pts][1] + 1 and q.a < seen[1][1] then
				table.insert(pts, { q.a, seen[1][2] + (q.flat or 0) })
				if q.flat then -- he shows the flat of the blade while he waits, and turns the edge forward as he starts
					table.insert(pts, { seen[1][1] - 7, seen[1][2] + q.flat }) table.insert(pts, { seen[1][1] - 1, seen[1][2] })
				end
			end
			for _, p in ipairs(seen) do if p[1] > pts[#pts][1] then table.insert(pts, { p[1], p[2] }) end end
			if q.b > pts[#pts][1] then table.insert(pts, { q.b, pts[#pts][2] }) end
		end
	end
	table.insert(pts, { N + 1, pts[#pts][2] })
	local rollAt = curve(pts)
	for i = 0, N do F[i].roll = rollAt(i) end
end

-- puts frame i on a body of body.luau
function Choreo:show(b, i, height)
	local p = self.F[math.min(i, self.N)]
	local root = p.root + V3(0, height or 0, 0)
	b.pos, b.root.CFrame = root.Position, root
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
	b.saya = p.saya
	if p.home then b.grip.CFrame = b.parts.R.CFrame * p.saya * CFrame.new(0, -p.home, 0) end -- in the scabbard, whatever the hand does
end

-- Finds, for every folding move (vault, slide, roll, climb, air dash) and every class of long weapon, the pose of the
-- weapon arm that keeps blade and shaft out of the body, off the ground and out of the wall in front, and that can be
-- reached from the carry of a run without sweeping the weapon through any of them. Prints the rows of
-- Locomotion.LongArm.   node run.cjs RUNTIME ROOT long_arms.luau [move] [parts]
-- parts: a move that folds too tightly for one pose (the roll) gets one pose for each part of it.
local DT = 1 / 60
local KIN, ANIM, WD, LOCO = require({ __mod = "Kinematics" }), require({ __mod = "WeaponAnims" }), require({ __mod = "WeaponData" }), require({ __mod = "Locomotion" })
local CLASSES = { { "greatsword", { "Greatsword", "Greataxe", "Longsword", "Twinsun" } }, { "spear", { "Moonglaive", "Qiang", "Spear" } }, { "staff", { "Bo" } }, { "shieldspear", { "Hoplite" }, "shield" } }
local MOVES = { { "vaultstep", 0.22, 25, "over" }, { "vaultside", 0.3, 25, "over" }, { "vault", 0.36, 25, "over" }, { "slide", 0.6, 28, "ground" }, { "roll", 0.45, 22, "ground", 4 }, { "climb", 0.6, 0, "wall" }, { "airdash", 0.35, 30, "air" } }
local HALF = { R = Vector3.new(1, 0.2, 0.5), W = Vector3.new(1, 0.8, 0.5), N = Vector3.new(0.6, 0.6, 0.6), LS = Vector3.new(0.5, 0.6, 0.5), LE = Vector3.new(0.5, 0.6, 0.5),
	RH = Vector3.new(0.5, 0.6, 0.5), RK = Vector3.new(0.5, 0.6, 0.5), RA = Vector3.new(0.5, 0.15, 0.5), LH = Vector3.new(0.5, 0.6, 0.5), LK = Vector3.new(0.5, 0.6, 0.5), LA = Vector3.new(0.5, 0.15, 0.5) }
local KEYS = {} for k in pairs(HALF) do table.insert(KEYS, k) end
local SKIN = 0.1 -- studs of air asked for around every part
local function frames(weapon, mv)
	local b = Body.new(weapon)
	b.stance, b.sprinting, b.loco.seed = "Idle", true, 3
	local vel = Vector3.new(0, 0, -(mv[3] > 0 and 25 or 0))
	for _ = 1, 70 do b:step(DT, vel) end
	b.parkour = mv[1]
	vel = Vector3.new(0, 0, -mv[3])
	local list = {}
	local n = math.floor(mv[2] * 60 + 0.5)
	for f = 1, n + 5 do
		if f > n then b.parkour = nil end
		b:step(DT, vel)
		local inv, feet = {}, 9
		for _, k in ipairs(KEYS) do inv[k] = b.parts[k].CFrame:Inverse() end
		for _, k in ipairs({ "RA", "LA", "RK", "LK" }) do feet = math.min(feet, b.parts[k].CFrame.Y - 0.6) end
		-- the first and last frames are the way in and out: the arm is between the carry and the pose there
		table.insert(list, { inv = inv, chest = b.parts.W.CFrame, root = b.root.CFrame, floor = b.pos.Y - 3, feet = feet, edge = f <= 4 or f > n })
	end
	local j = b.joints
	return list, { { j.RS.C0, j.RS.C1:Inverse(), j.RS }, { j.RE.C0, j.RE.C1:Inverse(), j.RE }, { j.RW.C0, j.RW.C1:Inverse(), j.RW } }
end
local mvName, className
-- where the weapon should point, in the world of the run (-Z ahead): { x, y, z, how much it counts, highest shoulder }
local BACK = { 0.25, -0.3, 1, 5, 75, 0.9 } -- over the shoulder, point back and down, elbow low
local AIM = { over = { greatsword = BACK, spear = BACK, staff = BACK },
	slide = { greatsword = { 0.15, -0.22, 1, 5, 40, -0.5 }, -- trails behind the body, hand near the hip, point just above the ground
		spear = { 0.1, 0.12, -1, 5, 40, -0.5 }, staff = { 0.1, 0.12, -1, 5, 40, -0.5 } } } -- (6th: the hand no higher than this in the chest's own space) -- low along the outside of the hip, point ahead
local tmp = { 0, 0, 0 }
local function grip(J, g, a)
	tmp[1], tmp[2], tmp[3] = a[1], a[2], a[3] local s = J[1][1] * ANIM.toJoint(J[1][3], tmp) * J[1][2]
	tmp[1], tmp[2], tmp[3] = a[4], 0, 0 local e = J[2][1] * ANIM.toJoint(J[2][3], tmp) * J[2][2]
	tmp[1], tmp[2], tmp[3] = a[5], a[6], a[7] local h = J[3][1] * ANIM.toJoint(J[3][3], tmp) * J[3][2]
	return s * e * h * g
end
local function half(a, b) local o = {} for i = 1, 7 do o[i] = (a[i] + b[i]) / 2 end return o end
-- sets: { frames, joints, grip, weapon }; a: the pose; from: the pose before it (the carry, or the part before);
-- first, last: the frames it is shown in
local function cost(sets, a, from, kind, limit, first, last)
	local total = 0
	local aim = (AIM[mvName] or AIM[kind] or {})[className]
	local want = aim and Vector3.new(aim[1], aim[2], aim[3]).Unit
	if aim and a[1] > aim[5] then total += (a[1] - aim[5]) * 0.05 end
	for _, set in ipairs(sets) do
		local list, J, wd = set[1], set[2], set[4]
		local arm, mid = grip(J, set[3], a), grip(J, set[3], half(a, from))
		local reach, butt = wd.Reach, wd.Butt or 0.5
		if aim and arm.Position.Y > aim[6] then total += (arm.Position.Y - aim[6]) * 3 end
		for n = first or 1, last or #list do
			local fr = list[n]
			local way = fr.edge or first and n <= first + 1
			local g = fr.chest * (way and mid or arm)
			if want and not way then
				local d = fr.root:VectorToObjectSpace(g.UpVector) -- the root keeps the heading of the run
				total += (1 - d:Dot(want)) * aim[4] / #list
			end
			for i = 0, 10 do
				local along = -butt + (reach + butt) * i / 10
				if math.abs(along) > 0.45 then
					local p = g * Vector3.new(0, along, 0)
					for _, k in ipairs(KEYS) do
						local h = HALF[k]
						local l = fr.inv[k] * p
						local d = math.min(h.X - math.abs(l.X), h.Y - math.abs(l.Y), h.Z - math.abs(l.Z)) + SKIN
						if d > 0 then total += d * 12 end
						if k == "N" and d > -0.45 and d <= 0 then total += (d + 0.45) * 4 end -- a hand's width of air around head and neck
					end
					-- (on the way in the ground of the run is still underfoot)
					local low = mvName == "roll" and fr.floor + 0.1 or (kind == "ground" or way and kind ~= "air" and kind ~= "wall") and fr.floor + 0.2 or kind == "over" and math.max(fr.feet, fr.floor) + 0.1 or fr.floor - 2
					if p.Y < low then total += (low - p.Y) * (mvName == "roll" and 20 or 8) end
					local r = fr.root:PointToObjectSpace(p)
					-- nothing goes into the wall ahead: a climb has it at arm's length, the thing vaulted lies ahead and below
					if kind == "wall" and r.Z < -0.75 then total += (-0.75 - r.Z) * 10 end
					if kind == "over" and r.Z < -0.5 and r.Y < 0.8 then total += (-0.5 - r.Z) * 6 end
					-- nor far out to the side, where the next tree stands
					if math.abs(r.X) > (mvName == "roll" and 4.5 or 2.6) then total += (math.abs(r.X) - (mvName == "roll" and 4.5 or 2.6)) * 3 end
				end
			end
		end
		if total > limit then return total end
	end
	return total
end
local function search(sets, from, kind, first, last)
	local function near(a) local d = 0 for i = 1, 7 do d += math.abs(a[i] - from[i]) end return d * 0.004 end
	local best, bestC = nil, 1e9
	local function try(a) local c = near(a) if c < bestC then c += cost(sets, a, from, kind, bestC, first, last) if c < bestC then best, bestC = { table.unpack(a) }, c end end end
	try(from)
	-- the wrist is looked for on the turn it is carried on, so that the way there is the short one
	local w0 = math.floor(from[5] / 30 + 0.5) * 30
	for sx = -80, 160, 20 do for sz = 0, 90, 15 do for e = 0, 120, 30 do for wx = w0 - 150, w0 + 180, 30 do try({ sx, 0, sz, e, wx, 0, 0 }) end end end end
	for _, step in ipairs({ 10, 5 }) do
		local start = { table.unpack(best) }
		for _, i in ipairs({ 1, 3, 4, 5, 6, 7 }) do for _, d in ipairs({ -step * 2, -step, step, step * 2 }) do
			local a = { table.unpack(best) } a[i] += d
			if a[3] >= 0 and a[4] >= 0 and a[4] <= 130 then try(a) end
		end end
		for d1 = -step, step, step do for d3 = -step, step, step do for d5 = -step, step, step do
			local a = { table.unpack(start) } a[1] += d1 a[3] = math.max(0, a[3] + d3) a[5] += d5 try(a)
		end end end
	end
	return best, bestC
end
local function row(a, c) return string.format("{ %g, %g, %g, %g, %g, %g, %g } --[[%.2f]]", a[1], a[2], a[3], a[4], a[5], a[6], a[7], c) end
for _, mv in ipairs(MOVES) do if not ARGS[1] or mv[1] == ARGS[1] then
	local rows = {} mvName = mv[1]
	for _, class in ipairs(CLASSES) do
		local sets = {} className = class[1]
		local c = LOCO.Carry[class[3] or class[1]].run
		local home = { c.RS[1], c.RS[2], c.RS[3], c.RE[1], c.RW[1], c.RW[2], c.RW[3] }
		for _, weapon in ipairs(class[2]) do
			local list, J = frames(weapon, mv)
			local wd = WD[weapon]
			table.insert(sets, { list, J, KIN.shown(wd, 1) * CFrame.Angles(0, math.rad(wd.GripRoll or 0), 0), wd })
		end
		local parts = tonumber(ARGS[2] or "") or mv[5]
		if parts then
			local n, out, from = #sets[1][1] - 5, {}, home
			for part = 1, parts do
				local best, bc = search(sets, from, mv[4], math.floor((part - 1) * n / parts) + 1, part == parts and n + 5 or math.floor(part * n / parts))
				table.insert(out, row(best, bc)) from = best
			end
			table.insert(rows, class[1] .. " = { " .. table.concat(out, ", ") .. " }")
		else
			local best, bc = search(sets, home, mv[4])
			table.insert(rows, class[1] .. " = " .. row(best, bc))
		end
	end
	print("\t" .. mv[1] .. " = { " .. table.concat(rows, ",\n\t\t") .. " },")
end end

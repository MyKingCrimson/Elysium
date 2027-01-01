-- Finds, for every folding move (vault, slide, roll, climb, air dash) and every class of long weapon, the one pose of
-- the weapon arm that keeps blade and shaft out of the body, off the ground and out of the wall in front. Prints the
-- rows of Locomotion.LongArm. Run it with LongArm empty:  node run.cjs RUNTIME ROOT long_arms.luau
local DT = 1 / 60
local KIN, ANIM, WD, LOCO = require({ __mod = "Kinematics" }), require({ __mod = "WeaponAnims" }), require({ __mod = "WeaponData" }), require({ __mod = "Locomotion" })
local CLASSES = { { "greatsword", { "Greatsword", "Greataxe", "Longsword", "Twinsun" } }, { "spear", { "Moonglaive", "Qiang", "Spear", "Hoplite" } }, { "staff", { "Bo" } } }
local MOVES = { { "vaultstep", 0.22, 25, "over" }, { "vaultside", 0.3, 25, "over" }, { "vault", 0.36, 25, "over" }, { "slide", 0.6, 28, "ground" }, { "roll", 0.45, 22, "ground" }, { "climb", 0.6, 0, "wall" }, { "airdash", 0.35, 30, "air" } }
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
	for f = 1, math.floor(mv[2] * 60 + 0.5) do
		b:step(DT, vel)
		if f >= 4 then
			local inv, feet = {}, 9
			for _, k in ipairs(KEYS) do inv[k] = b.parts[k].CFrame:Inverse() end
			for _, k in ipairs({ "RA", "LA", "RK", "LK" }) do feet = math.min(feet, b.parts[k].CFrame.Y - 0.6) end
			table.insert(list, { inv = inv, chest = b.parts.W.CFrame, root = b.root.CFrame, floor = b.pos.Y - 3, feet = feet })
		end
	end
	local j = b.joints
	return list, { { j.RS.C0, j.RS.C1:Inverse(), j.RS }, { j.RE.C0, j.RE.C1:Inverse(), j.RE }, { j.RW.C0, j.RW.C1:Inverse(), j.RW } }
end
local tmp = { 0, 0, 0 }
local function cost(sets, a, kind, limit)
	local total = 0
	for _, set in ipairs(sets) do
		local list, J, grip, wd = set[1], set[2], set[3], set[4]
		tmp[1], tmp[2], tmp[3] = a[1], a[2], a[3] local s = J[1][1] * ANIM.toJoint(J[1][3], tmp) * J[1][2]
		tmp[1], tmp[2], tmp[3] = a[4], 0, 0 local e = J[2][1] * ANIM.toJoint(J[2][3], tmp) * J[2][2]
		tmp[1], tmp[2], tmp[3] = a[5], a[6], a[7] local h = J[3][1] * ANIM.toJoint(J[3][3], tmp) * J[3][2]
		local arm = s * e * h * grip
		local reach, butt = wd.Reach, wd.Butt or 0.5
		for _, fr in ipairs(list) do
			local g = fr.chest * arm
			for i = 0, 10 do
				local along = -butt + (reach + butt) * i / 10
				if math.abs(along) > 0.45 then
					local p = g * Vector3.new(0, along, 0)
					for _, k in ipairs(KEYS) do
						local half = HALF[k]
						local l = fr.inv[k] * p
						local d = math.min(half.X - math.abs(l.X), half.Y - math.abs(l.Y), half.Z - math.abs(l.Z)) + SKIN
						if d > 0 then total += d * 12 end
					end
					local low = kind == "over" and math.max(fr.feet, fr.floor) + 0.1 or kind == "ground" and fr.floor + 0.2 or fr.floor - 2
					if p.Y < low then total += (low - p.Y) * 8 end
					local r = fr.root:PointToObjectSpace(p)
					-- nothing goes into the wall ahead: a climb has it at arm's length, a vault below the chest
					if kind == "wall" and r.Z < -0.75 then total += (-0.75 - r.Z) * 10 end
					if kind == "over" and r.Z < -1.4 and r.Y < 0.4 then total += (-1.4 - r.Z) * 6 end
					-- nor far out to the side, where the next tree stands
					if math.abs(r.X) > 2.6 then total += (math.abs(r.X) - 2.6) * 3 end
				end
			end
		end
		if total > limit then return total end
	end
	return total
end
print("L.LongArm = {")
for _, mv in ipairs(MOVES) do
	local rows = {}
	for _, class in ipairs(CLASSES) do
		local sets, home = {}, LOCO.Carry[class[1]].run
		for _, weapon in ipairs(class[2]) do
			local list, J = frames(weapon, mv)
			local wd = WD[weapon]
			table.insert(sets, { list, J, KIN.shown(wd, 1) * CFrame.Angles(0, math.rad(wd.GripRoll or 0), 0), wd })
		end
		local function near(a) -- a pose close to the way the weapon is carried at a run is liked a little better
			return (math.abs(a[1] - home.RS[1]) + math.abs(a[3] - home.RS[3]) + math.abs(a[4] - home.RE[1]) + math.abs(wrapDeg and 0 or 0) + math.abs(((a[5] - home.RW[1] + 180) % 360) - 180)) * 0.004 + math.abs(a[6]) * 0.004 + math.abs(a[7]) * 0.004
		end
		local best, bestC = nil, 1e9
		local function try(a) local c = near(a) if c < bestC then c += cost(sets, a, mv[4], bestC) if c < bestC then best, bestC = { table.unpack(a) }, c end end end
		for sx = -80, 160, 20 do for sz = 0, 90, 15 do for e = 0, 120, 30 do for wx = -90, 240, 30 do for wz = -40, 40, 40 do
			try({ sx, 0, sz, e, wx, 0, wz })
		end end end end end
		-- closer in, twice
		for _, step in ipairs({ 10, 5 }) do
			local from = { table.unpack(best) }
			for _, i in ipairs({ 1, 3, 4, 5, 6, 7 }) do for _, d in ipairs({ -step, step }) do
				local a = { table.unpack(best) } a[i] += d
				if a[3] >= 0 and a[4] >= 0 and a[4] <= 130 then try(a) end
			end end
			for d1 = -step, step, step do for d3 = -step, step, step do for d5 = -step, step, step do
				local a = { table.unpack(from) } a[1] += d1 a[3] = math.max(0, a[3] + d3) a[5] += d5 try(a)
			end end end
		end
		table.insert(rows, string.format("%s = { %g, %g, %g, %g, %g, %g, %g }", class[1], best[1], best[2], best[3], best[4], best[5], best[6], best[7]) .. string.format(" --[[%.2f]]", bestC))
	end
	print("\t" .. mv[1] .. " = { " .. table.concat(rows, ", ") .. " },")
end
print("}")

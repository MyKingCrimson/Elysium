-- crouch walk, measured: node/python run.py LUAU ROOT crouch_gait.luau [Weapon] [pace]: slide, lowest sole, hips above ground, knees' fold, weapon's lowest point, per direction
local DT = 1 / 60
local WD, LOW = require({ __mod = "WeaponData" }), require({ __mod = "LowStances" })
if ARGS[3] then LOW.Crouch.walk = tonumber(ARGS[3]) LOW.Crouch.guard.walk = math.min(LOW.Crouch.guard.sink, LOW.Crouch.walk) end
local LC = require({ __mod = "AnimConfig" }).Loco.Crouch
for k, v in string.gmatch(ARGS[4] or "", "([%a]+)=([%d%.%-]+)") do LC[k] = tonumber(v) end
local DIRS = { { "forward", 0, -1 }, { "fwd-right", 0.707, -0.707 }, { "right", 1, 0 }, { "back-right", 0.707, 0.707 }, { "back", 0, 1 }, { "left", -1, 0 } }
for _, how in ipairs({ "low", "guard" }) do for _, d in ipairs(DIRS) do
	local name, sp = ARGS[1] or "none", tonumber(ARGS[2] or "8")
	local wd = WD[name]
	local b = Body.new(name ~= "none" and name or nil)
	b.stance, b.loco.seed = how == "guard" and "Guard" or "Idle", 3
	b.low = how == "guard" and "guard" or wd and "armed" or "free"
	for _ = 1, 60 do b:step(DT, Vector3.zero) end
	local hips0 = b.parts.R.CFrame.Position.Y - (b.pos.Y - 3)
	local vel = Vector3.zero
	local want = Vector3.new(d[2], 0, d[3]) * sp
	local function corners(k) local cf, o = b.parts[k].CFrame, {} for sx = -1, 1, 2 do for sz = -1, 1, 2 do table.insert(o, cf * Vector3.new(sx * 0.5, -0.15, sz * 0.5)) end end return o end
	local prev, slide, way, under, low, hip, hipLo, fold, both, lift = {}, 0, 0, 0, 9, 0, 9, 0, 0, 0
	local jump, kj, pp = 0, 0, nil
	local lastPh, turns, near = nil, 0, 9
	for f = 1, 240 do
		local dv = want - vel local m = dv.Magnitude vel = m <= 190 * DT and want or vel + dv * (190 * DT / m)
		b:step(DT, vel)
		local floor = b.pos.Y - 3
		if wd then for _, y in ipairs({ -(wd.Butt or 0.5), wd.Reach }) do low = math.min(low, (b.grip.CFrame * Vector3.new(0, y, 0)).Y - floor) end end
		local best
		for _, k in ipairs({ "RA", "LA" }) do
			local c = corners(k) local i, l = 1, 1e9
			for n = 1, 4 do if c[n].Y < l then i, l = n, c[n].Y end end
			if f > 60 then under = math.min(under, l - floor) lift = math.max(lift, l - floor)
				if l - floor < 0.06 and prev[k][i].Y - floor < 0.08 then local mm = Vector3.new(c[i].X - prev[k][i].X, 0, c[i].Z - prev[k][i].Z).Magnitude best = best and math.min(best, mm) or mm end
			end
			prev[k] = c
		end
		do local now, kn = {}, {} for _, k in ipairs({ "RA", "LA", "RK", "LK" }) do table.insert(now, b.root.CFrame:PointToObjectSpace(b.parts[k].CFrame.Position)) table.insert(kn, b.root.CFrame:ToObjectSpace(b.parts[k].CFrame).LookVector) end
			if pp and f > 1 then for i = 1, 4 do jump = math.max(jump, (now[i] - pp[1][i]).Magnitude) kj = math.max(kj, math.deg(math.acos(math.clamp(kn[i]:Dot(pp[2][i]), -1, 1)))) end end pp = { now, kn } end
		near = math.min(near, (b.parts.RA.CFrame.Position - b.parts.LA.CFrame.Position).Magnitude)
		if f > 60 then slide += best or 0 way += sp * DT local h = b.parts.R.CFrame.Position.Y - floor hip = math.max(hip, h) hipLo = math.min(hipLo, h)
			if not best then both += 1 end
			turns += (b.loco.phase - lastPh) % (2 * math.pi) end
		lastPh = b.loco.phase
	end
	print(string.format("%-5s %-10s slide %5.1f%%  sole %.2f lift %.2f  hips still %.2f walking %.2f to %.2f  steps %.1f/s  feet apart %.2f  nobody down %d  weapon lowest %.2f  jump %.2f turn %.0f", how, d[1], slide / way * 100, under, lift, hips0, hipLo, hip, turns / math.pi / 3, near, both, low, jump, kj))
end end

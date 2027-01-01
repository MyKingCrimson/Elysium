-- offline: what the deer does, as numbers. ARGS: nothing. Prints JSON poses for look.py, checks go to lines starting with "#"
local function run(name)
	name = name or "Deer"
	local Rig = require({ __mod = name .. "Rig" }) local B = require({ __mod = if name == "Grouse" then "BirdMotion" else "BeastMotion" })
	local st = B.new(Rig.Parts, name, 3)
	return st, B, Rig
end
local out = {}
local function keep(st, lift, yaw)
	local t = {}
	for n in st.rig.parts do
		local w = lift * st.rig.world[n]
		local p, x, y, z = w.Position, w.RightVector, w.UpVector, -w.LookVector
		table.insert(t, ('"%s":[%s]'):format(n, table.concat({ x.X, y.X, z.X, p.X, x.Y, y.Y, z.Y, p.Y, x.Z, y.Z, z.Z, p.Z }, ",")))
	end
	table.insert(out, "{" .. table.concat(t, ",") .. ',"yaw":' .. (yaw or -90) .. "}")
end
local dt = 1 / 60
local function go(st, B, plan, shots, yaw)
	-- plan: list of { until, speed, mood, dead at, angry, blow at, hit, over, warns }; shots: times
	local z, t, mood, from, i = 0, 0, nil, 0, 1
	local slip, jump, last, bones, who = 0, 0, {}, {}, ""
	local stands = {}
	while i <= #shots do
		local p
		for _, q in plan do if t < q[1] then p = q break end end
		p = p or plan[#plan]
		if p[3] ~= mood then mood, from = p[3], t end
		z -= p[2] * dt
		local _, lift = B.update(st, dt, { at = CFrame.new(0, 0, z), speed = p[2], mood = mood, since = t - from, look = Vector3.new(14, 4.5, -18), dead = p[4] and t - p[4] or nil, angry = p[5], blow = p[6] and t >= p[6] and t - p[6] < p[8] + 0.3 and t - p[6] or nil, hit = p[7], over = p[8], warn = p[9] })
		for n, f in st.feet do
			if f.stand and not f.air and not p[4] then
				local hoof = CFrame.new(0, 0, z) * lift * st.rig.world[f.chain[4]]
				local w = hoof.Position
				if stands[n] and (stands[n].s - f.stand).Magnitude < 1e-6 then local d = (w - stands[n].w).Magnitude if d > slip and t > 1.2 then slip, SL = d, n .. string.format(" %.2f", t) end else stands[n] = { s = f.stand, w = w } end
			else stands[n] = nil end
		end
		for n, w in st.rig.world do
			local q = (lift * w).Position
			if last[n] then
				local vel = (q - last[n]) / dt
				if bones[n] and t > 0.5 then local a = (vel - bones[n]).Magnitude / dt if a > jump then jump, who = a, n .. string.format(" %.2f", t) end end
				bones[n] = vel
			end
			last[n] = q
		end
		if t >= shots[i] - 1e-6 then keep(st, lift, yaw) i += 1 end
		if TRACE and t > TRACE[1] and t < TRACE[2] then local f = st.feet.HR print(('# %.3f p %.3f air %s foot %.2f %.2f hip %.2f %.2f shin %.2f %.2f hock %.2f %.2f'):format(t, (st.phase-st.off.HR)%1, tostring(f.air), f.pos.Z - z, f.pos.Y, last.ThighR.Z-z, last.ThighR.Y, last.ShinR.Z - z, last.ShinR.Y, last.HockR.Z-z, last.HockR.Y)) end
		t += dt
	end
	return slip, SL, jump, who
end
return { run = run, go = go, out = out }

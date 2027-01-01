-- SCENE(t, state) -> { speed, turn (rad/s), mood, look, dead, angry, warn, blow, hit, over, hurt, fall }, or nil at the end
local RIGM = require({ __mod = KIND .. "Rig" }).Parts
local B = require({ __mod = if KIND == "Grouse" then "BirdMotion" else "BeastMotion" })
local st = B.new(RIGM, KIND, SEED)
local names = {} for n in RIGM do table.insert(names, n) end table.sort(names)
local dt, t, x, z, yaw, mood, from = 1 / 60, 0, 0, 0, 0, nil, 0
local speed = 0
local lastP, lastV, lastR, lastW = {}, {}, {}, {}
local worst, spins, slip, stands = {}, {}, {}, {}
local out = {}
local state = {}
while true do
	local i = SCENE(t, state)
	if not i then break end
	if i.mood ~= mood then mood, from = i.mood, t end
	-- as a Humanoid does: full speed in about a tenth of a second
	speed += math.clamp(i.speed - speed, -140 * dt, 140 * dt)
	yaw += (i.turn or 0) * dt
	x -= math.sin(yaw) * speed * dt z -= math.cos(yaw) * speed * dt
	local at = CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0)
	if i.act and i.act ~= state.acting and not i.bird then st.act, st.acted, st.actLong, st.hand = i.act, 0, i.long or 2.4, i.hand or 1 end if not i.bird then state.acting = i.act end
	if i.graze ~= nil then st.grazes, st.grazeAt = i.graze, st.t + 9 end
	if i.bird and i.bird ~= state.acting then st.act, st.acted, st.hand, state.acting = { i.bird, 2.6 }, 0, 1, i.bird end -- the grouse's own habits
	local look = i.at and at:PointToObjectSpace(i.at) or i.look
	local _, lift = B.update(st, dt, { at = at, speed = speed, mood = i.mood, since = t - from, look = look, dead = i.dead, angry = i.angry, warn = i.warn, blow = i.blow, hit = i.hit, over = i.over, hurt = i.hurt, fall = i.fall, way = speed > 0.6 and Vector3.new(0, 0, -1) or nil })
	-- where earth flies, as BeastView throws it: frame, place, how much
	local digs = st.digs or 0
	if not st.stomps and (st.scraped or digs > 0 and (digs > (state.dug or 0) or t > (state.digAt or 0))) then
		local s = (at * lift * (if st.scraped then CFrame.new(st.feet.FR.home.X, 0.1, st.feet.FR.home.Z + 0.35) else st.rig.world.Head * CFrame.new(0, -0.1, -0.9))).Position
		print(string.format("#dig %d %.2f %.2f %d", #out, s.X, s.Z, if st.scraped then 7 elseif digs > (state.dug or 0) then 4 * digs else 2)) state.digAt = t + 0.12
	end
	if st.stomps then for _, side in { -1.4, 1.4 } do local s = (at * CFrame.new(st.feet.FR.home.X * side, 0.1, st.feet.FR.home.Z - 0.6)).Position print(string.format("#dig %d %.2f %.2f 12", #out, s.X, s.Z)) end end
	state.dug = digs
	local row = { string.format("%.3f,%.3f,%.3f", x, z, yaw) }
	local whole = at * lift
	for _, n in names do
		local w = whole * st.rig.world[n]
		local p, a, b, c = w.Position, w.RightVector, w.UpVector, -w.LookVector
		table.insert(row, string.format("%.4f,%.4f,%.4f,%.3f,%.4f,%.4f,%.4f,%.3f,%.4f,%.4f,%.4f,%.3f", a.X, b.X, c.X, p.X, a.Y, b.Y, c.Y, p.Y, a.Z, b.Z, c.Z, p.Z))
		if lastP[n] then
			local v = (p - lastP[n]) / dt
			if lastV[n] and t > 0.5 then local j = (v - lastV[n]).Magnitude if j > (worst[n] or { 0 })[1] then worst[n] = { j, t, v.Magnitude } end end
			lastV[n] = v
			local own = st.rig.pose[n]
			local d = lastR[n]:Inverse() * own
			local cosine = math.clamp((d.RightVector.X + d.UpVector.Y - d.LookVector.Z - 1) / 2, -1, 1)
			local s = math.deg(math.acos(cosine))
			if lastW[n] and t > 0.5 then local j = math.abs(s - lastW[n]) if j > (spins[n] or { 0 })[1] then spins[n] = { j, t, s } end end
			lastW[n] = s
		end
		lastP[n], lastR[n] = p, st.rig.pose[n]
	end
	if st.feet.FL and not i.dead and not i.blow and not i.warn then for n, f in st.feet do
		if not f.air and f.stand then
			local w = (whole * st.rig.world[f.chain[4]]).Position
			if stands[n] and (stands[n][1] - f.stand).Magnitude < 1e-6 then local d = (w - stands[n][2]).Magnitude / math.max(0.6, speed * st.duty / math.max(st.beat, 0.1)) * 100 if t > 0.9 and d > (slip[n] or { 0 })[1] then slip[n] = { d, t, speed } end else stands[n] = { f.stand, w } end
		else stands[n] = nil end
	end end
	table.insert(out, "[" .. table.concat(row, ",") .. "]")
	t += dt
end
local function top(list, label)
	local l = {} for n, w in list do table.insert(l, { n, w }) end
	table.sort(l, function(a, b) return a[2][1] > b[2][1] end)
	local s = {} for k = 1, math.min(7, #l) do table.insert(s, string.format("%s %.2f@%.2f(%.1f)", l[k][1], l[k][2][1], l[k][2][2], l[k][2][3])) end
	print("# " .. label .. ": " .. table.concat(s, "  "))
end
top(worst, "velocity jump studs/s (speed)") top(spins, "turn jump deg/frame (turn)") top(slip, "slip % of the step (speed)")
print('{"names":["' .. table.concat(names, '","') .. '"],"frames":[' .. table.concat(out, ",") .. "]}")

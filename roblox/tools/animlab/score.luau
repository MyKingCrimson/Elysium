-- Scores one attack: where and when it passes through a standing body, and how clean the motion is.
-- Used by audit.luau (report) and animate.luau (picks the best of several takes).
--!nocheck
local function scoreMove(KIN, CLIPS, nm, wdef, move, clip)
	local RIG = KIN.stockRig(1)
	local V3 = Vector3.new
	local su, e = clip.marks.HitStart, clip.marks.HitEnd
	local w = (move.src == "L" and wdef.OffHand and wdef.OffHand.Weapon) or wdef
	local function at(f)
		local pose, roll, yaw, _, drop = CLIPS.sample(clip, f, {})
		pose.yaw = yaw
		local d = clip.tracks and drop or 0 -- the old server swept without the sink
		pose.drop = d
		return pose, roll, CLIPS.track(clip.move, f)
	end
	-- coverage: a standing body at each spot, the way the server sweeps it.
	-- hits = the server's own path; look = what the eye sees the weapon pass through
	local keys = {}
	for dist = 1.5, 13, 0.5 do for ang = -60, 60, 15 do table.insert(keys, { dist * math.sin(math.rad(ang)), -dist * math.cos(math.rad(ang)) }) end end
	local function cover(path)
		local hits, prev = {}, nil
		for f = su, e, 0.125 do
			local pose, roll, mv
			if path then
				local y
				pose, roll, y = CLIPS.sample(path, f, {})
				pose.yaw, mv = y, CLIPS.track(clip.move, f)
			else pose, roll, mv = at(f) end
			local base, tip, blade = KIN.striker(RIG, pose, wdef, move.src, roll)
			if base then
				if clip.type == "thrust" and blade and move.src ~= "Butt" then base = blade.grip.Position + blade.axis * math.min(0.5, (tip - blade.grip.Position).Magnitude) end
				local off = V3(0, 0, -mv)
				base, tip = base + off, tip + off
				for i, k in ipairs(keys) do
					if not hits[i] then
						local q0, q1 = V3(k[1], -2.7, k[2]), V3(k[1], 2.2, k[2])
						local d = KIN.segDist(base, tip, q0, q1)
						if d > 1.35 and prev then d = KIN.segDist(prev, tip, q0, q1) end
						if d <= 1.35 then hits[i] = f end
					end
				end
				prev = tip
			end
		end
		local l = {}
		for i in pairs(hits) do table.insert(l, i .. ":" .. string.format("%.3f", hits[i] - su)) end
		return l
	end
	local look = cover(nil)
	local set_ = clip.hit and cover(clip.hit) or look
	local sum = #set_
	-- smoothness: the largest jump of any joint's speed (degrees a frame, frame to frame), and body hits
	local poses = {}
	for f = 0, clip.len do poses[f] = at(f) end
	local pop, popAt = 0, ""
	for f = 1, clip.len - 1 do
		for _, key in ipairs({ "R", "W", "RS", "RE", "LS", "LE", "RH", "LH", "RK", "LK" }) do
			local a, b, c = poses[f - 1][key], poses[f][key], poses[f + 1][key]
			if a and b and c then
				for i = 1, 3 do local j = math.abs(c[i] - 2 * b[i] + a[i]) if j > pop then pop, popAt = j, key .. f - su end end
			end
		end
	end
	-- weapon through the own body (torso and head boxes), floor, feet
	local through, dip, skate, float = 0, 0, 0, 0
	local lastA
	for f = 0, clip.len do
		local p, roll, mv = at(f)
		if move.type ~= "strike" and not wdef.NoModel then
			local bl = KIN.blade(RIG, p, w, move.src == "L" and "L" or "R", roll)
			local bad = false
			for _, box in ipairs({ { "W", 0.9, 0.7, 0.4 }, { "N", 0.5, 0.5, 0.5 }, { "RH", 0.4, 0.5, 0.4 }, { "LH", 0.4, 0.5, 0.4 }, { "RK", 0.4, 0.5, 0.4 }, { "LK", 0.4, 0.5, 0.4 } }) do
				local cf = KIN.part(RIG, p, box[1])
				for q = 0.35, w.Reach, 0.15 do
					local l = cf:PointToObjectSpace(bl.grip.Position + bl.axis * q)
					if math.abs(l.X) < box[2] and math.abs(l.Y) < box[3] and math.abs(l.Z) < box[4] then bad = true end
				end
			end
			if bad then through += 1 end
			local y = bl.tip.Y + (clip.tracks and 0 or -CLIPS.track(clip.drop, f))
			dip = math.max(dip, -3 - y)
		end
		if move.kind ~= "air" then
			local a = {}
			for _, s in ipairs({ "RA", "LA" }) do
				local q = KIN.part(RIG, p, s) * V3(0, -0.15, 0)
				a[s] = V3(q.X, q.Y - (clip.tracks and 0 or CLIPS.track(clip.drop, f)) + 3, q.Z - mv)
			end
			if lastA then
				for _, s in ipairs({ "RA", "LA" }) do
					if a[s].Y < 0.08 and lastA[s].Y < 0.08 then local d = a[s] - lastA[s] skate += math.sqrt(d.X * d.X + d.Z * d.Z) end
				end
			end
			float = math.max(float, math.min(a.RA.Y, a.LA.Y))
			lastA = a
		end
	end
	local m = CLIPS.measure(clip, w, RIG)
	return { move = move.id, kind = move.kind, type = clip.type, cover = sum, edge = m.edge, thrust = m.thrust, reach = m.reach, pop = pop, popAt = popAt,
		through = through, dip = dip, skate = skate, float = float, hits = set_, look = look }
end

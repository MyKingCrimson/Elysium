-- Plays CradleMotion with its sleepers and its brood and prints the frames for tools/keeper/film.cjs. ARGS: scene, then "check" (numbers, no frames) or from, to, step.
local CM, KM = require({ __mod = "CradleMotion" }), require({ __mod = "ClingerMotion" })
local ANIM = require({ __mod = "WeaponAnims" })
local V = Vector3.new
local v = function(a) return a and V(a[1], a[2], a[3]) or nil end
local FLOOR = -20.5
local base = CFrame.new(0, 20.5, 0) -- the root in the world: the floor is at 0
local function rigOf(list)
	local parts, names, seen, all = {}, {}, {}, {}
	for name, p in pairs(list) do parts[name] = { parent = p.parent, pivot = v(p.pivot), centre = v(p.centre), hinge = v(p.hinge) } table.insert(all, name) end
	local function visit(name) if seen[name] then return end seen[name] = true if parts[name].parent then visit(parts[name].parent) end table.insert(names, name) end
	table.sort(all) for _, name in ipairs(all) do visit(name) end
	return parts, names
end
local parts, names = rigOf(RIG)
local cparts, cnames = rigOf(CLINGER)
local fnames = { "Root", "Pad" } for i = 1, 16 do fnames[i + 2] = "Feeler" .. i end
local feelers, pockets = {}, {}
for k, f in ipairs(FEELERS) do
	local path = {} for i, p in ipairs(f.path) do path[i] = v(p) end
	feelers[k] = { root = v(f.root), turn = f.turn, bow = f.bow, path = path }
end
for k, p in ipairs(POCKETS) do pockets[k] = { name = p.name, out = v(p.out), size = p.size } end
local state = CM.new(parts, feelers, pockets)
local bodies = {}
for k, f in ipairs(feelers) do
	local b = Body.new(nil)
	b.root.CFrame = base * CFrame.new(f.root) * CFrame.Angles(0, math.rad(f.turn), 0)
	b:solve()
	bodies[k] = b
end
-- the brood outside: seven that crawl over her side, and those that came out of their pockets
local crawlers = {}
for k, line in ipairs(WALKS) do crawlers[k] = { state = KM.new(cparts, k), line = line, at = 16, to = 16, wait = 1 + k * 0.7, way = k % 2 == 0 and 1 or -1, n = 0 } end
for k = 1, #pockets do table.insert(crawlers, { state = KM.new(cparts, 40 + k), pocket = k }) end
local quiet, from, to, every = ARGS[2] == "check", tonumber(ARGS[2] or "0") or 0, tonumber(ARGS[3] or "100000"), tonumber(ARGS[4] or "2")
local frames, beads, glow, marks, shows, at, done = {}, {}, {}, {}, {}, 0, 0
local worst, jolt, slip, gaps, last, before = {}, {}, {}, {}, {}, {}
local function note(t, key, size) if not t[key] or size > t[key][1] then t[key] = { size, at } end end
local function low(key, gap) if not gaps[key] or gap < gaps[key][1] then gaps[key] = { gap, at } end end

local function onSkin(line, s, way) -- where a crawler stands, and the skin round it
	local function spot(x)
		x = math.clamp(x, 1, #line - 0.001)
		local i = math.floor(x)
		local a, b, u = line[i], line[i + 1], x - i
		local moved = state.world[a.coil] * CFrame.new(-parts[a.coil].pivot)
		return moved * v(a.at):Lerp(v(b.at), u), moved.Rotation * v(a.up):Lerp(v(b.up), u).Unit
	end
	local p, up = spot(s)
	local q = spot(s + way)
	local ahead = (q - spot(s - way)).Unit
	local right = ahead:Cross(up).Unit
	return CFrame.fromMatrix(p, right, right:Cross(ahead), -ahead), spot
end
local function crawl(c, dt, alarmed)
	c.wait = c.wait - dt
	if c.wait < 0 then
		c.n = c.n + 1
		local r = (math.sin(c.n * 12.9898 + c.state.seed * 78.233) * 43758.5453) % 1
		c.to = 4 + r * 24
		c.wait = 2.5 + 4 * ((r * 7) % 1)
	end
	if not alarmed then
		local off = c.to - c.at
		c.v = (c.v or 0) + (math.clamp(off * 3, -7, 7) - (c.v or 0)) * math.min(1, dt * 6)
		if math.abs(off) > 1.2 then c.want = off > 0 and 1 or -1 end
		if c.want and c.want ~= c.way then c.v = 0 end
		c.at = c.at + c.v * dt
	else c.v = 0 end
	-- it turns round on the spot
	c.face = c.face or (c.way > 0 and 0 or math.pi)
	local goal = (c.want or c.way) > 0 and 0 or math.pi
	c.face = c.face + math.clamp(goal - c.face, -3 * dt, 3 * dt)
	if math.abs(goal - c.face) < 0.05 then c.way = c.want or c.way end
	local cf = onSkin(c.line, c.at, 1) * CFrame.Angles(0, c.face, 0)
	local pose, ball = KM.update(c.state, dt, { root = cf, on = state.world.Root, mode = alarmed and "alert" or nil, look = alarmed and V(0, 0, -6) or nil })
	return cf, pose, ball
end
local function outside(c, dt, birth, look)
	local one = pockets[c.pocket]
	local born = state.born[one.name]
	if not born.down then c.t = nil return CFrame.new(0, -400, 0), KM.update(c.state, dt, { root = CFrame.new(0, -400, 0), curl = true }) end
	if not c.t then c.t, c.spot, c.spin = 0, born.at, born.spin c.head = math.rad((c.pocket * 47) % 50 - 25) end
	c.t = c.t + dt
	-- it rolls on, slows down, lies a moment, opens and comes for whoever is there
	local roll = 5.5 * (1 - math.exp(-2.2 * c.t)) / 2.2
	c.goal = c.goal or V(0, 0, 0)
	local facing = CFrame.Angles(0, c.head, 0)
	local p = V(c.spot.X, FLOOR, c.spot.Z) + facing * V(0, 0, -roll)
	local hop = 0.7 * math.abs(math.sin(math.min(c.t * 7, 2 * math.pi))) * math.exp(-3 * c.t)
	local size = one.size / 0.48
	if c.t > 2.4 then
		local s = c.t - 2.4
		c.far = (c.far or 0) + dt * 3.4 * math.min(1, math.max(0, s - 0.7)) * (0.6 + 0.4 * math.sin(s * 2.1 + c.pocket))
		c.head2 = (c.head2 or 0) + dt * 0.5 * math.sin(s * 1.3 + c.pocket * 2) * math.min(1, math.max(0, s - 0.7))
		c.walk = (c.walk or p) + CFrame.Angles(0, c.head + c.head2, 0) * V(0, 0, -(c.far - (c.was or 0)))
		c.was = c.far
		p = c.walk
		facing = CFrame.Angles(0, c.head + c.head2, 0)
	end
	local cf = facing + p + V(0, c.t < 2.4 and hop or 0, 0)
	c.spin = c.spin + (c.t < 2.4 and 5.5 * math.exp(-2.2 * c.t) / 0.48 * dt or 0)
	local pose, ball = KM.update(c.state, dt, { root = cf, curl = c.t < 2, spin = -c.spin })
	if ball > 0 and c.t < 1 then ball = ball * (size + (1 - size) * math.min(1, c.t)) end
	return cf, pose, ball
end

-- Lines with a thickness against boxes and each other: the loose feelers against sleepers, her body and the unborn.
local HALF = { R = V(1, 0.2, 0.5), W = V(1, 0.8, 0.5), N = V(0.6, 0.6, 0.6) }
local function boxGap(p, body)
	local best = math.huge
	for _, key in ipairs({ "W", "N", "R", "RE", "LE", "RK", "LK" }) do
		local h, q = HALF[key] or V(0.5, 0.55, 0.5), body.parts[key].CFrame:PointToObjectSpace(p)
		best = math.min(best, V(math.max(math.abs(q.X) - h.X, 0), math.max(math.abs(q.Y) - h.Y, 0), math.max(math.abs(q.Z) - h.Z, 0)).Magnitude)
	end
	return best
end
local function touch(given)
	for k, a in ipairs(bodies) do for j = k + 1, #bodies do -- two sleepers, once they lie
		local b = bodies[j]
		if state.feelers[k].free + state.feelers[j].free > 0 and (a.root.CFrame.Position - b.root.CFrame.Position).Magnitude < 13 then
			for _, key in ipairs({ "W", "N", "R", "RE", "LE", "RK", "LK", "RA", "LA", "RW", "LW" }) do low("sleeper" .. k .. "-sleeper" .. j, boxGap(a.parts[key].CFrame.Position, b) - 0.4) low("sleeper" .. k .. "-sleeper" .. j, boxGap(b.parts[key].CFrame.Position, a) - 0.4) end
		end
	end end
	for k, s in ipairs(state.feelers) do
		for i = 1, 16 do
			local p = s.points[i]
			if s.arm and (given.mode ~= "ending" and s.loose > 0 or p.Y > FLOOR + 0.6) then -- somebody may lie on one that lies on the floor
				for j, b in ipairs(bodies) do
					if not (j == k and s.free < 5) and (b.root.CFrame.Position - base * p).Magnitude < 7 then local g = boxGap(base * p, b) - 0.2 low("arm" .. s.arm .. "-sleeper" .. j .. "-piece" .. (i // 4 * 4), g) end
				end
				for j, o in ipairs(state.feelers) do
					if j ~= k and i < 13 and p.Y > FLOOR + 0.6 then for m = 1, 14 do if not (o.arm and j < k) then local q = o.points[m] low("arm" .. s.arm .. (o.arm and "-arm" .. o.arm or "-feeler"), (p - q).Magnitude - 0.4) end end end
				end
			end
			if i < 14 then for _, a in ipairs(WALKS) do for n = 1, #a, 6 do
				local moved = state.world[a[n].coil] * CFrame.new(-parts[a[n].coil].pivot)
				if s.arm then low("arm" .. s.arm .. "-body", (moved * v(a[n].at) - p).Magnitude - 1.1) end
			end end end
			note(slip, "under the floor", FLOOR + 0.16 - p.Y)
			local far = (s.points[i + 1] - p).Magnitude
			note(slip, "a feeler stretches to", far / 1.625) note(slip, "a feeler shrinks by", 1 - far / 1.625)
		end
		if s.free == 0 then note(slip, "a pad off its brow", (s.pad.Position - (s.seat * V(0, 5.1848, -0.3927))).Magnitude) end
	end
end

local function solve(b, s)
	for _, key in ipairs(Body.ORDER) do b.joints[key].Transform = s[key] and ANIM.toJoint(b.joints[key], s[key]) or CFrame.identity end
	local frame = b.joints.R.C0.Rotation
	b.joints.R.Transform = frame:Inverse() * s.hips * frame
	b.joints.W.Transform = b.joints.W.Transform * CFrame.new(b.joints.W.C0.Rotation:Inverse() * s.chest)
	for _, key in ipairs({ "N", "RS", "LS" }) do b.joints[key].Transform = ANIM.offset(b.joints[key], s.chest * -1) * b.joints[key].Transform end
	b:solve()
end
local function run(seconds, input, title)
	if title then table.insert(marks, string.format('[%d,"%s"]', math.floor(math.max(done - from, 0) / every), title)) end
	for i = 1, math.floor(seconds * 60 + 0.5) do
		at = done / 60
		local given = input(i / 60)
		local pose, men = CM.update(state, 1 / 60, given)
		local write = not quiet and done >= from and done < to and (done - from) % every == 0
		local out = {}
		local function put(cf) if not write then return end local w, x, y, z = QuatOf(cf) table.insert(out, string.format("%.3f,%.3f,%.3f,%.4f,%.4f,%.4f,%.4f", cf.X, cf.Y, cf.Z, w, x, y, z)) end
		if write or quiet then
			for k, b in ipairs(bodies) do
				local s = men[k]
				solve(b, s)
				for _, key in ipairs(Body.ORDER) do put(b.parts[key].CFrame) end
			end
		end
		local world = {}
		for _, name in ipairs(names) do
			local p = parts[name]
			local up = p.parent and parts[p.parent]
			world[name] = (up and world[p.parent] * CFrame.new(p.pivot - up.pivot) or base * CFrame.new(p.pivot)) * pose[name]
			assert(world[name].X == world[name].X, name .. " is not a number")
			put(world[name])
			if last[name] then
				local kind = name:gsub("%d.*$", "")
				local turn = math.deg(math.abs((select(2, (last[name].Rotation:Inverse() * pose[name].Rotation):ToAxisAngle()))))
				note(worst, kind, turn)
				if before[name] then note(jolt, kind, math.abs(turn - before[name])) end
				before[name] = turn
			end
			last[name] = pose[name]
		end
		for k, s in ipairs(state.feelers) do
			put(base * s.seat) put(base * s.pad)
			for n = 1, 16 do
				put(base * s.at[n])
				local key = "f" .. k .. "." .. n
				local was = last[key]
				if was then
					local turn, kind = math.deg(math.abs((select(2, (was.Rotation:Inverse() * s.at[n].Rotation):ToAxisAngle())))), s.arm and "loose feeler" or "feeler"
					note(worst, kind, turn)
					if before[key] then note(jolt, kind, math.abs(turn - before[key])) end
					before[key] = turn
				end
				last[key] = s.at[n]
			end
		end
		local shown = {}
		for k, c in ipairs(crawlers) do
			local cf, p, ball
			if c.line then cf, p, ball = crawl(c, 1 / 60, given.look ~= nil and given.mode ~= "ending") else cf, p, ball = outside(c, 1 / 60) end
			local w = {}
			for _, name in ipairs(cnames) do
				local q = cparts[name]
				w[name] = (q.parent and w[q.parent] * CFrame.new(q.pivot - cparts[q.parent].pivot) or base * cf * CFrame.new(q.pivot)) * p[name]
				put(w[name])
			end
			shown[k] = string.format("%.3f", ball)
		end
		if quiet then touch(given) end
		if write then
			table.insert(out, string.format("%.3f,0,0", state.dark))
			table.insert(frames, "[" .. table.concat(out, ",") .. "]")
			table.insert(shows, "[" .. table.concat(shown, ",") .. "]")
			local b = {}
			for _, q in ipairs(state.beads) do local p = base * q[1] table.insert(b, string.format("[%.2f,%.2f,%.2f,%.2f,%.2f,%d]", p.X, p.Y, p.Z, q[2], q[3], q[4] and 1 or 0)) end
			table.insert(beads, "[" .. table.concat(b, ",") .. "]")
			local g = base * state.glowAt
			table.insert(glow, string.format("[%.3f,%.2f,%.2f,%.2f]", state.glow, g.X, g.Y, g.Z))
		end
		done += 1
	end
end
local PLAYER = V(1, -16, -17)
local function still() return {} end
local function fight(more) return function(s) local g = more and more(s) or {} g.mode = "fighting" g.look = PLAYER return g end end
local function hits(list) -- { arm, move, from (seconds), aim }
	return function(s)
		local g = { strikes = {} }
		for _, h in ipairs(list) do
			local f = (s - h[3]) * 60
			if f >= 0 and f <= CM.Moves[h[2]].frames then g.strikes[h[1]] = { move = h[2], frame = f, aim = h[4] or 0 } end
		end
		return g
	end
end
local SCENES = {
	feed = function() run(24, still) end,
	near = function() run(3, still) run(7, function() return { look = PLAYER } end) end,
	fight = function()
		run(2, still, "")
		run(4, fight(), "Someone comes too near: she draws tighter round it, and four feelers let go")
		run(4, fight(hits({ { 1, "Slam", 0.2, -0.1 } })), "One rears up, hangs still, and falls")
		run(4, fight(hits({ { 2, "Sweep", 0.2 } })), "One swings low across")
		run(5, fight(hits({ { 4, "Slam", 0.2, 0.15 }, { 1, "Sweep", 1.6 } })), "")
		run(8, fight(function(s) return { birth = s } end), "She lets a few of her brood out")
		run(1.2, fight(function(s) return { hurt = s } end), "Struck hard, she flinches")
		run(3, fight(function() return { guard = true } end), "and shuts herself round it")
		run(6.5, fight(function(s) return { call = s } end), "She calls, and then hangs still, listening: the players' chance")
		run(3, fight(), "")
		run(5, still, "")
	end,
	["end"] = function()
		run(2, still) run(4, fight())
		run(CM.EndSeconds, function() return { mode = "ending" } end)
	end,
}
if ARGS[1] == "cost" then
	for _, case in ipairs({ { "feeding", still }, { "fighting", fight(hits({ { 1, "Slam", 0 }, { 2, "Sweep", 0.3 } })) } }) do
		for i = 1, 300 do CM.update(state, 1 / 60, case[2](i / 60)) end
		local best = math.huge
		for _ = 1, 20 do
			local c = os.clock()
			for i = 1, 180 do CM.update(state, 1 / 60, case[2](i / 60)) end
			best = math.min(best, (os.clock() - c) / 180 * 1e6)
		end
		print(string.format("%s: %.0f us a frame", case[1], best))
	end
	return
end
if ARGS[1] == "ways" then -- in which way each sleeper should go down so no two end up in each other: CradleMotion's WAYS
	local kinds, lying = { "Middle", "Right", "Left" }, {}
	for k, s in ipairs(state.feelers) do lying[k] = {} for w, kind in ipairs(kinds) do
		s.way, s.free = kind, 7
		local men = select(2, CM.update(state, 0, { mode = "ending" }))
		local b = Body.new(nil) b.root.CFrame = bodies[k].root.CFrame
		solve(b, men[k])
		lying[k][w] = b
	end end
	local function clash(k, a, j, b)
		local best, p, q = math.huge, lying[k][a], lying[j][b]
		if (p.root.CFrame.Position - q.root.CFrame.Position).Magnitude > 13 then return 0 end
		for _, key in ipairs({ "W", "N", "R", "RE", "LE", "RK", "LK", "RA", "LA", "RW", "LW" }) do best = math.min(best, boxGap(p.parts[key].CFrame.Position, q), boxGap(q.parts[key].CFrame.Position, p)) end
		return math.max(0, 1.1 - best)
	end
	local memo, pick, n = {}, {}, #bodies
	local function c(k, a, j, b) local key = k * 1e4 + a * 1e3 + j * 10 + b memo[key] = memo[key] or clash(k, a, j, b) return memo[key] end
	local function cost(k, a) local x = a == (k * 7 + k // 3) % 3 + 1 and 0 or 0.01 for j = 1, n do if j ~= k then x = x + c(k, a, j, pick[j]) end end return x end
	for k = 1, n do pick[k] = 1 + k % 3 end
	for _ = 1, 40 do for k = 1, n do local best, x = 1, math.huge for a = 1, 3 do local y = cost(k, a) if y < x then best, x = a, y end end pick[k] = best end end
	local sum, out = 0, {} for k = 1, n do sum = sum + cost(k, pick[k]) out[k] = '"' .. kinds[pick[k]] .. '"' end
	print("overlap left " .. sum) print(table.concat(out, ", "))
	return
end
SCENES[ARGS[1]]()
if quiet then
	for title, t in pairs({ ["largest turn a frame"] = worst, ["largest change of it"] = jolt, ["and"] = slip }) do
		local l = {} for k, x in pairs(t) do table.insert(l, { x[1], string.format("%s %.2f (%.1f s)", k, x[1], x[2]) }) end
		table.sort(l, function(a, b) return a[1] > b[1] end)
		for i, x in ipairs(l) do l[i] = x[2] end
		print(title .. ": " .. table.concat(l, ", ", 1, math.min(#l, 12)))
	end
	local l = {} for k, x in pairs(gaps) do if x[1] < 0.2 then table.insert(l, string.format("%s %.2f (%.1f s)", k, x[1], x[2])) end end
	table.sort(l)
	print("closer than 0.2 studs: " .. table.concat(l, ", "))
	print(string.format("%d frames", done))
	return
end
local function group(model, parts_, names_, copies, show)
	local n, p = {}, {}
	for _, name in ipairs(names_) do table.insert(n, '"' .. name .. '"') local q = parts_[name].pivot table.insert(p, string.format('"%s":[%g,%g,%g]', name, q.X, q.Y, q.Z)) end
	return '{"model":"' .. model .. '","copies":' .. copies .. ',"names":[' .. table.concat(n, ",") .. '],"pivots":{' .. table.concat(p, ",") .. "}" .. (show and ',"show":[' .. table.concat(shows, ",") .. "]" or "") .. "}"
end
print('{"men":' .. #bodies .. ',"groups":[' .. group("Cradle", parts, names, 1) .. "," .. group("CradleFeeler", (rigOf(FEELER)), fnames, #feelers) .. "," .. group("Clinger", cparts, cnames, #crawlers, true)
	.. '],"marks":[' .. table.concat(marks, ",") .. '],"halo":7,"glow":[' .. table.concat(glow, ",") .. '],"beads":[' .. table.concat(beads, ",") .. '],"frames":[' .. table.concat(frames, ",") .. "]}")

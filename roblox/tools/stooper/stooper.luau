-- Plays StooperMotion over its three sleepers and prints every frame for tools/keeper/film.cjs. ARGS: scene (feed, notice, check, cost), seconds.
local SM = require({ __mod = "StooperMotion" })
local ANIM = require({ __mod = "WeaponAnims" })
local v = function(a) return a and Vector3.new(a[1], a[2], a[3]) or nil end
local parts, names, seen = {}, {}, {}
for name, p in pairs(RIG) do parts[name] = { parent = p.parent, pivot = v(p.pivot), centre = v(p.centre), hinge = v(p.hinge) } end
local function visit(name) if seen[name] then return end seen[name] = true if parts[name].parent then visit(parts[name].parent) end table.insert(names, name) end
local all = {} for name in pairs(parts) do table.insert(all, name) end table.sort(all) for _, name in ipairs(all) do visit(name) end
local state, bodies = SM.new(parts), {}
for _, who in ipairs({ "Middle", "Right", "Left" }) do
	local b = Body.new(nil)
	b:solve()
	local seat = SEATS[who]
	if seat then -- each of the outer two faces the pad on its brow
		local to = parts["Pad" .. who].centre - v(seat.root)
		b.root.CFrame = b.root.CFrame * CFrame.new(v(seat.root)) * CFrame.Angles(0, math.atan2(-to.X, -to.Z), 0)
	end
	table.insert(bodies, { who = who, body = b })
end
local base = bodies[1].body.root.CFrame
local frames, last, before, worst, jolt, slip = {}, {}, {}, {}, {}, {}
local function note(t, key, size, at) if not t[key] or size > t[key][1] then t[key] = { size, at } end end
local at = 0
local function run(seconds, input)
	for i = 1, math.floor(seconds * 60 + 0.5) do
		at += 1 / 60
		local pose, men = SM.update(state, 1 / 60, input(i / 60))
		local out, world = {}, {}
		local function put(cf) local w, x, y, z = QuatOf(cf) for _, n in ipairs({ cf.X, cf.Y, cf.Z, w, x, y, z }) do table.insert(out, string.format("%.5f", n)) end end
		for _, m in ipairs(bodies) do
			local b, s = m.body, men[m.who]
			for _, key in ipairs(Body.ORDER) do b.joints[key].Transform = s[key] and ANIM.toJoint(b.joints[key], s[key]) or CFrame.identity end
			b.joints.R.Transform = ANIM.offset(b.joints.R, Vector3.new(0, -s.drop, 0)) * b.joints.R.Transform
			b:solve()
			for _, key in ipairs(Body.ORDER) do put(b.parts[key].CFrame) end
		end
		for _, name in ipairs(names) do
			local p = parts[name]
			local up = p.parent and parts[p.parent]
			world[name] = (up and world[p.parent] * CFrame.new(p.pivot - up.pivot) or base * CFrame.new(p.pivot)) * pose[name]
			put(world[name])
			assert(world[name].X == world[name].X, name .. " is not a number")
			local kind = name:gsub("%d.*$", "")
			local turn = last[name] and select(2, (last[name].Rotation:Inverse() * pose[name].Rotation):ToAxisAngle()) or 0
			if last[name] then
				note(worst, kind, math.deg(math.abs(turn)), at)
				if before[name] then note(jolt, kind, math.deg(math.abs(math.abs(turn) - before[name])), at) end
				before[name] = math.abs(turn)
			end
			last[name] = pose[name]
			-- does what must stay put stay put, and do the joints stay together?
			if name:match("Foot$") or name:match("^Pad") or name == "Head" then note(slip, kind == name and name or name:match("Foot") and "Foot" or kind, (world[name].Position - (base * CFrame.new(p.pivot)).Position).Magnitude, at) end
		end
		for _ = 1, 3 do table.insert(out, "0") end
		table.insert(frames, "[" .. table.concat(out, ",") .. "]")
	end
end
local far = function() return {} end
if ARGS[1] == "cost" then
	local n, c = 5000, os.clock()
	for _ = 1, n do SM.update(state, 1 / 60, {}) end
	print(string.format("%.1f us a frame", (os.clock() - c) / n * 1e6))
	return
end
if ARGS[1] == "notice" then run(6, far) run(8, function() return { look = Vector3.new(6, 1, -14) } end) else run(tonumber(ARGS[2] or "20"), far) end
if ARGS[1] == "check" then
	for title, t in pairs({ ["largest turn a frame"] = worst, ["largest change of it"] = jolt, ["studs from its place at rest"] = slip }) do
		local l = {} for k, x in pairs(t) do table.insert(l, { x[1], string.format("%s %.2f (%.1f s)", k, x[1], x[2]) }) end
		table.sort(l, function(a, b) return a[1] > b[1] end)
		for i, x in ipairs(l) do l[i] = x[2] end
		print(title .. ": " .. table.concat(l, ", ", 1, math.min(#l, 9)))
	end
	return
end
local n, p = {}, {}
for _, name in ipairs(names) do table.insert(n, '"' .. name .. '"') local q = parts[name].pivot table.insert(p, string.format('"%s":[%g,%g,%g]', name, q.X, q.Y, q.Z)) end
-- the film counts from the floor: a sleeper's root is 3 studs above it
print('{"model":"Stooper","men":3,"names":[' .. table.concat(n, ",") .. '],"pivots":{' .. table.concat(p, ",") .. '},"marks":[],"frames":[' .. table.concat(frames, ",") .. "]}")

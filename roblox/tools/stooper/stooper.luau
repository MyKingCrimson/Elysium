-- Plays StooperMotion over its three sleepers and prints every frame for tools/keeper/film.cjs. ARGS: scene, seconds, "check" (numbers, no frames).
-- Scenes: feed, notice, fight, letgo, walk; cost.
local SM = require({ __mod = "StooperMotion" })
local ANIM = require({ __mod = "WeaponAnims" })
local v = function(a) return a and Vector3.new(a[1], a[2], a[3]) or nil end
local parts, names, seen = {}, {}, {}
for name, p in pairs(RIG) do parts[name] = { parent = p.parent, pivot = v(p.pivot), centre = v(p.centre), hinge = v(p.hinge), eye = p.eye, most = p.most, looks = v(p.looks), light = p.light, rise = v(p.rise) } end
local function visit(name) if seen[name] then return end seen[name] = true if parts[name].parent then visit(parts[name].parent) end table.insert(names, name) end
local all = {} for name in pairs(parts) do table.insert(all, name) end table.sort(all) for _, name in ipairs(all) do visit(name) end
local state, bodies = SM.new(parts), {}
local man = Body.new(nil) -- somebody awake before it, where its blows land; far away unless a scene brings them
man.root.CFrame = CFrame.new(0, -500, 0) man:solve()
for _, who in ipairs({ "Middle", "Right", "Left" }) do
	local b = Body.new(nil)
	b:solve()
	local seat = SEATS[who]
	if seat then b.root.CFrame = b.root.CFrame * CFrame.new(v(seat.root)) * CFrame.Angles(0, math.rad(seat.turn), 0) end
	table.insert(bodies, { who = who, body = b })
end
local base, ground = bodies[1].body.root.CFrame, CFrame.new() -- ground: where its root has walked to
local quiet = ARGS[#ARGS] == "check"
local frames, glow, marks, last, before, worst, jolt, slip, tips = {}, {}, {}, {}, {}, {}, {}, {}, {}
local function note(t, key, size, at) if not t[key] or size > t[key][1] then t[key] = { size, at } end end
local at, soles = 0, {}
-- Does an arm come through a leg, the neck, the head or a sleeper? Limbs as lines with a thickness, sleepers as boxes.
local THICK = { Arm = 0.32, Leg = 0.2, Neck = 0.55, Head = 0.8, Tail = 0.7 }
local gaps = {}
local function apart(a, b, c, d) -- the shortest way between two lines
	local best = math.huge
	for i = 0, 6 do
		local p = a:Lerp(b, i / 6)
		local along = d - c
		best = math.min(best, (p - (c + along * math.clamp((p - c):Dot(along) / math.max(along:Dot(along), 1e-6), 0, 1))).Magnitude)
	end
	return best
end
local function touch(world)
	local lines = {}
	for _, name in ipairs(names) do
		local kind = name:match("^Arm") or name:match("^Leg") or name:match("^Neck") or name:match("^Tail") or (name == "Head" and name)
		if kind then
			local side = name:match("Left") or name:match("Right") or ""
			local limb = kind == "Leg" and name:match("^Leg%d") .. side or kind .. side
			local tip = kind == "Head" and Vector3.new(0.08, 4.3, -1.2) or parts[name].centre * 2 - parts[name].pivot
			table.insert(lines, { limb, world[name].Position, world[name] * (tip - parts[name].pivot), THICK[kind], kind })
		end
	end
	for tool, arm in pairs({ BladeEdge3 = "ArmLeft", BladeEdge6 = "ArmLeft", TipLeft3 = "ArmRight" }) do -- the weapons
		if world[tool] then table.insert(lines, { arm, world[arm .. 7].Position, world[tool].Position, 0.2, "Arm" }) end
	end
	local function low(key, gap) if not gaps[key] or gap < gaps[key][1] then gaps[key] = { gap, at } end end
	for _, a in ipairs(lines) do
		if a[5] == "Arm" then
			for _, b in ipairs(lines) do
				if b[1] ~= a[1] and (b[5] ~= "Arm" or a[1] < b[1]) then low(a[1] .. "-" .. b[1], apart(a[2], a[3], b[2], b[3]) - a[4] - b[4]) end
			end
		end
		if a[5] == "Arm" or a[5] == "Leg" or a[5] == "Tail" then
			for _, m in ipairs(bodies) do
				for _, key in ipairs({ "R", "W", "N", "RS", "LS", "RE", "LE", "RH", "LH", "RK", "LK" }) do
					local part, half = m.body.parts[key], key == "W" and Vector3.new(1, 0.8, 0.5) or key == "R" and Vector3.new(1, 0.2, 0.5) or key == "N" and Vector3.new(0.6, 0.6, 0.6) or Vector3.new(0.5, 0.55, 0.5)
					for i = 0, 4 do
						local q = part.CFrame:PointToObjectSpace(a[2]:Lerp(a[3], i / 4))
						local out = Vector3.new(math.max(math.abs(q.X) - half.X, 0), math.max(math.abs(q.Y) - half.Y, 0), math.max(math.abs(q.Z) - half.Z, 0)).Magnitude
						if not (a[1] == "Arm" .. m.who and state.free[m.who] < 4.2) then low(a[1] .. "-sleeper" .. m.who, out - a[4]) end
					end
				end
			end
		end
	end
end
local function run(seconds, input, title)
	if title then table.insert(marks, string.format('[%d,"%s"]', #frames, title)) end
	for i = 1, math.floor(seconds * 60 + 0.5) do
		at += 1 / 60
		local given = input(i / 60)
		given.lying = {}
		for _, m in ipairs(bodies) do
			if state.free[m.who] > 5.2 then
				for _, key in ipairs({ "R", "W", "N", "RE", "LE", "RK", "LK" }) do table.insert(given.lying, (base * ground):Inverse() * m.body.parts[key].CFrame.Position) end
			end
		end
		local pose, men = SM.update(state, 1 / 60, given)
		if given.walk or given.turn then ground = ground * CFrame.new((given.walk or Vector3.new()) / 60) * CFrame.Angles(0, (given.turn or 0) / 60, 0) end
		local out, world = {}, {}
		local function put(cf) local w, x, y, z = QuatOf(cf) for _, n in ipairs({ cf.X, cf.Y, cf.Z, w, x, y, z }) do table.insert(out, string.format("%.5f", n)) end end
		for _, m in ipairs(bodies) do
			local b, s = m.body, men[m.who]
			for _, key in ipairs(Body.ORDER) do b.joints[key].Transform = s[key] and ANIM.toJoint(b.joints[key], s[key]) or CFrame.identity end
			local frame = b.joints.R.C0.Rotation
			b.joints.R.Transform = frame:Inverse() * s.hips * frame
			b.joints.W.Transform = b.joints.W.Transform * CFrame.new(b.joints.W.C0.Rotation:Inverse() * s.chest)
			for _, key in ipairs({ "N", "RS", "LS" }) do b.joints[key].Transform = ANIM.offset(b.joints[key], s.chest * -1) * b.joints[key].Transform end
			for key, y in pairs({ RS = s.shrugR, LS = s.shrugL }) do b.joints[key].Transform = ANIM.offset(b.joints[key], Vector3.new(0, y, 0)) * b.joints[key].Transform end
			b:solve()
			for _, key in ipairs(Body.ORDER) do put(b.parts[key].CFrame) end
		end
		for _, key in ipairs(Body.ORDER) do put(man.parts[key].CFrame) end
		for _, name in ipairs(names) do
			local p = parts[name]
			local up = p.parent and parts[p.parent]
			world[name] = (up and world[p.parent] * CFrame.new(p.pivot - up.pivot) or base * ground * CFrame.new(p.pivot)) * pose[name]
			put(world[name])
			assert(world[name].X == world[name].X, name .. " is not a number")
			local kind = name:gsub("%d.*$", "")
			if last[name] then
				local turn = math.abs((select(2, (last[name].Rotation:Inverse() * pose[name].Rotation):ToAxisAngle())))
				note(worst, kind, math.deg(turn), at)
				if before[name] then note(jolt, kind, math.deg(math.abs(turn - before[name])), at) end
				before[name] = turn
			end
			last[name] = pose[name]
			if name:match("Foot$") then -- a foot that is down does not slide
				local was, now = soles[name], world[name].Position
				if was and math.max(was.Y, now.Y) < (base * p.pivot).Y + 1e-3 then note(slip, "Foot", (now - was).Magnitude, at) end
				soles[name] = now
			end
		end
		-- the head stays on the head it holds, and the pads on theirs, until they open
		for name, part in pairs({ Middle = "Head", Right = "PadRight", Left = "PadLeft" }) do
			if state.free[name] < 2.7 then
				local body = bodies[name == "Middle" and 1 or name == "Right" and 2 or 3].body.parts.N.CFrame.Position
				local off = world[part].Position - body
				tips[part] = tips[part] or off
				note(slip, part, (off - tips[part]).Magnitude, at)
			end
		end
		if quiet then touch(world) end
		local g = base * ground * state.pearlAt
		table.insert(glow, string.format("[%.3f,%.3f,%.3f,%.3f]", state.pearl, g.X, g.Y, g.Z))
		for _, n in ipairs({ state.dark, state.fade, state.fade }) do table.insert(out, string.format("%.3f", n)) end
		if not quiet then table.insert(frames, "[" .. table.concat(out, ",") .. "]") else table.insert(frames, "") end
	end
end
local V = Vector3.new
local function still() return {} end
local function fight(move, aim, loose, keep) return function(s) local f = s * 60 return { mode = "fighting", loose = loose, keep = keep, look = V(2, 1, -8), move = move and f <= SM.Moves[move].frames and move or nil, frame = f, aim = aim } end end
local SCENES = {
	feed = function() run(tonumber(ARGS[2] or "20"), still) end,
	notice = function() run(6, still) run(8, function() return { look = V(6, 1, -14) } end) end,
	fight = function()
		run(2, still)
		local keep = { Left = true }
		run(6.4, fight(nil, nil, false, keep), "One arm lets go and becomes the lash") run(3.4, fight("Sweep", nil, false, keep), "Sweep, while the other still holds")
		run(6.6, fight(), "The other becomes the sickle") run(3, fight("Reap"), "Reap") run(3, fight("Grab"), "Grab")
		run(5, fight(nil, nil, true), "Its posture breaks: it lets the middle one go")
		run(3.4, fight("Sweep", 0.7, true), "Sweep") run(3, fight("Reap", 0.3, true), "Reap") run(3.2, fight("Grab", -0.6, true), "Grab")
		run(7, function() return {} end, "It takes them up again")
	end,
	flow = function() -- it comes on, and lash and sickle swing in turn without a pause
		state.free = { Middle = 6.4, Right = 6.4, Left = 6.4 }
		ground = CFrame.new(0, 0, -40)
		man.root.CFrame = CFrame.new(1.5, 3, -57) * CFrame.Angles(0, math.pi, 0) man:solve()
		run(3.4, function(s) return { mode = "fighting", loose = true, look = V(0, 1, -12), walk = V(0, 0, s > 1.8 and -2.6 * math.min(1, (s - 1.8) * 2) or 0) } end)
		for i, n in ipairs({ "Sweep", "Reap", "Sweep", "Reap" }) do
			local m = SM.Moves[n]
			local side = n == "Sweep" and 1 or -1
			run((i < 4 and m.next or m.frames) / 60, function(s)
				local f = s * 60 - 1
				local go = math.max(0, 1 - math.abs(f - m.hit[1]) / 26) -- it steps into the blow, and is carried round by it
				return { mode = "fighting", loose = true, look = V(0, 1, -12), move = f < m.frames and n or nil, frame = f, aim = 0, walk = V(0, 0, -3.2 * go), turn = 0.24 * side * go }
			end, n)
		end
		run(2, function(s) return { mode = "fighting", loose = true, look = V(0, 1, -12), walk = V(0, 0, -2.6) } end)
	end,
	letgo = function() run(3, still) run(10.2, function() return { mode = "letting_go" } end, "Beaten: it lays all three down") end,
	walk = function()
		state.free = { Middle = 6.4, Right = 6.4, Left = 6.4 }
		local on = function(z, turn) return function() return { mode = "walking", walk = V(0, 0, z), turn = turn } end end
		run(2, on(0)) run(8, on(-2.8)) run(4, on(-2.4, 0.25)) run(4, on(0))
	end,
}
if ARGS[1] == "cost" then
	for _, case in ipairs({ { "feeding", still }, { "someone near", function() return { look = V(6, 1, -14) } end }, { "walking", function() return { mode = "walking", walk = V(0, 0, -2.8) } end }, { "attacking", function(s) return fight("Sweep", 0.3, true)(s % 2.3) end } }) do
		for i = 1, 600 do SM.update(state, 1 / 60, case[2](i / 60)) end
		local n, best = 276, math.huge -- one round is one whole strike; the quickest of forty is the least disturbed by other work
		for _ = 1, 40 do
			local c = os.clock()
			for i = 1, n do SM.update(state, 1 / 60, case[2](i / 60)) end
			best = math.min(best, (os.clock() - c) / n * 1e6)
		end
		print(string.format("%s: %.0f us a frame", case[1], best))
	end
	return
end
SCENES[ARGS[1]]()
if quiet then
	for title, t in pairs({ ["largest turn a frame"] = worst, ["largest change of it"] = jolt, ["studs from where it belongs"] = slip }) do
		local l = {} for k, x in pairs(t) do table.insert(l, { x[1], string.format("%s %.2f (%.1f s)", k, x[1], x[2]) }) end
		table.sort(l, function(a, b) return a[1] > b[1] end)
		for i, x in ipairs(l) do l[i] = x[2] end
		print(title .. ": " .. table.concat(l, ", ", 1, math.min(#l, 9)))
	end
	local l = {} for k, x in pairs(gaps) do if x[1] < 0.15 then table.insert(l, string.format("%s %.2f (%.1f s)", k, x[1], x[2])) end end
	table.sort(l)
	print("closer than 0.15 studs: " .. table.concat(l, ", "))
	return
end
local n, p = {}, {}
for _, name in ipairs(names) do table.insert(n, '"' .. name .. '"') local q = parts[name].pivot table.insert(p, string.format('"%s":[%g,%g,%g]', name, q.X, q.Y, q.Z)) end
print('{"model":"Stooper","men":4,"names":[' .. table.concat(n, ",") .. '],"pivots":{' .. table.concat(p, ",") .. '},"marks":[' .. table.concat(marks, ",") .. '],"glow":[' .. table.concat(glow, ",") .. '],"frames":[' .. table.concat(frames, ",") .. "]}")

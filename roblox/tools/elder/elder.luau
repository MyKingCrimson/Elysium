-- Plays ElderRestMotion and ElderMotion and prints the frames for tools/keeper/film.cjs. ARGS: scene, then "check" (numbers, no frames) or from, to, step.
local RM = require({ __mod = "ElderRestMotion" })
local MM = require({ __mod = "MotionMath" })
local WM = MODS.ElderMotion and require({ __mod = "ElderMotion" })
local V = Vector3.new
local v = function(a) return a and V(a[1], a[2], a[3]) or nil end
local base = CFrame.new(0, 14, 0) -- the root in the world: the floor is at 0
local function rigOf(list)
	local parts, names, seen, all = {}, {}, {}, {}
	for name, p in pairs(list) do parts[name] = { parent = p.parent, pivot = v(p.pivot), centre = v(p.centre), hinge = v(p.hinge), eye = p.eye, most = p.most, looks = v(p.looks), light = p.light, rise = v(p.rise) } table.insert(all, name) end
	local function visit(name) if seen[name] then return end seen[name] = true if parts[name].parent then visit(parts[name].parent) end table.insert(names, name) end
	table.sort(all) for _, name in ipairs(all) do visit(name) end
	return parts, names
end
local quiet, from, to, every = ARGS[2] == "check", tonumber(ARGS[2] or "0") or 0, tonumber(ARGS[3] or "100000"), tonumber(ARGS[4] or "2")
local frames, beads, shine, done, at = {}, {}, {}, 0, 0
local worst, jolt, far, last, before = {}, {}, {}, {}, {}
local function note(t, key, size) if not t[key] or size > t[key][1] then t[key] = { size, at } end end
local man = Body.new(nil) -- somebody stands there, for the size
local creatures = {}
local function creature(model, motion, list)
	local parts, names = rigOf(list)
	local c = { model = model, motion = motion, parts = parts, names = names, state = motion.new(parts), root = base }
	table.insert(creatures, c)
	return c
end
local rest = creature("ElderRest", RM, REST)
local walker = WM and creature("ElderWalker", WM, WALKER)
local path = {} -- how high its head goes, four times a second
local TIPS, deep, slip, high = {}, {}, {}, {}
if walker then
	local function tip(name, at) TIPS[name] = CFrame.new(at - walker.parts[name].pivot) * V() end
	for s, side in ipairs({ "Left", "Right" }) do
		local x = s == 1 and -1 or 1
		tip("Foreleg" .. side .. "Claw", V(9.6 * x, -13.2, -25.1)) tip("Leg1" .. side .. "Foot", V(16.4 * x, -14, 0.7)) tip("Leg2" .. side .. "Foot", V(16.9 * x, -14, 14.7)) tip("Leg3" .. side .. "Foot", V(15.4 * x, -14, 29.7))
	end
	for _, l in ipairs({ "UpperLeft", "UpperRight", "LowerLeft", "LowerRight" }) do local name = "Lance" .. l .. "Claw" local q = walker.parts[name] tip(name, q.centre + (q.centre - q.pivot)) end
	local q = walker.parts.TailEnd tip("TailEnd", q.centre * 2 - q.pivot)
end
local AWAY = CFrame.new(0, -400, 0)
-- input: seconds -> what the resting one gets, what the walking one gets (nil: not there), its root in the world, where the man stands
local function run(seconds, input)
	for i = 1, math.floor(seconds * 60 + 0.5) do
		at = done / 60
		local given = { input(i / 60) }
		local write = not quiet and done >= from and done < to and (done - from) % every == 0
		local out, b, s = {}, {}, {}
		local function put(cf) if not write then return end local w, x, y, z = QuatOf(cf) table.insert(out, string.format("%.3f,%.3f,%.3f,%.4f,%.4f,%.4f,%.4f", cf.X, cf.Y, cf.Z, w, x, y, z)) end
		if given[5] then -- somebody who is knocked off their feet
			if given[5] == "stagger" then man:react("stagger", 1.1) end
			man:step(1 / 60, V())
			man.root.CFrame = given[4]
			man:solve()
		end
		if write then
			man.root.CFrame = given[4] or CFrame.new(-34, 3, -26) * CFrame.Angles(0, math.rad(-125), 0)
			if not given[4] or not given[5] then man:solve() end
			for _, key in ipairs(Body.ORDER) do put(man.parts[key].CFrame) end
		end
		for n, c in ipairs(creatures) do
			local here = given[n]
			local pose = c.motion.update(c.state, 1 / 60, here or {})
			local root = here and (n == 2 and given[3] or base) or AWAY
			local world = {}
			for _, name in ipairs(c.names) do
				local p = c.parts[name]
				world[name] = (p.parent and world[p.parent] * CFrame.new(p.pivot - c.parts[p.parent].pivot) or root * CFrame.new(p.pivot)) * pose[name]
				assert(world[name].X == world[name].X, name .. " is not a number")
				put(world[name])
				local kind, key = name:match("^Leg") and name or name:gsub("%d.*$", ""), n .. name
				if last[key] and here then
					local turn = math.deg(math.abs((select(2, (last[key].Rotation:Inverse() * world[name].Rotation):ToAxisAngle()))))
					note(worst, kind, turn) note(far, kind, (last[key].Position - world[name].Position).Magnitude * 60)
					if before[key] then note(jolt, kind, math.abs(turn - before[key])) end
					before[key] = turn
				end
				last[key] = here and world[name] or nil
			end
			if here and n == 2 and quiet and done % 15 == 0 then local p = world.Head.Position table.insert(path, string.format("%.1f:%.1f", at, p.Y)) end
			if here and n == 2 and quiet then -- tips against the ground, and feet that should stand
				for name, tip in pairs(TIPS) do
					local p = world[name] * tip
	note(deep, name, -p.Y)
				end
				for _, leg in ipairs(c.state.legs) do
					local name = leg.names[#leg.names]
					local p = world[name] * TIPS[name]
					if leg.since >= leg.long and leg.was and not (here.move == "Stamp") then note(slip, name, (V(p.X, 0, p.Z) - leg.was).Magnitude * 60) note(high, name, p.Y) end
					leg.was = leg.since >= leg.long and V(p.X, 0, p.Z) or nil
				end
			end
			if here then
				for _, q in ipairs(c.state.beads) do local p = root * q[1] table.insert(b, string.format("[%.2f,%.2f,%.2f,%.2f,%.2f,%.2f]", p.X, p.Y, p.Z, q[2], q[3], q[4] or 0)) end
				for _, q in ipairs(c.state.puffs) do local p = root * q[1] table.insert(b, string.format("[%.2f,%.2f,%.2f,%.2f,%.2f,-1]", p.X, p.Y, p.Z, q[2], q[3])) end
			end
			table.insert(s, string.format("%.3f", c.state.shine))
		end
		if write then
			table.insert(out, "0,0,0")
			table.insert(frames, "[" .. table.concat(out, ",") .. "]")
			table.insert(beads, "[" .. table.concat(b, ",") .. "]")
			table.insert(shine, "[" .. table.concat(s, ",") .. "]")
		end
		done += 1
	end
end
local SCENES = {
	rest = function() run(30, function() return {} end) end,
	seen = function() run(2, function() return {} end) run(8, function() return { look = base:PointToObjectSpace(V(-34, 3, -26)) } end) end, -- its eyes find whoever stands there, one after another
	shell = function() run(3, function() return {} end) run(RM.ShellSeconds + 3, function(s) return { shelling = s } end) end,
	hatch = function() -- it breaks open; what comes out climbs over the rim and walks off
		run(2, function() return { shelling = 60 } end)
		local z = -2
		run(RM.HatchSeconds + 11, function(s)
			local b = s - RM.BurstSeconds
			if b < 0 then return { hatch = s }, { birth = 0 }, base * CFrame.new(0, 0, z) end -- it lies folded up inside: the cracks show it
			local speed = 9 * MM.between(b, 1.6, 3.2)
			z = z - speed / 60
			return { hatch = s }, { birth = b < 8 and b or nil, walk = V(0, 0, -speed) }, base * CFrame.new(0, 0, z)
		end)
	end,
	walk = function() -- straight on, then round a bend
		local cf = base * CFrame.new(0, 0, 70)
		run(16, function(s)
			local speed, turn = 13 * MM.between(s, 0.5, 2) * (1 - MM.between(s, 13.5, 15)), 0.32 * MM.swell(s, 6, 7.5, 10, 11.5)
			cf = cf * CFrame.new(0, 0, -speed / 60) * CFrame.Angles(0, turn / 60, 0)
			return nil, { walk = V(0, 0, -speed), turn = turn }, cf, s > 6.5 and CFrame.new(36, 3, -34) * CFrame.Angles(0, math.rad(70), 0) or nil -- out of its way round the bend
		end)
	end,
	still = function() run(14, function() return nil, {} end) end,
	hunt = function() -- one breath: it stalks, bends round, bursts forward, four lances, steps round its prey, stamps and stalks on
		local far, about, was, hit = 100, 0.9, nil, false
		local keys = { -- seconds, studs a second nearer, and round its prey, degrees it looks aside from it
			{ 0, 6, 8, 52 }, { 3, 6, 8, 52 }, { 4.6, 8, 11, 50 }, { 5.4, 9, 13, 44 }, { 6.3, 17, 26, 32 }, { 7.0, 12, 20, 16 }, { 8.1, 0, 0, 0 }, { 9.3, 0, 0, 0 }, { 10.4, -1, 9, 4 }, { 11.2, 0, 17, 14 }, { 12.0, 1, 12, 10 }, { 12.8, 0, 0, 0 },
			{ 14.2, 0, 0, 0 }, { 15.2, 0, 10, 26 }, { 16.5, -2, 11, 60 }, { 18, -2, 11, 70 } }
		run(18, function(s)
			local n = 1 while n < #keys - 1 and s >= keys[n + 1][1] do n = n + 1 end
			local a, b = keys[n], keys[n + 1]
			local u = MM.between(s, a[1], b[1])
			local near, round, aside = a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, math.rad(a[4] + (b[4] - a[4]) * u)
			far, about = far - near / 60, about + round / far / 60
			local place = Vector3.new(math.sin(about) * far, 0, math.cos(about) * far)
			local cf = CFrame.new(0, base.Y, 0) * CFrame.new(place.X, 0, place.Z) * CFrame.Angles(0, about - aside, 0)
			local walk, turn = V(), 0
			if was then
				local go = cf:VectorToObjectSpace(cf.Position - was.Position) * 60
				walk, turn = V(go.X, 0, go.Z), select(2, (was.Rotation:Inverse() * cf.Rotation):ToEulerAnglesXYZ()) * 60
			end
			was = cf
			local g = { mode = s > 4 and s < 15 and "fighting" or nil, look = cf:PointToObjectSpace(V(0, 3, 0)), walk = walk, turn = turn }
			for _, m in ipairs({ { "Volley", 7.7 }, { "Stamp", 12.0 } }) do local f = (s - m[2]) * 60 if f >= 0 and f < WM.Moves[m[1]].frames then g.move, g.frame = m[1], f end end
			local ago = g.move == "Stamp" and (g.frame - WM.Moves.Stamp.hit[1]) / 60 or -1
			local stand = CFrame.new(0, 3, 0) * CFrame.Angles(0, about + math.pi, 0)
			if ago >= 0 and not hit then hit = true return nil, g, cf, stand, "stagger" end
			return nil, g, cf, stand * CFrame.new(0, 0, hit and (ago >= 0 and 4.5 * MM.between(ago, 0.05, 0.9) or 4.5) or 0), "on"
		end)
	end,
	fight = function()
		local foe = V(3, -11, -41)
		local hit = false
		local stand = base * CFrame.new(foe) * CFrame.Angles(0, math.pi, 0)
		local function play(seconds, list) run(seconds, function(s)
			local g = { mode = "fighting", look = foe }
			for _, m in ipairs(list) do local f = (s - m[2]) * 60 if f >= 0 and f < WM.Moves[m[1]].frames then g.move, g.frame = m[1], f end end
			local ago = g.move == "Stamp" and (g.frame - WM.Moves.Stamp.hit[1]) / 60 or -1 -- the stamp shakes him off his feet
			if ago >= 0 and not hit then hit = true return nil, g, base, stand, "stagger" end
			return nil, g, base, stand * CFrame.new(0, 0, 4.5 * MM.between(ago, 0.05, 0.9)), hit and "on"
		end) end
		play(3, { { "Lance", 1 } }) play(3.8, { { "Volley", 0.5 } }) play(3.4, { { "Stamp", 0.5 } }) play(2, {})
	end,
}
if ARGS[1] == "cost" then
	for _, c in ipairs(creatures) do
		for i = 1, 300 do c.motion.update(c.state, 1 / 60, {}) end
		local best = math.huge
		for _ = 1, 20 do
			local t = os.clock()
			for i = 1, 180 do c.motion.update(c.state, 1 / 60, {}) end
			best = math.min(best, (os.clock() - t) / 180 * 1e6)
		end
		print(string.format("%s: %.0f us a frame", c.model, best))
	end
	return
end
SCENES[ARGS[1]]()
if quiet then
	for title, t in pairs({ ["largest turn a frame"] = worst, ["largest change of it"] = jolt, ["studs a second"] = far, ["deepest under the ground"] = deep, ["a standing foot slips (studs a second)"] = slip, ["a standing foot hangs"] = high }) do
		local l = {} for k, x in pairs(t) do table.insert(l, { x[1], string.format("%s %.2f (%.1f s)", k, x[1], x[2]) }) end
		table.sort(l, function(a, b) return a[1] > b[1] end)
		for i, x in ipairs(l) do l[i] = x[2] end
		print(title .. ": " .. table.concat(l, ", ", 1, math.min(#l, 12)))
	end
	print("its head: " .. table.concat(path, " "))
	print(string.format("%d frames", done))
	return
end
local groups = {}
for _, c in ipairs(creatures) do
	local n, p = {}, {}
	for _, name in ipairs(c.names) do table.insert(n, '"' .. name .. '"') local q = c.parts[name].pivot table.insert(p, string.format('"%s":[%g,%g,%g]', name, q.X, q.Y, q.Z)) end
	table.insert(groups, '{"model":"' .. c.model .. '","copies":1,"names":[' .. table.concat(n, ",") .. '],"pivots":{' .. table.concat(p, ",") .. "}}")
end
print('{"men":1,"groups":[' .. table.concat(groups, ",") .. '],"marks":[],"shine":[' .. table.concat(shine, ",") .. '],"beads":[' .. table.concat(beads, ",") .. '],"frames":[' .. table.concat(frames, ",") .. "]}")

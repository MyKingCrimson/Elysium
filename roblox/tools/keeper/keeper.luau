-- Plays KeeperMotion on a sleeper and prints every frame. ARGS[1] = scene; RIG is written in by film.py.
local KM = require({ __mod = "KeeperMotion" })
local ANIM = require({ __mod = "WeaponAnims" })
local parts = {}
for name, p in pairs(RIG) do
	local v = function(a) return a and Vector3.new(a[1], a[2], a[3]) or nil end
	parts[name] = { parent = p.parent, pivot = v(p.pivot), centre = v(p.centre), along = v(p.along), hinge = v(p.hinge) }
end
local state = KM.new(parts)
local b = Body.new(nil)
local names, seen = {}, {}
local function visit(name) -- parents before children
	if seen[name] then return end
	seen[name] = true
	if parts[name].parent then visit(parts[name].parent) end
	table.insert(names, name)
end
local all = {}
for name in pairs(parts) do table.insert(all, name) end
table.sort(all)
for _, name in ipairs(all) do visit(name) end
b:solve()
local rest = b.parts.W.CFrame:Inverse() * b.root.CFrame
local frames, marks, worst = {}, {}, 0
local at, look = 0, Vector3.new(3, 1, -9)
local function record(sleeper)
	local out = {}
	local function put(cf)
		local w, x, y, z = QuatOf(cf)
		for _, n in ipairs({ cf.X, cf.Y, cf.Z, w, x, y, z }) do table.insert(out, string.format("%.5f", n)) end
	end
	for _, key in ipairs(Body.ORDER) do put(b.parts[key].CFrame) end
	local world = {}
	for _, name in ipairs(names) do
		local p = parts[name]
		local up = p.parent and parts[p.parent]
		local base = up and world[p.parent] * CFrame.new(p.pivot - up.pivot) or b.root.CFrame * CFrame.new(p.pivot)
		world[name] = base * state.pose[name]
		put(world[name])
	end
	state.world = world
	for _, n in ipairs({ sleeper.dark, sleeper.eyeFade, sleeper.fade }) do table.insert(out, string.format("%.3f", n)) end
	return "[" .. table.concat(out, ",") .. "]"
end
local last = {}
-- `jerk`: how hard each piece starts, stops or turns round: the change of its turn from one frame to the next, in degrees a frame
local speeds, jolts, before, section = {}, {}, {}, ""
local function jolt(pose)
	for name, cf in pairs(pose) do
		if before[name] then
			local axis, a = (before[name].Rotation:Inverse() * cf.Rotation):ToAxisAngle()
			local v = math.abs(a) < 1e-6 and Vector3.zero or axis * math.deg(a)
			local kind = name:gsub("%d.*$", "") .. " / " .. section
			local size = speeds[name] and (v - speeds[name]).Magnitude or 0
			if not jolts[kind] or size > jolts[kind][1] then jolts[kind] = { size, name, at } end
			speeds[name] = v
		end
		before[name] = cf
	end
end
local FPS = tonumber(ARGS[3]) or 60 -- pictures a second: 240 played at 60 is four times as slow
local function run(seconds, input)
	for i = 1, math.floor(seconds * FPS + 0.5) do
		at += 1 / FPS
		local o = type(input) == "function" and input(i / FPS * 60, i / FPS) or input
		o.look = o.look or look
		b:solve()
		o.torso = b.root.CFrame:Inverse() * b.parts.W.CFrame * rest -- last frame's chest, as in the game
		local pose, s = KM.update(state, 1 / FPS, o)
		for _, key in ipairs(Body.ORDER) do b.joints[key].Transform = s[key] and ANIM.toJoint(b.joints[key], s[key]) or CFrame.identity end
		b.joints.R.Transform = ANIM.offset(b.joints.R, Vector3.new(0, -s.drop, 0)) * b.joints.R.Transform
		b:solve()
		-- the largest turn of any piece in one frame: a jump shows here
		for name, cf in pairs(pose) do
			if last[name] and name ~= "Eye" then
				local _, a = (last[name]:Inverse() * cf):ToAxisAngle()
				if a > worst then worst = a state.worstName = name .. " at " .. at end
			end
			last[name] = cf
		end
		if ARGS[1] == "jerk" then jolt(pose) else table.insert(frames, record(s)) end
	end
end
local function mark(text) section = text table.insert(marks, string.format('[%d,"%s"]', #frames, text)) end
local function attack(name)
	mark(name)
	run(KM.Moves[name].frames / 60, function(i) return { mode = "fighting", move = name, frame = i } end)
	mark("")
	run(0.6, { mode = "fighting" })
end
local S = {
	feed = function() look = Vector3.new(4, 1, -60) mark("Feeding") run(tonumber(ARGS[2] or "16"), { mode = "still" }) end,
	hark = function() mark("It notices you") run(5, function(_, t) return { mode = "still", look = Vector3.new(6 - 2.4 * t, 1, -12) } end) end,
	speak = function() mark("Speaking, then listening") run(8, { mode = "speaking" }) end,
	fight = function() run(1.2, { mode = "fighting" }) for _, n in ipairs({ "Lash", "Sweep", "Embrace" }) do attack(n) end end,
	letgoday = function() run(0.5, { mode = "still" }) mark("Letting go") run(KM.ReleaseSeconds, { mode = "letting_go", lit = true }) end,
	letgo = function() run(0.5, { mode = "still" }) mark("Letting go") run(KM.ReleaseSeconds, { mode = "letting_go" }) end,
}
S.all = function() S.feed() S.hark() S.speak() S.fight() mark("") S.letgo() end
if ARGS[1] == "cost" then
	local n = 20000
	local c = os.clock()
	for i = 1, n do KM.update(state, 1 / 60, { mode = "speaking", look = look }) end
	print(string.format("%.1f us a frame", (os.clock() - c) / n * 1e6))
	return
end
if ARGS[1] == "reach" then -- how the server sees an attack: where its arms are at each frame of the hit
	for _, n in ipairs({ "Lash", "Sweep", "Embrace" }) do
		local m = KM.Moves[n]
		for f = m.hit[1], m.hit[2], 2 do
			for _, line in ipairs(KM.reach(state, n, f)) do
				local s = {}
				for _, v in ipairs(line) do table.insert(s, string.format("(%.1f %.1f %.1f)", v.X, v.Y, v.Z)) end
				print(n, f, table.concat(s, " "))
			end
		end
	end
	return
end
if ARGS[1] == "hits" then -- whom each attack strikes, and whether the server's arms are where the players see them
	local KA = require({ __mod = "KeeperAttacks" })
	for _, n in ipairs({ "Lash", "Sweep", "Embrace" }) do
		local m = KM.Moves[n]
		print(string.format("%s: first frame that strikes a standing player (rows: studs away, columns: degrees to its left - / right +)", n))
		print("      " .. table.concat({ " -90", " -60", " -40", " -20", "   0", "  20", "  40", "  60", "  90" }, " "))
		for dist = 2, 13 do
			local row = {}
			for _, deg in ipairs({ -90, -60, -40, -20, 0, 20, 40, 60, 90 }) do
				local at = b.root.CFrame.Position + Vector3.new(math.sin(math.rad(deg)) * dist, 0, -math.cos(math.rad(deg)) * dist)
				local fr
				for f = m.hit[1], m.hit[2] - 1 do -- frame by frame, as the server steps
					fr = fr or KA.touch(n, f, f + 1, b.root.CFrame, at - Vector3.new(0, 2.7, 0), at + Vector3.new(0, 2.2, 0), 1.35)
				end
				table.insert(row, fr and string.format("%4d", math.floor(fr)) or "   .")
			end
			print(string.format("%4d  %s", dist, table.concat(row, " ")))
		end
		local off, where = 0, ""
		run(1, { mode = "fighting" })
		run(m.hit[2] / 60, function(i)
			if i > m.hit[1] then -- the pose now on screen is frame i - 1
				record({ dark = 0, eyeFade = 0, fade = 0 })
				local limbs = {}
				for _, limb in ipairs(state.limbs) do
					if m.arms == "both" or (m.arms == "right") == limb.right then table.insert(limbs, limb) end
				end
				for a, line in ipairs(KM.reach(state, n, i - 1)) do
					for k, name in ipairs(limbs[a].names) do
						local d = (state.world[name].Position - b.root.CFrame * line[k]).Magnitude
						if d > off then off, where = d, name .. " at frame " .. (i - 1) end
					end
				end
			end
			return { mode = "fighting", move = n, frame = i }
		end)
		print(string.format("  drawn and counted arms differ by at most %.2f studs (%s)", off, where))
		run(2, { mode = "fighting" })
	end
	local c, count = os.clock(), 0
	for _ = 1, 200 do
		for f = 46, 55 do KA.touch("Lash", f, f + 1, b.root.CFrame, Vector3.new(30, 0, 0), Vector3.new(30, 5, 0), 1.35) count += 1 end
	end
	print(string.format("server: %.1f us for one target in one frame", (os.clock() - c) / count * 1e6))
	return
end
if ARGS[1] == "jerk" then
	S.all()
	local list = {}
	for kind, j in pairs(jolts) do table.insert(list, { j[1], kind, j[2], j[3] }) end
	table.sort(list, function(a, b) return a[1] > b[1] end)
	for i = 1, math.min(#list, 25) do print(string.format("%5.2f deg  %-34s %-14s at %.2f s", table.unpack(list[i]))) end
	return
end
S[ARGS[1]]()
local pivots = {}
for name, p in pairs(parts) do table.insert(pivots, string.format('"%s":[%g,%g,%g]', name, p.pivot.X, p.pivot.Y, p.pivot.Z)) end
print(string.format('{"pivots":{%s},"names":["%s"],"marks":[%s],"worst":"%.1f deg %s","frames":[%s]}', table.concat(pivots, ","), table.concat(names, '","'), table.concat(marks, ","), math.deg(worst), state.worstName or "", table.concat(frames, ",")))

-- Plays every attack of the big creatures against somebody straight ahead and prints where the parts that strike are, frame by frame.
-- Studs from the spot on the ground under the creature, forward -Z. python3 reach.py LUAU [look]
local V, DT = Vector3.new, 1 / 60
local EVERY = 1 -- frames between two rows
local function chain(name, from, to, last) local r = {} for k = from, to do table.insert(r, name .. k) end if last then table.insert(r, last) end return r end
local KINDS = {
	Keeper = { motion = "KeeperCrawl", rig = "KeeperRig", height = 3, near = { 5, 6, 7, 8, 9, 10 },
		input = function(root, look, id, frame) return { root = root, look = look, up = true, move = id, frame = frame, near = -look.Z } end,
		lines = { Lash = { chain("ArmLeft", 3, 7) }, Sweep = { chain("ArmRight", 3, 7) }, Embrace = { chain("ArmRight", 3, 7), chain("ArmLeft", 3, 7) } }, closes = { Embrace = 2.6 } }, -- closes: studs between the tips of its two arms from which on they hold whoever stands between them: then the middle between them wounds too
	Stooper = { motion = "StooperMotion", rig = "StooperRig", height = 3, near = { 9 },
		new = function(motion, parts) local s = motion.new(parts) for name in s.free do s.free[name] = 6.4 end return s end, -- it holds nobody
		input = function(root, look, id, frame) return { mode = "fighting", loose = true, look = root:PointToObjectSpace(look), move = id, frame = frame, aim = 0 } end,
		lines = { Sweep = { chain("ArmRight", 3, 7, "TipOver3") }, Reap = { chain("ArmLeft", 3, 7, "BladeEdge6") } } },
	ElderMind = { motion = "ElderMotion", rig = "ElderRig", height = 14, near = { 22, 28, 34 },
		input = function(root, look, id, frame) return { mode = "fighting", look = root:PointToObjectSpace(look), move = id, frame = frame } end,
		lines = { Lance = { chain("LanceUpperLeft", 5, 6, "LanceUpperLeftClaw") },
			Volley = { chain("LanceUpperLeft", 5, 6, "LanceUpperLeftClaw"), chain("LanceLowerRight", 5, 6, "LanceLowerRightClaw"), chain("LanceLowerLeft", 5, 6, "LanceLowerLeftClaw"), chain("LanceUpperRight", 5, 6, "LanceUpperRightClaw") },
			Stamp = { { "ForelegLeftClaw" }, { "ForelegRightClaw" } } } }, -- and the ring it sends out: CreatureData.Ring
}
local function where(parts, pose, root, names)
	local world = {}
	local function at(name)
		local p = parts[name]
		if not world[name] then
			world[name] = (if p.parent then at(p.parent) * CFrame.new(p.pivot - parts[p.parent].pivot) else root * CFrame.new(p.pivot)) * (pose[name] or CFrame.new())
		end
		return world[name]
	end
	local r = {}
	for _, name in names do table.insert(r, at(name).Position) end
	local last = names[#names]
	table.insert(r, at(last) * ((parts[last].centre - parts[last].pivot) * 2)) -- to its end
	return r
end
local function row(points) local r = {} for _, p in points do table.insert(r, string.format("%.1f,%.1f,%.1f", p.X, p.Y, p.Z)) end return table.concat(r, " ") end
for _, kind in { "Keeper", "Stooper", "ElderMind" } do
	local k = KINDS[kind]
	local motion, parts = require({ __mod = k.motion }), require({ __mod = k.rig }).Parts
	local root = CFrame.new(0, k.height, 0)
	if ARGS[1] == "look" then -- the pose it fights in
		local s = if k.new then k.new(motion, parts) else motion.new(parts)
		local pose for _ = 1, 240 do pose = motion.update(s, DT, k.input(root, V(0, 4.5, -k.near[1]), nil, nil)) end
		print(kind)
		local names = {} for name in parts do if not (name:match("^Swell") or name:match("^Eye") or name:match("^Light") or name:match("^Plate") or name:match("^Knead") or name:match("^Fold") or name:match("^Mane") or name:match("Sheath") or name:match("Thorns") or name:match("Lobe") or name:match("Tip") or name:match("Blade") or name:match("Lance") or name:match("Palp") or name:match("^Arm")) then table.insert(names, name) end end table.sort(names)
		for _, name in names do local p = where(parts, pose, root, { name })[1] print(string.format("  %s %.1f %.1f %.1f", name, p.X, p.Y, p.Z)) end
		continue
	end
	for _, id in k.order or (function() local l = {} for id in k.lines do table.insert(l, id) end table.sort(l) return l end)() do
		local m = motion.Moves[id]
		for _, near in k.near do
			local s = if k.new then k.new(motion, parts) else motion.new(parts)
			local look = V(0, 4.5, -near)
			for _ = 1, 180 do motion.update(s, DT, k.input(root, look, nil, nil)) end
			for frame = 1, m.hit[2] do
				local pose = motion.update(s, DT, k.input(root, look, id, frame))
				if frame >= m.hit[1] and (frame - m.hit[1]) % EVERY == 0 then
					local ends = {}
					for n, names in k.lines[id] do
						local points = where(parts, pose, root, names)
						ends[n] = points
						print(table.concat({ "ROW", kind, id, near, frame, n, row(points) }, "|"))
					end
					if k.closes and k.closes[id] then
						local a, b = ends[1], ends[2]
						local tip = a[#a]
						local held = (tip - b[#b]).Magnitude < k.closes[id]
						print(table.concat({ "ROW", kind, id, near, frame, #ends + 1, row(if held then { (a[1] + b[1]) / 2, (tip + b[#b]) / 2 } else { tip, tip }) }, "|"))
					end
				end
			end
		end
		print(table.concat({ "MOVE", kind, id, m.hit[1], m.hit[2], m.next or m.frames, m.frames }, "|"))
	end
end

-- The Cradle: each of its four feelers, in three directions (`near` is the aim in radians); and when and where the balls of its brood land.
if ARGS[1] ~= "look" then
	local motion, rig = require({ __mod = "CradleMotion" }), require({ __mod = "CradleRig" })
	local up = V(0, 20.5, 0)
	local function ready()
		local s = motion.new(rig.Parts, rig.Feelers, rig.Pockets)
		for _ = 1, 480 do motion.update(s, DT, { mode = "fighting", look = V(0, -16, -24) }) end
		return s
	end
	for arm, feeler in { 1, 12, 13, 27 } do
		for _, name in { "Slam", "Sweep" } do
			local m = motion.Moves[name]
			for _, aim in { -0.42, -0.25, -0.08 } do
				local s = ready()
				for frame = 1, m.hit[2] do
					motion.update(s, DT, { mode = "fighting", look = V(0, -16, -24), strikes = { [arm] = { move = name, frame = frame, aim = aim * s.feelers[feeler].side } } })
					if frame >= m.hit[1] then
						local p = s.feelers[feeler].points
						print(table.concat({ "ROW", "Cradle", name .. arm, aim, frame, 1, row({ p[13] + up, p[11] + up, p[9] + up, p[7] + up, p[5] + up, p[3] + up, p[1] + up }) }, "|"))
					end
				end
			end
			print(table.concat({ "MOVE", "Cradle", name .. arm, m.hit[1], m.hit[2], m.next, m.frames }, "|"))
		end
	end
	local s, done = ready(), {}
	for i = 1, 60 * motion.BirthSeconds do
		motion.update(s, DT, { mode = "fighting", look = V(0, -16, -24), birth = i * DT })
		for k, one in rig.Pockets do
			local born = s.born[one.name]
			if born.down and not done[k] then
				done[k] = true
				print(string.format("BORN|%.2f|%.1f|%.1f", i * DT, born.at.X, born.at.Z))
			end
		end
	end
end

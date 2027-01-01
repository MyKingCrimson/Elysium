-- The Drake on the creature base, offline: run.py. Uses what creatures/test.luau sets up (player, go, until_, where, spawnHook).
Random = Random or { new = function() return { NextNumber = function(_, a, b) a, b = a or 0, b or 1 return a + math.random() * (b - a) end } end }
local SNOW = { Color = Color3.new(), IsA = function() return false end }
function I.Raycast(_, from, way)
	if from.Y > 0 and from.Y + way.Y < 0 then return { Position = from + way * (from.Y / -way.Y), Normal = Vector3.yAxis, Instance = SNOW, Material = "Snow" } end
	return nil
end
local function drake(x, z, options) return assert(spawnHook:Invoke("Drake", Vector3.new(x, 3, z), options), "he spawns") end
local function parts(k) return k:FindFirstChild("HumanoidRootPart"), k:FindFirstChild("Humanoid") end

-- He notices, roars, uses every attack, wounds somebody who stands still, changes who leads, flinches from deep wounds, dies and is gone
function PARTS.drake_fight()
	local def = DATA.Kinds.Drake
	clear()
	local _, char, root, hum = player(0, 0)
	hum.MaxHealth, hum.Health = 100, 100
	local k = drake(0, -120)
	local kr, khum = parts(k)
	until_(k, "alert", 5) until_(k, "roar", 6) until_(k, "strike", 20)
	local used, hits, was, modes, leads, breaths = {}, {}, nil, {}, {}, 0
	local worst, jumped = 0, ""
	local last = nil
	local function watch()
		local at, m = k:GetAttribute("At"), mode(k)
		modes[m] = (modes[m] or 0) + 1
		leads[k:GetAttribute("Lead") or "none"] = true
		if at ~= was then
			was = at
			if m == "strike" then local id = k:GetAttribute("Move") used[id] = (used[id] or 0) + 1 end
			if m == "strike" and (k:GetAttribute("BreathStart") or 0) > T then breaths += 1 end
		end
		if hum.Health < 100 then local id = k:GetAttribute("Move") hits[id] = (hits[id] or 0) + 1 hum.Health = 100 end
		-- what the server says and what is drawn stay together
		local drawn = where(k)
		if drawn then
			local gap = ((drawn.Position - kr.Position) * Vector3.new(1, 0, 1)).Magnitude
			if gap > worst then worst, jumped = gap, m end
		end
	end
	for lap = 1, 8 do
		go(25, watch)
		local away = lap * 2.1
		root.CFrame = CFrame.new(kr.Position.X + math.sin(away) * 70, 3, kr.Position.Z + math.cos(away) * 70)
	end
	local text = {}
	for id in def.attacks do table.insert(text, string.format("%s %d times, wounds %d", id, used[id] or 0, hits[id] or 0)) end
	table.sort(text)
	print("against somebody who stands still, 200 s: " .. table.concat(text, "; ") .. string.format("; biggest step on screen %.2f in %s; drawn %.2f studs from where the server has him, in %s", seen[k].worst, seen[k].mode, worst, jumped))
	for id in def.attacks do assert((used[id] or 0) > 0 and (hits[id] or 0) > 0, id) end
	assert(leads.Red and leads.Blue and modes.shift, "both lead") assert(breaths > 1, "breath is told")
	-- he turns no faster than he can, and the snow trembles only while the tail comes
	khum.Health = khum.MaxHealth * 0.5
	for _ = 1, 40 do go(0.5, watch) if modes.flinch then break end end
	assert(modes.flinch, "a deep wound throws him back")
	khum.Health = 0
	assert(mode(k) == "dying") go(DATA.Service.Remains + def.remains + 0.3) assert(SERVICE.count() == 0, "gone")
	for _, m in workspace.kids do assert(m.Name ~= "Clod", "no snow is left over") end
end

-- What his client half costs, and the poses it plays: written out for tools/drake/check.py
function PARTS.drake_look()
	local BOOK, RIG = require({ __mod = "DrakeClips" }), require({ __mod = "DrakeRig" })
	local bones = 0
	for _ in RIG.Parts do bones += 1 end
	local out = {}
	for id, frames in BOOK.Frames do
		for _, u in { 0, 0.31, 0.5, 0.77, 1 } do
			local pose, f = {}, math.floor(frames * u)
			BOOK.Book:sample(id, f, pose)
			for name, cf in pose do local x, y, z = cf:VectorToWorldSpace(Vector3.new(1, 0, 0)), cf:VectorToWorldSpace(Vector3.new(0, 1, 0)), cf:VectorToWorldSpace(Vector3.new(0, 0, 1)) table.insert(out, string.format("P %s %d %s %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f", id, f, name, cf.Position.X, cf.Position.Y, cf.Position.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)) end
		end
	end
	print(table.concat(out, "\n"))
	local c = CLOCK()
	local pose = {}
	for i = 1, 600 do BOOK.Book:sample("Sweep", i % 230, pose) end
	print(string.format("%d bones; one picture of a clip %.3f ms", bones, (CLOCK() - c) / 600 * 1000))
	clear() player(0, 0) local k = drake(0, -60) go(4)
	c = CLOCK()
	for _ = 1, 600 do services.RunService.PreAnimation:Fire(1 / 60) end
	print(string.format("his whole client half %.3f ms a picture (standing, stand-ins for the engine)", (CLOCK() - c) / 600 * 1000))
end

-- From how far a sword reaches him, by the side it comes from; and which side his tail leaves free
function PARTS.drake_sides()
	local text, sides = {}, 0
	for side = 0, 330, 30 do
		clear() local _, char, root = player(0, 0) local k = drake(0, -100, { calm = true })
		local kr, khum = parts(k)
		local a, near = math.rad(side), nil
		for d = 60, 4, -2 do
			khum.Health = khum.MaxHealth
			root.CFrame = CFrame.lookAt(Vector3.new(math.sin(a) * d, 3, -math.cos(a) * d), Vector3.new(0, 3, 0))
			combat("attack", char, "Light")
			for _ = 1, 50 do kr.CFrame = CFrame.new(0, kr.Position.Y, 0) khum.way = nil run(1 / 60) end
			if khum.Health < khum.MaxHealth then near = d break end
		end
		table.insert(text, string.format("%d:%s", side, near or "-"))
		if near then sides += 1 end
	end
	print("studs from his middle at which a sword reaches him, by the side it is struck from: " .. table.concat(text, " "))
	assert(sides >= 10, "out of reach")
end

-- Where each attack hurts, seen from above: he stands at 0 and looks up the page; one letter = 12 studs
function PARTS.drake_map()
	local STRIKES, BOOK, CLIPS, REACH = require({ __mod = "CreatureStrikes" }).of("Drake"), require({ __mod = "DrakeClips" }), require({ __mod = "CreatureClips" }), require({ __mod = "DrakeReach" })
	local lift = CFrame.new(0, 11, 0)
	for _, id in { "Charge", "Sweep", "SweepLeft", "Bite", "Fire", "Cold" } do
		local rows = {}
		for z = -168, 108, 12 do
			local row = {}
			for x = -108, 108, 12 do
				local at, hit = Vector3.new(x, 0, z), REACH[id].hit
				local cell = if x == 0 and z == 0 then "o" else "."
				for f = hit[1], hit[2] do
					local ahead, left, yaw = 0, 0, 0
					if BOOK.Paths[id] then ahead, left, yaw = CLIPS.path(BOOK.Paths[id], f) end
					local root = CFrame.new(-left, 0, -ahead) * CFrame.Angles(0, yaw, 0) * lift
					if STRIKES.touch(id, f, f + 1, root, at + Vector3.new(0, 1, 0), at + Vector3.new(0, 4.4, 0), 1.35, 1, { GetAttribute = function() return 60 end }) then
						cell = string.char(97 + math.min(25, math.floor((f - hit[1]) / math.max(1, hit[2] - hit[1]) * 25)))
						break
					end
				end
				table.insert(row, cell)
			end
			table.insert(rows, table.concat(row, " "))
		end
		print(id .. " (a: at once, z: at its end)\n" .. table.concat(rows, "\n"))
	end
end

-- Whom the bite wounds, by how far from the middle of him they stand and to which side: from the way DrakeMind fits it to them
function PARTS.drake_bite()
	local STRIKES, BOOK, CLIPS = require({ __mod = "CreatureStrikes" }).of("Drake"), require({ __mod = "DrakeClips" }), require({ __mod = "CreatureClips" })
	local REACH, MIND, D = require({ __mod = "DrakeReach" }), require({ __mod = "DrakeMind" }), require({ __mod = "DrakeData" })
	local attack, side, hit = D.Kind.attacks.Bite, D.Kind.own.Sides.Bite, REACH.Bite.hit
	local met, all = 0, 0
	for dist = 0, attack.reach[2], 4 do
		local row = {}
		for off = side[1], side[2] + 0.01, 0.2 do
			local fit = MIND.fitted("Bite", dist, off)
			local at, found = Vector3.new(-math.sin(off) * dist, 0, -math.cos(off) * dist), false
			for f = hit[1], hit[2] do
				local root = CLIPS.place(BOOK.Paths.Bite, f, fit) * CFrame.new(0, 11, 0)
				found = found or STRIKES.touch("Bite", f, f + 1, root, at + Vector3.new(0, 1, 0), at + Vector3.new(0, 4.4, 0), 1.35, 1, { GetAttribute = function() return dist end }) ~= nil
			end
			table.insert(row, if found then "x" else ".")
			all += 1
			if found then met += 1 end
		end
		print(string.format("%2d studs  %s", dist, table.concat(row, " ")))
	end
	print(string.format("the bite meets %d of %d places", met, all))
	assert(met >= 0.9 * all, "the bite misses who stands still")
end

-- The snow shivers where the tail comes down, and nowhere else: whoever stands on a marked spot is touched, just then
function PARTS.drake_marks()
	local STRIKES, BOOK, CLIPS = require({ __mod = "CreatureStrikes" }).of("Drake"), require({ __mod = "DrakeClips" }), require({ __mod = "CreatureClips" })
	local wrong, all = 0, 0
	for id, arc in BOOK.Arcs do
		for i, row in arc.points do
			local f = (arc.from + (arc.to - arc.from) * (i - 1) / (#arc.points - 1)) * 60
			for n = 1, 8, 2 do
				local at, met = Vector3.new(row[n], 0, row[n + 1]), false
				for g = math.floor(f) - 2, math.floor(f) + 3 do
					local root = CLIPS.place(BOOK.Paths[id], g) * CFrame.new(0, 11, 0)
					met = met or STRIKES.touch(id, g, g, root, at + Vector3.new(0, 1, 0), at + Vector3.new(0, 4.4, 0), 1.35, 1, { GetAttribute = function() return 60 end }) ~= nil
				end
				all += 1
				if not met then wrong += 1 end
			end
		end
	end
	print(string.format("%d of %d marked spots are touched", all - wrong, all))
	assert(wrong <= 0.08 * all, "the snow shivers where nothing comes down")
end

-- Between his moves: nothing jumps, no joint goes past its limit, his feet stay where they stand, and no stretch of it comes again
function PARTS.drake_alive()
	local LIFE, BOOK, RIG = require({ __mod = "DrakeLiving" }), require({ __mod = "DrakeClips" }), require({ __mod = "DrakeRig" })
	local function frames(pose)
		local out = {}
		local function of(name)
			if out[name] then return out[name] end
			local part = RIG.Parts[name]
			local own, parent = pose[name] or CFrame.identity, part.parent
			out[name] = if parent then of(parent) * (own + (part.pivot - RIG.Parts[parent].pivot)) else own + part.pivot
			return out[name]
		end
		for name in RIG.Parts do of(name) end
		return out
	end
	local function angle(a, b) local _, t = a.Rotation:ToObjectSpace(b.Rotation):ToAxisAngle() return math.abs(t) end
	local WATCH = { "Hips", "Chest", "Neck1", "Neck4", "Head", "FL1", "FL2", "FL3", "HR1", "HR2", "HR3", "Tail0", "WL0", "Jaw" }
	local poses = {}
	for _, case in { { "watches somebody", function(t) return 0.5 * math.sin(t * 0.21), -0.05 end }, { "alone", function() return nil, nil end }, { "is circled, and turns", function(t) return 0.9, 0, 0.5 * math.sin(t * 0.4) end } } do
		local life = LIFE.new(7)
		local hard = ""
		local worst, who, slip, most, lows, highs, yaws, was, wasRate, jerk = 0, "", 0, 0, 99, 0, {}, nil, {}, 0
		local stand = {}
		BOOK.Book:sample("Stand", 0, stand)
		local own = table.clone(stand)
		LIFE.draw(LIFE.new(7), own, 1)
		local base = frames(own) -- where he puts his paws
		for f = 1, 180 * 60 do
			local t = f / 60
			local yaw, pitch, turn = case[2](t)
			LIFE.step(life, 1 / 60, { yaw = yaw, pitch = pitch, lead = "Blue", speed = 0, turn = turn or 0, walk = 0, effort = if t % 40 < 2 then 1 else 0 })
			local pose = table.clone(stand)
			LIFE.draw(life, pose, 1)
			local now = frames(pose)
			if was then
				for _, name in WATCH do
					local a = angle(was[name], now[name]) * 60
					if a > worst then worst, who = a, string.format("%s, %.1f s, %s, paw %d", name, t, life.mood.name, life.paw) end
				end
				local v = (now.Head.Position - was.Head.Position) * 60
				if wasRate.Head then
					local pull = (v - wasRate.Head).Magnitude * 60
					if pull > jerk then jerk, hard = pull, string.format("%.1f s, %s", t, life.mood.name) end
				end
				wasRate.Head = v
			end
			for i, name in { "FL3", "FR3", "HL3", "HR3" } do
				local off = now[name].Position - base[name].Position - life.feet[i]
				slip = math.max(slip, Vector3.new(off.X, 0, off.Z).Magnitude, math.abs(off.Y) - 0.3) -- a paw sinks in a little
				assert(angle(now[name], base[name]) < 0.02, "a paw turns")
			end
			for i, name in { "Head", "Neck6", "Neck5", "Neck4", "Neck3", "Neck2", "Neck1" } do most = math.max(most, math.abs(life.at[i][1]), math.abs(life.at[i][2])) end
			lows, highs = math.min(lows, now.Head.Position.Y), math.max(highs, now.Head.Position.Y)
			if f % 6 == 0 then table.insert(yaws, { now.Head.Position.X, now.Head.Position.Y }) end
			was = now
			if f % 120 == 0 and #poses < 40 then table.insert(poses, pose) end
		end
		-- the likeness of ten seconds of it to any other ten seconds
		local like = 0
		for a = 1, #yaws - 200, 50 do
			for b = a + 100, #yaws - 100, 10 do
				local d = 0
				for k = 0, 99, 5 do d += (yaws[a + k][1] - yaws[b + k][1]) ^ 2 + (yaws[a + k][2] - yaws[b + k][2]) ^ 2 end
				like = math.max(like, 1 / (1 + math.sqrt(d / 20)))
			end
		end
		print(string.format("%s, 180 s: fastest joint %.1f radians a second (%s), head pulled at most %.0f studs/s2 (%s), widest joint %.2f, head between %.1f and %.1f studs high, feet slip %.2f studs, nearest two stretches differ by %.1f studs",
			case[1], worst, who, jerk, hard, most, lows, highs, slip, 1 / like - 1))
		assert(worst < 4 and jerk < 360 and most < 0.6 and slip < 0.12 and 1 / like - 1 > 0.4)
	end
	local life, pose = LIFE.new(3), {}
	BOOK.Book:sample("Stand", 0, pose)
	local c = CLOCK()
	for _ = 1, 2000 do LIFE.step(life, 1 / 60, { yaw = 0.3, pitch = 0, speed = 0, turn = 0, walk = 0, effort = 0 }) local p = table.clone(pose) LIFE.draw(life, p, 1) end
	print(string.format("his life costs %.3f ms a picture", (CLOCK() - c) / 2000 * 1000))
end

-- Moments of his life for pictures (tools/drake/stills.py): every bone's place and turn, seen from the spot under him
function PARTS.drake_moments()
	local LIFE, BOOK, RIG = require({ __mod = "DrakeLiving" }), require({ __mod = "DrakeClips" }), require({ __mod = "DrakeRig" })
	local function out(label, pose)
		local all = {}
		local function of(name)
			if all[name] then return all[name] end
			local part = RIG.Parts[name]
			local own, parent = pose[name] or CFrame.identity, part.parent
			all[name] = if parent then of(parent) * (own + (part.pivot - RIG.Parts[parent].pivot)) else own + part.pivot
			return all[name]
		end
		for name in RIG.Parts do
			local cf = of(name)
			local x, y, z = cf:VectorToWorldSpace(Vector3.xAxis), cf:VectorToWorldSpace(Vector3.yAxis), cf:VectorToWorldSpace(Vector3.zAxis)
			print(string.format("M %s %s %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f", label, name, cf.Position.X, cf.Position.Y, cf.Position.Z, x.X, x.Y, x.Z, y.X, y.Y, y.Z, z.X, z.Y, z.Z))
		end
	end
	local life, seen = LIFE.new(7), {}
	local function picture(f)
		local pose = {}
		BOOK.Book:sample("Stand", 0, pose)
		BOOK.Book:sample("Tails", f * 0.9 % BOOK.Frames.Tails, pose)
		LIFE.draw(life, pose, 1)
		return pose
	end
	local prey = { 0.3, -0.12 }
	for f = 1, 400 * 60 do
		LIFE.step(life, 1 / 60, { yaw = prey[1], pitch = prey[2], lead = "Blue", speed = 0, turn = 0, walk = 0, effort = 0 })
		local mood = string.gsub(life.mood.name, " ", "_")
		if not seen[mood] and life.paw == 0 and life.moodUntil - life.t < 0.1 and math.abs(life.rise) + math.abs(life.past) > (if mood == "stare" then -1 elseif mood == "tower" then 0.95 else 0.25) then seen[mood] = true out(mood, picture(f)) end
		if not seen.paw and life.paw == 1 and life.feels and math.abs((life.t - life.pawAt) / life.pawLong - 0.42) < 0.02 then seen.paw = true out("paw", picture(f)) end
	end
	-- nobody there
	life = LIFE.new(7)
	for f = 1, 120 * 60 do
		LIFE.step(life, 1 / 60, { lead = "Blue", speed = 0, turn = 0, walk = 0, effort = 0 })
		if not seen.rest and life.mood.name == "rest" and life.paw == 0 and life.t > 20 and life.moodUntil - life.t < 0.4 then seen.rest = true out("rest", picture(f)) end
	end
	-- somebody runs from his right to his left: eyes and head first, the neck after them
	life = LIFE.new(5)
	for f = 1, 300 do LIFE.step(life, 1 / 60, { yaw = -0.9, pitch = -0.1, lead = "Blue", speed = 0, turn = 0, walk = 0, effort = 0 }) end
	life.past, life.moodUntil = 0, life.t + 9
	for f = 0, 90 do
		if f == 0 or f == 12 or f == 26 or f == 80 then out("turn" .. f, picture(f)) end
		LIFE.step(life, 1 / 60, { yaw = 0.8, pitch = -0.1, lead = "Blue", speed = 0, turn = 0, walk = 0, effort = 0 })
	end
end

-- He stands, sets off all at once as the server sends him, walks, stops, walks back a little round: what of it his body feels. GOING: pictures (1/60 s) written for stills as "M go<picture> bone ...".
function PARTS.drake_going()
	local GOING = {}
	local POSES, RIG = require({ __mod = "DrakePoses" }), require({ __mod = "DrakeRig" })
	local function frames(pose)
		local out = {}
		local function of(name)
			if out[name] then return out[name] end
			local part = RIG.Parts[name]
			local own, parent = pose[name] or CFrame.identity, part.parent
			out[name] = if parent then of(parent) * (own + (part.pivot - RIG.Parts[parent].pivot)) else own + part.pivot
			return out[name]
		end
		for name in RIG.Parts do of(name) end
		return out
	end
	local root = { CFrame = CFrame.identity }
	local body = { own = {}, hum = { Health = 9 }, lift = 0, root = root, model = { GetAttribute = function(_, k) return if k == "Mode" then "walk" elseif k == "Lead" then "Green" else nil end }, prey = { FindFirstChild = function() return { Position = Vector3.new(6, 4, -140) } end } }
	body.state = POSES.new(5)
	local slip, was, worst, who, rows = 0, nil, 0, "", {}
	local slid, all, where = 0, 0, ""
	local trodden = {} -- where his paws came down: P go<picture> x z paw age
	for f = 1, 16 * 60 do
		local t = f / 60
		local speed = if t < 3 or t > 9 and t < 12 then 0 else 11
		local turn = if t > 13 then 0.5 else 0
		root.CFrame *= CFrame.new(0, 0, -speed / 60) * CFrame.Angles(0, turn / 60, 0)
		if t > 9 and t < 9.02 then body.prey = nil end
		local pose = POSES.update(body, 1 / 60, t)
		local now = frames(pose)
		for _, one in body.own.trod or {} do table.insert(trodden, { f, one[1], one[2] }) end
		if body.own.trod then table.clear(body.own.trod) end
		if GOING[f] then
			for _, one in trodden do local p = root.CFrame:PointToObjectSpace(one[2]) print(string.format("P go%d %.2f %.2f %d %d", f, p.X, p.Z, one[3], f - one[1])) end
			for name, cf in now do
				local x, y, z = cf:VectorToWorldSpace(Vector3.xAxis), cf:VectorToWorldSpace(Vector3.yAxis), cf:VectorToWorldSpace(Vector3.zAxis)
				print(string.format("M go%d %s %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f", f, name, cf.Position.X, cf.Position.Y, cf.Position.Z, x.X, x.Y, x.Z, y.X, y.Y, y.Z, z.X, z.Y, z.Z))
			end
		end
		local low = {}
		for i, name in { "FL4", "FR4", "HL4", "HR4" } do -- a paw on the ground holds it
			local p = root.CFrame * now[name].Position
			low[i] = now[name].Position.Y
			if was and low[i] < 1.1 and was.low[i] < 1.1 and t > 1 then
				local d = p - was.paws[i]
				local far = Vector3.new(d.X, 0, d.Z).Magnitude * 60
				all += 1
				if far > 1 then slid += 1 end
				if far > slip then slip, where = far, string.format("%s at %.2f s", name, t) end
			end
		end
		if was then
			for _, name in { "Hips", "Chest", "Neck1", "Neck4", "Head", "FL1", "FL2", "HR1", "HR2", "Tail0", "WL0", "WL2" } do
				local _, a = was.now[name].Rotation:ToObjectSpace(now[name].Rotation):ToAxisAngle()
				if math.abs(a) * 60 > worst then worst, who = math.abs(a) * 60, string.format("%s at %.2f s", name, t) end
			end
		end
		local paws = {}
		for i, name in { "FL4", "FR4", "HL4", "HR4" } do paws[i] = root.CFrame * now[name].Position end
		was = { now = now, low = low, paws = paws }
		local _, _, roll = now.Chest:ToEulerAnglesYXZ()
		local pitch = math.asin(now.Chest:VectorToWorldSpace(Vector3.new(0, 0, -1)).Y)
		local wing = now.Chest:ToObjectSpace(now.WL2).Position
		table.insert(rows, { t, now.Hips.Position.Y, now.Hips.Position.Z, now.Chest.Position.Y, pitch, roll, now.Head.Position.Y, now.Head.Position.Z, wing.Y, now.Tail0.Position.Y, low[1], low[2], low[3], low[4] })
	end
	for _, part in { { "standing", 1, 3 }, { "sets off", 3, 4.2 }, { "walks", 5, 9 }, { "stops", 9, 10.5 }, { "walks round", 13.5, 16 } } do
		local lo, hi = {}, {}
		for _, r in rows do if r[1] > part[2] and r[1] <= part[3] then for k, v in r do lo[k], hi[k] = math.min(lo[k] or v, v), math.max(hi[k] or v, v) end end end
		print(string.format("%-12s hips %.2f up, %.2f along; chest %.2f up, pitch %.3f, roll %.3f; head %.2f up, %.2f along; wing on his back %.2f", part[1], hi[2] - lo[2], hi[3] - lo[3], hi[4] - lo[4], hi[5] - lo[5], hi[6] - lo[6], hi[7] - lo[7], hi[8] - lo[8], hi[9] - lo[9]))
	end
	if GOING.rows then for i, r in rows do if i % 6 == 0 then local s = "R" for _, v in r do s ..= string.format(" %.3f", v) end print(s) end end end
	print(string.format("fastest joint %.2f radians a second (%s), a paw on the ground slides in %.1f%% of the pictures, at most %.1f studs a second (%s)", worst, who, slid / all * 100, slip, where))
	assert(worst < 16.5 and slid / all < 0.1, "nothing jerks, nothing slides") -- the walk itself swings a front leg through at 13.9
end

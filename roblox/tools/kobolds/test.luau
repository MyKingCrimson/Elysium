-- The six kobolds on the creature base, offline: run.py. Uses what creatures/test.luau sets up (player, go, until_, where, spawnHook).
local KOB = require({ __mod = "KoboldData" })

-- Each notices, comes, strikes somebody who stands still, misses somebody who steps back in time, is struck, dies and is gone
function PARTS.kobold_fight()
	for _, kind in KOB.Order do
		clear()
		local def = DATA.Kinds[kind]
		local pl, char, root, hum = player(0, 0)
		local k = assert(spawnHook:Invoke(kind, Vector3.new(0, 3, -def.notice * 0.8)), kind .. " spawns")
		local kr, khum = k:FindFirstChild("HumanoidRootPart"), k:FindFirstChild("Humanoid")
		until_(k, "alert", 3) until_(k, "hunt", def.own.Alert + 1) until_(k, "strike", 12)
		local tries, hits, was = 0, 0, k:GetAttribute("At")
		go(60, function()
			local at = k:GetAttribute("At")
			if mode(k) == "strike" and at ~= was then was = at tries += 1 end
			if hum.Health < 100 then hits += 1 hum.Health = 100 end
		end)
		print(string.format("%s: somebody who stands still, 60 s: strikes %d, wounds %d; ends %.1f studs away; biggest step on screen %.2f in %s", kind, tries, hits, (kr.Position - root.Position).Magnitude, seen[k].worst, seen[k].mode))
		assert(tries >= 8 and hits >= tries * 0.9, "it wounds who stands still")
		-- the warning is long enough: whoever steps back seven studs in the second before the stroke is not touched
		local dodged, fair = 0, 0
		for _ = 1, 4 do
			until_(k, "strike", 12)
			go(0.45) hum.Health = 100
			local away = (root.Position - kr.Position) * Vector3.new(1, 0, 1)
			for _ = 1, 27 do root.CFrame += away.Unit * 16 / 60 go(1 / 60) end
			go(1.2) fair += 1 if hum.Health == 100 then dodged += 1 end hum.Health = 100
		end
		assert(dodged >= 3, "nobody can step out of it: " .. dodged)
		-- struck: its own clip plays, and is played on after the stun
		until_(k, "fight", 12)
		k:SetAttribute("CombatState", "stunned") go(0.5) assert(mode(k) == "stunned") k:SetAttribute("CombatState", "idle") go(0.4)
		khum.Health = 0
		assert(mode(k) == "dying") go(DATA.Service.Remains + def.remains + 0.3) assert(SERVICE.count() == 0, "gone")
	end
end

-- Twelve at once: what a picture costs, and that nothing is left over
function PARTS.kobold_crowd()
	clear()
	local _, _, root, hum = player(0, 0)
	hum.MaxHealth, hum.Health = 1e6, 1e6
	local many = {}
	for i = 1, 12 do table.insert(many, assert(spawnHook:Invoke(KOB.Order[(i - 1) % 6 + 1], Vector3.new(math.sin(i) * 20, 3, math.cos(i) * 20)))) end
	go(6)
	local c = CLOCK()
	for _ = 1, 600 do services.RunService.PreAnimation:Fire(1 / 60) end
	print(string.format("twelve kobolds close by: %.3f ms of client work a picture on this machine", (CLOCK() - c) / 600 * 1000))
	for _, q in { 0, 3 } do level = q go(0.5) end
	SERVICE.clear() go(0.2) assert(SERVICE.count() == 0)
	for _, d in root:GetChildren() do assert(d.Name ~= "KoboldLamp") end
end

-- The poses the game plays, for check.py
function PARTS.kobold_look()
	local out = {}
	for _, kind in KOB.Order do
		local who = KOB.Who[kind]
		local clips = require({ __mod = "KoboldClips" }).of(who)
		for id, frames in clips.frames do
			for _, u in { 0, 0.13, 0.31, 0.5, 0.77, 1 } do
				local pose, f = {}, math.floor(frames * u)
				clips.book:sample(id, f, pose)
				for name, cf in pose do local x, y, z = cf:VectorToWorldSpace(Vector3.new(1, 0, 0)), cf:VectorToWorldSpace(Vector3.new(0, 1, 0)), cf:VectorToWorldSpace(Vector3.new(0, 0, 1)) table.insert(out, string.format("P %s %s %d %s %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f", who, id, f, name, cf.Position.X, cf.Position.Y, cf.Position.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)) end
			end
		end
	end
	print(table.concat(out, "\n"))
end

-- How each of them moves over its clips: it stands watched, runs off, turns, stops. Its feet stay where the clip has them, the head turns before the chest, the tail after the turn, nothing jerks. MOMENTS: prints "K picture bone ..." for stills.
function PARTS.kobold_alive()
	local MOMENTS, MOMENT = "", {} -- for stills write names and some pictures here: "Claw Tail", { [124] = true }; the moments are then called Claw124, Tail124
	local LIFE, RIGS_, CLIPS_ = require({ __mod = "KoboldLiving" }), require({ __mod = "KoboldRig" }), require({ __mod = "KoboldClips" })
	for _, who in { "Claw", "Horn", "Scale", "Tail", "Elder", "Young" } do
		local bones, clips = RIGS_[who], CLIPS_.of(who)
		local function frames(pose)
			local out = {}
			local function of_(name)
				if not out[name] then
					local part = bones[name]
					local own = pose[name] or CFrame.identity
					out[name] = if part.parent then of_(part.parent) * (own + (part.pivot - bones[part.parent].pivot)) else own + part.pivot
				end
				return out[name]
			end
			for name in bones do of_(name) end
			return out
		end
		local life = LIFE.new(bones, 11, require({ __mod = "KoboldData" }).Heavy[who])
		local place, stood, count, arms = CFrame.identity, {}, { 0, 0 }, { 1e9, -1e9 }
		local slip, fast, which, pull, was, rate, still, n, half = 0, 0, "", 0, nil, nil, {}, 0, {}
		for f = 1, 24 * 60 do
			local t = f / 60
			-- stands till 8 s; a man walks round it from 2 s; runs 8 to 11, turning from 9.5 to 10.3; stands again; turns on the spot from 17 to 19, 2.4 radians a second
			local pace = if t < 8 then 0 elseif t < 11 then math.min(1, (t - 8) * 4) * clips.run else math.max(0, 1 - (t - 11) * 4) * clips.run
			local turning = if t > 9.5 and t < 10.3 then 3 elseif t > 17 and t < 19 then 2.4 else 0
			local yaw = if t < 2 then -0.7 elseif t < 8 then (if t < 4 then 0.8 else 0.8 - (t - 4) * 0.3) else nil
			local pose = {}
			clips.book:sample(if pace > 1 then "Run" else "Idle", f % clips.frames[if pace > 1 then "Run" else "Idle"], pose)
			local plain = frames(pose)
			LIFE.step(life, 1 / 60, { yaw = yaw, nod = 0, pace = pace, turn = turning, still = pace < 1, free = true })
			LIFE.draw(life, pose)
			local now = frames(pose)
			if string.find(MOMENTS, who) and MOMENT[f] then
				local round = CFrame.Angles(0, math.clamp(t - 17, 0, 2) * 2.4, 0) -- its turn on the spot is seen from a camera that stays
				for name, own in now do
					local cf = round * own
					local x, y, z = cf:VectorToWorldSpace(Vector3.new(1, 0, 0)), cf:VectorToWorldSpace(Vector3.new(0, 1, 0)), cf:VectorToWorldSpace(Vector3.new(0, 0, 1))
					print(string.format("K " .. who .. "%d %s %.4f %.4f %.4f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f", f, name, cf.Position.X, cf.Position.Y, cf.Position.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z))
				end
			end
			place = place * CFrame.new(0, 0, -pace / 60) * CFrame.Angles(0, turning / 60, 0)
			for i, leg in { "L", "R" } do -- standing, a foot that is not in the middle of a step keeps its spot in the world
				local at = place * now["Foot" .. leg].Position - place.Rotation * (plain["Foot" .. leg].Position - bones["Foot" .. leg].pivot) -- without the clip's own sway
				if pace < 1 and (t < 8 or t > 12) and life.feet[i].u >= 1 then
					stood[leg] = stood[leg] or at
					slip = math.max(slip, (at - stood[leg]).Magnitude)
				else
					if stood[leg] and t > 17 and t < 19.5 then count[i] += 1 end
					stood[leg] = nil
				end
			end
			local arm = now.HandR.Position.Z - plain.HandR.Position.Z
			arms[1], arms[2] = math.min(arms[1], arm), math.max(arms[2], arm)
			if t > 2 then for i, name in { "Head", "Chest" } do local look = life.look[if i == 1 then 1 else 4].yaw if look > 0.05 and not half[name] then half[name] = t - 2 end end end
			if was and pace < 1 and t < 8 then
				n += 1
				for name, cf in now do
					local _, a = was[name].Rotation:ToObjectSpace(cf.Rotation):ToAxisAngle()
					a = math.abs(a) * 60
					if a < 0.01 and (cf.Position - was[name].Position).Magnitude * 60 < 0.01 then still[name] = (still[name] or 0) + 1 end
					if a > fast and not string.find(name, "Lid") then fast, which = a, name end
				end
			end
			was = now
		end
		local most, lazy = 0, ""
		for name, c in still do if not string.find(name, "Foot") and not string.find(name, "Toe") and c / n > most then most, lazy = c / n, name end end
		print(string.format("%s: a standing foot slides at most %.3f studs; %d and %d steps in a turn of 4.8 radians; right hand %.2f studs ahead to %.2f behind the clip; head turns after %.2f s, chest after %.2f s; fastest %s %.0f radians a second; stillest %s %.0f%%", who, slip, count[1], count[2], -arms[1], arms[2], half.Head, half.Chest, which, fast, lazy, most * 100))
		assert(slip < 0.12 and half.Head < half.Chest and most < 0.5)
	end
end

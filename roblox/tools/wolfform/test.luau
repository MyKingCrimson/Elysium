-- The wolf form on the creature base, offline: run.py. Uses what creatures/test.luau sets up (player, go, until_, where, spawnHook).
local WOLF = require({ __mod = "WolfData" })

-- Each howls, comes on all fours, uses both blows, wounds somebody who stands still, misses who steps away in time, is struck, dies and is gone
function PARTS.wolf_fight()
	for _, kind in WOLF.Order do
		clear()
		local def = DATA.Kinds[kind]
		assert(table.find(DATA.Order, kind), "the F2 menu lists CreatureData.Order")
		local _, _, root, hum = player(0, 0)
		local k = assert(spawnHook:Invoke(kind, Vector3.new(0, 3, -def.notice * 0.8)), kind .. " spawns")
		local kr, khum = k:FindFirstChild("HumanoidRootPart"), k:FindFirstChild("Humanoid")
		until_(k, "alert", 3) until_(k, "hunt", def.own.Alert + 1) until_(k, "strike", 12)
		local tries, hits, was = { Rake = 0, Bite = 0 }, { Rake = 0, Bite = 0 }, k:GetAttribute("At")
		tries[k:GetAttribute("Move")] += 1
		go(60, function()
			local at, move = k:GetAttribute("At"), k:GetAttribute("Move")
			if mode(k) == "strike" and at ~= was then was = at tries[move] += 1 end
			if hum.Health < 100 then hits[move] += 1 hum.Health = 100 end
		end)
		print(string.format("%s: somebody who stands still, 60 s: rakes %d, wounds %d; bites %d, wounds %d; ends %.1f studs away; biggest step on screen %.2f in %s", kind, tries.Rake, hits.Rake, tries.Bite, hits.Bite, (kr.Position - root.Position).Magnitude, seen[k].worst, seen[k].mode))
		assert(tries.Rake >= 4 and tries.Bite >= 4, "it uses both")
		for id, n in tries do assert(hits[id] >= n * 0.85, id .. " wounds who stands still") end
		local dodged = { Rake = 0, Bite = 0 }
		local fair = { Rake = 0, Bite = 0 }
		for _ = 1, 8 do
			until_(k, "strike", 14)
			local id = k:GetAttribute("Move")
			go(0.5) hum.Health = 100
			local away = (root.Position - kr.Position) * Vector3.new(1, 0, 1)
			for _ = 1, 30 do root.CFrame += away.Unit * 16 / 60 go(1 / 60) end
			go(1.6) fair[id] += 1 if hum.Health == 100 then dodged[id] += 1 end hum.Health = 100
		end
		print(string.format("   stepping back at walking pace half a second into the warning: rakes missed %d of %d, bites %d of %d", dodged.Rake, fair.Rake, dodged.Bite, fair.Bite))
		assert(dodged.Rake + dodged.Bite >= 7, "nobody can step out of it")
		until_(k, "fight", 14)
		k:SetAttribute("CombatState", "stunned") go(0.5) assert(mode(k) == "stunned") k:SetAttribute("CombatState", "idle") go(0.4)
		khum.Health = 0
		assert(mode(k) == "dying") go(DATA.Service.Remains + def.remains + 0.3) assert(SERVICE.count() == 0, "gone")
	end
end

-- Eight at once: what a picture costs, and that nothing is left over
function PARTS.wolf_crowd()
	clear()
	local _, _, _, hum = player(0, 0)
	hum.MaxHealth, hum.Health = 1e6, 1e6
	for i = 1, 8 do assert(spawnHook:Invoke(WOLF.Order[(i - 1) % 2 + 1], Vector3.new(math.sin(i) * 24, 3, math.cos(i) * 24))) end
	go(8)
	local c = CLOCK()
	for _ = 1, 600 do services.RunService.PreAnimation:Fire(1 / 60) end
	print(string.format("eight wolf forms close by: %.3f ms of client work a picture on this machine", (CLOCK() - c) / 600 * 1000))
	for _, q in { 0, 3 } do level = q go(0.5) end
	SERVICE.clear() go(0.2) assert(SERVICE.count() == 0)
end

-- The poses the game plays, for look.py
function PARTS.wolf_look()
	local out = {}
	for _, who in { "His", "Hers" } do
		local clips = require({ __mod = "WolfClips" }).of(who)
		for id, frames in clips.frames do
			for _, u in { 0, 0.13, 0.31, 0.37, 0.41, 0.5, 0.77, 1 } do
				local pose, f = {}, math.floor(frames * u)
				clips.book:sample(id, f, pose)
				for name, cf in pose do local x, y, z = cf:VectorToWorldSpace(Vector3.new(1, 0, 0)), cf:VectorToWorldSpace(Vector3.new(0, 1, 0)), cf:VectorToWorldSpace(Vector3.new(0, 0, 1)) table.insert(out, string.format("P %s %s %d %s %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f", who, id, f, name, cf.Position.X, cf.Position.Y, cf.Position.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)) end
			end
		end
	end
	print(table.concat(out, "\n"))
end

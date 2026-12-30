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

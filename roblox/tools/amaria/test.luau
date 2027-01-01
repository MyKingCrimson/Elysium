-- Amaria's corrupted people on the creature base, offline: run.py. Uses what creatures/test.luau sets up (player, go, until_, spawnHook).
local AMA = require({ __mod = "AmariaData" })
local ARIG, ACLIPS, AREACH = require({ __mod = "AmariaRig" }), require({ __mod = "AmariaClips" }), require({ __mod = "AmariaReach" })
local PARTSOF = { Known1 = {}, Known2 = {}, Known3 = { "B" }, Known4 = { "B", "C", "Child" }, Seen1 = { "Skin", "Hair" }, Back4 = { "Coat", "Lost" }, Held1 = {}, Held2 = {}, Held3 = { "Edge" }, Held4 = { "Edge", "Two" } }
for _, s in { 2, 3, 4 } do PARTSOF["Seen" .. s] = { "Strands", "Skin", "Hair" } end
for _, s in { 1, 2, 3 } do PARTSOF["Back" .. s] = { "Coat" } end
local REST = require({ __mod = "AmariaRestMotion" })
for stage in REST.Stages do
	ARIG["Rest" .. stage] = REST.rig(stage)
	PARTSOF["Rest" .. stage] = if stage == 1 then { "Strip", "Awake" } elseif stage == 2 then { "Strip", "Sits", "Person" } else { "Strip", "Sleep", "Person" }
end
local worn = {}
OverlapParams = { new = function() return {} end }
function I.GetPartBoundsInBox() return FLAMES or {} end

function AMARIA_BODY(rig, id)
	local kind, person = string.match(id, "^(%w+)_(%w+)$")
	assert(kind, "a person: " .. id)
	worn[id] = true
	local who = AMA.Who[kind]
	local root, b = rig:FindFirstChild("HumanoidRootPart"), new("Model", id)
	b:SetAttribute("MidFrom", 50)
	local function piece(shape, detail)
		local rest = CFrame.new(0, 3, 0)
		local mesh = new("MeshPart", (shape or "Body") .. detail, b, { Color = Color3.fromRGB(200, 200, 200), Transparency = 0, CFrame = root.CFrame * rest })
		if shape then mesh:SetAttribute("Shape", shape) end
		if shape == "Skin" then mesh:SetAttribute("Clear", 0.6) end
		mesh:SetAttribute("Detail", detail) mesh:SetAttribute("Rest", rest)
		new("Weld", "ToRoot", mesh, { C0 = rest, Part0 = root, Part1 = mesh })
		if shape ~= "Two" then for name in ARIG[who] do new("Bone", name, mesh, { Transform = CFrame.new(), TransformedWorldCFrame = CFrame.new() }) end end
	end
	piece(nil, "Near") piece(nil, "Mid")
	for _, shape in PARTSOF[who] do piece(shape, "Near") end
	b.Parent = rig
	return b
end
shown = function() return 1 end -- several parts show at once here

local function part(k, name, detail) return k:FindFirstChild(DATA.Kinds[k:GetAttribute("Kind")].body):FindFirstChild(name .. (detail or "Near")) end
local function spawned(kind, z, options) return assert(spawnHook:Invoke(kind, Vector3.new(0, 3, z), options), kind .. " spawns") end

-- Each notices, comes, strikes somebody who stands still, misses somebody who steps back in time, can be parried, is struck, dies part by part and is gone
function PARTS.amaria_fight()
	for _, kind in AMA.Order do
		clear()
		local def, who = DATA.Kinds[kind], AMA.Who[kind]
		local _, char, root, hum = player(0, 0)
		local k = spawned(kind, -def.notice * 0.8)
		local kr, khum = k:FindFirstChild("HumanoidRootPart"), k:FindFirstChild("Humanoid")
		until_(k, "alert", 3) until_(k, "hunt", def.own.Alert + 1) until_(k, "strike", 14)
		local tries, hits, was = 0, 0, k:GetAttribute("At")
		go(40, function()
			local at = k:GetAttribute("At")
			if mode(k) == "strike" and at ~= was then was = at tries += 1 end
			if hum.Health < 100 then hits += 1 hum.Health = 100 end
		end)
		local far = (kr.Position - root.Position).Magnitude
		assert(tries >= 4 and hits >= tries * 0.85, string.format("%s wounds who stands still: %d of %d at %.1f", kind, hits, tries, far))
		-- the warning is long enough: whoever steps back in the second before the blow is not touched
		local dodged, warns = 0, AREACH[who].Strike.hit[1] / 60
		for _ = 1, 3 do
			until_(k, "strike", 14)
			go(0.25) hum.Health = 100
			local away = (root.Position - kr.Position) * Vector3.new(1, 0, 1)
			for _ = 1, math.round((warns - 0.3) * 60) do root.CFrame += away.Unit * 16 / 60 go(1 / 60) end
			go(1) if hum.Health == 100 then dodged += 1 end hum.Health = 100
		end
		assert(dodged >= 2, kind .. ": nobody can step out of it: " .. dodged)
		-- struck: its own clip plays, and is played on after the stun
		until_(k, "fight", 14)
		k:SetAttribute("CombatState", "stunned") go(0.5) assert(mode(k) == "stunned") k:SetAttribute("CombatState", "idle") go(0.4)
		-- it dies: every part goes in its time, and all of it is gone before it is taken away
		workspace.CurrentCamera.CFrame = CFrame.new(kr.Position + Vector3.new(0, 3, 24)) -- seen: nothing behind the camera is drawn
		khum.Health = 0
		assert(mode(k) == "dying")
		local fades, most = if AMA.Rest[kind] then REST.fades(AMA.Rest[kind]) else ACLIPS.of(who).fades, 0
		for _, span in fades do most = math.max(most, span[2]) end
		assert(most < DATA.Service.Remains + def.remains, kind .. " is taken away before it has gone")
		go(0.2) assert(part(k, "Body").Transparency < 0.05, "there at first")
		local two = part(k, "Two") if two then assert(two.Transparency == 1) go(4.5) assert(two.Transparency < 0.1 and part(k, "Body").Transparency == 1, "the first two stand there: " .. two.Transparency) go(most - 4.7) else go(most - 0.2) end
		for _, p in k:FindFirstChild(def.body).kids do assert(p.Transparency > 0.97, kind .. " " .. p.Name .. " is left: " .. tostring(p.Transparency)) end
		go(DATA.Service.Remains + def.remains - most + 0.3) assert(SERVICE.count() == 0, "gone")
		print(string.format("%-13s strikes %d in 40 s, wounds %d, from %.1f studs; stepped out of it %d of 3", kind, tries, hits, far, dodged))
	end
	local n = 0 for _ in worn do n += 1 end print(n .. " people worn")
end

-- "To have her back" lies as long as nobody is there, gets up once, and is not thrown about by a parry; the child of "to be known" cannot be seen while the coats are closed
function PARTS.amaria_rest()
	clear()
	local _, _, root = player(0, 200)
	local k = spawned("AmariaBack4", 0)
	local function bent(from) -- degrees all of its bones have turned since
		local now, sum = {}, 0
		for name in ARIG.Back4 do
			local at = part(k, "Body"):FindFirstChild(name).Transform
			now[name] = at
			if from then sum += math.deg(math.acos(math.clamp(from[name].LookVector:Dot(at.LookVector), -1, 1))) end
		end
		return now, sum
	end
	go(6) local lies = bent() go(3) local _, breath = bent(lies) assert(breath < 120, "it lies still: " .. breath) assert(mode(k) == "roam")
	root.CFrame = CFrame.new(0, 3, 30) until_(k, "alert", 2) go(2.9) local _, rose = bent(lies) assert(rose > 200, "it has risen: " .. rose) print("breathes", breath, "rises", rose) until_(k, "strike", 14)
	k:FindFirstChild("Humanoid").Health = 0
	clear()
	player(0, 0)
	local m = spawned("AmariaKnown4", -12) until_(m, "strike", 16) local child = part(m, "Child")
	assert(child.Transparency == 0) go(0.8) assert(child.Transparency == 1, "the child is out of sight while it strikes") go(2.8) assert(child.Transparency == 0, "and there again")
	clear() print("rest, rise, hidden child: as they should")
end

-- A parry saves whoever parries; the long arm stays where it struck, where another one is thrown out of its blow
function PARTS.amaria_parry()
	for _, kind in { "AmariaKnown3", "AmariaBack3" } do
		clear()
		local found, k = false, nil
		for early = 0, 26, 2 do
			clear()
			local _, char, _, hum = player(0, 0)
			k = spawned(kind, -8)
			until_(k, "strike", 14)
			local at = k:GetAttribute("At")
			go((AREACH[AMA.Who[kind]].Strike.hit[1] + 6 - early) / 60) combat("block", char, true)
			go(0.4)
			for _, l in logs do found = found or l[1] == "Parry" end
			if found then
				assert(hum.Health == 100, "the parry saves")
				if kind == "AmariaBack3" then assert(mode(k) == "strike" and k:GetAttribute("At") == at, "she goes on: " .. mode(k)) end
				break
			end
		end
		assert(found, kind .. " can be parried")
		print(kind .. " parried; it is then: " .. tostring(mode(k)))
	end
end

-- "To be seen": wherever they stand, no strand goes into whoever it strikes, every tip stops close before them, and nothing jumps
function PARTS.amaria_strands()
	local STRANDS = require({ __mod = "AmariaStrands" })
	for _, who in { "Seen2", "Seen3", "Seen4" } do
		local rig, clips, strands, info = ARIG[who], ACLIPS.of(who), STRANDS.new(who), AMA.Strands[who]
		local reach = DATA.Kinds["Amaria" .. who].attacks.Strike.reach
		for _, step in { 0, 1 } do -- who stands still, and who walks across in front of it, which may bring them nearer to a strand than it would come by itself
			local least, tips, jump = { 99 }, { 99, 0 }, { 0 }
			for d = math.max(reach[1], 3.6), reach[2], 0.4 do
				for side = -2, 2 do
					local own, last = {}, nil
					local prey = { FindFirstChild = function(self) return self.root end, root = {} }
					for f = 0, clips.frames.Strike do
						local pose, s, x = {}, f / 60, side + step * math.max(0, f / 60 - info.at[2]) * 6
						clips.book:sample("Strike", f, pose)
						prey.root.Position = Vector3.new(x, 3, -d)
						strands:aim(own, pose, CFrame.new(), prey, s, 1 / 60)
						local now = {}
						for i = 1, 6 do
							local at = nil
							for k = 1, 3 do
								local name = `Pull{i}_{k}`
								if not rig[name] then break end
								local cf = CFrame.identity
								local up, chain = name, {}
								while up do table.insert(chain, 1, up) up = rig[up].parent end
								for n, b in chain do cf = cf * CFrame.new(rig[b].pivot - (if n > 1 then rig[chain[n - 1]].pivot else Vector3.zero)) * (pose[b] or CFrame.identity) end
								local from, to = cf.Position, (cf * CFrame.new((if k < 3 then rig[`Pull{i}_{k + 1}`].pivot else rig[name].tip) - rig[name].pivot)).Position
								if s >= info.at[2] and s <= info.at[3] and step == 0 or s >= info.at[2] + 0.15 and s <= info.at[3] and math.abs(x) < 4 then
									for n = (if k > 1 then 0 elseif who == "Seen2" then 11 else 7), 10 do -- its own shoulder is where its body is
										local u = n / 10
										local p = from:Lerp(to, u)
										local gap = if p.Y > 5.6 then 9 else Vector3.new(p.X - x, 0, p.Z + d).Magnitude
										if gap < least[1] then least = { gap, name, d, side, s } end
										if k == 3 and u == 1 then tips = { math.min(tips[1], gap), math.max(tips[2], gap) } end
									end
								end
								now[name] = to
								if last and (to - last[name]).Magnitude > jump[1] then jump = { (to - last[name]).Magnitude, name, d, s } end
							end
						end
						last = now
					end
				end
			end
			print(who, if step == 0 then "stands still:" else "walks off:", "nearest", table.concat(least, " "), "| tips from", string.format("%.2f to %.2f", tips[1], tips[2]), "| fastest in a picture", table.concat(jump, " "))
			assert(least[1] > (if step == 0 then 1.3 else 0.8), who .. " goes into somebody")
		end
	end
end

-- "To rest": the strip reaches its end before the shadow falls, the flames in it go out one by one and burn again; the shadow can be struck along its whole length while it lies, and nowhere on the ground while it stands;
-- the sleeper lies on the ground behind, never stretched, and nobody jumps from one picture to the next
function PARTS.amaria_shadow()
	for stage = 1, 4 do
		clear()
		local kind, s = "AmariaRest" .. stage, REST.Stages[stage]
		local _, char, root = player(0, 0)
		local k = spawned(kind, -10)
		local kr = k:FindFirstChild("HumanoidRootPart")
		local lamp = new("Part", "Candle", nil, { CFrame = CFrame.new(), Enabled = true }) lamp.Position = nil
		local light = new("PointLight", "Light", lamp, { Enabled = true })
		local isA = light.IsA light.IsA = function(_, c) return c == "Light" end
		FLAMES = { lamp }
		until_(k, "strike", 14)
		local function foot() return kr.CFrame * CFrame.new(0, -(DATA.Kinds[kind].float + DATA.Kinds[kind].root.Y / 2), 0) end
		local function world(prefix, i) local name = prefix .. i return foot() * (ARIG["Rest" .. stage][name].pivot + part(k, if prefix == "S" then "Body" else "Strip"):FindFirstChild(name).Transform.Position) end
		lamp.CFrame = foot() * CFrame.new(0, 0, -s.long * 0.5)
		go(s.at[2] - 0.05)
		local far = (world("T", 11) - foot().Position).Magnitude
		assert(far > s.long * 0.97, kind .. ": the strip has reached its end " .. far) assert(part(k, "Strip").Transparency < 0.5, "dark " .. part(k, "Strip").Transparency) assert(not light.Enabled, "the candle has gone out")
		assert(world("S", 11).Y > s.long * 0.9 and (world("S", 11) - foot().Position).Y > 0, "it stands, leaning back")
		go(s.at[3] - s.at[2] + 0.25)
		local top = foot():PointToObjectSpace(world("S", 11)) assert(top.Y < 0.4 and -top.Z > s.long * 0.95, kind .. " lies: " .. tostring(top)) assert(part(k, "Strip").Transparency == 1, "strip gone")
		for _, far_ in { 1, s.long * 0.5, s.long * 0.8 } do
			local at = foot() * Vector3.new(s.base.X, 1, -far_)
			assert(GAP(k, at, at + Vector3.new(0.1, 0, 0)) <= 0, kind .. " can be struck where it lies, at " .. far_)
		end
		go(s.at[5] - s.at[3] + 0.3)
		local ahead = foot() * Vector3.new(s.base.X, 1, -s.long * 0.7) assert(GAP(k, ahead, ahead + Vector3.new(0.1, 0, 0)) > 0, "the empty ground cannot") assert(GAP(k, foot() * Vector3.new(s.base.X, 3, -1), foot() * Vector3.new(s.base.X, 3, 0)) <= 0, kind .. " where it stands " .. GAP(k, foot() * Vector3.new(s.base.X, 3, -1), foot() * Vector3.new(s.base.X, 3, 0)))
		FLAMES = nil local dark = 0 while not light.Enabled and dark < 9 do go(0.1) dark += 0.1 end assert(light.Enabled, "and burns again")
		-- hunting: pictures without jumps, the sleeper whole and on the ground
		local last, jump, least, most = {}, 0, 99, 0
		go(8, function()
			root.CFrame = CFrame.new(math.sin(os.clock()) * 25, 3, math.cos(os.clock()) * 25) k:SetAttribute("Calm", nil)
			services.RunService.PreAnimation:Fire(1 / 60)
			for i = 0, 11 do
				local at = world("S", i) if last[i] then jump = math.max(jump, (at - last[i]).Magnitude) end last[i] = at
				if s.sleeper and i > 0 then
					local a, b = "Z" .. i, "Z" .. i - 1 local z = part(k, "Sleep") local p = function(n) return ARIG["Rest" .. stage][n].pivot + z:FindFirstChild(n).Transform.Position end
					local gap = (p(a) - p(b)).Magnitude / (s.sleeper.long / 11) least, most = math.min(least, gap), math.max(most, gap)
					assert(math.abs((foot() * p(a)).Y - 0.08) < 0.1, "on the ground " .. (foot() * p(a)).Y)
				end
			end
		end)
		print(string.format("%s: farthest in one picture %.2f studs; the sleeper's links %.2f to %.2f of their length", kind, jump, least, most))
		assert(least > 0.9 and most < 1.1 or not s.sleeper, "stretched")
		if s.sleeper then -- a bed near by: the head finds the pillow, the body folds up its side and lies on it, nothing inside it
			local ray, f = I.Raycast, foot().Position
			local left = f.X - s.sleeper.long * 0.95 + 4
			local inBed = function(x, z) return x < left + 1.5 and x > left - 6 and math.abs(z - f.Z) < 1.9 end
			I.Raycast = function(o, from, way) if inBed(from.X, from.Z) and from.Y > 2 then return { Position = Vector3.new(from.X, 2, from.Z), Normal = Vector3.yAxis, Instance = workspace } end return ray(o, from, way) end
			local pillow = new("Part", "Pillow", workspace, { CFrame = CFrame.new(left - 4, 2, f.Z) }) pillow.Position = Vector3.new(left - 4, 2, f.Z) services.CollectionService:AddTag(pillow, "AmariaPillow")
			kr.Anchored = true local stays = kr.CFrame k:SetAttribute("Mode", "roam")
			for _ = 1, 600 do CLOCK_ = nil kr.CFrame = stays services.RunService.PreAnimation:Fire(1 / 60) end
			local z, up, low = part(k, "Sleep"), 0, 0
			local function at(i) return foot() * (ARIG["Rest" .. stage]["Z" .. i].pivot + z:FindFirstChild("Z" .. i).Transform.Position) end
			for i = 0, 11 do local p = at(i) if SHOWBED then print(i, p.X - left, p.Y, p.Z - f.Z) end if inBed(p.X, p.Z) then up += 1 assert(p.Y > 1.9, "inside the bed " .. i .. " " .. p.Y) elseif p.Y < 0.3 then low += 1 end end
			local head = at(11) print(string.format("%s in bed: %d links on it, %d on the floor, crown %.2f from the pillow's middle", kind, up, low, (head - pillow.Position).Magnitude))
			assert(up >= 4 and low >= 2 and (head - pillow.Position).Magnitude < 2.2)
			I.Raycast = ray pillow.Position = Vector3.new(0, -999, 0)
		end
	end
	clear()
end

-- Twelve at once: what a picture costs, and that nothing is left over
function PARTS.amaria_crowd()
	for _, set in { { "AmariaKnown4", "AmariaSeen4", "AmariaBack4", "AmariaHeld4" }, { "AmariaKnown1", "AmariaSeen2", "AmariaRest4", "AmariaHeld2" } } do
		clear()
		local _, _, _, hum = player(0, 0)
		hum.MaxHealth, hum.Health = 1e6, 1e6
		for i = 1, 12 do assert(spawnHook:Invoke(set[(i - 1) % 4 + 1], Vector3.new(math.sin(i) * 20, 3, math.cos(i) * 20))) end
		go(5)
		local c = CLOCK()
		for _ = 1, 600 do services.RunService.PreAnimation:Fire(1 / 60) end
		print(string.format("twelve of %s and others close by: %.3f ms of client work a picture on this machine", set[1], (CLOCK() - c) / 600 * 1000))
		for _, q in { 0, 3 } do level = q go(0.5) end
		SERVICE.clear() go(0.2) assert(SERVICE.count() == 0)
	end
end

-- The poses the game plays, for check.py
function PARTS.amaria_look()
	local out = {}
	for _, kind in AMA.Order do
		local who = AMA.Who[kind]
		local clips = ACLIPS.of(who)
		for id, frames in clips.frames do
			for _, u in { 0, 0.13, 0.31, 0.5, 0.77, 1 } do
				local pose, f = {}, math.floor(frames * u)
				clips.book:sample(id, f, pose)
				local done = {}
				local function world(name)
					if done[name] then return done[name] end
					local rig = ARIG[who][name]
					local before = rig.parent and world(rig.parent) or CFrame.identity
					done[name] = before * CFrame.new(rig.pivot - (rig.parent and ARIG[who][rig.parent].pivot or Vector3.zero)) * (pose[name] or CFrame.identity)
					return done[name]
				end
				for name in ARIG[who] do local p = world(name).Position table.insert(out, string.format("P %s %s %d %s %.4f %.4f %.4f", who, id, f, name, p.X, p.Y, p.Z)) end
			end
		end
	end
	print(table.concat(out, "\n"))
end

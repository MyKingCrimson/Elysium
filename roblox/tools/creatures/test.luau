-- The creatures of CreatureData in the game: they notice, hunt, strike, are blocked, parried, dodged and struck, die and are cleaned up; and what
-- a player's own client draws of it: no jump in place, one shape and one detail at a time. The engine is ../animlab/engine.luau.
-- python3 run.py LUAU [clinger | large | sides | crowd | cradle | hatch]
local level = 3
CACHE.QualityService = { GetLevel = function() return level end }
workspace.CurrentCamera = { CFrame = CFrame.new(0, 6, 30) }
local RINGS = {}
CACHE.CreatureDust = { grass = function() end, ring = function(at) table.insert(RINGS, { at = at, T = T }) end, round = function(at, radius) table.insert(RINGS, { round = at, radius = radius }) end, line = function(from, to) table.insert(RINGS, { from = from, to = to }) end }
local SHAPES = { "Body", "Rolled", "FedBody", "FedRolled" }
local RIGS = { Clinger = "ClingerRig", FieldKeeperCrawl = "KeeperRig", Stooper = "StooperRig", ElderWalker = "ElderRig", Cradle = "CradleRig", ElderRest = "ElderRestRig" }
-- a body as install_creatures files it: every shape near, mid and far
CACHE.CreatureVisuals = { attach = function(rig, id)
	local root, b = rig:FindFirstChild("HumanoidRootPart"), new("Model", id)
	b:SetAttribute("MidFrom", 40) b:SetAttribute("FarFrom", 90)
	local parts = require({ __mod = RIGS[id] }).Parts
	for _, shape in if id == "Clinger" then SHAPES else { "Body" } do
		for _, detail in { "Near", "Mid", "Far" } do
			local rest = CFrame.new(0, 0.4, 0)
			local mesh = new("MeshPart", shape .. detail, b, { Color = Color3.fromRGB(200, 200, 200), Transparency = 0, CFrame = root.CFrame * rest })
			if id == "Clinger" then mesh:SetAttribute("Shape", shape) end mesh:SetAttribute("Detail", detail) mesh:SetAttribute("Rest", rest)
			new("Weld", "ToRoot", mesh, { C0 = rest, Part0 = root, Part1 = mesh })
			for name in parts do new("Bone", name, mesh, { Transform = CFrame.new(), TransformedWorldCFrame = CFrame.new() }) end
		end
	end
	b.Parent = rig
	return b
end }
-- what the Cradle's view copies: one feeler, and people with joints
function I.Clone(o)
	local copy = new(o.ClassName, o.Name)
	for _, k in { "CFrame", "Transparency", "Color", "Size", "C0", "Transform", "HipHeight" } do if o[k] ~= nil then copy[k] = o[k] end end
	copy.attrs = table.clone(o.attrs)
	for _, kid in o.kids do I.Clone(kid).Parent = copy end
	return copy
end
UDim2 = { fromScale = function(x, y) return { X = x, Y = y } end }
UDim = { new = function(scale, offset) return { Scale = scale, Offset = offset } end }
CACHE.ElysiumTheme = { Color = { Ink = Color3.fromRGB(230, 220, 210) } }
do
	local creatures = new("Folder", "Creatures", rs)
	local feeler = new("Model", "CradleFeeler", creatures)
	for _, detail in { "Near", "Mid", "Far" } do
		local mesh = new("MeshPart", detail, feeler, { Color = Color3.fromRGB(200, 200, 200), Transparency = 0, CFrame = CFrame.new() })
		mesh:SetAttribute("Detail", detail) mesh:SetAttribute("Rest", CFrame.new(0, 17, 0))
		for name in require({ __mod = "CradleRig" }).Strand do new("Bone", name, mesh, { Transform = CFrame.new(), TransformedWorldCFrame = CFrame.new() }) end
	end
	local ANIM, asleep = require({ __mod = "WeaponAnims" }), new("Folder", "CreatureSleepers", rs)
	for i = 1, 4 do
		local rig = new("Model", "Sleeper" .. i, asleep)
		new("Part", "HumanoidRootPart", rig, { CFrame = CFrame.new(), Size = Vector3.new(2, 2, 1), Transparency = 1 }) new("Humanoid", "Humanoid", rig, { HipHeight = 2 })
		for _, at in ANIM.Joints do new("Motor6D", at[2], new("Part", at[1], rig, { CFrame = CFrame.new(), Transparency = 0 }), { C0 = CFrame.new(), Transform = CFrame.new() }) end
	end
	asleep:SetAttribute("Ready", true)
	CACHE.CreatureSleepers = { ready = function() return asleep end }
	local module = services.ReplicatedStorage.WaitForChild
	services.ReplicatedStorage.WaitForChild = function(o, n) return if n == "CreatureSleepers" then asleep else module(o, n) end
end
require({ __mod = "CombatServer" })
for _, m in table.clone(workspace.kids) do m:Destroy() end
local SERVICE, DATA, MOTION = require({ __mod = "CreatureService" }), require({ __mod = "CreatureData" }), require({ __mod = "ClingerMotion" })
SERVICE.start()
require({ __mod = "CreatureClient" })
local combat, spawnHook = ss:FindFirstChild("CombatTest").OnInvoke, ss:FindFirstChild("SpawnCreature")
local folder = workspace:FindFirstChild("Creatures")
local LEAP, OWN = MOTION.Leap, DATA.Kinds.Clinger.own

local function player(x, z, weapon) -- a player's character with a back to sit on
	local char = combat("spawn", Vector3.new(x, 3, z), { weapon = weapon or "Sword" })
	local pl = { Character = char }
	table.insert(players, pl)
	local root = char:FindFirstChild("HumanoidRootPart")
	pl.chest = new("Part", "UpperTorso", char) pl.hips = new("Part", "LowerTorso", char) pl.head = new("Part", "Head", char)
	pl.move = function() pl.chest.CFrame = root.CFrame * CFrame.new(0, 0.3, 0) pl.hips.CFrame = root.CFrame * CFrame.new(0, -0.8, 0) pl.head.CFrame = root.CFrame * CFrame.new(0, 1.7, 0) end
	pl.move()
	return pl, char, root, char:FindFirstChild("Humanoid")
end
local function clear() SERVICE.clear() for _, m in table.clone(workspace.kids) do if m ~= folder then m:Destroy() end end table.clear(players) table.clear(logs) end
local function mode(k) return k:GetAttribute("Mode") end

-- One picture after another as a player sees it.
local seen = {}
local function where(k) for _, b in k.kids do if b.ClassName == "Model" then for _, p in b.kids do if p.Transparency < 1 then return k:FindFirstChild("HumanoidRootPart").CFrame * p:FindFirstChild("ToRoot").C0 * p:GetAttribute("Rest"):Inverse() end end end end return nil end
local function shown(k) local n, name = 0, nil for _, p in k:FindFirstChild(DATA.Kinds[k:GetAttribute("Kind")].body).kids do if p.Transparency < 1 then n += 1 name = p.Name end end return n, name end
local function go(seconds, each)
	for _ = 1, math.round(seconds * 60) do
		for _, m in folder.kids do -- creatures walk too
			local hum, root = m:FindFirstChild("Humanoid"), m:FindFirstChild("HumanoidRootPart")
			local facing = root:FindFirstChild("AlignOrientation")
			if facing then -- a large one turns no faster than it can, and walks the way it is told
				local want = root.CFrame:ToObjectSpace(facing.CFrame)
				local _, about = want:ToEulerAnglesYXZ()
				root.CFrame *= CFrame.Angles(0, math.clamp(about, -facing.MaxAngularVelocity / 60, facing.MaxAngularVelocity / 60), 0)
				if hum.way then root.CFrame += hum.way * hum.WalkSpeed / 60 end
			end
			if hum.goal and not root.Anchored then
				local to = (hum.goal - root.Position) * Vector3.new(1, 0, 1)
				if to.Magnitude < 0.2 then hum.goal = nil
				else root.CFrame = CFrame.lookAt(root.Position, root.Position + to) + to.Unit * math.min(to.Magnitude, hum.WalkSpeed / 60) end
			end
			root.AssemblyLinearVelocity = Vector3.zero
		end
		for _, pl in players do pl.move() end
		run(1 / 60)
		services.RunService.PreAnimation:Fire(1 / 60)
		for _, k in folder.kids do
			local at = where(k)
			if at and seen[k] then
				local step = (at.Position - seen[k].at.Position).Magnitude
				if step > (seen[k].worst or 0) then seen[k].worst, seen[k].mode, seen[k].T = step, mode(k), T end
				seen[k].at = at
			elseif at then seen[k] = { at = at } end
			assert(shown(k) == 1 or k:FindFirstChild("Humanoid").Health <= 0, "one shape at a time: " .. shown(k))
		end
		if each then each() end
	end
end
local function until_(k, wanted, most, each) for i = 1, most * 60 do if mode(k) == wanted then return i / 60 end go(1 / 60, each) end error("never " .. wanted .. ", it is " .. tostring(mode(k))) end
local function clinger(x, z, options) return assert(spawnHook:Invoke("Clinger", Vector3.new(x, 3, z), options), "spawns") end

local PARTS = {}
function PARTS.clinger()
	-- it roams, notices, comes, leaps and rides; drinks; rolls away fed
	do
		clear() local pl, char, root, hum = player(0, 0)
		local k = clinger(0, -26)
		until_(k, "alert", 2) until_(k, "hunt", 2) until_(k, "leaping", 6)
		local took = until_(k, "riding", 2) assert(took <= LEAP.Land + 0.05, "lands in time: " .. took)
		assert(math.abs(hum.Health - 95) < 0.01, "the leap wounds once: " .. hum.Health)
		assert(char:GetAttribute("HeldMul") == OWN.Slow) root.CFrame *= CFrame.Angles(0, 1, 0)
		local before = hum.Health
		go(0.5) local back = MOTION.onBack(pl.chest.CFrame, pl.hips.CFrame, OWN.Low) assert((where(k).Position - back.Position).Magnitude < 0.6, "on the back")
		until_(k, "thrown", 15) assert(math.abs(before - hum.Health - OWN.Drink * OWN.Sips) < 0.01, "drinks its fill: " .. before - hum.Health)
		assert(k:GetAttribute("Fed") and char:GetAttribute("HeldMul") == nil)
		until_(k, "rolling", 3) local _, name = shown(k) assert(name == "FedRolledNear", "a fed ball: " .. name)
		until_(k, "roam", 3) go(2) _, name = shown(k) assert(name == "FedBodyNear", name)
		local h = hum.Health go(10) assert(hum.Health == h, "it has had enough")
		print(string.format("a whole visit: biggest step on screen %.2f studs in a frame, in %s", seen[k].worst, seen[k].mode))
	
	end
	-- shaken off by a dodge
	do
		clear() local _, char, root, hum = player(0, 0) local k = clinger(0, -20)
		until_(k, "riding", 10) go(0.5) combat("dodge", char, 0, -1) until_(k, "thrown", 0.2)
		assert(char:GetAttribute("HeldMul") == nil and (k:GetAttribute("To").Position - root.Position).Magnitude > 4)
		until_(k, "dazed", 2) until_(k, "roam", 3) until_(k, "riding", 12) assert(hum.Health < 95, "and it comes back")
	end
	-- a guard and a parry send it flying, a dodge lets it land in the empty place
	do
		clear() local _, char, _, hum = player(0, 0) local k = clinger(0, -20)
		until_(k, "leaping", 8) combat("block", char, true, true) until_(k, "thrown", 2) assert(hum.Health > 95, "blocked " .. hum.Health) until_(k, "dazed", 2)
		local parried
		for early = 0, 26, 2 do
			clear() local _, c2, _, h2 = player(0, 0) local k2 = clinger(0, -20)
			until_(k2, "leaping", 8) go(LEAP.Land - early / 60) combat("block", c2, true) go(0.5)
			if h2.Health == 100 then for _, l in logs do parried = parried or l[1] == "Parry" end end
			if parried then assert(mode(k2) == "thrown" or mode(k2) == "dazed") until_(k2, "roam", 6) break end
		end
		assert(parried, "can be parried")
		clear() local _, c3, r3, h3 = player(0, 0) local k3 = clinger(0, -20)
		until_(k3, "leaping", 8) go(LEAP.Spring + 0.02) combat("dodge", c3, 1, 0) for _ = 1, 20 do r3.CFrame += Vector3.new(0.3, 0, 0) go(1 / 60) end
		assert(h3.Health == 100, "dodged") until_(k3, "thrown", 2) until_(k3, "dazed", 2)
	end
	-- one back, one Clinger
	do
		clear() local _, char = player(0, 0) local a, b = clinger(0, -18), clinger(4, -18) local both = 0
		go(20, function() if mode(a) == "riding" and mode(b) == "riding" then both += 1 end char:FindFirstChild("Humanoid").Health = 100 end)
		assert(both == 0)
	end
	-- blows: they hurt it, knock it out of the air, kill it; its host goes free; nothing is left behind
	do
		clear() local _, char, _, hum = player(0, 0) local k = clinger(0, -10, { calm = true })
		local landed = 0
		for _ = 1, 4 do -- held where it is, before their feet
			local left = k:FindFirstChild("Humanoid").Health
			combat("attack", char, "Light") go(1, function() k:FindFirstChild("HumanoidRootPart").CFrame = CFrame.new(0, 0.35, -3.6) end)
			if k:FindFirstChild("Humanoid").Health < left then landed += 1 end
		end
		assert(landed >= 2, "a blade reaches it: " .. landed .. " of 4")
		clear() _, char, _, hum = player(0, 0) k = clinger(0, -20) until_(k, "riding", 10) go(1)
		k:FindFirstChild("Humanoid").Health = 0 assert(char:GetAttribute("HeldMul") == nil and mode(k) == "thrown") local h = hum.Health
		go(DATA.Service.Remains - 0.1) assert(hum.Health == h) go(0.3) assert(SERVICE.count() == 0 and #folder.kids == 0)
	end
	-- a host who dies or leaves
	do
		clear() local pl, char = player(0, 0) local k = clinger(0, -20) until_(k, "riding", 10) table.clear(players) char:Destroy()
		go(3) assert(mode(k) ~= "riding" and k.Parent)
	end
end
function PARTS.large()
	-- The large ones: each comes, uses every attack it has, wounds somebody who stands still, can be struck, dies and is gone
	local WANT = { Keeper = { "Lash", "Sweep", "Embrace" }, Stooper = { "Sweep", "Reap" }, ElderMind = { "Lance", "Volley", "Stamp" } }
	local function bone(k, name) for _, p in k:FindFirstChild(DATA.Kinds[k:GetAttribute("Kind")].body).kids do if p.Transparency < 1 then return p:FindFirstChild(name) end end return nil end
	for _, kind in { "Keeper", "Stooper", "ElderMind" } do
		clear() table.clear(RINGS)
		local def = DATA.Kinds[kind]
		local _, char, root, hum = player(0, 0)
		local k = assert(spawnHook:Invoke(kind, Vector3.new(0, 3, -def.notice * 0.8)), kind .. " spawns")
		local kr, khum = k:FindFirstChild("HumanoidRootPart"), k:FindFirstChild("Humanoid")
		until_(k, "alert", 3) until_(k, "hunt", def.own.Alert + 1) until_(k, "strike", 40)
		local used, hits, tries, was, turned = {}, {}, 0, nil, 0
		go(90, function()
			local at = k:GetAttribute("At")
			if mode(k) == "strike" and at ~= was then was = at tries += 1 local id = k:GetAttribute("Move") used[id] = (used[id] or 0) + 1 end
			if hum.Health < 100 then local id = k:GetAttribute("Move") hits[id] = (hits[id] or 0) + 1 hum.Health = 100 end
			if hum.Health <= 0 then error("dead") end
		end)
		local text = {}
		for _, id in WANT[kind] do table.insert(text, string.format("%s %d times, wounds %d", id, used[id] or 0, hits[id] or 0)) end
		print(kind .. " against somebody who stands still, 90 s: " .. table.concat(text, "; ") .. string.format("; ends %.1f studs away; biggest step on screen %.2f in %s", (kr.Position - root.Position).Magnitude, seen[k].worst, seen[k].mode))
		for _, id in WANT[kind] do assert((used[id] or 0) > 0 and (hits[id] or 0) >= (used[id] or 0) * 0.7, id) end
		assert(kind ~= "ElderMind" or #RINGS >= used.Stamp - 1, "the ring shows")
		-- it walks round: it turns with them, and never faster than it can
		local yaw, most = nil, 0
		go(12, function()
			local a = T * 0.4
			root.CFrame = CFrame.new(math.sin(a) * 20, 3, math.cos(a) * 20) hum.Health = 100
			local _, now = kr.CFrame:ToEulerAnglesYXZ()
			if yaw then most = math.max(most, math.abs((now - yaw + math.pi) % (2 * math.pi) - math.pi) * 60) end yaw = now
		end)
		assert(most <= def.turn + 0.7, "turns too fast: " .. most) -- the Embrace turns aside at once
		-- struck; it dies, and nothing is left
		khum.Health = 0 assert(mode(k) == "dying") go(DATA.Service.Remains + (def.remains or 0) + 0.3) assert(SERVICE.count() == 0, "gone")
	end
	-- a stamp is jumped over, and dodged by nothing else than distance
	do
		local touch, build = require({ __mod = "CreatureStrikes" }).of("ElderMind").touch, DATA.Kinds.ElderMind
		local from = CFrame.new(0, build.float + build.root.Y / 2, 0)
		local function ring(z, up) for f = 100, 177 do if touch("Stamp", f, f + 1, from, Vector3.new(0, 0.3 + up, z), Vector3.new(0, 5.2 + up, z), 1.35) then return f end end return nil end
		assert(ring(-26, 0) == 100 and ring(-46, 0) > 105 and ring(-46, 1.5) == nil and ring(-70, 0) == nil)
	end
end
function PARTS.sides()
	-- blades reach the large ones from every side
	for _, kind in { "Keeper", "Stooper", "ElderMind" } do
		local text, sides = {}, 0
		for side = 0, 330, 30 do
			clear() local _, char, root = player(0, 0) local k = spawnHook:Invoke(kind, Vector3.new(0, 3, -60), { calm = true })
			local kr, khum = k:FindFirstChild("HumanoidRootPart"), k:FindFirstChild("Humanoid")
			local a, near = math.rad(side), nil
			for d = 40, 2, -1 do
				khum.Health = khum.MaxHealth
				root.CFrame = CFrame.lookAt(Vector3.new(math.sin(a) * d, 3, -math.cos(a) * d), Vector3.new(0, 3, 0))
				combat("attack", char, "Light")
				for _ = 1, 50 do kr.CFrame = CFrame.new(0, kr.Position.Y, 0) khum.way = nil run(1 / 60) end
				if khum.Health < khum.MaxHealth then near = d break end
			end
			table.insert(text, string.format("%d:%s", side, near or "-"))
			if near then sides += 1 end
		end
		print(kind .. ", studs from its middle at which a sword reaches it, by the side it is struck from: " .. table.concat(text, " "))
		assert(sides >= (if kind == "ElderMind" then 8 else 12), "out of reach") -- between two of its legs one walks in under it
	end
end
function PARTS.crowd()
	-- how it scurries when nobody is near, and what forty of them cost
	do
		clear() player(60, 0) local k = clinger(0, 0) go(30) assert((k:FindFirstChild("HumanoidRootPart").Position * Vector3.new(1, 0, 1)).Magnitude < OWN.Roam + 10, "stays about its home")
		clear() local _, _, _, hum = player(0, 0) for i = 1, 45 do SERVICE.spawn("Clinger", Vector3.new(i - 22, 3, -30)) end assert(SERVICE.count() == DATA.Service.Most)
		local server, client, n = 0, 0, 0
		for _ = 1, 900 do
			hum.Health = 100 for _, pl in players do pl.move() end
			local c = CLOCK() run(1 / 60) server += CLOCK() - c c = CLOCK() services.RunService.PreAnimation:Fire(1 / 60) client += CLOCK() - c n += 1
		end
		print(string.format("forty Clingers: %.2f ms a server frame, %.2f ms a client frame here (without the compiler)", server / n * 1000, client / n * 1000))
	end
end
function PARTS.cradle()
	-- nobody near: she feeds; somebody comes: four feelers rise, strike, wound; her young come out; she calls; left alone she feeds again; struck; her end
	local def = DATA.Kinds.Cradle
	clear() table.clear(RINGS)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(0, 6, 30), Vector3.new(0, 6, 60))
	local _, char, root, hum = player(0, 0) hum.MaxHealth = 1000 hum.Health = 1000
	local k = assert(spawnHook:Invoke("Cradle", Vector3.new(0, 3, 60)), "spawns")
	local kr, khum = k:FindFirstChild("HumanoidRootPart"), k:FindFirstChild("Humanoid")
	local home = kr.CFrame
	go(6) assert(mode(k) == "roam", mode(k))
	local view = assert(workspace:FindFirstChild("CradleView"), "her feelers show")
	local feelers, people = 0, 0
	for _, one in view.kids do if one.Name == "CradleFeeler" then feelers += 1 elseif string.match(one.Name, "^Sleeper") then people += 1 end end
	assert(feelers == 27 and people == 27, feelers .. " feelers, " .. people .. " people")
	assert(kr.CFrame == home and kr.Anchored, "she stays") assert(kr.CFrame.LookVector.Z < -0.99, "her front is to who is there")
	root.CFrame = CFrame.new(0, 3, 60 - 20)
	until_(k, "fight", 2)
	local used, hits, young, was, busy, start = {}, {}, 0, nil, 0, T
	local seenModes = {}
	local first = nil
	go(100, function()
		seenModes[mode(k)] = (seenModes[mode(k)] or 0) + 1
		local at, id = k:GetAttribute("At"), k:GetAttribute("Move")
		if mode(k) == "strike" and at ~= was then was = at first = first or T - start used[id] = (used[id] or 0) + 1 end
		if hum.Health < 1000 and mode(k) == "strike" then if 1000 - hum.Health > 10 then hits[id] = (hits[id] or 0) + 1 end end
		hum.Health = 1000 root.CFrame = CFrame.new(0, 3, 60 - 20) -- a blow throws them back: they come again
		local n = 0 for _, m in folder.kids do if m:GetAttribute("Kind") == "Clinger" then n += 1 if (m:FindFirstChild("Humanoid").Health > 0) and T % 9 < 0.02 then m:FindFirstChild("Humanoid").Health = 0 end end end
		young = math.max(young, n)
	end)
	local text, total, wounds = {}, 0, 0
	for id in def.attacks do if used[id] then total += used[id] wounds += hits[id] or 0 table.insert(text, string.format("%s %d/%d", id, hits[id] or 0, used[id])) end end
	table.sort(text)
	print(string.format("The Cradle against somebody who stands 20 studs before her, 100 s: first blow after %.1f s, wounds/blows %s; most young at once %d; frames calling %d, giving birth %d", first or -1, table.concat(text, " "), young, seenModes.call or 0, seenModes.birth or 0))
	assert(total >= 12 and wounds >= total * 0.8 and young >= 4 and (seenModes.birth or 0) > 0)
	assert(#RINGS > 0, "dust")
	for _, line in RINGS do assert(line.to and line.to.Y < 4 and (line.to - root.Position).Magnitude < 16, string.format("the feeler comes down before her: %.1f %.1f %.1f", line.to.X, line.to.Y, line.to.Z)) end
	-- what she costs a player who stands before her
	local cost = 0
	for _ = 1, 300 do run(1 / 60) hum.Health = 1000 local c = CLOCK() services.RunService.PreAnimation:Fire(1 / 60) cost += CLOCK() - c end
	print(string.format("%.2f ms a client frame here (without the compiler), with stand-ins for the engine", cost / 300 * 1000))
	-- where she reaches: a map before her
	local STRIKES = require({ __mod = "CreatureStrikes" })
	for z = 8, 32, 3 do
		local row = {}
		for x = -20, 20, 4 do
			local n = 0
			for id in def.attacks do for _, aim in def.own.Aims do if STRIKES.reaches("Cradle", id, aim, Vector3.new(x, 3 - kr.Position.Y, -z)) then n += 1 break end end end
			table.insert(row, tostring(n))
		end
		print(string.format("  %2d studs before her: %s", z, table.concat(row, " ")))
	end
	-- somebody behind her: no feeler reaches, her young do
	do
		root.CFrame = CFrame.new(0, 3, 60 + 9) was = k:GetAttribute("At") local struck, bit = 0, 0
		go(40, function() if mode(k) == "strike" and k:GetAttribute("At") ~= was then was = k:GetAttribute("At") struck += 1 end if hum.Health < 1000 then bit += 1 hum.Health = 1000 end end)
		print(string.format("behind her, 40 s: %d blows of hers, wounded %d times by her young", struck, bit)) assert(struck <= 1 and bit > 0)
	end
	-- blades reach her
	do
		local left = khum.Health root.CFrame = CFrame.new(0, 3, 60 - 6) * CFrame.Angles(0, math.pi, 0)
		for _ = 1, 4 do combat("attack", char, "Light") go(1) end
		assert(khum.Health < left, "a blade reaches her")
	end
	-- they leave: she takes her sleepers up again
	root.CFrame = CFrame.new(0, 3, -200) until_(k, "roam", 6) go(9)
	khum.Health = 0 assert(mode(k) == "dying") go(DATA.Service.Remains + def.remains + 0.3)
	assert(k.Parent == nil and workspace:FindFirstChild("CradleView") == nil, "nothing is left")
end
function PARTS.hatch()
	-- it sleeps; calm it lets one come near; else it closes, breaks open, and what comes out fights on; killed before that it is just dead
	clear() table.clear(RINGS)
	local _, char, root, hum = player(0, 0)
	local calm = spawnHook:Invoke("ElderRest", Vector3.new(0, 3, -40), { calm = true }) go(3) assert(mode(calm) == "roam") calm:Destroy() go(0.1)
	root.CFrame = CFrame.new(0, 3, 40)
	local k = assert(spawnHook:Invoke("ElderRest", Vector3.new(0, 3, -40)), "spawns") go(2) assert(mode(k) == "roam", "asleep")
	root.CFrame = CFrame.new(0, 3, 2) until_(k, "shelling", 2)
	k:FindFirstChild("Humanoid").Health *= 0.8
	until_(k, "hatching", 16) assert(#RINGS == 1, "it falls shut once: " .. #RINGS)
	local walker
	go(7, function() for _, m in folder.kids do if m:GetAttribute("Kind") == "ElderMind" then walker = m end end hum.Health = 100 end)
	assert(walker and #RINGS == 2, "it bursts")
	local wr = walker:FindFirstChild("HumanoidRootPart")
	assert(mode(walker) == "birth" and wr.CFrame.LookVector:Dot(k:FindFirstChild("HumanoidRootPart").CFrame.LookVector) > 0.99, "it comes out as it lay")
	assert(math.abs(walker:FindFirstChild("Humanoid").Health / 2200 - 0.8) < 0.01, "as hurt as it was")
	go(12) assert(k.Parent == nil, "the shell is gone")
	local struck = false go(20, function() hum.Health = 100 if mode(walker) == "strike" then struck = true end end) assert(struck, "it fights")
	print(string.format("hatched: biggest step on screen %.2f in %s", seen[walker].worst, seen[walker].mode))
	clear() local _, _, r2 = player(0, 0) r2.CFrame = CFrame.new(0, 3, 0)
	k = spawnHook:Invoke("ElderRest", Vector3.new(0, 3, -40)) until_(k, "shelling", 2) go(2) k:FindFirstChild("Humanoid").Health = 0 assert(mode(k) == "dying")
	go(DATA.Service.Remains + DATA.Kinds.ElderRest.remains + 0.3) assert(SERVICE.count() == 0, "nothing hatches from a dead one")
end
PARTS[ARGS[1]]()
clear() assert(SERVICE.count() == 0)
print(ARGS[1] .. ": all pass")

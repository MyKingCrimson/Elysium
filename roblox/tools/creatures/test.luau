-- The creatures of CreatureData in the game: they notice, hunt, strike, are blocked, parried, dodged and struck, die and are cleaned up; and what
-- a player's own client draws of it: no jump in place, one shape and one detail at a time. The engine is ../animlab/engine.luau.
-- python3 run.py LUAU
local level = 3
CACHE.QualityService = { GetLevel = function() return level end }
workspace.CurrentCamera = { CFrame = CFrame.new(0, 6, 30) }
local SHAPES, RIG = { "Body", "Rolled", "FedBody", "FedRolled" }, require({ __mod = "ClingerRig" })
-- a body as install_creatures files it: every shape near, mid and far
CACHE.CreatureVisuals = { attach = function(rig, id)
	local root, b = rig:FindFirstChild("HumanoidRootPart"), new("Model", id)
	b:SetAttribute("MidFrom", 40) b:SetAttribute("FarFrom", 90)
	for _, shape in SHAPES do
		for _, detail in { "Near", "Mid", "Far" } do
			local rest = CFrame.new(0, 0.4, 0)
			local mesh = new("MeshPart", shape .. detail, b, { Color = Color3.fromRGB(200, 200, 200), Transparency = 0, CFrame = root.CFrame * rest })
			mesh:SetAttribute("Shape", shape) mesh:SetAttribute("Detail", detail) mesh:SetAttribute("Rest", rest)
			new("Weld", "ToRoot", mesh, { C0 = rest, Part0 = root, Part1 = mesh })
			for name in RIG.Parts do new("Bone", name, mesh, { Transform = CFrame.new() }) end
		end
	end
	b.Parent = rig
	return b
end }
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
local function where(k) local w = k.kids for _, b in w do if b.ClassName == "Model" then for _, p in b.kids do if p.Transparency < 1 then return k:FindFirstChild("HumanoidRootPart").CFrame * p:FindFirstChild("ToRoot").C0 * p:GetAttribute("Rest"):Inverse() end end end end return nil end
local function shown(k) local n, name = 0, nil for _, p in k:FindFirstChild("Clinger").kids do if p.Transparency < 1 then n += 1 name = p.Name end end return n, name end
local function go(seconds, each)
	for _ = 1, math.round(seconds * 60) do
		for _, m in folder.kids do -- creatures walk too
			local hum, root = m:FindFirstChild("Humanoid"), m:FindFirstChild("HumanoidRootPart")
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
clear() assert(SERVICE.count() == 0)
print("creatures: all pass")

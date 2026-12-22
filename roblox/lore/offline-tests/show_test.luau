local store = game:GetService("ReplicatedStorage")
local Show, Data, Time = require(store.LifeShow or store:FindFirstChild("LifeShow")), require(store:FindFirstChild("LifeData")), require(store:FindFirstChild("WorldTime"))
local fails = 0
local function check(ok, msg) if not ok then fails += 1 print("FAIL: " .. msg) end end
store:SetAttribute("WT_Epoch", 0)
store:SetAttribute("Life_hearthholm", true)
local folder = Instance.new("Folder", store)
folder.Name = "LifePropModels"
for _, n in ipairs({ "PropRake", "PropBroom", "PropReading", "PropHammer", "PropBowl", "PropTrowel", "PropPail", "PropShopping", "PropCatch", "PropGrapes", "PropCoin" }) do Instance.new("MeshPart", folder).Name = n end

local people = {}
TAGS.LoreNpc, TAGS.LifeMover = {}, {}
local function body(id, tag)
	local m = Instance.new("Model", workspace)
	m.Name = id
	m:SetAttribute("LifeId", id)
	local names = tag == "LoreNpc" and { "HumanoidRootPart", "UpperTorso", "LeftHand", "RightHand" } or { "HumanoidRootPart" }
	for _, n in ipairs(names) do
		local p = Instance.new("Part", m)
		p.Name, p.Size = n, Vector3.new(2, 2, 1)
		m.PrimaryPart = m.PrimaryPart or p
	end
	if tag == "LoreNpc" then Instance.new("Humanoid", m).HipHeight = 2 end
	table.insert(TAGS[tag], m)
	people[id] = m
end
for id in pairs(Data.towns.hearthholm.people) do body(id, id == "hearthholm_dog" and "LifeMover" or "LoreNpc") end
body("hearthholm_sheep_1", "LifeMover")
Show.start(function() end)

local nodded, turned = {}, 0
local function play(from, seconds, eye, each)
	NOW = Time.CycleSeconds + Time.posFromClock(from)
	workspace.CurrentCamera.CFrame = CFrame.new(eye)
	for _ = 1, seconds * 10 do
		NOW += 0.1
		FRAME(0.1)
		for id, m in pairs(people) do
			if m.PrimaryPart and TAGS.LoreNpc[table.find(TAGS.LoreNpc, m) or 0] then
				local pose = { N = { 0, 0, 0 } }
				Show.pose(m, pose, 0, 0.1)
				for joint, a in pairs(pose) do check(a[1] == a[1] and math.abs(a[1]) < 200, id .. " " .. joint .. " pose") end
				if pose.N[1] < -12.5 then nodded[id] = true end
			end
		end
		if each then each() end
	end
end
local function has(id, what)
	local n = 0
	for _, c in ipairs(people[id]:GetChildren()) do if c.Name == "LifeProp" then n += 1 end end

	return n == what
end
-- the smith at his anvil: hammer and iron, sparks; the farmhand rakes
play(9, 20, Vector3.new(-7030, 130, 4930))
check(has("smith", 2) and (EMITTED.sparks or 0) > 50, "sparks at the forge: " .. tostring(EMITTED.sparks))
play(9, 20, Vector3.new(-6650, 130, 4750))
check(has("hh_farmhand", 1) and (EMITTED.straw or 0) > 10, "straw at the rake: " .. tostring(EMITTED.straw))
-- the pail goes to the tavern and is put down there
local pail = false
play(8, 150, Vector3.new(-6900, 130, 4780), function() pail = pail or has("hh_villager_1", 1) end)
check(pail and has("hh_villager_1", 0), "the pail is carried and put down")
-- the evening: they pass each other and nod, and sit round the fire
nodded = {}
play(17.5, 400, Vector3.new(-6890, 130, 4850))
local n, near = 0, 0
for _ in pairs(nodded) do n += 1 end
for id, m in pairs(people) do
	if TAGS.LoreNpc[table.find(TAGS.LoreNpc, m) or 0] and (m.PrimaryPart.Position - Vector3.new(-6890, 127, 4850)).Magnitude < 30 then near += 1 end
end
check(n >= 4, "people nod in passing: " .. n)
check(near >= 10, "they gather at the hearth: " .. near)
-- smoke: six chimneys from the start, more once the keep is open
local fx = workspace:FindFirstChild("LifeFx")
local function smoking() local k = 0 for _, a in ipairs(fx:GetChildren()) do local e = a:FindFirstChildOfClass("ParticleEmitter") if a.Name == "Smoke" and e and e.Enabled then k += 1 end end return k end
local before = smoking()
Show.freed(true)
play(18, 3, Vector3.new(-6890, 130, 4850))
check(before > 0 and smoking() > before, "more chimneys smoke when they are home: " .. before .. " then " .. smoking())
check(fx:FindFirstChild("Hearth") ~= nil, "the hearth flickers")
-- somebody whose town has no day plan: another act by the hour, the tool with it, and hands off it during a talk
body("rosamund", "LoreNpc")
local rosamund = people.rosamund
rosamund:SetAttribute("LifeId", nil)
rosamund:SetAttribute("SpawnId", "rosamund")
play(6.5, 5, Vector3.new(0, 5, 0))
check(has("rosamund", 1), "she sweeps in the morning")
rosamund:SetAttribute("LifeHoldFrom", 1)
play(6.6, 3, Vector3.new(0, 5, 0))
check(has("rosamund", 0), "no broom while she talks")
rosamund:SetAttribute("LifeHoldTo", 2)
play(10, 4, Vector3.new(0, 5, 0))
check(has("rosamund", 0), "the broom is gone at ten")
check(not Show.low(rosamund), "she stands")
-- paused for measuring: nothing moves
store:SetAttribute("LifePaused", true)
local was = people.hh_carrier.PrimaryPart.Position
play(8.1, 5, Vector3.new(-6900, 130, 4780))
check((people.hh_carrier.PrimaryPart.Position - was).Magnitude < 0.01, "nothing moves while paused")
store:SetAttribute("LifePaused", nil)
print(("nodded %d, at the hearth %d, chimneys %d then %d, sparks %d, straw %d"):format(n, near, before, smoking(), EMITTED.sparks or 0, EMITTED.straw or 0))
print(fails == 0 and "SHOW OK" or "SHOW FAILS: " .. fails)

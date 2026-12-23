local store = game:GetService("ReplicatedStorage")
local Show, Data, Time = require(store.LifeShow or store:FindFirstChild("LifeShow")), require(store:FindFirstChild("LifeData")), require(store:FindFirstChild("WorldTime"))
local fails = 0
local function check(ok, msg) if not ok then fails += 1 print("FAIL: " .. msg) end end
store:SetAttribute("WT_Epoch", 0)
store:SetAttribute("Life_hearthholm", true)
local folder = Instance.new("Folder", store)
folder.Name = "LifePropModels"
for _, n in ipairs({ "PropRake", "PropBroom", "PropReading", "PropHammer", "PropBowl", "PropTrowel", "PropPail", "PropShopping", "PropCatch", "PropGrapes", "PropCoin", "PropPole", "PropTub", "PropBarrel" }) do Instance.new("MeshPart", folder).Name = n end

-- two with a pole and one with a barrel, on the lanes of the village
local town = Data.towns.hearthholm.people
town.bearer = { speed = 3.6, pair = 6.4, day = { { 7, "road_in", "stand", "pole" }, { 10, "well", "stand" } } }
town.bearer_2 = { with = "bearer", pair = 6.4 }
town.roller = { speed = 3, day = { { 7, "road_in", "stand", "barrel" }, { 10, "well", "home" } } }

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
local pail, held = false, 0
play(8, 150, Vector3.new(-6900, 130, 4780), function()
	pail = pail or has("hh_villager_1", 1)
	if pail and has("hh_villager_1", 1) then held += 1 end
end)
check(held > 60, "the pail stays in the hand all the way: " .. held)
check(pail and has("hh_villager_1", 0), "the pail is carried and put down")
-- the pole lies in line with both, the barrel rolls on the ground
local poled, rolled, least = 0, {}, 1
play(7, 90, Vector3.new(-6900, 130, 4780), function()
	local a, b = people.bearer, people.bearer_2
	local ut, vt = a:FindFirstChild("UpperTorso"), b:FindFirstChild("UpperTorso")
	local pole = a:FindFirstChild("LifeProp") or b:FindFirstChild("LifeProp")
	if pole then
		check(not (a:FindFirstChild("LifeProp") and b:FindFirstChild("LifeProp")), "one pole for the two")
		local weld = pole:FindFirstChildOfClass("Weld")
		local cf, front, rear = weld.Part0.CFrame * weld.C0, weld.Part0, weld.Part0 == ut and vt or ut
		poled += 1
		least = math.min(least, cf.LookVector:Dot((front.Position - rear.Position).Unit))
	end
	local barrel = people.roller:FindFirstChild("LifeProp")
	if barrel then rolled[barrel:FindFirstChildOfClass("Weld").C0.UpVector.Y > 0] = true end
end)
check(poled > 50 and least > 0.95, ("the pole points from the one behind to the one in front: %d frames, %.2f"):format(poled, least))
check(rolled[true] and rolled[false], "the barrel turns over")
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
-- the fishing bay: four on one rope, the net comes up the sand, lies there made fast to its post and goes when nobody looks
for name, size in pairs({ PropHaulNet = { 4.4, 2.1, 6.3 }, PropHaulRope = { 0.1, 0.1, 4 }, PropHaulCoil = { 2, 0.2, 2.2 }, PropHaulPost = { 0.6, 3.3, 0.6 }, PropHaulTrail = { 3, 0.05, 4 }, PropHaulFish = { 1.3, 0.3, 0.2 }, PropStool = { 1.3, 1.4, 1.3 } }) do
	local p = Instance.new("MeshPart", folder)
	p.Name, p.Size, p.Transparency = name, Vector3.new(table.unpack(size)), 0
end
store:SetAttribute("Life_fishing_bay", true)
local bay = Data.towns.fishing_bay
for id in pairs(bay.people) do
	body(id, "LoreNpc")
	for _, n in ipairs({ "LeftFoot", "RightFoot" }) do
		local p = Instance.new("Part", people[id])
		p.Name, p.Size = n, Vector3.new(1, 0.4, 1)
	end
end
Show.start(function() end) -- opens the towns again, now with the bay
local sea = CFrame.Angles(0, math.rad(bay.haul.yaw), 0).LookVector
local function behind(p) return -(p - Vector3.new(bay.haul.x, p.Y, bay.haul.z)):Dot(sea) end -- studs inland of the knot's last place
local function hands()
	for _, id in ipairs(bay.haul.people) do
		local m = people[id]
		local root = m.PrimaryPart
		for side, k in pairs({ Left = -1, Right = 1 }) do
			m:FindFirstChild(side .. "Hand").CFrame = root.CFrame * CFrame.new(k * 0.5, 0.2, -1)
			m:FindFirstChild(side .. "Foot").CFrame = CFrame.new(root.Position - Vector3.new(0, 2.6, 0))
		end
	end
end
local function shownRope()
	local out = {}
	local f = workspace:FindFirstChild("LifeHaul")
	for _, p in ipairs(f and f:GetChildren() or {}) do
		if math.abs(p.Size.X - 0.1) < 0.01 and p.Transparency == 0 then table.insert(out, p) end
	end
	return out
end
local function chained(rope)
	local worst = 0
	for i = 2, #rope do
		local a = (rope[i - 1].CFrame * CFrame.new(0, 0, -rope[i - 1].Size.Z / 2)).Position
		worst = math.max(worst, (a - (rope[i].CFrame * CFrame.new(0, 0, rope[i].Size.Z / 2)).Position).Magnitude)
	end
	return worst
end
local function bag()
	for _, p in ipairs(workspace:FindFirstChild("LifeHaul"):GetChildren()) do if p.Size.X == 4.4 then return p end end
end
local at = Vector3.new(383, 8, -2616)
SEEN = true
play(7.45, 20, at, hands)
local early, rope = behind(bag().Position), shownRope()
check(bag().Transparency == 0 and early < -20, "the net starts out at sea: " .. early)
check(#rope >= 12 and chained(rope) < 0.05, ("one unbroken rope: %d pieces, gap %.2f"):format(#rope, chained(rope)))
play(8.7, 40, at, hands)
rope = shownRope()
check(behind(bag().Position) > -6, "the net is up the beach: " .. behind(bag().Position))
check(#rope >= 9 and chained(rope) < 0.05, "still one rope")
for _, id in ipairs(bay.haul.people) do check(Show.low(people[id]), id .. " is on the rope and stays posed from afar") end
Show.greet(people.bay_orc)
local pose, still = { N = { 0, 0, 0 } }, { N = { 0, 0, 0 } }
Show.pose(people.bay_orc, pose, 0, 0.1)
check(math.abs(pose.RS[1]) < 60, "no hand leaves the rope for a wave")
local sunk = Show.pose(people.bay_woman, still, 0, 0.1)
check(sunk > 0 and sunk <= 0.9, "the hips sink to the ground, not into it: " .. sunk)
play(10, 20, at, hands)
rope = shownRope()
check(bag().Transparency == 0 and #rope >= 5 and chained(rope) < 0.05 and behind(rope[#rope].Position) > 15, "made fast to the post when they have gone")
play(13.6, 5, at, hands)
check(bag().Transparency == 0, "it does not vanish before somebody's eyes")
SEEN = false
play(13.7, 2, at, hands)
check(bag().Transparency == 1 and #shownRope() == 0, "gone when nobody looks, the rope with it")
-- nothing to sit on by the nets: she brings a stool, and it stands on the ground
play(9, 6, at, hands)
local stool
for _, p in ipairs(people.bay_mender:GetChildren()) do if p:GetAttribute("Prop") == "stool" then stool = p end end
check(stool ~= nil, "a stool under the net mender")
local hip, on = people.bay_mender:FindFirstChildOfClass("Humanoid"), people.bay_mender:FindFirstChild("HumanoidRootPart")
check(math.abs(stool:FindFirstChildOfClass("Weld").C0.Position.Y + on.Size.Y / 2 + hip.HipHeight - 0.7) < 0.01, "its feet are on the ground")
play(13.8, 2, Vector3.new(0, 5, 0))
check(workspace:FindFirstChild("LifeHaul") == nil, "nothing of it is left far away")
-- the coin road at sunrise: the shutters are down until six and go up together, the mapmaker's by her own hand; the sweeper steps on
for name, size in pairs({ PropStreetBroom = { 1.7, 7, 0.4 }, PropShutterPole = { 0.2, 6.2, 0.4 }, PropTray = { 3.1, 0.6, 1.3 }, PropSlungCask = { 1.8, 2.6, 2.2 }, PropSlate = { 1.3, 1.4, 0.1 }, PropChalk = { 0.1, 0.4, 0.1 }, PropWatchStaff = { 0.9, 6.1, 0.2 }, PropClothRoll = { 2, 0.5, 0.5 } }) do
	local p = Instance.new("MeshPart", folder)
	p.Name, p.Size, p.Transparency = name, Vector3.new(table.unpack(size)), 0
end
store:SetAttribute("Life_auramvale", true)
local road = Data.towns.auramvale
for id in pairs(road.people) do body(id, "LoreNpc") end
local function lid(x, keeper)
	local p = Instance.new("Part", workspace)
	p.Size, p.CFrame = Vector3.new(6, 2.6, 0.2), CFrame.new(x, 50, 23198)
	p:SetAttribute("Open", 54)
	if keeper then p:SetAttribute("Keeper", keeper) end
	TAGGED("LifeShutter", p)
	return p, p.CFrame
end
local shop, shopOpen = lid(-17667)
local hers, hersOpen = lid(-17642, "au_mapmaker")
Show.start(function() end)
local corner = Vector3.new(-17650, 46, 23215)
local function shut(p, open) return math.deg(math.acos(math.clamp(p.CFrame.UpVector:Dot(open.UpVector), -1, 1))) end
play(5.5, 12, corner)
check(shut(shop, shopOpen) > 50 and shut(hers, hersOpen) > 50, ("shut before sunrise: %.0f %.0f"):format(shut(shop, shopOpen), shut(hers, hersOpen)))
local out, back, broom = -9, 9, false
play(10.7, 3, corner)
play(10.72, 40, corner, function()
	local p = people.au_sweeper.PrimaryPart.Position
	for _, s in ipairs(require(store:FindFirstChild("LifeMaps")).auramvale.spots) do
		if s.id == "sweep" then
			local on = CFrame.Angles(0, math.rad(s.yaw), 0).LookVector:Dot(p - Vector3.new(s.x, p.Y, s.z))
			out, back = math.max(out, on), math.min(back, on)
		end
	end
	broom = broom or has("au_sweeper", 1)
end)
check(broom and out > 1.4 and out < 1.8 and back > -0.1, ("sweeping, two steps on and two back: %.2f to %.2f"):format(back, out))
local pole, half, straight, z0, z1 = false, false, 0, 1e6, -1e6
play(6, 75, corner, function()
	local m = people.au_mapmaker
	if has("au_mapmaker", 1) then
		pole = true
		for side, k in pairs({ Left = 0.1, Right = -0.1 }) do
			m:FindFirstChild(side .. "Hand").CFrame = m.PrimaryPart.CFrame * CFrame.new(k, 0.5 + k * 7, -1.2)
		end
		local prop = m:FindFirstChild("LifeProp")
		local weld = prop:FindFirstChildOfClass("Weld")
		local up = (weld.Part0.CFrame * weld.C0).UpVector
		straight = math.max(straight, up:Dot((m:FindFirstChild("LeftHand").Position - m:FindFirstChild("RightHand").Position).Unit))
	end
	local a = shut(hers, hersOpen)
	half = half or (a > 15 and a < 45)
	if a > 1 and a < 53 and m.PrimaryPart.Position.X > -17645 then
		z0, z1 = math.min(z0, m.PrimaryPart.Position.Z), math.max(z1, m.PrimaryPart.Position.Z)
	end
end)
check(pole and half and straight > 0.999, "she pushes it up with the pole in both hands: " .. tostring(pole) .. " " .. tostring(half) .. " " .. straight)
check(z1 - z0 > 1.3 and z1 - z0 < 1.5, ("two steps back while it swings out: %.2f"):format(z1 - z0))
check(shut(hers, hersOpen) < 0.5 and shut(shop, shopOpen) < 0.5, ("all open after sunrise: %.1f %.1f"):format(shut(shop, shopOpen), shut(hers, hersOpen)))
play(6.35, 6, corner)
check(has("au_mapmaker", 0), "the pole is put away")
local loaf, cask, staff = false, false, false
play(6.4, 120, corner, function()
	loaf, cask, staff = loaf or has("au_baker", 1), cask or has("au_cask_1", 2) or has("au_cask_2", 2), staff or has("au_watch_2", 1)
end)
check(loaf and cask and staff, "tray, cask and staff are carried: " .. tostring(loaf) .. tostring(cask) .. tostring(staff))
play(20.2, 12, corner)
check(shut(shop, shopOpen) > 50 and shut(hers, hersOpen) > 50, ("shut at night: %.0f %.0f"):format(shut(shop, shopOpen), shut(hers, hersOpen)))
-- paused for measuring: nothing moves
store:SetAttribute("LifePaused", true)
local was = people.hh_carrier.PrimaryPart.Position
play(8.1, 5, Vector3.new(-6900, 130, 4780))
check((people.hh_carrier.PrimaryPart.Position - was).Magnitude < 0.01, "nothing moves while paused")
store:SetAttribute("LifePaused", nil)
print(("nodded %d, at the hearth %d, chimneys %d then %d, sparks %d, straw %d"):format(n, near, before, smoking(), EMITTED.sparks or 0, EMITTED.straw or 0))
print(fails == 0 and "SHOW OK" or "SHOW FAILS: " .. fails)

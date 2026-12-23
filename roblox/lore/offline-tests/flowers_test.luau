-- The woman with the flowers on this client: her day from the end of the Brewham road to the statue and back. The basket in the hand on the way, the hands on what they
-- hold, on both knees and up again, the skirt for bent knees and the calm mouth only then, everything put away at night.
local store = game:GetService("ReplicatedStorage")
local get = function(n) return require(store:FindFirstChild(n)) end
local Show, Data, Time, Acts, Hands, Anims, Maps = get("LifeShow"), get("LifeData"), get("WorldTime"), get("LifeActs"), get("LifeHands"), get("WeaponAnims"), get("LifeMaps")
local fails = 0
local function check(ok, msg) if not ok then fails += 1 print("FAIL: " .. msg) end end
store:SetAttribute("WT_Epoch", 0)
local folder = Instance.new("Folder", store)
folder.Name = "LifePropModels"
for _, d in pairs(get("LifeProps")) do if d.model and not folder:FindFirstChild(d.model) then Instance.new("MeshPart", folder).Name = d.model end end

local HEIGHT = { ow_flowers = 0.98 }
local people, bad = {}, {}
TAGS.LoreNpc, TAGS.LifeMover, TAGS.LifeWork = {}, {}, {}
-- a blocky R15 body, h times as tall as the plain one
local function body(id, h)
	local m = Instance.new("Model", workspace)
	m.Name = id
	m:SetAttribute("SpawnId", id)
	local function part(name, size)
		local p = Instance.new("Part", m)
		p.Name, p.Size = name, size * h
		m.PrimaryPart = m.PrimaryPart or p
		return p
	end
	part("HumanoidRootPart", Vector3.new(2, 2, 1))
	local function joint(name, on, size, c0, c1)
		local j = Instance.new("Motor6D", part(name, size))
		j.Name, j.C0, j.C1, j.Part0 = on, CFrame.new(c0 * h), CFrame.new(c1 * h), nil
	end
	joint("LowerTorso", "Root", Vector3.new(2, 0.4, 1), Vector3.new(0, -1, 0), Vector3.new(0, -0.2, 0))
	joint("UpperTorso", "Waist", Vector3.new(2, 1.6, 1), Vector3.new(0, 0.2, 0), Vector3.new(0, -0.8, 0))
	for side, s in pairs({ Right = 1, Left = -1 }) do
		joint(side .. "UpperArm", side .. "Shoulder", Vector3.new(1, 1.17, 1), Vector3.new(s, 0.563, 0), Vector3.new(-0.5 * s, 0.394, 0))
		joint(side .. "LowerArm", side .. "Elbow", Vector3.new(1, 1.05, 1), Vector3.new(0, -0.334, 0), Vector3.new(0, 0.259, 0))
		joint(side .. "Hand", side .. "Wrist", Vector3.new(1, 0.3, 1), Vector3.new(0, -0.501, 0), Vector3.new(0, 0.125, 0))
		part(side .. "Foot", Vector3.new(1, 0.3, 1))
	end
	Instance.new("Humanoid", m).HipHeight = 2 * h
	table.insert(TAGS.LoreNpc, m)
	people[id] = m
end

local function after(j, transform) return j.C0 * transform * j.C1:Inverse() end
-- where a hand is once the pose is on the joints
local function handAt(m, root, pose, drop, side)
	local cf = root * CFrame.new(0, -drop, 0)
	for _, key in ipairs({ "R", "W", side .. "S", side .. "E", side .. "W" }) do
		local name = Anims.Joints[key]
		local j = m:FindFirstChild(name[1]):FindFirstChild(name[2])
		cf *= after(j, pose[key] and Anims.toJoint(j, pose[key]) or CFrame.identity)
	end
	return cf.Position
end

local id = "ow_flowers"
body(id, 0.98)
local m = people[id]
m:SetAttribute("LifeId", id)
m:SetAttribute("CalmMouth", true)
local function mouth(calm)
	local d = Instance.new("Decal", m)
	d.Transparency = calm and 1 or 0
	d:SetAttribute("Calm", calm)
	return d
end
local smile, calm = mouth(false), mouth(true)
local function skirt(cut)
	local d = Instance.new("Model", m)
	d:SetAttribute("Cut", cut)
	local p = Instance.new("Part", d)
	p.Transparency = cut == "" and 0 or 1
	return p
end
local long, bent = skirt(""), skirt("Kneel")
local function props() local out = {} for _, p in ipairs(m:GetChildren()) do if p.Name == "LifeProp" then table.insert(out, p:GetAttribute("Prop")) end end table.sort(out) return table.concat(out, " ") end
store:SetAttribute("Life_war_wood", true)
get("LifeShow").start(function() end)

local Path = get("LifePath")
local town, map = Data.towns.war_wood, Maps.war_wood
local mover = Path.compile(Path.graph(map), town.people, { cycle = Time.CycleSeconds, posFromClock = Time.posFromClock }, {})[id]
local seen, worst, jump, last = {}, 0, 0, {}
local function live(hour, seconds, each)
	NOW = Time.CycleSeconds + Time.posFromClock(hour)
	for i = 1, math.floor(seconds / 0.05) do
		NOW += 0.05
		local w = Path.at(mover, 1, NOW - Time.CycleSeconds)
		workspace.CurrentCamera.CFrame = CFrame.new(w.x, w.y + 6, w.z + 15)
		FRAME(0.05)
		local pose = { N = { 0, 0, 0 } }
		local drop = Show.pose(m, pose, 0, 0.05)
		if each then each(i * 0.05, pose, drop) end
	end
end
check(#Path.problems({ [id] = mover }) == 0, table.concat(Path.problems({ [id] = mover }), "; "))
-- when is she where
local cameAt, wentAt, homeAt, lastAct
for s = 0, Time.CycleSeconds - 1 do
	local w = Path.at(mover, 1, s)
	local act = if w.moving then "walk " .. (w.carry or "-") else w.act
	if act ~= lastAct then print(string.format("  %6.1f h  %s", Time.clockFromPos and Time.clockFromPos(s) or s / 225 + 6, act)) lastAct = act end
end
local function work(actName)
	local act = Acts[actName]
	return function(t, pose, drop)
		local w = Path.at(mover, 1, NOW - Time.CycleSeconds)
		if w.moving or not w.since or w.since < 3 or w.act ~= actName then return end
		local sum, _, on = Hands.clock(act, w.since, w.left)
		if not on then return end
		local now, spot = Hands.at(act, sum), CFrame.new(w.x, w.y, w.z) * CFrame.Angles(0, math.atan2(-w.dx, -w.dz), 0)
		for side, target in pairs({ R = now.R, L = now.L }) do
			worst = math.max(worst, (handAt(m, m.PrimaryPart.CFrame, pose, drop, side) - spot * target).Magnitude)
			local elbow = handAt(m, m.PrimaryPart.CFrame, { R = pose.R, W = pose.W, [side .. "S"] = pose[side .. "S"] }, drop, side)
			if last[side] then jump = math.max(jump, (elbow - last[side]).Magnitude / 0.05) end
			last[side] = elbow
		end
		seen[actName .. ": " .. props()] = true
	end
end
live(6.62, 70, work("tie_ribbon"))
print(string.format("ribbon: hands %.2f off at most, arm %.1f studs/s", worst, jump))
check(worst < 0.55 and worst > 0, "ribbon: hands off by " .. worst) check(jump < 26, "ribbon: jerks " .. jump)
live(8, 5) check(props() == "flowers", "on the way with: " .. props()) check(long.Transparency == 0 and smile.Transparency == 0, "walks in the long skirt, smiling")
worst, jump, last = 0, 0, {}
local arrive = 0
for s = Time.posFromClock(7.1), Time.posFromClock(12) do local w = Path.at(mover, 1, s) if not w.moving and w.act == "lay_flowers" then arrive = s break end end
NOW = 0
live(Time.clockFromPos and Time.clockFromPos(arrive) or arrive / 225 + 6, 40, work("lay_flowers"))
print(string.format("flowers: hands %.2f off at most, arm %.1f studs/s", worst, jump), props())
check(worst < 0.55 and worst > 0, "flowers: hands off by " .. worst) check(jump < 26, "flowers: jerks " .. jump)
check(long.Transparency == 1 and bent.Transparency == 0, "the other cut of the skirt on her knees")
check(calm.Transparency == 0 and smile.Transparency == 1, "no smile at the grave")
live(10.5, 12) check(props() == "empty_basket", "stands with: " .. props()) check(long.Transparency == 0 and bent.Transparency == 1, "the long skirt again") check(calm.Transparency == 0, "still calm")
live(12.8, 12) check(props() == "flowers_bare", "home with: " .. props()) check(smile.Transparency == 0, "smiles again")
live(22, 4) check(Path.at(mover, 1, Time.posFromClock(22)).inside, "home at night")
for k in pairs(seen) do print("  " .. k) end
print(fails == 0 and "FLOWERS OK" or fails .. " FAILED")

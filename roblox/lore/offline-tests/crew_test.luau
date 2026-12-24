-- The timber river on this client: every hand on its tool, on small and tall bodies; the trunk, the peeled log, the raft and the mark follow the work.
local store = game:GetService("ReplicatedStorage")
local get = function(n) return require(store:FindFirstChild(n)) end
local Show, Data, Time, Acts, Hands, Anims, Maps, Path = get("LifeShow"), get("LifeData"), get("WorldTime"), get("LifeActs"), get("LifeHands"), get("WeaponAnims"), get("LifeMaps"), get("LifePath")
local fails = 0
local function check(ok, msg) if not ok then fails += 1 print("FAIL: " .. msg) end end
store:SetAttribute("WT_Epoch", 0)
store:SetAttribute("Life_timber_river", true)
local folder = Instance.new("Folder", store)
folder.Name = "LifePropModels"
for _, n in ipairs({ "PropCrossSaw", "PropBarkIron", "PropHookPole", "PropRaftPole", "PropMarkHammer", "PropCampLadle", "PropCampBowl", "PropBarkStrip", "PropLogMark", "PropCookPot", "PropBowl" }) do Instance.new("MeshPart", folder).Name = n end

local HEIGHT = { ti_sawyer_1 = 1.14, ti_sawyer_2 = 1, ti_barker = 0.8, ti_roller = 1.08, ti_raftsman = 1.05, ti_cook = 1, ti_forewoman = 1 }
local people, bad = {}, {}
TAGS.LoreNpc, TAGS.LifeMover, TAGS.LifeWork = {}, {}, {}
-- a blocky R15 body, h times as tall as the plain one
local function body(id, h)
	local m = Instance.new("Model", workspace)
	m.Name = id
	m:SetAttribute("LifeId", id)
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
for id in pairs(Data.towns.timber_river.people) do body(id, HEIGHT[id]) end
local work = Maps.timber_river.work
local v = function(p) return Vector3.new(p[1], p[2], p[3]) end
local function thing(id, at)
	local m = Instance.new("Model", workspace)
	m:SetAttribute("LifeId", id)
	m.PrimaryPart = Instance.new("Part", m)
	m.PrimaryPart.CFrame = at
	table.insert(TAGS.LifeWork, m)
	return m
end
local log, bare, raft = thing("timber.log", CFrame.new(v(work.roll[1]))), thing("timber.peel_log", CFrame.new(-7884, 103.4, -4306)), thing("timber.raft", CFrame.new(v(work.raft[1])))
for _, n in ipairs({ "LifeShow" }) do get(n).start(function() end) end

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

local worst, seen, jumps = {}, {}, {}
local function play(from, seconds, step, each)
	NOW = Time.CycleSeconds + Time.posFromClock(from)
	local last = {}
	for i = 1, math.floor(seconds / step) do
		NOW += step
		workspace.CurrentCamera.CFrame = CFrame.new(-7840, 130, -4340)
		FRAME(step)
		for id, m in pairs(people) do
			local pose = { N = { 0, 0, 0 } }
			local drop = Show.pose(m, pose, 0, step)
			for joint, a in pairs(pose) do check(a[1] == a[1] and a[2] == a[2] and math.abs(a[1]) < 250, id .. " " .. joint .. " pose") end
			local where = m.PrimaryPart.CFrame
			if last[id] and i > 40 then
				local d = (where.Position - last[id]).Magnitude / step
				jumps[id] = math.max(jumps[id] or 0, d)
			end
			last[id] = where.Position
			if each then each(id, m, pose, drop) end
		end
	end
end

local movers = Path.compile(Path.graph(Maps.timber_river), Data.towns.timber_river.people, { cycle = Time.CycleSeconds, posFromClock = Time.posFromClock })
local function clockAt(t) local s = Time.state(t) return s.cycle, s.pos end
local SPOTACT = { ti_sawyer_1 = "saw_near", ti_sawyer_2 = "saw_far", ti_barker = "peel_bark", ti_roller = "roll_log", ti_cook = "stir_pot", ti_forewoman = "stamp_log" }
local rolled, wet, turned, prev = 0, 0, 0, log.PrimaryPart.CFrame.Position
play(8, 60, 0.05, function(id, m, pose, drop)
	local w = Path.now(movers[id], NOW, clockAt)
	local act = Acts[SPOTACT[id] or ""]
	if not act or w.moving or w.act ~= SPOTACT[id] then return end
	local t = act.together and NOW % act.every or Hands.clock(act, w.since, w.left)
	if act.after and not select(3, Hands.clock(act, w.since, w.left)) then return end
	seen[id] = (seen[id] or 0) + 1
	if seen[id] < 60 then return end
	local spot = CFrame.lookAt(Vector3.new(w.x, w.y, w.z), Vector3.new(w.x + w.dx, w.y, w.z + w.dz))
	local now = Hands.at(act, t)
	for side, target in pairs({ R = now.R, L = now.L }) do
		local miss = (handAt(m, m.PrimaryPart.CFrame, pose, drop, side) - spot * target).Magnitude
		if miss > (worst[id .. side] and worst[id .. side][1] or 0) then worst[id .. side] = { miss, t } end
	end
end)
for k, a in pairs(worst) do print(k, string.format("%.2f at %.1f", a[1], a[2])) check(a[1] < 0.55, k .. " lets go: " .. a[1]) end
for id, d in pairs(jumps) do print(id, string.format("%.1f studs/s", d)) check(d < 7.5, id .. " jumps: " .. d) end
print("trunk", log.PrimaryPart.CFrame.Position.X, "emitted", EMITTED.splash, EMITTED.dust, EMITTED.steam)
local pot, fire = workspace:FindFirstChild("cook_pot"), Vector3.new(-7760.1, 106.4, -4340.4) -- the map's campfire
check(pot and ((pot.CFrame.Position - fire) * Vector3.new(1, 0, 1)).Magnitude < 0.3, "the pot over the fire")
-- the raft goes down and comes back, he stands on it all the while
local far, off, home = 0, 0, v(work.raft[1])
jumps = {}
play(6.5, 1100, 0.2, function(id, m)
	if id ~= "ti_raftsman" then return end
	local r = raft.PrimaryPart.CFrame.Position
	local d = (r - home).Magnitude
	far = math.max(far, d)
	if d > 1 then off = math.max(off, ((m.PrimaryPart.CFrame.Position - r) * Vector3.new(1, 0, 1)).Magnitude) end
end)
print("raft", far, off, (raft.PrimaryPart.CFrame.Position - home).Magnitude)
for id, d in pairs(jumps) do print(id, string.format("%.1f studs/s", d)) check(d < 7.5, id .. " jumps on a long day: " .. d) end
check(far > 250 and off < 15, "the raft with its raftsman")
print(fails == 0 and "CREW OK" or fails .. " FAILED")

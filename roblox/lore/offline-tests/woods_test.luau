-- The people of the woods and fields on this client: no day plan, only a post (LifeData.standing). Every hand on its tool, on small and tall bodies;
-- no arm that jumps; the tool in the world only while they work; straw, soot and smoke.
local store = game:GetService("ReplicatedStorage")
local get = function(n) return require(store:FindFirstChild(n)) end
local Show, Data, Time, Acts, Hands, Anims, Maps = get("LifeShow"), get("LifeData"), get("WorldTime"), get("LifeActs"), get("LifeHands"), get("WeaponAnims"), get("LifeMaps")
local fails = 0
local function check(ok, msg) if not ok then fails += 1 print("FAIL: " .. msg) end end
store:SetAttribute("WT_Epoch", 0)
local folder = Instance.new("Folder", store)
folder.Name = "LifePropModels"
for _, d in pairs(get("LifeProps")) do if d.model and not folder:FindFirstChild(d.model) then Instance.new("MeshPart", folder).Name = d.model end end

local HEIGHT = { wo_warner = 0.92, fi_loader = 1.07, ww_stacker = 0.8, ww_raker = 1.08 }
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

-- who, the spot, the act, the things in hand, what flies
local WHO = {
	{ "wo_warner", "wood_six", "old_woman", "warn_off", 10 }, { "fi_shepherd", "fields", "shepherd", "lean_crook", 10 },
	{ "fi_binder", "fields", "harvest_binder", "bind_sheaf", 10, "straw" }, { "fi_loader", "fields", "harvest_loader", "load_sheaf", 10, "straw" },
	{ "ww_stacker", "working_wood", "burner_stack", "stack_wood", 10 }, { "ww_watcher", "working_wood", "burner_watch", "lay_turf", 10 },
	{ "ww_raker", "working_wood", "burner_rake", "rake_coal", 10, "soot" }, { "ww_beekeeper", "working_wood", "beekeeper", "tend_hives", 10, "steam" },
}
local function props(m) local n = 0 for _, p in ipairs(m:GetChildren()) do if p.Name == "LifeProp" then n += 1 end end return n end
for _, row in ipairs(WHO) do
	local at
	for _, s in ipairs(Maps[row[2]].spots) do if s.id == row[3] then at = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, math.rad(s.yaw), 0) end end
	check(at, row[3] .. " is on the map")
	local h = HEIGHT[row[1]] or 1
	body(row[1], h)
	people[row[1]].PrimaryPart.CFrame = at * CFrame.new(0, 3 * h, 0)
end
get("LifeShow").start(function() end)

for _, row in ipairs(WHO) do
	local id, act = row[1], Acts[row[4]]
	local m = people[id]
	local spot = m.PrimaryPart.CFrame * CFrame.new(0, -3 * (HEIGHT[id] or 1), 0)
	NOW = Time.CycleSeconds + Time.posFromClock(row[5])
	workspace.CurrentCamera.CFrame = m.PrimaryPart.CFrame
	local before = row[6] and (EMITTED[row[6]] or 0)
	local miss, jump, last, drift = 0, 0, {}, 0
	for i = 1, math.floor((act.every * 2 + 4) / 0.05) do
		NOW += 0.05
		FRAME(0.05)
		local pose = { N = { 0, 0, 0 } }
		local drop = Show.pose(m, pose, 0, 0.05)
		if i > 60 then
			local now = Hands.at(act, (Hands.clock(act, Time.serverNow() + #m.Name * 1.7)))
			for side, target in pairs({ R = now.R, L = now.L }) do
				local at = handAt(m, m.PrimaryPart.CFrame, pose, drop, side)
				miss = math.max(miss, (at - spot * target).Magnitude)
			end
			for side in pairs({ R = 1, L = 1 }) do -- the elbow, not the angles: a hand may turn round itself
				local elbow = handAt(m, m.PrimaryPart.CFrame, { R = pose.R, W = pose.W, [side .. "S"] = pose[side .. "S"] }, drop, side)
				if last[side] then jump = math.max(jump, (elbow - last[side]).Magnitude / 0.05) end
				last[side] = elbow
			end
		end
	end
	print(string.format("%-13s hands %.2f off at most, arm %.1f studs/s, drop, things %d", id, miss, jump, props(m)))
	check(miss < 0.55, id .. " lets go: " .. miss)
	check(jump < 26, id .. " jerks: " .. jump)
	check(props(m) == (if id == "wo_warner" then 3 else 1), id .. " holds " .. props(m))
	if row[6] then check((EMITTED[row[6]] or 0) > before, id .. ": no " .. row[6]) end
end
-- at night the fields are empty-handed, and the mound is still watched
NOW = Time.CycleSeconds + Time.posFromClock(1)
for _ = 1, 80 do NOW += 0.05 FRAME(0.05) for id, m in pairs(people) do Show.pose(m, { N = { 0, 0, 0 } }, 0, 0.05) end end
check(props(people.fi_loader) == 0 and props(people.ww_raker) == 0, "tools away at night")
check(props(people.wo_warner) == 3, -- the stick and the two bundles of strips on it
	 "she is there at every hour")
-- uneven rounds: time never jumps but at the end of a round, and nobody starts a round that does not fit in
for name, act in pairs({ bind = Acts.bind_sheaf, stack = Acts.stack_wood }) do
	local lengths, before, begun, start = {}, 0, 0, 0
	for i = 1, 4000 do
		local since = i * 0.05
		local t, n, busy = Hands.clock(act, since)
		check(busy and t >= 0 and t <= act.every, name .. " leaves its round")
		if n ~= begun then
			check(before > act.every - 0.11 and t < 0.06, name .. " cuts a round short")
			lengths[string.format("%.1f", since - start)] = true
			begun, start = n, since
		else
			check(t >= before and t - before < 0.051, name .. " jumps")
		end
		before = t
	end
	local kinds = 0
	for _ in pairs(lengths) do kinds += 1 end
	check(kinds >= 4, name .. " keeps even time")
	check(not select(3, Hands.clock(act, 0, 5)), name .. " starts a round it cannot finish")
end
print(fails == 0 and "WOODS OK" or fails .. " FAILED")

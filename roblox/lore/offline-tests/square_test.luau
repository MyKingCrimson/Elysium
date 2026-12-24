-- Astorre's square on this client: every hand on its tool, on small and tall bodies; the customers beside the ones who serve them; the hourglass stays in its post.
local store = game:GetService("ReplicatedStorage")
local get = function(n) return require(store:FindFirstChild(n)) end
local Show, Data, Time, Acts, Hands, Anims, Maps, Path = get("LifeShow"), get("LifeData"), get("WorldTime"), get("LifeActs"), get("LifeHands"), get("WeaponAnims"), get("LifeMaps"), get("LifePath")
local fails = 0
local function check(ok, msg) if not ok then fails += 1 print("FAIL: " .. msg) end end
store:SetAttribute("WT_Epoch", 0)
store:SetAttribute("Life_astorre", true)
local folder = Instance.new("Folder", store)
folder.Name = "LifePropModels"
for _, d in pairs(get("LifeProps")) do if d.model and not folder:FindFirstChild(d.model) then Instance.new("MeshPart", folder).Name = d.model end end

local HEIGHT = { as_fitter = 0.8, as_warden = 0.8, as_aesir = 1.06, as_clothseller = 1.08 }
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
for id in pairs(Data.towns.astorre.people) do body(id, HEIGHT[id] or 1) end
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

local worst, jumps = {}, {}
local EYE = CFrame.new(-2420, 60, 23860)
local function play(from, seconds, step, each)
	NOW = Time.CycleSeconds + Time.posFromClock(from)
	local last = {}
	for i = 1, math.floor(seconds / step) do
		NOW += step
		workspace.CurrentCamera.CFrame = EYE
		FRAME(step)
		for id, m in pairs(people) do
			local pose = { N = { 0, 0, 0 } }
			local drop = Show.pose(m, pose, 0, step)
			for joint, a in pairs(pose) do check(a[1] == a[1] and a[2] == a[2] and math.abs(a[1]) < 250, id .. " " .. joint .. " pose") end
			local where = m.PrimaryPart.CFrame
			-- over five frames: somebody at rest is looked at a few times a second, so the first step of a walk comes in one piece
			if i % 5 == 0 then
				if last[id] and i > 40 then jumps[id] = math.max(jumps[id] or 0, (where.Position - last[id]).Magnitude / (5 * step)) end
				last[id] = where.Position
			end
			if each then each(id, m, pose, drop) end
		end
	end
end

local movers = Path.compile(Path.graph(Maps.astorre), Data.towns.astorre.people, { cycle = Time.CycleSeconds, posFromClock = Time.posFromClock })
local function clockAt(t) local s = Time.state(t) return s.cycle, s.pos end
local WORKS = { "weigh_iron", "fit_shoulder", "be_fitted", "sell_lift", "wash_gold", "ring_bell", "show_cloth", "feel_cloth", "turn_glass" }
local doing, slots = {}, {}
local function hold(id, m, pose, drop)
	local w = Path.now(movers[id], NOW, clockAt)
	local act = Acts[w.act]
	if w.moving or not table.find(WORKS, w.act) then doing[id] = nil return end
	local t, _, busy = NOW % act.every, 0, true
	if not act.together then t, _, busy = Hands.clock(act, w.since, w.left) end
	if not busy then doing[id] = nil return end
	doing[id] = (doing[id] or 0) + 1
	if doing[id] < 60 then return end
	local spot = CFrame.lookAt(Vector3.new(w.x, w.y, w.z), Vector3.new(w.x + w.dx, w.y, w.z + w.dz))
	local now = Hands.at(act, t)
	for side, target in pairs({ R = now.R, L = now.L }) do
		local miss = (handAt(m, m.PrimaryPart.CFrame, pose, drop, side) - spot * target).Magnitude
		local key = w.act .. " " .. side
		if miss > (worst[key] and worst[key][1] or 0) then worst[key] = { miss, t } end
	end
	local n = 0
	for _, p in ipairs(m:GetChildren()) do if p.Name == "LifeProp" then n += 1 end end
	slots[w.act] = n
end
for _, hour in ipairs({ 6.4, 7, 9.15, 10, 14.6 }) do
	play(hour, 60, 0.05, hold)
end
for k, a in pairs(worst) do print(k, string.format("%.2f at %.1f", a[1], a[2])) check(a[1] < 0.55, k .. " lets go: " .. a[1]) end
for id, d in pairs(jumps) do print(id, string.format("%.1f studs/s", d)) check(d < 7.5, id .. " jumps: " .. d) end
for act, want in pairs({ weigh_iron = 5, fit_shoulder = 2, be_fitted = 0, sell_lift = 2, wash_gold = 2, ring_bell = 1, show_cloth = 7, feel_cloth = 0, turn_glass = 1 }) do
	check(worst[act .. " R"], "nobody does " .. act)
	check(slots[act] == want, act .. " holds " .. tostring(slots[act]) .. " things, not " .. want)
end
EYE = CFrame.new(-2470, 50, 23890) -- the washer is up the golden street
play(6.4, 12, 0.05)
check((EMITTED.suds or 0) > 0, "suds")

-- who serves and who is served: the shoulder and the edge of the cloth are where the other one stands
play(10, 2, 0.05)
local function local_(a, b) return people[a].PrimaryPart.CFrame:PointToObjectSpace(people[b].PrimaryPart.CFrame.Position) end
local arm, edge = local_("as_fitter", "as_aesir"), local_("as_clothseller", "as_buyer")
print(string.format("aesir %.2f %.2f, buyer %.2f %.2f", arm.X, arm.Z, edge.X, edge.Z))
check((arm * Vector3.new(1, 0, 1) - Vector3.new(-2.39, 0, -3.35)).Magnitude < 0.4, "the Aesir at the fitter's hands")
check((edge * Vector3.new(1, 0, 1) - Vector3.new(3.55, 0, -1.75)).Magnitude < 0.4, "the customer at the cloth")

-- the hourglass stands in its post also while the warden is away
play(8.7, 3, 0.05)
local glass, post = workspace:FindFirstChild("square_glass"), workspace:FindFirstChild("glass_post")
local where
for _, s in ipairs(Maps.astorre.spots) do if s.id == "warden_post" then where = Vector3.new(s.x, s.y, s.z) end end
check(glass and post and (glass.CFrame.Position - where).Magnitude < 4 and math.abs(glass.CFrame.Position.Y - where.Y - 2.55) < 0.1, "the glass in its post")
local before = glass.CFrame
play(9.4, 90, 0.05)
check((glass.CFrame.UpVector - before.UpVector).Magnitude < 2.1 and (glass.CFrame.Position - before.Position).Magnitude < 0.05, "the glass turned in its place")
check(#folder:GetChildren() > 0 and select(2, pcall(function() local n = 0 for _, p in ipairs(workspace:GetChildren()) do if p.Name == "square_glass" then n += 1 end end return n end)) == 1, "one glass")
print(fails == 0 and "SQUARE OK" or fails .. " FAILED")

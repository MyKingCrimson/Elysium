-- The client side with daily life put to sleep (tools/life/life_switch.lua): everybody keeps still and nothing errors
local store = game:GetService("ReplicatedStorage")
local Show = require(store:FindFirstChild("LifeShow"))
store:SetAttribute("WT_Epoch", 0)
TAGS.LoreNpc, TAGS.LifeMover = {}, {}
local all = {}
for _, id in ipairs({ "smith", "sc_villager" }) do
	local m = Instance.new("Model", workspace)
	m.Name = id
	m:SetAttribute("SpawnId", id)
	m:SetAttribute("Act", id == "sc_villager" and "talk" or nil)
	for _, n in ipairs({ "HumanoidRootPart", "UpperTorso", "LeftHand", "RightHand" }) do
		local p = Instance.new("Part", m)
		p.Name, p.Size = n, Vector3.new(2, 2, 1)
		m.PrimaryPart = m.PrimaryPart or p
	end
	Instance.new("Humanoid", m).HipHeight = 2
	table.insert(TAGS.LoreNpc, m)
	table.insert(all, m)
end
Show.start(function() end)
workspace.CurrentCamera.CFrame = CFrame.new(0, 5, 5)
for i = 1, 200 do
	NOW += 0.1
	FRAME(0.1)
	for _, m in ipairs(all) do
		if i == 60 then Show.greet(m) end
		local pose = {}
		Show.pose(m, pose, 0, 0.1)
		for joint, a in pairs(pose) do
			assert(math.abs(a[1]) + math.abs(a[2]) + math.abs(a[3]) < 0.01, m.Name .. " still moves: " .. joint)
		end
	end
end
print("ASLEEP OK")

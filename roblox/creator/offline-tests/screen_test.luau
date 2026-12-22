-- Opens the real creator over the Roblox stand-ins, presses everything in it, and closes it again.
local storage = game:GetService("ReplicatedStorage")
local RB, RACES, UI, HAIR = require(storage.RaceBodies or storage:FindFirstChild("RaceBodies")), require(storage:FindFirstChild("RaceData")), require(storage:FindFirstChild("ElysiumUI")), require(storage:FindFirstChild("HairData"))
local Creator = require(storage:FindFirstChild("CharacterCreator"))
require(storage:FindFirstChild("QualityService"))
settle()

-- the bodies the server would build: a plain R15 of the right joints
local BODY = {
	{ "HumanoidRootPart", nil, 0, 3 }, { "LowerTorso", "HumanoidRootPart", 0, 2.2, "Root" }, { "UpperTorso", "LowerTorso", 0, 3.2, "Waist" }, { "Head", "UpperTorso", 0, 4.6, "Neck" },
	{ "LeftUpperArm", "UpperTorso", -1.5, 3.4, "LeftShoulder" }, { "LeftLowerArm", "LeftUpperArm", -1.5, 2.6, "LeftElbow" }, { "LeftHand", "LeftLowerArm", -1.5, 2, "LeftWrist" },
	{ "RightUpperArm", "UpperTorso", 1.5, 3.4, "RightShoulder" }, { "RightLowerArm", "RightUpperArm", 1.5, 2.6, "RightElbow" }, { "RightHand", "RightLowerArm", 1.5, 2, "RightWrist" },
	{ "LeftUpperLeg", "LowerTorso", -0.5, 1.6, "LeftHip" }, { "LeftLowerLeg", "LeftUpperLeg", -0.5, 0.9, "LeftKnee" }, { "LeftFoot", "LeftLowerLeg", -0.5, 0.2, "LeftAnkle" },
	{ "RightUpperLeg", "LowerTorso", 0.5, 1.6, "RightHip" }, { "RightLowerLeg", "RightUpperLeg", 0.5, 0.9, "RightKnee" }, { "RightFoot", "RightLowerLeg", 0.5, 0.2, "RightAnkle" },
}
local rigs = Instance.new("Folder")
rigs.Name = "RaceBodyRigs"
for _, id in ipairs(RACES.Order) do
	local h = RB.get(id).scale.Height
	local rig = Instance.new("Model", rigs)
	rig.Name = id
	Instance.new("Humanoid", rig)
	for _, b in ipairs(BODY) do
		local p = Instance.new("MeshPart", rig)
		p.Name, p.Size, p.CFrame = b[1], b[1] == "Head" and Vector3.new(1.2, 1.2, 1.2) or Vector3.new(1, 0.8, 1), CFrame.new(b[3], b[4] * h, 0)
		if b[1] == "HumanoidRootPart" then p.Transparency = 1 end
		if b[2] then
			local m = Instance.new("Motor6D", p)
			m.Name, m.Part0, m.Part1 = b[5], rig:FindFirstChild(b[2]), p
			m.C0 = m.Part0.CFrame:Inverse() * p.CFrame
		end
	end
end

local roll = Instance.new("RemoteFunction", storage)
roll.Name = "FaceRollRemote"
local left = 5
rawset(roll, "InvokeServer", function(_, what)
	if what == "Reroll" then left -= 1 return "Lotus", left end
	return "Keen", left
end)

local gui = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
local run = game:GetService("RunService")
local actions = game:GetService("ContextActionService")
local function frames(n) for _ = 1, n do run.RenderStepped:Fire(1 / 60) end settle() end
local function button(root, name)
	local b = assert(root:FindFirstChild(name, true), "no button " .. name)
	return b
end
local function press(root, name) button(root, name).Activated:Fire() settle() end
local function labelled(root, text)
	for _, d in ipairs(root:GetDescendants()) do
		if d.ClassName == "TextButton" and (d.Text == text:upper() or d:FindFirstChild("Label") and d:FindFirstChild("Label").Text == text:upper()) then return d end
	end
	error("no button labelled " .. text)
end

local made, sent, backs = 0, nil, 0
local function open()
	return Creator.open({
		name = "Wren",
		create = function(name, race, look) sent = { name, race, look } made += 1 if made == 1 then return false, "That name is taken." end return true, { slots = {} } end,
		done = function() end, back = function() backs += 1 end,
	})
end

local connections = LIVE
-- the bodies arrive late: the screen opens without them
local c = open()
frames(3)
rigs.Parent = storage
settle()
frames(30)
assert(c.preview.model, "the figure appears once the server has built it")
assert(c.look.face == "Keen", "the server's roll shows")

-- every people, every tab, every control
local pressed = 0
for _, id in ipairs(RACES.Order) do
	if c.race ~= id then press(c.root, "people/" .. id) end
	assert(c.race == id and c.look.face == "Keen")
	local feet, top = math.huge, 0
	frames(1)
	for _, p in ipairs(c.preview.model:GetChildren()) do
		if p:IsA("BasePart") then feet = math.min(feet, p.Position.Y - p.Size.Y / 2) top = math.max(top, p.Position.Y) end
	end
	assert(math.abs(feet - 4000) < 0.05, id .. " stands on the floor, not at " .. feet)
	for _, tab in ipairs({ "Body", "Face", "Hair" }) do
		c:_setTab(tab)
		local names = {}
		for _, d in ipairs(c.body:GetDescendants()) do if d.ClassName == "TextButton" and d.Name:find("/") then table.insert(names, d.Name) end end
		assert(#names > 3, id .. " " .. tab .. " is empty")
		for _, name in ipairs(names) do
			local b = c.root:FindFirstChild(name, true)
			if b and b.Active and name ~= "roll/1" then b.Activated:Fire() pressed += 1 end -- a press can take a row away
		end
		frames(2)
	end
	for _, g in ipairs(HAIR.Groups) do c.group = g c:_refresh() frames(1) end
end
assert(#c.history == Creator.CFG.UndoSteps, "undo keeps its last steps")
assert(#c.tiles.order <= Creator.CFG.TileCache + 30, "pictures are thrown away again: " .. #c.tiles.order)

-- reroll, surprise, undo
c:_setTab("Face")
press(c.root, "roll/1")
assert(c.look.face == "Lotus" and c.rerolls == 4)
local before = c.look
labelled(c.root, "Surprise me").Activated:Fire()
assert(c.look ~= before and c.look.face == "Lotus")
labelled(c.root, "Undo").Activated:Fire()
assert(c.look.skin == before.skin and c.look.hair == before.hair)

-- the tallest figure keeps its antlers in the picture, and the camera ends at the wanted height
c:_setTab("Body")
c.top = 9
local centre, span = c:_frame(c.preview, {})
assert(centre + span / 2 > 9 and math.abs((centre - span / 2)) < span * 0.12, "antlers and floor both fit")

-- boarding: asks first, shows the server's answer, then goes
labelled(c.root, "Board the Carriage").Activated:Fire()
assert(made == 0 and c.asking)
labelled(c.root, "Look again").Activated:Fire()
assert(not c.asking)
labelled(c.root, "Board the Carriage").Activated:Fire()
labelled(c.root, "Board the Carriage").Activated:Fire()
assert(made == 1 and sent[1] == "Wren" and sent[2] == c.race and not c.busy)
labelled(c.root, "Board the Carriage").Activated:Fire()
assert(made == 2)
c.asking = false

-- gamepad: shoulder buttons change tab, B goes back
local act = actions.BOUND.ElysiumCreator
c:_setTab("Body")
act("", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.ButtonR1 })
assert(c.tab == "Face")
act("", Enum.UserInputState.Change, { KeyCode = Enum.KeyCode.Thumbstick2, Position = Vector3.new(1, 0, 0) })
local yaw = c.preview.yaw
frames(5)
assert(c.preview.yaw ~= yaw, "the right stick turns the figure")
act("", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.ButtonB })
assert(backs == 1)

local screens = #gui:GetChildren()
c:destroy()
settle()
frames(2)
assert(#gui:GetChildren() == screens - 1 and not workspace:FindFirstChild("CreatorStage") and next(actions.BOUND) == nil)
assert(LIVE == connections, ("%d connections left behind"):format(LIVE - connections))

-- a phone: four tabs, peoples first, the question takes the list's place
SCREEN = Vector2.new(844, 390)
workspace.CurrentCamera.ViewportSize = SCREEN
c = open()
frames(40)
assert(c.compact and c.tab == "People" and #c.tabNames == 4)
press(c.root, "people/Orc")
for _, tab in ipairs(c.tabNames) do c:_setTab(tab) frames(3) end
labelled(c.root, "Board the Carriage").Activated:Fire()
labelled(c.root, "Look again").Activated:Fire()
labelled(c.root, "Whole body")
c:destroy()
settle()
assert(LIVE == connections, "the phone leaves connections behind")
print(("creator screen test passed: %d presses"):format(pressed))

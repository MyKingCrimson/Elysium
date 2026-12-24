-- Elysium races: eight figures side by side, one per face reported on Dec 23, plus one that was not. Test only, in Play; gone when Play stops.
-- Paste it in the command bar (Play has no loadstring).
-- 1. Command bar on the SERVER: builds them 70 studs above the first player, as real characters get their face.
-- 2. Command bar on the CLIENT: camera on the first four (left to right in ROW); again: the last four; again: camera back.
--    It also prints, per picture, whether this client loaded it. All 15 reported pictures are on these figures.
local ROW = { { "Human", "Steady" }, { "Human", "Keen" }, { "Human", "Sly" }, { "Human", "Bright" },
	{ "Human", "Squint" }, { "Human", "Cross" }, { "Human", "Fierce" }, { "Dwarf", "Lotus" } } -- Steady = was not reported
local GAP, UP = 3.6, 70
local RB = require(game:GetService("ReplicatedStorage").RaceBodies)
local Players = game:GetService("Players")

if game:GetService("RunService"):IsServer() then
	local old = workspace:FindFirstChild("FaceTest")
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = "FaceTest"
	folder.Parent = workspace
	local at = CFrame.new(Players:GetPlayers()[1].Character.HumanoidRootPart.Position + Vector3.new(0, UP, 0))
	folder:SetAttribute("At", at)
	for i, who in ipairs(ROW) do
		local look = { face = who[2], skin = 1, body = "Male", hideHair = true }
		local m = Players:CreateHumanoidModelFromDescription(RB.describe(who[1], look), Enum.HumanoidRigType.R15)
		m.Name = i .. " " .. who[1] .. " " .. who[2]
		m.HumanoidRootPart.Anchored = true
		m:PivotTo(at * CFrame.new((i - 1) % 4 * GAP - 1.5 * GAP, 0, i > 4 and 40 or 0) * CFrame.Angles(0, math.pi, 0))
		m.Parent = folder
		RB.decorate(m, who[1], look)
	end
	print("[RaceFaces] eight figures up; now run this on the client")
	return
end

local folder, camera = workspace:WaitForChild("FaceTest", 10), workspace.CurrentCamera
if not folder then return warn("[RaceFaces] run this on the server first") end
local step = ((_G.FaceStep or 0) % 3) + 1
_G.FaceStep = step
if step == 3 then
	camera.CameraType = Enum.CameraType.Custom
	return
end
local aim = folder:GetAttribute("At") * CFrame.new(0, 1.2, step == 2 and 40 or 0)
camera.CameraType, camera.FieldOfView = Enum.CameraType.Scriptable, 40
camera.CFrame = CFrame.lookAt((aim * CFrame.new(0, 0.3, 13)).Position, aim.Position)
for _, m in ipairs(folder:GetChildren()) do
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Decal") then
			local status = game:GetService("ContentProvider"):GetAssetFetchStatus(d.Texture)
			if status ~= Enum.AssetFetchStatus.Success then print("[RaceFaces]", m.Name, d.Name, d.Texture, status.Name) end
		end
	end
end
print("[RaceFaces] picture", step, "- pictures not listed above are loaded")

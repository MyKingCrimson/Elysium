--!strict
-- Purpose: Follow the Vein: a quiet mark on the next vein of the same ore, with the way to it in studs. Cosmetic; the server chose the vein.
-- Dependencies: player attributes NextVein (Vector3) and NextVeinOre (JobPerkService), ProgressionConfig.Jobs.Perks, CraftConfig (the ore's name), ElysiumUI.
-- Public API: none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer :: Player
local N = (require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")) :: any).Jobs.Perks
local Ores = (require(ReplicatedStorage:WaitForChild("Craft"):WaitForChild("CraftConfig")) :: any).Ores
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local EVERY = 0.25 -- seconds between two looks at how far it still is

local anchor: Part? = nil
local turn = 0

local function clear()
	turn += 1
	if anchor then anchor:Destroy() end
	anchor = nil
end

local function show()
	clear()
	local at = player:GetAttribute("NextVein")
	if typeof(at) ~= "Vector3" then return end
	local mine = turn
	local part = Instance.new("Part")
	part.Name = "NextVeinMark"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = true, false, false, false, 1
	part.Size, part.Position, part.Parent = Vector3.one, at, workspace
	anchor = part
	local board = UI.new("BillboardGui", { Size = UDim2.fromOffset(160, 44), StudsOffsetWorldSpace = Vector3.new(0, 4, 0), AlwaysOnTop = true, LightInfluence = 0, Parent = part })
	local ore = Ores[player:GetAttribute("NextVeinOre")]
	local label = UI.text("Small", "", { Size = UDim2.fromScale(1, 0.6), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.Ink, Parent = board })
	local stem = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(9, 9), Rotation = 45, BackgroundTransparency = 1, Parent = board })
	UI.stroke(stem, UI.Color.Ink, 1.5)
	task.spawn(function()
		local ends = os.clock() + N.VeinShown
		while turn == mine and os.clock() < ends do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local far = root and (root.Position - at).Magnitude
			if far and far <= N.VeinNear then break end
			label.Text = far and ("%s, %d studs"):format(ore and ore.name or "Vein", math.floor(far + 0.5)) or ""
			task.wait(EVERY)
		end
		if turn == mine then clear() end
	end)
end

player:GetAttributeChangedSignal("NextVein"):Connect(show)
player.CharacterRemoving:Connect(clear)

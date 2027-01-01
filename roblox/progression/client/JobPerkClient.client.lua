--!strict
-- Purpose: quiet marks with the way in studs: Follow the Vein (the next vein of the same ore), Wreck Rights and Where It Sank (wrecks). Cosmetic; the server chose the place.
-- Dependencies: player attributes NextVein (Vector3) and NextVeinOre (JobPerkService), RichWreck and NearWreck with their Name (SailingJob), ProgressionConfig.Jobs.Perks, CraftConfig (the ore's name), ElysiumUI.
-- Public API: none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer :: Player
local Jobs = (require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")) :: any).Jobs
local N, S = Jobs.Perks, Jobs.Sailing
local Ores = (require(ReplicatedStorage:WaitForChild("Craft"):WaitForChild("CraftConfig")) :: any).Ores
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local EVERY = 0.25 -- seconds between two looks at how far it still is

type Mark = { anchor: Part?, turn: number }

-- attr: a player attribute with the place; word: what it says; near, lasts: studs at which it goes, seconds it stays
local function follow(attr: string, word: () -> string, near: number, lasts: number)
	local m: Mark = { anchor = nil, turn = 0 }
	local function clear()
		m.turn += 1
		if m.anchor then m.anchor:Destroy() end
		m.anchor = nil
	end
	local function show()
		clear()
		local at = player:GetAttribute(attr)
		if typeof(at) ~= "Vector3" then return end
		local mine, name = m.turn, word()
		local part = Instance.new("Part")
		part.Name = attr .. "Mark"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = true, false, false, false, 1
		part.Size, part.Position, part.Parent = Vector3.one, at, workspace
		m.anchor = part
		local board = UI.new("BillboardGui", { Size = UDim2.fromOffset(200, 44), StudsOffsetWorldSpace = Vector3.new(0, 4, 0), AlwaysOnTop = true, LightInfluence = 0, Parent = part })
		local label = UI.text("Small", "", { Size = UDim2.fromScale(1, 0.6), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.Ink, Parent = board })
		local stem = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(9, 9), Rotation = 45, BackgroundTransparency = 1, Parent = board })
		UI.stroke(stem, UI.Color.Ink, 1.5)
		task.spawn(function()
			local ends = os.clock() + lasts
			while m.turn == mine and os.clock() < ends do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local far = root and (root.Position - at).Magnitude
				if far and far <= near then break end
				label.Text = far and ("%s, %d studs"):format(name, math.floor(far + 0.5)) or ""
				task.wait(EVERY)
			end
			if m.turn == mine then clear() end
		end)
	end
	player:GetAttributeChangedSignal(attr):Connect(show)
	player.CharacterRemoving:Connect(clear)
	show()
end

follow("NextVein", function()
	local ore = Ores[player:GetAttribute("NextVeinOre")]
	return ore and ore.name or "Vein"
end, N.VeinNear, N.VeinShown)
for _, attr in ipairs({ "RichWreck", "NearWreck" }) do
	follow(attr, function() return tostring(player:GetAttribute(attr .. "Name") or "Wreck") end, S.MarkNear, attr == "RichWreck" and S.MarkFor or math.huge)
end

--!strict
-- Purpose: marks loot sacks near you: an outline on the nearest one in reach and, over the nearest few, how many items each holds.
-- Dependencies: LootConfig (Marks, Tag), ElysiumUI (design system); sacks carry the attributes Items and Death (LootService).
-- Public: none. Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "LootMarks".

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CFG = require(ReplicatedStorage:WaitForChild("LootConfig"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))

local MARKS = CFG.Marks
local player = Players.LocalPlayer

-- one Highlight for the whole game (Roblox draws few at once), moved to the sack that matters
local outline = Instance.new("Highlight")
outline.Name = "LootOutline"
outline.DepthMode = Enum.HighlightDepthMode.Occluded
outline.FillTransparency = MARKS.OutlineFill
outline.OutlineTransparency = 0
outline.Enabled = false
outline.Parent = player:WaitForChild("PlayerGui")

-- count badges: a fixed few, reused
type Badge = { gui: BillboardGui, label: TextLabel }
local badges: { Badge } = {}
for i = 1, MARKS.MaxCounts do
	local gui = Instance.new("BillboardGui")
	gui.Name = "LootCount" .. i
	gui.Size = UDim2.fromOffset(44, 22)
	gui.StudsOffsetWorldSpace = Vector3.new(0, MARKS.BadgeHeight, 0)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = MARKS.CountRange
	gui.Enabled = false
	local label = UI.text("Caption", "", {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = UI.Color.Ink,
		BackgroundColor3 = UI.Color.HudPlate,
		BackgroundTransparency = UI.Alpha.HudPlate,
		Parent = gui,
	}) :: TextLabel
	UI.stroke(label, UI.Color.Rule)
	gui.Parent = player:WaitForChild("PlayerGui")
	badges[i] = { gui = gui, label = label }
end

type Near = { model: Model, d: number }
local near: { Near } = {}
local byDistance = function(a: Near, b: Near): boolean return a.d < b.d end

local function refresh()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	table.clear(near)
	if root then
		local here = root.Position
		for _, bag in CollectionService:GetTagged(CFG.Tag) do
			local sack = bag:IsA("Model") and bag.PrimaryPart
			if sack and bag:IsDescendantOf(workspace) then
				local d = (sack.Position - here).Magnitude
				if d <= MARKS.CountRange then table.insert(near, { model = bag :: Model, d = d }) end
			end
		end
		table.sort(near, byDistance)
	end
	local first = near[1]
	if first and first.d <= MARKS.OutlineRange then
		local death = first.model:GetAttribute("Death") == true
		outline.OutlineColor = if death then MARKS.DeathOutline else MARKS.Outline
		outline.FillColor = outline.OutlineColor
		outline.Adornee = first.model
		outline.Enabled = true
	else
		outline.Enabled = false
		outline.Adornee = nil :: any
	end
	for i, badge in badges do
		local entry = near[i]
		local count = entry and entry.model:GetAttribute("Items")
		if entry and typeof(count) == "number" and count > 0 then
			badge.gui.Adornee = entry.model.PrimaryPart :: any
			badge.label.Text = "×" .. tostring(count)
			badge.gui.Enabled = true
		else
			badge.gui.Enabled = false
			badge.gui.Adornee = nil :: any
		end
	end
end

-- a few times a second is enough to follow a walk; nothing runs per frame
local since = 0
RunService.Heartbeat:Connect(function(dt: number)
	since += dt
	if since < MARKS.Seconds then return end
	since = 0
	refresh()
end)

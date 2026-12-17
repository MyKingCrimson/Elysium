-- Purpose: the loot bag window: what a bag on the ground holds, with Take and Take all.
-- Dependencies: ElysiumUI (design system), ItemData, LootConfig, ObjectPool; LootRemote from LootService.
-- Public: none. Opens when the server says so (the bag's prompt); closes on Close, walking away, or the bag going.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local CFG = require(ReplicatedStorage:WaitForChild("LootConfig"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local remote = ReplicatedStorage:WaitForChild(CFG.Remote)

local DEF = ITEMS.Items
local C = UI.Color
local player = Players.LocalPlayer

local ROW_H = 52
local PANEL_W = UI.Size.PanelNarrow
local LIST_MAX = 6 -- rows shown before the list scrolls

local root, gui = UI.screen("ElysiumLoot", 40)
gui.Enabled = false

local panel = UI.panel({ Name = "LootPanel", Visible = false, Parent = root }, { frieze = false })
local dock = UI.dock(panel, "right", PANEL_W, 140 + ROW_H * LIST_MAX)
UI.padding(panel, UI.Space.l, UI.Space.l)
UI.topRule(panel)

UI.text("Eyebrow", "On the ground", { Position = UDim2.fromOffset(0, 0), Parent = panel })
local title = UI.text("WindowTitle", "", { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 28), TextTruncate = Enum.TextTruncate.AtEnd, Parent = panel })

local list = UI.new("ScrollingFrame", {
	Name = "Rows",
	Position = UDim2.fromOffset(0, 58),
	Size = UDim2.new(1, 0, 0, ROW_H * LIST_MAX),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.Rule,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = panel,
})
UI.list(list, 4, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

local footer = UI.new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 38),
	BackgroundTransparency = 1,
	Parent = panel,
})
UI.list(footer, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)

local current -- the payload being shown: { id, title, kind, items }
local takeAllButton = UI.button("Take all", function()
	if current then remote:FireServer("TakeAll", current.id) end
end, { LayoutOrder = 2, Size = UDim2.fromOffset(120, 34), Parent = footer }, "primary")
local closeButton = UI.button("Close", nil, { LayoutOrder = 1, Size = UDim2.fromOffset(96, 34), Parent = footer }, "ghost")
UI.selectable(takeAllButton)
UI.selectable(closeButton)

---------------------------------------------------------------------------
-- Rows come from a pool; each keeps its icon until the item changes
---------------------------------------------------------------------------
local function makeRow(): Instance
	local row = UI.panel({ Size = UDim2.new(1, -8, 0, ROW_H), BackgroundTransparency = 0 }, { raised = true })
	local well = UI.new("Frame", {
		Name = "Well",
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.fromOffset(ROW_H - 8, ROW_H - 8),
		BackgroundTransparency = 1,
		Parent = row,
	})
	well:SetAttribute("ItemId", "")
	UI.text("CardTitle", "", { Name = "ItemName", Position = UDim2.fromOffset(ROW_H + 4, 6), Size = UDim2.new(1, -ROW_H - 110, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	UI.text("Small", "", { Name = "Detail", Position = UDim2.fromOffset(ROW_H + 4, 27), Size = UDim2.new(1, -ROW_H - 110, 0, 18), Parent = row })
	local take = UI.button("Take", nil, {
		Name = "Take",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(84, 32),
		Parent = row,
	}, "ghost")
	UI.selectable(take)
	return row
end
local rowPool = ObjectPool.new(makeRow, CFG.MaxEntries)
local rows = {} -- live rows in order: { frame, conn }

local function clearRows()
	for _, r in ipairs(rows) do
		r.conn:Disconnect()
		rowPool:give(r.frame)
	end
	table.clear(rows)
end

local function setIcon(well: Frame, id: string)
	if well:GetAttribute("ItemId") == id then return end
	for _, ch in ipairs(well:GetChildren()) do ch:Destroy() end
	well:SetAttribute("ItemId", id)
	local def = DEF[id]
	if def then UI.itemIcon(def, well) end
end

local function render()
	clearRows()
	if not current then return end
	title.Text = UI.styleText("WindowTitle", ("%s's %s"):format(current.title, current.kind == "Death" and "pouch" or "bag"))
	for i, s in ipairs(current.items) do
		local def = DEF[s.id]
		local frame = rowPool:take()
		frame.LayoutOrder = i
		setIcon(frame.Well, s.id)
		frame.ItemName.Text = def and def.name or s.id
		frame.Detail.Text = UI.styleText("Small", s.count > 1 and ("x%d"):format(s.count) or (def and def.kind or ""))
		local itemId = s.id
		local conn = frame.Take.Activated:Connect(function()
			if current then remote:FireServer("Take", current.id, i, itemId) end
		end)
		frame.Parent = list
		table.insert(rows, { frame = frame, conn = conn })
	end
	takeAllButton.Visible = #current.items > 0
end

---------------------------------------------------------------------------
-- Open and close. The window closes when the bag's prompt hides (walked
-- away), when the bag streams out or is gone, or on Close / B / Escape.
---------------------------------------------------------------------------
local watch = {} -- connections that end the window

local function stopWatching()
	for _, c in ipairs(watch) do c:Disconnect() end
	table.clear(watch)
end

local function bagModel(id: number): Model?
	local folder = workspace:FindFirstChild(CFG.Folder)
	if not folder then return nil end
	for _, m in ipairs(folder:GetChildren()) do
		if m:GetAttribute(CFG.BagAttribute) == id then return m :: Model end
	end
	return nil
end

local close

local function watchBag(id: number)
	stopWatching()
	local m = bagModel(id)
	if not m then return end
	table.insert(watch, m.AncestryChanged:Connect(function(_, parent)
		if not parent then close(true) end
	end))
	local prompt = m:FindFirstChild("LootPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		table.insert(watch, prompt.PromptHidden:Connect(function() close(true) end))
	end
end

close = function(tellServer: boolean)
	if not current then return end
	local id = current.id
	current = nil
	stopWatching()
	clearRows()
	UI.setOverlay("Loot", false)
	UI.clearSelection()
	dock.hide()
	task.delay(UI.dur(UI.Motion.Panel), function()
		if not current then gui.Enabled = false end
	end)
	if tellServer then remote:FireServer("Close", id) end
end

local function open(data)
	local fresh = not current or current.id ~= data.id
	current = data
	gui.Enabled = true
	render()
	if fresh then
		watchBag(data.id)
		UI.setOverlay("Loot", true)
		dock.show()
		UI.select(rows[1] and rows[1].frame.Take or takeAllButton)
	end
end

closeButton.Activated:Connect(function() close(true) end)

remote.OnClientEvent:Connect(function(event, data)
	if event == "Open" then
		open(data)
	elseif event == "Update" then
		if current and current.id == data.id then
			current = data
			render()
			if UI.isGamepad() then UI.select(rows[1] and rows[1].frame.Take or takeAllButton) end
		end
	elseif event == "Close" then
		if current and current.id == data then close(false) end
	end
end)

-- B on a gamepad closes; F is block in combat, so Take all has no letter key
UserInputService.InputBegan:Connect(function(input)
	if current and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape) then
		close(true)
	end
end)

-- another menu taking the screen closes the bag
UI.OverlayChanged:Connect(function(name, isOpen)
	if isOpen and name ~= "Loot" and current then close(true) end
end)
player.CharacterRemoving:Connect(function() close(true) end)

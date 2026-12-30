--!strict
-- Purpose: the wardrobe window at a workbench or tailor: the underarmour worn, the ones owned, their wear, Wear and Mend buttons.
-- Dependencies: ElysiumUI (design system), ItemData, WardrobeConfig, ObjectPool; EquipmentRemote (Sync payload .wardrobe; actions WardrobeWear / WardrobeRepair).
-- Public: none. A "Wardrobe" prompt appears beside each station's own prompt; the window closes on Close, B, Escape, walking away or another menu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData")) :: any
local CFG = require(ReplicatedStorage:WaitForChild("WardrobeConfig")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local remote = ReplicatedStorage:WaitForChild(CFG.Remote) :: RemoteEvent

local DEF = ITEMS.Items
local C = UI.Color
local player = Players.LocalPlayer

local ROW_H = 60
local ROW_STEP = ROW_H + 4 -- a row and the gap under it
local LIST_MAX = 6
local PANEL_W = CFG.PanelWidth -- wider than PanelNarrow: a row holds a name, a wear bar and two buttons
local OVERLAY = "Wardrobe"
local FRIENDS = { CraftBook = true, CraftBookResult = true } -- the recipe book may stay open beside it

local root, gui = UI.screen("ElysiumWardrobe", 41)
gui.Enabled = false

local panel = UI.panel({ Name = "WardrobePanel", Visible = false, Parent = root }, { frieze = false })
local dock = UI.dock(panel, "left", PANEL_W, 200 + ROW_H * (LIST_MAX + 1))
UI.padding(panel, UI.Space.l, UI.Space.l)
UI.topRule(panel)

UI.text("Eyebrow", "Underarmour", { Position = UDim2.fromOffset(0, 0), Parent = panel })
UI.text("WindowTitle", "Wardrobe", { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 28), Parent = panel })
local count = UI.text("Small", "", { Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 0, 18), Parent = panel })

local list = UI.new("ScrollingFrame", {
	Name = "Rows",
	Position = UDim2.fromOffset(0, 72),
	Size = UDim2.new(1, 0, 0, ROW_H * (LIST_MAX + 1)),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.Rule,
	CanvasSize = UDim2.new(),
	Parent = panel,
})

local footer = UI.new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 38),
	BackgroundTransparency = 1,
	Parent = panel,
})
UI.list(footer, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
local closeButton = UI.button("Close", nil, { LayoutOrder = 1, Size = UDim2.fromOffset(96, 34), Parent = footer }, "ghost")
UI.selectable(closeButton)

---------------------------------------------------------------------------
-- Rows from a pool: icon, name, a wear bar, and Wear / Mend
---------------------------------------------------------------------------
local function makeRow(): Instance
	local row = UI.panel({ Size = UDim2.new(1, -8, 0, ROW_H), BackgroundTransparency = 0 }, { raised = true })
	local well = UI.new("Frame", { Name = "Well", Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(ROW_H - 8, ROW_H - 8), BackgroundTransparency = 1, Parent = row })
	well:SetAttribute("ItemId", "")
	UI.text("CardTitle", "", { Name = "ItemName", Position = UDim2.fromOffset(ROW_H + 4, 4), Size = UDim2.new(1, -ROW_H - 190, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	UI.bar(C.Verdigris, 6, { Name = "Wear", Position = UDim2.fromOffset(ROW_H + 4, 30), Size = UDim2.new(1, -ROW_H - 190, 0, 6), Parent = row })
	UI.text("Small", "", { Name = "Detail", Position = UDim2.fromOffset(ROW_H + 4, 38), Size = UDim2.new(1, -ROW_H - 190, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	local buttons = UI.new("Frame", { Name = "Buttons", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(176, 32), BackgroundTransparency = 1, Parent = row })
	UI.list(buttons, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	UI.selectable(UI.button("Mend", nil, { Name = "Mend", LayoutOrder = 1, Size = UDim2.fromOffset(84, 32), Parent = buttons }, "ghost"))
	UI.selectable(UI.button("Wear", nil, { Name = "Wear", LayoutOrder = 2, Size = UDim2.fromOffset(84, 32), Parent = buttons }, "primary"))
	return row
end
local rowPool = ObjectPool.new(makeRow, LIST_MAX + 3) -- only the rows in view exist, however many outfits are owned
type Row = { frame: any, conns: { RBXScriptConnection } }
local rows: { [number]: Row } = {} -- wardrobe index (0 = worn) -> its row while it is in view
local bars: { [Instance]: any } = {} -- row frame -> its UI.bar object

local data: any = nil -- the last Sync's wardrobe: { worn, owned, max, size }
local station: BasePart? = nil -- the station part the window was opened at
local isOpen = false

local function dropRow(index: number)
	local r = rows[index]
	if not r then return end
	for _, c in ipairs(r.conns) do c:Disconnect() end
	rowPool:give(r.frame)
	rows[index] = nil
end
local function clearRows()
	for index in pairs(table.clone(rows)) do dropRow(index) end
end

local function setIcon(well: any, id: string)
	if well:GetAttribute("ItemId") == id then return end
	for _, ch in ipairs(well:GetChildren()) do ch:Destroy() end
	well:SetAttribute("ItemId", id)
	local def = DEF[id]
	if def then UI.itemIcon(def, well) end
end

local function costText(cost: any): string
	if not cost then return "" end
	local parts = {}
	for _, m in ipairs(cost) do
		local def = DEF[m[1]]
		table.insert(parts, ("%d %s"):format(m[2], def and def.name or m[1]))
	end
	return "Mend: " .. table.concat(parts, ", ")
end

local function barFor(frame: any): any
	local bar = bars[frame]
	if not bar then
		bar = { frame = frame:FindFirstChild("Wear") }
		bar.fill = bar.frame and bar.frame:FindFirstChild("Fill")
		bars[frame] = bar
	end
	return bar
end

local function addRow(place: number, piece: any, index: number)
	local def = DEF[piece.id]
	local frame = rowPool:take()
	frame.Position = UDim2.fromOffset(0, place * ROW_STEP)
	setIcon(frame.Well, piece.id)
	local name = def and def.name or piece.id
	frame.ItemName.Text = UI.styleText("CardTitle", index == 0 and (name .. "  (worn)") or name)
	local frac = math.clamp((piece.dur or data.max) / data.max, 0, 1)
	local bar = barFor(frame)
	if bar.fill then
		bar.fill.Size = UDim2.fromScale(frac, 1)
		bar.fill.BackgroundColor3 = frac <= 0 and C.Danger or (frac * data.max <= CFG.WarnAt and C.Gold or C.Verdigris)
	end
	local status = frac <= 0 and "Broken: no protection until mended" or ("%d / %d"):format(math.floor(piece.dur or data.max), data.max)
	local cost = costText(piece.cost)
	frame.Detail.Text = UI.styleText("Small", cost ~= "" and (status .. "  ·  " .. cost) or status)
	local mend, wear = frame.Buttons.Mend, frame.Buttons.Wear
	mend.Visible = piece.cost ~= nil
	wear.Visible = index ~= 0
	local conns = {
		mend.Activated:Connect(function()
			if station then remote:FireServer("WardrobeRepair", station, index) end
		end),
		wear.Activated:Connect(function()
			if station then remote:FireServer("WardrobeWear", station, index) end
		end),
	}
	frame.Parent = list
	rows[index] = { frame = frame, conns = conns }
end

-- Builds the rows in view and gives the others back to the pool; runs when the list scrolls or its data changes.
local function showInView()
	if not (isOpen and data) then return end
	local first = if data.worn then 0 else 1
	local top = math.floor(list.CanvasPosition.Y / ROW_STEP) + first
	local from, to = math.max(first, top - 1), math.min(#data.owned, top + LIST_MAX + 1)
	for index in pairs(table.clone(rows)) do
		if index < from or index > to then dropRow(index) end
	end
	for index = from, to do
		if not rows[index] then addRow(index - first, if index == 0 then data.worn else data.owned[index], index) end
	end
end
list:GetPropertyChangedSignal("CanvasPosition"):Connect(showInView)

local function render()
	clearRows()
	if not data then
		count.Text = UI.styleText("Small", "Loading…")
		return
	end
	list.CanvasSize = UDim2.fromOffset(0, (#data.owned + (if data.worn then 1 else 0)) * ROW_STEP)
	showInView()
	count.Text = UI.styleText("Small", ("%d of %d kept besides the one worn. Change or mend here."):format(#data.owned, data.size or CFG.WardrobeSize))
end

---------------------------------------------------------------------------
-- Open and close
---------------------------------------------------------------------------
local watch: { RBXScriptConnection } = {}
local function stopWatching()
	for _, c in ipairs(watch) do c:Disconnect() end
	table.clear(watch)
end

local function close()
	if not isOpen then return end
	isOpen = false
	station = nil
	stopWatching()
	clearRows()
	UI.setOverlay(OVERLAY, false)
	UI.clearSelection()
	dock.hide()
	task.delay(UI.dur(UI.Motion.Panel), function()
		if not isOpen then gui.Enabled = false end
	end)
end

local function open(part: BasePart, prompt: ProximityPrompt)
	station = part
	stopWatching()
	table.insert(watch, prompt.PromptHidden:Connect(close)) -- walked away
	table.insert(watch, part.AncestryChanged:Connect(function(_, parent)
		if not parent then close() end -- streamed out or removed
	end))
	if not isOpen then
		isOpen = true
		gui.Enabled = true
		UI.setOverlay(OVERLAY, true)
		dock.show()
	end
	render()
	remote:FireServer("Request") -- fresh wear and costs from the server
	local first = rows[0] or rows[1]
	UI.select(first and first.frame.Buttons.Mend.Visible and first.frame.Buttons.Mend or closeButton)
end

closeButton.Activated:Connect(close)

---------------------------------------------------------------------------
-- The "Wardrobe" prompt: made once beside each station prompt the player
-- comes near (event driven: no scan of the world). It is destroyed with its part.
---------------------------------------------------------------------------
local function isStation(prompt: ProximityPrompt): boolean
	local s, t = prompt:GetAttribute("Station"), prompt:GetAttribute("Teacher")
	return (s ~= nil and CFG.Stations[s] == true) or (t ~= nil and CFG.Teachers[t] == true)
end

ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
	if not isStation(prompt) then return end
	local part = prompt.Parent
	if not (part and part:IsA("BasePart")) or part:FindFirstChild("WardrobePrompt") then return end
	local p = Instance.new("ProximityPrompt")
	p.Name = "WardrobePrompt"
	p.ActionText = CFG.Prompt.ActionText
	p.ObjectText = prompt.ObjectText
	p.KeyboardKeyCode = CFG.Prompt.KeyboardKeyCode
	p.GamepadKeyCode = CFG.Prompt.GamepadKeyCode
	p.MaxActivationDistance = math.min(prompt.MaxActivationDistance, CFG.Reach)
	p.RequiresLineOfSight = false
	p.UIOffset = CFG.Prompt.UIOffset
	p:SetAttribute("Wardrobe", true)
	p.Parent = part
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
	if prompt:GetAttribute("Wardrobe") and prompt.Parent and prompt.Parent:IsA("BasePart") then
		open(prompt.Parent :: BasePart, prompt)
	end
end)

remote.OnClientEvent:Connect(function(event, payload)
	if event ~= "Sync" or type(payload) ~= "table" then return end
	local fresh = payload.wardrobe
	if fresh and not fresh.owned then fresh.owned = data and data.owned or {} end -- a wear update brings only the worn piece
	data = fresh
	if isOpen then render() end
end)

UserInputService.InputBegan:Connect(function(input)
	if isOpen and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape) then close() end
end)

UI.OverlayChanged:Connect(function(name, opened)
	if opened and isOpen and name ~= OVERLAY and not FRIENDS[name] then close() end
end)
player.CharacterRemoving:Connect(close)

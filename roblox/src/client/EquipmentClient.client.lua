-- Elysium: Ringbearers — equipment and body menu (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "EquipmentClient".
--
-- Opens with C (by the printed letter, so AZERTY works), the View/Select
-- button on a gamepad, the Gear button on touch, or the Equipment button in
-- the inventory. Two tabs share one live 3D preview of your character:
--
--   Equipment  Helmet, Chestpiece, Underarmor, Belt, Gloves, Pants, Boots,
--              five rings (the first is the Ringbearer Ring: bound, it never
--              comes off) and four accessories. Click or tap an item in the
--              pack to wear it, or drag it onto a slot or onto the figure.
--              Click a slot to show only what fits it; right-click (X on a
--              gamepad) takes it off. Hovering shows the stat change and set
--              bonuses before you commit. The figure changes the moment you
--              click; the server confirms a beat later.
--   Body       The figure in X-ray: armor hidden, the body glassy, the bones
--              inside. Pick a region (on the figure or in the list) to see its
--              upgrade slots. Upgrades come later; the slots are real.
--
-- Gamepad: A select / wear, X take off, LB / RB switch tab, right stick turn,
-- LT / RT zoom, B back or close. Touch: tap a slot then an item, drag the
-- figure to turn it, pinch to zoom.
-- The server owns the data (EquipmentService); this script draws it and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local EQ = require(ReplicatedStorage:WaitForChild("EquipmentData"))
local BODY = require(ReplicatedStorage:WaitForChild("BodyData"))
local LIMB = require(ReplicatedStorage:WaitForChild("LimbData")) -- [ElysiumFight] limb condition in the Body tab
local LIMB_WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local RACES = require(ReplicatedStorage:WaitForChild("RaceData"))
local VIS = require(ReplicatedStorage:WaitForChild("ArmorVisuals"))
local Preview = require(ReplicatedStorage:WaitForChild("CharacterPreview"))
local C = UI.Color
local DEF = ITEMS.Items
local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("EquipmentRemote")
local invRemote = ReplicatedStorage:WaitForChild("InventoryRemote")

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
local CFG = {
	OpenKey = "C", -- printed letter
	GamepadOpen = Enum.KeyCode.ButtonSelect,
	PanelSize = Vector2.new(1560, 920),
	ArmorTile = 92,
	RingTile = 84,
	PackTile = 72,
	PackCols = 7,
	DragThreshold = 6, -- pixels before a press becomes a drag
	BlurSize = 14,
}

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local state -- last Sync: { equipment, look, race, body, totals, name, cracks }
local inv -- last inventory Sync: { bag, bar, ... }
local predicted -- equipment shown while a request is on its way
local predictedLook
local isOpen = false
local tab = "Equipment"
local selectedSlot -- slot id: the pack shows only what fits it
local selectedRegion = "Torso"
local pv -- CharacterPreview
local slotTiles = {} -- [slotId] = tile
local packTiles = {}
local regionButtons = {}

local function copy(t)
	local o = {}
	for k, v in pairs(t or {}) do o[k] = v end
	return o
end
local function shownEquipment() return predicted or (state and state.equipment) or {} end
local function shownLook() return predictedLook or (state and state.look) or {} end

---------------------------------------------------------------------------
-- Screen and panel
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumEquipment", 32)
gui.Enabled = false

local dim = UI.new("TextButton", {
	Name = "Dim",
	AutoButtonColor = false,
	Text = "",
	Modal = true, -- frees the mouse from shift-lock
	BackgroundColor3 = C.Bg,
	BackgroundTransparency = 0.3,
	BorderSizePixel = 0,
	Selectable = false,
	Size = UDim2.fromScale(1, 1),
	Parent = root,
})

local panel = UI.panel({
	Name = "Equipment",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(CFG.PanelSize.X, CFG.PanelSize.Y),
	Parent = root,
})
local panelScale = UI.new("UIScale", { Parent = panel })
-- shrink the whole panel to fit small screens (phones), never grow it
local fitScale = 1
local function fit()
	local s = root.AbsoluteSize
	local ui = root.Parent and root:FindFirstChildOfClass("UIScale")
	local k = ui and ui.Scale or 1
	fitScale = math.min(1, (s.X / k - 24) / CFG.PanelSize.X, (s.Y / k - 24) / CFG.PanelSize.Y)
	panelScale.Scale = fitScale
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

local blur = Instance.new("BlurEffect")
blur.Name = "ElysiumEquipmentBlur"
blur.Size = 0
blur.Enabled = false
blur.Parent = Lighting

-- header
UI.text("Title", "Equipment", { Position = UDim2.fromOffset(32, 22), Size = UDim2.fromOffset(240, 46), TextSize = 38, Parent = panel })
local tabRow = UI.new("Frame", { Position = UDim2.fromOffset(300, 28), Size = UDim2.fromOffset(460, 40), BackgroundTransparency = 1, Parent = panel })
UI.list(tabRow, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
local lbCap = UI.keycap("LB", { LayoutOrder = 0, Visible = false, Parent = tabRow })
local tabButtons = {}
local setTab -- forward
for i, name in ipairs({ "Equipment", "Body" }) do
	local b = UI.button(name, function() setTab(name) end, { LayoutOrder = i, Size = UDim2.fromOffset(150, 38), Parent = tabRow }, "ghost")
	tabButtons[name] = b
end
local rbCap = UI.keycap("RB", { LayoutOrder = 9, Visible = false, Parent = tabRow })
-- [ElysiumFight] opens the fighting style picker (StyleClient)
tabRow.Size = UDim2.fromOffset(680, 40)
UI.button("Fighting styles", function()
	local sc = player.PlayerScripts:FindFirstChild("StyleClient")
	local hook = sc and sc:FindFirstChild("ToggleStyles")
	if hook then hook:Fire() end
end, { LayoutOrder = 10, Size = UDim2.fromOffset(180, 38), Parent = tabRow }, "ghost")
local whoLabel = UI.text("Label", "", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -96, 0, 38),
	Size = UDim2.fromOffset(500, 20),
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = panel,
})
local closeButton = UI.button("X", nil, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -28, 0, 26),
	Size = UDim2.fromOffset(44, 44),
	Parent = panel,
}, "ghost")
UI.divider({ Position = UDim2.fromOffset(32, 84), Size = UDim2.new(1, -64, 0, 9) }).Parent = panel

local TOP = 108 -- content starts here
local CONTENT_H = 742

---------------------------------------------------------------------------
-- Preview area
---------------------------------------------------------------------------
local previewBox = UI.new("Frame", {
	Name = "PreviewBox",
	Position = UDim2.fromOffset(144, TOP),
	Size = UDim2.fromOffset(560, CONTENT_H),
	BackgroundColor3 = C.Black,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Parent = panel,
})
UI.corner(previewBox, 3)
UI.stroke(previewBox, C.Line)
UI.new("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(Color3.fromRGB(70, 62, 52), Color3.fromRGB(20, 18, 16)),
	Parent = previewBox,
})
local previewHolder = UI.new("Frame", { Name = "Holder", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = previewBox })
local previewHint = UI.text("Caption", "", {
	Position = UDim2.fromOffset(14, 10),
	Size = UDim2.new(1, -28, 0, 16),
	TextColor3 = C.Muted,
	ZIndex = 3,
	Parent = previewBox,
})
local regionLabel = UI.text("Subheading", "", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 34),
	Size = UDim2.new(1, -28, 0, 26),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = C.AccentHi,
	ZIndex = 3,
	Parent = previewBox,
})
local toolbar = UI.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -12),
	Size = UDim2.new(1, -24, 0, 34),
	BackgroundTransparency = 1,
	ZIndex = 3,
	Parent = previewBox,
})
UI.list(toolbar, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
local xrayButton, xrayLabel
local hairButton, hairLabel
local function toolButton(text, order, fn)
	local b, l = UI.button(text, fn, { LayoutOrder = order, Size = UDim2.fromOffset(150, 32), ZIndex = 4, Parent = toolbar }, "ghost")
	l.TextSize = 13
	return b, l
end
toolButton("Reset view", 1, function() if pv then pv:resetView() end end)
xrayButton, xrayLabel = toolButton("X-ray: off", 2, function()
	if pv then
		pv:setXray(not pv.xray)
		xrayLabel.Text = pv.xray and "X-RAY: ON" or "X-RAY: OFF"
	end
end)
local refreshHairButton -- forward
hairButton, hairLabel = toolButton("Hair: auto", 3, function()
	-- cycle: helmet's default -> always shown -> always hidden
	local look = copy(shownLook())
	if look.hideHair == nil then look.hideHair = false elseif look.hideHair == false then look.hideHair = true else look.hideHair = nil end
	predictedLook = look
	remote:FireServer("HideHair", look.hideHair)
	if pv and pv.model then VIS.setHairHidden(pv.model, VIS.hairHidden(shownEquipment(), look)) end
	refreshHairButton()
end)
function refreshHairButton()
	local h = shownLook().hideHair
	hairLabel.Text = h == nil and "HAIR: HELMET DEFAULT" or (h and "HAIR: HIDDEN" or "HAIR: SHOWN")
	hairButton.Visible = tab == "Equipment"
end
hairButton.Size = UDim2.fromOffset(200, 32)

---------------------------------------------------------------------------
-- Equipment tab: slot tiles
---------------------------------------------------------------------------
local equipView = UI.new("Frame", { Name = "EquipView", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = panel })

local function crackPips(parent)
	local row = UI.new("Frame", {
		Name = "Cracks",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -5),
		Size = UDim2.new(1, -8, 0, 8),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = parent,
	})
	UI.list(row, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local pips = {}
	for i = 1, 5 do
		pips[i] = UI.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(6, 6), Rotation = 45, BackgroundColor3 = C.Accent, BorderSizePixel = 0, ZIndex = 4, Parent = row })
	end
	return pips
end

local function makeTile(parent, size, props)
	local b = UI.new("TextButton", {
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = C.Panel2,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(size, size),
		Parent = parent,
	})
	UI.corner(b, 2)
	local stroke = UI.stroke(b, C.Line, 1)
	UI.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 190, 190)),
		Parent = b,
	})
	local holder = UI.new("Frame", { Name = "Holder", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), Parent = b })
	local empty = UI.text("Caption", "", {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
		TextColor3 = C.Muted,
		TextTransparency = 0.25,
		TextSize = 11,
		Parent = b,
	})
	local rarityLine = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -1),
		Size = UDim2.new(1, -8, 0, 2),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 2,
		Parent = b,
	})
	local scale = UI.new("UIScale", { Parent = b })
	for k, v in pairs(props or {}) do b[k] = v end
	UI.selectable(b)
	return { button = b, stroke = stroke, holder = holder, empty = empty, rarity = rarityLine, scale = scale, iconId = false }
end

local function paintTile(t, def, opts)
	opts = opts or {}
	local id = def and def.id or nil
	if t.iconId ~= id then
		t.holder:ClearAllChildren()
		t.iconId = id
		if def then UI.itemIcon(def, t.holder) end
	end
	t.empty.Visible = def == nil
	local r = def and UI.Rarity[def.rarity]
	t.rarity.Visible = r ~= nil and def.rarity ~= "common"
	if r then t.rarity.BackgroundColor3 = r.color end
	local color = opts.selected and C.AccentHi or (opts.hovered and C.LineHi) or (def and r and def.rarity ~= "common" and r.color) or C.Line
	t.stroke.Color = color
	t.stroke.Thickness = opts.selected and 2 or 1
	t.button.BackgroundTransparency = def and 0.12 or 0.5
end

-- armor column (left of the figure)
local armorCol = UI.new("Frame", { Position = UDim2.fromOffset(32, TOP), Size = UDim2.fromOffset(CFG.ArmorTile, CONTENT_H), BackgroundTransparency = 1, Parent = equipView })
UI.list(armorCol, 12)
-- rings and accessories (right of the figure)
UI.text("Label", "Rings", { Position = UDim2.fromOffset(724, TOP), Size = UDim2.fromOffset(90, 18), Parent = equipView })
UI.text("Label", "Accessories", { Position = UDim2.fromOffset(820, TOP), Size = UDim2.fromOffset(110, 18), Parent = equipView })
local ringCol = UI.new("Frame", { Position = UDim2.fromOffset(724, TOP + 26), Size = UDim2.fromOffset(CFG.RingTile, 600), BackgroundTransparency = 1, Parent = equipView })
UI.list(ringCol, 10)
local accCol = UI.new("Frame", { Position = UDim2.fromOffset(820, TOP + 26), Size = UDim2.fromOffset(CFG.RingTile, 600), BackgroundTransparency = 1, Parent = equipView })
UI.list(accCol, 10)

local ringPips
for i, s in ipairs(EQ.Slots) do
	local parent, size = armorCol, CFG.ArmorTile
	if s.type == "Ring" then parent, size = ringCol, CFG.RingTile end
	if s.type == "Accessory" then parent, size = accCol, CFG.RingTile end
	local t = makeTile(parent, size, { LayoutOrder = i, Name = s.id })
	t.slot = s
	t.empty.Text = string.upper(EQ.SlotTypes[s.type].name)
	if s.id == "Ring1" then
		-- the Ringbearer Ring: bound, gilt-framed, with the ring's cracks
		t.locked = true
		local glow = UI.new("Frame", {
			Name = "Glow",
			BackgroundColor3 = C.Accent,
			BackgroundTransparency = 0.82,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 0,
			Parent = t.button,
		})
		UI.corner(glow, 2)
		UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromOffset(9, 9),
			Rotation = 45,
			BackgroundColor3 = C.AccentHi,
			BorderSizePixel = 0,
			ZIndex = 5,
			Parent = t.button,
		})
		UI.text("Caption", "Bound", {
			Position = UDim2.fromOffset(5, 3),
			Size = UDim2.fromOffset(60, 12),
			TextSize = 10,
			TextColor3 = C.AccentHi,
			ZIndex = 4,
			Parent = t.button,
		})
		ringPips = crackPips(t.button)
	end
	slotTiles[s.id] = t
end

---------------------------------------------------------------------------
-- Right column: attributes, sets, pack
---------------------------------------------------------------------------
local RX, RW = 952, 576
local statsBox = UI.panel({ Position = UDim2.fromOffset(RX, TOP), Size = UDim2.fromOffset(RW, 214), Parent = equipView }, { raised = true, ornament = false })
UI.padding(statsBox, 12, 16)
UI.text("Label", "Attributes from gear", { Size = UDim2.new(1, 0, 0, 18), Parent = statsBox })
local statRows = {}
for i, st in ipairs(EQ.Stats) do
	local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
	local f = UI.new("Frame", {
		Position = UDim2.new(col * 0.5, col * 8, 0, 28 + row * 50),
		Size = UDim2.new(0.5, -8, 0, 44),
		BackgroundColor3 = C.Black,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Parent = statsBox,
	})
	UI.corner(f, 2)
	UI.padding(f, 4, 10)
	UI.text("Caption", st.name, { Size = UDim2.new(0.5, 0, 1, 0), Parent = f })
	local value = UI.text("Heading", "0", { Position = UDim2.fromScale(0.45, 0), Size = UDim2.new(0.3, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 24, Parent = f })
	local delta = UI.text("Number", "", { Position = UDim2.fromScale(0.75, 0), Size = UDim2.new(0.25, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 14, Parent = f })
	statRows[st.id] = { value = value, delta = delta, fmt = st.fmt }
end

local setsBox = UI.panel({ Position = UDim2.fromOffset(RX, TOP + 226), Size = UDim2.fromOffset(RW, 150), Parent = equipView }, { raised = true, ornament = false })
UI.padding(setsBox, 12, 16)
UI.text("Label", "Set bonuses", { Size = UDim2.new(1, 0, 0, 18), Parent = setsBox })
local setsList = UI.new("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 24),
	Size = UDim2.new(1, 0, 1, -24),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = C.LineHi,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Selectable = false,
	Parent = setsBox,
})
UI.list(setsList, 4)

local packBox = UI.panel({ Position = UDim2.fromOffset(RX, TOP + 388), Size = UDim2.fromOffset(RW, CONTENT_H - 388), Parent = equipView }, { raised = true, ornament = false })
UI.padding(packBox, 12, 16)
UI.text("Label", "Pack: wearable", { Size = UDim2.fromOffset(200, 18), Parent = packBox })
local filterLabel = UI.text("Caption", "", {
	Position = UDim2.fromOffset(160, 0),
	Size = UDim2.new(1, -330, 0, 18),
	TextColor3 = C.Accent2,
	Parent = packBox,
})
local takeOffButton = UI.button("Take off", nil, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -96, 0, -6),
	Size = UDim2.fromOffset(100, 28),
	Visible = false,
	Parent = packBox,
}, "ghost")
local showAllButton = UI.button("Show all", nil, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, -6),
	Size = UDim2.fromOffset(88, 28),
	Visible = false,
	Parent = packBox,
}, "ghost")
local packScroll = UI.new("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 30),
	Size = UDim2.new(1, 0, 1, -30),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.LineHi,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Selectable = false,
	Parent = packBox,
})
UI.new("UIGridLayout", {
	CellSize = UDim2.fromOffset(CFG.PackTile, CFG.PackTile),
	CellPadding = UDim2.fromOffset(8, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = packScroll,
})
UI.padding(packScroll, 2)
local packEmpty = UI.text("Small", "", {
	Position = UDim2.fromOffset(0, 40),
	Size = UDim2.new(1, 0, 0, 40),
	TextWrapped = true,
	FontFace = UI.Font.BodyItalic,
	TextColor3 = C.Muted,
	Parent = packBox,
})

---------------------------------------------------------------------------
-- Body tab
---------------------------------------------------------------------------
local bodyView = UI.new("Frame", { Name = "BodyView", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = panel })
UI.text("Label", "Regions", { Position = UDim2.fromOffset(724, TOP), Size = UDim2.fromOffset(200, 18), Parent = bodyView })
local regionCol = UI.new("Frame", { Position = UDim2.fromOffset(724, TOP + 26), Size = UDim2.fromOffset(200, 520), BackgroundTransparency = 1, Parent = bodyView })
UI.list(regionCol, 8)
local regionDetail = UI.panel({ Position = UDim2.fromOffset(RX, TOP), Size = UDim2.fromOffset(RW, CONTENT_H), Parent = bodyView }, { raised = true, ornament = false })
UI.padding(regionDetail, 18, 22)
local detailList = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = regionDetail })
UI.list(detailList, 6)
UI.text("Small", "Body modifications are not in the game yet. The regions and their slots are, so upgrades found later will plug straight in.", {
	Position = UDim2.fromOffset(724, TOP + 560),
	Size = UDim2.fromOffset(200, 120),
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	FontFace = UI.Font.BodyItalic,
	TextColor3 = C.Muted,
	TextSize = 12,
	Parent = bodyView,
})

local selectRegion -- forward
for i, r in ipairs(BODY.Regions) do
	local b, label = UI.button(r.name, function() selectRegion(r.id) end, { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 50), Parent = regionCol }, "ghost")
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Position = UDim2.fromOffset(16, 0)
	label.Size = UDim2.new(1, -16, 1, 0)
	local count = UI.text("Number", "", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(150, 18), -- [ElysiumFight] room for the condition word
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.Muted,
		TextSize = 12,
		Parent = b,
	})
	b.SelectionGained:Connect(function()
		if pv then pv:hoverRegionId(r.id) end
	end)
	b.MouseEnter:Connect(function() if pv then pv:hoverRegionId(r.id) end end)
	b.MouseLeave:Connect(function() if pv then pv:hoverRegionId(nil) end end)
	regionButtons[r.id] = { button = b, label = label, count = count }
end

---------------------------------------------------------------------------
-- Footer: control hints
---------------------------------------------------------------------------
local foot = UI.new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 32, 1, -18),
	Size = UDim2.new(1, -64, 0, 24),
	BackgroundTransparency = 1,
	Parent = panel,
})
UI.list(foot, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
local function footHints()
	for _, c in ipairs(foot:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local list
	if UI.isGamepad() then
		list = { { "A", "Select / wear" }, { "X", "Take off" }, { "LB RB", "Tabs" }, { "RS", "Turn" }, { "LT RT", "Zoom" }, { "B", "Back / close" } }
	elseif UI.isTouch() then
		list = { { "Tap", "A slot, then an item to wear" }, { "Drag", "The figure to turn it" }, { "Pinch", "Zoom" } }
	else
		list = { { "LMB", "Wear / pick a slot" }, { "RMB", "Take off" }, { "Drag", "Items onto slots, or the figure to turn it" }, { "Wheel", "Zoom" }, { CFG.OpenKey, "Close" } }
	end
	local order = 0
	for _, h in ipairs(list) do
		order += 1
		UI.keycap(h[1], { LayoutOrder = order, Parent = foot })
		order += 1
		UI.text("Caption", h[2], { LayoutOrder = order, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), Parent = foot })
		order += 1
		UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.fromOffset(12, 1), Parent = foot })
	end
	lbCap.Visible = UI.isGamepad()
	rbCap.Visible = UI.isGamepad()
	previewHint.Text = UI.isTouch() and "Drag to turn · pinch to zoom"
		or (UI.isGamepad() and "Right stick to turn · triggers to zoom" or "Drag to turn · wheel to zoom")
end
footHints()
UI.InputModeChanged:Connect(footHints)

---------------------------------------------------------------------------
-- Tooltips and comparison
---------------------------------------------------------------------------
local function fmtStat(id, v)
	for _, st in ipairs(EQ.Stats) do
		if st.id == id then return string.format(st.fmt, v) end
	end
	return tostring(v)
end

-- which slot an item would go in if clicked now
local function targetSlotFor(def)
	if selectedSlot and EQ.fits(def, selectedSlot) then return selectedSlot end
	local fitting = EQ.slotsFor(def)
	local eq = shownEquipment()
	for _, id in ipairs(fitting) do
		if not eq[id] then return id end
	end
	return fitting[1]
end

local function paintStats(compare)
	local now = EQ.totals(shownEquipment())
	local bodyT = BODY.totals(state and state.body)
	for k, v in pairs(bodyT) do now[k] = (now[k] or 0) + v end
	for id, row in pairs(statRows) do
		local v = now[id] or 0
		row.value.Text = string.format(row.fmt, v)
		row.value.TextColor3 = v == 0 and C.Muted or C.Ink
		local d = compare and ((compare[id] or 0) + (bodyT[id] or 0) - v) or 0
		if math.abs(d) > 0.001 then
			row.delta.Text = (d > 0 and "▲ " or "▼ ") .. string.format(row.fmt, math.abs(d)):gsub("^%+", "")
			row.delta.TextColor3 = d > 0 and C.Accent2 or C.Danger
		else
			row.delta.Text = ""
		end
	end
end

local function paintSets(withEq)
	for _, c in ipairs(setsList:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local sets = EQ.setsWorn(withEq or shownEquipment())
	if #sets == 0 then
		UI.text("Small", "Wear two or more pieces of a set for its bonuses.", { FontFace = UI.Font.BodyItalic, TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 20), Parent = setsList })
		return
	end
	for i, set in ipairs(sets) do
		local head = UI.text("Subheading", ("%s  <font color=\"#9b8e76\" size=\"14\">%d / %d</font>"):format(set.name, set.worn, set.size), {
			LayoutOrder = i * 10, TextSize = 19, Size = UDim2.new(1, 0, 0, 24), Parent = setsList,
		})
		head.TextColor3 = C.Ink
		for j, b in ipairs(set.bonuses) do
			UI.text("Small", ("%s  (%d)  %s"):format(b.on and "◆" or "◇", b.pieces, b.text), {
				LayoutOrder = i * 10 + j,
				TextSize = 13,
				TextColor3 = b.on and C.Accent2 or C.Muted,
				Size = UDim2.new(1, 0, 0, 18),
				Parent = setsList,
			})
		end
	end
end

local function tooltipFor(def, anchor, slotId, equipped)
	if not def then return end
	local rarity = UI.Rarity[def.rarity] or UI.Rarity.common
	local stats = {}
	local current = (not equipped) and slotId and EQ.itemAt(shownEquipment(), slotId) or nil
	for _, st in ipairs(EQ.Stats) do
		local v = def.stats and def.stats[st.id] or 0
		local cv = current and current.stats and current.stats[st.id] or 0
		if v ~= 0 or cv ~= 0 then
			local text = string.format(st.fmt, v)
			if current and math.abs(v - cv) > 0.001 then
				text ..= (v > cv and "  ▲" or "  ▼") .. string.format(st.fmt, math.abs(v - cv)):gsub("^%+", "")
			end
			table.insert(stats, { st.name, text })
		end
	end
	table.insert(stats, { "Weight", ("%g"):format(def.weight or 0) })
	if def.id == EQ.CFG.LockedRing then
		local cracks = (state and state.cracks) or player:GetAttribute("RingCracks") or 0
		table.insert(stats, { "Cracks", ("%d of 5"):format(cracks) })
	end
	local body = def.desc
	if def.set and EQ.Sets[def.set] then
		local set = EQ.Sets[def.set]
		local lines = {}
		for _, b in ipairs(set.bonuses) do table.insert(lines, ("(%d) %s"):format(b.pieces, b.text)) end
		body ..= ("\n\nSet: %s\n%s"):format(set.name, table.concat(lines, "   "))
	end
	if def.kind == "armor" and def.slot == "Helmet" then
		body ..= def.hidesHair and "\n\nHides hair (change it with the Hair button)." or ""
	end
	local hint
	if def.locked then
		hint = "Bound: it cannot be taken off"
	elseif equipped then
		hint = UI.isGamepad() and "X to take off" or (UI.isTouch() and "Take off with the button above the pack" or "Right-click to take off")
	elseif current then
		hint = "Replaces " .. current.name
	else
		hint = UI.isGamepad() and "A to wear" or (UI.isTouch() and "Tap to wear" or "Click to wear")
	end
	UI.showTooltip({
		title = def.name,
		titleColor = rarity.color,
		caption = rarity.name .. "  ·  " .. (def.caption or def.kind),
		body = body,
		stats = stats,
		hint = hint,
	}, (UI.InputMode ~= "mouse") and anchor or nil)
end

local function previewCompare(def, slotId)
	if not slotId then
		paintStats(nil)
		paintSets(nil)
		return
	end
	local eq = shownEquipment()
	local with = copy(eq)
	with[slotId] = def and { id = def.id } or false
	paintStats(EQ.totals(with))
	paintSets(with)
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local hoveredTile

local function renderSlots()
	local eq = shownEquipment()
	for id, t in pairs(slotTiles) do
		local def = EQ.itemAt(eq, id)
		paintTile(t, def, { selected = selectedSlot == id, hovered = hoveredTile == t })
		if t.locked then
			t.stroke.Color = C.Accent
			t.stroke.Thickness = 2
		end
	end
	if ringPips then
		local cracks = (state and state.cracks) or player:GetAttribute("RingCracks") or 0
		for i, p in ipairs(ringPips) do p.BackgroundColor3 = i <= cracks and C.Danger or C.Accent end
	end
end

local TYPE_ORDER = {}
for i, s in ipairs(EQ.Slots) do
	if not TYPE_ORDER[s.type] then TYPE_ORDER[s.type] = i end
end
local function packEntries()
	local out = {}
	if not inv then return out end
	for _, cname in ipairs({ "bag", "bar" }) do
		for i, s in ipairs(inv[cname] or {}) do
			local def = s and DEF[s.id]
			if EQ.isEquipment(def) and (not selectedSlot or EQ.fits(def, selectedSlot)) then
				table.insert(out, { container = cname, index = i, def = def })
			end
		end
	end
	table.sort(out, function(a, b)
		if a.def.slot ~= b.def.slot then
			return (TYPE_ORDER[a.def.slot] or 99) < (TYPE_ORDER[b.def.slot] or 99)
		end
		return a.def.name < b.def.name
	end)
	return out
end

local bindPackTile -- forward
local function renderPack()
	for _, t in ipairs(packTiles) do t.button:Destroy() end
	packTiles = {}
	local entries = packEntries()
	for i, e in ipairs(entries) do
		local t = makeTile(packScroll, CFG.PackTile, { LayoutOrder = i, Name = "Pack" .. i })
		t.entry = e
		paintTile(t, e.def)
		bindPackTile(t)
		table.insert(packTiles, t)
	end
	if selectedSlot then
		filterLabel.Text = "Showing what fits: " .. EQ.SlotTypes[EQ.SlotById[selectedSlot].type].name
		showAllButton.Visible = true
		takeOffButton.Visible = shownEquipment()[selectedSlot] and selectedSlot ~= "Ring1" or false
	else
		filterLabel.Text = ""
		showAllButton.Visible = false
		takeOffButton.Visible = false
	end
	packEmpty.Visible = #entries == 0
	packEmpty.Text = selectedSlot and "Nothing in your pack fits there." or "Nothing wearable in your pack."
end

local function renderWho()
	if not state then return end
	local race = RACES[state.race]
	whoLabel.Text = string.upper((state.name or player.DisplayName) .. "  ·  " .. (race and race.name or state.race or ""))
end

local function paintRegionButtons()
	local body = state and state.body or {}
	for id, rb in pairs(regionButtons) do
		local r = BODY.RegionById[id]
		local used = 0
		for _ in pairs(body[id] or {}) do used += 1 end
		rb.count.Text = ("%d / %d"):format(used, #r.slots)
		do -- [ElysiumFight] limb condition next to the slot count
			local cond = LIMB.describe(player.Character, id)
			if cond and cond.cond.id ~= "healthy" then
				rb.count.Text = ('<font color="#%s">%s</font>   %s'):format(cond.cond.color:ToHex(), string.upper(cond.cond.word), rb.count.Text)
			end
		end
		rb.label.TextColor3 = id == selectedRegion and C.AccentHi or C.Ink
		local stroke = rb.button:FindFirstChildOfClass("UIStroke")
		if stroke then stroke.Color = id == selectedRegion and C.Accent or C.Line end
	end
end

local function renderRegionDetail()
	for _, c in ipairs(detailList:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local r = BODY.RegionById[selectedRegion]
	if not r then return end
	local order = 0
	local function add(inst)
		order += 1
		inst.LayoutOrder = order
		inst.Parent = detailList
		return inst
	end
	add(UI.text("Title", r.name, { TextSize = 34, Size = UDim2.new(1, 0, 0, 40) }))
	if r.desc ~= "" then
		add(UI.text("Small", r.desc, { FontFace = UI.Font.BodyItalic, TextColor3 = C.Muted, TextWrapped = true, Size = UDim2.new(1, 0, 0, 22) }))
	end
	do -- [ElysiumFight] condition of this region (limb damage)
		local ch = player.Character
		local held = ch and LIMB_WEAPONS[ch:GetAttribute("Weapon") or ""]
		local cond = LIMB.describe(ch, r.id, held and held.TwoHanded == true)
		if cond then
			add(UI.divider({ Size = UDim2.new(1, 0, 0, 14) }, { align = "left" }))
			local head = add(UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22) }))
			UI.text("Label", "Condition", { Size = UDim2.new(0.5, 0, 1, 0), Parent = head })
			UI.text("Label", cond.cond.word .. ("  %d / %d"):format(cond.hp, LIMB.CFG.MaxHP), {
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0.5, 0, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = cond.cond.color, Parent = head,
			})
			local barBack = add(UI.new("Frame", { Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = C.Black, BorderSizePixel = 0 }))
			UI.stroke(barBack, C.Line)
			UI.new("Frame", { Size = UDim2.new(math.clamp(cond.hp / LIMB.CFG.MaxHP, 0, 1), 0, 1, 0), BackgroundColor3 = cond.cond.color, BorderSizePixel = 0, Parent = barBack })
			if #cond.lines == 0 then
				add(UI.text("Small", "No lasting harm.", { FontFace = UI.Font.BodyItalic, TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 20) }))
			end
			for _, line in ipairs(cond.lines) do
				add(UI.text("Small", "·  " .. line, { TextSize = 13, Size = UDim2.new(1, 0, 0, 18) }))
			end
		end
	end
	add(UI.divider({ Size = UDim2.new(1, 0, 0, 14) }, { align = "left" }))
	add(UI.text("Label", "Upgrade slots", { Size = UDim2.new(1, 0, 0, 20) }))
	local body = state and state.body or {}
	for _, s in ipairs(r.slots) do
		local kind = BODY.SlotKinds[s.kind]
		local installed = body[r.id] and body[r.id][s.id]
		local u = installed and BODY.Upgrades[installed.id]
		local row = add(UI.new("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = C.Black, BackgroundTransparency = 0.5, BorderSizePixel = 0 }))
		UI.corner(row, 2)
		UI.stroke(row, u and C.Accent2 or C.Line)
		UI.padding(row, 8, 14)
		UI.new("Frame", {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(10, 10), Rotation = 45,
			BackgroundColor3 = u and C.Accent2 or C.Line, BorderSizePixel = 0, Parent = row,
		})
		UI.text("Subheading", u and ("%s  <font size=\"14\" color=\"#9b8e76\">rank %d</font>"):format(u.name, installed.rank or 1) or "Empty", {
			Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -140, 0, 24), TextSize = 19,
			TextColor3 = u and C.Ink or C.Muted, Parent = row,
		})
		UI.text("Caption", kind and kind.name or s.kind, {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 2), Size = UDim2.fromOffset(120, 16),
			TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Accent, Parent = row,
		})
		UI.text("Small", u and u.desc or (kind and kind.desc or ""), {
			Position = UDim2.fromOffset(22, 26), Size = UDim2.new(1, -22, 0, 20), TextSize = 12,
			TextColor3 = C.Muted, TextWrapped = true, Parent = row,
		})
	end
	-- upgrades that could go here (none can be had yet)
	local known = {}
	for _, u in pairs(BODY.Upgrades) do
		if table.find(u.regions, r.id) then table.insert(known, u) end
	end
	table.sort(known, function(a, b) return a.name < b.name end)
	if #known > 0 then
		add(UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 10) }))
		add(UI.text("Label", "Known modifications", { Size = UDim2.new(1, 0, 0, 20) }))
		for _, u in ipairs(known) do
			local rarity = UI.Rarity[u.rarity] or UI.Rarity.common
			local line = add(UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40) }))
			UI.text("Body", u.name, { Size = UDim2.new(0.6, 0, 0, 20), TextColor3 = u.enabled == false and C.Muted or rarity.color, Parent = line })
			UI.text("Caption", (u.enabled == false and "Not yet found  ·  " or "") .. (BODY.SlotKinds[u.kind] and BODY.SlotKinds[u.kind].name or u.kind), {
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 2), Size = UDim2.fromOffset(220, 16),
				TextXAlignment = Enum.TextXAlignment.Right, Parent = line,
			})
			local st = {}
			for k, v in pairs(u.stats or {}) do table.insert(st, ("%s %s"):format(fmtStat(k, v), k)) end
			UI.text("Small", table.concat(st, ", ") .. ((u.maxRank or 1) > 1 and ("  ·  up to rank %d"):format(u.maxRank) or ""), {
				Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 18), TextSize = 12, TextColor3 = C.Muted, Parent = line,
			})
		end
	end
	paintRegionButtons()
end

function selectRegion(id)
	selectedRegion = id
	if pv then pv:selectRegion(id) end
	renderRegionDetail()
end

local function regionTints()
	local map = {}
	for regionId, slots in pairs(state and state.body or {}) do
		for _, e in pairs(slots) do
			local u = BODY.Upgrades[e.id]
			if u then map[regionId] = u.tint or BODY.CFG.Installed break end
		end
	end
	-- [ElysiumFight] hurt regions glow in their condition colour (over upgrades)
	for _, id in ipairs(LIMB.Regions) do
		local cond = LIMB.describe(player.Character, id)
		if cond and cond.cond.id ~= "healthy" then map[id] = cond.cond.color end
	end
	return map
end

---------------------------------------------------------------------------
-- Preview model
---------------------------------------------------------------------------
local function dressPreview()
	if not (pv and pv.model) then return end
	local x = pv.xray
	if x then pv:setXray(false) end
	VIS.apply(pv.model, shownEquipment(), shownLook(), { shadows = false })
	if x then pv:setXray(true) end
	pv:setRegionTints(regionTints())
end

local function rebuildPreview()
	if not pv then return end
	local char = player.Character
	if not (char and char:FindFirstChild("UpperTorso")) then
		pv:setModel(nil)
		return
	end
	local clone = Preview.cloneCharacter(char)
	if not clone then return end
	local armor = clone:FindFirstChild(VIS.CFG.ModelName)
	if armor then armor:Destroy() end
	pv:setModel(clone)
	dressPreview()
	pv:selectRegion(tab == "Body" and selectedRegion or nil)
end

local function renderAll()
	renderWho()
	renderSlots()
	renderPack()
	paintStats(nil)
	paintSets(nil)
	refreshHairButton()
	if tab == "Body" then renderRegionDetail() end
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
local function predictEquip(def, slotId, fromEntry)
	local before = shownEquipment()
	local eq = copy(before)
	eq[slotId] = { id = def.id }
	predicted = eq
	-- the item leaves the pack (what was worn takes its place) until the server's answer redraws it
	if fromEntry and inv and inv[fromEntry.container] then
		local old = before[slotId]
		inv[fromEntry.container][fromEntry.index] = old and { id = old.id, count = 1 } or false
	end
	dressPreview()
	renderSlots()
	renderPack()
	paintStats(nil)
	paintSets(nil)
end

local function wear(entry, slotId)
	local def = entry.def
	slotId = slotId or targetSlotFor(def)
	if not slotId then return end
	if not EQ.fits(def, slotId) then
		return
	end
	remote:FireServer("Equip", entry.container, entry.index, slotId)
	predictEquip(def, slotId, entry)
	UI.hideTooltip()
end

local function takeOff(slotId)
	if not slotId or slotId == "Ring1" then return end
	local eq = shownEquipment()
	if not eq[slotId] then return end
	remote:FireServer("Unequip", slotId)
	local p = copy(eq)
	p[slotId] = false
	predicted = p
	dressPreview()
	renderSlots()
	renderPack()
	paintStats(nil)
	paintSets(nil)
	UI.hideTooltip()
end

local function moveSlot(fromId, toId)
	local eq = shownEquipment()
	local e = eq[fromId]
	if not e or fromId == toId or fromId == "Ring1" or toId == "Ring1" then return end
	if not EQ.fits(DEF[e.id], toId) then return end
	remote:FireServer("Move", fromId, toId)
	local p = copy(eq)
	p[fromId], p[toId] = p[toId], e
	predicted = p
	dressPreview()
	renderSlots()
end

local function selectSlot(id)
	if selectedSlot == id then id = nil end
	selectedSlot = id
	renderSlots()
	renderPack()
end

takeOffButton.Activated:Connect(function() takeOff(selectedSlot) end)
showAllButton.Activated:Connect(function() selectSlot(nil) end)

---------------------------------------------------------------------------
-- Drag and drop (mouse and touch)
---------------------------------------------------------------------------
local dragRoot = UI.screen("ElysiumEquipDrag", 95)
local drag -- { kind = "pack" | "slot", entry =, slotId =, def =, start =, ghost =, moved = }
local suppressClick = false

-- pointer position in GUI space (AbsolutePosition does not count the top bar inset)
local function screenPos(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		return Vector2.new(input.Position.X, input.Position.Y)
	end
	return UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
end
local function inside(gui, pos)
	if not (gui and gui.Visible) then return false end
	local p, s = gui.AbsolutePosition, gui.AbsoluteSize
	return pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y
end

local function beginDrag(kind, input, data)
	if drag then return end
	drag = { kind = kind, start = screenPos(input), moved = false }
	for k, v in pairs(data) do drag[k] = v end
end

UserInputService.InputChanged:Connect(function(input)
	if not (drag and isOpen) then return end
	local t = input.UserInputType
	if t ~= Enum.UserInputType.MouseMovement and t ~= Enum.UserInputType.Touch then return end
	local pos = screenPos(input)
	if not drag.moved and (pos - drag.start).Magnitude > CFG.DragThreshold then
		drag.moved = true
		UI.hideTooltip()
		local k = (root:FindFirstChildOfClass("UIScale") and root:FindFirstChildOfClass("UIScale").Scale or 1)
		local ghost = UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(CFG.PackTile * fitScale, CFG.PackTile * fitScale),
			BackgroundColor3 = C.Panel2,
			BackgroundTransparency = 0.1,
			ZIndex = 50,
			Parent = dragRoot,
		})
		UI.corner(ghost, 2)
		UI.stroke(ghost, C.AccentHi, 2)
		local holder = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), ZIndex = 51, Parent = ghost })
		UI.itemIcon(drag.def, holder)
		drag.ghost = ghost
		drag.k = k
	end
	if drag.ghost then
		local k = drag.k or 1
		drag.ghost.Position = UDim2.fromOffset(pos.X / k, pos.Y / k)
		-- light the slot under the pointer if the item fits it
		renderSlots()
		for id, tile in pairs(slotTiles) do
			if inside(tile.button, pos) and EQ.fits(drag.def, id) then
				tile.stroke.Color = C.AccentHi
				tile.stroke.Thickness = 2
			end
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if not drag then return end
	local t = input.UserInputType
	if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end
	local d = drag
	drag = nil
	if d.ghost then d.ghost:Destroy() end
	if not d.moved then return end
	suppressClick = true
	task.defer(function() suppressClick = false end)
	local pos = screenPos(input)
	if d.kind == "pack" then
		for id, tile in pairs(slotTiles) do
			if inside(tile.button, pos) and tile.button:IsDescendantOf(equipView) and equipView.Visible then
				if EQ.fits(d.def, id) then wear(d.entry, id) end
				renderSlots()
				return
			end
		end
		if inside(previewBox, pos) then wear(d.entry, nil) end
	elseif d.kind == "slot" then
		for id, tile in pairs(slotTiles) do
			if inside(tile.button, pos) then
				if id ~= d.slotId then moveSlot(d.slotId, id) end
				renderSlots()
				return
			end
		end
		if inside(packBox, pos) then takeOff(d.slotId) end
	end
	renderSlots()
end)

---------------------------------------------------------------------------
-- Tile input
---------------------------------------------------------------------------
for id, t in pairs(slotTiles) do
	local b = t.button
	local function hover(on)
		hoveredTile = on and t or (hoveredTile ~= t and hoveredTile or nil)
		local def = EQ.itemAt(shownEquipment(), id)
		if on and def then
			tooltipFor(def, b, id, true)
			if not def.locked then previewCompare(nil, id) end
		elseif on then
			UI.showTooltip({ title = EQ.SlotTypes[t.slot.type].name, caption = "Empty slot", body = EQ.SlotTypes[t.slot.type].note or "Pick it to see what in your pack fits." }, UI.InputMode ~= "mouse" and b or nil)
		else
			UI.hideTooltip()
			previewCompare(nil, nil)
		end
		renderSlots()
	end
	b.MouseEnter:Connect(function() hover(true) end)
	b.MouseLeave:Connect(function() hover(false) end)
	b.SelectionGained:Connect(function() hover(true) end)
	b.SelectionLost:Connect(function() hover(false) end)
	b.Activated:Connect(function()
		if suppressClick then return end
		if t.locked then
			UI.tween(t.scale, 0.05, { Scale = 0.94 })
			task.delay(0.06, function() UI.tween(t.scale, UI.Motion.Fast, { Scale = 1 }, Enum.EasingStyle.Back) end)
			return
		end
		selectSlot(id)
		if UI.isGamepad() and selectedSlot and packTiles[1] then UI.select(packTiles[1].button) end
	end)
	b.MouseButton2Click:Connect(function() takeOff(id) end)
	b.InputBegan:Connect(function(input)
		local ty = input.UserInputType
		if (ty == Enum.UserInputType.MouseButton1 or ty == Enum.UserInputType.Touch) and not t.locked then
			local def = EQ.itemAt(shownEquipment(), id)
			if def then beginDrag("slot", input, { slotId = id, def = def }) end
		end
	end)
end

function bindPackTile(t)
	local b, e = t.button, t.entry
	local function hover(on)
		if on then
			local slot = targetSlotFor(e.def)
			tooltipFor(e.def, b, slot, false)
			previewCompare(e.def, slot)
			paintTile(t, e.def, { hovered = true })
		else
			UI.hideTooltip()
			previewCompare(nil, nil)
			if b.Parent then paintTile(t, e.def) end
		end
	end
	b.MouseEnter:Connect(function() hover(true) end)
	b.MouseLeave:Connect(function() hover(false) end)
	b.SelectionGained:Connect(function() hover(true) end)
	b.SelectionLost:Connect(function() hover(false) end)
	b.Activated:Connect(function()
		if suppressClick then return end
		local wasSelected = selectedSlot
		wear(e, nil)
		-- gamepad: back to the slot that was being filled
		if UI.isGamepad() then
			local tile = slotTiles[wasSelected or targetSlotFor(e.def) or "Helmet"]
			selectedSlot = nil
			renderPack()
			if tile then UI.select(tile.button) end
		end
	end)
	b.InputBegan:Connect(function(input)
		local ty = input.UserInputType
		if ty == Enum.UserInputType.MouseButton1 or ty == Enum.UserInputType.Touch then
			beginDrag("pack", input, { entry = e, def = e.def })
		end
	end)
end

---------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------
function setTab(name)
	tab = name
	for n, b in pairs(tabButtons) do
		local on = n == name
		local label = b:FindFirstChild("Label")
		if label then label.TextColor3 = on and C.AccentHi or C.Ink end
		local stroke = b:FindFirstChildOfClass("UIStroke")
		if stroke then stroke.Color = on and C.Accent or C.Line end
	end
	equipView.Visible = name == "Equipment"
	bodyView.Visible = name == "Body"
	UI.hideTooltip()
	-- the figure moves left on the Body tab, where the armor column is not needed
	UI.tween(previewBox, UI.Motion.Base, {
		Position = UDim2.fromOffset(name == "Body" and 32 or 144, TOP),
		Size = UDim2.fromOffset(name == "Body" and 672 or 560, CONTENT_H),
	})
	if pv then
		pv:setXray(name == "Body")
		pv:selectRegion(name == "Body" and selectedRegion or nil)
		xrayLabel.Text = pv.xray and "X-RAY: ON" or "X-RAY: OFF"
	end
	regionLabel.Text = ""
	refreshHairButton()
	if name == "Body" then
		renderRegionDetail()
		local rb = regionButtons[selectedRegion]
		if rb then UI.select(rb.button) end
	else
		local tile = slotTiles.Helmet
		if tile then UI.select(tile.button) end
	end
end

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
local stick, trigL, trigR = Vector2.zero, 0, 0
local function bindGamepad(on)
	local name = "ElysiumEquipmentPad"
	if not on then
		ContextActionService:UnbindAction(name)
		return
	end
	ContextActionService:BindActionAtPriority(name, function(_, st, input)
		local k = input.KeyCode
		if k == Enum.KeyCode.Thumbstick2 then
			stick = Vector2.new(input.Position.X, input.Position.Y)
		elseif k == Enum.KeyCode.ButtonL2 then
			trigL = input.Position.Z
		elseif k == Enum.KeyCode.ButtonR2 then
			trigR = input.Position.Z
		elseif st == Enum.UserInputState.Begin then
			if k == Enum.KeyCode.ButtonL1 or k == Enum.KeyCode.ButtonR1 then
				setTab(tab == "Equipment" and "Body" or "Equipment")
			elseif k == Enum.KeyCode.ButtonX and tab == "Equipment" then
				local sel = GuiService.SelectedObject
				for id, t in pairs(slotTiles) do
					if t.button == sel then takeOff(id) break end
				end
			end
		end
		if st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel then
			if k == Enum.KeyCode.Thumbstick2 then stick = Vector2.zero end
			if k == Enum.KeyCode.ButtonL2 then trigL = 0 end
			if k == Enum.KeyCode.ButtonR2 then trigR = 0 end
		end
		if pv then pv:setGamepad(stick, trigR - trigL) end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 20,
		Enum.KeyCode.Thumbstick2, Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonR2,
		Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonX)
end

local setOpen, hookPreview
local function inventoryHook()
	local s = player:FindFirstChild("PlayerScripts") and player.PlayerScripts:FindFirstChild("InventoryClient")
	return s and s:FindFirstChild("ToggleInventory")
end

function setOpen(open)
	if open == isOpen then return end
	if open then
		if not player.Character or UI.Overlay.Menu then return end
		if UI.Overlay.Inventory then
			-- swap from the inventory to this screen
			local hook = inventoryHook()
			if hook then hook:Fire() end
			task.delay(0.05, function() setOpen(true) end)
			return
		end
		if UI.anyOverlay("Equipment") then return end
	end
	isOpen = open
	UI.setOverlay("Equipment", open)
	UI.hideTooltip()
	if open then
		gui.Enabled = true
		fit()
		if not pv then
			pv = Preview.new(previewHolder)
			hookPreview()
		end
		pv:resetView()
		pv:captureWheel(true)
		rebuildPreview()
		remote:FireServer("Request")
		invRemote:FireServer("Request")
		renderAll()
		setTab(tab)
		dim.BackgroundTransparency = 1
		UI.tween(dim, UI.Motion.Base, { BackgroundTransparency = 0.3 })
		panelScale.Scale = fitScale * 0.96
		UI.tween(panelScale, UI.Motion.Base, { Scale = fitScale })
		blur.Enabled = true
		UI.tween(blur, UI.Motion.Base, { Size = CFG.BlurSize })
		bindGamepad(true)
	else
		selectedSlot = nil
		drag = nil
		bindGamepad(false)
		if pv then
			pv:captureWheel(false)
			pv:setGamepad(nil, nil)
		end
		UI.clearSelection()
		UI.tween(blur, UI.Motion.Fast, { Size = 0 })
		task.delay(UI.Motion.Fast, function()
			if not isOpen then blur.Enabled = false end
		end)
		gui.Enabled = false
	end
end

closeButton.Activated:Connect(function() setOpen(false) end)
dim.Activated:Connect(function()
	-- only a click outside the panel closes it (clicks on the 3D figure reach the dim too)
	local m = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	local p, sz = panel.AbsolutePosition, panel.AbsoluteSize
	local x, y = m.X, m.Y
	if x >= p.X and x <= p.X + sz.X and y >= p.Y and y <= p.Y + sz.Y then return end
	setOpen(false)
end)

---------------------------------------------------------------------------
-- Preview events (hover / pick a body region on the figure)
---------------------------------------------------------------------------
function hookPreview()
	pv.RegionHovered:Connect(function(id)
		local r = id and BODY.RegionById[id]
		regionLabel.Text = r and r.name or ""
		for rid, rb in pairs(regionButtons) do
			local stroke = rb.button:FindFirstChildOfClass("UIStroke")
			if stroke and rid ~= selectedRegion then stroke.Color = rid == id and C.LineHi or C.Line end
		end
	end)
	pv.RegionClicked:Connect(function(id)
		if tab ~= "Body" then setTab("Body") end
		selectRegion(id)
	end)
end

---------------------------------------------------------------------------
-- Server data
---------------------------------------------------------------------------
remote.OnClientEvent:Connect(function(event, data)
	if event ~= "Sync" then return end
	state = data
	predicted = nil
	predictedLook = nil
	if isOpen then
		dressPreview()
		renderAll()
	end
end)

invRemote.OnClientEvent:Connect(function(event, data)
	if event == "Sync" then
		inv = data
		if isOpen then renderPack() end
	end
end)

---------------------------------------------------------------------------
-- Keys, touch button, hooks
---------------------------------------------------------------------------
UserInputService.InputBegan:Connect(function(input, processed)
	if UserInputService:GetFocusedTextBox() then return end
	if UI.keyIs(input, CFG.OpenKey) and not processed then
		setOpen(not isOpen)
	elseif input.KeyCode == Enum.KeyCode.ButtonB and isOpen then
		if selectedSlot then
			local tile = slotTiles[selectedSlot]
			selectSlot(nil)
			if tile then UI.select(tile.button) end
		else
			setOpen(false)
		end
	elseif isOpen and (UI.keyIs(input, "M") or input.KeyCode == Enum.KeyCode.Escape) then
		setOpen(false)
	end
end)

-- the gamepad View/Select button (bound above Roblox's own use of it)
ContextActionService:BindActionAtPriority("ElysiumEquipmentOpen", function(_, st)
	if st ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
	if not player.Character or UI.Overlay.Menu then return Enum.ContextActionResult.Pass end
	setOpen(not isOpen)
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value + 10, CFG.GamepadOpen)

-- for the inventory's Equipment button and other scripts
local hook = Instance.new("BindableEvent")
hook.Name = "ToggleEquipment"
hook.Parent = script
hook.Event:Connect(function() setOpen(not isOpen) end)

-- [ElysiumFight] the Body tab follows limb damage live (at most twice a second)
do
	local pending = false
	local function watchLimbs(char)
		char.AttributeChanged:Connect(function(name)
			if not isOpen or pending then return end
			if name:sub(1, 5) ~= "Limb_" and name:sub(1, 11) ~= "LimbBroken_" then return end
			pending = true
			task.delay(0.5, function()
				pending = false
				if not isOpen then return end
				if tab == "Body" then renderRegionDetail() else paintRegionButtons() end
				if pv then pv:setRegionTints(regionTints()) end
			end)
		end)
	end
	player.CharacterAdded:Connect(watchLimbs)
	if player.Character then watchLimbs(player.Character) end
end

-- touch: a Gear button beside Bag and Menu (top right)
local touchRoot, touchGui = UI.screen("ElysiumEquipTouch", 12)
touchGui.Enabled = false
UI.button("Gear", function() setOpen(not isOpen) end, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -268, 0, 24),
	Size = UDim2.fromOffset(110, 50),
	Selectable = false,
	Parent = touchRoot,
}, "ghost")
local function refreshTouch()
	touchGui.Enabled = UI.isTouch() and player.Character ~= nil and not UI.Overlay.Menu
		and not UI.Overlay.Inventory and not isOpen
end
UI.InputModeChanged:Connect(refreshTouch)
UI.OverlayChanged:Connect(function(name, open)
	if name == "Menu" and open then setOpen(false) end
	refreshTouch()
end)

player.CharacterAdded:Connect(function(char)
	task.defer(refreshTouch)
	remote:FireServer("Request")
	-- the server dresses the body a moment after spawning; follow it if the menu is open
	char:WaitForChild("UpperTorso", 10)
	task.wait(0.6)
	if isOpen and player.Character == char then rebuildPreview() end
end)
player.CharacterRemoving:Connect(function()
	setOpen(false)
	task.defer(refreshTouch)
end)
player:GetAttributeChangedSignal("RingCracks"):Connect(function()
	if isOpen then renderSlots() end
end)
refreshTouch()
if player.Character then remote:FireServer("Request") end

-- Elysium Game design system installer, part 2 of 4. Run in Studio (Edit mode),
-- parts in order. Built by roblox/tools/build_install_design.py: do not edit.
-- Writes a script only when its live source is the one this was built against
-- (or it is already installed); anything else is skipped and reported.
local FORCE = {} -- e.g. { ["ReplicatedStorage.ElysiumUI"] = true } to overwrite a changed script
local report = {}
local function hash(s)
	local h = 5381
	local started = false
	for i = 1, #s do
		local b = string.byte(s, i)
		if b ~= 13 and (started or b ~= 10) then
			started = true
			h = (h * 33 + b) % 4294967296
		end
	end
	return h
end
local function put(path, class, expected, source)
	local parts = string.split(path, ".")
	local parent = game:GetService(parts[1])
	for i = 2, #parts - 1 do
		parent = parent and parent:FindFirstChild(parts[i])
	end
	if not parent then table.insert(report, "MISSING PARENT  " .. path) return end
	local name = parts[#parts]
	local s = parent:FindFirstChild(name)
	if not s then
		if expected ~= "new" then table.insert(report, "NOT FOUND, skipped  " .. path) return end
		s = Instance.new(class)
		s.Name = name
		s.Source = source
		s.Parent = parent
		table.insert(report, "created  " .. path)
		return
	end
	local live = hash(s.Source)
	if live == hash(source) then table.insert(report, "already installed  " .. path) return end
	if expected ~= "new" and live ~= expected and not FORCE[path] then
		table.insert(report, "CHANGED SINCE READ, skipped  " .. path)
		return
	end
	s.Source = source
	table.insert(report, "wrote  " .. path)
end
put("StarterPlayer.StarterPlayerScripts.EquipmentClient", "LocalScript", 4245114400, [==========[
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
	BackgroundTransparency = 1,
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


-- header
UI.text("WindowTitle", "Equipment", { Position = UDim2.fromOffset(32, 22), Size = UDim2.fromOffset(240, 46), Parent = panel })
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
-- [ElysiumSkills] opens the Skills window (SkillsClient)
UI.button("Skills", function()
	local sc = player.PlayerScripts:FindFirstChild("SkillsClient")
	local hook = sc and sc:FindFirstChild("ToggleSkills")
	if hook then hook:Fire() end
end, { LayoutOrder = 11, Size = UDim2.fromOffset(120, 38), Parent = tabRow }, "ghost")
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
	BackgroundColor3 = C.Surface2, -- recessed: the 3D preview
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Parent = panel,
})
UI.corner(previewBox, 3)
UI.stroke(previewBox, C.Line)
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
	TextColor3 = C.Ink,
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
		pips[i] = UI.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(3, 8), BackgroundColor3 = C.InkSoft, BorderSizePixel = 0, ZIndex = 4, Parent = row })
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
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 4, 1, -4),
		Size = UDim2.fromOffset(44, 7),
		BackgroundTransparency = 1,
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
	-- the border carries the grade from Fine upward; the wedges count it
	local gradeKey = def and r and UI.gradeKey(def.grade or def.rarity) or nil
	if t.gradeKey ~= gradeKey then
		t.gradeKey = gradeKey
		t.rarity:ClearAllChildren()
		if gradeKey then UI.grade(gradeKey, { Parent = t.rarity }, { pips = true, size = 7 }) end
	end
	t.rarity.Visible = gradeKey ~= nil
	local color = opts.selected and C.Wine or (opts.hovered and C.WineSoft) or (gradeKey and UI.gradeBorder(gradeKey)) or C.Rule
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
	t.empty.Text = UI.styleText("Caption", EQ.SlotTypes[s.type].name)
	if s.id == "Ring1" then
		-- the Ringbearer Ring: bound, gilt-framed, with the ring's cracks
		t.locked = true
		local glow = UI.new("Frame", {
			Name = "Glow",
			BackgroundColor3 = C.Gold,
			BackgroundTransparency = 1, -- the gold border alone marks the bound ring: no glow
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 0,
			Parent = t.button,
		})
		UI.corner(glow, 2)
		UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundColor3 = C.Wine,
			BorderSizePixel = 0,
			ZIndex = 5,
			Parent = t.button,
		})
		UI.text("Caption", "Bound", {
			Position = UDim2.fromOffset(5, 3),
			Size = UDim2.fromOffset(60, 12),
			TextSize = 10,
			TextColor3 = C.Ink,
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
		caption = def.caption or def.kind,
		grade = def.grade or def.rarity,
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
			t.stroke.Color = C.Gold -- the Ringbearer ring alone: a gold border
			t.stroke.Thickness = 1
		end
	end
	if ringPips then
		local cracks = (state and state.cracks) or player:GetAttribute("RingCracks") or 0
		for i, p in ipairs(ringPips) do p.BackgroundColor3 = i <= cracks and C.Alarm or C.InkSoft end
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
		rb.label.TextColor3 = C.Ink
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
	add(UI.text("WindowTitle", r.name, { Size = UDim2.new(1, 0, 0, 34) }))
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
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(4, 12),
			BackgroundColor3 = u and C.Accent2 or C.Line, BorderSizePixel = 0, Parent = row,
		})
		UI.text("Subheading", u and ("%s  <font size=\"14\" color=\"#9b8e76\">rank %d</font>"):format(u.name, installed.rank or 1) or "Empty", {
			Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -140, 0, 24), TextSize = 19,
			TextColor3 = u and C.Ink or C.Muted, Parent = row,
		})
		UI.text("Caption", kind and kind.name or s.kind, {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 2), Size = UDim2.fromOffset(120, 16),
			TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Ink, Parent = row,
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
		UI.stroke(ghost, C.Wine, 1)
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
		if label then label.TextColor3 = on and C.Ink or C.InkSoft end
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
		panelScale.Scale = fitScale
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
]==========])
put("StarterPlayer.StarterPlayerScripts.StyleClient", "LocalScript", 2879284220, [==========[
-- Elysium: Ringbearers — fighting style picker (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "StyleClient".
-- K (the printed letter), the "Fighting styles" button in the Equipment menu,
-- or the Styles button on touch opens it. Pick a weapon on the left, then a
-- style for it on the right. Styles you have not learned are shown greyed.
-- The server (StyleService) checks and saves the choice.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local STYLES = require(ReplicatedStorage:WaitForChild("FightingStyles"))
local remote = ReplicatedStorage:WaitForChild("StyleRemote")
local player = Players.LocalPlayer
local C = UI.Color

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
local CFG = {
	OpenKey = "K", -- printed letter
	PanelSize = Vector2.new(1180, 720),
	TouchButtonX = -386, -- beside the Gear button (-268) on touch
	WeaponNames = { Dagger = "Dagger", Sword = "Sword", Spear = "Spear", Greataxe = "Greataxe", Fists = "Bare hands" },
}

local data = { chosen = {}, known = {} }
local weapon = "Sword"
local isOpen = false

---------------------------------------------------------------------------
-- Screen
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumStyles", 33)
gui.Enabled = false
local dim = UI.new("TextButton", {
	AutoButtonColor = false, Text = "", Modal = true, Selectable = false,
	BackgroundColor3 = C.Bg, BackgroundTransparency = 1, BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1), Parent = root,
})
local panel = UI.panel({
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0),
	Size = UDim2.fromOffset(CFG.PanelSize.X, CFG.PanelSize.Y), Parent = root,
})
local panelScale = UI.new("UIScale", { Parent = panel })
local function fit()
	local s = root.AbsoluteSize
	local ui = root:FindFirstChildOfClass("UIScale")
	local k = ui and ui.Scale or 1
	panelScale.Scale = math.min(1, (s.X / k - 24) / CFG.PanelSize.X, (s.Y / k - 24) / CFG.PanelSize.Y)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()


UI.text("Title", "Fighting Styles", { Position = UDim2.fromOffset(32, 22), Size = UDim2.fromOffset(500, 46), Parent = panel })
UI.text("Small", "Each weapon can be fought in more than one way. Styles are learned from trainers and old masters; pick one per weapon.", {
	Position = UDim2.fromOffset(34, 70), Size = UDim2.fromOffset(820, 22), FontFace = UI.Font.BodyItalic, TextColor3 = C.Muted, Parent = panel,
})
local closeButton = UI.button("Close", nil, {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 26), Size = UDim2.fromOffset(110, 36), Parent = panel,
}, "ghost")
UI.divider({ Position = UDim2.fromOffset(32, 100), Size = UDim2.new(1, -64, 0, 9), Parent = panel })

-- weapons column
local weaponCol = UI.new("Frame", { Position = UDim2.fromOffset(32, 126), Size = UDim2.fromOffset(220, 560), BackgroundTransparency = 1, Parent = panel })
UI.list(weaponCol, 8)
-- styles column
local list = UI.new("ScrollingFrame", {
	Position = UDim2.fromOffset(280, 126), Size = UDim2.new(1, -312, 0, 560),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.Accent,
	AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = panel,
})
UI.list(list, 10)
local status = UI.text("Caption", "", {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 34, 1, -14), Size = UDim2.fromOffset(700, 16), TextColor3 = C.Accent2, Parent = panel,
})

local weaponButtons = {}
local render -- forward

for i, w in ipairs(STYLES.WeaponOrder) do
	local b, label = UI.button(CFG.WeaponNames[w] or w, function()
		weapon = w
		render()
	end, { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 50), Parent = weaponCol }, "ghost")
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Position = UDim2.fromOffset(16, 0)
	label.Size = UDim2.new(1, -16, 1, 0)
	local current = UI.text("Caption", "", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(110, 16),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Muted, Parent = b,
	})
	weaponButtons[w] = { button = b, label = label, current = current }
end

local function styleInUse(w)
	local id = data.chosen[w]
	local s = id and STYLES.ById[id]
	if s and data.known[id] then return s end
	return STYLES.ById[STYLES.BaseOf[w]]
end

function render()
	for w, wb in pairs(weaponButtons) do
		local s = styleInUse(w)
		wb.current.Text = s and string.upper(s.name) or ""
		wb.label.TextColor3 = w == weapon and C.AccentHi or C.Ink
		local stroke = wb.button:FindFirstChildOfClass("UIStroke")
		if stroke then stroke.Color = w == weapon and C.Accent or C.Line end
	end
	for _, ch in ipairs(list:GetChildren()) do
		if ch:IsA("GuiObject") then ch:Destroy() end
	end
	local inUse = styleInUse(weapon)
	local firstButton
	for i, s in ipairs(STYLES.ByWeapon[weapon] or {}) do
		local known = data.known[s.id] == true
		local using = inUse and inUse.id == s.id
		local rarity = UI.Rarity[s.rarity] or UI.Rarity.common
		local card = UI.new("Frame", {
			LayoutOrder = i, Size = UDim2.new(1, -8, 0, 132), BackgroundColor3 = C.Black,
			BackgroundTransparency = 0.45, BorderSizePixel = 0, Parent = list,
		})
		UI.corner(card, 2)
		UI.stroke(card, using and C.Accent or C.Line, using and 2 or 1)
		UI.padding(card, 12, 18)
		UI.text("Heading", s.name, {
			Size = UDim2.new(1, -200, 0, 30), TextColor3 = known and rarity.color or C.Muted, Parent = card,
		})
		UI.text("Caption", rarity.name .. "  ·  " .. (s.origin or ""), {
			Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, -200, 0, 16), Parent = card,
		})
		UI.text("Small", s.desc or "", {
			Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, -200, 0, 54), TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = known and C.Ink or C.Muted, Parent = card,
		})
		local chain = (s.Chain or (STYLES.resolve(weapon, nil) or {}).Chain or 4)
		UI.text("Caption", ("%d-hit combo"):format(chain), {
			AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(180, 16),
			TextXAlignment = Enum.TextXAlignment.Right, Parent = card,
		})
		if using then
			UI.text("Label", "In use", {
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 6), Size = UDim2.fromOffset(160, 20),
				TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Accent, Parent = card,
			})
		elseif known then
			local b = UI.button("Use", function()
				local ok, msg = remote:InvokeServer("Choose", weapon, s.id)
				status.Text = msg or ""
				status.TextColor3 = ok and C.Accent2 or C.Danger
				if ok then
					data.chosen[weapon] = (not s.base) and s.id or nil
					render()
				end
			end, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(150, 36), Parent = card }, "primary")
			firstButton = firstButton or b
		else
			UI.text("Label", s.weapon == "Fists" and "Needs the fist style" or "Not learned", {
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 6), Size = UDim2.fromOffset(180, 20),
				TextXAlignment = Enum.TextXAlignment.Right, Parent = card,
			})
		end
	end
	if UI.isGamepad() then UI.select(firstButton or weaponButtons[weapon].button) end
end

local function refresh()
	local ok, res = pcall(function() return remote:InvokeServer("Get") end)
	if ok and type(res) == "table" then
		data.chosen = res.chosen or {}
		data.known = res.known or {}
	end
	render()
end

local function setOpen(open)
	if open == isOpen then return end
	if open then
		if not player.Character or UI.Overlay.Menu then return end
		if UI.Overlay.Equipment then
			-- swap from the equipment screen to this one
			local eq = player.PlayerScripts:FindFirstChild("EquipmentClient")
			local hook = eq and eq:FindFirstChild("ToggleEquipment")
			if hook then hook:Fire() end
			task.delay(0.05, function() setOpen(true) end)
			return
		end
		if UI.anyOverlay("Styles") then return end
		-- start on the weapon in hand
		local held = player.Character:GetAttribute("Weapon")
		if held and STYLES.ByWeapon[held] then weapon = held end
	end
	isOpen = open
	UI.setOverlay("Styles", open)
	if open then
		gui.Enabled = true
		fit()
		status.Text = ""
		refresh()
	else
		UI.clearSelection()
		gui.Enabled = false
	end
end

closeButton.Activated:Connect(function() setOpen(false) end)
dim.Activated:Connect(function() setOpen(false) end)

UserInputService.InputBegan:Connect(function(input, processed)
	if UserInputService:GetFocusedTextBox() then return end
	if UI.keyIs(input, CFG.OpenKey) and not processed then
		setOpen(not isOpen)
	elseif isOpen and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape or UI.keyIs(input, "M")) then
		setOpen(false)
	end
end)

-- for the Equipment menu's "Fighting styles" button and other scripts
local hook = Instance.new("BindableEvent")
hook.Name = "ToggleStyles"
hook.Parent = script
hook.Event:Connect(function() setOpen(not isOpen) end)

-- touch: a Styles button beside Gear
local touchRoot, touchGui = UI.screen("ElysiumStylesTouch", 12)
touchGui.Enabled = false
UI.button("Styles", function() setOpen(not isOpen) end, {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, CFG.TouchButtonX, 0, 24), Size = UDim2.fromOffset(110, 50),
	Selectable = false, Parent = touchRoot,
}, "ghost")
local function refreshTouch()
	touchGui.Enabled = UI.isTouch() and player.Character ~= nil and not UI.anyOverlay()
end
UI.InputModeChanged:Connect(refreshTouch)
UI.OverlayChanged:Connect(function(name, open)
	if name == "Menu" and open then setOpen(false) end
	refreshTouch()
end)
player.CharacterAdded:Connect(function() task.defer(refreshTouch) end)
player.CharacterRemoving:Connect(function() setOpen(false) task.defer(refreshTouch) end)
refreshTouch()
]==========])
put("StarterPlayer.StarterPlayerScripts.ConditionClient", "LocalScript", 4124858955, [==========[
-- Elysium: Ringbearers — hit reactions, hurt animation and perception (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "ConditionClient".
--
-- For every character near the camera:
--   * hit reactions: a flinch shaped by the body region hit and the side the
--     blow came from, bigger for heavies and finishers, small through hyper
--     armor; recoil when parried, a beat when parrying, the arms giving when a
--     hit is blocked, a big stagger on a guard break, a fold when knocked back,
--     and a jolt when a limb breaks
--   * low-health idle: below 30% health the body hunches, the head drops,
--     breathing gets heavy and the free hand clutches the worst wound
--   * limps on hurt legs, broken arms hanging, a concussed sway
-- For your own character (perception, from the limb attributes LimbService sets):
--   * vision: the edges darken and blur as the eyes are hurt
--   * hearing: world sounds muffle (a SoundGroup with an equalizer), and you
--     sense enemies moving or attacking outside your view later and closer
--     (gilt markers at the screen edge, pointing where the noise is)
--   * low health: a red heartbeat pulse at the screen edges
--   * a call-out when one of your limbs breaks
-- Poses come from ReplicatedStorage.HitReactions and are written through
-- ReplicatedStorage.CharacterLayers, which CombatClient applies each frame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local LAYERS = require(ReplicatedStorage:WaitForChild("CharacterLayers"))
local REACT = require(ReplicatedStorage:WaitForChild("HitReactions"))
local LIMB = require(ReplicatedStorage:WaitForChild("LimbData"))
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local remote = ReplicatedStorage:WaitForChild("CombatRemote")
local player = Players.LocalPlayer
local C = UI.Color

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
local CFG = {
	AnimateRange = 160, -- studs from the camera; further characters are left alone
	ScanEvery = 0.5, -- seconds between looking for new characters
	WeightRate = 6, -- how fast hurt poses fade in and out
	-- perception
	HearRange = 55, -- studs you sense noise outside your view at full hearing
	SprintLoud = 1.6, -- sprinting and attacking carry further
	AttackLoud = 1.8,
	MoveSpeedMin = 4, -- slower than this makes no noise
	MarkerRadius = Vector2.new(0.36, 0.34), -- share of the screen the markers circle at
	MaxMarkers = 8,
	VisionBlur = 10, -- blur at zero vision
	VisionDark = 0.85, -- edge darkness at zero vision
	VisionDesat = 0.55,
	MuffleHigh = -42, -- equalizer dB at zero hearing
	MuffleMid = -14,
	MuffleVolume = 0.35, -- world volume at zero hearing
	HeartbeatSlow = 1.05, -- seconds per beat at the low-health line...
	HeartbeatFast = 0.55, -- ...and near death
	ConcussionRoll = 2.4, -- camera roll in degrees when concussed
	CalloutTime = 2.6,
}

local showCallout -- defined with the perception UI below
local function approach(cur, target, rate, dt) return cur + (target - cur) * (1 - math.exp(-rate * dt)) end

---------------------------------------------------------------------------
-- Tracked characters
---------------------------------------------------------------------------
local chars = {} -- [model] = { reactions = {}, w = {...}, phase = 0, lastSpeed = 0 }

local function info(model)
	local i = chars[model]
	if not i then
		i = { reactions = {}, low = 0, clutch = 0, limpL = 0, limpR = 0, brokenL = 0, brokenR = 0, conc = 0, phase = 0, t = 0 }
		chars[model] = i
		model.AncestryChanged:Connect(function(_, parent)
			if not parent then
				chars[model] = nil
				LAYERS.clear(model)
			end
		end)
		-- a limb that breaks jolts the body (every client sees the attribute)
		model.AttributeChanged:Connect(function(name)
			if name:sub(1, 11) == "LimbBroken_" and model:GetAttribute(name) == true then
				local region = name:sub(12)
				table.insert(i.reactions, { def = REACT.Event.Broke, t0 = os.clock(), scale = 1, mirror = false })
				if model == player.Character then
					showCallout(("Your %s is broken."):format(string.lower(LIMB.Names[region] or region)))
				end
			end
		end)
	end
	return i
end

local function isCharacter(m)
	return m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") and m:FindFirstChild("UpperTorso") and m:FindFirstChild("HumanoidRootPart")
end

task.spawn(function()
	while true do
		for _, m in ipairs(workspace:GetChildren()) do
			if not chars[m] and isCharacter(m) then info(m) end
		end
		task.wait(CFG.ScanEvery)
	end
end)

---------------------------------------------------------------------------
-- Reactions
---------------------------------------------------------------------------
-- side: +1 when `from` stands on the target's right, -1 left
local function sideOf(target, from)
	local tr = target and target:FindFirstChild("HumanoidRootPart")
	local fr = typeof(from) == "Instance" and from:FindFirstChild("HumanoidRootPart")
	if not (tr and fr) then return 1 end
	return tr.CFrame:PointToObjectSpace(fr.Position).X >= 0 and 1 or -1
end

local function react(target, def, scale, mirror)
	if not (typeof(target) == "Instance" and target.Parent and def) then return end
	local i = info(target)
	-- a new flinch replaces older ones of the same kind so they don't stack up wildly
	for k = #i.reactions, 1, -1 do
		if i.reactions[k].def == def then table.remove(i.reactions, k) end
	end
	table.insert(i.reactions, { def = def, t0 = os.clock(), scale = scale or 1, mirror = mirror })
	if #i.reactions > 4 then table.remove(i.reactions, 1) end
end

remote.OnClientEvent:Connect(function(event, a, b, region, kind, finisher)
	if event == "Hit" then
		-- a = target, b = attacker, region = body region (LimbService)
		local def = REACT.Region[region or "Torso"] or REACT.Region.Torso
		local scale = (finisher or kind == "Heavy") and REACT.CFG.HeavyScale or 1
		if typeof(a) == "Instance" and a:GetAttribute("CombatState") == "windup" then
			scale *= REACT.CFG.ArmoredScale -- hyper armor: it barely moves them
		end
		react(a, def, scale, def.mirror and sideOf(a, b) < 0)
	elseif event == "Blocked" then
		react(a, REACT.Event.Blocked, 1, false)
	elseif event == "Parry" then
		-- a parried b
		react(a, REACT.Event.Parry, 1, false)
		react(b, REACT.Event.Parried, 1, false)
	elseif event == "GuardBreak" then
		react(a, REACT.Event.GuardBreak, 1, false)
	elseif event == "Pushed" then
		react(a, REACT.Event.Pushed, 1, false)
	end
end)

-- 0..1(+overshoot) envelope of a reaction at time t since it started
local function envelope(def, t)
	local a, h, d = def.attack or 0.05, def.hold or 0, def.decay or 0.35
	if t < a then return math.sin(t / a * math.pi / 2) end
	t -= a
	if t < h then return 1 end
	t -= h
	if t >= d then return nil end
	local u = t / d
	local fall = 1 - u * u * (3 - 2 * u)
	return fall - REACT.CFG.Overshoot * math.sin(u * math.pi) * u
end

local function addPose(dst, pose, w, mirror)
	if w == 0 or not pose then return end
	for key, v in pairs(pose) do
		local p = dst[key]
		if not p then p = { 0, 0, 0 } dst[key] = p end
		p[1] += v[1] * w
		p[2] += (mirror and -v[2] or v[2]) * w
		p[3] += (mirror and -v[3] or v[3]) * w
	end
end

---------------------------------------------------------------------------
-- Per-frame: build each character's layers
---------------------------------------------------------------------------
local function legRatio(m, id)
	local hp = m:GetAttribute("Limb_" .. id)
	if hp == nil then return 1, false end
	return hp / LIMB.CFG.MaxHP, m:GetAttribute("LimbBroken_" .. id) == true
end

RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	local now = os.clock()
	for m, i in pairs(chars) do
		local hum = m:FindFirstChildOfClass("Humanoid")
		local root = m:FindFirstChild("HumanoidRootPart")
		if not (hum and root) then continue end
		if hum.Health <= 0 or (root.Position - camPos).Magnitude > CFG.AnimateRange then
			if LAYERS.peek(m) then LAYERS.clear(m) end
			continue
		end
		local s = LAYERS.get(m)
		local add, over, overW = {}, {}, {}
		local drop = 0
		i.t += dt

		-- 1. reactions
		for k = #i.reactions, 1, -1 do
			local r = i.reactions[k]
			local e = envelope(r.def, now - r.t0)
			if not e then
				table.remove(i.reactions, k)
			else
				addPose(add, r.def.pose, e * r.scale, r.mirror)
				drop += (r.def.drop or 0) * math.max(e, 0) * r.scale
			end
		end

		-- 2. state of the body
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local still = 1 - math.clamp(speed / 8, 0, 1)
		local state = m:GetAttribute("CombatState") or "idle"
		local swinging = state == "windup" or state == "recovery"
		local w = WEAPONS[m:GetAttribute("Weapon") or ""]
		local leftFree = not (w and w.TwoHanded)
		local ratio = hum.MaxHealth > 0 and hum.Health / hum.MaxHealth or 1
		if state == "downed" then ratio = 1 end -- the downed pose is its own thing

		-- 3. low-health idle
		local lowT = math.clamp((REACT.CFG.LowHealth - ratio) / REACT.CFG.LowHealth, 0, 1)
		lowT = lowT > 0 and (0.45 + 0.55 * lowT) or 0
		i.low = approach(i.low, lowT, CFG.WeightRate * 0.5, dt)
		if i.low > 0.01 then
			local k = i.low * (0.45 + 0.55 * still) * (swinging and 0.35 or 1)
			addPose(add, REACT.LowHealthAdd, k, false)
			-- heavy breathing: faster and deeper the worse it gets
			local rate = REACT.CFG.BreathRate + (REACT.CFG.HurtBreathRate - REACT.CFG.BreathRate) * i.low
			i.breath = ((i.breath or 0) + dt * rate) % 1
			addPose(add, REACT.Breath, math.sin(i.breath * math.pi * 2) * (0.6 + 1.4 * i.low), false)
			-- near death: the body sways as if about to fall
			if ratio < REACT.CFG.CriticalHealth then
				local sway = math.sin(i.t * 0.9) * 4 * i.low * still
				addPose(add, { R = { 0, 0, 1 }, W = { 0, 0, -0.6 } }, sway, false)
			end
		end
		-- the free hand clutches the worst wound while standing hurt
		local clutchT = (i.low > 0.2 and leftFree and not swinging and state ~= "stunned") and (i.low * still) or 0
		i.clutch = approach(i.clutch, clutchT, CFG.WeightRate, dt)
		if i.clutch > 0.01 then
			local worst = LIMB.worst(m) or "Torso"
			local pose = REACT.Clutch[worst] or REACT.Clutch.Torso
			for key, p in pairs(pose) do
				over[key] = p
				overW[key] = math.max(overW[key] or 0, i.clutch * 0.85)
			end
		end

		-- 4. broken arms hang
		local _, lb = legRatio(m, "LeftArm")
		local _, rb = legRatio(m, "RightArm")
		i.brokenL = approach(i.brokenL, (lb and leftFree) and REACT.BrokenArmWeight or 0, CFG.WeightRate, dt)
		i.brokenR = approach(i.brokenR, (rb and not swinging and state == "idle") and REACT.BrokenWeaponArmWeight or 0, CFG.WeightRate, dt)
		if i.brokenL > 0.01 then
			for key, p in pairs(REACT.BrokenArm.LeftArm) do
				over[key] = p
				overW[key] = math.max(overW[key] or 0, i.brokenL)
			end
		end
		if i.brokenR > 0.01 then
			for key, p in pairs(REACT.BrokenArm.RightArm) do
				over[key] = p
				overW[key] = math.max(overW[key] or 0, i.brokenR)
			end
		end

		-- 5. limp on a hurt leg: the hips dip and roll toward it on its step
		local function limpSev(id)
			local r, b = legRatio(m, id)
			if b then return 1 end
			return math.clamp((REACT.CFG.LimpFrom - r) / REACT.CFG.LimpFrom, 0, 1) * 0.8
		end
		i.limpL = approach(i.limpL, limpSev("LeftLeg"), CFG.WeightRate, dt)
		i.limpR = approach(i.limpR, limpSev("RightLeg"), CFG.WeightRate, dt)
		local moving = 1 - still
		if (i.limpL > 0.01 or i.limpR > 0.01) and moving > 0.05 then
			local L = REACT.Limp
			i.phase = (i.phase + speed * dt / L.stride) % (math.pi * 2)
			local stepR = math.max(0, math.sin(i.phase)) -- weight on the right foot
			local stepL = math.max(0, -math.sin(i.phase))
			local dipR, dipL = stepR * i.limpR, stepL * i.limpL
			drop += (dipR + dipL) * L.drop * moving
			addPose(add, { R = { 0, 0, L.roll }, W = { 0, 0, -L.lean } }, (dipR - dipL) * moving, false)
			addPose(add, { RK = { -L.hurtKnee, 0, 0 } }, dipR * moving, false)
			addPose(add, { LK = { -L.hurtKnee, 0, 0 } }, dipL * moving, false)
		end

		-- 6. concussion sway
		i.conc = approach(i.conc, m:GetAttribute("Concussed") and 1 or 0, 2, dt)
		if i.conc > 0.01 then
			local c = REACT.Concussion
			local t = i.t * c.rate * math.pi * 2
			addPose(add, { N = { c.N[1] * math.sin(t * 0.7), c.N[2] * math.sin(t), c.N[3] * math.cos(t * 0.8) },
				W = { c.W[1] * math.sin(t * 0.6), c.W[2] * math.cos(t * 0.9), c.W[3] * math.sin(t * 0.5) } }, i.conc, false)
		end

		s.add, s.over, s.overW, s.drop = add, over, overW, drop
	end
end)

---------------------------------------------------------------------------
-- Perception: your own character
---------------------------------------------------------------------------
local root = UI.screen("ElysiumCondition", 4)
root.Active = false

-- screen-edge gradients: one dark set (vision), one red set (low health)
local function edges(color)
	local set = {}
	for _, e in ipairs({
		{ UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0.3, 0), 90 },
		{ UDim2.new(0, 0, 0.7, 0), UDim2.new(1, 0, 0.3, 0), -90 },
		{ UDim2.new(0, 0, 0, 0), UDim2.new(0.25, 0, 1, 0), 0 },
		{ UDim2.new(0.75, 0, 0, 0), UDim2.new(0.25, 0, 1, 0), 180 },
	}) do
		local f = UI.new("Frame", {
			Position = e[1], Size = e[2], BackgroundColor3 = color, BackgroundTransparency = 1,
			BorderSizePixel = 0, Active = false, Parent = root,
		})
		UI.new("UIGradient", {
			Rotation = e[3],
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
			Parent = f,
		})
		table.insert(set, f)
	end
	return set
end
local darkEdges = edges(C.Black)
local redEdges = edges(Color3.fromHex("#4A1616")) -- wax-d: blood at the edge of sight
local function setEdges(set, alpha)
	for _, f in ipairs(set) do f.BackgroundTransparency = 1 - math.clamp(alpha, 0, 1) end
end

local blur = Lighting:FindFirstChild("ConditionBlur") or Instance.new("BlurEffect")
blur.Name = "ConditionBlur"
blur.Size = 0
blur.Parent = Lighting
local cc = Lighting:FindFirstChild("ConditionColor") or Instance.new("ColorCorrectionEffect")
cc.Name = "ConditionColor"
cc.Parent = Lighting

-- hearing: world sounds go through a muffling group
local group = SoundService:FindFirstChild("PerceptionWorld") or Instance.new("SoundGroup")
group.Name = "PerceptionWorld"
group.Parent = SoundService
local eq = group:FindFirstChildOfClass("EqualizerSoundEffect") or Instance.new("EqualizerSoundEffect")
eq.HighGain, eq.MidGain, eq.LowGain = 0, 0, 0
eq.Parent = group
local function adopt(d)
	if d:IsA("Sound") and d.SoundGroup == nil then d.SoundGroup = group end
end
for _, d in ipairs(workspace:GetDescendants()) do adopt(d) end
workspace.DescendantAdded:Connect(adopt)

-- noise markers at the screen edge: pale ink for a sound, alarm for a wind-up
local markers = {}
for k = 1, CFG.MaxMarkers do
	local d = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), Rotation = 45,
		BackgroundColor3 = C.Ink, BorderSizePixel = 0, BackgroundTransparency = 1, Visible = false, Parent = root,
	})
	UI.stroke(d, C.Black, 1, 0.4)
	local tail = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(2, 18), BackgroundColor3 = C.InkSoft,
		BorderSizePixel = 0, BackgroundTransparency = 1, Visible = false, Parent = root,
	})
	markers[k] = { dot = d, tail = tail }
end

-- call-out when a limb breaks
local callout = UI.text("Heading", "", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(700, 34),
	TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Danger, TextStrokeTransparency = 0.4,
	TextTransparency = 1, TextStrokeColor3 = C.Black, Parent = root,
})
local calloutToken = 0
showCallout = function(text)
	calloutToken += 1
	local token = calloutToken
	callout.Text = text
	callout.TextTransparency = 0
	callout.TextStrokeTransparency = 0.4
	task.delay(CFG.CalloutTime, function()
		if calloutToken ~= token then return end
		UI.tween(callout, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
end

local vision, hearing, beat = 1, 1, 0
RunService.RenderStepped:Connect(function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local alive = hum and hum.Health > 0
	local targetV = alive and (char:GetAttribute("Vision") or 1) or 1
	local targetH = alive and (char:GetAttribute("Hearing") or 1) or 1
	vision = approach(vision, targetV, 3, dt)
	hearing = approach(hearing, targetH, 3, dt)

	-- vision
	local lossV = 1 - vision
	setEdges(darkEdges, lossV * CFG.VisionDark)
	blur.Size = lossV * CFG.VisionBlur
	blur.Enabled = blur.Size > 0.1
	cc.Saturation = -lossV * CFG.VisionDesat

	-- low health heartbeat
	local ratio = (alive and hum.MaxHealth > 0) and hum.Health / hum.MaxHealth or 1
	local low = math.clamp((REACT.CFG.LowHealth - ratio) / REACT.CFG.LowHealth, 0, 1)
	if low > 0 then
		local period = CFG.HeartbeatSlow + (CFG.HeartbeatFast - CFG.HeartbeatSlow) * low
		beat = (beat + dt / period) % 1
		-- lub-dub: two quick pulses per beat
		local p = math.max(math.exp(-((beat - 0.08) / 0.06) ^ 2), 0.7 * math.exp(-((beat - 0.3) / 0.06) ^ 2))
		setEdges(redEdges, (0.25 + 0.45 * low) * (0.55 + 0.45 * p))
		cc.TintColor = Color3.new(1, 1 - 0.12 * low, 1 - 0.12 * low)
	else
		setEdges(redEdges, 0)
		cc.TintColor = Color3.new(1, 1, 1)
	end

	-- hearing: muffle the world
	local lossH = 1 - hearing
	eq.HighGain = CFG.MuffleHigh * lossH
	eq.MidGain = CFG.MuffleMid * lossH
	group.Volume = 1 - (1 - CFG.MuffleVolume) * lossH

	-- hearing: sense noise outside your view
	local cam = workspace.CurrentCamera
	local used = 0
	local myRoot = char and char:FindFirstChild("HumanoidRootPart")
	if cam and myRoot and alive then
		for m in pairs(chars) do
			if used >= CFG.MaxMarkers then break end
			local r = m ~= char and m:FindFirstChild("HumanoidRootPart")
			local h = r and m:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 then
				local vel = r.AssemblyLinearVelocity
				local spd = Vector3.new(vel.X, 0, vel.Z).Magnitude
				local st = m:GetAttribute("CombatState")
				local loud = 0
				if spd > CFG.MoveSpeedMin then loud = m:GetAttribute("Sprinting") and CFG.SprintLoud or 1 end
				if st == "windup" or st == "recovery" then loud = math.max(loud, CFG.AttackLoud) end
				local dist = (r.Position - myRoot.Position).Magnitude
				local range = CFG.HearRange * hearing * loud
				if loud > 0 and dist < range then
					local _, onScreen = cam:WorldToViewportPoint(r.Position)
					local d = cam.CFrame:PointToObjectSpace(r.Position)
					if not onScreen or d.Z > 0 then
						used += 1
						local ang = math.atan2(d.X, -d.Z)
						local cx = 0.5 + math.sin(ang) * CFG.MarkerRadius.X
						local cy = 0.5 - math.cos(ang) * CFG.MarkerRadius.Y
						local alpha = math.clamp(1 - dist / range, 0, 1) * (0.35 + 0.65 * hearing)
						local mk = markers[used]
						mk.dot.Visible, mk.tail.Visible = true, true
						mk.dot.Position = UDim2.fromScale(cx, cy)
						mk.dot.BackgroundTransparency = 1 - alpha
						mk.dot.BackgroundColor3 = (st == "windup") and C.Alarm or C.Ink
						mk.tail.Position = UDim2.new(cx, -math.sin(ang) * 14, cy, math.cos(ang) * 14)
						mk.tail.Rotation = math.deg(ang)
						mk.tail.BackgroundTransparency = 1 - alpha * 0.8
					end
				end
			end
		end
	end
	for k = used + 1, CFG.MaxMarkers do
		markers[k].dot.Visible, markers[k].tail.Visible = false, false
	end
end)

-- concussion: the camera rolls gently, after the camera scripts have run
local swayT = 0
RunService:BindToRenderStep("ElysiumConcussion", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local char = player.Character
	local cam = workspace.CurrentCamera
	if not (char and cam) then return end
	local i = chars[char]
	local c = i and i.conc or 0
	if c < 0.01 then return end
	swayT += dt
	local roll = math.sin(swayT * 0.8) * CFG.ConcussionRoll * c
	local pitch = math.sin(swayT * 0.53) * CFG.ConcussionRoll * 0.4 * c
	cam.CFrame = cam.CFrame * CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
end)

player.CharacterAdded:Connect(function(char)
	vision, hearing = 1, 1
	task.defer(function() if char.Parent then info(char) end end)
end)
]==========])
put("StarterPlayer.StarterPlayerScripts.ControlsClient", "LocalScript", 3434156910, [==========[
-- Elysium: Ringbearers — touch and gamepad controls (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "ControlsClient".
--
-- Phones: on-screen combat buttons around Roblox's jump button (Strike,
-- Heavy, Feint, Block, Dash, Run) and Bag / Menu buttons at the top right.
-- Gamepads: RB light, RT heavy, LT feint, LB block/parry, B dash, L3 sprint,
-- DPad left/right switch weapon, DPad up holster, X use the first item on
-- the hotbar, Y inventory (InventoryClient), DPad down menu (MenuClient).
-- Combat actions go through CombatClient's CombatAction hook, so they behave
-- exactly like the mouse and keyboard ones.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local C = UI.Color
local player = Players.LocalPlayer
local scripts = player:WaitForChild("PlayerScripts")
local invRemote = ReplicatedStorage:WaitForChild("InventoryRemote")

local function hook(scriptName, hookName)
	local s = scripts:WaitForChild(scriptName, 10)
	return s and s:WaitForChild(hookName, 10)
end
local combatHook, inventoryHook, menuHook
task.spawn(function() combatHook = hook("CombatClient", "CombatAction") end)
task.spawn(function() inventoryHook = hook("InventoryClient", "ToggleInventory") end)
task.spawn(function() menuHook = hook("MenuClient", "OpenMenu") end)

local function act(action)
	if UI.Overlay.Menu or UI.Overlay.Inventory or UI.Overlay.Equipment then
		-- no attacks from inside the menus; let go of block if it was held
		if action ~= "BlockEnd" then return end
	end
	if combatHook and player.Character then combatHook:Fire(action) end
end

-- the latest hotbar, for "use the first item" and to know what is held
local inv
invRemote.OnClientEvent:Connect(function(event, data)
	if event == "Sync" then inv = data end
end)

---------------------------------------------------------------------------
-- Touch buttons
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumTouch", 12)
gui.Enabled = false

local function touchButton(text, size, offset, onDown, onUp, primary)
	local b = UI.new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, offset.X, 1, offset.Y),
		Size = UDim2.fromOffset(size, size),
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = primary and C.Panel2 or C.Panel,
		BackgroundTransparency = 0.25,
		Selectable = false,
		Parent = root,
	})
	UI.corner(b, 999)
	local stroke = UI.stroke(b, primary and C.Accent or C.LineHi, primary and 2 or 1)
	UI.text("Label", text, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = primary and C.AccentHi or C.Ink,
		TextSize = primary and 20 or 16,
		FontFace = UI.Font.LabelBold,
		Parent = b,
	})
	local scale = UI.new("UIScale", { Parent = b })
	b.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then return end
		stroke.Color = C.AccentHi
		if onDown then onDown() end
	end)
	b.InputEnded:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then return end
		stroke.Color = primary and C.Accent or C.LineHi
		if onUp then onUp() end
	end)
	return b
end

-- arranged around Roblox's jump button (bottom right), sized at 1080p
touchButton("Strike", 140, Vector2.new(-360, -150), function() act("Light") end, nil, true)
touchButton("Heavy", 96, Vector2.new(-500, -200), function() act("Heavy") end)
touchButton("Feint", 80, Vector2.new(-490, -330), function() act("Feint") end)
touchButton("Block", 108, Vector2.new(-215, -330), function() act("BlockStart") end, function() act("BlockEnd") end)
touchButton("Dash", 96, Vector2.new(-360, -320), function() act("Dodge") end)
touchButton("Run", 80, Vector2.new(-90, -330), function() act("Sprint") end)

-- top right: inventory and menu
local function cornerButton(text, x, onTap)
	local b = UI.button(text, onTap, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, x, 0, 24),
		Size = UDim2.fromOffset(110, 50),
		Selectable = false,
		Parent = root,
	}, "ghost")
	return b
end
cornerButton("Menu", -24, function() if menuHook then menuHook:Fire() end end)
cornerButton("Bag", -146, function() if inventoryHook then inventoryHook:Fire() end end)

local function refreshTouch()
	gui.Enabled = UI.isTouch() and player.Character ~= nil and not UI.Overlay.Menu
	root.Visible = not (UI.Overlay.Inventory or UI.Overlay.Equipment)
end
UI.InputModeChanged:Connect(refreshTouch)
UI.OverlayChanged:Connect(refreshTouch)
player.CharacterAdded:Connect(function() task.defer(refreshTouch) end)
player.CharacterRemoving:Connect(function() task.defer(refreshTouch) end)
refreshTouch()

---------------------------------------------------------------------------
-- Gamepad
---------------------------------------------------------------------------
local K = Enum.KeyCode

local function useFirstItem()
	if not inv then return end
	for i, s in ipairs(inv.bar) do
		local def = s and ITEMS.Items[s.id]
		if def and def.use then
			invRemote:FireServer("Activate", i)
			return
		end
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if input.UserInputType.Name:sub(1, 7) ~= "Gamepad" then return end
	if UI.Overlay.Menu or UI.Overlay.Inventory or UI.Overlay.Equipment then return end
	if processed and input.KeyCode ~= K.ButtonR2 and input.KeyCode ~= K.ButtonL2 then return end
	local k = input.KeyCode
	if k == K.ButtonR1 then
		act("Light")
	elseif k == K.ButtonR2 then
		act("Heavy")
	elseif k == K.ButtonL2 then
		act("Feint")
	elseif k == K.ButtonL1 then
		act("BlockStart")
	elseif k == K.ButtonB then
		act("Dodge")
	elseif k == K.ButtonL3 then
		act("Sprint")
	elseif k == K.DPadRight then
		invRemote:FireServer("Cycle", 1)
	elseif k == K.DPadLeft then
		invRemote:FireServer("Cycle", -1)
	elseif k == K.DPadUp then
		invRemote:FireServer("Holster")
	elseif k == K.ButtonX then
		useFirstItem()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == K.ButtonL1 then act("BlockEnd") end
end)
]==========])
put("StarterPlayer.StarterPlayerScripts.AdminClient", "LocalScript", 1194706789, [==========[
-- Elysium: Ringbearers — admin menu (client)
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "AdminClient".
--
-- F2 opens the menu for admins (AdminServer sets the IsAdmin attribute; the
-- server checks every request again). Tabs: Items, Horses, NPCs, Tools.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local remote = ReplicatedStorage:WaitForChild("AdminRemote")
local C = UI.Color

local TOGGLE = Enum.KeyCode.F2

-- wait to learn whether we are an admin; non-admins never build the menu
local t0 = os.clock()
while player:GetAttribute("IsAdmin") == nil and os.clock() - t0 < 15 do task.wait(0.2) end
if player:GetAttribute("IsAdmin") ~= true then return end

---------------------------------------------------------------------------
-- Small builders
---------------------------------------------------------------------------
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end

local function label(text, size, color, font, parent, props)
	local l = new("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size,
		TextColor3 = color or C.Ink,
		FontFace = font or UI.Font.Label,
		TextXAlignment = Enum.TextXAlignment.Left,
		RichText = true,
		Size = UDim2.new(1, 0, 0, size + 6),
	}, parent)
	for k, v in pairs(props or {}) do l[k] = v end
	return l
end

local function btn(text, onClick, parent, props, variant)
	local b = UI.button(text, onClick, props, variant)
	b.Parent = parent
	return b
end

-- a small toggle chip used for picking rarity / breed / weapon
local function chip(text, parent, onClick)
	local b = new("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = C.Panel2,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Text = string.upper(text),
		TextSize = 13,
		FontFace = UI.Font.LabelBold,
		TextColor3 = C.Muted,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, b)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, b)
	local s = new("UIStroke", { Color = C.Line, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	b.Activated:Connect(onClick)
	local function set(on)
		-- the current choice: wine-wash ground, wine-soft border, ink text
		b.BackgroundColor3 = C.Wine
		b.BackgroundTransparency = on and UI.Alpha.Wash or 1
		b.TextColor3 = on and C.WineOnSurface or C.InkSoft
		s.Color = on and C.WineSoft or C.Rule
	end
	return b, set
end

-- a row of chips where one is picked; returns a getter
local function chipRow(parent, title, options, default, order)
	local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order or 0 }, parent)
	label(title, 12, C.Muted, UI.Font.LabelBold, holder, { Text = string.upper(title) })
	local row = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, holder)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	new("UIPadding", { PaddingBottom = UDim.new(0, 4) }, holder)
	local value = default
	local setters = {}
	for i, opt in ipairs(options) do
		local b, set = chip(opt.name, row, function()
			value = opt.id
			for id, s in pairs(setters) do s(id == value) end
		end)
		b.LayoutOrder = i
		setters[opt.id] = set
	end
	for id, s in pairs(setters) do s(id == value) end
	return function() return value end
end

local function textBox(parent, placeholder, width, default)
	local box = new("TextBox", {
		BackgroundColor3 = C.Panel2,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		PlaceholderText = placeholder,
		PlaceholderColor3 = C.Muted,
		Text = default or "",
		TextColor3 = C.Ink,
		TextSize = 15,
		FontFace = UI.Font.Label,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromOffset(width, 30),
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, box)
	new("UIStroke", { Color = C.Line, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, box)
	return box
end

local function scroller(parent, props)
	local s = new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.LineHi,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, parent)
	for k, v in pairs(props or {}) do s[k] = v end
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, s)
	new("UIPadding", { PaddingRight = UDim.new(0, 8) }, s)
	return s
end

-- a list row: title (coloured), caption, and buttons on the right
local function row(parent, title, color, caption, buttons, order)
	local r = new("Frame", {
		BackgroundColor3 = C.Panel2,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 40),
		LayoutOrder = order or 0,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, r)
	label(title, 17, color or C.Ink, UI.Font.Display, r, { Position = UDim2.fromOffset(12, 2), Size = UDim2.new(1, -24, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd })
	if caption then
		label(caption, 12, C.Muted, UI.Font.Label, r, { Position = UDim2.fromOffset(12, 21), Size = UDim2.new(1, -24, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
	end
	local x = -8
	for i = #buttons, 1, -1 do
		local spec = buttons[i]
		local w = spec.width or 84
		local b = UI.button(spec.text, spec.onClick, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, x, 0.5, 0),
			Size = UDim2.fromOffset(w, 28),
		}, spec.variant)
		b.Parent = r
		x -= w + 6
	end
	return r
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local root, gui = UI.screen("AdminMenu", 40)
gui.Enabled = false

local window = UI.panel({
	Name = "Window",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -UI.Size.HudMargin, 0.5, 0),
	Size = UDim2.fromOffset(900, 620),
	Parent = root,
})
-- frees the mouse while the menu is open, even in first person
new("TextButton", { Name = "Modal", Modal = true, BackgroundTransparency = 1, Text = "", Size = UDim2.fromOffset(0, 0) }, window)

UI.text("Title", "Admin", { Parent = window, Position = UDim2.fromOffset(24, 14), Size = UDim2.new(1, -48, 0, 46) })
label("F2 to close  ·  spawns appear in front of you", 13, C.Muted, UI.Font.Label, window, {
	Position = UDim2.fromOffset(26, 58), Size = UDim2.new(1, -52, 0, 18),
})
local closeBtn = btn("Close", function() end, window, {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 20), Size = UDim2.fromOffset(90, 32),
})

local tabBar = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 86), Size = UDim2.new(1, -48, 0, 34) }, window)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)

local body = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 130), Size = UDim2.new(1, -48, 1, -180) }, window)

local status = label("", 14, C.InkSoft, UI.Font.Label, window, {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 26, 1, -14), Size = UDim2.new(1, -52, 0, 20),
	TextTruncate = Enum.TextTruncate.AtEnd,
})

local statusToken = 0
local function say(msg, good)
	statusToken += 1
	local token = statusToken
	status.Text = msg or ""
	status.TextColor3 = good == false and C.Alarm or C.InkSoft
	task.delay(6, function() if statusToken == token then status.Text = "" end end)
end

local function call(action, a, b)
	local ok, res = pcall(function() return remote:InvokeServer(action, a, b) end)
	if not ok then say("Request failed: " .. tostring(res), false) return nil end
	if type(res) == "table" and res.msg then say(res.msg, res.ok) end
	return res
end

local pages, tabSetters = {}, {}
local function showTab(name)
	for n, p in pairs(pages) do p.Visible = n == name end
	for n, set in pairs(tabSetters) do set(n == name) end
end
local function addTab(name, order)
	local page = new("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, body)
	pages[name] = page
	local b, set = chip(name, tabBar, function() showTab(name) end)
	b.LayoutOrder = order
	b.Size = UDim2.fromOffset(0, 32)
	b.TextSize = 15
	tabSetters[name] = set
	return page
end

local function rarityColor(r)
	return UI.Rarity[r] and UI.Rarity[r].color or C.Ink
end

local function countBox(parent, x, y)
	label("COUNT", 12, C.Muted, UI.Font.LabelBold, parent, { Position = UDim2.fromOffset(x, y + 6), Size = UDim2.fromOffset(46, 18) })
	local box = textBox(parent, "1", 56, "1")
	box.Position = UDim2.fromOffset(x + 48, y)
	return function()
		return math.max(1, math.floor(tonumber(box.Text) or 1))
	end
end

---------------------------------------------------------------------------
-- Build the tabs from the server's catalog
---------------------------------------------------------------------------
local built = false
local function build()
	local res = call("Catalog")
	if not (res and res.ok) then return false end
	local cat = res.catalog
	status.Text = ""

	-- Items ---------------------------------------------------------------
	local items = addTab("Items", 1)
	local search = textBox(items, "Search items…", 260)
	local itemCount = countBox(items, 276, 0)
	local hint = label(cat.hooks.give and "Click Give to put it in your pack." or "Inventory (GameServer) is not running: items cannot be given.",
		12, cat.hooks.give and C.Muted or C.Danger, UI.Font.Label, items, { Position = UDim2.fromOffset(400, 6), Size = UDim2.new(1, -400, 0, 18) })
	local list = scroller(items, { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 1, -42) })
	local rows = {}
	for i, it in ipairs(cat.items) do
		if it.hidden then continue end
		local rarity = UI.Rarity[it.rarity] and UI.Rarity[it.rarity].name or it.rarity
		local caption = string.upper(rarity .. "  ·  " .. (it.caption or it.kind) .. (it.stack > 1 and ("  ·  stacks to " .. it.stack) or "") .. "  ·  " .. it.id)
		local buttons = { { text = "Give", variant = "primary", onClick = function() call("GiveItem", it.id, itemCount()) end } }
		if it.stack > 1 then
			table.insert(buttons, { text = "Stack", width = 70, onClick = function() call("GiveItem", it.id, it.stack) end })
		end
		local r = row(list, it.name, rarityColor(it.rarity), caption, buttons, i)
		rows[r] = string.lower(it.name .. " " .. it.id .. " " .. it.kind .. " " .. it.rarity)
	end
	search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(search.Text)
		for r, key in pairs(rows) do r.Visible = q == "" or string.find(key, q, 1, true) ~= nil end
	end)
	local _ = hint

	-- Horses --------------------------------------------------------------
	local horses = addTab("Horses", 5)
	local hscroll = scroller(horses, { Size = UDim2.fromScale(1, 1) })
	local top = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 }, hscroll)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, top)
	local rarOpts = { { id = "random", name = "Random" } }
	for _, r in ipairs(cat.rarities) do table.insert(rarOpts, { id = r, name = UI.Rarity[r] and UI.Rarity[r].name or r }) end
	local getRarity = chipRow(top, "Rarity", rarOpts, "random")
	local breedOpts = { { id = "random", name = "Random" } }
	for _, b in ipairs(cat.breeds) do table.insert(breedOpts, { id = b.id, name = b.name }) end
	local getBreed = chipRow(top, "Breed", breedOpts, "random")
	local actions = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 3 }, top)
	local horseCount = countBox(actions, 0, 3)
	local function rolled()
		local o = {}
		if getRarity() ~= "random" then o.rarity = getRarity() end
		if getBreed() ~= "random" then o.breed = getBreed() end
		return o
	end
	btn("Spawn horse", function()
		local o = rolled()
		o.count = horseCount()
		call("SpawnHorse", o)
	end, actions, { Position = UDim2.fromOffset(118, 0), Size = UDim2.fromOffset(150, 34) }, "primary")
	btn("Add to my stable", function() call("GiveHorse", rolled()) end, actions,
		{ Position = UDim2.fromOffset(276, 0), Size = UDim2.fromOffset(170, 34) })
	if not cat.hooks.stable then
		label("Adding to the stable needs the stable's admin hook.", 12, C.Muted, UI.Font.Label, actions,
			{ Position = UDim2.fromOffset(456, 8), Size = UDim2.new(1, -456, 0, 18) })
	end
	label("ICONIC HORSES", 12, C.Muted, UI.Font.LabelBold, hscroll, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 26), TextYAlignment = Enum.TextYAlignment.Bottom })
	for i, ic in ipairs(cat.iconics) do
		row(hscroll, ic.name, rarityColor("unique"), string.upper("Iconic  ·  " .. ic.breed), {
			{ text = "Spawn", variant = "primary", onClick = function() call("SpawnHorse", { iconic = ic.id }) end },
			{ text = "Stable", width = 74, onClick = function() call("GiveHorse", { iconic = ic.id }) end },
		}, 10 + i)
	end

	-- Crafting: every craftable, built from the game data ---------------
	-- (forged tools, weapons and armour per type and metal, then ores, bars,
	-- gems, components and any other item with a craft table)
	if cat.crafting and (#cat.crafting.forged > 0 or #cat.crafting.items > 0) then
		local cr = cat.crafting
		local craftTab = addTab("Crafting", 2)
		local csearch = textBox(craftTab, "Search craftables…", 240)
		local craftCount = countBox(craftTab, 256, 0)
		local gradeOpts, gemOpts = {}, { { id = "none", name = "No gem" } }
		for _, g in ipairs(cr.grades) do table.insert(gradeOpts, { id = g, name = g }) end
		for _, g in ipairs(cr.gems) do table.insert(gemOpts, { id = g.id, name = g.name }) end
		local opts = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, craftTab)
		new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, opts)
		local getGrade = chipRow(opts, "Grade (forged and crafted items)", gradeOpts, table.find(cr.grades, "Common") and "Common" or gradeOpts[1].id, 1)
		local getGem = chipRow(opts, "Gem (rings and amulets)", gemOpts, "none", 2)
		local clist = scroller(craftTab, { Position = UDim2.fromOffset(0, 150), Size = UDim2.new(1, 0, 1, -150) })
		local crows, headers = {}, {}
		local order = 0
		local function header(text)
			order += 1
			local h = label(string.upper(text), 12, C.Muted, UI.Font.LabelBold, clist, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 26), TextYAlignment = Enum.TextYAlignment.Bottom })
			headers[h] = {}
			return h
		end
		local function plural(s) return (s:sub(-1) == "s" or s:sub(-1) == "x") and s or s .. "s" end
		if cr.recipes then
			-- crafting framework: the recipe book's knowledge, for testing
			order += 1
			local rb = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = order }, clist)
			label("RECIPE BOOK", 12, C.Muted, UI.Font.LabelBold, rb, { Size = UDim2.fromOffset(120, 32) })
			btn("Learn every recipe", function() call("Recipes", "learn") end, rb, { Position = UDim2.fromOffset(126, 0), Size = UDim2.fromOffset(190, 32) }, "primary")
			btn("Forget all", function() call("Recipes", "forget") end, rb, { Position = UDim2.fromOffset(324, 0), Size = UDim2.fromOffset(120, 32) })
		end
		for _, g in ipairs(cr.forged) do
			local crafted = g.skill == "Crafting"
			local h = header(crafted and (g.name .. "  ·  crafted (graded)") or (plural(g.name) .. "  ·  forged"))
			for _, r in ipairs(g.rows) do
				order += 1
				local rr = row(clist, r.name, rarityColor(r.rarity), string.upper((g.skill or "Smithing") .. " " .. r.lvl .. "  ·  " .. r.base .. (g.gems and "  ·  takes a gem" or "")), {
					{ text = "Give", variant = "primary", onClick = function()
						local gem = getGem()
						local id = r.base .. ((g.gems and gem ~= "none") and ("_" .. gem) or "") .. "@" .. getGrade()
						call("GiveItem", id, craftCount())
					end },
				}, order)
				crows[rr] = string.lower(r.name .. " " .. r.base .. " " .. g.name .. " " .. g.kind)
				table.insert(headers[h], rr)
			end
		end
		local CAT_NAMES = { ore = "Ores", bar = "Bars", gem = "Cut gems", component = "Components", gear = "Ready-made gear", scroll = "Recipe scrolls" }
		for _, c in ipairs(cr.items) do
			local h = header(CAT_NAMES[c.id] or (c.id:sub(1, 1):upper() .. c.id:sub(2)))
			for _, r in ipairs(c.rows) do
				order += 1
				local buttons = { { text = "Give", variant = "primary", onClick = function() call("GiveItem", r.id, craftCount()) end } }
				if r.stack > 1 then
					table.insert(buttons, { text = "Stack", width = 70, onClick = function() call("GiveItem", r.id, r.stack) end })
				end
				local rr = row(clist, r.name, rarityColor(r.rarity), string.upper(r.id .. (r.stack > 1 and ("  ·  stacks to " .. r.stack) or "")), buttons, order)
				crows[rr] = string.lower(r.name .. " " .. r.id .. " " .. c.id)
				table.insert(headers[h], rr)
			end
		end
		csearch:GetPropertyChangedSignal("Text"):Connect(function()
			local q = string.lower(csearch.Text)
			for r, key in pairs(crows) do r.Visible = q == "" or string.find(key, q, 1, true) ~= nil end
			for h, list in pairs(headers) do
				local any = false
				for _, r in ipairs(list) do if r.Visible then any = true break end end
				h.Visible = any
			end
		end)
	end

	-- Hidden: any item by id, forged items, items marked hidden ------------
	local hiddenTab = addTab("Hidden", 3)
	local hs = scroller(hiddenTab, { Size = UDim2.fromScale(1, 1) })
	hs:FindFirstChildOfClass("UIListLayout").Padding = UDim.new(0, 8)
	local function section(text, order)
		label(string.upper(text), 12, C.Muted, UI.Font.LabelBold, hs, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 22), TextYAlignment = Enum.TextYAlignment.Bottom })
	end
	section("Any item by id", 1)
	local byId = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 2 }, hs)
	local idBox = textBox(byId, "Item id, e.g. Sword_Steel_Ruby@Masterwork", 360)
	local idCount = countBox(byId, 372, 0)
	btn("Give", function()
		local id = idBox.Text:gsub("^%s+", ""):gsub("%s+$", "")
		if id == "" then say("Type an item id.", false) return end
		call("GiveItem", id, idCount())
	end, byId, { Position = UDim2.fromOffset(490, 0), Size = UDim2.fromOffset(110, 32) }, "primary")

	if cat.forge then
		section("Forged items (never listed in the item table)", 3)
		local f = cat.forge
		local typeOpts, metalOpts, gemOpts, gradeOpts = {}, {}, { { id = "none", name = "No gem" } }, {}
		for _, t in ipairs(f.types) do table.insert(typeOpts, { id = t.id, name = t.name }) end
		for _, m in ipairs(f.metals) do table.insert(metalOpts, { id = m.id, name = m.name }) end
		for _, g in ipairs(f.gems) do table.insert(gemOpts, { id = g.id, name = g.name }) end
		for _, g in ipairs(f.grades) do table.insert(gradeOpts, { id = g, name = g }) end
		local getType = chipRow(hs, "Type", typeOpts, typeOpts[1] and typeOpts[1].id, 4)
		local getMetal = chipRow(hs, "Metal", metalOpts, metalOpts[1] and metalOpts[1].id, 5)
		local getGem = chipRow(hs, "Gem (rings, amulets and some weapons)", gemOpts, "none", 6)
		local getGrade = chipRow(hs, "Grade", gradeOpts, table.find(f.grades, "Common") and "Common" or gradeOpts[1].id, 7)
		local fbar = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 8 }, hs)
		local forgeCount = countBox(fbar, 0, 2)
		btn("Forge and give", function()
			local g = getGem()
			call("GiveForged", { type = getType(), metal = getMetal(), gem = g ~= "none" and g or nil, grade = getGrade(), count = forgeCount() })
		end, fbar, { Position = UDim2.fromOffset(118, 0), Size = UDim2.fromOffset(170, 34) }, "primary")
	end

	section("Items marked hidden", 20)
	local anyHidden = false
	for i, it in ipairs(cat.items) do
		if it.hidden then
			anyHidden = true
			local rarity = UI.Rarity[it.rarity] and UI.Rarity[it.rarity].name or it.rarity
			row(hs, it.name, rarityColor(it.rarity), string.upper(rarity .. "  ·  " .. (it.caption or it.kind) .. "  ·  " .. it.id), {
				{ text = "Give", variant = "primary", onClick = function() call("GiveItem", it.id, 1) end },
			}, 20 + i)
		end
	end
	if not anyHidden then
		label("None yet. Give an item hidden = true in ItemData (or EquipmentData) and it shows here instead of on the Items tab.",
			13, C.Muted, UI.Font.Label, hs, { LayoutOrder = 21, Size = UDim2.new(1, 0, 0, 20), TextWrapped = true })
	end

	-- Currency -----------------------------------------------------------
	local cur = addTab("Currency", 4)
	local cl = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, cur)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, cl)
	if #cat.currencies == 0 then
		label("No currencies are installed.", 14, C.Muted, UI.Font.Label, cl)
	end
	for i, c in ipairs(cat.currencies) do
		local r = new("Frame", { BackgroundColor3 = C.Panel2, BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 92), LayoutOrder = i }, cl)
		new("UICorner", { CornerRadius = UDim.new(0, 3) }, r)
		label(c.name, 17, C.Ink, UI.Font.Display, r, { Position = UDim2.fromOffset(12, 6), Size = UDim2.new(0.5, 0, 0, 24) })
		label(string.upper(c.desc), 12, C.Muted, UI.Font.Label, r, { Position = UDim2.fromOffset(12, 30), Size = UDim2.new(0.6, 0, 0, 16) })
		local have = label("", 15, C.Ink, UI.Font.LabelBold, r, {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(220, 22), TextXAlignment = Enum.TextXAlignment.Right,
		})
		if c.attr then
			local function refresh() have.Text = "You have " .. tostring(player:GetAttribute(c.attr) or 0) end
			refresh()
			player:GetAttributeChangedSignal(c.attr):Connect(refresh)
		end
		local amount = textBox(r, "Amount", 120, "100")
		amount.Position = UDim2.fromOffset(12, 52)
		local function n() return math.max(0, math.floor(tonumber(amount.Text) or 0)) end
		local x = 142
		local function quick(text, fn, w, variant)
			btn(text, fn, r, { Position = UDim2.fromOffset(x, 52), Size = UDim2.fromOffset(w, 30) }, variant)
			x += w + 6
		end
		quick("Add", function() call("Currency", c.id, n()) end, 80, "primary")
		if not c.item then quick("Take", function() call("Currency", c.id, -n()) end, 80) end
		quick("+1,000", function() call("Currency", c.id, 1000) end, 84)
		quick("+10,000", function() call("Currency", c.id, 10000) end, 92)
	end

	-- Rewards: boss mounts and pets --------------------------------------
	local rewards = addTab("Rewards", 6)
	local rs = scroller(rewards, { Size = UDim2.fromScale(1, 1) })
	label("BOSS AND SPECIAL MOUNTS", 12, C.Muted, UI.Font.LabelBold, rs, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 22) })
	if #cat.bossMounts == 0 then
		label("None yet.", 13, C.Muted, UI.Font.Label, rs, { LayoutOrder = 2 })
	end
	for i, m in ipairs(cat.bossMounts) do
		row(rs, m.name, rarityColor("unique"), string.upper("Never rolled  ·  " .. m.breed .. (m.source and ("  ·  from " .. m.source) or "")), {
			{ text = "Spawn", variant = "primary", onClick = function() call("SpawnHorse", { iconic = m.id }) end },
			{ text = "To stable", width = 96, onClick = function() call("GrantMount", m.id) end },
		}, 1 + i)
	end
	label("PETS", 12, C.Muted, UI.Font.LabelBold, rs, { LayoutOrder = 100, Size = UDim2.new(1, 0, 0, 30), TextYAlignment = Enum.TextYAlignment.Bottom })
	if #cat.pets == 0 then
		label("No pets in the game yet. When a PetData module and a GrantPet hook exist, pets appear here.", 13, C.Muted, UI.Font.Label, rs,
			{ LayoutOrder = 101, Size = UDim2.new(1, 0, 0, 20), TextWrapped = true })
	end
	for i, p in ipairs(cat.pets) do
		row(rs, p.name, rarityColor(p.rarity), string.upper("Pet" .. (p.source and ("  ·  from " .. p.source) or "")), {
			{ text = "Give", variant = "primary", onClick = function() call("GrantPet", p.id) end },
		}, 101 + i)
	end

	-- NPCs ----------------------------------------------------------------
	local npcs = addTab("NPCs", 7)
	local ntop = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, npcs)
	local wOpts = { { id = "random", name = "Any" } }
	for _, w in ipairs(cat.weapons) do table.insert(wOpts, { id = w, name = w }) end
	local getWeapon = chipRow(ntop, "Weapon", wOpts, "random")
	local cbar = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 34) }, npcs)
	local npcCount = countBox(cbar, 0, 2)
	if not cat.hooks.dummy then
		label("Combat has no SpawnDummy hook: only horses can be spawned here.", 12, C.Danger, UI.Font.Label, cbar,
			{ Position = UDim2.fromOffset(118, 8), Size = UDim2.new(1, -118, 0, 18) })
	end
	local nlist = scroller(npcs, { Position = UDim2.fromOffset(0, 104), Size = UDim2.new(1, 0, 1, -104) })
	for i, e in ipairs(cat.entities) do
		local r = row(nlist, e.name, e.id == "bandit" and C.Danger or C.Ink, string.upper(e.desc), {
			{ text = "Spawn", variant = "primary", onClick = function()
				local w = getWeapon()
				call("SpawnEntity", { kind = e.id, weapon = w ~= "random" and w or nil, count = npcCount() })
			end },
		}, i)
		r.Size = UDim2.new(1, 0, 0, 44)
	end

	-- Tools ---------------------------------------------------------------
	local tools = addTab("Tools", 8)
	local tl = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, tools)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, tl)
	row(tl, "Heal", nil, "RESTORE YOUR HEALTH TO FULL", { { text = "Heal", variant = "primary", onClick = function() call("Heal") end } }, 1)
	row(tl, "Clear my spawns", nil, "REMOVE EVERYTHING YOU SPAWNED", { { text = "Clear", onClick = function() call("Clear", true) end } }, 2)
	row(tl, "Clear all spawns", nil, "REMOVE EVERYTHING ANY ADMIN SPAWNED", { { text = "Clear all", width = 100, onClick = function() call("Clear", false) end } }, 3)

	showTab("Items")
	built = true
	return true
end

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
local open = false
local function setOpen(on)
	if on and not built and not build() then return end
	open = on
	gui.Enabled = on
	UI.setOverlay("Admin", on)
end
closeBtn.Activated:Connect(function() setOpen(false) end)

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == TOGGLE then
		setOpen(not open)
	elseif input.KeyCode == Enum.KeyCode.Escape and open and not processed then
		setOpen(false)
	end
end)

-- test hook for Studio: _G.AdminMenu.open(true) / .tab("Horses")
_G.AdminMenu = { open = setOpen, tab = showTab, call = call }
]==========])
put("ServerScriptService.AdminServer", "Script", 531047915, [==========[
-- Elysium: Ringbearers — admin tools (server)
-- Put this Script in ServerScriptService, named "AdminServer".
--
-- Lets the owner and admins spawn items, horses and NPCs from the admin
-- menu (F2, AdminClient). Every request is checked here: a player who is not
-- an admin gets nothing, whatever their client sends.
--
-- Admins: anyone in Studio, the place's owner (or rank 254+ in the owning
-- group), and the user ids in ADMINS below.
--
-- Hooks it uses (each is optional; the menu says so if one is missing):
--   ServerStorage.GiveItem    (GameServer)    give an ItemData item
--   ServerStorage.SpawnDummy  (CombatServer)  spawn a fighter NPC
--   ServerStorage.StableAdmin (MountServer)   add a horse to a stable

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(game:GetService("ReplicatedStorage"):WaitForChild("ElysiumTheme"))
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local ADMINS = {
	-- [userId] = true,
}

local ItemData = require(ReplicatedStorage:WaitForChild("ItemData"))
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local H = require(ReplicatedStorage:WaitForChild("HorseData"))
local Look = require(ReplicatedStorage:WaitForChild("HorseLook"))
local template = ReplicatedStorage:WaitForChild("HorseModel")

local remote = ReplicatedStorage:FindFirstChild("AdminRemote") or Instance.new("RemoteFunction")
remote.Name = "AdminRemote"
remote.Parent = ReplicatedStorage

local rng = Random.new()
local TAG = "AdminSpawned"
local MAX_COUNT = 10

---------------------------------------------------------------------------
-- Who is an admin
---------------------------------------------------------------------------
local adminCache = {}
local function isAdmin(player)
	if adminCache[player] ~= nil then return adminCache[player] end
	local yes = RunService:IsStudio() or ADMINS[player.UserId] == true
	if not yes then
		if game.CreatorType == Enum.CreatorType.User then
			yes = player.UserId == game.CreatorId
		elseif game.CreatorType == Enum.CreatorType.Group then
			local ok, rank = pcall(function() return player:GetRankInGroup(game.CreatorId) end)
			yes = ok and rank >= 254
		end
	end
	adminCache[player] = yes
	player:SetAttribute("IsAdmin", yes)
	return yes
end
Players.PlayerAdded:Connect(isAdmin)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(isAdmin, p) end
Players.PlayerRemoving:Connect(function(p) adminCache[p] = nil end)

---------------------------------------------------------------------------
-- What can be spawned
---------------------------------------------------------------------------
local ENTITIES = {
	{ id = "training", name = "Training Dummy", desc = "Stands at its post and fights back once struck." },
	{ id = "passive", name = "Punching Bag", desc = "Never moves or attacks. For testing damage and combos." },
	{ id = "wanderer", name = "Wanderer", desc = "Walks about the area and fights back once struck." },
	{ id = "bandit", name = "Bandit", desc = "Hostile. Attacks any player who comes near." },
	{ id = "horse", name = "Loose Horse", desc = "A random rideable horse with no owner." },
}

---------------------------------------------------------------------------
-- Optional systems: crafting (gold, forged items) and pets
---------------------------------------------------------------------------
local function craftService()
	local m = game:GetService("ServerScriptService"):FindFirstChild("CraftService")
	if not m then return nil end
	local ok, S = pcall(require, m)
	return ok and S or nil
end

local function craftConfig()
	local f = ReplicatedStorage:FindFirstChild("Craft")
	local m = f and f:FindFirstChild("CraftConfig")
	if not m then return nil end
	local ok, C = pcall(require, m)
	return ok and C or nil
end

-- Pets are not in the game yet. When they are, a ReplicatedStorage.PetData
-- module ({ Pets = { [id] = { name, rarity, source, desc } } }) lists them and
-- ServerStorage.GrantPet:Invoke(player, id) gives one; the menu picks both up.
local function petData()
	local m = ReplicatedStorage:FindFirstChild("PetData")
	if not m then return nil end
	local ok, P = pcall(require, m)
	return ok and type(P) == "table" and P or nil
end

-- Forged items are never listed in ItemData (the combinations resolve on
-- demand), so the menu builds their ids from the smithing tables.
local function forgeCatalog()
	local C = craftConfig()
	if not (C and C.Smithing and C.Smithing.Types and C.Materials) then return nil end
	local types, metals, gems = {}, {}, {}
	local seen = {}
	for id, T in pairs(C.Smithing.Types) do
		if not T.cut and T.metals then
			table.insert(types, { id = id, name = T.name or id })
			for _, m in ipairs(T.metals) do
				if not seen[m] and C.Materials[m] then
					seen[m] = true
					table.insert(metals, { id = m, name = C.Materials[m].name or m, lvl = C.Materials[m].smith or 0 })
				end
			end
		end
	end
	for id, M in pairs(C.Materials) do
		if M.gem then table.insert(gems, { id = id, name = M.name or id, lvl = M.smith or 0 }) end
	end
	table.sort(types, function(a, b) return a.name < b.name end)
	table.sort(metals, function(a, b) return a.lvl < b.lvl end)
	table.sort(gems, function(a, b) return a.lvl < b.lvl end)
	return { types = types, metals = metals, gems = gems, grades = C.Smithing.Grades and C.Smithing.Grades.Order or { "Common" } }
end

-- Everything craftable, read from the game data every time the menu opens, so
-- new forge types, metals and craft items show up without touching this file:
--   forged: one row per smithing type and metal (grade and gem picked in the menu)
--   items:  every ItemData entry with a craft table (ores, bars, gems, components...)
local KIND_ORDER = { tool = 1, weapon = 2, armor = 3, ring = 4, accessory = 5, material = 6, crafted = 7 }
local function craftCatalog()
	local C = craftConfig()
	local forged = {}
	if C and C.Smithing and C.Smithing.Types then
		for typeId, T in pairs(C.Smithing.Types) do
			if not T.cut and T.metals then
				local group = { id = typeId, name = T.name or typeId, kind = T.kind or "material", gems = T.gems and true or false, rows = {} }
				for _, m in ipairs(T.metals) do
					local base = typeId .. "_" .. m
					local def = ItemData.Items[base .. "@Common"]
					if def then
						table.insert(group.rows, { base = base, name = def.name or base, rarity = def.rarity or "common",
							lvl = def.craft and def.craft.lvl or 0, stack = def.stack or 1 })
					end
				end
				table.sort(group.rows, function(a, b) return a.lvl < b.lvl end)
				if #group.rows > 0 then table.insert(forged, group) end
			end
		end
	end
	-- crafting framework: graded workbench items (<ItemId>@<Grade>), one group per recipe category
	local okR, Recipes = pcall(function() return require(ReplicatedStorage.Craft.Recipes) end)
	if okR and Recipes and Recipes.forSkill then
		local groups = {}
		for _, rec in ipairs(Recipes.forSkill("Crafting")) do
			local g = groups[rec.category]
			if not g then
				g = { id = "Crafted_" .. rec.category, name = rec.category, kind = "crafted", skill = "Crafting", gems = false, rows = {} }
				groups[rec.category] = g
				table.insert(forged, g)
			end
			local d = ItemData.Items[rec.outputItem]
			table.insert(g.rows, { base = rec.outputItem, name = d and d.name or rec.outputItem, rarity = d and d.rarity or "common", lvl = rec.levelReq, stack = d and d.stack or 1 })
		end
	end
	table.sort(forged, function(a, b)
		local ka, kb = KIND_ORDER[a.kind] or 9, KIND_ORDER[b.kind] or 9
		if ka ~= kb then return ka < kb end
		-- pickaxes first: the tool every new player looks for
		if (a.id == "Pickaxe") ~= (b.id == "Pickaxe") then return a.id == "Pickaxe" end
		return a.name < b.name
	end)
	local cats, catList = {}, {}
	for id, def in pairs(ItemData.Items) do
		if type(def) == "table" and def.craft then
			local cat = def.craft.cat or "other"
			if not cats[cat] then
				cats[cat] = { id = cat, rows = {} }
				table.insert(catList, cats[cat])
			end
			table.insert(cats[cat].rows, { id = id, name = def.name or id, rarity = def.rarity or "common", stack = def.stack or 1,
				lvl = def.craft.lvl or (def.craft.level) or 0 })
		end
	end
	local CAT_ORDER = { gear = 1, ore = 2, bar = 3, gem = 4, component = 5, scroll = 6 }
	table.sort(catList, function(a, b)
		local oa, ob = CAT_ORDER[a.id] or 9, CAT_ORDER[b.id] or 9
		if oa ~= ob then return oa < ob end
		return a.id < b.id
	end)
	for _, c in ipairs(catList) do
		table.sort(c.rows, function(a, b) if a.lvl ~= b.lvl then return a.lvl < b.lvl end return a.name < b.name end)
	end
	local forge = forgeCatalog()
	return { forged = forged, items = catList, grades = forge and forge.grades or { "Common" }, gems = forge and forge.gems or {},
		recipes = ServerStorage:FindFirstChild("CraftDebug") ~= nil and game:GetService("ServerScriptService"):FindFirstChild("RecipeService") ~= nil }
end

local function currencyList()
	local list = {}
	if craftService() then table.insert(list, { id = "Gold", name = "Gold", attr = "Gold", desc = "Market and smithing money." }) end
	if ServerStorage:FindFirstChild("StableAdmin") then table.insert(list, { id = "Marks", name = "Silver Marks", attr = "Marks", desc = "Spent at the Stablemaster." }) end
	if ItemData.Items.PathCoin then table.insert(list, { id = "PathCoin", name = "Path Coins", item = true, desc = "Shrine coins, carried in the pack." }) end
	return list
end

local function catalog()
	local items = {}
	for id, def in pairs(ItemData.Items) do
		table.insert(items, { id = id, name = def.name or id, kind = def.kind or "material", rarity = def.rarity or "common", stack = def.stack or 1, caption = def.caption,
			hidden = (def.hidden or def.secret or def.dev or def.boss) and true or nil })
	end
	local order = ItemData.KindOrder or {}
	table.sort(items, function(a, b)
		local ka, kb = order[a.kind] or 99, order[b.kind] or 99
		if ka ~= kb then return ka < kb end
		return a.name < b.name
	end)
	local breeds = {}
	for id, b in pairs(H.Breeds) do table.insert(breeds, { id = id, name = b.name or id }) end
	table.sort(breeds, function(a, b) return a.name < b.name end)
	-- iconics the stable can roll, then the ones it never rolls (boss rewards
	-- such as the Primordial Steed: noRoll, boss, or simply left out of IconicOrder)
	local iconics, bossMounts, listed = {}, {}, {}
	for _, id in ipairs(H.IconicOrder) do
		local I = H.Iconic[id]
		if I and not I.noRoll and not I.boss then
			listed[id] = true
			table.insert(iconics, { id = id, name = I.name, breed = I.breed, desc = I.desc })
		end
	end
	for id, I in pairs(H.Iconic) do
		if not listed[id] then
			table.insert(bossMounts, { id = id, name = I.name, breed = I.breed, desc = I.desc, source = I.source or I.bossName })
		end
	end
	table.sort(bossMounts, function(a, b) return a.name < b.name end)
	local weapons = {}
	for _, w in ipairs(WEAPONS.Order or {}) do table.insert(weapons, w) end
	local P = petData()
	local pets = {}
	if P then
		for id, def in pairs(P.Pets or P) do
			if type(def) == "table" then
				table.insert(pets, { id = id, name = def.name or id, rarity = def.rarity or "common", source = def.source or def.boss, desc = def.desc })
			end
		end
		table.sort(pets, function(a, b) return a.name < b.name end)
	end
	return {
		items = items,
		forge = forgeCatalog(),
		crafting = craftCatalog(),
		currencies = currencyList(),
		pets = pets,
		petHook = ServerStorage:FindFirstChild("GrantPet") ~= nil,
		bossMounts = bossMounts,
		breeds = breeds,
		iconics = iconics,
		rarities = { "common", "uncommon", "rare", "legendary" },
		entities = ENTITIES,
		weapons = weapons,
		hooks = {
			give = ServerStorage:FindFirstChild("GiveItem") ~= nil,
			dummy = ServerStorage:FindFirstChild("SpawnDummy") ~= nil,
			stable = ServerStorage:FindFirstChild("StableAdmin") ~= nil,
		},
	}
end

---------------------------------------------------------------------------
-- Placement: in front of the admin, on the ground
---------------------------------------------------------------------------
local function groundAt(pos, ignore)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 12, 0), Vector3.new(0, -80, 0), params)
	return hit and hit.Position or pos
end

-- the i-th of n spots in an arc in front of the player
local function spotFor(player, i, n, dist)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
	look = look.Unit
	local spread = n > 1 and math.rad(70) or 0
	local a = n > 1 and (-spread / 2 + spread * (i - 1) / (n - 1)) or 0
	local dir = CFrame.Angles(0, a, 0):VectorToWorldSpace(look)
	local pos = groundAt(root.Position + dir * (dist or 9), { player.Character })
	return pos, look
end

local function mark(model, player)
	model:SetAttribute("SpawnedBy", player.UserId)
	CollectionService:AddTag(model, TAG)
end

---------------------------------------------------------------------------
-- Horses: a spawned horse works like a summoned one (E to ride, Space off)
-- but is not tied to anyone's stable. Anyone can ride it.
---------------------------------------------------------------------------
local function nameTag(horse, h)
	local head = horse:FindFirstChild("Head")
	if not head then return end
	local gui = Instance.new("BillboardGui")
	gui.Name = "HorseTag"
	gui.Size = UDim2.fromOffset(200, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	gui.Parent = head
	-- text on the world: ink with the world halo. Rarity is not shown by colour alone.
	local n = Instance.new("TextLabel")
	n.BackgroundTransparency = 1
	n.Size = UDim2.new(1, 0, 0, 22)
	Theme.worldLabel(n, "CardTitle")
	n.Text = h.name
	n.Parent = gui
	local b = Instance.new("TextLabel")
	b.BackgroundTransparency = 1
	b.Position = UDim2.fromOffset(0, 21)
	b.Size = UDim2.new(1, 0, 0, 16)
	Theme.worldLabel(b, "HudLabel")
	b.Text = string.upper((h.iconic and "Iconic · " or "") .. breed .. " · spawned")
	b.Parent = gui
end

local function spawnHorse(player, h, pos, look)
	local stats = H.derive(h)
	local horse = template:Clone()
	Look.apply(horse, h.look, h.breed)
	local scale = horse:GetAttribute("Scale") or 1
	horse.Name = h.name .. " (spawned)"
	horse:SetAttribute("HorseId", h.id)
	horse:SetAttribute("HorseName", h.name)
	horse:SetAttribute("Rarity", h.rarity)
	horse:SetAttribute("CanterSpeed", stats.canter)
	horse:SetAttribute("GallopSpeed", stats.gallop)
	horse:SetAttribute("StaminaSecs", stats.staminaSecs)
	horse:SetAttribute("RegenSecs", stats.regenSecs)
	horse:SetAttribute("AccelTime", stats.accelTime)
	horse:SetAttribute("TurnRate", stats.turnRate)
	horse:SetAttribute("Swimmer", stats.swimmer)
	horse:SetAttribute("Embers", h.look.embers or false)
	horse:SetAttribute("TurnFalloff", stats.turnFalloff)
	horse:SetAttribute("BrakeDecel", stats.brake)
	horse:SetAttribute("DashCooldown", stats.dashCooldown)
	horse:SetAttribute("Hush", stats.hush)
	horse:PivotTo(CFrame.lookAt(pos, pos - look) * CFrame.new(0, 3.8 * scale, 0))
	nameTag(horse, h)
	mark(horse, player)
	horse.Parent = workspace
	CollectionService:AddTag(horse, "ElysiumHorse")

	local hh = horse:FindFirstChildOfClass("Humanoid")
	if hh then
		hh.MaxHealth = stats.vitality
		hh.Health = stats.vitality
		hh.MaxSlopeAngle = stats.slope
		hh.WalkSpeed = stats.canter
		for _, s in ipairs({ Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Climbing, Enum.HumanoidStateType.Seated }) do
			hh:SetStateEnabled(s, false)
		end
		hh.Died:Connect(function()
			task.wait(2)
			horse:Destroy()
		end)
	end
	local root = horse:FindFirstChild("HumanoidRootPart")
	local seat = horse:FindFirstChild("Saddle Seat")
	local prompt = horse:FindFirstChild("RidePrompt", true)
	if prompt then
		prompt.ObjectText = h.name
		prompt.Triggered:Connect(function(who)
			local c = who.Character
			local ch = c and c:FindFirstChildOfClass("Humanoid")
			if ch and ch.Health > 0 and seat and not seat.Occupant then seat:Sit(ch) end
		end)
	end
	if seat then
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			if prompt then prompt.Enabled = seat.Occupant == nil end
			local rider = seat.Occupant and Players:GetPlayerFromCharacter(seat.Occupant.Parent)
			-- whoever rides it drives it
			pcall(function() root:SetNetworkOwner(rider) end)
			if not seat.Occupant and hh then hh:Move(Vector3.zero) end
		end)
	end
	pcall(function() root:SetNetworkOwner(nil) end)
	return horse
end

local function rollHorse(opts)
	opts = type(opts) == "table" and opts or {}
	local o = {}
	if type(opts.iconic) == "string" and H.Iconic[opts.iconic] then
		o.rarity = "unique"
		o.iconic = opts.iconic
	else
		if type(opts.rarity) == "string" and H.Rarity[opts.rarity] and opts.rarity ~= "unique" then o.rarity = opts.rarity end
		if type(opts.breed) == "string" and H.Breeds[opts.breed] then o.breed = opts.breed end
	end
	return H.roll(rng, o)
end

---------------------------------------------------------------------------
-- Requests
---------------------------------------------------------------------------
local function count(n)
	n = tonumber(n) or 1
	return math.clamp(math.floor(n), 1, MAX_COUNT)
end

local handlers = {}

handlers.Catalog = function()
	return { ok = true, catalog = catalog() }
end

handlers.GiveItem = function(player, id, n)
	local def = type(id) == "string" and ItemData.Items[id]
	if not def then return { ok = false, msg = "No such item." } end
	local give = ServerStorage:FindFirstChild("GiveItem")
	if not give then return { ok = false, msg = "The inventory (GameServer) is not running." } end
	n = math.clamp(math.floor(tonumber(n) or 1), 1, 999)
	local left = give:Invoke(player, id, n) or 0
	local got = n - left
	if got <= 0 then return { ok = false, msg = "Nothing given: your pack is full, or no character is loaded." } end
	return { ok = true, msg = ("Gave %d × %s%s."):format(got, def.name or id, left > 0 and (" (%d did not fit)"):format(left) or "") }
end

handlers.SpawnHorse = function(player, opts)
	opts = type(opts) == "table" and opts or {}
	local n = count(opts.count)
	local names = {}
	for i = 1, n do
		local pos, look = spotFor(player, i, n, 10)
		if not pos then return { ok = false, msg = "You have no character." } end
		local h = rollHorse(opts)
		spawnHorse(player, h, pos, look)
		table.insert(names, h.name)
	end
	return { ok = true, msg = "Spawned " .. table.concat(names, ", ") .. "." }
end

handlers.GiveHorse = function(player, opts)
	local hook = ServerStorage:FindFirstChild("StableAdmin")
	if not hook then return { ok = false, msg = "The stable has no admin hook yet. Spawned horses still work." } end
	local h = rollHorse(opts)
	h.price = 0
	local ok, res = pcall(function() return hook:Invoke("give", player, h) end)
	if not ok then return { ok = false, msg = "Stable error: " .. tostring(res) } end
	if res == false or type(res) == "string" then return { ok = false, msg = type(res) == "string" and res or "The stable refused." } end
	return { ok = true, msg = ("%s is in your stable."):format(h.name) }
end

handlers.SpawnEntity = function(player, opts)
	opts = type(opts) == "table" and opts or {}
	local kind = opts.kind
	local n = count(opts.count)
	if kind == "horse" then
		return handlers.SpawnHorse(player, { count = n })
	end
	local valid = false
	for _, e in ipairs(ENTITIES) do if e.id == kind then valid = true end end
	if not valid then return { ok = false, msg = "Unknown entity." } end
	local hook = ServerStorage:FindFirstChild("SpawnDummy")
	if not hook then return { ok = false, msg = "Combat (CombatServer) has no SpawnDummy hook." } end
	local weapon = type(opts.weapon) == "string" and WEAPONS[opts.weapon] and opts.weapon or nil
	local made = 0
	for i = 1, n do
		local pos = spotFor(player, i, n, 12)
		if not pos then return { ok = false, msg = "You have no character." } end
		local ok, model = pcall(function()
			return hook:Invoke(pos + Vector3.new(0, 3, 0), { mode = kind, weapon = weapon, respawn = false })
		end)
		if ok and model then
			mark(model, player)
			made += 1
		elseif not ok then
			warn("Admin spawn:", model)
		end
	end
	if made == 0 then return { ok = false, msg = "Nothing spawned (see the output)." } end
	return { ok = true, msg = ("Spawned %d %s."):format(made, made == 1 and "NPC" or "NPCs") }
end

handlers.Clear = function(player, mine)
	local n = 0
	for _, m in ipairs(CollectionService:GetTagged(TAG)) do
		if m.Parent and (not mine or m:GetAttribute("SpawnedBy") == player.UserId) then
			-- never delete a horse someone is still sitting on
			local seat = m:FindFirstChild("Saddle Seat")
			if seat and seat.Occupant then
				seat.Occupant.Sit = false
				seat.Occupant.Jump = true
			end
			m:Destroy()
			n += 1
		end
	end
	return { ok = true, msg = ("Removed %d spawned %s."):format(n, n == 1 and "thing" or "things") }
end

-- amount > 0 adds, amount < 0 takes away
handlers.Currency = function(player, id, amount)
	amount = math.floor(tonumber(amount) or 0)
	if amount == 0 then return { ok = false, msg = "Enter an amount." } end
	amount = math.clamp(amount, -1e9, 1e9)
	if id == "Gold" then
		local S = craftService()
		if not S then return { ok = false, msg = "Crafting (CraftService) is not installed." } end
		local ok
		if amount > 0 then ok = S.addGold(player, amount) else ok = S.spendGold(player, math.min(-amount, S.gold(player))) end
		if not ok then return { ok = false, msg = "No gold purse yet: play a character first." } end
		return { ok = true, msg = ("%s %d gold. You have %d."):format(amount > 0 and "Added" or "Took", math.abs(amount), S.gold(player)) }
	elseif id == "Marks" then
		local hook = ServerStorage:FindFirstChild("StableAdmin")
		if not hook then return { ok = false, msg = "The stable has no admin hook." } end
		local ok, res = pcall(function() return hook:Invoke("marks", player, amount) end)
		if not ok or type(res) ~= "number" then return { ok = false, msg = tostring(ok and res or "Stable error.") } end
		return { ok = true, msg = ("%s %d Silver Marks. You have %d."):format(amount > 0 and "Added" or "Took", math.abs(amount), res) }
	elseif id == "PathCoin" then
		if amount < 0 then return { ok = false, msg = "Path Coins are items: drop them from the pack." } end
		return handlers.GiveItem(player, "PathCoin", amount)
	end
	return { ok = false, msg = "Unknown currency." }
end

-- a forged item: <Type>_<Metal>[_<Gem>]@<Grade>. ItemData resolves the id or
-- rejects the combination.
handlers.GiveForged = function(player, opts)
	opts = type(opts) == "table" and opts or {}
	local function word(s) return type(s) == "string" and s:match("^%a+$") end
	local t, m, g, gr = word(opts.type), word(opts.metal), word(opts.gem), word(opts.grade)
	if not (t and m and gr) then return { ok = false, msg = "Pick a type, metal and grade." } end
	local id = t .. "_" .. m .. (g and ("_" .. g) or "") .. "@" .. gr
	if not ItemData.Items[id] then
		return { ok = false, msg = ("A %s can't be forged from %s%s."):format(t, m, g and (" with " .. g) or "") }
	end
	return handlers.GiveItem(player, id, opts.count)
end

-- crafting framework: learn or forget every recipe (testing the recipe book)
handlers.Recipes = function(player, what)
	local hook = ServerStorage:FindFirstChild("CraftDebug")
	if not hook then return { ok = false, msg = "Crafting is not installed." } end
	if what == "learn" then
		local ok, n = pcall(function() return hook:Invoke("learnall", player) end)
		if not ok then return { ok = false, msg = tostring(n) } end
		return { ok = true, msg = ("Learned %d recipes."):format(tonumber(n) or 0) }
	elseif what == "forget" then
		local ok, err = pcall(function() return hook:Invoke("forgetall", player) end)
		if not ok then return { ok = false, msg = tostring(err) } end
		return { ok = true, msg = "Forgot every recipe (starter recipes come back next time you play)." }
	end
	return { ok = false, msg = "Unknown." }
end

-- boss and other never-rolled horses go straight into the stable
handlers.GrantMount = function(player, id)
	if type(id) ~= "string" or not H.Iconic[id] then return { ok = false, msg = "No such mount." } end
	local grant = ServerStorage:FindFirstChild("StableGrant")
	if grant then
		local ok, res = pcall(function() return grant:Invoke(player, id) end)
		if not ok then return { ok = false, msg = "Stable error: " .. tostring(res) } end
		if res ~= true then return { ok = false, msg = tostring(res) } end
		return { ok = true, msg = ("%s is in your stable."):format(H.Iconic[id].name) }
	end
	return handlers.GiveHorse(player, { iconic = id })
end

handlers.GrantPet = function(player, id)
	local hook = ServerStorage:FindFirstChild("GrantPet")
	if not hook then return { ok = false, msg = "Pets are not in the game yet." } end
	local ok, res = pcall(function() return hook:Invoke(player, id) end)
	if not ok then return { ok = false, msg = "Pet error: " .. tostring(res) } end
	if res ~= true then return { ok = false, msg = tostring(res or "Refused.") } end
	return { ok = true, msg = "Pet granted." }
end

handlers.Heal = function(player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return { ok = false, msg = "You have no living character." } end
	hum.Health = hum.MaxHealth
	return { ok = true, msg = "Healed." }
end

local lastCall = {}
local function invoke(player, action, a, b)
	if not isAdmin(player) then return { ok = false, msg = "Admins only." } end
	local fn = type(action) == "string" and handlers[action]
	if not fn then return { ok = false, msg = "Unknown request." } end
	local t = os.clock()
	if action ~= "Catalog" and lastCall[player] and t - lastCall[player] < 0.15 then
		return { ok = false, msg = "Slow down." }
	end
	if action ~= "Catalog" then lastCall[player] = t end
	local ok, res = pcall(fn, player, a, b)
	if not ok then
		warn("AdminServer:", res)
		return { ok = false, msg = "Error: " .. tostring(res) }
	end
	return res
end
remote.OnServerInvoke = invoke

-- Test hook: ServerStorage.AdminDebug:Invoke(action, a, b) runs as the first player
local dbg = ServerStorage:FindFirstChild("AdminDebug") or Instance.new("BindableFunction")
dbg.Name = "AdminDebug"
dbg.OnInvoke = function(action, a, b)
	local p = Players:GetPlayers()[1]
	if not p then return { ok = false, msg = "no player" } end
	return invoke(p, action, a, b)
end
dbg.Parent = ServerStorage
]==========])
put("StarterPlayer.StarterPlayerScripts.SkillsClient", "LocalScript", 1378938636, [==========[
-- Elysium: Ringbearers — skills window, mana, spells, skinning and creature animation (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "SkillsClient".
--
--   J (printed letter) or the Skills button in the character menu (C): the Skills
--     window. Every skill's level, XP bar and current bonuses (Strength, Dexterity,
--     Magic Attunement, Hunting, plus Mining / Smithing / Crafting when present),
--     the skinning knife carried and the placeholder spells.
--   Z / X / V: Ember Bolt / Mend / Aegis (placeholder spells). The server picks
--     the target from where the camera looks.
--   XP popups, the mana bar, the skinning progress bar and spell effects.
--   Creature legs, necks and tails swing from their speed (CreatureModels.animate).
-- The server decides everything; this script draws it and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local Skills = ReplicatedStorage:WaitForChild("Skills")
local D = require(Skills:WaitForChild("SkillData"))
local MODELS = require(Skills:WaitForChild("CreatureModels"))
local K = D.K
local skillRemote = ReplicatedStorage:WaitForChild("SkillRemote", 60)
local skillEvent = ReplicatedStorage:WaitForChild("SkillEvent", 60)
local Col = UI.Color

local CFG = {
	OpenKey = "J",
	PanelSize = Vector2.new(980, 700),
	ManaColor = Col.Mana,
	-- a skill is told by its name, not a colour of its own: lines fill in ink-soft
	SkillColor = { Strength = Col.InkSoft, Dexterity = Col.InkSoft, Magic = Col.InkSoft, Hunting = Col.InkSoft },
	AnimRadius = 260,
}

local toggleHook = Instance.new("BindableEvent")
toggleHook.Name = "ToggleSkills"
toggleHook.Parent = script

local function playing() return player:GetAttribute("CharacterName") ~= nil end

---------------------------------------------------------------------------
-- HUD: mana, shield, spell keys, XP popups, skinning bar
---------------------------------------------------------------------------
local hudRoot = UI.screen("SkillsHUD", 5)
local hud = UI.new("Frame", {
	Name = "Magic", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -118),
	Size = UDim2.fromOffset(300, 46), BackgroundTransparency = 1, Visible = false, Parent = hudRoot,
})
local manaBar = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = hud })
UI.stroke(manaBar, Col.Line)
local manaFill = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = CFG.ManaColor, BorderSizePixel = 0, Parent = manaBar })
local shieldLabel = UI.text("Caption", "", { Position = UDim2.fromOffset(0, -18), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Col.Tide, Parent = hud })
local spellRow = UI.new("Frame", { Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = hud })
UI.list(spellRow, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
local spellTiles = {}
for i, id in ipairs(K.Spells.Order) do
	local sp = K.Spells[id]
	local tile = UI.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(92, 28), BackgroundColor3 = Col.Panel2, BackgroundTransparency = 0.25, BorderSizePixel = 0, Parent = spellRow })
	UI.stroke(tile, Col.Line)
	UI.text("Caption", sp.key .. "  " .. sp.name, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = tile })
	local cd = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.Black, BackgroundTransparency = 0.45, BorderSizePixel = 0, Parent = tile })
	spellTiles[id] = { tile = tile, cd = cd, readyAt = 0, dur = sp.cooldown }
end

local skinBack = UI.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.62, 0), Size = UDim2.fromOffset(260, 34),
	BackgroundColor3 = Col.Panel, BackgroundTransparency = 0.15, BorderSizePixel = 0, Visible = false, Parent = hudRoot,
})
UI.stroke(skinBack, Col.Line)
local skinText = UI.text("Caption", "Skinning", { Position = UDim2.fromOffset(10, 2), Size = UDim2.new(1, -20, 0, 16), Parent = skinBack })
local skinTrack = UI.new("Frame", { Position = UDim2.fromOffset(10, 21), Size = UDim2.new(1, -20, 0, 5), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = skinBack })
local skinFill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.InkSoft, BorderSizePixel = 0, Parent = skinTrack })
local skinning = nil -- { t0, dur }

local popY = 0
local function popup(text, color)
	popY = (popY + 1) % 4
	local t = UI.text("Number", text, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 500 + popY * 20), Size = UDim2.fromOffset(300, 20),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color or Col.Ink, Parent = hudRoot,
	})
	UI.halo(t)
	UI.tween(t, 1.8, { TextTransparency = 1 })
	Debris:AddItem(t, 1.9)
end

local function refreshHUD()
	local char = player.Character
	local mx = char and char:GetAttribute("MaxMana")
	hud.Visible = playing() and mx ~= nil and not UI.anyOverlay("SkillsHUD")
	if mx then
		manaFill.Size = UDim2.fromScale(math.clamp((char:GetAttribute("Mana") or 0) / mx, 0, 1), 1)
		local sh = char:GetAttribute("Shield")
		shieldLabel.Text = sh and ("Aegis  %d"):format(sh) or ""
	end
end

---------------------------------------------------------------------------
-- Skills window
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumSkills", 33)
gui.Enabled = false
local dim = UI.new("TextButton", {
	AutoButtonColor = false, Text = "", Modal = true, BackgroundColor3 = Col.Bg, BackgroundTransparency = 1,
	BorderSizePixel = 0, Selectable = false, Size = UDim2.fromScale(1, 1), Parent = root,
})
local panel = UI.panel({
	Name = "Skills", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0),
	Size = UDim2.fromOffset(CFG.PanelSize.X, CFG.PanelSize.Y), Parent = root,
})
local scale = UI.new("UIScale", { Parent = panel })
local function fit()
	local s = root.AbsoluteSize
	local ui = root:FindFirstChildOfClass("UIScale")
	local k = ui and ui.Scale or 1
	scale.Scale = math.min(1, (s.X / k - 24) / CFG.PanelSize.X, (s.Y / k - 24) / CFG.PanelSize.Y)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()
UI.text("Title", "Skills", { Position = UDim2.fromOffset(32, 22), Size = UDim2.fromOffset(300, 46), Parent = panel })
local sub = UI.text("Caption", "Levels 1-99 · bonuses grow with every level", { Position = UDim2.fromOffset(34, 68), Size = UDim2.fromOffset(600, 16), Parent = panel })
local closeBtn = UI.button("X", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 26), Size = UDim2.fromOffset(44, 44), Parent = panel }, "ghost")
local body = UI.new("ScrollingFrame", {
	Position = UDim2.fromOffset(32, 96), Size = UDim2.new(1, -64, 1, -120), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 4, ScrollBarImageColor3 = Col.Line, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = panel,
})
UI.list(body, 10, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

local cards = {}
local function card(order, title, color)
	local c = UI.new("Frame", { LayoutOrder = order, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = body })
	UI.stroke(c, Col.Line)
	UI.padding(c, 12, 16)
	local name = UI.text("Subheading", title, { Size = UDim2.new(0.6, 0, 0, 24), Parent = c })
	local lvl = UI.text("Heading", "1", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.4, 0, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Col.Ink, Parent = c })
	local track = UI.new("Frame", { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Col.Bg, BorderSizePixel = 0, Parent = c })
	local fill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.InkSoft, BorderSizePixel = 0, Parent = track })
	local xp = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 16), Parent = c })
	local lines = UI.text("Small", "", { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Col.Muted, Parent = c })
	return { frame = c, lvl = lvl, fill = fill, xp = xp, lines = lines }
end
for i, skill in ipairs(K.Skills.Order) do cards[skill] = card(i, K.Skills.Names[skill], CFG.SkillColor[skill]) end
for i, skill in ipairs(K.Skills.Others) do cards[skill] = card(10 + i, skill) end
local extra = card(30, "Hunting kit and spells", Col.Ink)
extra.lvl.Text = ""
extra.fill.Parent.Visible = false

local snap -- last snapshot from the server

local function fmt(n) return tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") end

local function refreshWindow()
	if not gui.Enabled then return end
	for _, skill in ipairs(K.Skills.Order) do
		local cdata = cards[skill]
		local xp = player:GetAttribute(skill .. "XP") or 0
		local p, l = D.progress(skill, xp)
		cdata.lvl.Text = tostring(l)
		cdata.fill.Size = UDim2.fromScale(p, 1)
		local nextXp = l < K.Skills.MaxLevel and D.xpForLevel(skill, l + 1) or nil
		cdata.xp.Text = nextXp and ("%s / %s XP  ·  %s to level %d"):format(fmt(xp), fmt(nextXp), fmt(nextXp - xp), l + 1) or (fmt(xp) .. " XP  ·  max level")
		local txt = {}
		for _, b in ipairs(D.bonusLines(skill, l)) do table.insert(txt, b.text) end
		if skill == "Hunting" then table.insert(txt, ("Levels %.1fx faster than combat skills"):format(K.Skills.Speed.Hunting or 1)) end
		cdata.lines.Text = table.concat(txt, "   ·   ")
	end
	for _, skill in ipairs(K.Skills.Others) do
		local cdata = cards[skill]
		local xp = player:GetAttribute(skill .. "XP")
		cdata.frame.Visible = xp ~= nil
		if xp then
			local p, l = D.progress(skill, xp)
			cdata.lvl.Text = tostring(l)
			cdata.fill.Size = UDim2.fromScale(p, 1)
			cdata.xp.Text = ("%s XP"):format(fmt(xp))
			cdata.lines.Text = ""
		end
	end
	local t = {}
	if snap and snap.knife then
		table.insert(t, ("Skinning knife: %s (tier %d), %.1f s per skin"):format(snap.knife.mat, snap.knife.tier, D.skinSeconds(snap.knife.tier)))
	else
		table.insert(t, "No skinning knife: forge one at an anvil (Smithing) to skin what you hunt.")
	end
	local char = player.Character
	local cost = char and char:GetAttribute("SkillSpellCost") or 1
	for _, id in ipairs(K.Spells.Order) do
		local sp = K.Spells[id]
		table.insert(t, ("[%s] %s: %d mana, %.1f s. %s"):format(sp.key, sp.name, math.floor(sp.cost * cost + 0.5), sp.cooldown, sp.desc))
	end
	extra.xp.Text = ""
	extra.lines.Text = table.concat(t, "\n")
end

local function setOpen(on)
	if on and not playing() then return end
	gui.Enabled = on
	UI.setOverlay("ElysiumSkills", on)
	if on then
		task.spawn(function()
			local ok, s = pcall(skillRemote.InvokeServer, skillRemote, "snapshot")
			if ok and s then snap = s end
			refreshWindow()
		end)
		refreshWindow()
	end
	refreshHUD()
end
closeBtn.MouseButton1Click:Connect(function() setOpen(false) end)
dim.MouseButton1Click:Connect(function() setOpen(false) end)
-- opened from the character menu (C): drawn on top of it; closing returns there
toggleHook.Event:Connect(function() setOpen(not gui.Enabled) end)

for _, skill in ipairs(K.Skills.Order) do
	player:GetAttributeChangedSignal(skill .. "XP"):Connect(refreshWindow)
end
for _, skill in ipairs(K.Skills.Others) do
	player:GetAttributeChangedSignal(skill .. "XP"):Connect(refreshWindow)
end
player:GetAttributeChangedSignal("CharacterName"):Connect(function()
	if not playing() then setOpen(false) end
	refreshHUD()
end)
UI.OverlayChanged:Connect(refreshHUD)

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
local camera = workspace.CurrentCamera
local function cast(id)
	local tile = spellTiles[id]
	if not tile or os.clock() < tile.readyAt then return end
	local look = (workspace.CurrentCamera or camera).CFrame.LookVector
	task.spawn(function()
		local ok, done = pcall(skillRemote.InvokeServer, skillRemote, "cast", id, look)
		if ok and done then
			tile.readyAt = os.clock() + K.Spells[id].cooldown
		end
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then return end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if UI.keyIs(input, CFG.OpenKey) then
		setOpen(not gui.Enabled)
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape and gui.Enabled then
		setOpen(false)
		return
	end
	if not playing() or UI.anyOverlay() then return end
	for _, id in ipairs(K.Spells.Order) do
		if UI.keyIs(input, K.Spells[id].key) then cast(id) return end
	end
end)

---------------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------------
local fxFolder = Instance.new("Folder")
fxFolder.Name = "SkillFX"
fxFolder.Parent = workspace

local function bolt(from, to)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.8, 0.8, 0.8)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromHex("#ff8a3a")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.CFrame = CFrame.new(from)
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 4
	fire.Parent = p
	local light = Instance.new("PointLight")
	light.Color = p.Color
	light.Range = 12
	light.Parent = p
	p.Parent = fxFolder
	local dist = (to - from).Magnitude
	local tw = game:GetService("TweenService"):Create(p, TweenInfo.new(math.clamp(dist / 120, 0.08, 0.5), Enum.EasingStyle.Linear), { CFrame = CFrame.new(to) })
	tw:Play()
	tw.Completed:Connect(function()
		fire.Enabled = false
		p.Transparency = 1
		Debris:AddItem(p, 1)
	end)
end

local function sparkle(model, color)
	local r = model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart)
	if not r then return end
	local a = Instance.new("Attachment")
	a.Parent = r
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(0.35, 0)
	pe.Lifetime = NumberRange.new(0.6, 1)
	pe.Speed = NumberRange.new(2, 4)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Rate = 0
	pe.Parent = a
	pe:Emit(30)
	Debris:AddItem(a, 1.5)
end

skillEvent.OnClientEvent:Connect(function(kind, a, b, c, d, e)
	if kind == "XP" then
		-- a = skill, b = amount (SkillService batches them)
		local n = tonumber(b) or 0
		popup(("+%s %s"):format(n >= 10 and tostring(math.floor(n)) or ("%.1f"):format(n), K.Skills.Names[a] or tostring(a)), Col.InkSoft)
	elseif kind == "LevelUp" then
		-- a level gained is announced, not cheered: the one gold thing on the HUD
		UI.toast("Level gained", ("%s %d"):format(K.Skills.Names[a] or a, b), nil, "hope")
	elseif kind == "Kill" then
		popup(("%s hunted"):format(a), Col.Ink)
	elseif kind == "SkinStart" then
		skinning = { t0 = os.clock(), dur = a }
		skinText.Text = "Skinning " .. tostring(b or "")
		skinBack.Visible = true
	elseif kind == "SkinEnd" then
		skinning = nil
		skinBack.Visible = false
		local why = ({ moved = "You moved: skinning stopped.", hit = "You were struck: skinning stopped.", taken = "Someone else took it first." })[a]
		if why then UI.toast("Skinning", why, nil, "warn") end
	elseif kind == "SkinDone" then
		skinning = nil
		skinBack.Visible = false
		for _, g in ipairs(a or {}) do
			local def = require(ReplicatedStorage:WaitForChild("ItemData")).Items[g.id]
			popup(("%d x %s"):format(g.n, def and def.name or g.id), Col.Ink)
		end
	elseif kind == "CastFX" then
		-- a = caster, b = spell, c = from, d = to, e = target
		if b == "EmberBolt" and typeof(c) == "Vector3" and typeof(d) == "Vector3" then
			bolt(c, d)
		elseif b == "Mend" then
			sparkle(e or a, Color3.fromHex("#9fe0a0"))
		elseif b == "Aegis" then
			sparkle(e or a, Color3.fromHex("#9fb4ff"))
		end
	end
end)

---------------------------------------------------------------------------
-- Per frame: HUD bars, spell cooldowns, shields, creatures
---------------------------------------------------------------------------
local animState = setmetatable({}, { __mode = "k" })
local bubbles = {} -- [char] = sphere
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	for _, tile in pairs(spellTiles) do
		local left = tile.readyAt - t
		tile.cd.Size = UDim2.fromScale(left > 0 and math.clamp(left / tile.dur, 0, 1) or 0, 1)
	end
	if skinning then
		skinFill.Size = UDim2.fromScale(math.clamp((t - skinning.t0) / skinning.dur, 0, 1), 1)
	end
	local char = player.Character
	if char and char:GetAttribute("MaxMana") then
		manaFill.Size = UDim2.fromScale(math.clamp((char:GetAttribute("Mana") or 0) / char:GetAttribute("MaxMana"), 0, 1), 1)
	end
	-- Aegis bubbles on every shielded character in view
	for _, p in ipairs(Players:GetPlayers()) do
		local ch = p.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		local sh = ch and ch:GetAttribute("Shield")
		local b = ch and bubbles[ch]
		if sh and r then
			if not b then
				b = Instance.new("Part")
				b.Shape = Enum.PartType.Ball
				b.Size = Vector3.new(7, 7, 7)
				b.Material = Enum.Material.ForceField
				b.Color = Color3.fromHex("#9fb4ff")
				b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.CastShadow = true, false, false, false, false
				b.Parent = fxFolder
				bubbles[ch] = b
			end
			b.CFrame = r.CFrame
		elseif b then
			b:Destroy()
			bubbles[ch] = nil
		end
	end
	for ch, b in pairs(bubbles) do
		if not ch.Parent then b:Destroy() bubbles[ch] = nil end
	end
	-- creatures
	local cf = workspace:FindFirstChild("Creatures")
	local cam = workspace.CurrentCamera
	if cf and cam then
		local cp = cam.CFrame.Position
		for _, m in ipairs(cf:GetChildren()) do
			local r = m.PrimaryPart
			if r and (r.Position - cp).Magnitude < CFG.AnimRadius then
				local st = animState[m]
				if not st then st = {} animState[m] = st end
				MODELS.animate(m, st, dt)
			end
		end
	end
end)

local function watchChar(char)
	char:GetAttributeChangedSignal("Mana"):Connect(refreshHUD)
	char:GetAttributeChangedSignal("Shield"):Connect(refreshHUD)
	char:GetAttributeChangedSignal("MaxMana"):Connect(refreshHUD)
	refreshHUD()
end
player.CharacterAdded:Connect(watchChar)
if player.Character then watchChar(player.Character) end
refreshHUD()
]==========])

local text = table.concat(report, "\n")
local out = game:GetService("ServerStorage"):FindFirstChild("DesignInstallReport2") or Instance.new("StringValue")
out.Name = "DesignInstallReport2"
out.Value = text
out.Parent = game:GetService("ServerStorage")
print("Elysium design system, part 2:\n" .. text)

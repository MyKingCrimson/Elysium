-- Elysium: Ringbearers — hotbar and inventory (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "InventoryClient".
--
-- Hotbar: bottom centre, keys 1-9. A weapon slot makes you hold that weapon;
-- an item slot uses the item. The slot you hold is lit in gilt.
-- Inventory: ` (backquote), B or I, Y on a gamepad, the Bag button on touch.
-- Move items by dragging (mouse) or by picking a slot and then another
-- (click/tap/A twice). Use or hold with right-click, X, or the Use button.
-- Sort tidies the pack. The load bar shows carried weight against the
-- carry limit (Strength, and a little Vigor). The server owns the data (GameServer); this
-- script only draws it and sends requests.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local C = UI.Color
local DEF = ITEMS.Items
local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("InventoryRemote")

local inv = nil -- last Sync from the server
local slots = {} -- every drawn slot: { button, container, index, iconId, ... }
local invOpen = false
local picked -- slot picked for moving (see Picking below)

---------------------------------------------------------------------------
-- Item text for tooltips and the held-weapon card
---------------------------------------------------------------------------
local function weaponStats(def)
	local w = def and def.weapon and WEAPONS[def.weapon]
	if not w then return {} end
	local windup = w.Light.Windup
	local speed = windup <= 0.25 and "Fast" or (windup <= 0.4 and "Medium" or "Slow")
	return {
		{ "Speed", speed },
		{ "Reach", ("%g studs"):format(w.Light.Range) },
		{ "Combo", ("%d hits"):format(w.Chain) },
		{ "Grip", w.TwoHanded and "Two hands" or "One hand" },
		{ "Heavy cost", ("%d resolve"):format(w.Heavy.Cost) },
	}
end

local function tooltipFor(s, container, anchor)
	local def = s and DEF[s.id]
	if not def then return end
	local rarity = UI.Rarity[def.rarity] or UI.Rarity.common
	local hint
	if def.kind == "weapon" then
		hint = container == "bag" and "Right-click to hold" or "Right-click or press its key to hold"
	elseif def.use then
		hint = "Right-click to use"
	end
	local stats = weaponStats(def)
	-- [ElysiumEquip] armor stats and hint
	if def.stats and (def.kind == "armor" or def.kind == "ring" or def.kind == "accessory") then
		for _, k in ipairs({ "Armor", "Poise", "Health", "Resolve", "Ward", "Speed" }) do
			local v = def.stats[k]
			if v and v ~= 0 then table.insert(stats, { k, (k == "Speed" and "%+.1f" or "%d"):format(v) }) end
		end
		if def.set then table.insert(stats, { "Set", def.set }) end
		hint = "Right-click to wear  ·  C opens Equipment"
	end
	if def.use then
		table.insert(stats, { "Restores", ("%d health%s"):format(def.use.heal, def.use.over > 0 and (" over %gs"):format(def.use.over) or "") })
	end
	if def.stack > 1 then
		table.insert(stats, { "Carried", ("%d / %d"):format(s.count, def.stack) })
	end
	UI.showTooltip({
		title = def.name,
		titleColor = rarity.color,
		caption = rarity.name .. "  ·  " .. (def.caption or def.kind),
		body = def.desc,
		stats = stats,
		hint = hint,
	}, (UI.InputMode ~= "mouse") and anchor or nil)
end

---------------------------------------------------------------------------
-- Slot component
---------------------------------------------------------------------------
local function makeSlot(parent, size, container, index, key, props)
	local b = UI.new("TextButton", {
		Name = container .. index,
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
	-- inner bevel
	UI.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 190, 190)),
		Parent = b,
	})
	local holder = UI.new("Frame", {
		Name = "Holder",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(5, 5),
		Size = UDim2.new(1, -10, 1, -10),
		Parent = b,
	})
	local count = UI.text("Number", "", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -4, 1, -1),
		Size = UDim2.fromOffset(40, 16),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.Ink,
		TextSize = 13,
		TextStrokeTransparency = 0.4,
		ZIndex = 3,
		Parent = b,
	})
	if key then
		UI.text("Caption", tostring(key), {
			Position = UDim2.fromOffset(5, 2),
			Size = UDim2.fromOffset(14, 14),
			TextColor3 = C.Muted,
			TextSize = 12,
			ZIndex = 3,
			Parent = b,
		})
	end
	-- the held marker: a gilt diamond on the top edge
	local mark = UI.new("Frame", {
		Name = "Held",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(8, 8),
		Rotation = 45,
		BackgroundColor3 = C.Accent,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 4,
		Parent = b,
	})
	local scale = UI.new("UIScale", { Parent = b })
	local entry = {
		button = b, stroke = stroke, holder = holder, count = count, mark = mark, scale = scale,
		container = container, index = index, iconId = nil, hovered = false,
	}
	for k, v in pairs(props or {}) do b[k] = v end
	UI.selectable(b)
	table.insert(slots, entry)
	return entry
end

local function slotData(entry)
	if not inv then return nil end
	local list = inv[entry.container]
	return list and list[entry.index] or nil
end

local function paintSlot(entry)
	local s = slotData(entry)
	local id = s and s.id or nil
	if entry.iconId ~= id then
		entry.holder:ClearAllChildren()
		entry.iconId = id
		if id and DEF[id] then UI.itemIcon(DEF[id], entry.holder) end
	end
	entry.count.Text = (s and s.count > 1) and tostring(s.count) or ""
	local held = entry.container == "bar" and inv and inv.active == entry.index and s ~= nil and DEF[s.id] and DEF[s.id].kind == "weapon"
	entry.mark.Visible = held and true or false
	local rarity = s and DEF[s.id] and UI.Rarity[DEF[s.id].rarity]
	local color = (picked == entry and C.AccentHi) or (held and C.Accent) or (entry.hovered and C.LineHi or C.Line)
	entry.stroke.Color = color
	entry.stroke.Thickness = (held or picked == entry) and 2 or 1
	entry.button.BackgroundTransparency = s and 0.12 or 0.45
	-- a thin rarity line along the bottom of non-common items
	local line = entry.button:FindFirstChild("Rarity")
	if rarity and s and DEF[s.id].rarity ~= "common" then
		if not line then
			line = UI.new("Frame", {
				Name = "Rarity",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -1),
				Size = UDim2.new(1, -8, 0, 2),
				BorderSizePixel = 0,
				ZIndex = 2,
				Parent = entry.button,
			})
		end
		line.BackgroundColor3 = rarity.color
		line.Visible = true
	elseif line then
		line.Visible = false
	end
end

---------------------------------------------------------------------------
-- Hotbar (HUD layer)
---------------------------------------------------------------------------
local hudRoot, hudGui = UI.screen("ElysiumHotbar", 11)
local hotbar = UI.new("Frame", {
	Name = "Hotbar",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -36),
	Size = UDim2.fromOffset(0, 60),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundTransparency = 1,
	Parent = hudRoot,
})
UI.list(hotbar, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
local hudSlots = {}
for i = 1, ITEMS.BarSize do
	hudSlots[i] = makeSlot(hotbar, 58, "bar", i, i, { LayoutOrder = i })
	hudSlots[i].button.Selectable = false
end
local heldName = UI.text("Label", "", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -100),
	Size = UDim2.fromOffset(400, 18),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = C.Ink,
	TextStrokeTransparency = 0.6,
	TextTransparency = 1,
	Parent = hudRoot,
})

---------------------------------------------------------------------------
-- Inventory screen
---------------------------------------------------------------------------
local invRoot, invGui = UI.screen("ElysiumInventory", 30)
invGui.Enabled = false

local dim = UI.new("TextButton", {
	Name = "Dim",
	AutoButtonColor = false,
	Text = "",
	Modal = true, -- frees the mouse from shift-lock
	BackgroundColor3 = C.Bg,
	BackgroundTransparency = 0.35,
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
	Parent = invRoot,
})

local PANEL_W, PANEL_H = 960, 600
local panel = UI.panel({
	Name = "Inventory",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(PANEL_W, PANEL_H),
	Parent = invRoot,
})
local panelScale = UI.new("UIScale", { Parent = panel })

-- header
UI.text("Title", "Inventory", { Position = UDim2.fromOffset(32, 20), Size = UDim2.fromOffset(400, 44), TextSize = 36, Parent = panel })
-- [ElysiumEquip] Equipment button: swaps to the equipment screen
UI.button("Equipment", function()
	local s = player:WaitForChild("PlayerScripts"):FindFirstChild("EquipmentClient")
	local hook = s and s:FindFirstChild("ToggleEquipment")
	if hook then hook:Fire() end
end, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -300, 0, 24),
	Size = UDim2.fromOffset(150, 32),
	Parent = panel,
}, "ghost")
UI.text("Label", "Ringbearer  ·  " .. player.DisplayName, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -32, 0, 34),
	Size = UDim2.fromOffset(400, 20),
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = panel,
})
UI.divider({ Position = UDim2.fromOffset(32, 66), Size = UDim2.new(1, -64, 0, 9) }).Parent = panel

-- left column: the held weapon and the ring
local left = UI.new("Frame", {
	Name = "Held",
	Position = UDim2.fromOffset(32, 92),
	Size = UDim2.fromOffset(290, 440),
	BackgroundTransparency = 1,
	Parent = panel,
})
UI.text("Label", "Held", { Size = UDim2.new(1, 0, 0, 18), Parent = left })
local heldCard = UI.panel({
	Position = UDim2.fromOffset(0, 24),
	Size = UDim2.new(1, 0, 0, 300),
	Parent = left,
}, { raised = true, ornament = false })
local heldIcon = UI.new("Frame", {
	Position = UDim2.fromOffset(16, 14),
	Size = UDim2.new(1, -32, 0, 118),
	BackgroundTransparency = 1,
	Parent = heldCard,
})
local heldTitle = UI.text("Heading", "", { Position = UDim2.fromOffset(16, 136), Size = UDim2.new(1, -32, 0, 30), Parent = heldCard })
local heldCaption = UI.text("Caption", "", { Position = UDim2.fromOffset(16, 166), Size = UDim2.new(1, -32, 0, 16), TextColor3 = C.Accent2, Parent = heldCard })
local heldStats = UI.new("Frame", { Position = UDim2.fromOffset(16, 192), Size = UDim2.new(1, -32, 0, 100), BackgroundTransparency = 1, Parent = heldCard })
UI.list(heldStats, 2)

UI.text("Label", "Ring", { Position = UDim2.fromOffset(0, 340), Size = UDim2.new(1, 0, 0, 18), Parent = left })
local ringRow = UI.new("Frame", { Position = UDim2.fromOffset(0, 364), Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Parent = left })
UI.list(ringRow, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
local ringPips = {}
for i = 1, 5 do
	local pip = UI.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(12, 12), Rotation = 45, BackgroundColor3 = C.Accent, BorderSizePixel = 0, Parent = ringRow })
	ringPips[i] = pip
end
local ringText = UI.text("Small", "", { LayoutOrder = 10, Size = UDim2.fromOffset(200, 24), TextColor3 = C.Muted, Parent = ringRow })
local ringLore = UI.text("Small", "Each death cracks the ring. At five it shatters, and the one who wore it is gone.", {
	Position = UDim2.fromOffset(0, 394),
	Size = UDim2.new(1, 0, 0, 40),
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	FontFace = UI.Font.BodyItalic,
	TextColor3 = C.Muted,
	TextSize = 12,
	Parent = left,
})

-- right column: pack grid and hotbar
local right = UI.new("Frame", {
	Name = "Pack",
	Position = UDim2.fromOffset(352, 92),
	Size = UDim2.fromOffset(576, 440),
	BackgroundTransparency = 1,
	Parent = panel,
})
UI.text("Label", "Pack", { Size = UDim2.fromOffset(200, 18), Parent = right })
local packCount = UI.text("Number", "", {
	Position = UDim2.fromOffset(60, 0),
	Size = UDim2.fromOffset(100, 18),
	TextColor3 = C.Muted,
	TextSize = 13,
	Parent = right,
})
UI.button("Sort", function() remote:FireServer("Sort") end, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, -6),
	Size = UDim2.fromOffset(84, 28),
	Parent = right,
}, "ghost")

local COLS, SLOT, GAP = 8, 64, 8
local grid = UI.new("Frame", {
	Position = UDim2.fromOffset(0, 28),
	Size = UDim2.fromOffset(COLS * SLOT + (COLS - 1) * GAP, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Parent = right,
})
UI.new("UIGridLayout", {
	CellSize = UDim2.fromOffset(SLOT, SLOT),
	CellPadding = UDim2.fromOffset(GAP, GAP),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = grid,
})
for i = 1, ITEMS.BagSize do
	makeSlot(grid, SLOT, "bag", i, nil, { LayoutOrder = i })
end

local barTop = 28 + math.ceil(ITEMS.BagSize / COLS) * (SLOT + GAP) + 18
UI.text("Label", "Hotbar", { Position = UDim2.fromOffset(0, barTop), Size = UDim2.fromOffset(200, 18), Parent = right })
local invBar = UI.new("Frame", {
	Position = UDim2.fromOffset(0, barTop + 26),
	Size = UDim2.fromOffset(576, 58),
	BackgroundTransparency = 1,
	Parent = right,
})
UI.list(invBar, 6, Enum.FillDirection.Horizontal)
for i = 1, ITEMS.BarSize do
	makeSlot(invBar, 58, "bar", i, i, { LayoutOrder = i })
end

local loadTop = barTop + 26 + 58 + 20
UI.text("Label", "Load", { Position = UDim2.fromOffset(0, loadTop), Size = UDim2.fromOffset(100, 18), Parent = right })
local loadValue = UI.text("Number", "", {
	Position = UDim2.fromOffset(0, loadTop),
	Size = UDim2.new(1, 0, 0, 18),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = C.Ink,
	TextSize = 13,
	Parent = right,
})
local loadBar = UI.bar(C.Accent2, 6, { Position = UDim2.fromOffset(0, loadTop + 22), Size = UDim2.new(1, 0, 0, 6), Parent = right })

-- shown while a slot is picked: what you can do with it
local actions = UI.new("Frame", {
	Name = "Actions",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 32, 1, -16),
	Size = UDim2.fromOffset(500, 34),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = panel,
})
UI.list(actions, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
local pickedLabel = UI.text("Label", "", { LayoutOrder = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34), TextColor3 = C.Accent, Parent = actions })
local useButton, useLabel = UI.button("Use", nil, { LayoutOrder = 2, Size = UDim2.fromOffset(96, 32), Parent = actions }, "primary")
local cancelButton = UI.button("Cancel", nil, { LayoutOrder = 3, Size = UDim2.fromOffset(96, 32), Parent = actions }, "ghost")

-- footer hints
local foot = UI.new("Frame", {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -32, 1, -20),
	Size = UDim2.fromOffset(420, 22),
	BackgroundTransparency = 1,
	Parent = panel,
})
UI.list(foot, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
local order = 0
local function footHints()
	for _, c in ipairs(foot:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	order = 0
	local list
	if UI.isGamepad() then
		list = { { "A", "Pick / place" }, { "X", "Use or hold" }, { "B", "Close" } }
	elseif UI.isTouch() then
		list = { { "Tap", "Pick, then tap a slot to place" } }
	else
		list = { { "LMB", "Drag or pick" }, { "RMB", "Use or hold" }, { "B", "Close" } }
	end
	for _, h in ipairs(list) do
		order += 1
		UI.keycap(h[1], { LayoutOrder = order, Parent = foot })
		order += 1
		UI.text("Caption", h[2], { LayoutOrder = order, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), Parent = foot })
		order += 1
		UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.fromOffset(10, 1), Parent = foot })
	end
end
footHints()
UI.InputModeChanged:Connect(footHints)

local blur = Instance.new("BlurEffect")
blur.Name = "ElysiumInventoryBlur"
blur.Size = 0
blur.Enabled = false
blur.Parent = Lighting

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local lastHeldId
local FISTS = {
	name = "Bare hands", caption = "Fist style", weapon = "Fists", model = nil, icon = "fist",
	iconColor = C.Ink, kind = "weapon",
}
local function renderHeld()
	local s = inv and inv.bar[inv.active]
	local def = s and DEF[s.id]
	local id = def and def.kind == "weapon" and s.id or nil
	if not id and inv and inv.active == 0 and inv.fist then
		id = "Fists"
		def = FISTS
	end
	if id == lastHeldId then return end
	lastHeldId = id
	heldIcon:ClearAllChildren()
	for _, c in ipairs(heldStats:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	if not id then
		heldTitle.Text = "Nothing held"
		heldCaption.Text = ""
		return
	end
	if id == "Fists" then
		UI.text("Title", "✊", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 64, TextColor3 = C.Ink, Parent = heldIcon })
	else
		UI.itemIcon(def, heldIcon)
	end
	heldTitle.Text = def.name
	heldCaption.Text = string.upper(def.caption or "")
	for i, st in ipairs(weaponStats(def)) do
		local row = UI.new("Frame", { LayoutOrder = i, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Parent = heldStats })
		UI.text("Caption", st[1], { Size = UDim2.fromScale(0.5, 1), Parent = row })
		UI.text("Number", st[2], {
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromScale(0.5, 1),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = C.Ink,
			TextSize = 13,
			Parent = row,
		})
	end
end

local heldToken = 0
local lastActive
local function render()
	for _, e in ipairs(slots) do paintSlot(e) end
	if not inv then return end
	local used = 0
	for _, s in ipairs(inv.bag) do
		if s then used += 1 end
	end
	packCount.Text = ("%d / %d"):format(used, #inv.bag)
	if inv.load and inv.capacity then
		local over = inv.load > inv.capacity
		loadValue.Text = ("%s%.1f / %d"):format(over and "OVERBURDENED  " or "", inv.load, inv.capacity)
		loadValue.TextColor3 = over and C.Danger or C.Ink
		loadBar.fill.BackgroundColor3 = over and C.Danger or C.Accent2
		loadBar.set(math.min(1, inv.load / math.max(1, inv.capacity)))
	end
	renderHeld()
	-- name of the held item flashes above the hotbar when it changes
	if lastActive ~= nil and inv.active ~= lastActive then
		local s = inv.bar[inv.active]
		local def = (s and DEF[s.id]) or (inv.active == 0 and FISTS) or nil
		if def then
			heldToken += 1
			local token = heldToken
			heldName.Text = string.upper(def.name)
			heldName.TextTransparency = 0
			task.delay(1.4, function()
				if heldToken == token then UI.tween(heldName, 0.5, { TextTransparency = 1 }) end
			end)
		end
	end
	lastActive = inv.active
end

local function renderRing()
	local cracks = player:GetAttribute("RingCracks") or 0
	for i, pip in ipairs(ringPips) do
		pip.BackgroundColor3 = i <= cracks and C.Danger or C.Accent
	end
	ringText.Text = cracks == 0 and "Whole" or ("%d of 5 cracked"):format(cracks)
end
player:GetAttributeChangedSignal("RingCracks"):Connect(renderRing)
renderRing()

remote.OnClientEvent:Connect(function(event, data)
	if event == "Sync" then
		inv = data
		render()
	end
end)
remote:FireServer("Request")

---------------------------------------------------------------------------
-- Open and close
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- Picking: click/tap/A a slot to pick it, then another to place it there.
---------------------------------------------------------------------------
local function setPicked(e)
	if picked and picked ~= e then
		picked.stroke.Color = C.Line
		picked.pickedTween = nil
	end
	picked = e
	if e then
		local s = slotData(e)
		local def = s and DEF[s.id]
		pickedLabel.Text = def and string.upper(def.name) or ""
		useLabel.Text = (def and def.kind == "weapon") and "HOLD" or "USE"
		actions.Visible = true
		e.stroke.Color = C.AccentHi
		e.stroke.Thickness = 2
	else
		actions.Visible = false
	end
	for _, x in ipairs(slots) do
		if x ~= e then paintSlot(x) end
	end
end

local function useEntry(e)
	if not (e and slotData(e)) then return end
	if e.container == "bar" then
		remote:FireServer("Use", "bar", e.index)
	else
		remote:FireServer("Use", e.container, e.index)
	end
	UI.tween(e.scale, 0.06, { Scale = 0.94 })
	task.delay(0.07, function() UI.tween(e.scale, UI.Motion.Fast, { Scale = 1 }, Enum.EasingStyle.Back) end)
end

local function place(target)
	if not picked then return end
	if target ~= picked then
		remote:FireServer("Move", picked.container, picked.index, target.container, target.index)
		UI.tween(target.scale, 0.06, { Scale = 1.1 })
		task.delay(0.07, function() UI.tween(target.scale, UI.Motion.Fast, { Scale = 1 }, Enum.EasingStyle.Back) end)
	end
	setPicked(nil)
end

useButton.Activated:Connect(function()
	local e = picked
	setPicked(nil)
	useEntry(e)
end)
cancelButton.Activated:Connect(function() setPicked(nil) end)

local function setOpen(open)
	if open == invOpen then return end
	if open and UI.anyOverlay("Inventory") then return end
	invOpen = open
	UI.setOverlay("Inventory", open)
	UI.hideTooltip()
	if open then
		invGui.Enabled = true
		hudGui.Enabled = false
		renderRing()
		dim.BackgroundTransparency = 1
		UI.tween(dim, UI.Motion.Base, { BackgroundTransparency = 0.35 })
		panelScale.Scale = 0.96
		UI.tween(panelScale, UI.Motion.Base, { Scale = 1 })
		blur.Enabled = true
		UI.tween(blur, UI.Motion.Base, { Size = 14 })
		setPicked(nil)
		-- gamepad: start on the first pack slot
		for _, e in ipairs(slots) do
			if e.container == "bag" then
				UI.select(e.button)
				break
			end
		end
	else
		setPicked(nil)
		UI.clearSelection()
		UI.tween(blur, UI.Motion.Fast, { Size = 0 })
		task.delay(UI.Motion.Fast, function()
			if not invOpen then blur.Enabled = false end
		end)
		invGui.Enabled = false
		hudGui.Enabled = true
	end
end

dim.Activated:Connect(function() setOpen(false) end)

---------------------------------------------------------------------------
-- Slot input: hover, click, right-click, drag and drop
---------------------------------------------------------------------------
local dragging -- { from = entry, ghost = frame, start = Vector2 }
local pressed -- entry under a held left button
local dragRoot = UI.screen("ElysiumDrag", 90)

local function slotAt(pos)
	for _, e in ipairs(slots) do
		local b = e.button
		if b:IsDescendantOf(game) and b.Visible then
			local gui = b:FindFirstAncestorWhichIsA("ScreenGui")
			if gui and gui.Enabled then
				local p, s = b.AbsolutePosition, b.AbsoluteSize
				if pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y then
					return e
				end
			end
		end
	end
	return nil
end

for _, e in ipairs(slots) do
	local b = e.button
	b.SelectionGained:Connect(function()
		e.hovered = true
		paintSlot(e)
		tooltipFor(slotData(e), e.container, b)
	end)
	b.SelectionLost:Connect(function()
		e.hovered = false
		paintSlot(e)
		UI.hideTooltip()
	end)
	b.MouseEnter:Connect(function()
		e.hovered = true
		UI.tween(e.scale, UI.Motion.Fast, { Scale = 1.04 })
		paintSlot(e)
		if not dragging and (invOpen or e.container == "bar") then tooltipFor(slotData(e), e.container) end
	end)
	b.MouseLeave:Connect(function()
		e.hovered = false
		UI.tween(e.scale, UI.Motion.Fast, { Scale = 1 })
		paintSlot(e)
		UI.hideTooltip()
	end)
	b.MouseButton1Down:Connect(function()
		if slotData(e) and invOpen then
			pressed = { entry = e, start = UserInputService:GetMouseLocation() }
		end
	end)
	b.Activated:Connect(function()
		if dragging then return end
		if not invOpen then
			-- a plain click or tap on the HUD hotbar holds or uses that slot
			if e.container == "bar" then remote:FireServer("Activate", e.index) end
			return
		end
		-- in the inventory: pick, then place
		if picked then
			place(e)
		elseif slotData(e) then
			setPicked(e)
			if UI.isTouch() then tooltipFor(slotData(e), e.container, b) end
		end
	end)
	b.MouseButton2Click:Connect(function()
		if not slotData(e) then return end
		if e.container == "bar" then
			remote:FireServer("Activate", e.index)
		else
			remote:FireServer("Use", e.container, e.index)
		end
		UI.tween(e.scale, 0.06, { Scale = 0.94 })
		task.delay(0.07, function() UI.tween(e.scale, UI.Motion.Fast, { Scale = 1 }, Enum.EasingStyle.Back) end)
	end)
end

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
	local m = UserInputService:GetMouseLocation()
	if pressed and not dragging and (m - pressed.start).Magnitude > 5 then
		local e = pressed.entry
		local s = slotData(e)
		if s then
			UI.hideTooltip()
			local ghost = UI.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(60, 60),
				BackgroundColor3 = C.Panel2,
				BackgroundTransparency = 0.2,
				Parent = dragRoot,
			})
			UI.corner(ghost, 2)
			UI.stroke(ghost, C.Accent, 1)
			UI.itemIcon(DEF[s.id], ghost)
			e.holder.Visible = false
			dragging = { from = e, ghost = ghost }
		end
	end
	if dragging then
		local scale = dragRoot:FindFirstChildOfClass("UIScale")
		local k = scale and scale.Scale or 1
		dragging.ghost.Position = UDim2.fromOffset(m.X / k, m.Y / k)
		for _, e in ipairs(slots) do
			local over = slotAt(m) == e
			if over ~= e.hovered then
				e.hovered = over
				paintSlot(e)
			end
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	pressed = nil
	if not dragging then return end
	local d = dragging
	dragging = nil
	d.ghost:Destroy()
	d.from.holder.Visible = true
	local target = slotAt(UserInputService:GetMouseLocation())
	if target and target ~= d.from then
		remote:FireServer("Move", d.from.container, d.from.index, target.container, target.index)
		UI.tween(target.scale, 0.06, { Scale = 1.1 })
		task.delay(0.07, function() UI.tween(target.scale, UI.Motion.Fast, { Scale = 1 }, Enum.EasingStyle.Back) end)
	end
end)

---------------------------------------------------------------------------
-- Keys
---------------------------------------------------------------------------
local NUM = {
	[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4, [Enum.KeyCode.Five] = 5, [Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7, [Enum.KeyCode.Eight] = 8, [Enum.KeyCode.Nine] = 9,
}

UserInputService.InputBegan:Connect(function(input, processed)
	-- the default camera script binds I and O to zoom, which marks I as processed;
	-- let I through unless the player is typing in a text box
	if processed then return end
	if UI.Overlay.Menu then return end
	-- ` on QWERTY; B by the printed letter on every layout (` is ² on AZERTY). I is bound below.
	if input.KeyCode == Enum.KeyCode.Backquote or UI.keyIs(input, "B") then
		if player.Character then setOpen(not invOpen) end
		return
	end
	local n = NUM[input.KeyCode]
	if n and n <= ITEMS.BarSize and player.Character then
		remote:FireServer("Activate", n)
		local e = hudSlots[n]
		if e then
			UI.tween(e.scale, 0.05, { Scale = 0.92 })
			task.delay(0.06, function() UI.tween(e.scale, UI.Motion.Fast, { Scale = 1 }, Enum.EasingStyle.Back) end)
		end
	end
end)

-- I: the default camera binds I to zoom and swallows it, so bind it above the camera
game:GetService("ContextActionService"):BindActionAtPriority("ElysiumInventoryKey", function(_, state)
	if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
	if UI.Overlay.Menu or UserInputService:GetFocusedTextBox() or not player.Character then
		return Enum.ContextActionResult.Pass
	end
	setOpen(not invOpen)
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value + 10, Enum.KeyCode.I)

-- gamepad: Y opens and closes, B closes (or drops the pick), X uses the selected slot
local GuiService = game:GetService("GuiService")
UserInputService.InputBegan:Connect(function(input)
	if UI.Overlay.Menu then return end
	if input.KeyCode == Enum.KeyCode.ButtonY then
		if player.Character then setOpen(not invOpen) end
	elseif input.KeyCode == Enum.KeyCode.ButtonB and invOpen then
		if picked then setPicked(nil) else setOpen(false) end
	elseif input.KeyCode == Enum.KeyCode.ButtonX and invOpen then
		local sel = GuiService.SelectedObject
		for _, e in ipairs(slots) do
			if e.button == sel then
				useEntry(e)
				break
			end
		end
	end
end)

-- the touch Bag button (ControlsClient) toggles the inventory through this
local toggleHook = Instance.new("BindableEvent")
toggleHook.Name = "ToggleInventory"
toggleHook.Parent = script
toggleHook.Event:Connect(function()
	if player.Character and not UI.Overlay.Menu then setOpen(not invOpen) end
end)

-- the menu closes the inventory; the HUD hotbar hides with the menu or without a character
UI.OverlayChanged:Connect(function(name, open)
	if name == "Menu" and open then setOpen(false) end
end)
game:GetService("RunService").RenderStepped:Connect(function()
	hudRoot.Visible = player.Character ~= nil and not UI.Overlay.Menu
end)
player.CharacterRemoving:Connect(function() setOpen(false) end)

-- Purpose: the controls sheet: a small panel (F1) listing everything you can do, with the keys printed on your own keyboard.
-- Dependencies: ElysiumUI (design system), ControlsData (the one list of controls).
-- Public: none. L or F1 shows or hides it; Esc closes it. It does not block play, so it can stay open while you try things.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local CONTROLS = require(ReplicatedStorage:WaitForChild("ControlsData"))
local C = UI.Color

local COLUMN_W = 400
local KEYS_W = 118
local ROW_H = 22
-- which groups stand in which column (by name, in ControlsData order otherwise)
local LEFT = { Moving = true, Fighting = true, Magic = true }

local root, gui = UI.screen("ElysiumControls", 45)
gui.Enabled = false

local panel = UI.panel({ Name = "ControlsSheet", Visible = false, AutomaticSize = Enum.AutomaticSize.Y, Parent = root }, { plate = true })
local dock = UI.dock(panel, "left", COLUMN_W * 2 + 64, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
UI.padding(panel, UI.Space.l, UI.Space.xl)
UI.list(panel, 6)
UI.topRule(panel)

local header = UI.new("Frame", { LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Parent = panel })
UI.text("WindowTitle", "Controls", { Size = UDim2.new(0.6, 0, 1, 0), Parent = header })
local layoutNote = UI.text("Caption", "", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0),
	Size = UDim2.new(0.4, 0, 1, 0),
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = header,
})

local columns = UI.new("Frame", { LayoutOrder = 2, BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), Parent = panel })
UI.list(columns, UI.Space.xl, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

local function column(order: number): Frame
	local col = UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromOffset(COLUMN_W, 0), Parent = columns })
	UI.list(col, 3)
	return col
end
local cols = { column(1), column(2) }

UI.text("Caption", "L or F1 hides this list · Esc closes it", { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 18), TextColor3 = C.InkFaint, Parent = panel })

local function row(parent: Frame, order: number, caps: { string }, text: string)
	local r = UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, ROW_H), Parent = parent })
	local keys = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(KEYS_W, ROW_H), Parent = r })
	UI.list(keys, 3, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	for i, k in ipairs(caps) do UI.keycap(k, { LayoutOrder = i, Parent = keys }) end
	UI.text("Small", text, {
		Position = UDim2.fromOffset(KEYS_W + 8, 0),
		Size = UDim2.new(1, -KEYS_W - 8, 1, 0),
		TextColor3 = C.Ink,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = r,
	})
end

-- built when opened and when the input changes (keyboard or gamepad), never per frame
local function build()
	for _, col in ipairs(cols) do
		for _, ch in ipairs(col:GetChildren()) do
			if ch:IsA("GuiObject") then ch:Destroy() end
		end
	end
	local mode = UI.isGamepad() and "gamepad" or "keyboard"
	local order = { 0, 0 }
	for _, g in ipairs(CONTROLS.Groups) do
		local c = LEFT[g.name] and 1 or 2
		local shown = {}
		for _, e in ipairs(g) do
			local caps = CONTROLS.keys(e, mode)
			if #caps > 0 then table.insert(shown, { caps, e.text }) end
		end
		if #shown > 0 then
			order[c] += 1
			UI.text("Eyebrow", g.name, { LayoutOrder = order[c], Size = UDim2.new(1, 0, 0, 22), Parent = cols[c] })
			for _, s in ipairs(shown) do
				order[c] += 1
				row(cols[c], order[c], s[1], s[2])
			end
		end
	end
	-- say which layout the keys are shown for, so an AZERTY player can trust the caps
	local ok, a = pcall(UserInputService.GetStringForKeyCode, UserInputService, Enum.KeyCode.Q)
	layoutNote.Text = UI.styleText("Caption", mode == "gamepad" and "Gamepad" or ((ok and a == "A") and "Keys for AZERTY" or "Keys as printed"))
end

local open = false
local function setOpen(on: boolean)
	if on == open then return end
	open = on
	if on then
		build()
		gui.Enabled = true
		dock.show()
	else
		dock.hide()
		task.delay(UI.dur(UI.Motion.Panel), function()
			if not open then gui.Enabled = false end
		end)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if UserInputService:GetFocusedTextBox() then return end
	if input.KeyCode == CONTROLS.SheetKey or (not processed and UI.keyIs(input, CONTROLS.SheetLetter)) then
		setOpen(not open)
	elseif open and input.KeyCode == Enum.KeyCode.Escape then
		setOpen(false)
	end
end)

UI.InputModeChanged:Connect(function()
	if open then build() end
end)

-- other scripts (the pause menu) can open it
local hook = Instance.new("BindableEvent")
hook.Name = "ToggleControls"
hook.Parent = script
hook.Event:Connect(function() setOpen(not open) end)

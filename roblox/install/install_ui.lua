-- Elysium: Ringbearers — install the menu, characters, HUD, inventory and controls.
-- Paste into Studio's command bar (View > Command Bar) and press Enter.
-- Replaces: ReplicatedStorage.ElysiumUI, ItemData, RaceData; ServerScriptService.GameServer;
-- StarterPlayerScripts.MenuClient, HUDClient, InventoryClient, ControlsClient.
-- Patches the combat scripts in place (each patch runs once and is skipped if already there):
--   WeaponData + WeaponAnims: the Fists weapon and its animations
--   CombatServer: CombatEquip hook, bare hands, carry-weight slow
--   CombatClient: CombatAction hook for touch and gamepad
-- It does not replace the combat scripts, so other changes in them are kept.
local SP = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local parents = { ReplicatedStorage = RS, ServerScriptService = SSS, StarterPlayerScripts = SP }
local function put(parentName, name, class, source)
	local parent = parents[parentName]
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
	local s = Instance.new(class)
	s.Name = name
	s.Source = source
	s.Parent = parent
	print(("Elysium UI: installed %s.%s (%d chars)"):format(parentName, name, #source))
end
local function patch(scriptObj, label, marker, anchor, replacement, last)
	if not scriptObj then warn("Elysium UI: script for '" .. label .. "' not found") return end
	local s = scriptObj.Source
	if s:find(marker, 1, true) then print("Elysium UI: " .. label .. " already there") return end
	local i, j
	if last then
		local from = 1
		while true do
			local a, b = s:find(anchor, from, true)
			if not a then break end
			i, j, from = a, b, b + 1
		end
	else
		i, j = s:find(anchor, 1, true)
	end
	if not i then warn("Elysium UI: could not place " .. label .. " (anchor not found)") return end
	scriptObj.Source = s:sub(1, i - 1) .. replacement .. s:sub(j + 1)
	print("Elysium UI: patched " .. label)
end
put("ReplicatedStorage", "ElysiumUI", "ModuleScript", [==[-- Elysium: Ringbearers — UI design system (shared, client side)
-- Put this ModuleScript in ReplicatedStorage, named "ElysiumUI".
--
-- One place for the look of every screen: colour and type tokens taken from
-- the Elysium world viewer (app.py: dark ink, parchment text, gilt accent,
-- sage secondary, hairline borders, serif type), plus the components the
-- menus, HUD and inventory are built from. See roblox/ui/DESIGN.md.
--
-- Usage:  local UI = require(ReplicatedStorage.ElysiumUI)
--         local screen = UI.screen("Inventory", 20)
--         local panel = UI.panel({ Size = UDim2.fromOffset(400, 300), Parent = screen })

local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local UI = {}

---------------------------------------------------------------------------
-- Tokens
---------------------------------------------------------------------------
local function hex(s)
	return Color3.fromHex(s)
end

UI.Color = {
	-- from the world viewer
	Bg = hex("#14110f"), -- deepest background, screen dims
	Panel = hex("#1e1a16"), -- panels
	Panel2 = hex("#26211b"), -- raised surfaces: slots, inputs, buttons
	Ink = hex("#e8ddc8"), -- primary text (parchment)
	Muted = hex("#9b8e76"), -- secondary text, captions
	Accent = hex("#c9a14a"), -- gilt: titles, focus, active, primary action
	Accent2 = hex("#7c9c84"), -- sage: meta lines, positive state
	Line = hex("#3a3128"), -- hairline borders and dividers
	-- added for the game, tuned to sit on the same palette
	AccentHi = hex("#e6c46e"), -- hover/pressed gilt
	LineHi = hex("#5a4a36"), -- hovered border
	Black = hex("#0b0908"),
	Health = hex("#a8322d"),
	HealthChip = hex("#e8ddc8"),
	Poise = hex("#c9a14a"),
	Resolve = hex("#6f8fa6"),
	Danger = hex("#d0533f"),
	Parry = hex("#f4ecdc"),
	Stagger = hex("#a77cc6"),
}

-- Item rarity, from common to unique. Matches the rarity words in the database.
UI.Rarity = {
	common = { name = "Common", color = hex("#b9ad95") },
	uncommon = { name = "Uncommon", color = hex("#7c9c84") },
	rare = { name = "Rare", color = hex("#6f8fa6") },
	legendary = { name = "Legendary", color = hex("#c9a14a") },
	unique = { name = "Unique", color = hex("#b07cc6") },
}

local function face(enumName, weight, style)
	local ok, f = pcall(function()
		local base = Font.fromEnum(Enum.Font[enumName])
		return Font.new(base.Family, weight or Enum.FontWeight.Regular, style or Enum.FontStyle.Normal)
	end)
	if ok then return f end
	return Font.fromEnum(Enum.Font.SourceSans)
end

-- Serif throughout, like the viewer. Garamond for display, Merriweather for
-- reading text, Source Sans for small caps labels and numbers where a serif
-- would blur at 12-14 px.
UI.Font = {
	Display = face("Garamond", Enum.FontWeight.SemiBold),
	DisplayBold = face("Garamond", Enum.FontWeight.Bold),
	Body = face("Merriweather", Enum.FontWeight.Regular),
	BodyItalic = face("Merriweather", Enum.FontWeight.Regular, Enum.FontStyle.Italic),
	BodyBold = face("Merriweather", Enum.FontWeight.Bold),
	Label = face("SourceSans", Enum.FontWeight.SemiBold),
	LabelBold = face("SourceSans", Enum.FontWeight.Bold),
}

-- Type scale (px at 1080p). Labels are written in capitals.
UI.Type = {
	Hero = { font = "DisplayBold", size = 96 },
	Title = { font = "DisplayBold", size = 40 },
	Heading = { font = "Display", size = 26 },
	Subheading = { font = "Display", size = 20 },
	Body = { font = "Body", size = 15 },
	Small = { font = "Body", size = 13 },
	Label = { font = "Label", size = 14 },
	Caption = { font = "Label", size = 12 },
	Number = { font = "LabelBold", size = 14 },
}

UI.Space = { xs = 4, s = 8, m = 12, l = 16, xl = 24, xxl = 36 }
UI.Radius = 3 -- crisp: nearly square corners
UI.Motion = {
	Fast = 0.12, -- hover, press
	Base = 0.22, -- panels in/out
	Slow = 0.6, -- title cards, fades
	Ease = Enum.EasingStyle.Quint,
}

---------------------------------------------------------------------------
-- Settings shared by every client script (modules are shared per client)
---------------------------------------------------------------------------
local settingsChanged = Instance.new("BindableEvent")
UI.Settings = {
	UIScale = 1, -- 0.9 / 1 / 1.15
	ShowHints = true,
	MenuMotion = true,
}
UI.SettingsChanged = settingsChanged.Event
function UI.setSetting(key, value)
	UI.Settings[key] = value
	settingsChanged:Fire(key, value)
end

-- Open/close state of full-screen panels, so scripts don't fight over the mouse.
local overlayChanged = Instance.new("BindableEvent")
UI.Overlay = {}
UI.OverlayChanged = overlayChanged.Event
function UI.setOverlay(name, open)
	UI.Overlay[name] = open or nil
	overlayChanged:Fire(name, open)
end
function UI.anyOverlay(except)
	for k in pairs(UI.Overlay) do
		if k ~= except then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- Input mode: "mouse", "touch" or "gamepad", from the last input used.
-- Screens re-lay themselves out for touch (bigger targets, no key hints)
-- and drive selection for gamepads.
---------------------------------------------------------------------------
local GuiService = game:GetService("GuiService")
local modeChanged = Instance.new("BindableEvent")
UI.InputModeChanged = modeChanged.Event
local function modeOf(t)
	if t == Enum.UserInputType.Touch then return "touch" end
	if string.find(t.Name, "Gamepad") then return "gamepad" end
	if t == Enum.UserInputType.Keyboard or string.find(t.Name, "Mouse") then return "mouse" end
	return nil
end
UI.InputMode = modeOf(UserInputService:GetLastInputType())
	or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled and "touch")
	or (UserInputService.GamepadEnabled and not UserInputService.MouseEnabled and "gamepad")
	or "mouse"
UserInputService.LastInputTypeChanged:Connect(function(t)
	local m = modeOf(t)
	if m and m ~= UI.InputMode then
		UI.InputMode = m
		modeChanged:Fire(m)
	end
end)
-- Roblox key codes follow QWERTY key positions. A letter shortcut should follow
-- the letter printed on the player's keyboard (on AZERTY, M sits where ; is).
function UI.keyIs(input, letter)
	local kc = input.KeyCode
	local ok, printed = pcall(UserInputService.GetStringForKeyCode, UserInputService, kc)
	if ok and type(printed) == "string" and printed ~= "" then
		return printed:upper() == letter
	end
	return kc == Enum.KeyCode[letter]
end

function UI.isTouch() return UI.InputMode == "touch" end
function UI.isGamepad() return UI.InputMode == "gamepad" end

-- Point gamepad selection at a button (does nothing for mouse and touch).
function UI.select(obj)
	if UI.InputMode == "gamepad" and obj and obj:IsDescendantOf(game) then
		GuiService.SelectedObject = obj
	end
end
function UI.clearSelection()
	GuiService.SelectedObject = nil
end

-- The gamepad selection ring: a gilt outline instead of Roblox's default.
local selectionRing = Instance.new("Frame")
selectionRing.Name = "ElysiumSelection"
selectionRing.BackgroundTransparency = 1
selectionRing.Size = UDim2.new(1, 6, 1, 6)
selectionRing.Position = UDim2.fromOffset(-3, -3)
do
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromHex("#e6c46e")
	st.Thickness = 2
	st.Parent = selectionRing
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 4)
	cr.Parent = selectionRing
end
function UI.selectable(obj)
	obj.Selectable = true
	obj.SelectionImageObject = selectionRing
	return obj
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
function UI.new(className, props, children)
	local inst = Instance.new(className)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if parent then inst.Parent = parent end
	return inst
end

function UI.tween(inst, time, props, style, direction)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or UI.Motion.Ease, direction or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

function UI.corner(parent, r)
	return UI.new("UICorner", { CornerRadius = UDim.new(0, r or UI.Radius), Parent = parent })
end

function UI.stroke(parent, color, thickness, transparency)
	return UI.new("UIStroke", {
		Color = color or UI.Color.Line,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function UI.padding(parent, all, horizontal)
	local v = UDim.new(0, all)
	local h = UDim.new(0, horizontal or all)
	return UI.new("UIPadding", { PaddingTop = v, PaddingBottom = v, PaddingLeft = h, PaddingRight = h, Parent = parent })
end

function UI.list(parent, padding, direction, hAlign, vAlign)
	-- a list layout would stack a panel's corner ticks as stray dots: drop them
	for _, c in ipairs(parent:GetChildren()) do
		if c:IsA("GuiObject") and c.Name:match("^Tick%d") then c:Destroy() end
	end
	return UI.new("UIListLayout", {
		Padding = UDim.new(0, padding or 0),
		FillDirection = direction or Enum.FillDirection.Vertical,
		HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = vAlign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

---------------------------------------------------------------------------
-- Screens: one ScreenGui per layer, scaled to the viewport (1080p = 1)
---------------------------------------------------------------------------
local screens = {}
local function viewportScale()
	local cam = workspace.CurrentCamera
	local v = cam and cam.ViewportSize or Vector2.new(1920, 1080)
	-- fit the 1920x1080 layout; phones stop at 0.5 so text stays readable
	return math.clamp(math.min(v.X / 1920, v.Y / 1080), 0.5, 1.6) * (UI.Settings.UIScale or 1)
end
local function rescale()
	local s = viewportScale()
	for _, sc in ipairs(screens) do
		if sc.Parent then sc.Value.Scale = s end
	end
end
UI.SettingsChanged:Connect(function(key)
	if key == "UIScale" then rescale() end
end)
task.defer(function()
	local cam = workspace.CurrentCamera
	if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale) end
end)

-- The design is laid out at 1920x1080. A child frame sized to
-- viewport / scale keeps scale-based positions correct after UIScale.
function UI.screen(name, displayOrder)
	local player = Players.LocalPlayer
	local gui = UI.new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = displayOrder or 0,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local root = UI.new("Frame", {
		Name = "Root",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	local scale = UI.new("UIScale", { Parent = root })
	local function fit()
		local s = viewportScale()
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	table.insert(screens, { Parent = gui, Value = scale })
	scale:GetPropertyChangedSignal("Scale"):Connect(function()
		root.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
	end)
	fit()
	return root, gui
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
-- kind: Hero | Title | Heading | Subheading | Body | Small | Label | Caption | Number
function UI.text(kind, text, props)
	local t = UI.Type[kind] or UI.Type.Body
	local label = UI.new("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = UI.Font[t.font],
		TextSize = t.size,
		TextColor3 = (kind == "Title" or kind == "Hero") and UI.Color.Accent
			or ((kind == "Caption" or kind == "Label") and UI.Color.Muted or UI.Color.Ink),
		Text = (kind == "Label" or kind == "Caption") and string.upper(text or "") or (text or ""),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		RichText = true,
		Size = UDim2.new(1, 0, 0, math.ceil(t.size * 1.35)),
	})
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then label[k] = v end
	end
	if props and props.Parent then label.Parent = props.Parent end
	return label
end

---------------------------------------------------------------------------
-- Surfaces
---------------------------------------------------------------------------
-- A panel: dark fill with a faint top-lit gradient, hairline border,
-- and gilt corner ticks (the viewer's map markers, as an ornament).
function UI.panel(props, opts)
	opts = opts or {}
	local p = UI.new("Frame", {
		BackgroundColor3 = opts.raised and UI.Color.Panel2 or UI.Color.Panel,
		BackgroundTransparency = opts.transparency or 0.04,
		BorderSizePixel = 0,
	})
	UI.corner(p)
	UI.stroke(p, UI.Color.Line)
	UI.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 205)),
		Parent = p,
	})
	if opts.ornament ~= false then
		for i, a in ipairs({ Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) }) do
			UI.new("Frame", {
				Name = "Tick" .. i,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(a.X, a.Y),
				Size = UDim2.fromOffset(5, 5),
				Rotation = 45,
				BackgroundColor3 = UI.Color.Accent,
				BorderSizePixel = 0,
				ZIndex = 3,
				Parent = p,
			})
		end
	end
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then p[k] = v end
	end
	if props and props.Parent then p.Parent = props.Parent end
	return p
end

-- A hairline divider with a gilt diamond in the middle.
function UI.divider(props, opts)
	opts = opts or {}
	local d = UI.new("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 9),
	})
	local fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	if opts.align == "left" then
		fade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	end
	local line = UI.new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = opts.color or UI.Color.Accent,
		BorderSizePixel = 0,
		Parent = d,
	})
	UI.new("UIGradient", { Transparency = fade, Parent = line })
	if opts.diamond ~= false then
		UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(opts.align == "left" and 0 or 0.5, 0.5),
			Size = UDim2.fromOffset(7, 7),
			Rotation = 45,
			BackgroundColor3 = opts.color or UI.Color.Accent,
			BorderSizePixel = 0,
			Parent = d,
		})
	end
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then d[k] = v end
	end
	if props and props.Parent then d.Parent = props.Parent end
	return d
end

-- A keycap: the key's name in a small bordered box.
function UI.keycap(key, props)
	local k = UI.new("TextLabel", {
		BackgroundColor3 = UI.Color.Panel2,
		BorderSizePixel = 0,
		FontFace = UI.Font.LabelBold,
		TextSize = 12,
		TextColor3 = UI.Color.Ink,
		Text = string.upper(key),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(20, 20),
	})
	UI.corner(k, 2)
	UI.stroke(k, UI.Color.LineHi)
	UI.padding(k, 0, 5)
	for kk, v in pairs(props or {}) do
		if kk ~= "Parent" then k[kk] = v end
	end
	if props and props.Parent then k.Parent = props.Parent end
	return k
end

---------------------------------------------------------------------------
-- Button
--   variant "primary": gilt text, gilt underline that grows on hover
--   variant "ghost":   parchment text on panel, border lights on hover
--   variant "menu":    large serif menu entry, slides right on hover
---------------------------------------------------------------------------
function UI.button(text, onClick, props, variant)
	variant = variant or "ghost"
	local menu = variant == "menu"
	local b = UI.new("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = UI.Color.Panel2,
		BackgroundTransparency = (menu and 1) or (variant == "primary" and 0.15 or 0.3),
		BorderSizePixel = 0,
		Text = "",
		Size = menu and UDim2.fromOffset(340, 48) or UDim2.fromOffset(180, 38),
	})
	local label = UI.new("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		FontFace = menu and UI.Font.Display or UI.Font.LabelBold,
		TextSize = menu and 30 or 15,
		TextColor3 = (variant == "primary" or menu) and UI.Color.Ink or UI.Color.Ink,
		Text = menu and text or string.upper(text),
		TextXAlignment = menu and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center,
		Parent = b,
	})
	local stroke
	if not menu then
		UI.corner(b)
		stroke = UI.stroke(b, variant == "primary" and UI.Color.Accent or UI.Color.Line)
	end
	local bar = UI.new("Frame", {
		Name = "Underline",
		AnchorPoint = menu and Vector2.new(0, 1) or Vector2.new(0.5, 1),
		Position = menu and UDim2.new(0, 0, 1, -4) or UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.new(0, 0, 0, menu and 1 or 2),
		BackgroundColor3 = UI.Color.Accent,
		BorderSizePixel = 0,
		Parent = b,
	})
	local pip
	if menu then
		pip = UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, -14, 0.5, 0),
			Size = UDim2.fromOffset(0, 0),
			Rotation = 45,
			BackgroundColor3 = UI.Color.Accent,
			BorderSizePixel = 0,
			Parent = b,
		})
	end
	local scale = UI.new("UIScale", { Parent = b })
	local hovered = false
	local function paint()
		local f = UI.Motion.Fast
		if menu then
			UI.tween(label, f, { TextColor3 = hovered and UI.Color.AccentHi or UI.Color.Ink, Position = UDim2.fromOffset(hovered and 10 or 0, 0) })
			UI.tween(bar, UI.Motion.Base, { Size = UDim2.new(hovered and 0.7 or 0, 0, 0, 1) })
			UI.tween(pip, f, { Size = hovered and UDim2.fromOffset(7, 7) or UDim2.fromOffset(0, 0) })
		else
			UI.tween(label, f, { TextColor3 = hovered and UI.Color.AccentHi or UI.Color.Ink })
			UI.tween(stroke, f, { Color = hovered and UI.Color.Accent or (variant == "primary" and UI.Color.Accent or UI.Color.Line) })
			UI.tween(b, f, { BackgroundTransparency = hovered and 0 or (variant == "primary" and 0.15 or 0.3) })
			UI.tween(bar, UI.Motion.Base, { Size = UDim2.new(hovered and 1 or 0, 0, 0, 2) })
		end
	end
	b.MouseEnter:Connect(function()
		hovered = true
		paint()
	end)
	b.MouseLeave:Connect(function()
		hovered = false
		paint()
	end)
	b.MouseButton1Down:Connect(function()
		UI.tween(scale, 0.06, { Scale = 0.97 })
	end)
	b.MouseButton1Up:Connect(function()
		UI.tween(scale, UI.Motion.Fast, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	UI.selectable(b)
	b.SelectionGained:Connect(function()
		hovered = true
		paint()
	end)
	b.SelectionLost:Connect(function()
		hovered = false
		paint()
	end)
	if onClick then b.Activated:Connect(onClick) end
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then b[k] = v end
	end
	if props and props.Parent then b.Parent = props.Parent end
	return b, label
end

-- A row with a label on the left and a set of choices on the right.
-- choices = { {text, value}, ... }; returns the row and a set(value) function.
function UI.choice(labelText, choices, current, onChange, props)
	local row = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34) })
	UI.text("Label", labelText, { Size = UDim2.new(0.45, 0, 1, 0), TextColor3 = UI.Color.Ink, Parent = row })
	local box = UI.new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.new(0.55, 0, 0, 30),
		BackgroundTransparency = 1,
		Parent = row,
	})
	UI.list(box, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right)
	local buttons = {}
	local function set(value)
		current = value
		for _, entry in ipairs(buttons) do
			local on = entry.value == value
			UI.tween(entry.button, UI.Motion.Fast, {
				BackgroundColor3 = on and UI.Color.Accent or UI.Color.Panel2,
				TextColor3 = on and UI.Color.Black or UI.Color.Muted,
			})
		end
	end
	for i, c in ipairs(choices) do
		local btn = UI.new("TextButton", {
			AutoButtonColor = false,
			LayoutOrder = i,
			BackgroundColor3 = UI.Color.Panel2,
			BorderSizePixel = 0,
			FontFace = UI.Font.LabelBold,
			TextSize = 13,
			TextColor3 = UI.Color.Muted,
			Text = string.upper(c[1]),
			Size = UDim2.new(1 / #choices, -4, 1, 0),
			Parent = box,
		})
		UI.corner(btn, 2)
		UI.stroke(btn, UI.Color.Line)
		UI.selectable(btn)
		btn.Activated:Connect(function()
			set(c[2])
			if onChange then onChange(c[2]) end
		end)
		table.insert(buttons, { button = btn, value = c[2] })
	end
	set(current)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then row[k] = v end
	end
	if props and props.Parent then row.Parent = props.Parent end
	return row, set
end

---------------------------------------------------------------------------
-- Resource bar with a damage "chip": when the value drops, a pale trail
-- holds for a beat then drains, so a hit reads at a glance.
---------------------------------------------------------------------------
function UI.bar(color, height, props)
	local back = UI.new("Frame", {
		BackgroundColor3 = UI.Color.Black,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, height or 12),
		ClipsDescendants = true,
	})
	UI.stroke(back, UI.Color.Line)
	local chip = UI.new("Frame", {
		Name = "Chip",
		BackgroundColor3 = UI.Color.HealthChip,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = back,
	})
	local fill = UI.new("Frame", {
		Name = "Fill",
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = back,
	})
	-- top highlight for a slight bevel
	UI.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(225, 225, 225)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 150)),
		}),
		Parent = fill,
	})
	local last = 1
	local chipToken = 0
	local obj = { frame = back, fill = fill }
	function obj.set(frac)
		frac = math.clamp(frac, 0, 1)
		if math.abs(frac - last) < 0.0005 then return end
		if frac < last then
			fill.Size = UDim2.fromScale(frac, 1)
			chipToken += 1
			local token = chipToken
			task.delay(0.35, function()
				if chipToken == token then
					UI.tween(chip, 0.45, { Size = UDim2.fromScale(frac, 1) }, Enum.EasingStyle.Quad)
				end
			end)
		else
			UI.tween(fill, 0.18, { Size = UDim2.fromScale(frac, 1) }, Enum.EasingStyle.Quad)
			chip.Size = UDim2.fromScale(math.max(frac, chip.Size.X.Scale), 1)
			if chip.Size.X.Scale > frac then chip.Size = UDim2.fromScale(frac, 1) end
		end
		last = frac
	end
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then back[k] = v end
	end
	if props and props.Parent then back.Parent = props.Parent end
	return obj
end

---------------------------------------------------------------------------
-- Tooltip: one shared card that follows the mouse.
-- lines = { title=, titleColor=, caption=, body=, stats={ {label, value} }, hint= }
---------------------------------------------------------------------------
local tipRoot, tip
local function buildTip()
	tipRoot = UI.screen("ElysiumTooltip", 100)
	tip = UI.panel({
		Name = "Tooltip",
		Size = UDim2.fromOffset(280, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		ZIndex = 50,
		Parent = tipRoot,
	}, { ornament = false })
	UI.padding(tip, 12, 14)
	UI.list(tip, 4)
end
local tipAnchor
function UI.showTooltip(lines, anchor)
	if not tip then buildTip() end
	for _, c in ipairs(tip:GetChildren()) do
		if c:IsA("GuiObject") and c.Name ~= "Tick" then c:Destroy() end
	end
	local order = 0
	local function add(inst)
		order += 1
		inst.LayoutOrder = order
		inst.Parent = tip
		return inst
	end
	add(UI.text("Subheading", lines.title or "", { TextColor3 = lines.titleColor or UI.Color.Ink, TextSize = 22 }))
	if lines.caption then add(UI.text("Caption", lines.caption, { TextColor3 = lines.captionColor or UI.Color.Muted })) end
	add(UI.divider({ Size = UDim2.new(1, 0, 0, 9) }, { align = "left" }))
	if lines.body then
		add(UI.text("Small", lines.body, {
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = UI.Color.Ink,
			LineHeight = 1.15,
		}))
	end
	for _, s in ipairs(lines.stats or {}) do
		local row = add(UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18) }))
		UI.text("Caption", s[1], { Size = UDim2.fromScale(0.5, 1), Parent = row })
		UI.text("Number", s[2], {
			Size = UDim2.fromScale(0.5, 1),
			Position = UDim2.fromScale(0.5, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = UI.Color.Ink,
			Parent = row,
		})
	end
	if lines.hint then
		add(UI.text("Caption", lines.hint, { TextColor3 = UI.Color.Accent2, Size = UDim2.new(1, 0, 0, 20) }))
	end
	tip.Visible = true
	tipAnchor = anchor
	UI.moveTooltip()
end
function UI.moveTooltip()
	if not (tip and tip.Visible) then return end
	local m = UserInputService:GetMouseLocation()
	if tipAnchor and tipAnchor.Parent then
		-- gamepad / touch: beside the slot instead of under a mouse
		m = tipAnchor.AbsolutePosition + Vector2.new(tipAnchor.AbsoluteSize.X - 10, -10)
	end
	local s = tipRoot.Parent:FindFirstChildOfClass("UIScale") or tipRoot:FindFirstChildOfClass("UIScale")
	local k = s and s.Scale or 1
	local view = workspace.CurrentCamera.ViewportSize
	local x, y = m.X / k + 18, m.Y / k + 18
	local w, h = tip.AbsoluteSize.X / k, tip.AbsoluteSize.Y / k
	if x + w > view.X / k - 8 then x = m.X / k - w - 18 end
	if y + h > view.Y / k - 8 then y = view.Y / k - h - 8 end
	tip.Position = UDim2.fromOffset(x, y)
end
function UI.hideTooltip()
	if tip then tip.Visible = false end
	tipAnchor = nil
end
UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement and not tipAnchor then UI.moveTooltip() end
end)

---------------------------------------------------------------------------
-- Item icons: a 3D render of weapon models (ViewportFrame), simple drawn
-- shapes for everything else. No uploaded images needed.
---------------------------------------------------------------------------
local function drawShape(parent, def)
	local c = def.iconColor or UI.Color.Ink
	local function part(pos, size, color, rot, round)
		local f = UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(pos.X, pos.Y),
			Size = UDim2.fromScale(size.X, size.Y),
			Rotation = rot or 0,
			BackgroundColor3 = color or c,
			BorderSizePixel = 0,
			Parent = parent,
		})
		if round then UI.corner(f, round) end
		return f
	end
	local shape = def.icon
	if shape == "coin" then
		local outer = part(Vector2.new(0.5, 0.5), Vector2.new(0.56, 0.56), c, 0, 99)
		UI.new("UIAspectRatioConstraint", { Parent = outer })
		UI.stroke(outer, UI.Color.AccentHi, 1)
		local inner = part(Vector2.new(0.5, 0.5), Vector2.new(0.3, 0.3), UI.Color.Panel2, 45)
		UI.new("UIAspectRatioConstraint", { Parent = inner })
		inner.BackgroundTransparency = 0.35
	elseif shape == "flask" then
		part(Vector2.new(0.5, 0.6), Vector2.new(0.42, 0.42), c, 0, 6)
		part(Vector2.new(0.5, 0.32), Vector2.new(0.14, 0.2), c)
		part(Vector2.new(0.5, 0.21), Vector2.new(0.22, 0.06), UI.Color.Muted)
		part(Vector2.new(0.5, 0.68), Vector2.new(0.32, 0.14), UI.Color.Accent, 0, 3)
	elseif shape == "roll" then
		part(Vector2.new(0.5, 0.5), Vector2.new(0.58, 0.32), c, -30, 8)
		part(Vector2.new(0.42, 0.55), Vector2.new(0.05, 0.3), UI.Color.Danger, -30)
		part(Vector2.new(0.58, 0.45), Vector2.new(0.05, 0.3), UI.Color.Danger, -30)
	elseif shape == "bag" then
		part(Vector2.new(0.5, 0.58), Vector2.new(0.56, 0.46), c, 0, 8)
		part(Vector2.new(0.5, 0.36), Vector2.new(0.4, 0.1), c, 0, 3)
		local strap = part(Vector2.new(0.5, 0.24), Vector2.new(0.3, 0.16), c, 0, 99)
		strap.BackgroundTransparency = 1
		UI.stroke(strap, c, 2)
		part(Vector2.new(0.5, 0.55), Vector2.new(0.1, 0.1), UI.Color.Accent, 45)
	elseif shape == "loaf" then
		part(Vector2.new(0.5, 0.55), Vector2.new(0.6, 0.34), c, 0, 10)
		for i = 0, 2 do
			part(Vector2.new(0.36 + i * 0.14, 0.5), Vector2.new(0.04, 0.16), UI.Color.Panel2, 25)
		end
	else
		local t = UI.text("Heading", def.name and string.sub(def.name, 1, 1) or "?", {
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = c,
			TextSize = 28,
			Parent = parent,
		})
		return t
	end
end

function UI.itemIcon(def, parent)
	local holder = UI.new("Frame", {
		Name = "Icon",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	})
	local weapons = game:GetService("ReplicatedStorage"):FindFirstChild("Weapons")
	local model = def.model and weapons and weapons:FindFirstChild(def.model)
	if model then
		local vp = UI.new("ViewportFrame", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Ambient = Color3.fromRGB(150, 140, 125),
			LightColor = Color3.fromRGB(255, 240, 215),
			LightDirection = Vector3.new(-1, -1, -1),
			Parent = holder,
		})
		local clone = model:Clone()
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				if d.Name == "Grip" then d.Transparency = 1 end
			end
		end
		-- lay the weapon diagonally, blade up and to the right
		clone:PivotTo(CFrame.Angles(0, 0, math.rad(-45)) * CFrame.Angles(0, math.rad(def.iconYaw or 70), 0))
		clone.Parent = vp
		local cf, size = clone:GetBoundingBox()
		local cam = Instance.new("Camera")
		cam.FieldOfView = 20
		local extent = math.max(size.X, size.Y) * 0.5
		local dist = extent / math.tan(math.rad(10)) * 0.92 -- fill the slot; the tips may touch the edge
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0, dist), cf.Position)
		cam.Parent = vp
		vp.CurrentCamera = cam
	else
		local inner = UI.new("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Parent = holder,
		})
		UI.new("UIAspectRatioConstraint", { Parent = inner })
		if def.model then
			-- weapon without a model in ReplicatedStorage.Weapons: a drawn blade
			local blade = UI.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.08, 0.7),
				Rotation = 45,
				BackgroundColor3 = UI.Color.Ink,
				BorderSizePixel = 0,
				Parent = inner,
			})
			UI.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.78),
				Size = UDim2.fromScale(4, 0.05),
				BackgroundColor3 = UI.Color.Accent,
				BorderSizePixel = 0,
				Parent = blade,
			})
		else
			drawShape(inner, def)
		end
	end
	return holder
end

return UI
]==])
put("ReplicatedStorage", "ItemData", "ModuleScript", [==[-- Elysium: Ringbearers — item definitions (shared by server and client)
-- Put this ModuleScript in ReplicatedStorage, named "ItemData".
--
-- kind:   "weapon" (equips through the combat system; Weapon = key in WeaponData)
--         "consumable" (Use = what the server does), "currency", "material"
-- rarity: common | uncommon | rare | legendary | unique (colours in ElysiumUI.Rarity)
-- stack:  most of one item a slot holds (1 = does not stack)
-- model:  weapon model name in ReplicatedStorage.Weapons, drawn as the icon
-- icon:   drawn shape for items without a model: coin | flask | roll | loaf | bag
-- weight: carry weight of one; the carry limit is Carry.Base + Strength * Carry.PerStrength
--         + Vigor * Carry.PerVigor
-- capacity: bags add this to the carry limit while carried (only the best bag counts)
-- Text comes from the Elysium world database where the item exists there.

local Items = {
	Dagger = {
		name = "Dagger", kind = "weapon", rarity = "common", stack = 1,
		weapon = "Dagger", weight = 2, model = "Dagger", iconYaw = 0,
		caption = "Knife · one hand",
		desc = "A short double-edged blade. Fought close and low, with the off hand checking and a kick to make room.",
	},
	Sword = {
		name = "Arming Sword", kind = "weapon", rarity = "common", stack = 1,
		weapon = "Sword", weight = 5, model = "Sword", iconYaw = 0,
		caption = "Sword · one hand",
		desc = "A plain cross-hilted sword of the Orchard smiths. Cuts from the roof, from below and across, and a pommel strike when the binds close.",
	},
	Spear = {
		name = "Infantry Spear", kind = "weapon", rarity = "common", stack = 1,
		weapon = "Spear", weight = 7, model = "Spear", iconYaw = 0,
		caption = "Spear · two hands",
		desc = "Ash shaft, leaf head, iron butt-spike. Keeps a duel at the length you choose.",
	},
	Greataxe = {
		name = "Dane Axe", kind = "weapon", rarity = "common", stack = 1,
		weapon = "Greataxe", weight = 12, model = "Greataxe", iconYaw = 0,
		caption = "Axe · two hands",
		desc = "A broad bit on a long haft. Slow to start, impossible to ignore once it moves.",
	},

	Bandage = {
		name = "Linen Bandage", kind = "consumable", rarity = "common", stack = 10,
		icon = "roll", weight = 0.2, iconColor = Color3.fromHex("#e8ddc8"),
		caption = "Consumable",
		desc = "Clean linen from the tavern in Hearthholm. Binds wounds over a few seconds. Breaks if you are struck.",
		use = { heal = 30, over = 3, needIdle = true, cooldown = 4 },
	},
	Ration = {
		name = "Travel Ration", kind = "consumable", rarity = "common", stack = 10,
		icon = "loaf", weight = 0.5, iconColor = Color3.fromHex("#b98a52"),
		caption = "Consumable",
		desc = "Hard bread and dried apple from the Orchard. Eaten quickly, mends a little.",
		use = { heal = 12, over = 0, needIdle = true, cooldown = 6 },
	},
	PathCoin = {
		name = "Path Coin", kind = "currency", rarity = "uncommon", stack = 99,
		icon = "coin", weight = 0.02, iconColor = Color3.fromHex("#c9a14a"),
		caption = "Coin",
		desc = "Travelers press coins into the Gilded Path for luck. Pressed in at a shrine, one will mark where you wake. (Shrines are not built yet.)",
	},
	WhaleOil = {
		name = "Dwarf Whale Oil", kind = "material", rarity = "rare", stack = 20,
		icon = "flask", weight = 2, iconColor = Color3.fromHex("#6f8fa6"),
		caption = "Material",
		desc = "Rendered oil, a rare trade good. Burns clean and bright; the dwarves will not say how they come by it.",
	},

	Satchel = {
		name = "Traveler's Satchel", kind = "bag", rarity = "uncommon", stack = 1,
		icon = "bag", iconColor = Color3.fromHex("#8a6a44"), weight = 1, capacity = 15,
		caption = "Bag",
		desc = "Waxed leather with a brass buckle. Lets you carry more while it is in your pack.",
	},
	BagOfHolding = {
		name = "Bag of Holding", kind = "bag", rarity = "legendary", stack = 1,
		icon = "bag", iconColor = Color3.fromHex("#6f5a8a"), weight = 1, capacity = 45,
		caption = "Bag",
		desc = "Fey work from the Marketplace beneath Auramvale. Bigger inside than out, and it does not like being asked how.",
	},
}

-- What a new Ringbearer starts with. bar = hotbar slots (keys 1-9), bag = backpack.
local Starter = {
	bar = { { "Dagger", 1 }, { "Sword", 1 }, { "Spear", 1 }, { "Greataxe", 1 }, { "Bandage", 5 } },
	bag = { { "Ration", 3 }, { "PathCoin", 3 }, { "WhaleOil", 1 } },
	active = 2, -- hotbar slot held at spawn (the sword, matching the combat default)
}

return {
	Items = Items,
	Starter = Starter,
	BagSize = 24,
	BarSize = 9,
	-- display order when sorting the backpack
	KindOrder = { weapon = 1, consumable = 2, bag = 3, material = 4, currency = 5 },
	-- carry limit; over it you slow down, well over it you crawl
	Carry = { Base = 40, PerStrength = 3, PerVigor = 1, Slow = 4, HeavyAt = 1.5, HeavySlow = 8 },
	-- dying (without shattering the ring) drops some of the pack in a pouch;
	-- the hotbar is kept
	DeathLoss = { Chance = 0.35, PouchSeconds = 120 },
}
]==])
put("ReplicatedStorage", "RaceData", "ModuleScript", [==[-- Elysium: Ringbearers — playable peoples (shared)
-- Put this ModuleScript in ReplicatedStorage, named "RaceData".
-- The MVP four from the design doc. Each has one passive and one drawback;
-- the effects are not wired into combat yet, only shown and saved
-- (the character's Race attribute carries the choice for other systems).

return {
	Order = { "Human", "Dwarf", "Vampire", "Werewolf" },

	Human = {
		name = "Human",
		blurb = "The most numerous of the Orchard's peoples, and the quickest to adapt to a second life.",
		passive = "+5 bonus attribute points",
		drawback = "None",
		tint = Color3.fromHex("#c9a14a"),
	},
	Dwarf = {
		name = "Dwarf",
		blurb = "Stone-patient and hard to move. Their mines run under half the continent.",
		passive = "Poise regenerates 20% faster",
		drawback = "Dodge distance -10%",
		tint = Color3.fromHex("#b98a52"),
	},
	Vampire = {
		name = "Vampire",
		blurb = "One of the ten Houses of Vessina Sangrata, or a stray from none of them.",
		passive = "Heal a little from bleed you inflict",
		drawback = "Burn in sunlight off the Gilded Path",
		tint = Color3.fromHex("#a8322d"),
	},
	Werewolf = {
		name = "Werewolf",
		blurb = "Of the northern tribes. The moon remembers what the ring forgot.",
		passive = "Beast form under the full moon (every 4th night)",
		drawback = "Silver weapons deal bonus damage to you",
		tint = Color3.fromHex("#7c9c84"),
	},
}
]==])
put("ServerScriptService", "GameServer", "Script", [==[-- Elysium: Ringbearers — characters, saving, game flow and inventory (server)
-- Put this Script in ServerScriptService, named "GameServer".
--
-- Characters: each player has up to MAX_SLOTS Ringbearers (name, people, ring
-- cracks, inventory, proficiencies, attributes). The title menu lists them,
-- creates new ones and picks one to play. Saved with DataStores; while the
-- place is unpublished (or Studio API access is off) it runs without saving
-- and tells the menu so.
--
-- Game flow: characters do not load on join; "Play" on a slot spawns it.
-- On death the character reloads after Players.RespawnTime, minus some of
-- the pack (dropped in a pouch others can loot). When the ring shatters the
-- Ringbearer is lost: the slot is marked Shattered and the player goes back
-- to the title menu. (A way to restore a shattered character, by beating a
-- hard boss and surviving its timer, is planned and not built.)
--
-- Inventory: a pack (ItemData.BagSize slots) and a hotbar (ItemData.BarSize,
-- keys 1-9). The server owns the data; clients send requests and get a full
-- "Sync" back. Weapons equip through the combat server's CombatEquip hook.
-- Pressing the held weapon's key again holsters it, only for characters
-- proficient in the fist style, who then fight barehanded (WeaponData.Fists).
-- Carry weight over the limit (from Strength, and a little from Vigor) slows
-- you (CarrySlow attribute).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DataStoreService = game:GetService("DataStoreService")
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")

local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local RACES = require(ReplicatedStorage:WaitForChild("RaceData"))
local DEF = ITEMS.Items
local function isRace(id)
	return type(id) == "string" and table.find(RACES.Order, id) ~= nil
end

local MAX_SLOTS = 3
local STORE_NAME = "ElysiumProfiles_v1"
local AUTOSAVE = 60
-- In Studio, new characters start proficient in the fist style so holstering
-- can be tested. Live servers start everyone without it.
local DEV_PROFICIENCIES = RunService:IsStudio() and { Fist = true } or {}

local function remote(class, name)
	local r = ReplicatedStorage:FindFirstChild(name)
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = ReplicatedStorage
	end
	return r
end
local gameRemote = remote("RemoteEvent", "GameRemote")
local invRemote = remote("RemoteEvent", "InventoryRemote")
local profileRemote = remote("RemoteFunction", "ProfileRemote")

Players.CharacterAutoLoads = false

---------------------------------------------------------------------------
-- Map hooks: where the menu camera looks, and the named places for the
-- "entering" title cards. Read from the world map if it is in the place.
---------------------------------------------------------------------------
local function findFocus()
	local spawnMarker = workspace:FindFirstChild("HearthholmSpawn", true)
	if spawnMarker and spawnMarker:IsA("BasePart") then return spawnMarker end
	return workspace:FindFirstChildWhichIsA("SpawnLocation", true)
end
local focusPart = findFocus()
ReplicatedStorage:SetAttribute("MenuFocus", focusPart and focusPart.Position or Vector3.new(0, 5, 0))

local index = ReplicatedStorage:FindFirstChild("LocationIndex") or Instance.new("Folder")
index.Name = "LocationIndex"
index:ClearAllChildren()
local map = workspace:FindFirstChild("ElysiumMap")
local locations = map and map:FindFirstChild("Locations")
if locations then
	for _, marker in ipairs(locations:GetChildren()) do
		local pos = marker:IsA("BasePart") and marker.Position or (marker:IsA("Model") and marker:GetPivot().Position)
		if pos then
			local v = Instance.new("Vector3Value")
			v.Name = marker.Name
			v.Value = pos
			v:SetAttribute("Radius", marker:GetAttribute("Radius") or 200)
			v:SetAttribute("Kind", marker:GetAttribute("Kind") or "")
			v.Parent = index
		end
	end
end
index.Parent = ReplicatedStorage

---------------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------------
local store
do
	local ok, result = pcall(function() return DataStoreService:GetDataStore(STORE_NAME) end)
	if ok then store = result else warn("GameServer: DataStores unavailable, not saving (" .. tostring(result) .. ")") end
end

local profiles = {} -- [player] = { data = profile, saving = bool, slot = index or nil }

local function newInventory()
	local inv = { bag = {}, bar = {}, active = ITEMS.Starter.active or 0 }
	for i = 1, ITEMS.BagSize do inv.bag[i] = false end
	for i = 1, ITEMS.BarSize do inv.bar[i] = false end
	for i, e in ipairs(ITEMS.Starter.bar) do inv.bar[i] = { id = e[1], count = e[2] } end
	for i, e in ipairs(ITEMS.Starter.bag) do inv.bag[i] = { id = e[1], count = e[2] } end
	return inv
end

-- DataStores keep JSON: arrays with holes do not survive, so empty slots
-- are stored as 0 and turned back into false on load.
local function packList(list)
	local out = {}
	for i, s in ipairs(list) do out[i] = s and { id = s.id, count = s.count } or 0 end
	return out
end
local function unpackList(list, size)
	local out = {}
	for i = 1, size do
		local s = list and list[i]
		out[i] = (type(s) == "table" and DEF[s.id]) and { id = s.id, count = s.count } or false
	end
	return out
end

local function serialize(profile)
	local out = { version = 1, slots = {} }
	for i = 1, MAX_SLOTS do
		local c = profile.slots[i]
		if c then
			out.slots[i] = {
				name = c.name, race = c.race, created = c.created, cracks = c.cracks, shattered = c.shattered,
				deaths = c.deaths, proficiencies = c.proficiencies, attributes = c.attributes,
				inv = { bag = packList(c.inv.bag), bar = packList(c.inv.bar), active = c.inv.active },
			}
		else
			out.slots[i] = 0
		end
	end
	return out
end

local function deserialize(raw)
	local profile = { slots = {} }
	for i = 1, MAX_SLOTS do
		local c = raw and raw.slots and raw.slots[i]
		if type(c) == "table" then
			profile.slots[i] = {
				name = c.name or "Ringbearer", race = isRace(c.race) and c.race or "Human",
				created = c.created or os.time(), cracks = c.cracks or 0, shattered = c.shattered or false,
				deaths = c.deaths or 0, proficiencies = c.proficiencies or {}, attributes = c.attributes or { Strength = 0, Vigor = 0 },
				inv = {
					bag = unpackList(c.inv and c.inv.bag, ITEMS.BagSize),
					bar = unpackList(c.inv and c.inv.bar, ITEMS.BarSize),
					active = (c.inv and c.inv.active) or 0,
				},
			}
		else
			profile.slots[i] = false
		end
	end
	return profile
end

local function key(player) return "u_" .. player.UserId end

local function loadProfile(player)
	local entry = { data = deserialize(nil), saving = false }
	if store then
		local ok, raw = pcall(function() return store:GetAsync(key(player)) end)
		if ok then
			entry.data = deserialize(raw)
			entry.saving = true
		else
			warn("GameServer: could not load " .. player.Name .. ": " .. tostring(raw))
		end
	end
	return entry
end

local function saveProfile(player)
	local entry = profiles[player]
	if not (entry and entry.saving and store) then return end
	local data = serialize(entry.data)
	local ok, err = pcall(function()
		store:UpdateAsync(key(player), function() return data end)
	end)
	if not ok then warn("GameServer: could not save " .. player.Name .. ": " .. tostring(err)) end
end

local function current(player)
	local entry = profiles[player]
	return entry and entry.slot and entry.data.slots[entry.slot] or nil
end

local function inventory(player)
	local c = current(player)
	return c and c.inv or nil
end

---------------------------------------------------------------------------
-- Carry weight
---------------------------------------------------------------------------
local function carry(c)
	local load, bagBonus = 0, 0
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for _, s in ipairs(list) do
			local def = s and DEF[s.id]
			if def then
				load += (def.weight or 0) * s.count
				if def.capacity then bagBonus = math.max(bagBonus, def.capacity) end
			end
		end
	end
	local a = c.attributes or {}
	local capacity = ITEMS.Carry.Base + (a.Strength or 0) * ITEMS.Carry.PerStrength
		+ (a.Vigor or 0) * ITEMS.Carry.PerVigor + bagBonus
	return load, capacity
end

local function applyCarry(player)
	local c = current(player)
	local char = player.Character
	if not (c and char) then return end
	local load, capacity = carry(c)
	local slow = 0
	if load > capacity * ITEMS.Carry.HeavyAt then
		slow = ITEMS.Carry.HeavySlow
	elseif load > capacity then
		slow = ITEMS.Carry.Slow
	end
	if char:GetAttribute("CarrySlow") ~= slow then char:SetAttribute("CarrySlow", slow) end
end

---------------------------------------------------------------------------
-- Inventory sync
---------------------------------------------------------------------------
local function sync(player)
	local c = current(player)
	if not c then return end
	local load, capacity = carry(c)
	invRemote:FireClient(player, "Sync", {
		bag = c.inv.bag, bar = c.inv.bar, active = c.inv.active,
		load = load, capacity = capacity,
		fist = c.proficiencies.Fist == true,
	})
	applyCarry(player)
end

local function notify(player, text)
	invRemote:FireClient(player, "Notice", text)
end

local function container(inv, name)
	if name == "bag" then return inv.bag end
	if name == "bar" then return inv.bar end
	return nil
end

-- Adds items to the pack, filling stacks first. Returns how many did not fit.
local function addItem(player, id, count)
	local inv = inventory(player)
	local def = DEF[id]
	if not (inv and def) then return count end
	for _, list in ipairs({ inv.bar, inv.bag }) do
		for _, s in ipairs(list) do
			if count == 0 then break end
			if s and s.id == id and s.count < def.stack then
				local n = math.min(count, def.stack - s.count)
				s.count += n
				count -= n
			end
		end
	end
	for i, s in ipairs(inv.bag) do
		if count == 0 then break end
		if not s then
			local n = math.min(count, def.stack)
			inv.bag[i] = { id = id, count = n }
			count -= n
		end
	end
	sync(player)
	return count
end

---------------------------------------------------------------------------
-- Equipping through the combat server
---------------------------------------------------------------------------
local function combatEquip(char, weapon)
	local hook = ServerStorage:FindFirstChild("CombatEquip")
	if not hook then return false end
	local ok, result = pcall(function() return hook:Invoke(char, weapon) end)
	return ok and result
end

-- What the character should hold: the active hotbar weapon, or bare hands
-- when holstered (active = 0) and proficient.
local function wantedWeapon(c)
	local s = c.inv.bar[c.inv.active]
	local def = s and DEF[s.id]
	if def and def.kind == "weapon" then return def.weapon end
	if c.inv.active == 0 and c.proficiencies.Fist then return "Fists" end
	return nil
end

local function equipActive(player)
	local c = current(player)
	local char = player.Character
	if not (c and char) then return end
	local w = wantedWeapon(c)
	if w then combatEquip(char, w) end
end

---------------------------------------------------------------------------
-- Using items
---------------------------------------------------------------------------
local cooldowns = {} -- [player] = { [itemId] = readyAt }
local healing = {} -- [player] = token

local function useItem(player, list, i)
	local s = list[i]
	local def = s and DEF[s.id]
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (def and hum and hum.Health > 0) then return end
	local use = def.use
	if not use then
		if s.id == "PathCoin" then
			notify(player, "Press it into a Path shrine to mark where you wake.")
		elseif def.kind == "bag" then
			notify(player, ("Carried in your pack, it adds %d to your carry limit."):format(def.capacity))
		end
		return
	end
	local state = char:GetAttribute("CombatState")
	if use.needIdle and state and state ~= "idle" then
		notify(player, "You can't do that now.")
		return
	end
	cooldowns[player] = cooldowns[player] or {}
	local t = os.clock()
	if (cooldowns[player][s.id] or 0) > t then
		notify(player, ("%s is not ready."):format(def.name))
		return
	end
	if hum.Health >= hum.MaxHealth then
		notify(player, "You are not hurt.")
		return
	end
	cooldowns[player][s.id] = t + (use.cooldown or 1)
	s.count -= 1
	if s.count <= 0 then list[i] = false end
	sync(player)

	if (use.over or 0) <= 0 then
		hum.Health = math.min(hum.MaxHealth, hum.Health + use.heal)
		invRemote:FireClient(player, "Used", s.id, 0)
		return
	end
	-- heal over time; a hit breaks it
	local token = (healing[player] or 0) + 1
	healing[player] = token
	invRemote:FireClient(player, "Used", s.id, use.over)
	task.spawn(function()
		local steps = math.max(1, math.floor(use.over / 0.25))
		local per = use.heal / steps
		local last = hum.Health
		for _ = 1, steps do
			task.wait(use.over / steps)
			if healing[player] ~= token or not hum.Parent or hum.Health <= 0 then return end
			if hum.Health < last - 0.01 then
				notify(player, "The bandage slips.")
				invRemote:FireClient(player, "UseBroken", s.id)
				return
			end
			hum.Health = math.min(hum.MaxHealth, hum.Health + per)
			last = hum.Health
		end
	end)
end

---------------------------------------------------------------------------
-- Death: drop some of the pack in a pouch anyone can loot
---------------------------------------------------------------------------
local function dropPouch(position, items, ownerName)
	if #items == 0 then return end
	local pouch = Instance.new("Part")
	pouch.Name = "LootPouch"
	pouch.Size = Vector3.new(1.4, 1, 1.4)
	pouch.Shape = Enum.PartType.Ball
	pouch.Color = Color3.fromHex("#8a6a44")
	pouch.Material = Enum.Material.Fabric
	pouch.Anchored = false
	pouch.CanCollide = true
	pouch.CFrame = CFrame.new(position + Vector3.new(0, 1.5, 0))
	pouch.Parent = workspace
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Take"
	prompt.ObjectText = ownerName .. "'s pouch"
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = pouch
	prompt.Triggered:Connect(function(player)
		if not current(player) then return end
		local left = {}
		for _, it in ipairs(items) do
			local rest = addItem(player, it.id, it.count)
			if rest > 0 then table.insert(left, { id = it.id, count = rest }) end
		end
		items = left
		if #items == 0 then
			pouch:Destroy()
		else
			notify(player, "Your pack is full.")
		end
	end)
	task.delay(ITEMS.DeathLoss.PouchSeconds, function()
		if pouch.Parent then pouch:Destroy() end
	end)
end

local function loseItems(player, position)
	local c = current(player)
	if not c then return end
	local lost, names = {}, {}
	for i, s in ipairs(c.inv.bag) do
		if s and math.random() < ITEMS.DeathLoss.Chance then
			table.insert(lost, { id = s.id, count = s.count })
			table.insert(names, ("%s%s"):format(DEF[s.id].name, s.count > 1 and (" x" .. s.count) or ""))
			c.inv.bag[i] = false
		end
	end
	if #lost > 0 then
		dropPouch(position, lost, c.name)
		invRemote:FireClient(player, "Lost", names)
	end
end

---------------------------------------------------------------------------
-- Inventory requests from the client
---------------------------------------------------------------------------
local function validIndex(list, i)
	return typeof(i) == "number" and i == math.floor(i) and i >= 1 and i <= #list
end

local function sortBag(inv)
	local merged, byId = {}, {}
	for _, s in ipairs(inv.bag) do
		if s then
			local def = DEF[s.id]
			local into = byId[s.id]
			if into and def and into.count < def.stack then
				local n = math.min(s.count, def.stack - into.count)
				into.count += n
				s.count -= n
			end
			if s.count > 0 then
				table.insert(merged, s)
				byId[s.id] = s
			end
		end
	end
	table.sort(merged, function(a, b)
		local da, db = DEF[a.id], DEF[b.id]
		local ka, kb = ITEMS.KindOrder[da.kind] or 9, ITEMS.KindOrder[db.kind] or 9
		if ka ~= kb then return ka < kb end
		return da.name < db.name
	end)
	for i = 1, ITEMS.BagSize do inv.bag[i] = merged[i] or false end
end

local function holster(player, c)
	if not c.proficiencies.Fist then
		notify(player, "You have not learned to fight barehanded.")
		return
	end
	if player.Character and combatEquip(player.Character, "Fists") then
		c.inv.active = 0
		sync(player)
	end
end

invRemote.OnServerEvent:Connect(function(player, action, a, b, cc, d)
	local c = current(player)
	if not c then return end
	local inv = c.inv
	if action == "Move" then
		-- a, b = from container, index; cc, d = to container, index
		local from, to = container(inv, a), container(inv, cc)
		if not (from and to and validIndex(from, b) and validIndex(to, d)) then return end
		if from == to and b == d then return end
		local s, t = from[b], to[d]
		if not s then return end
		local def = DEF[s.id]
		local stacking = t and t.id == s.id and def and def.stack > 1
		-- does the held weapon leave the hotbar (packed away, or swapped out
		-- for something that is not a weapon)?
		local heldLeaves = not stacking and inv.active ~= 0 and (
			(from == inv.bar and b == inv.active and to ~= inv.bar)
			or (to == inv.bar and d == inv.active and from ~= inv.bar and not (def and def.kind == "weapon"))
		)
		if heldLeaves and not c.proficiencies.Fist then
			notify(player, "Hold another weapon first. You have not learned to fight barehanded.")
			sync(player)
			return
		end
		if stacking then
			local n = math.min(s.count, def.stack - t.count)
			t.count += n
			s.count -= n
			if s.count <= 0 then from[b] = false end
		else
			from[b], to[d] = t, s
		end
		-- the held weapon follows its slot
		if from == inv.bar and b == inv.active then
			if to == inv.bar then inv.active = d end
		elseif to == inv.bar and d == inv.active and from == inv.bar then
			inv.active = b
		end
		if heldLeaves then inv.active = 0 end -- empty hands (fist style)
		sync(player)
		equipActive(player)
	elseif action == "Activate" then
		-- a = hotbar index (keys 1-9 or a click/tap on the hotbar)
		if not validIndex(inv.bar, a) then return end
		local s = inv.bar[a]
		local def = s and DEF[s.id]
		if not def then return end
		if def.kind == "weapon" then
			if a == inv.active then
				-- the held weapon's key again: holster (fist style only)
				holster(player, c)
			elseif player.Character and combatEquip(player.Character, def.weapon) then
				inv.active = a
				sync(player)
			end
		else
			useItem(player, inv.bar, a)
		end
	elseif action == "Holster" then
		if inv.active ~= 0 then
			holster(player, c)
		else
			equipActive(player)
		end
	elseif action == "Cycle" then
		-- gamepad: hold the next (a = 1) or previous (a = -1) weapon on the hotbar
		if a ~= 1 and a ~= -1 then return end
		local n = #inv.bar
		local i = inv.active
		for _ = 1, n do
			i = ((i - 1 + a) % n) + 1
			local s = inv.bar[i]
			local def = s and DEF[s.id]
			if def and def.kind == "weapon" then
				if i ~= inv.active and player.Character and combatEquip(player.Character, def.weapon) then
					inv.active = i
					sync(player)
				end
				return
			end
		end
	elseif action == "Use" then
		-- a, b = container, index (right-click, X on a gamepad, or the Use button)
		local list = container(inv, a)
		if not (list and validIndex(list, b)) then return end
		local s = list[b]
		local def = s and DEF[s.id]
		if not def then return end
		if def.kind == "weapon" then
			if list == inv.bag then
				-- move it to the first free hotbar slot (or swap into the held one), then hold it
				local target
				for i, slot in ipairs(inv.bar) do
					if not slot then target = i break end
				end
				target = target or (inv.active > 0 and inv.active or 1)
				list[b], inv.bar[target] = inv.bar[target], s
				inv.active = target
				sync(player)
				equipActive(player)
			elseif player.Character and combatEquip(player.Character, def.weapon) then
				inv.active = b
				sync(player)
			end
		else
			useItem(player, list, b)
		end
	elseif action == "Sort" then
		sortBag(inv)
		sync(player)
	elseif action == "Request" then
		sync(player)
	end
end)

---------------------------------------------------------------------------
-- Characters (slots) from the title menu
---------------------------------------------------------------------------
local function summary(c)
	if not c then return false end
	return { name = c.name, race = c.race, cracks = c.cracks, shattered = c.shattered, created = c.created, deaths = c.deaths }
end

local function slotsPayload(player)
	local entry = profiles[player]
	local list = {}
	for i = 1, MAX_SLOTS do list[i] = summary(entry.data.slots[i]) end
	return { saving = entry.saving, slots = list, max = MAX_SLOTS, playing = entry.slot }
end

local function cleanName(player, name)
	if typeof(name) ~= "string" then return nil, "Give your Ringbearer a name." end
	name = name:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
	if #name < 3 or #name > 20 then return nil, "Names are 3 to 20 letters long." end
	if not name:match("^[%a][%a '%-]*$") then return nil, "Use letters, spaces, hyphens and apostrophes only." end
	local ok, filtered = pcall(function()
		return TextService:FilterStringAsync(name, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if not ok then return nil, "Could not check that name. Try again." end
	if filtered ~= name then return nil, "That name is not allowed." end
	return name
end

local function spawnCharacter(player)
	if player.Parent and current(player) then player:LoadCharacter() end
end

local function play(player, slot)
	local entry = profiles[player]
	local c = entry.data.slots[slot]
	if not c then return false, "That slot is empty." end
	if c.shattered then return false, "This ring has shattered." end
	entry.slot = slot
	player:SetAttribute("CharacterName", c.name)
	player:SetAttribute("Race", c.race)
	player:SetAttribute("RingCracks", c.cracks)
	player:SetAttribute("Proficiencies", (c.proficiencies.Fist and "Fist") or "")
	pcall(function() player.ReplicationFocus = nil end)
	sync(player) -- the hotbar fills right away, before the weapon swap below finishes
	spawnCharacter(player)
	return true
end

local function toMenu(player)
	local entry = profiles[player]
	if not entry then return end
	saveProfile(player)
	entry.slot = nil
	player:SetAttribute("CharacterName", nil)
	if player.Character then player.Character:Destroy() end
	player.Character = nil
	if focusPart then pcall(function() player.ReplicationFocus = focusPart end) end
	gameRemote:FireClient(player, "ToMenu")
end

profileRemote.OnServerInvoke = function(player, action, a, b, cc)
	local entry = profiles[player]
	if not entry then return false, "Still loading. Try again in a moment." end
	if action == "Slots" then
		return slotsPayload(player)
	elseif action == "Create" then
		local slot, name, race = a, b, cc
		if typeof(slot) ~= "number" or slot < 1 or slot > MAX_SLOTS or slot ~= math.floor(slot) then return false, "No such slot." end
		if entry.data.slots[slot] then return false, "That slot is taken." end
		if not isRace(race) then return false, "Choose a people." end
		local clean, err = cleanName(player, name)
		if not clean then return false, err end
		local profs = {}
		for k, v in pairs(DEV_PROFICIENCIES) do profs[k] = v end
		entry.data.slots[slot] = {
			name = clean, race = race, created = os.time(), cracks = 0, shattered = false, deaths = 0,
			proficiencies = profs, attributes = { Strength = 0, Vigor = 0 }, inv = newInventory(),
		}
		saveProfile(player)
		return true, slotsPayload(player)
	elseif action == "Delete" then
		local slot = a
		if typeof(slot) ~= "number" or not entry.data.slots[slot] then return false, "No such character." end
		if entry.slot == slot then return false, "You are playing that character." end
		entry.data.slots[slot] = false
		saveProfile(player)
		return true, slotsPayload(player)
	elseif action == "Play" then
		if entry.slot and player.Character then return false, "Already playing." end
		if typeof(a) ~= "number" then return false, "No such slot." end
		return play(player, a)
	elseif action == "ToMenu" then
		local char = player.Character
		local state = char and char:GetAttribute("CombatState")
		if state and state ~= "idle" then return false, "Not while fighting." end
		toMenu(player)
		return true, slotsPayload(player)
	end
	return false, "Unknown request."
end

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------
local function onCharacter(player, char)
	local hum = char:WaitForChild("Humanoid")
	local c = current(player)
	if c then
		hum.DisplayName = c.name
		char:SetAttribute("Race", c.race)
		sync(player)
	end
	hum.Died:Connect(function()
		healing[player] = nil
		local root = char:FindFirstChild("HumanoidRootPart")
		local cur = current(player)
		if cur and root then
			cur.deaths += 1
			loseItems(player, root.Position)
			sync(player)
		end
		task.wait(Players.RespawnTime)
		local now = current(player)
		if player.Parent and player.Character == char and now and not now.shattered then
			spawnCharacter(player)
		end
	end)
	-- the combat server gives every new character its default weapon;
	-- once it has, swap to the weapon held in the hotbar
	task.spawn(function()
		local t0 = os.clock()
		while char.Parent and char:GetAttribute("Weapon") == nil and os.clock() - t0 < 10 do
			task.wait(0.1)
		end
		local cur = current(player)
		if not cur then return end
		local want = wantedWeapon(cur)
		if not want then
			-- no weapon in the held slot: point it at the weapon the character has
			for i, slot in ipairs(cur.inv.bar) do
				local sd = slot and DEF[slot.id]
				if sd and sd.weapon == char:GetAttribute("Weapon") then
					cur.inv.active = i
					break
				end
			end
			sync(player)
			return
		end
		for _ = 1, 20 do
			if not char.Parent then return end
			if combatEquip(char, want) then break end
			task.wait(0.25)
		end
		sync(player)
	end)
end

local function onPlayer(player)
	player:SetAttribute("UsesInventory", true)
	profiles[player] = loadProfile(player)
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if focusPart then pcall(function() player.ReplicationFocus = focusPart end) end

	-- the combat server keeps the ring on the player: mirror it into the save
	player:GetAttributeChangedSignal("RingCracks"):Connect(function()
		local c = current(player)
		if c then c.cracks = player:GetAttribute("RingCracks") or 0 end
	end)
	player:GetAttributeChangedSignal("RingShattered"):Connect(function()
		local c = current(player)
		if not c then return end
		c.shattered = true
		c.cracks = 5
		saveProfile(player)
		gameRemote:FireClient(player, "Shattered", c.name)
		task.delay(Players.RespawnTime + 1, function()
			if player.Parent and current(player) == c then toMenu(player) end
		end)
	end)
	gameRemote:FireClient(player, "Ready")
end

-- kept for older clients: "Play" with no slot plays the first living character
gameRemote.OnServerEvent:Connect(function(player, action)
	if action == "Play" and profiles[player] and not profiles[player].slot then
		for i = 1, MAX_SLOTS do
			local c = profiles[player].data.slots[i]
			if c and not c.shattered then play(player, i) return end
		end
	end
end)

Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayer, p) end
Players.PlayerRemoving:Connect(function(player)
	saveProfile(player)
	profiles[player] = nil
	cooldowns[player] = nil
	healing[player] = nil
end)

task.spawn(function()
	while true do
		task.wait(AUTOSAVE)
		for _, p in ipairs(Players:GetPlayers()) do task.spawn(saveProfile, p) end
	end
end)
game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do saveProfile(p) end
end)

-- For other server scripts (loot, shops, quests, trainers):
--   ServerStorage.GiveItem:Invoke(player, id, count) -> how many did not fit
--   ServerStorage.SetProficiency:Invoke(player, "Fist", true)
--   ServerStorage.SetAttributePoints:Invoke(player, "Strength", value)
local function bindable(name, fn)
	local b = ServerStorage:FindFirstChild(name) or Instance.new("BindableFunction")
	b.Name = name
	b.OnInvoke = fn
	b.Parent = ServerStorage
end
bindable("GiveItem", function(player, id, count) return addItem(player, id, count or 1) end)
bindable("SetProficiency", function(player, name, on)
	local c = current(player)
	if not c then return false end
	c.proficiencies[name] = on and true or nil
	player:SetAttribute("Proficiencies", c.proficiencies.Fist and "Fist" or "")
	sync(player)
	return true
end)
bindable("SetAttributePoints", function(player, name, value)
	local c = current(player)
	if not c then return false end
	c.attributes[name] = value
	sync(player)
	return true
end)
]==])
put("StarterPlayerScripts", "MenuClient", "LocalScript", [==[-- Elysium: Ringbearers — title menu, characters and pause menu (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "MenuClient".
--
-- On join: a title screen over a slow camera drift around Hearthholm.
-- Wake opens the character list (up to three Ringbearers). An empty slot
-- opens character creation: a name and one of the four peoples. Play spawns
-- the character. In game, M (DPad down, or the menu button on touch) opens
-- the pause menu: Resume, Characters, Controls, Settings.
-- Works with mouse, touch and gamepad (ElysiumUI tracks the input mode).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local RACES = require(ReplicatedStorage:WaitForChild("RaceData"))
local C = UI.Color
local player = Players.LocalPlayer
local gameRemote = ReplicatedStorage:WaitForChild("GameRemote")
local profileRemote = ReplicatedStorage:WaitForChild("ProfileRemote")

-- Roblox's own backpack and health bar are replaced by the Elysium HUD.
task.spawn(function()
	for _ = 1, 20 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		end)
		if ok then break end
		task.wait(0.25)
	end
end)

local QUOTES = {
	"The Carriage stops where the need is greatest.",
	"Your ring holds a life you do not remember.",
	"Keep to the Gilded Path, and the Path keeps you.",
	"Five cracks, and the ring is dust.",
	"Everything in Elysium that watches has seen your mark.",
}
local NAMES = { "Aldric", "Maren", "Tobin", "Isolde", "Corwin", "Wren", "Edda", "Rowan", "Hale", "Sabine", "Oswin", "Liesl" }

local function ask(...)
	local args = table.pack(...)
	local ok, a, b = pcall(function() return profileRemote:InvokeServer(table.unpack(args, 1, args.n)) end)
	if not ok then return false, "No answer from the server." end
	return a, b
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumMenu", 50)

local fade = UI.new("Frame", {
	Name = "Fade",
	BackgroundColor3 = C.Black,
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	ZIndex = 40,
	Parent = root,
})
local fadeText = UI.text("Subheading", "", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(1000, 40),
	TextXAlignment = Enum.TextXAlignment.Center,
	FontFace = UI.Font.BodyItalic,
	TextSize = 22,
	TextColor3 = C.Ink,
	TextTransparency = 1,
	ZIndex = 41,
	Parent = fade,
})

local menu = UI.new("Frame", { Name = "Menu", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = root })

-- vignette so the title and panels read over any scenery
local vignette = UI.new("Frame", {
	BackgroundColor3 = C.Bg,
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
	Parent = menu,
})
UI.new("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.38, 0.35),
		NumberSequenceKeypoint.new(0.62, 0.7),
		NumberSequenceKeypoint.new(1, 0.25),
	}),
	Parent = vignette,
})
local floor = UI.new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 220),
	BackgroundColor3 = C.Bg,
	BorderSizePixel = 0,
	Parent = menu,
})
UI.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.15), Parent = floor })

local column = UI.new("Frame", {
	Name = "Column",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 140, 0.5, -10),
	Size = UDim2.fromOffset(560, 660),
	BackgroundTransparency = 1,
	Parent = menu,
})
UI.list(column, 0)

local eyebrow = UI.text("Label", "The Orchard  ·  Aftermath 103", { LayoutOrder = 1, TextColor3 = C.Accent2, Parent = column })
local title = UI.text("Hero", "ELYSIUM", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 112), TextSize = 124, Parent = column })
UI.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.AccentHi, C.Accent), Parent = title })
local subtitle = UI.text("Subheading", "R I N G B E A R E R S", {
	LayoutOrder = 3,
	TextSize = 24,
	TextColor3 = C.Ink,
	Size = UDim2.new(1, 0, 0, 34),
	Parent = column,
})
UI.divider({ LayoutOrder = 4, Size = UDim2.fromOffset(420, 26) }, { align = "left" }).Parent = column
local quote = UI.text("Body", QUOTES[1], {
	LayoutOrder = 5,
	FontFace = UI.Font.BodyItalic,
	TextColor3 = C.Muted,
	Size = UDim2.new(1, 0, 0, 30),
	Parent = column,
})
UI.new("Frame", { LayoutOrder = 6, BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 34), Parent = column })
local buttons = UI.new("Frame", { LayoutOrder = 7, BackgroundTransparency = 1, Size = UDim2.fromOffset(360, 240), Parent = column })
UI.list(buttons, 4)

UI.text("Caption", "Prototype  ·  Milestone 1", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 140, 1, -36),
	Size = UDim2.fromOffset(400, 18),
	Parent = menu,
})

---------------------------------------------------------------------------
-- Side panel: Characters, Create, Controls, Settings
---------------------------------------------------------------------------
local side = UI.panel({
	Name = "Side",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -120, 0.5, 0),
	Size = UDim2.fromOffset(560, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	Visible = false,
	Parent = menu,
})
UI.padding(side, 26, 30)
UI.list(side, 6)

local function clearSide()
	for _, c in ipairs(side:GetChildren()) do
		if c:IsA("GuiObject") and not string.find(c.Name, "^Tick") then c:Destroy() end
	end
end

local function sideHeader(text, order)
	UI.text("Title", text, { LayoutOrder = order, TextSize = 34, Size = UDim2.new(1, 0, 0, 42), Parent = side })
	UI.divider({ LayoutOrder = order + 1, Size = UDim2.new(1, 0, 0, 18) }, { align = "left" }).Parent = side
end

local function spacer(order, h)
	UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.fromOffset(1, h), Parent = side })
end

local function controlRow(keys, text, order)
	local row = UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), Parent = side })
	local keyBox = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(170, 26), Parent = row })
	UI.list(keyBox, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	for i, k in ipairs(keys) do UI.keycap(k, { LayoutOrder = i, Parent = keyBox }) end
	UI.text("Small", text, { Position = UDim2.fromOffset(180, 0), Size = UDim2.new(1, -180, 1, 0), TextColor3 = C.Ink, Parent = row })
end

local openSide
local firstInSide -- gamepad focus target for the open panel

local function showControls()
	clearSide()
	sideHeader("Controls", 1)
	local rows
	if UI.isGamepad() then
		rows = {
			{ { "RB" }, "Light combo; the last hit pushes back" },
			{ { "RT" }, "Heavy attack, with hyper-armor" },
			{ { "LT" }, "Feint, early in a light wind-up" },
			{ { "LB" }, "Hold to block; tap just before a hit to parry" },
			{ { "B" }, "Dash" },
			{ { "L3" }, "Sprint" },
			{ { "◀", "▶" }, "Switch weapon" },
			{ { "▲" }, "Holster (fist style only)" },
			{ { "X" }, "Use the first item on the hotbar" },
			{ { "Y" }, "Inventory" },
			{ { "▼" }, "This menu" },
		}
	elseif UI.isTouch() then
		rows = {
			{ { "Strike" }, "Light combo; the last hit pushes back" },
			{ { "Heavy" }, "Heavy attack, with hyper-armor" },
			{ { "Feint" }, "Feint, early in a light wind-up" },
			{ { "Block" }, "Hold to block; tap just before a hit to parry" },
			{ { "Dash" }, "Dash in the direction you move" },
			{ { "Run" }, "Sprint on or off" },
			{ { "Hotbar" }, "Tap a slot to hold or use it; tap the held weapon to holster" },
			{ { "Bag" }, "Inventory" },
		}
	else
		rows = {
			{ { "LMB" }, "Light combo; the last hit pushes back" },
			{ { "R" }, "Heavy attack, with hyper-armor" },
			{ { "RMB" }, "Feint, early in a light wind-up" },
			{ { "F" }, "Hold to block; tap just before a hit to parry" },
			{ { "Q" }, "Dash in the direction you move" },
			{ { "W", "W" }, "Sprint (or Left Ctrl)" },
			{ { "1", "–", "9" }, "Hotbar; press the held weapon again to holster" },
			{ { "B" }, "Inventory (or I, or ` on QWERTY)" },
			{ { "H" }, "Show or hide control hints" },
			{ { "M" }, "This menu" },
		}
	end
	for i, r in ipairs(rows) do controlRow(r[1], r[2], 10 + i) end
	spacer(40, 8)
	UI.text("Label", "Attack tells", { LayoutOrder = 41, Parent = side })
	local tells = UI.new("Frame", { LayoutOrder = 42, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), Parent = side })
	UI.list(tells, 14, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	for i, t in ipairs({
		{ "Light", Color3.fromRGB(255, 220, 60) },
		{ "Heavy", Color3.fromRGB(255, 60, 60) },
		{ "Block", Color3.fromRGB(80, 160, 255) },
		{ "Stagger", Color3.fromRGB(190, 110, 255) },
		{ "Parry", Color3.new(1, 1, 1) },
	}) do
		local item = UI.new("Frame", { LayoutOrder = i, BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), Parent = tells })
		UI.list(item, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		UI.new("Frame", { LayoutOrder = 1, Size = UDim2.fromOffset(8, 8), Rotation = 45, BackgroundColor3 = t[2], BorderSizePixel = 0, Parent = item })
		UI.text("Caption", t[1], { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), TextColor3 = C.Ink, Parent = item })
	end
	firstInSide = nil
end

local function showSettings()
	clearSide()
	sideHeader("Settings", 1)
	local first = UI.choice("Interface size", { { "Small", 0.9 }, { "Normal", 1 }, { "Large", 1.15 } }, UI.Settings.UIScale, function(v)
		UI.setSetting("UIScale", v)
	end, { LayoutOrder = 10, Parent = side })
	UI.choice("Control hints", { { "Show", true }, { "Hide", false } }, UI.Settings.ShowHints, function(v)
		UI.setSetting("ShowHints", v)
	end, { LayoutOrder = 11, Parent = side })
	UI.choice("Menu camera", { { "Drift", true }, { "Still", false } }, UI.Settings.MenuMotion, function(v)
		UI.setSetting("MenuMotion", v)
	end, { LayoutOrder = 12, Parent = side })
	spacer(20, 6)
	UI.text("Small", "Settings last for this session.", { LayoutOrder = 21, TextColor3 = C.Muted, Parent = side })
	firstInSide = first:FindFirstChildWhichIsA("TextButton", true)
end

-- forward declarations
local showCharacters, showCreate, wake, closeMenu, openMenu

local slotsData -- last answer to "Slots"

local function ringPips(parent, cracks, order)
	local row = UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.fromOffset(80, 14), Parent = parent })
	UI.list(row, 5, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	for i = 1, 5 do
		UI.new("Frame", {
			LayoutOrder = i,
			Size = UDim2.fromOffset(8, 8),
			Rotation = 45,
			BackgroundColor3 = i <= cracks and C.Danger or C.Accent,
			BorderSizePixel = 0,
			Parent = row,
		})
	end
	return row
end

local function slotCard(i, c, order)
	local card = UI.panel({ LayoutOrder = order, Size = UDim2.new(1, 0, 0, 96), Parent = side }, { raised = true, ornament = false })
	UI.padding(card, 14, 18)
	if not c then
		UI.text("Subheading", "An empty seat in the Carriage", { Size = UDim2.new(1, -200, 0, 28), TextColor3 = C.Muted, Parent = card })
		UI.text("Caption", ("Slot %d"):format(i), { Position = UDim2.fromOffset(0, 32), Size = UDim2.fromOffset(200, 16), Parent = card })
		local b = UI.button("New Ringbearer", function() showCreate(i) end, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
			Size = UDim2.fromOffset(180, 40),
			Parent = card,
		}, "primary")
		return b
	end
	local race = RACES[c.race]
	UI.text("Heading", c.name, { Size = UDim2.new(1, -220, 0, 30), TextColor3 = c.shattered and C.Muted or C.Ink, Parent = card })
	local meta = UI.new("Frame", { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, -220, 0, 16), BackgroundTransparency = 1, Parent = card })
	UI.list(meta, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	UI.text("Caption", (race and race.name or c.race) .. "  ·  " .. (c.shattered and "Shattered" or ((5 - c.cracks) .. " of 5 left")), {
		LayoutOrder = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 16),
		TextColor3 = c.shattered and C.Danger or C.Accent2,
		Parent = meta,
	})
	ringPips(meta, c.cracks, 2)
	if c.shattered then
		UI.text("Small", "The ring is dust. Restoring a shattered ring is not in the game yet.", {
			Position = UDim2.fromOffset(0, 58),
			Size = UDim2.new(1, -220, 0, 16),
			TextSize = 12,
			FontFace = UI.Font.BodyItalic,
			TextColor3 = C.Muted,
			Parent = card,
		})
	end
	local btns = UI.new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(210, 40),
		BackgroundTransparency = 1,
		Parent = card,
	})
	UI.list(btns, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	local confirmUntil = 0
	local release, releaseLabel
	release, releaseLabel = UI.button("Release", function()
		if os.clock() > confirmUntil then
			-- two presses to release a character, so it can't happen by accident
			confirmUntil = os.clock() + 3
			releaseLabel.Text = "SURE?"
			task.delay(3, function()
				if releaseLabel.Parent then releaseLabel.Text = "RELEASE" end
			end)
			return
		end
		local ok, res = ask("Delete", i)
		if ok then
			slotsData = res
			showCharacters()
			UI.select(firstInSide)
		end
	end, { LayoutOrder = 2, Size = UDim2.fromOffset(92, 40), Parent = btns }, "ghost")
	if c.shattered then return release end
	local play = UI.button("Play", function() task.spawn(wake, i) end, { LayoutOrder = 1, Size = UDim2.fromOffset(100, 40), Parent = btns }, "primary")
	return play
end

function showCharacters()
	clearSide()
	sideHeader("Ringbearers", 1)
	if not slotsData then
		UI.text("Small", "Opening the Carriage…", { LayoutOrder = 3, TextColor3 = C.Muted, Parent = side })
		firstInSide = nil
		return
	end
	local first
	for i = 1, slotsData.max do
		local b = slotCard(i, slotsData.slots[i] or nil, 10 + i)
		first = first or b
	end
	if not slotsData.saving then
		spacer(30, 4)
		UI.text("Small", "Saving is off here (the place is unpublished, or Studio API access is off). Characters last until you leave.", {
			LayoutOrder = 31,
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			TextSize = 12,
			TextColor3 = C.Muted,
			Parent = side,
		})
	end
	firstInSide = first
end

function showCreate(slot)
	clearSide()
	openSide = "Create"
	sideHeader("A new Ringbearer", 1)
	local chosen = RACES.Order[1]
	UI.text("Label", "Name", { LayoutOrder = 10, Parent = side })
	local box = UI.new("TextBox", {
		LayoutOrder = 11,
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = C.Black,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		FontFace = UI.Font.Display,
		TextSize = 24,
		TextColor3 = C.Ink,
		PlaceholderText = "Your name in this life",
		PlaceholderColor3 = C.Muted,
		Text = NAMES[math.random(1, #NAMES)],
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = side,
	})
	UI.corner(box, 2)
	local boxStroke = UI.stroke(box, C.Line)
	UI.padding(box, 0, 12)
	UI.selectable(box)
	box.Focused:Connect(function() boxStroke.Color = C.Accent end)
	box.FocusLost:Connect(function() boxStroke.Color = C.Line end)
	spacer(12, 8)
	UI.text("Label", "People", { LayoutOrder = 13, Parent = side })
	local cards = {}
	local function paint()
		for id, e in pairs(cards) do
			local on = id == chosen
			e.stroke.Color = on and C.Accent or C.Line
			e.stroke.Thickness = on and 2 or 1
			e.mark.Visible = on
		end
	end
	for i, id in ipairs(RACES.Order) do
		local r = RACES[id]
		local card = UI.new("TextButton", {
			LayoutOrder = 20 + i,
			AutoButtonColor = false,
			Text = "",
			Size = UDim2.new(1, 0, 0, 78),
			BackgroundColor3 = C.Panel2,
			BackgroundTransparency = 0.1,
			BorderSizePixel = 0,
			Parent = side,
		})
		UI.corner(card, 2)
		local st = UI.stroke(card, C.Line)
		UI.selectable(card)
		UI.padding(card, 8, 14)
		UI.new("Frame", { Size = UDim2.new(0, 3, 1, 0), Position = UDim2.fromOffset(-14, 0), BackgroundColor3 = r.tint, BorderSizePixel = 0, Parent = card })
		UI.text("Subheading", r.name, { Size = UDim2.fromOffset(160, 24), Parent = card })
		UI.text("Small", r.blurb, {
			Position = UDim2.fromOffset(150, 0),
			Size = UDim2.new(1, -150, 0, 30),
			TextWrapped = true,
			TextSize = 12,
			FontFace = UI.Font.BodyItalic,
			TextColor3 = C.Muted,
			TextYAlignment = Enum.TextYAlignment.Top,
			Parent = card,
		})
		UI.text("Caption", "+ " .. r.passive, { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 14), TextColor3 = C.Accent2, Parent = card })
		UI.text("Caption", "– " .. r.drawback, { Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 14), TextColor3 = C.Danger, Parent = card })
		local mark = UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, 6, 0, 2),
			Size = UDim2.fromOffset(9, 9),
			Rotation = 45,
			BackgroundColor3 = C.Accent,
			BorderSizePixel = 0,
			Visible = false,
			Parent = card,
		})
		cards[id] = { stroke = st, mark = mark }
		card.Activated:Connect(function()
			chosen = id
			paint()
		end)
	end
	paint()
	spacer(40, 6)
	local err = UI.text("Small", "", { LayoutOrder = 41, TextColor3 = C.Danger, Parent = side })
	local row = UI.new("Frame", { LayoutOrder = 42, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 42), Parent = side })
	UI.list(row, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	local busyCreate = false
	local confirm = UI.button("Board the Carriage", function()
		if busyCreate then return end
		busyCreate = true
		err.Text = ""
		local ok, res = ask("Create", slot, box.Text, chosen)
		busyCreate = false
		if ok then
			slotsData = res
			openSide = "Characters"
			showCharacters()
			UI.select(firstInSide)
		else
			err.Text = tostring(res)
		end
	end, { LayoutOrder = 2, Size = UDim2.fromOffset(220, 42), Parent = row }, "primary")
	UI.button("Back", function()
		openSide = "Characters"
		showCharacters()
		UI.select(firstInSide)
	end, { LayoutOrder = 1, Size = UDim2.fromOffset(100, 42), Parent = row }, "ghost")
	firstInSide = confirm
	UI.select(confirm)
end

local function refreshSlots()
	for _ = 1, 20 do
		local res = ask("Slots")
		if type(res) == "table" then
			slotsData = res
			return true
		end
		task.wait(0.5)
	end
	return false
end

local function toggleSide(name)
	if openSide == name then
		openSide = nil
		UI.tween(side, UI.Motion.Base, { Position = UDim2.new(1, -90, 0.5, 0) })
		task.delay(UI.Motion.Base, function()
			if not openSide then side.Visible = false end
		end)
		return
	end
	openSide = name
	if name == "Controls" then
		showControls()
	elseif name == "Settings" then
		showSettings()
	else
		showCharacters()
		task.spawn(function()
			if refreshSlots() and openSide == "Characters" then
				showCharacters()
				UI.select(firstInSide)
			end
		end)
	end
	side.Position = UDim2.new(1, -90, 0.5, 0)
	side.Visible = true
	UI.tween(side, UI.Motion.Base, { Position = UDim2.new(1, -120, 0.5, 0) })
	UI.select(firstInSide)
end

---------------------------------------------------------------------------
-- Menu camera: a slow orbit around Hearthholm
---------------------------------------------------------------------------
local camera = workspace.CurrentCamera
local focus = ReplicatedStorage:GetAttribute("MenuFocus") or Vector3.new(0, 5, 0)
local camConn
local camAngle = math.rad(35)

local function startMenuCamera()
	focus = ReplicatedStorage:GetAttribute("MenuFocus") or focus
	task.spawn(function()
		pcall(function() player:RequestStreamAroundAsync(focus, 8) end)
	end)
	camera.CameraType = Enum.CameraType.Scriptable
	if camConn then camConn:Disconnect() end
	camConn = RunService.RenderStepped:Connect(function(dt)
		if UI.Settings.MenuMotion then camAngle += dt * 0.025 end
		local r, h = 170, 70 + math.sin(camAngle * 3) * 6
		local eye = focus + Vector3.new(math.cos(camAngle) * r, h, math.sin(camAngle) * r)
		camera.CFrame = CFrame.lookAt(eye, focus + Vector3.new(0, 18, 0))
		camera.FieldOfView = 60
	end)
end

local function stopMenuCamera()
	if camConn then camConn:Disconnect() end
	camConn = nil
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = 70
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then camera.CameraSubject = hum end
end

---------------------------------------------------------------------------
-- Open, close, play
---------------------------------------------------------------------------
local inGame = false
local isOpen = false
local busy = false

-- frees the mouse from shift-lock while the pause menu is up
local modal = UI.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromOffset(0, 0), Modal = false, Parent = root })

local firstButton
local function setButtons()
	for _, c in ipairs(buttons:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local entries
	if inGame then
		entries = { { "Resume", "resume" }, { "Characters", "tomenu" }, { "Controls", "Controls" }, { "Settings", "Settings" } }
	else
		entries = { { "Wake", "Characters" }, { "Controls", "Controls" }, { "Settings", "Settings" } }
	end
	firstButton = nil
	for i, e in ipairs(entries) do
		local b, label
		b, label = UI.button(e[1], function()
			if busy then return end
			if e[2] == "resume" then
				closeMenu()
			elseif e[2] == "tomenu" then
				-- back to the character list (saves first); refused mid-fight
				local ok, res = ask("ToMenu")
				if not ok then
					label.Text = tostring(res)
					task.delay(1.5, function()
						if label.Parent then label.Text = e[1] end
					end)
				end
			else
				toggleSide(e[2])
			end
		end, { LayoutOrder = i, Parent = buttons }, "menu")
		firstButton = firstButton or b
	end
end

local function animateIn()
	for i, inst in ipairs({ eyebrow, title, subtitle, quote }) do
		inst.TextTransparency = 1
		task.delay(0.08 * i, function() UI.tween(inst, UI.Motion.Slow, { TextTransparency = 0 }) end)
	end
	for i, b in ipairs(buttons:GetChildren()) do
		local label = b:IsA("GuiObject") and b:FindFirstChild("Label")
		if label then
			label.TextTransparency = 1
			label.Position = UDim2.fromOffset(-12, 0)
			task.delay(0.3 + 0.07 * i, function()
				UI.tween(label, UI.Motion.Base, { TextTransparency = 0, Position = UDim2.fromOffset(0, 0) })
			end)
		end
	end
	vignette.BackgroundTransparency = 1
	UI.tween(vignette, UI.Motion.Slow, { BackgroundTransparency = 0 })
end

function openMenu(view)
	if isOpen then
		if view and openSide ~= view then toggleSide(view) end
		return
	end
	isOpen = true
	UI.setOverlay("Menu", true)
	quote.Text = QUOTES[math.random(1, #QUOTES)]
	setButtons()
	menu.Visible = true
	gui.Enabled = true
	modal.Modal = inGame
	animateIn()
	openSide = nil
	side.Visible = false
	if view then toggleSide(view) else UI.select(firstButton) end
end

function closeMenu()
	if not isOpen then return end
	isOpen = false
	openSide = nil
	side.Visible = false
	modal.Modal = false
	menu.Visible = false
	UI.clearSelection()
	UI.setOverlay("Menu", false)
end

function wake(slot)
	if busy or inGame then return end
	busy = true
	UI.tween(fade, 0.5, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
	task.wait(0.5)
	local c = slotsData and slotsData.slots[slot]
	fadeText.Text = c and ("%s wakes in the Carriage of Appointment…"):format(c.name) or "You wake in the Carriage of Appointment…"
	UI.tween(fadeText, 0.6, { TextTransparency = 0 })
	local spawned = false
	local conn = player.CharacterAdded:Connect(function() spawned = true end)
	local ok, err = ask("Play", slot)
	if not ok then
		conn:Disconnect()
		fadeText.Text = tostring(err)
		task.wait(1.6)
		UI.tween(fadeText, 0.3, { TextTransparency = 1 })
		UI.tween(fade, 0.5, { BackgroundTransparency = 1 })
		busy = false
		return
	end
	local t0 = os.clock()
	task.wait(1.0)
	while not spawned and not player.Character and os.clock() - t0 < 15 do task.wait(0.1) end
	conn:Disconnect()
	if not player.Character then
		fadeText.Text = "The Carriage did not arrive. Is GameServer in ServerScriptService?"
		busy = false
		return
	end
	player.Character:WaitForChild("Humanoid", 5)
	inGame = true
	closeMenu()
	stopMenuCamera()
	task.wait(0.3)
	UI.tween(fadeText, 0.4, { TextTransparency = 1 })
	UI.tween(fade, 0.9, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	busy = false
end

local function backToTitle(view)
	inGame = false
	closeMenu()
	startMenuCamera()
	openMenu(view)
end

gameRemote.OnClientEvent:Connect(function(event, a)
	if event == "Shattered" then
		fadeText.Text = ("Your ring shatters. %s is gone."):format(a or "The Ringbearer")
		UI.tween(fade, 1.2, { BackgroundTransparency = 0.15 })
		UI.tween(fadeText, 1.2, { TextTransparency = 0 })
	elseif event == "ToMenu" then
		backToTitle("Characters")
		task.delay(1.5, function()
			UI.tween(fadeText, 0.6, { TextTransparency = 1 })
			UI.tween(fade, 0.8, { BackgroundTransparency = 1 })
		end)
	end
end)

-- quotes rotate slowly on the title screen
task.spawn(function()
	local i = 1
	while true do
		task.wait(9)
		if isOpen and not inGame then
			i = i % #QUOTES + 1
			UI.tween(quote, 0.5, { TextTransparency = 1 })
			task.wait(0.5)
			quote.Text = QUOTES[i]
			UI.tween(quote, 0.8, { TextTransparency = 0 })
		end
	end
end)

local function togglePause()
	if not inGame or busy then return end
	if isOpen then
		closeMenu()
	elseif not UI.anyOverlay("Menu") then
		openMenu()
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if UI.keyIs(input, "M") and (not processed or not UserInputService:GetFocusedTextBox()) then
		togglePause()
	elseif input.KeyCode == Enum.KeyCode.DPadDown then
		togglePause()
	elseif input.KeyCode == Enum.KeyCode.ButtonB and isOpen and openSide then
		-- gamepad back: leave the side panel
		if openSide == "Create" then
			openSide = "Characters"
			showCharacters()
		else
			toggleSide(openSide)
		end
		UI.select(firstInSide or firstButton)
	end
end)

-- the touch HUD's menu button opens the pause menu through this
local hook = Instance.new("BindableEvent")
hook.Name = "OpenMenu"
hook.Parent = script
hook.Event:Connect(togglePause)

-- the Controls panel re-lays itself out for the input in use
UI.InputModeChanged:Connect(function()
	if isOpen and openSide == "Controls" then showControls() end
end)

if player.Character then
	-- the script was reloaded in a running game: skip the title
	inGame = true
	menu.Visible = false
else
	startMenuCamera()
	openMenu()
	task.spawn(refreshSlots)
end
]==])
put("StarterPlayerScripts", "HUDClient", "LocalScript", [==[-- Elysium: Ringbearers — in-game HUD (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "HUDClient".
--
-- Vitals (health, poise, resolve, ring cracks), combat call-outs (parry,
-- guard break...), control hints, place title cards and notices.
-- Replaces the combat prototype's debug HUD (CombatHUD), which it hides,
-- so the combat scripts need no changes. The hotbar lives in InventoryClient.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local C = UI.Color
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- hide the prototype HUD
local function hideOld(child)
	if child.Name == "CombatHUD" and child:IsA("ScreenGui") then
		child.Enabled = false
		child:GetPropertyChangedSignal("Enabled"):Connect(function()
			if child.Enabled then child.Enabled = false end
		end)
	end
end
for _, c in ipairs(playerGui:GetChildren()) do hideOld(c) end
playerGui.ChildAdded:Connect(hideOld)

local root, gui = UI.screen("ElysiumHUD", 10)

---------------------------------------------------------------------------
-- Vitals, bottom left
---------------------------------------------------------------------------
local vitals = UI.new("Frame", {
	Name = "Vitals",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 40, 1, -36),
	Size = UDim2.fromOffset(340, 120),
	BackgroundTransparency = 1,
	Parent = root,
})

-- the ring: a gilt circle with five crack marks around it
local ring = UI.new("Frame", {
	Name = "Ring",
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromOffset(54, 54),
	BackgroundColor3 = C.Black,
	BackgroundTransparency = 0.3,
	Parent = vitals,
})
UI.corner(ring, 99)
UI.stroke(ring, C.Accent, 2)
local ringInner = UI.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(34, 34),
	BackgroundTransparency = 1,
	Parent = ring,
})
UI.corner(ringInner, 99)
UI.stroke(ringInner, C.Line, 1)
local crackCount = UI.text("Number", "0", {
	Size = UDim2.fromScale(1, 1),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = C.Ink,
	TextSize = 15,
	Parent = ringInner,
})
local pips = {}
for i = 1, 5 do
	local a = math.rad(-90 + (i - 1) * 72)
	local pip = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, math.cos(a) * 27, 0.5, math.sin(a) * 27),
		Size = UDim2.fromOffset(7, 7),
		Rotation = 45,
		BackgroundColor3 = C.Accent,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = ring,
	})
	UI.stroke(pip, C.Black, 1)
	pips[i] = pip
end

local nameLabel = UI.text("Subheading", player.DisplayName, {
	Position = UDim2.fromOffset(68, 2),
	Size = UDim2.fromOffset(270, 26),
	TextSize = 22,
	Parent = vitals,
})
local weaponLabel = UI.text("Caption", "Ringbearer", {
	Position = UDim2.fromOffset(68, 28),
	Size = UDim2.fromOffset(270, 18),
	TextColor3 = C.Accent2,
	Parent = vitals,
})

local function barBlock(y, label, color, height, width, x)
	local cap = UI.text("Caption", label, {
		Position = UDim2.fromOffset(x or 0, y),
		Size = UDim2.fromOffset(width, 16),
		Parent = vitals,
	})
	local value = UI.text("Number", "", {
		Position = UDim2.fromOffset(x or 0, y),
		Size = UDim2.fromOffset(width, 16),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.Ink,
		TextSize = 13,
		Parent = vitals,
	})
	local bar = UI.bar(color, height, {
		Position = UDim2.fromOffset(x or 0, y + 18),
		Size = UDim2.fromOffset(width, height),
		Parent = vitals,
	})
	return bar, value, cap
end

local hpBar, hpValue = barBlock(62, "Health", C.Health, 12, 330)
local poiseBar, poiseValue = barBlock(96, "Poise", C.Poise, 5, 160)
local resBar, resValue = barBlock(96, "Resolve", C.Resolve, 5, 160, 170)
local numberLabels = { hpValue, poiseValue, resValue }

-- Numbers show only while the mouse is over the health bar, or in combat
-- (a fight, a hit or a swing in the last few seconds).
local COMBAT_LINGER = 6
local hoverHp = false
local combatUntil = 0
local hpHover = UI.new("TextButton", {
	Name = "HealthHover",
	BackgroundTransparency = 1,
	Text = "",
	Selectable = false,
	Position = UDim2.fromOffset(0, 58),
	Size = UDim2.fromOffset(330, 36),
	Parent = vitals,
})
hpHover.MouseEnter:Connect(function() hoverHp = true end)
hpHover.MouseLeave:Connect(function() hoverHp = false end)
-- on touch, tapping the bar shows the numbers for a moment
hpHover.Activated:Connect(function() combatUntil = math.max(combatUntil, os.clock() + 3) end)
local function markCombat() combatUntil = os.clock() + COMBAT_LINGER end
local numbersShown = nil
local function showNumbers(on)
	if on == numbersShown then return end
	numbersShown = on
	for _, l in ipairs(numberLabels) do
		UI.tween(l, UI.Motion.Fast, { TextTransparency = on and 0 or 1 })
	end
end

---------------------------------------------------------------------------
-- Combat state and call-outs, centre
---------------------------------------------------------------------------
local STATE_COLORS = {
	stunned = C.Stagger, staggered = C.Stagger, downed = C.Danger, dead = C.Danger,
	windup = C.Ink, recovery = C.Muted, blocking = C.Resolve,
}
local stateLabel = UI.text("Label", "", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.64, 0),
	Size = UDim2.fromOffset(400, 22),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextSize = 15,
	FontFace = UI.Font.LabelBold,
	TextStrokeTransparency = 0.6,
	Parent = root,
})

local popup = UI.text("Title", "", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.3),
	Size = UDim2.fromOffset(700, 60),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextSize = 48,
	TextStrokeTransparency = 0.55,
	TextStrokeColor3 = C.Black,
	Parent = root,
})
local popupScale = UI.new("UIScale", { Parent = popup })
local popupLine = UI.divider({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 1, 2),
	Size = UDim2.fromOffset(260, 9),
	Parent = popup,
})
local popupToken = 0
local function showPopup(text, color)
	popupToken += 1
	local token = popupToken
	popup.Text = text
	popup.TextColor3 = color
	popup.TextTransparency = 0
	popup.TextStrokeTransparency = 0.55
	popupLine.Visible = true
	popupScale.Scale = 1.35
	UI.tween(popupScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(0.75, function()
		if popupToken ~= token then return end
		UI.tween(popup, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 })
		task.delay(0.3, function()
			if popupToken == token then
				popup.Text = ""
				popupLine.Visible = false
			end
		end)
	end)
end
popupLine.Visible = false

---------------------------------------------------------------------------
-- Control hints, bottom right
---------------------------------------------------------------------------
local hints = UI.new("Frame", {
	Name = "Hints",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -28, 1, -28),
	Size = UDim2.fromOffset(200, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = C.Bg,
	BackgroundTransparency = 0.35,
	BorderSizePixel = 0,
	Parent = root,
})
UI.corner(hints)
UI.padding(hints, 10, 12)
UI.list(hints, 5, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Right)
for i, h in ipairs({
	{ "LMB", "Combo" }, { "R", "Heavy" }, { "RMB", "Feint" }, { "F", "Block · Parry" },
	{ "Q", "Dash" }, { "Ctrl", "Sprint" }, { "B", "Inventory" }, { "M", "Menu" }, { "H", "Hide hints" },
}) do
	local row = UI.new("Frame", { LayoutOrder = i, BackgroundTransparency = 1, Size = UDim2.fromOffset(176, 20), Parent = hints })
	UI.list(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	UI.text("Caption", h[2], {
		LayoutOrder = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		TextColor3 = C.Ink,
		TextStrokeTransparency = 0.7,
		Parent = row,
	})
	UI.keycap(h[1], { LayoutOrder = 2, Parent = row })
end
local function applyHints()
	hints.Visible = UI.Settings.ShowHints and UI.InputMode == "mouse"
end
applyHints()
UI.SettingsChanged:Connect(function(key)
	if key == "ShowHints" then applyHints() end
end)

local function applyLayout()
	if UI.isTouch() then
		vitals.AnchorPoint = Vector2.new(0, 0)
		vitals.Position = UDim2.fromOffset(40, 70)
	else
		vitals.AnchorPoint = Vector2.new(0, 1)
		vitals.Position = UDim2.new(0, 40, 1, -36)
	end
	applyHints()
end
applyLayout()
UI.InputModeChanged:Connect(applyLayout)

---------------------------------------------------------------------------
-- Place title cards, top centre ("entering Hearthholm")
---------------------------------------------------------------------------
local card = UI.new("Frame", {
	Name = "PlaceCard",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.12),
	Size = UDim2.fromOffset(800, 110),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = root,
})
local cardEyebrow = UI.text("Label", "", {
	Size = UDim2.new(1, 0, 0, 20),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = C.Accent2,
	TextStrokeTransparency = 0.7,
	Parent = card,
})
local cardTitle = UI.text("Title", "", {
	Position = UDim2.fromOffset(0, 20),
	Size = UDim2.new(1, 0, 0, 64),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextSize = 60,
	TextStrokeTransparency = 0.6,
	TextStrokeColor3 = C.Black,
	Parent = card,
})
local cardLine = UI.divider({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 90),
	Size = UDim2.fromOffset(420, 9),
	Parent = card,
})
local cardToken = 0
local function showPlace(name, kind)
	cardToken += 1
	local token = cardToken
	-- "HearthholmSpawn" → "Hearthholm"; split CamelCase into words
	local pretty = name:gsub("Spawn$", ""):gsub("(%l)(%u)", "%1 %2")
	cardTitle.Text = string.upper(pretty)
	cardEyebrow.Text = string.upper(kind ~= "" and kind or "Aster Eve")
	card.Visible = true
	for _, t in ipairs({ cardTitle, cardEyebrow }) do
		t.TextTransparency = 1
		t.TextStrokeTransparency = 1
		UI.tween(t, UI.Motion.Slow, { TextTransparency = 0, TextStrokeTransparency = 0.65 })
	end
	cardLine.Size = UDim2.fromOffset(0, 9)
	UI.tween(cardLine, 0.9, { Size = UDim2.fromOffset(420, 9) })
	task.delay(3.2, function()
		if cardToken ~= token then return end
		for _, t in ipairs({ cardTitle, cardEyebrow }) do
			UI.tween(t, 0.9, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
		UI.tween(cardLine, 0.9, { Size = UDim2.fromOffset(0, 9) })
		task.delay(0.9, function()
			if cardToken == token then card.Visible = false end
		end)
	end)
end

local currentPlace
task.spawn(function()
	local index = ReplicatedStorage:WaitForChild("LocationIndex", 30)
	while true do
		task.wait(0.5)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and index and not UI.Overlay.Menu then
			local best, bestD
			for _, v in ipairs(index:GetChildren()) do
				local d = (v.Value - hrp.Position) * Vector3.new(1, 0, 1)
				local r = v:GetAttribute("Radius") or 200
				if d.Magnitude < r and (not bestD or d.Magnitude < bestD) then
					best, bestD = v, d.Magnitude
				end
			end
			if best and best ~= currentPlace then
				showPlace(best.Name, best:GetAttribute("Kind") or "")
			end
			currentPlace = best
		end
	end
end)

---------------------------------------------------------------------------
-- Notices and item use, above the hotbar
---------------------------------------------------------------------------
local notice = UI.panel({
	Name = "Notice",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -128),
	Size = UDim2.fromOffset(0, 32),
	AutomaticSize = Enum.AutomaticSize.X,
	Visible = false,
	Parent = root,
}, { ornament = false })
UI.padding(notice, 0, 16)
local noticeText = UI.text("Small", "", {
	AutomaticSize = Enum.AutomaticSize.X,
	Size = UDim2.fromOffset(0, 32),
	TextColor3 = C.Ink,
	Parent = notice,
})
local noticeToken = 0
local function showNotice(text)
	noticeToken += 1
	local token = noticeToken
	noticeText.Text = text
	notice.Visible = true
	task.delay(2.4, function()
		if noticeToken == token then notice.Visible = false end
	end)
end

local channel = UI.new("Frame", {
	Name = "Channel",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -170),
	Size = UDim2.fromOffset(220, 30),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = root,
})
local channelLabel = UI.text("Caption", "", {
	Size = UDim2.new(1, 0, 0, 16),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = C.Ink,
	TextStrokeTransparency = 0.6,
	Parent = channel,
})
local channelBar = UI.bar(C.Accent2, 4, { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 4), Parent = channel })
local channelToken = 0

local invRemote = ReplicatedStorage:WaitForChild("InventoryRemote")
invRemote.OnClientEvent:Connect(function(event, a, b)
	if event == "Notice" then
		showNotice(a)
	elseif event == "Used" then
		local def = ITEMS.Items[a]
		if b and b > 0 and def then
			channelToken += 1
			local token = channelToken
			channelLabel.Text = string.upper(a == "Bandage" and "Binding wounds" or ("Using " .. def.name))
			channel.Visible = true
			channelBar.fill.Size = UDim2.fromScale(0, 1)
			UI.tween(channelBar.fill, b, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Linear)
			task.delay(b, function()
				if channelToken == token then channel.Visible = false end
			end)
		end
	elseif event == "Lost" then
		task.delay(1.5, function()
			showNotice("Dropped where you fell: " .. table.concat(a, ", "))
		end)
	elseif event == "UseBroken" then
		channelToken += 1
		channel.Visible = false
	end
end)

---------------------------------------------------------------------------
-- Combat events: the same call-outs the prototype HUD showed
---------------------------------------------------------------------------
local combatRemote = ReplicatedStorage:WaitForChild("CombatRemote")
combatRemote.OnClientEvent:Connect(function(event, a, b)
	local char = player.Character
	if char and (a == char or b == char) then markCombat() end
	if event == "Parry" then
		if a == char then showPopup("PARRY", C.Parry)
		elseif b == char then showPopup("PARRIED", C.Stagger) end
	elseif event == "Knockback" then
		showPopup("PUSHED BACK", C.Danger)
	elseif event == "Pushed" then
		if b == char then showPopup("FINISHER", C.AccentHi) end
	elseif event == "GuardBreak" then
		if a == char then showPopup("GUARD BROKEN", C.Danger)
		else showPopup("GUARD BREAK", C.AccentHi) end
	end
end)

---------------------------------------------------------------------------
-- Per-frame update
---------------------------------------------------------------------------
local lastCracks = -1
local lastHp
RunService.RenderStepped:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	root.Visible = hum ~= nil and not UI.Overlay.Menu
	if not hum then return end

	local hp, maxHp = hum.Health, math.max(1, hum.MaxHealth)
	if lastHp and hp < lastHp - 0.01 then markCombat() end
	lastHp = hp
	hpBar.set(hp / maxHp)
	hpValue.Text = ("%d / %d"):format(math.ceil(hp), maxHp)
	local p, mp = char:GetAttribute("Poise") or 0, char:GetAttribute("MaxPoise") or 100
	local r, mr = char:GetAttribute("Resolve") or 0, char:GetAttribute("MaxResolve") or 100
	poiseBar.set(p / math.max(1, mp))
	poiseValue.Text = tostring(p)
	resBar.set(r / math.max(1, mr))
	resValue.Text = tostring(r)

	local state = char:GetAttribute("CombatState") or "idle"
	if state ~= "idle" then markCombat() end
	showNumbers(hoverHp or os.clock() < combatUntil)
	if state == "idle" or state == "windup" or state == "recovery" then
		stateLabel.Text = ""
	else
		stateLabel.Text = string.upper(state)
		stateLabel.TextColor3 = STATE_COLORS[state] or C.Ink
	end

	local weapon = char:GetAttribute("Weapon")
	local wdef = weapon and ITEMS.Items[weapon]
	weaponLabel.Text = string.upper((wdef and wdef.name) or (weapon == "Fists" and "Bare hands") or "Ringbearer")
	nameLabel.Text = player:GetAttribute("CharacterName") or player.DisplayName

	local cracks = player:GetAttribute("RingCracks") or 0
	if cracks ~= lastCracks then
		for i, pip in ipairs(pips) do
			local cracked = i <= cracks
			UI.tween(pip, UI.Motion.Base, { BackgroundColor3 = cracked and C.Danger or C.Accent })
		end
		crackCount.Text = tostring(5 - cracks)
		if lastCracks >= 0 and cracks > lastCracks then showPopup("YOUR RING CRACKS", C.Danger) end
		lastCracks = cracks
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.H and not UI.Overlay.Menu then
		UI.setSetting("ShowHints", not UI.Settings.ShowHints)
	end
end)

-- a fresh character gets its place card again
player.CharacterAdded:Connect(function()
	currentPlace = nil
end)
]==])
put("StarterPlayerScripts", "InventoryClient", "LocalScript", [==[-- Elysium: Ringbearers — hotbar and inventory (client)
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
]==])
put("StarterPlayerScripts", "ControlsClient", "LocalScript", [==[-- Elysium: Ringbearers — touch and gamepad controls (client)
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
	if UI.Overlay.Menu or UI.Overlay.Inventory then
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
		UI.tween(scale, 0.05, { Scale = 0.9 })
		stroke.Color = C.AccentHi
		if onDown then onDown() end
	end)
	b.InputEnded:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then return end
		UI.tween(scale, UI.Motion.Fast, { Scale = 1 }, Enum.EasingStyle.Back)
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
	root.Visible = not UI.Overlay.Inventory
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
	if UI.Overlay.Menu or UI.Overlay.Inventory then return end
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
]==])

local WD = RS:FindFirstChild("WeaponData")
local WA = RS:FindFirstChild("WeaponAnims")
local CS = SSS:FindFirstChild("CombatServer", true)
local CC = SP:FindFirstChild("CombatClient", true)
patch(WD, "WeaponData: Fists", "Fists = {", "}", [==[
	-- Bare hands. Only characters proficient in the fist style can holster
	-- their weapon and fight with these (GameServer checks the proficiency).
	-- Not in Order, so the number keys and the training dummy skip it.
	Fists = {
		WalkSpeed = 17, Chain = 4, TwoHanded = false, NoModel = true, ParryWindow = 0.25,
		Light = { Windup = 0.18, Recovery = 0.14, Damage = 4, Poise = 8, Range = 4.5, Cone = 0.5, Cost = 0, HyperArmor = false,
			Anim = { "Fist1", "Fist2", "Fist3", "FistShove" } },
		Finisher = { Windup = 0.28, Recovery = 0.55, Range = 5, Poise = 14, Knockback = 36, Lift = 14, Stun = 0.55 },
		Heavy = { Windup = 0.45, Recovery = 0.35, Damage = 11, Poise = 22, Range = 5, Cone = 0.6, Cost = 10, HyperArmor = true, Anim = { "FistHeavy" } },
	},

}]==], true)
patch(WA, "WeaponAnims: fist style", "A.Swings.Fist1", "return A", [==[-- FISTS ----------------------------------------------------------------------
-- Bare-knuckle boxing, only for characters proficient in the fist style
-- (GameServer lets them holster their weapon): a high guard with the fists by
-- the chin, jab, cross, lead hook, a two-hand shove finisher and a crouching
-- uppercut for the heavy. Kept in one block so it can be added to a place
-- whose WeaponAnims has other changes.
A.Guard.Fists = { RS = { 45, 0, -12 }, RE = { 115, 0, 0 }, RW = { -10, 0, 0 }, LS = { 55, 0, 12 }, LE = { 110, 0, 0 },
	W = { -6, 15, 0 }, R = { 0, -20, 0 }, LH = { 15, 0, 0 }, RH = { -8, 0, 0 }, LK = { -15, 0, 0 }, RK = { -12, 0, 0 } }
-- out of combat: hands loose at the sides
A.Idle.Fists = { RS = { 4, 0, 6 }, RE = { 18, 0, 0 }, LS = { 4, 0, -6 }, LE = { 18, 0, 0 }, W = { 2, 0, 0 } }
-- 1 lead-hand jab, turning the shoulder in
A.Swings.Fist1 = { lunge = 6,
	wind = { RS = { 45, 0, -12 }, RE = { 115, 0, 0 }, LS = { 42, 0, 10 }, LE = { 125, 0, 0 }, W = { -6, 22, 0 }, LK = { -18, 0, 0 } },
	hit = { RS = { 50, 0, -12 }, RE = { 115, 0, 0 }, LS = { 90, 0, 6 }, LE = { 5, 0, 0 }, W = { -8, -18, 0 }, LH = { 20, 0, 0 }, LK = { -20, 0, 0 } },
	follow = { RS = { 50, 0, -12 }, RE = { 115, 0, 0 }, LS = { 93, 0, 5 }, LE = { 0, 0, 0 }, W = { -9, -22, 0 }, LH = { 20, 0, 0 }, LK = { -20, 0, 0 } } }
-- 2 rear-hand cross, hips turning through
A.Swings.Fist2 = { lunge = 8,
	wind = { RS = { 35, 0, -10 }, RE = { 125, 0, 0 }, LS = { 55, 0, 12 }, LE = { 110, 0, 0 }, W = { -5, 28, 0 }, RK = { -18, 0, 0 } },
	hit = { RS = { 90, 0, -6 }, RE = { 5, 0, 0 }, LS = { 50, 0, 15 }, LE = { 120, 0, 0 }, W = { -12, -32, 0 }, RH = { 20, 0, 0 }, RK = { -22, 0, 0 } },
	follow = { RS = { 94, 0, -5 }, RE = { 0, 0, 0 }, LS = { 50, 0, 15 }, LE = { 120, 0, 0 }, W = { -14, -38, 0 }, RH = { 20, 0, 0 }, RK = { -22, 0, 0 } } }
-- 3 lead hook: the elbow comes up level and the body whips round
A.Swings.Fist3 = { lunge = 6,
	wind = { RS = { 45, 0, -12 }, RE = { 115, 0, 0 }, LS = { 75, 0, -55 }, LE = { 95, 0, 0 }, W = { -4, 32, 0 }, LK = { -22, 0, 0 } },
	hit = { RS = { 50, 0, -12 }, RE = { 115, 0, 0 }, LS = { 85, 0, 20 }, LE = { 90, 0, 0 }, W = { -8, -36, 0 }, LK = { -18, 0, 0 } },
	follow = { RS = { 50, 0, -12 }, RE = { 115, 0, 0 }, LS = { 85, 0, 30 }, LE = { 90, 0, 0 }, W = { -10, -44, 0 }, LK = { -18, 0, 0 } } }
-- 4 finisher: both palms drive into the chest and shove
A.Swings.FistShove = { lunge = 16, finisher = true,
	wind = { RS = { 40, 0, 10 }, RE = { 125, 0, 0 }, RW = { 40, 0, 0 }, LS = { 40, 0, -10 }, LE = { 125, 0, 0 }, W = { 6, 0, 0 }, RK = { -28, 0, 0 }, LK = { -28, 0, 0 } },
	hit = { RS = { 88, 0, 8 }, RE = { 10, 0, 0 }, RW = { 70, 0, 0 }, LS = { 88, 0, -8 }, LE = { 10, 0, 0 }, W = { -18, 0, 0 }, R = { -8, 0, 0 }, RH = { 35, 0, 0 }, RK = { -30, 0, 0 } },
	follow = { RS = { 92, 0, 8 }, RE = { 5, 0, 0 }, RW = { 70, 0, 0 }, LS = { 92, 0, -8 }, LE = { 5, 0, 0 }, W = { -20, 0, 0 }, R = { -9, 0, 0 }, RH = { 35, 0, 0 }, RK = { -30, 0, 0 } } }
-- HEAVY: drop low, then a rising rear uppercut
A.Swings.FistHeavy = { lunge = 10,
	wind = { RS = { 10, 0, -8 }, RE = { 120, 0, 0 }, LS = { 55, 0, 12 }, LE = { 115, 0, 0 }, W = { -14, 30, 0 }, R = { -6, 0, 0 }, RK = { -40, 0, 0 }, LK = { -40, 0, 0 }, RH = { 25, 0, 0 }, LH = { 25, 0, 0 } },
	hit = { RS = { 120, 0, -10 }, RE = { 70, 0, 0 }, LS = { 50, 0, 15 }, LE = { 120, 0, 0 }, W = { 8, -30, 0 }, R = { 4, 0, 0 }, RK = { -5, 0, 0 }, LK = { -10, 0, 0 } },
	follow = { RS = { 130, 0, -10 }, RE = { 60, 0, 0 }, LS = { 50, 0, 15 }, LE = { 120, 0, 0 }, W = { 10, -34, 0 }, R = { 5, 0, 0 }, RK = { -5, 0, 0 }, LK = { -10, 0, 0 } } }

return A]==], true)
if CC and not CC.Source:find("CombatAction", 1, true) then
	CC.Source = CC.Source .. [==[
-- Touch and gamepad controls (ControlsClient) drive the same actions through
-- this BindableEvent: Fire("Light" | "Heavy" | "Feint" | "BlockStart" |
-- "BlockEnd" | "Dodge" | "Sprint").
local actionHook = Instance.new("BindableEvent")
actionHook.Name = "CombatAction"
actionHook.Parent = script
actionHook.Event:Connect(function(action)
	if action == "Light" or action == "Heavy" or action == "Feint" then
		remote:FireServer(action)
	elseif action == "BlockStart" then
		if player.Character then markCombat(player.Character) end
		remote:FireServer("BlockStart")
	elseif action == "BlockEnd" then
		remote:FireServer("BlockEnd")
	elseif action == "Dodge" then
		doDodge()
	elseif action == "Sprint" then
		setSprint(not sprinting)
	end
end)
]==]
	print("Elysium UI: patched CombatClient: CombatAction hook")
end
patch(CS, "CombatServer: bare hands", "NoModel", "	if not (hand and template) then return end", [==[	if WEAPONS[name] and WEAPONS[name].NoModel then
		-- bare hands: nothing to hold
		char:SetAttribute("Weapon", name)
		return
	end
	if not (hand and template) then return end]==], false)
patch(CS, "CombatServer: updateSpeed forward", "local updateSpeed -- defined below", "local function register(char, player)", [==[local updateSpeed -- defined below

local function register(char, player)]==], false)
patch(CS, "CombatServer: updateSpeed", "\nfunction updateSpeed(f)", "local function updateSpeed(f)", "function updateSpeed(f)", false)
patch(CS, "CombatServer: carry slow", "CarrySlow\") or 0))", [==[		f.hum.WalkSpeed = (w and w.WalkSpeed or CFG.WalkSpeed)
			+ ((f.sprinting and f.state == "idle") and CFG.SprintBonus or 0)]==], [==[		f.hum.WalkSpeed = math.max(4, (w and w.WalkSpeed or CFG.WalkSpeed)
			+ ((f.sprinting and f.state == "idle") and CFG.SprintBonus or 0)
			- (f.char:GetAttribute("CarrySlow") or 0)) -- set by GameServer when over the carry limit]==], false)
patch(CS, "CombatServer: carry slow signal", "GetAttributeChangedSignal(\"CarrySlow\")", "	char.AncestryChanged:Connect(function(_, parent)", [==[	char:GetAttributeChangedSignal("CarrySlow"):Connect(function() updateSpeed(f) end)
	char.AncestryChanged:Connect(function(_, parent)]==], false)
patch(CS, "CombatServer: CombatEquip hook", "CombatEquip", [==[	elseif action == "Equip" and typeof(arg) == "string" then
		equip(f, arg)
	end
end)
]==], [==[	elseif action == "Equip" and typeof(arg) == "string" then
		-- with the inventory installed (GameServer), weapons equip through
		-- CombatEquip below so only carried weapons can be held
		if not player:GetAttribute("UsesInventory") then equip(f, arg) end
	end
end)

-- Hook for GameServer's inventory: ServerStorage.CombatEquip:Invoke(character, weaponName)
-- returns true once that character holds the weapon.
local equipHook = game:GetService("ServerStorage"):FindFirstChild("CombatEquip") or Instance.new("BindableFunction")
equipHook.Name = "CombatEquip"
equipHook.OnInvoke = function(char, name)
	local f = fighters[char]
	if not f then return false end
	equip(f, name)
	return f.weapon == name
end
equipHook.Parent = game:GetService("ServerStorage")
]==], false)
print("Elysium UI: done. Press Play to test; File > Save to File As to keep it.")

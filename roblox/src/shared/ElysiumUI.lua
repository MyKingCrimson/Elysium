-- Elysium: Ringbearers — UI design system (shared, client side)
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
	elseif shape == "ring" then
		local band = part(Vector2.new(0.5, 0.56), Vector2.new(0.46, 0.46), c, 0, 99)
		band.BackgroundTransparency = 1
		UI.new("UIAspectRatioConstraint", { Parent = band })
		UI.stroke(band, c, 4)
		local gem = part(Vector2.new(0.5, 0.3), Vector2.new(0.16, 0.16), def.look and def.look.gem or UI.Color.AccentHi, 45)
		UI.new("UIAspectRatioConstraint", { Parent = gem })
	elseif shape == "cloak" then
		part(Vector2.new(0.5, 0.58), Vector2.new(0.5, 0.58), c, 0, 6)
		part(Vector2.new(0.5, 0.3), Vector2.new(0.62, 0.12), c, 0, 4)
		part(Vector2.new(0.5, 0.3), Vector2.new(0.09, 0.09), (def.look and def.look.trim) or UI.Color.Accent, 45)
	elseif shape == "pendant" then
		part(Vector2.new(0.41, 0.36), Vector2.new(0.03, 0.34), UI.Color.Muted, 28)
		part(Vector2.new(0.59, 0.36), Vector2.new(0.03, 0.34), UI.Color.Muted, -28)
		local gem = part(Vector2.new(0.5, 0.62), Vector2.new(0.2, 0.2), c, 45)
		UI.new("UIAspectRatioConstraint", { Parent = gem })
		UI.stroke(gem, UI.Color.Accent, 1)
	elseif shape == "charm" then
		part(Vector2.new(0.5, 0.32), Vector2.new(0.03, 0.32), UI.Color.Muted)
		part(Vector2.new(0.5, 0.62), Vector2.new(0.13, 0.32), c, 12, 8)
	elseif shape == "armor_helmet" then
		part(Vector2.new(0.5, 0.46), Vector2.new(0.5, 0.42), c, 0, 10)
		part(Vector2.new(0.5, 0.62), Vector2.new(0.6, 0.08), (def.look and def.look.trim) or c, 0, 2)
		part(Vector2.new(0.5, 0.5), Vector2.new(0.3, 0.05), UI.Color.Black)
	elseif shape == "armor_chest" then
		part(Vector2.new(0.5, 0.57), Vector2.new(0.48, 0.52), c, 0, 4)
		part(Vector2.new(0.5, 0.33), Vector2.new(0.72, 0.15), c, 0, 5)
		part(Vector2.new(0.5, 0.29), Vector2.new(0.14, 0.1), UI.Color.Panel2, 0, 3)
		part(Vector2.new(0.5, 0.8), Vector2.new(0.5, 0.06), (def.look and def.look.trim) or c)
	elseif shape == "armor_underarmor" then
		part(Vector2.new(0.5, 0.56), Vector2.new(0.42, 0.5), c, 0, 3)
		part(Vector2.new(0.27, 0.46), Vector2.new(0.12, 0.36), c, 22, 3)
		part(Vector2.new(0.73, 0.46), Vector2.new(0.12, 0.36), c, -22, 3)
	elseif shape == "armor_belt" then
		part(Vector2.new(0.5, 0.5), Vector2.new(0.74, 0.14), c, 0, 2)
		local buckle = part(Vector2.new(0.5, 0.5), Vector2.new(0.16, 0.22), UI.Color.Panel2, 0, 2)
		UI.stroke(buckle, (def.look and def.look.trim) or UI.Color.Accent, 2)
	elseif shape == "armor_gloves" then
		part(Vector2.new(0.5, 0.52), Vector2.new(0.32, 0.3), c, 0, 4)
		for i = 0, 3 do part(Vector2.new(0.39 + i * 0.075, 0.33), Vector2.new(0.055, 0.16), c, 0, 3) end
		part(Vector2.new(0.3, 0.5), Vector2.new(0.08, 0.16), c, -30, 3)
		part(Vector2.new(0.5, 0.74), Vector2.new(0.38, 0.12), (def.look and def.look.trim) or c, 0, 2)
	elseif shape == "armor_pants" then
		part(Vector2.new(0.5, 0.28), Vector2.new(0.46, 0.12), (def.look and def.look.trim) or c, 0, 2)
		part(Vector2.new(0.4, 0.58), Vector2.new(0.19, 0.5), c, 4, 2)
		part(Vector2.new(0.6, 0.58), Vector2.new(0.19, 0.5), c, -4, 2)
	elseif shape == "armor_boots" then
		part(Vector2.new(0.44, 0.42), Vector2.new(0.22, 0.42), c, 0, 2)
		part(Vector2.new(0.52, 0.68), Vector2.new(0.42, 0.16), c, 0, 4)
		part(Vector2.new(0.44, 0.24), Vector2.new(0.26, 0.06), (def.look and def.look.trim) or c)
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

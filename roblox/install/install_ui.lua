-- Elysium: Ringbearers — install the menu, HUD and inventory into the open place.
-- Paste into Studio's command bar (View > Command Bar) and press Enter.
-- Creates or replaces ReplicatedStorage.ElysiumUI and ItemData, ServerScriptService.GameServer,
-- StarterPlayerScripts.MenuClient, HUDClient and InventoryClient, and adds the
-- CombatEquip hook to CombatServer once. Does not touch CombatClient or the animations.
local SP = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local parents = { ReplicatedStorage = game:GetService("ReplicatedStorage"), ServerScriptService = game:GetService("ServerScriptService"), StarterPlayerScripts = SP }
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
	local h = cam and cam.ViewportSize.Y or 1080
	return math.clamp(h / 1080, 0.6, 1.6) * (UI.Settings.UIScale or 1)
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
function UI.showTooltip(lines)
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
	UI.moveTooltip()
end
function UI.moveTooltip()
	if not (tip and tip.Visible) then return end
	local m = UserInputService:GetMouseLocation()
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
end
UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then UI.moveTooltip() end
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
		local dist = extent / math.tan(math.rad(10)) * 1.08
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
-- icon:   drawn shape for items without a model: coin | flask | roll | loaf
-- Text comes from the Elysium world database where the item exists there.

local Items = {
	Dagger = {
		name = "Dagger", kind = "weapon", rarity = "common", stack = 1,
		weapon = "Dagger", model = "Dagger", iconYaw = 80,
		caption = "Knife · one hand",
		desc = "A short double-edged blade. Fought close and low, with the off hand checking and a kick to make room.",
	},
	Sword = {
		name = "Arming Sword", kind = "weapon", rarity = "common", stack = 1,
		weapon = "Sword", model = "Sword", iconYaw = 80,
		caption = "Sword · one hand",
		desc = "A plain cross-hilted sword of the Orchard smiths. Cuts from the roof, from below and across, and a pommel strike when the binds close.",
	},
	Spear = {
		name = "Infantry Spear", kind = "weapon", rarity = "common", stack = 1,
		weapon = "Spear", model = "Spear", iconYaw = 80,
		caption = "Spear · two hands",
		desc = "Ash shaft, leaf head, iron butt-spike. Keeps a duel at the length you choose.",
	},
	Greataxe = {
		name = "Dane Axe", kind = "weapon", rarity = "common", stack = 1,
		weapon = "Greataxe", model = "Greataxe", iconYaw = 80,
		caption = "Axe · two hands",
		desc = "A broad bit on a long haft. Slow to start, impossible to ignore once it moves.",
	},

	Bandage = {
		name = "Linen Bandage", kind = "consumable", rarity = "common", stack = 10,
		icon = "roll", iconColor = Color3.fromHex("#e8ddc8"),
		caption = "Consumable",
		desc = "Clean linen from the tavern in Hearthholm. Binds wounds over a few seconds. Breaks if you are struck.",
		use = { heal = 30, over = 3, needIdle = true, cooldown = 4 },
	},
	Ration = {
		name = "Travel Ration", kind = "consumable", rarity = "common", stack = 10,
		icon = "loaf", iconColor = Color3.fromHex("#b98a52"),
		caption = "Consumable",
		desc = "Hard bread and dried apple from the Orchard. Eaten quickly, mends a little.",
		use = { heal = 12, over = 0, needIdle = true, cooldown = 6 },
	},
	PathCoin = {
		name = "Path Coin", kind = "currency", rarity = "uncommon", stack = 99,
		icon = "coin", iconColor = Color3.fromHex("#c9a14a"),
		caption = "Coin",
		desc = "Travelers press coins into the Gilded Path for luck. Pressed in at a shrine, one will mark where you wake. (Shrines are not built yet.)",
	},
	WhaleOil = {
		name = "Dwarf Whale Oil", kind = "material", rarity = "rare", stack = 20,
		icon = "flask", iconColor = Color3.fromHex("#6f8fa6"),
		caption = "Material",
		desc = "Rendered oil, a rare trade good. Burns clean and bright; the dwarves will not say how they come by it.",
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
	KindOrder = { weapon = 1, consumable = 2, material = 3, currency = 4 },
}
]==])
put("ServerScriptService", "GameServer", "Script", [==[-- Elysium: Ringbearers — game flow and inventory (server)
-- Put this Script in ServerScriptService, named "GameServer".
--
-- Game flow: characters do not load on join. The client shows the main menu
-- and sends "Play"; only then does the Ringbearer appear. On death the
-- character reloads after Players.RespawnTime.
--
-- Inventory: a backpack (ItemData.BagSize slots) and a hotbar (ItemData.BarSize,
-- keys 1-9). The server owns the data; clients send requests and get a full
-- "Sync" back. Weapons equip through the combat server's CombatEquip hook,
-- so a player can only hold a weapon they carry. Not saved between sessions
-- yet (no DataStore while the place is unpublished).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items

local function remoteEvent(name)
	local r = ReplicatedStorage:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = ReplicatedStorage
	end
	return r
end
local gameRemote = remoteEvent("GameRemote")
local invRemote = remoteEvent("InventoryRemote")

Players.CharacterAutoLoads = false

---------------------------------------------------------------------------
-- Map hooks: where the menu camera looks, and the named places for the
-- "entering" title cards. Read from the world map if it is in the place.
---------------------------------------------------------------------------
local function findFocus()
	local spawnMarker = workspace:FindFirstChild("HearthholmSpawn", true)
	if spawnMarker and spawnMarker:IsA("BasePart") then return spawnMarker end
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	return spawn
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
-- Inventory data
---------------------------------------------------------------------------
-- inv = { bag = {slot...}, bar = {slot...}, active = hotbar index or 0 }
-- slot = false (empty) or { id = "Sword", count = 1 }
local inventories = {}
local cooldowns = {} -- [player] = { [itemId] = readyAt }

local function newInventory()
	local inv = { bag = {}, bar = {}, active = ITEMS.Starter.active or 0 }
	for i = 1, ITEMS.BagSize do inv.bag[i] = false end
	for i = 1, ITEMS.BarSize do inv.bar[i] = false end
	for i, e in ipairs(ITEMS.Starter.bar) do inv.bar[i] = { id = e[1], count = e[2] } end
	for i, e in ipairs(ITEMS.Starter.bag) do inv.bag[i] = { id = e[1], count = e[2] } end
	return inv
end

local function sync(player, notice)
	local inv = inventories[player]
	if not inv then return end
	invRemote:FireClient(player, "Sync", inv, notice)
end

local function notify(player, text)
	invRemote:FireClient(player, "Notice", text)
end

local function container(inv, name)
	if name == "bag" then return inv.bag end
	if name == "bar" then return inv.bar end
	return nil
end

-- Adds items to the bag, filling stacks first. Returns how many did not fit.
local function addItem(player, id, count)
	local inv = inventories[player]
	local def = DEF[id]
	if not (inv and def) then return count end
	for _, list in ipairs({ inv.bar, inv.bag }) do
		for _, s in ipairs(list) do
			if s and s.id == id and s.count < def.stack then
				local n = math.min(count, def.stack - s.count)
				s.count += n
				count -= n
				if count == 0 then break end
			end
		end
		if count == 0 then break end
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

local function equipActive(player)
	local inv = inventories[player]
	local char = player.Character
	if not (inv and char) then return end
	local s = inv.bar[inv.active]
	local def = s and DEF[s.id]
	if def and def.kind == "weapon" then
		combatEquip(char, def.weapon)
	end
end

---------------------------------------------------------------------------
-- Using items
---------------------------------------------------------------------------
local healing = {} -- [player] = token

local function useItem(player, list, i)
	local inv = inventories[player]
	local s = list[i]
	local def = s and DEF[s.id]
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (def and hum and hum.Health > 0) then return end
	local use = def.use
	if not use then
		if def.kind == "currency" and s.id == "PathCoin" then
			notify(player, "Press it into a Path shrine to mark where you wake.")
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
-- Requests from the client
---------------------------------------------------------------------------
local function validIndex(list, i)
	return typeof(i) == "number" and i == math.floor(i) and i >= 1 and i <= #list
end

local function sortBag(inv)
	local items = {}
	for _, s in ipairs(inv.bag) do
		if s then table.insert(items, s) end
	end
	-- merge stacks of the same item
	local merged, byId = {}, {}
	for _, s in ipairs(items) do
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
	table.sort(merged, function(a, b)
		local da, db = DEF[a.id], DEF[b.id]
		local ka, kb = ITEMS.KindOrder[da.kind] or 9, ITEMS.KindOrder[db.kind] or 9
		if ka ~= kb then return ka < kb end
		return da.name < db.name
	end)
	for i = 1, ITEMS.BagSize do inv.bag[i] = merged[i] or false end
end

invRemote.OnServerEvent:Connect(function(player, action, a, b, c, d)
	local inv = inventories[player]
	if not inv then return end
	if action == "Move" then
		-- a, b = from container, index; c, d = to container, index
		local from, to = container(inv, a), container(inv, c)
		if not (from and to and validIndex(from, b) and validIndex(to, d)) then return end
		if from == to and b == d then return end
		local s, t = from[b], to[d]
		if not s then return end
		local def = DEF[s.id]
		if t and t.id == s.id and def and def.stack > 1 then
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
		sync(player)
		equipActive(player)
	elseif action == "Activate" then
		-- a = hotbar index (keys 1-9 or a click on the hotbar)
		if not validIndex(inv.bar, a) then return end
		local s = inv.bar[a]
		local def = s and DEF[s.id]
		if not def then return end
		if def.kind == "weapon" then
			local char = player.Character
			if char and combatEquip(char, def.weapon) then
				inv.active = a
				sync(player)
			end
		else
			useItem(player, inv.bar, a)
		end
	elseif action == "Use" then
		-- a, b = container, index (right-click in the inventory)
		local list = container(inv, a)
		if not (list and validIndex(list, b)) then return end
		local s = list[b]
		local def = s and DEF[s.id]
		if not def then return end
		if def.kind == "weapon" then
			if list == inv.bag then
				-- move it to the first free hotbar slot (or swap into the active one), then hold it
				local target
				for i, slot in ipairs(inv.bar) do
					if not slot then target = i break end
				end
				target = target or (inv.active > 0 and inv.active or 1)
				list[b], inv.bar[target] = inv.bar[target], s
				inv.active = target
				sync(player)
				equipActive(player)
			else
				if player.Character and combatEquip(player.Character, def.weapon) then
					inv.active = b
					sync(player)
				end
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
-- Players
---------------------------------------------------------------------------
local playing = {}

local function spawnCharacter(player)
	if not player.Parent then return end
	player:LoadCharacter()
end

local function onCharacter(player, char)
	local hum = char:WaitForChild("Humanoid")
	hum.Died:Connect(function()
		healing[player] = nil
		task.wait(Players.RespawnTime)
		if player.Parent and player.Character == char then spawnCharacter(player) end
	end)
	-- the combat server gives every new character its default weapon;
	-- once it has, swap to the weapon held in the hotbar
	task.spawn(function()
		local t0 = os.clock()
		while char.Parent and char:GetAttribute("Weapon") == nil and os.clock() - t0 < 10 do
			task.wait(0.1)
		end
		for _ = 1, 20 do
			if not char.Parent then return end
			local inv = inventories[player]
			local s = inv and inv.bar[inv.active]
			local def = s and DEF[s.id]
			if not (def and def.kind == "weapon") then
				-- holding no weapon slot: point the active slot at the weapon the character has
				for i, slot in ipairs(inv and inv.bar or {}) do
					local sd = slot and DEF[slot.id]
					if sd and sd.weapon == char:GetAttribute("Weapon") then
						inv.active = i
						sync(player)
						break
					end
				end
				return
			end
			if combatEquip(char, def.weapon) then return end
			task.wait(0.25)
		end
	end)
end

local function onPlayer(player)
	player:SetAttribute("UsesInventory", true)
	inventories[player] = newInventory()
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then onCharacter(player, player.Character) end
	if focusPart then
		pcall(function() player.ReplicationFocus = focusPart end)
	end
	sync(player)
end

gameRemote.OnServerEvent:Connect(function(player, action)
	if action == "Play" then
		if playing[player] and player.Character then return end
		playing[player] = true
		pcall(function() player.ReplicationFocus = nil end)
		spawnCharacter(player)
	end
end)

Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end
Players.PlayerRemoving:Connect(function(player)
	inventories[player] = nil
	cooldowns[player] = nil
	healing[player] = nil
	playing[player] = nil
end)

-- For other server scripts (loot, shops, quests): give an item.
local give = ServerStorage:FindFirstChild("GiveItem") or Instance.new("BindableFunction")
give.Name = "GiveItem"
give.OnInvoke = function(player, id, count)
	return addItem(player, id, count or 1)
end
give.Parent = ServerStorage
]==])
put("StarterPlayerScripts", "MenuClient", "LocalScript", [==[-- Elysium: Ringbearers — main menu and pause menu (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "MenuClient".
--
-- On join: a title screen over a slow camera drift around Hearthholm.
-- "Wake" asks the server to spawn the character. In game, M opens the same
-- menu as a pause menu (Resume, Controls, Settings).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local C = UI.Color
local player = Players.LocalPlayer
local gameRemote = ReplicatedStorage:WaitForChild("GameRemote")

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
	Size = UDim2.fromOffset(900, 40),
	TextXAlignment = Enum.TextXAlignment.Center,
	FontFace = UI.Font.BodyItalic,
	TextSize = 20,
	TextColor3 = C.Ink,
	TextTransparency = 1,
	ZIndex = 41,
	Parent = fade,
})

local menu = UI.new("Frame", { Name = "Menu", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = root })

-- left-weighted vignette so the title reads over any scenery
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
		NumberSequenceKeypoint.new(0.7, 0.85),
		NumberSequenceKeypoint.new(1, 0.65),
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
UI.new("UIGradient", {
	Rotation = 90,
	Transparency = NumberSequence.new(1, 0.15),
	Parent = floor,
})

local column = UI.new("Frame", {
	Name = "Column",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 140, 0.5, -10),
	Size = UDim2.fromOffset(560, 640),
	BackgroundTransparency = 1,
	Parent = menu,
})
UI.list(column, 0)

local eyebrow = UI.text("Label", "The Orchard  ·  Aftermath 103", { LayoutOrder = 1, TextColor3 = C.Accent2, Parent = column })
local title = UI.text("Hero", "ELYSIUM", {
	LayoutOrder = 2,
	Size = UDim2.new(1, 0, 0, 112),
	TextSize = 124,
	Parent = column,
})
UI.new("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(C.AccentHi, C.Accent),
	Parent = title,
})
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

local buttons = UI.new("Frame", {
	LayoutOrder = 7,
	BackgroundTransparency = 1,
	Size = UDim2.fromOffset(360, 220),
	Parent = column,
})
UI.list(buttons, 4)

local footer = UI.text("Caption", "Prototype  ·  Milestone 1", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 140, 1, -36),
	Size = UDim2.fromOffset(400, 18),
	Parent = menu,
})
local footerRight = UI.new("Frame", {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -48, 1, -32),
	Size = UDim2.fromOffset(420, 24),
	BackgroundTransparency = 1,
	Parent = menu,
})
UI.list(footerRight, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
UI.keycap("M", { LayoutOrder = 1, Parent = footerRight })
local footerHint = UI.text("Caption", "Menu", { LayoutOrder = 2, Size = UDim2.fromOffset(60, 20), AutomaticSize = Enum.AutomaticSize.X, Parent = footerRight })

---------------------------------------------------------------------------
-- Side panels: Controls and Settings
---------------------------------------------------------------------------
local side = UI.panel({
	Name = "Side",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -120, 0.5, 0),
	Size = UDim2.fromOffset(500, 0),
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

local function controlRow(keys, text, order)
	local row = UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), Parent = side })
	local keyBox = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(150, 26), Parent = row })
	UI.list(keyBox, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	for i, k in ipairs(keys) do
		UI.keycap(k, { LayoutOrder = i, Parent = keyBox })
	end
	UI.text("Small", text, {
		Position = UDim2.fromOffset(160, 0),
		Size = UDim2.new(1, -160, 1, 0),
		TextColor3 = C.Ink,
		Parent = row,
	})
end

local openSide -- name of the open panel

local function showControls()
	clearSide()
	sideHeader("Controls", 1)
	local rows = {
		{ { "LMB" }, "Light combo; the last hit pushes back" },
		{ { "R" }, "Heavy attack, with hyper-armor" },
		{ { "RMB" }, "Feint, early in a light wind-up" },
		{ { "F" }, "Hold to block; tap just before a hit to parry" },
		{ { "Q" }, "Dash in the direction you move" },
		{ { "W", "W" }, "Sprint (or Left Ctrl)" },
		{ { "1", "–", "9" }, "Hotbar: hold a weapon or use an item" },
		{ { "`" }, "Inventory (or B)" },
		{ { "H" }, "Show or hide control hints" },
		{ { "M" }, "This menu" },
	}
	for i, r in ipairs(rows) do controlRow(r[1], r[2], 10 + i) end
	UI.new("Frame", { LayoutOrder = 40, BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 8), Parent = side })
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
end

local function showSettings()
	clearSide()
	sideHeader("Settings", 1)
	UI.choice("Interface size", { { "Small", 0.9 }, { "Normal", 1 }, { "Large", 1.15 } }, UI.Settings.UIScale, function(v)
		UI.setSetting("UIScale", v)
	end, { LayoutOrder = 10, Parent = side })
	UI.choice("Control hints", { { "Show", true }, { "Hide", false } }, UI.Settings.ShowHints, function(v)
		UI.setSetting("ShowHints", v)
	end, { LayoutOrder = 11, Parent = side })
	UI.choice("Menu camera", { { "Drift", true }, { "Still", false } }, UI.Settings.MenuMotion, function(v)
		UI.setSetting("MenuMotion", v)
	end, { LayoutOrder = 12, Parent = side })
	UI.new("Frame", { LayoutOrder = 20, BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 6), Parent = side })
	UI.text("Small", "Settings last for this session.", { LayoutOrder = 21, TextColor3 = C.Muted, Parent = side })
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
	if name == "Controls" then showControls() else showSettings() end
	side.Position = UDim2.new(1, -90, 0.5, 0)
	side.Visible = true
	UI.tween(side, UI.Motion.Base, { Position = UDim2.new(1, -120, 0.5, 0) })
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
-- Open, close, wake
---------------------------------------------------------------------------
local inGame = false
local isOpen = false
local busy = false
local wake, closeMenu -- defined below

-- frees the mouse from shift-lock while the pause menu is up
local modal = UI.new("TextButton", {
	BackgroundTransparency = 1,
	Text = "",
	Size = UDim2.fromOffset(0, 0),
	Modal = false,
	Parent = root,
})

local function setButtons()
	for _, c in ipairs(buttons:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local entries
	if inGame then
		entries = { { "Resume", "resume" }, { "Controls", "Controls" }, { "Settings", "Settings" } }
	else
		entries = { { "Wake", "wake" }, { "Controls", "Controls" }, { "Settings", "Settings" } }
	end
	for i, e in ipairs(entries) do
		local b = UI.button(e[1], nil, { LayoutOrder = i, Parent = buttons }, "menu")
		b.Activated:Connect(function()
			if busy then return end
			if e[2] == "wake" then
				task.spawn(wake)
			elseif e[2] == "resume" then
				closeMenu()
			else
				toggleSide(e[2])
			end
		end)
	end
end

local function animateIn()
	local items = { eyebrow, title, subtitle, quote }
	for i, inst in ipairs(items) do
		inst.TextTransparency = 1
		task.delay(0.08 * i, function()
			UI.tween(inst, UI.Motion.Slow, { TextTransparency = 0 })
		end)
	end
	for i, b in ipairs(buttons:GetChildren()) do
		if b:IsA("GuiObject") then
			local label = b:FindFirstChild("Label")
			if label then
				label.TextTransparency = 1
				label.Position = UDim2.fromOffset(-12, 0)
				task.delay(0.3 + 0.07 * i, function()
					UI.tween(label, UI.Motion.Base, { TextTransparency = 0, Position = UDim2.fromOffset(0, 0) })
				end)
			end
		end
	end
	vignette.BackgroundTransparency = 1
	UI.tween(vignette, UI.Motion.Slow, { BackgroundTransparency = 0 })
end

local function openMenu()
	if isOpen then return end
	isOpen = true
	UI.setOverlay("Menu", true)
	quote.Text = QUOTES[math.random(1, #QUOTES)]
	setButtons()
	menu.Visible = true
	gui.Enabled = true
	modal.Modal = inGame
	footerHint.Text = inGame and "Resume" or "Menu"
	footerRight.Visible = inGame
	animateIn()
end

function closeMenu()
	if not isOpen then return end
	isOpen = false
	openSide = nil
	side.Visible = false
	modal.Modal = false
	menu.Visible = false
	UI.setOverlay("Menu", false)
end

function wake()
	if busy or inGame then return end
	busy = true
	UI.tween(fade, 0.5, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
	task.wait(0.5)
	fadeText.Text = "You wake in the Carriage of Appointment…"
	UI.tween(fadeText, 0.6, { TextTransparency = 0 })
	local spawned = player.Character ~= nil
	local conn = player.CharacterAdded:Connect(function() spawned = true end)
	gameRemote:FireServer("Play")
	local t0 = os.clock()
	task.wait(1.2)
	while not spawned and os.clock() - t0 < 15 do task.wait(0.1) end
	conn:Disconnect()
	if not spawned then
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

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.M and not processed then
		if not inGame or busy then return end
		if isOpen then closeMenu() else
			if UI.anyOverlay("Menu") then return end
			openMenu()
		end
	end
end)

-- If a character already exists (for example, the script was reloaded in a
-- running game), skip the title screen.
if player.Character then
	inGame = true
	menu.Visible = false
else
	startMenuCamera()
	openMenu()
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
	Position = UDim2.new(1, -36, 1, -36),
	Size = UDim2.fromOffset(250, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Parent = root,
})
UI.list(hints, 5, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Right)
for i, h in ipairs({
	{ "LMB", "Combo" }, { "R", "Heavy" }, { "RMB", "Feint" }, { "F", "Block · Parry" },
	{ "Q", "Dash" }, { "Ctrl", "Sprint" }, { "`", "Inventory" }, { "M", "Menu" }, { "H", "Hide hints" },
}) do
	local row = UI.new("Frame", { LayoutOrder = i, BackgroundTransparency = 1, Size = UDim2.fromOffset(250, 20), Parent = hints })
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
	hints.Visible = UI.Settings.ShowHints
end
applyHints()
UI.SettingsChanged:Connect(function(key)
	if key == "ShowHints" then applyHints() end
end)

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
RunService.RenderStepped:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	root.Visible = hum ~= nil and not UI.Overlay.Menu
	if not hum then return end

	local hp, maxHp = hum.Health, math.max(1, hum.MaxHealth)
	hpBar.set(hp / maxHp)
	hpValue.Text = ("%d / %d"):format(math.ceil(hp), maxHp)
	local p, mp = char:GetAttribute("Poise") or 0, char:GetAttribute("MaxPoise") or 100
	local r, mr = char:GetAttribute("Resolve") or 0, char:GetAttribute("MaxResolve") or 100
	poiseBar.set(p / math.max(1, mp))
	poiseValue.Text = tostring(p)
	resBar.set(r / math.max(1, mr))
	resValue.Text = tostring(r)

	local state = char:GetAttribute("CombatState") or "idle"
	if state == "idle" or state == "windup" or state == "recovery" then
		stateLabel.Text = ""
	else
		stateLabel.Text = string.upper(state)
		stateLabel.TextColor3 = STATE_COLORS[state] or C.Ink
	end

	local weapon = char:GetAttribute("Weapon")
	local wdef = weapon and ITEMS.Items[weapon]
	weaponLabel.Text = string.upper(wdef and wdef.name or "Ringbearer")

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
-- Inventory: ` (backquote) or B. Drag items between the pack and the hotbar,
-- right-click to use or hold, Sort tidies the pack. The server owns the data
-- (GameServer); this script only draws it and sends requests.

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

local function tooltipFor(s, container)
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
	})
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
	local color = held and C.Accent or (entry.hovered and C.LineHi or C.Line)
	entry.stroke.Color = color
	entry.stroke.Thickness = held and 2 or 1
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

-- footer hints
local foot = UI.new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 32, 1, -20),
	Size = UDim2.new(1, -64, 0, 22),
	BackgroundTransparency = 1,
	Parent = panel,
})
UI.list(foot, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
local order = 0
for _, h in ipairs({ { "LMB", "Drag to move" }, { "RMB", "Use or hold" }, { "1-9", "Hotbar" }, { "`", "Close" } }) do
	order += 1
	UI.keycap(h[1], { LayoutOrder = order, Parent = foot })
	order += 1
	UI.text("Caption", h[2], { LayoutOrder = order, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), Parent = foot })
	order += 1
	UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.fromOffset(10, 1), Parent = foot })
end

local blur = Instance.new("BlurEffect")
blur.Name = "ElysiumInventoryBlur"
blur.Size = 0
blur.Enabled = false
blur.Parent = Lighting

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local lastHeldId
local function renderHeld()
	local s = inv and inv.bar[inv.active]
	local def = s and DEF[s.id]
	local id = def and def.kind == "weapon" and s.id or nil
	if id == lastHeldId then return end
	lastHeldId = id
	heldIcon:ClearAllChildren()
	for _, c in ipairs(heldStats:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	if not id then
		heldTitle.Text = "Empty hands"
		heldCaption.Text = ""
		return
	end
	UI.itemIcon(def, heldIcon)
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
	renderHeld()
	-- name of the held item flashes above the hotbar when it changes
	if lastActive ~= nil and inv.active ~= lastActive then
		local s = inv.bar[inv.active]
		local def = s and DEF[s.id]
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
	else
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
		-- a plain click on the HUD hotbar holds or uses that slot
		if not invOpen and e.container == "bar" and not dragging then
			remote:FireServer("Activate", e.index)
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
	if processed then return end
	if UI.Overlay.Menu then return end
	if input.KeyCode == Enum.KeyCode.Backquote or input.KeyCode == Enum.KeyCode.B then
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

-- the menu closes the inventory; the HUD hotbar hides with the menu or without a character
UI.OverlayChanged:Connect(function(name, open)
	if name == "Menu" and open then setOpen(false) end
end)
game:GetService("RunService").RenderStepped:Connect(function()
	hudRoot.Visible = player.Character ~= nil and not UI.Overlay.Menu
end)
player.CharacterRemoving:Connect(function() setOpen(false) end)
]==])

local combat = game:GetService("ServerScriptService"):FindFirstChild("CombatServer", true)
if not combat then
	warn("Elysium UI: CombatServer not found; weapons will not equip from the hotbar")
elseif combat.Source:find("CombatEquip", 1, true) then
	print("Elysium UI: CombatServer already has the CombatEquip hook")
else
	local s = combat.Source
	local i, j = s:find([==[	elseif action == "Equip" and typeof(arg) == "string" then
		equip(f, arg)
	end
end)
]==], 1, true)
	if i then
		combat.Source = s:sub(1, i - 1) .. [==[	elseif action == "Equip" and typeof(arg) == "string" then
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
]==] .. s:sub(j + 1)
		print("Elysium UI: added the CombatEquip hook to CombatServer")
	else
		warn("Elysium UI: could not find the Equip handler in CombatServer; hook not added")
	end
end

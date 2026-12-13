-- Elysium: Ringbearers — the interface theme (shared, client side)
-- Put this ModuleScript in ReplicatedStorage, named "ElysiumUI".
--
-- This is the one Theme module the Elysium Game design system asks for
-- ("Building it in Roblox"): every colour, size, font and duration of the
-- interface lives here, and every interface script reads from it.
--
--   Sunless (UI.Color)  the game: the HUD and every menu.
--   Vellum  (UI.Vellum) paper: books, scrolls, letters, the atlas.
--
-- The five rules, in short: ink and vellum first; wine is the house and the
-- thing selected, alarm is trouble, gold is hope and is earned; borders, not
-- shadows; silence is a feature. No gradients, glows, bevels or rounded cards.
--
-- Usage:  local UI = require(ReplicatedStorage.ElysiumUI)
--         local root = UI.screen("Inventory", 20)
--         local panel = UI.panel({ Size = UDim2.fromOffset(760, 600), Parent = root })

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

-- Sunless. Names follow the design system's tokens (bg -> Bg, surface-2 ->
-- Surface2, ink-soft -> InkSoft ...).
UI.Color = {
	Bg = hex("#14110F"), -- the ground of a menu
	Surface = hex("#1B1714"), -- raised areas: panels, cards
	Surface2 = hex("#221D19"), -- recessed areas: slot wells, bar tracks, previews
	Ink = hex("#E9E3D9"), -- text
	InkSoft = hex("#A79F94"), -- secondary lines
	InkFaint = hex("#8F877D"), -- small tracked-caps labels only
	Rule = hex("#2F2822"), -- hairline borders
	RuleSoft = hex("#241F1A"),
	Wine = hex("#C4605A"), -- the house: current tab, selected slot, focus
	WineSoft = hex("#A8514C"), -- hover borders, ornament
	WineOnSurface = hex("#E9E3D9"), -- small wine text on a raised ground (ink in Sunless)
	Alarm = hex("#D9934A"), -- trouble, and nothing else
	Gold = hex("#C2A059"), -- hope. Rule 3: gold is earned
	OnWine = hex("#14110F"), -- text on a wine fill
	OnAlarm = hex("#14110F"), -- text on an alarm fill
	FocusRing = hex("#C4605A"),
	Verdigris = hex("#7FB09A"),
	Tide = hex("#8FB0D6"),
	Health = hex("#C4605A"), -- wine
	Stamina = hex("#7FB09A"), -- verdigris
	Mana = hex("#8FB0D6"), -- tide
	HudPlate = hex("#14110F"), -- with UI.Alpha.HudPlate
	WorldHalo = hex("#14110F"), -- 1px stroke round text drawn on the world
	Scrim = hex("#000000"),
	Abyss = hex("#050404"),
	Fog = hex("#4D463F"),
	Wax = hex("#8F3C3C"),
}
-- BackgroundTransparency for the tokens that carry an alpha.
UI.Alpha = { Wash = 0.9, HudPlate = 0.1, Scrim = 0.53 }

-- Vellum: read this table instead of UI.Color for one sheet and its children.
UI.Vellum = {
	Bg = hex("#EFEDE7"), Surface = hex("#F8F6F2"), Surface2 = hex("#E7E3DA"),
	Ink = hex("#1A1614"), InkSoft = hex("#55504B"), InkFaint = hex("#69625B"),
	Rule = hex("#D8D3C9"), RuleSoft = hex("#E4DFD6"),
	Wine = hex("#5E1F1F"), WineSoft = hex("#8A3A3A"), WineOnSurface = hex("#5E1F1F"),
	Alarm = hex("#8C4A12"), Gold = hex("#8A6D33"),
	OnWine = hex("#F8F6F2"), OnAlarm = hex("#F8F6F2"), FocusRing = hex("#5E1F1F"),
	Verdigris = hex("#2F6652"), Tide = hex("#2F4F7A"),
	Health = hex("#5E1F1F"), Stamina = hex("#2F6652"), Mana = hex("#2F4F7A"),
	Wax = hex("#5E1F1F"),
}

-- The game's own resources keep their names and take the system's fills:
-- Health is health (wine), Poise is stamina (verdigris), Resolve is mana (tide).
UI.Color.Poise = UI.Color.Stamina
UI.Color.Resolve = UI.Color.Mana

-- Names from the first interface (before the design system), kept so older
-- scripts keep working. New code uses the names above.
do
	local C = UI.Color
	C.Panel = C.Surface
	C.Panel2 = C.Surface2
	C.Muted = C.InkSoft
	C.Line = C.Rule
	C.LineHi = C.WineSoft
	C.Accent = C.Wine
	C.AccentHi = C.Wine
	C.Accent2 = C.Verdigris
	C.Black = C.Bg
	C.Danger = C.Alarm
	C.Parry = C.Ink
	C.Stagger = C.Alarm
	C.HealthChip = C.Ink
end

-- The six grades, in their fixed order. A grade is never shown by colour
-- alone: it always carries its word or its wedge count (UI.grade).
UI.GradeOrder = { "poor", "common", "fine", "superior", "masterwork", "mythic" }
UI.Grade = {
	poor = { name = "Poor", pips = 1, color = hex("#8F877D") },
	common = { name = "Common", pips = 2, color = hex("#E9E3D9") },
	fine = { name = "Fine", pips = 3, color = hex("#7FB09A") },
	superior = { name = "Superior", pips = 4, color = hex("#8FB0D6") },
	masterwork = { name = "Masterwork", pips = 5, color = hex("#D9837B") },
	mythic = { name = "Mythic", pips = 6, color = hex("#C2A059") },
}
-- Item data written before the six grades used five rarity words. They are
-- the same scale now: uncommon is Fine, rare is Superior, legendary is
-- Masterwork, unique (and iconic) is Mythic.
local GRADE_ALIAS = { uncommon = "fine", rare = "superior", legendary = "masterwork", unique = "mythic", iconic = "mythic" }
function UI.gradeKey(word)
	if type(word) ~= "string" then return "common" end
	local k = string.lower(word)
	k = GRADE_ALIAS[k] or k
	return UI.Grade[k] and k or "common"
end
UI.Rarity = setmetatable({}, {
	__index = function(_, word)
		if type(word) ~= "string" then return nil end
		local k = string.lower(word)
		k = GRADE_ALIAS[k] or k
		return UI.Grade[k]
	end,
})

-- Fonts. Roblox cannot load the system's font files; it has its own
-- catalogue. FontFamily holds the wanted family where the catalogue has it and
-- the system's named fallback where it does not (never a mix of the two).
UI.FontFamily = {
	Display = "rbxasset://fonts/families/RomanAntique.json", -- wanted: Cinzel
	Body = "rbxasset://fonts/families/Merriweather.json", -- wanted: Gelasio
	Hand = "rbxasset://fonts/families/Fondamento.json", -- wanted: IM Fell English
	UI = "rbxasset://fonts/families/BuilderSans.json",
}
local function face(family, weight, style)
	local ok, f = pcall(Font.new, UI.FontFamily[family], weight or Enum.FontWeight.Regular, style or Enum.FontStyle.Normal)
	if ok then return f end
	return Font.fromEnum(Enum.Font.SourceSans)
end
UI.Font = {
	Display = face("Display", Enum.FontWeight.Medium),
	DisplayBold = face("Display", Enum.FontWeight.SemiBold),
	Body = face("Body", Enum.FontWeight.Regular),
	BodyItalic = face("Body", Enum.FontWeight.Regular, Enum.FontStyle.Italic),
	BodyBold = face("Body", Enum.FontWeight.SemiBold),
	Label = face("UI", Enum.FontWeight.Regular),
	LabelBold = face("UI", Enum.FontWeight.SemiBold),
	Hand = face("Hand", Enum.FontWeight.Regular),
	HandItalic = face("Hand", Enum.FontWeight.Regular, Enum.FontStyle.Italic),
}

-- Type styles (px at 1920x1080). caps: the style sets its text in capitals;
-- track: thin spaces between characters stand in for letter spacing.
UI.Type = {
	-- the design system's styles
	RegionTitle = { font = "DisplayBold", size = 44, caps = true, track = true, color = "Ink" },
	WindowTitle = { font = "DisplayBold", size = 21, caps = true, color = "Ink" },
	CardTitle = { font = "Display", size = 16, color = "Ink" },
	Judgement = { font = "DisplayBold", size = 28, caps = true, color = "Ink" },
	Damage = { font = "DisplayBold", size = 22, color = "Ink" },
	Prose = { font = "Body", size = 17, color = "Ink" },
	Lede = { font = "BodyItalic", size = 17, color = "InkSoft" },
	Small = { font = "Body", size = 14, color = "InkSoft" },
	Eyebrow = { font = "Label", size = 11, caps = true, track = true, color = "InkFaint" },
	TabLabel = { font = "LabelBold", size = 11, caps = true, color = "InkSoft" },
	HudLabel = { font = "LabelBold", size = 10, caps = true, color = "InkSoft" },
	HudValue = { font = "LabelBold", size = 11, color = "Ink" },
	Flag = { font = "Label", size = 10, caps = true, color = "InkFaint" },
	Table = { font = "Label", size = 14, color = "Ink" },
	Document = { font = "Hand", size = 19, color = "Ink" },
	Signature = { font = "HandItalic", size = 22, color = "Ink" },
	-- names from the first interface, mapped onto the styles above
	Hero = { font = "DisplayBold", size = 88, caps = true, track = true, color = "Ink" },
	Title = { font = "DisplayBold", size = 21, caps = true, color = "Ink" },
	Heading = { font = "Display", size = 21, color = "Ink" },
	Subheading = { font = "Display", size = 17, color = "Ink" },
	Body = { font = "Body", size = 15, color = "Ink" },
	Label = { font = "LabelBold", size = 11, caps = true, color = "InkSoft" },
	Caption = { font = "Label", size = 11, caps = true, color = "InkFaint" },
	Number = { font = "LabelBold", size = 13, color = "Ink" },
}

-- Space and layout
UI.Space = { xs = 4, s = 8, m = 12, l = 16, xl = 22, xxl = 34, [4] = 4, [8] = 8, [12] = 12, [16] = 16, [22] = 22, [26] = 26, [34] = 34 }
UI.Radius = 3 -- radius-sm: buttons, inputs, key caps
UI.RadiusXS = 2 -- radius-xs: slots, chips, tabs, flags
UI.Size = { PanelNarrow = 360, PanelWide = 760, Slot = 56, SlotSmall = 40, BarHeight = 10, HudMargin = 22, TapMin = 44 }

-- Four durations and one curve (fast out, slow to rest, no overshoot).
UI.Motion = {
	State = 0.12, -- hover, press, a bar changing, a slot filling
	Panel = 0.22, -- a panel, tooltip, toast or dialogue arriving or leaving
	Travel = 0.42, -- the map flying to a place, the preview camera settling
	Reveal = 0.9, -- a grade revealed, a level gained, a region named. Once.
	Ease = Enum.EasingStyle.Cubic,
}
UI.Motion.Fast = UI.Motion.State
UI.Motion.Base = UI.Motion.Panel
UI.Motion.Slow = UI.Motion.Reveal

-- Uploaded ornament (white on transparent, tinted with ImageColor3) and the
-- seal (its own inks, never tinted). An empty id draws nothing, or a plain
-- stand-in where the mark carries meaning (the grade pips).
UI.Image = {
	Pip = "", -- the single wedge, AS: counts a grade
	WedgeRule = "", -- divides major movements
	Tailpiece = "", -- closes a record
	Frieze = "", -- edges the most important panel on screen
	Corner = "", -- frames an epigraph or title block
	Bullet = "",
	Seal = "", -- vvh-seal-dark: loading and title screens
	SealFoil = "", -- vvh-seal-foil-dark: the title screen alone
	SealMark = "", -- vvh-seal-mark-dark: the small mark in a menu corner
}
UI.ImageAspect = { Pip = 0.5, WedgeRule = 12, Tailpiece = 4, Frieze = 16, Corner = 1, Bullet = 1, Seal = 1, SealFoil = 1, SealMark = 1 }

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

-- Keyboard and gamepad focus: a solid 2px ring, 2px off the control.
local selectionRing = Instance.new("Frame")
selectionRing.Name = "ElysiumSelection"
selectionRing.BackgroundTransparency = 1
selectionRing.Size = UDim2.new(1, 8, 1, 8)
selectionRing.Position = UDim2.fromOffset(-4, -4)
do
	local st = Instance.new("UIStroke")
	st.Color = UI.Color.FocusRing
	st.Thickness = 2
	st.Parent = selectionRing
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 2)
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

local function apply(inst, props)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then inst[k] = v end
	end
	if props and props.Parent then inst.Parent = props.Parent end
	return inst
end

-- Reduced motion: every interface duration is zero.
UI.Settings.ReducedMotion = UI.Settings.ReducedMotion or false
function UI.dur(t)
	return UI.Settings.ReducedMotion and 0 or t
end

-- One curve for everything. The style and direction arguments are accepted
-- for older callers and ignored: nothing in the interface overshoots.
function UI.tween(inst, time, props, _style, _direction)
	local t = TweenService:Create(inst, TweenInfo.new(UI.dur(time), UI.Motion.Ease, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end
-- A bar's fill moves linearly.
function UI.tweenLinear(inst, time, props)
	local t = TweenService:Create(inst, TweenInfo.new(UI.dur(time), Enum.EasingStyle.Linear), props)
	t:Play()
	return t
end

function UI.corner(parent, r)
	return UI.new("UICorner", { CornerRadius = UDim.new(0, math.min(r or UI.Radius, UI.Radius)), Parent = parent })
end

function UI.stroke(parent, color, thickness, transparency)
	return UI.new("UIStroke", {
		Color = color or UI.Color.Rule,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

-- The 1px halo round text drawn straight on the world (no plate behind it).
function UI.halo(label)
	return UI.new("UIStroke", {
		Color = UI.Color.WorldHalo,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Parent = label,
	})
end

-- A wash: the accent at a tenth, as the ground of a hover or selected row.
function UI.wash(frame, color)
	frame.BackgroundColor3 = color or UI.Color.Wine
	frame.BackgroundTransparency = UI.Alpha.Wash
	return frame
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

-- Tracked capitals: thin spaces between characters (a TextLabel has no
-- letter spacing). Used where tracking matters most.
function UI.track(s)
	local out = {}
	for _, c in utf8.codes(s) do
		table.insert(out, utf8.char(c))
	end
	return table.concat(out, "\u{2009}")
end

-- An uploaded ornament or the seal. Returns nil while the image has no id.
function UI.image(key, props, tint)
	local id = UI.Image[key]
	if not id or id == "" then return nil end
	local img = UI.new("ImageLabel", {
		Name = key,
		BackgroundTransparency = 1,
		Image = id,
		ScaleType = Enum.ScaleType.Fit,
		ImageColor3 = (string.sub(key, 1, 4) == "Seal") and Color3.new(1, 1, 1) or (tint or UI.Color.WineSoft),
	})
	return apply(img, props)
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
-- kind: any key of UI.Type (RegionTitle, WindowTitle, CardTitle, Prose, Lede,
-- Small, Eyebrow, TabLabel, HudLabel, HudValue, Flag, Table, Document, ...).
-- Labels are written in sentence case; the style sets its own capitals.
function UI.styleText(kind, text)
	local t = UI.Type[kind] or UI.Type.Body
	text = text or ""
	if t.caps and not string.find(text, "<", 1, true) then
		text = string.upper(text)
		if t.track then text = UI.track(text) end
	end
	return text
end
function UI.text(kind, text, props)
	local t = UI.Type[kind] or UI.Type.Body
	local label = UI.new("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = UI.Font[t.font],
		TextSize = t.size,
		TextColor3 = UI.Color[t.color] or UI.Color.Ink,
		Text = UI.styleText(kind, text),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		RichText = true,
		Size = UDim2.new(1, 0, 0, math.ceil(t.size * 1.35)),
	})
	return apply(label, props)
end

---------------------------------------------------------------------------
-- Surfaces
---------------------------------------------------------------------------
-- A Panel: a bordered surface sheet on the world. A 1px rule border, no
-- shadow, no blur behind it, no rounded corners.
--   opts.raised  a recessed well (surface-2) instead of a sheet
--   opts.plate   the ground behind anything that sits over the 3D world
--   opts.frieze  the frieze along the top edge: one panel on screen at most
function UI.panel(props, opts)
	opts = opts or {}
	local p = UI.new("Frame", {
		BackgroundColor3 = opts.plate and UI.Color.HudPlate or (opts.raised and UI.Color.Surface2 or UI.Color.Surface),
		BackgroundTransparency = opts.plate and UI.Alpha.HudPlate or (opts.transparency or 0),
		BorderSizePixel = 0,
	})
	UI.stroke(p, UI.Color.Rule)
	if opts.frieze then
		UI.image("Frieze", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 6),
			Size = UDim2.new(1, -32, 0, 10),
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(160, 10),
			ZIndex = 2,
			Parent = p,
		})
	end
	return apply(p, props)
end

-- The 2px wine rule along the top of a tooltip, toast or dialogue.
function UI.topRule(parent, color)
	return UI.new("Frame", {
		Name = "TopRule",
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = color or UI.Color.Wine,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = parent,
	})
end

-- A hairline rule. opts.wedge sets the wedge rule in its middle (it divides
-- major movements: under a region title, between the acts of a quest).
function UI.divider(props, opts)
	opts = opts or {}
	local d = UI.new("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 9),
	})
	UI.new("Frame", {
		Name = "Line",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = opts.color or UI.Color.Rule,
		BorderSizePixel = 0,
		Parent = d,
	})
	if opts.wedge then
		UI.image("WedgeRule", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(120, 10),
			BackgroundColor3 = UI.Color.Surface,
			Parent = d,
		}, opts.gold and UI.Color.Gold or nil)
	end
	return apply(d, props)
end

-- A key cap: the key's name in a small bordered box.
function UI.keycap(key, props)
	local k = UI.new("TextLabel", {
		BackgroundColor3 = UI.Color.Surface2,
		BorderSizePixel = 0,
		FontFace = UI.Font.LabelBold,
		TextSize = 11,
		TextColor3 = UI.Color.Ink,
		Text = string.upper(key),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(20, 20),
	})
	UI.corner(k, UI.Radius)
	UI.stroke(k, UI.Color.Rule)
	UI.padding(k, 0, 5)
	return apply(k, props)
end

---------------------------------------------------------------------------
-- Button
--   variant "primary": on-wine text on a wine fill. One per panel at most.
--   variant "ghost":   the quiet button: no fill, a rule border.
--   variant "menu":    a large title-screen entry in the display face.
-- Hover changes colour or border, never size. Labels are written in
-- sentence case; the button sets them in capitals itself.
---------------------------------------------------------------------------
function UI.button(text, onClick, props, variant)
	variant = variant or "ghost"
	local menu = variant == "menu"
	local primary = variant == "primary"
	local C = UI.Color
	local b = UI.new("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = C.Wine,
		BackgroundTransparency = primary and 0 or 1,
		BorderSizePixel = 0,
		Text = "",
		Size = menu and UDim2.fromOffset(340, 48) or UDim2.fromOffset(180, 38),
	})
	local label = UI.new("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		FontFace = menu and UI.Font.Display or UI.Font.LabelBold,
		TextSize = menu and 24 or 12,
		TextColor3 = primary and C.OnWine or C.Ink,
		Text = string.upper(text),
		TextXAlignment = menu and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center,
		Parent = b,
	})
	local stroke
	if not menu then
		UI.corner(b, UI.Radius)
		stroke = UI.stroke(b, primary and C.Wine or C.Rule)
	end
	local hovered = false
	local function paint()
		local f = UI.Motion.State
		if not b.Active then
			label.TextColor3 = C.InkFaint
			b.BackgroundColor3 = C.Surface2
			b.BackgroundTransparency = menu and 1 or 0
			if stroke then stroke.Color = C.Rule end
			return
		end
		if menu then
			UI.tween(label, f, { TextColor3 = hovered and C.Wine or C.Ink })
		elseif primary then
			b.BackgroundTransparency = 0
			UI.tween(b, f, { BackgroundColor3 = hovered and C.Wine:Lerp(C.Ink, 0.18) or C.Wine })
			label.TextColor3 = C.OnWine
			stroke.Color = C.Wine
		else
			b.BackgroundColor3 = C.Wine
			UI.tween(b, f, { BackgroundTransparency = hovered and UI.Alpha.Wash or 1 })
			UI.tween(stroke, f, { Color = hovered and C.WineSoft or C.Rule })
			label.TextColor3 = C.Ink
		end
	end
	b.MouseEnter:Connect(function() hovered = true paint() end)
	b.MouseLeave:Connect(function() hovered = false paint() end)
	UI.selectable(b)
	b.SelectionGained:Connect(function() hovered = true paint() end)
	b.SelectionLost:Connect(function() hovered = false paint() end)
	-- a disabled button keeps its shape and drops to ink-faint on surface-2;
	-- the caller states the reason in words beside it
	b:GetPropertyChangedSignal("Active"):Connect(paint)
	if onClick then b.Activated:Connect(onClick) end
	return apply(b, props), label
end

-- Tabs and toggles: a row of choices. The current one is wine-wash with a
-- wine-soft border. choices = { {text, value}, ... }
local function tabButton(text, parent)
	local btn = UI.new("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = UI.Color.Wine,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = UI.Font.LabelBold,
		TextSize = 11,
		TextColor3 = UI.Color.InkSoft,
		Text = string.upper(text),
		Parent = parent,
	})
	UI.corner(btn, UI.RadiusXS)
	local stroke = UI.stroke(btn, UI.Color.Rule)
	UI.selectable(btn)
	local function set(on)
		btn.BackgroundTransparency = on and UI.Alpha.Wash or 1
		stroke.Color = on and UI.Color.WineSoft or UI.Color.Rule
		btn.TextColor3 = on and UI.Color.WineOnSurface or UI.Color.InkSoft
	end
	return btn, set
end
UI.tabButton = tabButton

function UI.choice(labelText, choices, current, onChange, props)
	local row = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34) })
	UI.text("Label", labelText, { Size = UDim2.new(0.45, 0, 1, 0), Parent = row })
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
		for _, entry in ipairs(buttons) do entry.set(entry.value == value) end
	end
	for i, c in ipairs(choices) do
		local btn, setOn = tabButton(c[1], box)
		btn.LayoutOrder = i
		btn.Size = UDim2.new(1 / #choices, -4, 1, 0)
		btn.Activated:Connect(function()
			set(c[2])
			if onChange then onChange(c[2]) end
		end)
		table.insert(buttons, { set = setOn, value = c[2] })
	end
	set(current)
	return apply(row, props), set
end

---------------------------------------------------------------------------
-- Bars: a flat fill on a surface-2 track. No gloss, no gradient, no ticks.
-- The fill moves linearly; damage leaves a paler ghost of the lost section
-- for 400 ms, healing has none.
---------------------------------------------------------------------------
function UI.bar(color, height, props)
	local back = UI.new("Frame", {
		BackgroundColor3 = UI.Color.Surface2,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, height or UI.Size.BarHeight),
		ClipsDescendants = true,
	})
	local ghost = UI.new("Frame", {
		Name = "Ghost",
		BackgroundColor3 = (color or UI.Color.Health):Lerp(UI.Color.Ink, 0.55),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = back,
	})
	local fill = UI.new("Frame", {
		Name = "Fill",
		BackgroundColor3 = color or UI.Color.Health,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = back,
	})
	local last = 1
	local token = 0
	local obj = { frame = back, fill = fill }
	function obj.set(frac)
		frac = math.clamp(frac, 0, 1)
		if math.abs(frac - last) < 0.0005 then return end
		UI.tweenLinear(fill, UI.Motion.State, { Size = UDim2.fromScale(frac, 1) })
		token += 1
		local mine = token
		if frac < last then
			task.delay(0.4, function()
				if token == mine then ghost.Size = UDim2.fromScale(frac, 1) end
			end)
		else
			ghost.Size = UDim2.fromScale(frac, 1)
		end
		last = frac
	end
	return apply(back, props) and obj
end

---------------------------------------------------------------------------
-- Grade: one to six wedges and the grade's word. Never colour alone.
--   UI.grade("fine", props)                 wedges and the word
--   UI.grade("fine", props, { pips = true }) wedges alone (inside a slot)
--   UI.grade("fine", props, { reveal = true }) the wedges count up one at a
--     time, then the word appears. For a finished craft, once.
---------------------------------------------------------------------------
function UI.pips(count, color, parent, size)
	size = size or 9
	local holder = UI.new("Frame", {
		Name = "Pips",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(count * math.ceil(size * 0.5) + (count - 1) * 2, size),
		Parent = parent,
	})
	UI.list(holder, 2, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local list = {}
	local hasImage = UI.Image.Pip ~= ""
	for i = 1, count do
		local pip
		if hasImage then
			pip = UI.new("ImageLabel", {
				BackgroundTransparency = 1, Image = UI.Image.Pip, ImageColor3 = color,
				ScaleType = Enum.ScaleType.Fit,
			})
		else
			-- stand-in until the wedge is uploaded: a plain upright stroke
			pip = UI.new("Frame", { BackgroundColor3 = color, BorderSizePixel = 0 })
		end
		pip.Name = "Pip" .. i
		pip.LayoutOrder = i
		pip.Size = UDim2.fromOffset(math.ceil(size * 0.5), size)
		pip.Parent = holder
		list[i] = pip
	end
	return holder, list
end

function UI.grade(word, props, opts)
	opts = opts or {}
	local key = UI.gradeKey(word)
	local g = UI.Grade[key]
	local row = UI.new("Frame", {
		Name = "Grade",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 14),
	})
	UI.list(row, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local _, pips = UI.pips(g.pips, g.color, row, opts.size or 9)
	local label
	if not opts.pips then
		label = UI.text("Flag", g.name, {
			LayoutOrder = 2,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 14),
			TextColor3 = g.color,
			Parent = row,
		})
	else
		row.Size = UDim2.fromOffset(g.pips * 7, opts.size or 9)
	end
	if opts.reveal and not UI.Settings.ReducedMotion then
		local step = UI.Motion.Reveal / (g.pips + 2)
		for _, p in ipairs(pips) do
			if p:IsA("ImageLabel") then p.ImageTransparency = 1 else p.BackgroundTransparency = 1 end
		end
		if label then label.TextTransparency = 1 end
		task.spawn(function()
			for _, p in ipairs(pips) do
				task.wait(step)
				if p:IsA("ImageLabel") then p.ImageTransparency = 0 else p.BackgroundTransparency = 0 end
			end
			task.wait(step)
			if label then UI.tween(label, UI.Motion.Panel, { TextTransparency = 0 }) end
		end)
	end
	return apply(row, props), g
end

-- The border of a slot by grade: plain for Poor and Common, the grade's
-- colour from Fine upward, so better things stand out.
function UI.gradeBorder(word)
	local key = UI.gradeKey(word)
	if key == "poor" or key == "common" then return UI.Color.Rule end
	return UI.Grade[key].color
end

---------------------------------------------------------------------------
-- Tooltip: the at-a-glance box. A surface sheet with a 2px wine top rule
-- (never recoloured by grade), following the cursor or sitting beside the
-- selected slot.
-- lines = { caption= (eyebrow: kind and material), title=, grade=, body=,
--           stats={ {label, value, delta?} }, req=, reqUnmet=, lore=, hint= }
---------------------------------------------------------------------------
local tipRoot, tip, tipBody
local function buildTip()
	tipRoot = UI.screen("ElysiumTooltip", 100)
	tip = UI.panel({
		Name = "Tooltip",
		Size = UDim2.fromOffset(280, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		ZIndex = 50,
		Parent = tipRoot,
	})
	UI.topRule(tip)
	tipBody = UI.new("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = tip,
	})
	UI.padding(tipBody, 12, 14)
	UI.list(tipBody, 4)
end
local tipAnchor
function UI.showTooltip(lines, anchor)
	if not tip then buildTip() end
	for _, c in ipairs(tipBody:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local order = 0
	local function add(inst)
		order += 1
		inst.LayoutOrder = order
		inst.Parent = tipBody
		return inst
	end
	if lines.caption then add(UI.text("Eyebrow", lines.caption)) end
	add(UI.text("CardTitle", lines.title or "", { TextSize = 17, Size = UDim2.new(1, 0, 0, 24) }))
	if lines.grade then add(UI.grade(lines.grade)) end
	add(UI.divider({ Size = UDim2.new(1, 0, 0, 7) }))
	if lines.body then
		add(UI.text("Small", lines.body, {
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			TextYAlignment = Enum.TextYAlignment.Top,
			LineHeight = 1.15,
		}))
	end
	for _, s in ipairs(lines.stats or {}) do
		local row = add(UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18) }))
		UI.text("HudLabel", s[1], { Size = UDim2.fromScale(0.5, 1), Parent = row })
		local value = tostring(s[2])
		-- a comparison is a signed number; the colour only agrees with the sign
		local d = s[3]
		if type(d) == "number" and d ~= 0 then
			local col = d > 0 and UI.Color.Verdigris or UI.Color.Alarm
			value = value .. string.format('  <font color="#%s">%s%s</font>', col:ToHex(), d > 0 and "+" or "\u{2212}", tostring(math.abs(d)))
		end
		UI.text("HudValue", value, {
			Size = UDim2.fromScale(0.5, 1),
			Position = UDim2.fromScale(0.5, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextSize = 13,
			Parent = row,
		})
	end
	if lines.req then
		add(UI.text("Small", lines.req, { TextColor3 = lines.reqUnmet and UI.Color.Alarm or UI.Color.InkSoft, Size = UDim2.new(1, 0, 0, 20) }))
	end
	if lines.lore then
		add(UI.text("Document", lines.lore, {
			TextSize = 16,
			TextColor3 = UI.Color.InkSoft,
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			TextYAlignment = Enum.TextYAlignment.Top,
		}))
	end
	if lines.hint then
		add(UI.text("Flag", lines.hint, { Size = UDim2.new(1, 0, 0, 18) }))
	end
	tip.Visible = true
	tipAnchor = anchor
	UI.moveTooltip()
end
function UI.moveTooltip()
	if not (tip and tip.Visible) then return end
	local m = UserInputService:GetMouseLocation()
	if tipAnchor and tipAnchor.Parent then
		-- gamepad / touch: beside the slot, never over it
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
-- Toasts: the right edge, newest at the top, three at most; a fourth waits.
-- Each enters from the right, holds four seconds and leaves.
--   UI.toast(key, title, detail, kind)   kind: nil | "warn" | "hope"
-- key is one or two words saying what kind of news it is ("Recipe",
-- "Crafting"); the title names the thing. No exclamation marks.
-- "hope" is for a level gained, a Mythic item and the full moon, nothing else.
---------------------------------------------------------------------------
local toastRoot, toastStack
local toastQueue, toastLive, toastSerial = {}, 0, 0
local showToast
local function nextToast()
	if toastLive >= 3 or #toastQueue == 0 then return end
	showToast(table.remove(toastQueue, 1))
end
function showToast(t)
	if not toastRoot then
		toastRoot = UI.screen("ElysiumToasts", 60)
		toastStack = UI.new("Frame", {
			Name = "Toasts",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -UI.Size.HudMargin, 0, 150),
			Size = UDim2.fromOffset(300, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = toastRoot,
		})
		UI.list(toastStack, 8)
	end
	toastLive += 1
	toastSerial += 1
	local C = UI.Color
	local accent = (t.kind == "warn" and C.Alarm) or (t.kind == "hope" and C.Gold) or C.Wine
	local holder = UI.new("Frame", {
		Name = "Toast",
		LayoutOrder = -toastSerial, -- newest at the top
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = false,
		Parent = toastStack,
	})
	local card = UI.panel({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.fromOffset(8, 0),
		Parent = holder,
	}, { plate = true })
	UI.topRule(card, accent)
	local body = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = card })
	UI.padding(body, 10, 12)
	UI.list(body, 2)
	UI.text("HudLabel", t.key or "Notice", { LayoutOrder = 1, Parent = body })
	UI.text("CardTitle", t.title or "", {
		LayoutOrder = 2,
		TextColor3 = (t.kind == "warn" and C.Alarm) or C.Ink,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Parent = body,
	})
	if t.detail and t.detail ~= "" then
		UI.text("Small", t.detail, {
			LayoutOrder = 3,
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Parent = body,
		})
	end
	UI.tween(card, UI.Motion.Panel, { Position = UDim2.fromOffset(0, 0) })
	task.delay(t.seconds or 4, function()
		UI.tween(card, UI.Motion.Panel, { Position = UDim2.fromOffset(8, 0) })
		task.wait(UI.dur(UI.Motion.Panel))
		holder:Destroy()
		toastLive -= 1
		nextToast()
	end)
end
function UI.toast(key, title, detail, kind, seconds)
	table.insert(toastQueue, { key = key, title = title, detail = detail, kind = kind, seconds = seconds })
	nextToast()
end

---------------------------------------------------------------------------
-- Docking a menu: a panel sits against the left or right edge and slides
-- 8px from it; the character and the world stay visible beside it. The
-- world is never blurred or dimmed behind a menu.
---------------------------------------------------------------------------
function UI.dock(panel, side, width, height)
	local m = UI.Size.HudMargin
	local right = side == "right"
	panel.AnchorPoint = Vector2.new(right and 1 or 0, 0.5)
	if width and height then panel.Size = UDim2.fromOffset(width, height) end
	local shown = UDim2.new(right and 1 or 0, right and -m or m, 0.5, 0)
	local hidden = UDim2.new(right and 1 or 0, right and -(m - 8) or (m - 8), 0.5, 0)
	panel.Position = hidden
	local dock = {}
	function dock.show()
		panel.Position = hidden
		panel.Visible = true
		UI.tween(panel, UI.Motion.Panel, { Position = shown })
	end
	function dock.hide()
		UI.tween(panel, UI.Motion.Panel, { Position = hidden })
		task.delay(UI.dur(UI.Motion.Panel), function()
			if panel.Position == hidden then panel.Visible = false end
		end)
	end
	return dock
end

---------------------------------------------------------------------------
-- Item thumbnails. There is no icon set: an item is shown by a render of the
-- item itself, in a ViewportFrame, lit from the upper left, on the slot's
-- well. Weapons use their model; everything else gets a small model built
-- here from parts until real art replaces it.
---------------------------------------------------------------------------
local function mk(m, size, cf, color, material, shape, extra)
	local p = Instance.new(shape == "Wedge" and "WedgePart" or "Part")
	if shape == "Ball" then p.Shape = Enum.PartType.Ball end
	if shape == "Cylinder" then p.Shape = Enum.PartType.Cylinder end
	p.Anchored = true
	p.CanCollide = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in pairs(extra or {}) do p[k] = v end
	p.Parent = m
	return p
end
local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local METAL, CLOTH, WOODM, STONE, GLASS = Enum.Material.Metal, Enum.Material.Fabric, Enum.Material.Wood, Enum.Material.Slate, Enum.Material.Glass
local LEATHER = hex("#5B4636")
local TIMBER = hex("#6E6257")
local IRON = hex("#6B6762")
local function band(m, radius, thick, cf, color, material, n)
	n = n or 12
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		mk(m, V3(thick, thick, radius * 2 * math.sin(math.pi / n) + 0.03), cf * ANG(0, a, 0) * CF(radius, 0, 0), color, material)
	end
end

local SHAPE = {}
function SHAPE.coin(m, c)
	mk(m, V3(0.12, 1.2, 1.2), CF(0, 0, 0) * ANG(0, 0, rad(90)), c, METAL, "Cylinder")
	mk(m, V3(0.12, 1.2, 1.2), CF(0.5, 0.12, 0.3) * ANG(0, 0, rad(90)), c:Lerp(Color3.new(0, 0, 0), 0.12), METAL, "Cylinder")
	mk(m, V3(0.12, 1.2, 1.2), CF(-0.3, 0.24, -0.2) * ANG(0, 0, rad(90)), c, METAL, "Cylinder")
end
function SHAPE.flask(m, c)
	mk(m, V3(1.1, 1.1, 1.1), CF(0, 0, 0), c, GLASS, "Ball", { Transparency = 0.15 })
	mk(m, V3(0.7, 0.36, 0.36), CF(0, 0.75, 0) * ANG(0, 0, rad(90)), c, GLASS, "Cylinder", { Transparency = 0.15 })
	mk(m, V3(0.22, 0.4, 0.4), CF(0, 1.15, 0) * ANG(0, 0, rad(90)), TIMBER, WOODM, "Cylinder")
end
function SHAPE.roll(m, c)
	mk(m, V3(1.2, 0.8, 0.8), CF(0, 0, 0), c, CLOTH, "Cylinder")
	mk(m, V3(1.22, 0.3, 0.3), CF(0, 0, 0), c:Lerp(Color3.new(0, 0, 0), 0.25), CLOTH, "Cylinder")
	mk(m, V3(0.5, 0.05, 0.6), CF(0.2, -0.38, 0.5) * ANG(rad(-15), 0, 0), c, CLOTH)
end
function SHAPE.scroll(m, c)
	mk(m, V3(1.5, 0.5, 0.5), CF(0, 0, 0), UI.Vellum.Surface, CLOTH, "Cylinder")
	mk(m, V3(0.16, 0.56, 0.56), CF(0, 0, 0), c or UI.Color.Wax, Enum.Material.SmoothPlastic, "Cylinder")
end
function SHAPE.bag(m, c)
	mk(m, V3(1.3, 1.1, 0.9), CF(0, 0, 0), c, CLOTH)
	mk(m, V3(1.1, 0.4, 0.75), CF(0, 0.7, 0), c:Lerp(Color3.new(0, 0, 0), 0.15), CLOTH)
	mk(m, V3(0.9, 0.1, 0.1), CF(0, 0.55, 0.46), LEATHER, Enum.Material.Leather)
	mk(m, V3(0.16, 0.16, 0.06), CF(0, 0.25, 0.47), IRON, METAL)
end
function SHAPE.ring(m, c, def)
	band(m, 0.55, 0.14, ANG(rad(90), 0, 0), c, METAL)
	local gem = def and def.look and def.look.gem
	if gem then mk(m, V3(0.3, 0.3, 0.3), CF(0, 0.62, 0) * ANG(rad(45), 0, rad(45)), gem, GLASS) end
end
function SHAPE.pendant(m, c, def)
	band(m, 0.6, 0.05, CF(0, 0.45, 0) * ANG(rad(90), 0, 0), IRON, METAL, 14)
	mk(m, V3(0.36, 0.36, 0.14), CF(0, -0.3, 0) * ANG(0, 0, rad(45)), (def and def.look and def.look.gem) or c, GLASS)
	mk(m, V3(0.5, 0.5, 0.08), CF(0, -0.3, -0.06) * ANG(0, 0, rad(45)), IRON, METAL)
end
function SHAPE.charm(m, c)
	mk(m, V3(0.04, 0.8, 0.04), CF(0, 0.5, 0), LEATHER, Enum.Material.Leather)
	mk(m, V3(0.9, 0.26, 0.26), CF(0, -0.3, 0) * ANG(0, 0, rad(78)), c, Enum.Material.SmoothPlastic, "Cylinder")
end
function SHAPE.cloak(m, c, def)
	mk(m, V3(1.2, 1.6, 0.12), CF(0, -0.1, 0) * ANG(rad(6), 0, 0), c, CLOTH)
	mk(m, V3(1.5, 0.3, 0.5), CF(0, 0.8, 0.05), c:Lerp(Color3.new(0, 0, 0), 0.12), CLOTH)
	mk(m, V3(0.18, 0.18, 0.08), CF(0, 0.8, 0.32), (def and def.look and def.look.trim) or IRON, METAL)
end
function SHAPE.loaf(m, c)
	mk(m, V3(1.5, 0.8, 0.8), CF(0, 0, 0), c, Enum.Material.Sand, "Cylinder")
	for i = -1, 1 do
		mk(m, V3(0.08, 0.1, 0.6), CF(i * 0.35, 0.38, 0) * ANG(0, rad(25), 0), c:Lerp(Color3.new(0, 0, 0), 0.3), Enum.Material.Sand)
	end
end
function SHAPE.bar(m, c)
	mk(m, V3(1.8, 0.45, 0.8), CF(0, 0, 0), c, METAL)
	mk(m, V3(1.5, 0.15, 0.55), CF(0, 0.3, 0), c:Lerp(Color3.new(1, 1, 1), 0.08), METAL)
end
function SHAPE.ore(m, c)
	local rock = hex("#3A342F")
	mk(m, V3(1.2, 0.9, 1), CF(0, 0, 0) * ANG(rad(12), rad(20), rad(8)), rock, STONE)
	mk(m, V3(0.7, 0.6, 0.7), CF(0.5, 0.3, 0.2) * ANG(rad(30), rad(10), rad(40)), rock, STONE)
	mk(m, V3(0.4, 0.3, 0.4), CF(-0.25, 0.42, 0.3) * ANG(rad(20), rad(40), 0), c, METAL)
	mk(m, V3(0.3, 0.25, 0.3), CF(0.45, 0.1, 0.55) * ANG(rad(50), 0, rad(20)), c, METAL)
end
function SHAPE.gem(m, c)
	mk(m, V3(0.8, 0.8, 0.8), CF(0, 0, 0) * ANG(rad(45), rad(35), 0), c, GLASS, nil, { Transparency = 0.1, Reflectance = 0.2 })
	mk(m, V3(0.56, 0.56, 0.56), CF(0, 0, 0) * ANG(0, rad(45), rad(45)), c, GLASS, nil, { Transparency = 0.1, Reflectance = 0.2 })
end
function SHAPE.core(m, c)
	mk(m, V3(1, 1, 1), CF(0, 0, 0), c, GLASS, "Ball", { Transparency = 0.1 })
	band(m, 0.62, 0.08, ANG(rad(70), 0, rad(15)), IRON, METAL)
end
function SHAPE.hide(m, c)
	mk(m, V3(1.6, 0.08, 1.2), CF(0, 0, 0), c, Enum.Material.Leather)
	for _, s in ipairs({ { -0.8, -0.6 }, { 0.8, -0.6 }, { -0.8, 0.6 }, { 0.8, 0.6 } }) do
		mk(m, V3(0.5, 0.08, 0.3), CF(s[1], 0, s[2]) * ANG(0, rad(s[1] * s[2] > 0 and 35 or -35), 0), c, Enum.Material.Leather)
	end
end
function SHAPE.meat(m, c)
	mk(m, V3(1.1, 0.7, 0.8), CF(0, 0, 0) * ANG(0, 0, rad(10)), c, Enum.Material.SmoothPlastic)
	mk(m, V3(0.9, 0.2, 0.2), CF(0.85, 0.1, 0) , UI.Vellum.Surface2, Enum.Material.SmoothPlastic, "Cylinder")
end
function SHAPE.bone(m, c)
	mk(m, V3(1.5, 0.2, 0.2), CF(0, 0, 0), c, Enum.Material.SmoothPlastic, "Cylinder")
	for _, x in ipairs({ -0.75, 0.75 }) do
		mk(m, V3(0.3, 0.3, 0.3), CF(x, 0.1, 0), c, Enum.Material.SmoothPlastic, "Ball")
		mk(m, V3(0.3, 0.3, 0.3), CF(x, -0.1, 0), c, Enum.Material.SmoothPlastic, "Ball")
	end
end
function SHAPE.horn(m, c)
	for i = 0, 4 do
		local t = i / 4
		mk(m, V3(0.42, 0.46 - t * 0.32, 0.46 - t * 0.32), CF(-0.6 + t * 1.2, t * t * 0.7, 0) * ANG(0, 0, rad(t * 55)), c, Enum.Material.SmoothPlastic, "Cylinder")
	end
end
function SHAPE.fang(m, c)
	mk(m, V3(0.36, 1.1, 0.36), CF(0, 0, 0) * ANG(0, 0, rad(180)), c, Enum.Material.SmoothPlastic, "Wedge")
	mk(m, V3(0.36, 0.3, 0.36), CF(0, 0.7, 0), c:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.SmoothPlastic)
end
function SHAPE.feather(m, c)
	mk(m, V3(0.05, 1.7, 0.05), CF(0, 0, 0) * ANG(0, 0, rad(-20)), UI.Vellum.Surface2, Enum.Material.SmoothPlastic)
	mk(m, V3(0.5, 1.2, 0.04), CF(0.1, 0.25, 0) * ANG(0, 0, rad(-20)), c, CLOTH)
end
function SHAPE.sinew(m, c)
	band(m, 0.5, 0.1, ANG(rad(80), 0, 0), c, CLOTH)
	band(m, 0.42, 0.1, CF(0, 0.08, 0) * ANG(rad(96), 0, rad(8)), c:Lerp(Color3.new(0, 0, 0), 0.15), CLOTH)
end
function SHAPE.strap(m, c)
	mk(m, V3(1.7, 0.08, 0.32), CF(0, 0, 0) * ANG(0, rad(15), 0), c, Enum.Material.Leather)
	mk(m, V3(0.26, 0.1, 0.4), CF(0.75, 0.01, -0.2) * ANG(0, rad(15), 0), IRON, METAL)
end
function SHAPE.arrowheads(m, c)
	for i = -1, 1 do
		mk(m, V3(0.1, 0.7, 0.4), CF(i * 0.5, 0.1, 0) * ANG(0, rad(90), 0), c, METAL, "Wedge")
		mk(m, V3(0.1, 0.7, 0.4), CF(i * 0.5, 0.1, 0) * ANG(0, rad(-90), 0), c, METAL, "Wedge")
		mk(m, V3(0.4, 0.14, 0.14), CF(i * 0.5, -0.4, 0) * ANG(0, 0, rad(90)), c, METAL, "Cylinder")
	end
end
local function hafted(m, c, head)
	mk(m, V3(0.16, 2, 0.16), CF(0, 0, 0), TIMBER, WOODM)
	head(CF(0, 0.85, 0))
end
function SHAPE.pick(m, c)
	hafted(m, c, function(cf)
		mk(m, V3(1.5, 0.2, 0.2), cf, c, METAL)
		mk(m, V3(0.2, 0.36, 0.2), cf * CF(0.82, -0.08, 0) * ANG(0, 0, rad(-25)), c, METAL)
		mk(m, V3(0.2, 0.36, 0.2), cf * CF(-0.82, -0.08, 0) * ANG(0, 0, rad(25)), c, METAL)
	end)
end
function SHAPE.hatchet(m, c)
	hafted(m, c, function(cf)
		mk(m, V3(0.6, 0.5, 0.14), cf * CF(0.3, 0, 0), c, METAL)
		mk(m, V3(0.14, 0.7, 0.14), cf * CF(0.62, 0, 0), c:Lerp(Color3.new(1, 1, 1), 0.15), METAL)
	end)
end
function SHAPE.hammer(m, c)
	hafted(m, c, function(cf) mk(m, V3(0.9, 0.46, 0.46), cf, c, METAL) end)
end
function SHAPE.mace(m, c)
	hafted(m, c, function(cf)
		mk(m, V3(0.6, 0.6, 0.6), cf, c, METAL, "Ball")
		for i = 0, 3 do mk(m, V3(0.16, 0.16, 0.9), cf * ANG(0, rad(i * 45), 0), c, METAL) end
	end)
end
function SHAPE.knife(m, c)
	mk(m, V3(0.16, 0.6, 0.12), CF(0, -0.6, 0), LEATHER, Enum.Material.Leather)
	mk(m, V3(0.4, 0.08, 0.16), CF(0, -0.28, 0), IRON, METAL)
	mk(m, V3(0.2, 1, 0.05), CF(0, 0.26, 0), c, METAL)
end
function SHAPE.fist(m, c)
	mk(m, V3(0.8, 0.7, 0.5), CF(0, 0.1, 0), c, CLOTH)
	mk(m, V3(0.6, 0.5, 0.45), CF(0, -0.5, 0), c:Lerp(Color3.new(0, 0, 0), 0.2), CLOTH)
	mk(m, V3(0.84, 0.16, 0.54), CF(0, 0.3, 0), c:Lerp(Color3.new(1, 1, 1), 0.15), CLOTH)
end
function SHAPE.blade(m, c)
	mk(m, V3(0.16, 0.5, 0.12), CF(0, -1, 0), LEATHER, Enum.Material.Leather)
	mk(m, V3(0.6, 0.1, 0.16), CF(0, -0.7, 0), IRON, METAL)
	mk(m, V3(0.22, 2, 0.05), CF(0, 0.35, 0), c, METAL)
end
local function trimOf(def, c)
	return (def and def.look and def.look.trim) or c:Lerp(Color3.new(0, 0, 0), 0.25)
end
local function armourMat(def)
	local s = def and def.look and def.look.style
	return (s == "plate" or s == "mail") and METAL or (s == "leather" and Enum.Material.Leather or CLOTH)
end
function SHAPE.armor_helmet(m, c, def)
	mk(m, V3(1.1, 1.1, 1.1), CF(0, 0.1, 0), c, armourMat(def), "Ball")
	mk(m, V3(1.16, 0.5, 1.16), CF(0, -0.3, 0), c, armourMat(def))
	mk(m, V3(1.2, 0.12, 1.2), CF(0, -0.05, 0), trimOf(def, c), armourMat(def))
	mk(m, V3(0.7, 0.1, 0.1), CF(0, -0.22, 0.56), UI.Color.Abyss, Enum.Material.SmoothPlastic)
end
function SHAPE.armor_chest(m, c, def)
	mk(m, V3(1.3, 1.4, 0.7), CF(0, 0, 0), c, armourMat(def))
	mk(m, V3(0.6, 0.5, 0.8), CF(-0.9, 0.5, 0), c, armourMat(def))
	mk(m, V3(0.6, 0.5, 0.8), CF(0.9, 0.5, 0), c, armourMat(def))
	mk(m, V3(1.34, 0.16, 0.74), CF(0, -0.62, 0), trimOf(def, c), armourMat(def))
end
function SHAPE.armor_underarmor(m, c, def)
	mk(m, V3(1.2, 1.5, 0.5), CF(0, 0, 0), c, CLOTH)
	mk(m, V3(0.4, 1.1, 0.4), CF(-0.85, 0.2, 0) * ANG(0, 0, rad(-14)), c, CLOTH)
	mk(m, V3(0.4, 1.1, 0.4), CF(0.85, 0.2, 0) * ANG(0, 0, rad(14)), c, CLOTH)
end
function SHAPE.armor_belt(m, c, def)
	band(m, 0.75, 0.2, ANG(rad(78), 0, 0), c, Enum.Material.Leather, 14)
	mk(m, V3(0.36, 0.34, 0.1), CF(0, -0.15, 0.76), trimOf(def, IRON), METAL)
end
function SHAPE.armor_gloves(m, c, def)
	for _, x in ipairs({ -0.5, 0.5 }) do
		mk(m, V3(0.6, 0.7, 0.3), CF(x, 0.2, 0), c, armourMat(def))
		mk(m, V3(0.66, 0.5, 0.36), CF(x, -0.45, 0), trimOf(def, c), armourMat(def))
		mk(m, V3(0.18, 0.4, 0.26), CF(x - 0.42 * (x < 0 and 1 or -1), 0.05, 0) * ANG(0, 0, rad(x < 0 and 25 or -25)), c, armourMat(def))
	end
end
function SHAPE.armor_pants(m, c, def)
	mk(m, V3(1.2, 0.5, 0.6), CF(0, 0.7, 0), c, armourMat(def))
	mk(m, V3(0.54, 1.4, 0.56), CF(-0.33, -0.2, 0), c, armourMat(def))
	mk(m, V3(0.54, 1.4, 0.56), CF(0.33, -0.2, 0), c, armourMat(def))
	mk(m, V3(1.24, 0.14, 0.64), CF(0, 0.9, 0), trimOf(def, c), Enum.Material.Leather)
end
function SHAPE.armor_boots(m, c, def)
	for _, x in ipairs({ -0.45, 0.45 }) do
		mk(m, V3(0.5, 1, 0.5), CF(x, 0.1, -0.15), c, armourMat(def))
		mk(m, V3(0.52, 0.36, 0.95), CF(x, -0.42, 0.08), c, armourMat(def))
		mk(m, V3(0.56, 0.14, 0.56), CF(x, 0.55, -0.15), trimOf(def, c), armourMat(def))
	end
end
SHAPE.amulet = SHAPE.pendant
SHAPE.bandage = SHAPE.roll

-- how each shape is turned to the camera: { pitch, yaw, roll } in degrees
local POSE = {
	coin = { 60, 20, 0 }, hide = { 55, 20, 0 }, bar = { 25, 35, 0 }, ore = { 20, 30, 0 }, strap = { 55, 0, 0 },
	pick = { 0, 20, -40 }, hatchet = { 0, 20, -40 }, hammer = { 0, 20, -40 }, mace = { 0, 20, -40 },
	knife = { 0, 20, -45 }, blade = { 0, 20, -45 }, feather = { 0, 0, -20 }, bone = { 0, 0, -30 },
	armor_helmet = { 10, 30, 0 }, armor_chest = { 8, 25, 0 }, armor_boots = { 10, 40, 0 }, armor_gloves = { 5, 20, 0 },
	armor_pants = { 5, 25, 0 }, armor_underarmor = { 5, 25, 0 }, armor_belt = { 0, 0, 0 }, bag = { 10, 30, 0 },
	loaf = { 25, 30, 0 }, roll = { 20, 35, 0 }, scroll = { 15, 30, 0 }, meat = { 20, 30, 0 }, arrowheads = { 10, 25, 0 },
}

-- A Model of the item, or nil when nothing can be shown. Each item's model is
-- built once and cloned for every slot that shows it.
local modelCache = setmetatable({}, { __mode = "k" })
local buildItemModel
function UI.itemModel(def)
	local template = modelCache[def]
	if not template then
		template = buildItemModel(def)
		modelCache[def] = template
	end
	return template and template:Clone()
end
function buildItemModel(def)
	local RS = game:GetService("ReplicatedStorage")
	local weapons = RS:FindFirstChild("Weapons")
	local source = def.model and weapons and weapons:FindFirstChild(def.model)
	if source then
		local clone = source:Clone()
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				if d.Name == "Grip" then d.Transparency = 1 end
			elseif d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
		-- lay the weapon diagonally, blade up and to the right
		clone:PivotTo(ANG(0, 0, rad(-45)) * ANG(0, rad(def.iconYaw or 70), 0))
		return clone
	end
	local shape = def.icon
	if def.model and not shape then shape = "blade" end
	local build = shape and SHAPE[shape]
	if not build then
		-- unknown kind: by what the item is, never a letter or a symbol
		local kind = def.kind
		build = (kind == "weapon" and SHAPE.blade) or (kind == "consumable" and SHAPE.flask)
			or (kind == "bag" and SHAPE.bag) or SHAPE.ore
		shape = (kind == "weapon" and "blade") or nil
	end
	local m = Instance.new("Model")
	build(m, def.iconColor or IRON, def)
	local pose = POSE[shape or ""] or { 12, 28, 0 }
	local pivot = m:GetBoundingBox()
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			p.CFrame = ANG(rad(pose[1]), rad(pose[2]), rad(pose[3])) * pivot:ToObjectSpace(p.CFrame)
		end
	end
	return m
end

function UI.itemIcon(def, parent)
	local holder = UI.new("Frame", {
		Name = "Icon",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	})
	local model = UI.itemModel(def)
	if not model then return holder end
	local vp = UI.new("ViewportFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		-- warm and dark, lit from the upper left, the colour of old paper
		Ambient = Color3.fromRGB(120, 112, 102),
		LightColor = Color3.fromRGB(255, 243, 224),
		LightDirection = Vector3.new(1, -1, -1),
		Parent = holder,
	})
	model.Parent = vp
	local cf, size = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 20
	local extent = math.max(size.X, size.Y) * 0.5
	local dist = extent / math.tan(rad(10)) * (def.model and 0.92 or 1.2) + size.Z * 0.5
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0, dist), cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	return holder
end

return UI

-- Elysium Game design system installer, part 1 of 4. Run in Studio (Edit mode),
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
put("ReplicatedStorage.ElysiumTheme", "ModuleScript", 501432519, [==========[
--!strict
-- ElysiumTheme: every value of the Elysium Game design system (colours, type, space, motion, ornament ids).
-- Dependencies: none. Safe to require on the server and the client.
-- API: Theme.Color / Vellum / Alpha / Grade / GradeOrder / Rarity / Font / Type / Space / Size / Motion / Image,
--      Theme.gradeKey(word), Theme.worldLabel(label, kind).
--
-- Put this ModuleScript in ReplicatedStorage, named "ElysiumTheme". This is the
-- one source: no colour, size, font or duration is typed anywhere else. The
-- interface reaches it through ElysiumUI (which adds the components); server
-- scripts that draw text on the world (nameplates, signs) require it directly.
--
--   Sunless (Theme.Color)  the game: the HUD and every menu.
--   Vellum  (Theme.Vellum) paper: books, scrolls, letters, the atlas.

local UI = {} :: any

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
	Pip = "rbxassetid://78883569247544", -- the single wedge, AS: counts a grade
	WedgeRule = "rbxassetid://125807581998758", -- divides major movements
	Tailpiece = "rbxassetid://98694240417056", -- closes a record
	Frieze = "rbxassetid://83703619005291", -- edges the most important panel on screen
	Corner = "rbxassetid://138341315861116", -- frames an epigraph or title block
	Bullet = "rbxassetid://78883569247544",
	Seal = "rbxassetid://125309957643008", -- vvh-seal-dark: loading and title screens
	SealFoil = "rbxassetid://95588425306655", -- vvh-seal-foil-dark: the title screen alone
	SealMark = "rbxassetid://96291764794519", -- vvh-seal-mark-dark: the small mark in a menu corner
}

-- Text drawn straight on the world with no plate (a nameplate, a sign, a
-- damage number): the style's font and size, ink, and the 1px world halo.
function UI.worldLabel(label: TextLabel, kind: string?): TextLabel
	local t = UI.Type[kind or "CardTitle"] or UI.Type.CardTitle
	label.FontFace = UI.Font[t.font]
	label.TextSize = t.size
	label.TextColor3 = UI.Color[t.color] or UI.Color.Ink
	label.TextStrokeTransparency = 1
	if not label:FindFirstChild("WorldHalo") then
		local halo = Instance.new("UIStroke")
		halo.Name = "WorldHalo"
		halo.Color = UI.Color.WorldHalo
		halo.Thickness = 1
		halo.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		halo.Parent = label
	end
	return label
end

return UI
]==========])
put("ReplicatedStorage.ElysiumUI", "ModuleScript", 1989698791, [==========[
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
-- Tokens: all of them live in ElysiumTheme (one source, shared with the
-- server). They are re-exported here so interface scripts need one require.
---------------------------------------------------------------------------
local Theme = require(script.Parent:WaitForChild("ElysiumTheme"))
for key, value in pairs(Theme) do
	UI[key] = value
end
UI.Theme = Theme
local function hex(s)
	return Color3.fromHex(s)
end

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
			TileSize = UDim2.fromOffset(19, 10),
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
			Size = UDim2.fromOffset(120, 16),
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
--   opts.size (wedge height), opts.textKind (type style of the word),
--   opts.centre (the row sizes to its content, for an anchored placement)
---------------------------------------------------------------------------
function UI.pips(count, color, parent, size)
	size = size or 9
	local hasImage = UI.Image.Pip ~= ""
	-- the uploaded wedge lies on its side in a square; the stand-in is an upright stroke
	local width = hasImage and size or math.ceil(size * 0.5)
	local holder = UI.new("Frame", {
		Name = "Pips",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(count * width + (count - 1) * 2, size),
		Parent = parent,
	})
	UI.list(holder, 2, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local list = {}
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
		pip.Size = UDim2.fromOffset(width, size)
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
	local height = math.max(14, opts.size or 9)
	if opts.centre then
		row.Size = UDim2.fromOffset(0, height)
		row.AutomaticSize = Enum.AutomaticSize.X
	else
		row.Size = UDim2.new(1, 0, 0, height)
	end
	UI.list(row, math.max(6, math.floor(height / 2)), Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local _, pips = UI.pips(g.pips, g.color, row, opts.size or 9)
	local label
	if not opts.pips then
		label = UI.text(opts.textKind or "Flag", g.name, {
			LayoutOrder = 2,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, height),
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
			if key == "mythic" then
				-- Mythic alone: a single gilt sweep across the wedges
				local sweep = UI.new("Frame", {
					Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = UI.Color.Gold, BackgroundTransparency = 0.3,
					BorderSizePixel = 0, ZIndex = 4, Parent = pips[1].Parent,
				})
				local t = UI.tween(sweep, UI.Motion.Reveal, { Position = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1 })
				t.Completed:Once(function() sweep:Destroy() end)
			end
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
]==========])
put("ReplicatedStorage.LimbData", "ModuleScript", 753677690, [==========[
-- Elysium: Ringbearers — limb damage data and rules (shared)
-- Put this ModuleScript in ReplicatedStorage, named "LimbData".
--
-- Every character has a health pool per body region (the same regions as the
-- Body / X-ray menu in BodyData: Head, Eyes, Torso, Core, both arms, both legs).
-- Hits land on a region picked from the swing's height and the side the
-- attacker stands on. A hurt region slows what it does:
--   arms   weapon swings (wind-up and recovery). The weapon arm counts fully;
--          the off arm counts fully for two-handed weapons, partly otherwise
--   legs   walking and running speed and jump height; a broken leg stops sprinting
--   head   hearing (sounds muffle, you hear enemies behind you later) and,
--          when broken, a concussion (the view sways)
--   eyes   vision (the edges darken and blur)
--   torso  resolve regeneration (breathing)
--   core   poise regeneration and how long a hit staggers you (balance)
-- A region at 0 is broken. It heals slowly out of combat, and bandages treat
-- the worst-hurt regions first.
--
-- The server (ServerScriptService.LimbService) owns the numbers and writes
-- them to the character as attributes, so every client can read them:
--   Limb_<Region>  0..100       LimbBroken_<Region>  true/nil
--   SwingMul  MoveMul  JumpMul  Hearing  Vision  ResolveRegenMul
--   PoiseRegenMul  StunMul  NoSprint  Concussed
-- Everything here is shared so the client can show the same numbers the
-- server uses (the X-ray menu reads LimbData.describe).

local L = {}

---------------------------------------------------------------------------
-- CONFIG (tune here)
---------------------------------------------------------------------------
L.CFG = {
	MaxHP = 100, -- per region
	DamageScale = 2.5, -- region damage per point of weapon damage
	HeavyScale = 1.4, -- heavies and finishers hit regions harder
	FinisherScale = 1.25,
	BlockScale = 0.35, -- a blocked hit still jars the guarding arm(s)
	SideBias = 1.7, -- regions on the side facing the attacker are this much likelier
	RegenDelay = 10, -- seconds without being hit before regions heal
	RegenRate = 2.5, -- HP per second out of combat
	BrokenRegenRate = 0.6, -- HP per second while broken
	BrokenUntil = 45, -- a broken region stays broken until it heals back to this
	TreatRatio = 1.2, -- bandage: region HP restored per point of health healed
	OffArmWeight = 0.35, -- how much the off arm matters for one-handed weapons
	Thresholds = { -- condition words, from best to worst (HP at or above)
		{ min = 76, id = "healthy", word = "Healthy", color = Color3.fromHex("#7FB09A") },
		{ min = 41, id = "bruised", word = "Bruised", color = Color3.fromHex("#A79F94") },
		{ min = 1, id = "wounded", word = "Wounded", color = Color3.fromHex("#D9934A") },
		{ min = 0, id = "broken", word = "Broken", color = Color3.fromHex("#C4605A") },
	},
	-- Per region effects: at 0 HP the effect is `full`; broken adds `broken`.
	Effects = {
		RightArm = { swing = 0.28, swingBroken = 0.17 },
		LeftArm = { swing = 0.28, swingBroken = 0.17 },
		LeftLeg = { move = 0.14, moveBroken = 0.14, jump = 0.3, jumpBroken = 0.3 },
		RightLeg = { move = 0.14, moveBroken = 0.14, jump = 0.3, jumpBroken = 0.3 },
		Head = { hearing = 0.55, hearingBroken = 0.25 },
		Eyes = { vision = 0.55, visionBroken = 0.3 },
		Torso = { resolve = 0.4, resolveBroken = 0.2 },
		Core = { poise = 0.4, poiseBroken = 0.2, stun = 0.3, stunBroken = 0.2 },
	},
	MinMove = 0.5, -- floors, so a battered body can still limp away
	MinJump = 0.35,
	MinSense = 0.15,
}

---------------------------------------------------------------------------
-- Regions (ids match BodyData.Regions)
---------------------------------------------------------------------------
L.Regions = { "Head", "Eyes", "Torso", "Core", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
L.Names = {
	Head = "Head", Eyes = "Eyes", Torso = "Torso", Core = "Core",
	LeftArm = "Left arm", RightArm = "Right arm", LeftLeg = "Left leg", RightLeg = "Right leg",
}
-- Which side of the body a region sits on (+1 right, -1 left, 0 centre).
L.Side = { LeftArm = -1, LeftLeg = -1, RightArm = 1, RightLeg = 1 }
-- Part names of each region (for hit reactions and the X-ray view).
L.Parts = {
	Head = { "Head" }, Eyes = { "Head" }, Torso = { "UpperTorso" }, Core = { "LowerTorso" },
	LeftArm = { "LeftUpperArm", "LeftLowerArm", "LeftHand" },
	RightArm = { "RightUpperArm", "RightLowerArm", "RightHand" },
	LeftLeg = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
	RightLeg = { "RightUpperLeg", "RightLowerLeg", "RightFoot" },
}

-- Where a swing tends to land, by height. Weights, not percentages.
L.Zones = {
	head = { Head = 60, Eyes = 15, Torso = 25 },
	high = { Head = 28, Eyes = 4, Torso = 26, LeftArm = 16, RightArm = 16, Core = 10 },
	mid = { Torso = 32, Core = 24, LeftArm = 13, RightArm = 13, Head = 6, LeftLeg = 6, RightLeg = 6 },
	low = { LeftLeg = 34, RightLeg = 34, Core = 20, Torso = 12 },
}

-- Height of the base weapon swings (WeaponAnims names). Fighting styles set
-- `zone` on their own swings (FightingStyles). Anything unlisted is "mid".
L.SwingZones = {
	Dagger3 = "high", Dagger4 = "high", DaggerKick = "mid",
	Sword1 = "high", Sword2 = "mid", Sword3 = "mid", SwordShove = "head", SwordHeavy = "high",
	Spear2 = "high", SpearShove = "mid", SpearHeavy = "mid",
	Axe1 = "high", Axe2 = "mid", Axe3 = "low", AxeShove = "head", AxeHeavy = "high",
	Fist1 = "head", Fist2 = "head", Fist3 = "head", FistShove = "mid", FistHeavy = "head",
}

---------------------------------------------------------------------------
-- Rules
---------------------------------------------------------------------------
function L.newLimbs()
	local t = {}
	for _, id in ipairs(L.Regions) do t[id] = { hp = L.CFG.MaxHP, broken = false } end
	return t
end

function L.condition(hp, broken)
	if broken then return L.CFG.Thresholds[#L.CFG.Thresholds] end
	for _, th in ipairs(L.CFG.Thresholds) do
		if hp >= th.min and th.id ~= "broken" then return th end
	end
	return L.CFG.Thresholds[#L.CFG.Thresholds]
end

-- Picks the region a hit lands on.
--   zone       "head" | "high" | "mid" | "low"
--   sideSign   +1 when the attacker is on the target's right, -1 left, 0 ahead
--   rand       optional function() -> 0..1
function L.pickRegion(zone, sideSign, rand)
	rand = rand or math.random
	local weights = L.Zones[zone] or L.Zones.mid
	local total, list = 0, {}
	for _, id in ipairs(L.Regions) do
		local w = weights[id]
		if w then
			local side = L.Side[id] or 0
			if side ~= 0 and sideSign ~= 0 then
				w *= (side == sideSign) and L.CFG.SideBias or (1 / L.CFG.SideBias)
			end
			total += w
			table.insert(list, { id, total })
		end
	end
	local r = rand() * total
	for _, e in ipairs(list) do
		if r <= e[2] then return e[1] end
	end
	return list[#list][1]
end

-- How much region HP a hit takes. atk: a WeaponData attack table.
function L.hitDamage(atk, kind, blocked)
	local d = (atk.Damage or 0) * L.CFG.DamageScale
	if atk.Finisher then d *= L.CFG.FinisherScale elseif kind == "Heavy" then d *= L.CFG.HeavyScale end
	if blocked then d *= L.CFG.BlockScale end
	return d
end

local function sev(limbs, id)
	local l = limbs[id]
	if not l then return 0, false end
	return 1 - math.clamp(l.hp / L.CFG.MaxHP, 0, 1), l.broken
end

-- All effects of a limbs table. twoHanded: the held weapon uses both hands.
-- Returns a table of multipliers (1 = unhurt) and flags.
function L.effects(limbs, twoHanded)
	local E = L.CFG.Effects
	local out = {}
	local function part(id, key)
		local s, b = sev(limbs, id)
		local e = E[id]
		return (e[key] or 0) * s + (b and (e[key .. "Broken"] or 0) or 0), b
	end
	local r = part("RightArm", "swing")
	local l = part("LeftArm", "swing")
	out.SwingMul = 1 + r + l * (twoHanded and 1 or L.CFG.OffArmWeight)
	local ml, bl = part("LeftLeg", "move")
	local mr, br = part("RightLeg", "move")
	out.MoveMul = math.max(L.CFG.MinMove, 1 - ml - mr)
	out.NoSprint = (bl or br) or nil
	out.JumpMul = math.max(L.CFG.MinJump, 1 - math.max(part("LeftLeg", "jump"), (part("RightLeg", "jump"))))
	local h, hb = part("Head", "hearing")
	out.Hearing = math.max(L.CFG.MinSense, 1 - h)
	out.Concussed = hb or nil
	out.Vision = math.max(L.CFG.MinSense, 1 - (part("Eyes", "vision")))
	out.ResolveRegenMul = math.max(0.2, 1 - (part("Torso", "resolve")))
	out.PoiseRegenMul = math.max(0.2, 1 - (part("Core", "poise")))
	out.StunMul = 1 + (part("Core", "stun"))
	return out
end

-- Effects as short lines for the X-ray menu, for one region.
function L.effectLines(regionId, hp, broken, twoHanded)
	local limbs = L.newLimbs()
	limbs[regionId] = { hp = hp, broken = broken }
	local e = L.effects(limbs, twoHanded)
	local lines = {}
	local function pct(x) return math.floor(x * 100 + 0.5) end
	if e.SwingMul > 1.005 then table.insert(lines, ("Weapon swings %d%% slower"):format(pct(e.SwingMul - 1))) end
	if e.MoveMul < 0.995 then table.insert(lines, ("Moves %d%% slower"):format(pct(1 - e.MoveMul))) end
	if e.JumpMul < 0.995 then table.insert(lines, ("Jumps %d%% lower"):format(pct(1 - e.JumpMul))) end
	if e.NoSprint then table.insert(lines, "Cannot sprint") end
	if e.Hearing < 0.995 then table.insert(lines, ("Hearing at %d%%"):format(pct(e.Hearing))) end
	if e.Concussed then table.insert(lines, "Concussed: the world sways") end
	if e.Vision < 0.995 then table.insert(lines, ("Vision at %d%%"):format(pct(e.Vision))) end
	if e.ResolveRegenMul < 0.995 then table.insert(lines, ("Resolve recovers %d%% slower"):format(pct(1 - e.ResolveRegenMul))) end
	if e.PoiseRegenMul < 0.995 then table.insert(lines, ("Poise recovers %d%% slower"):format(pct(1 - e.PoiseRegenMul))) end
	if e.StunMul > 1.005 then table.insert(lines, ("Staggered %d%% longer"):format(pct(e.StunMul - 1))) end
	return lines
end

-- Reads one region from a character's attributes (client or server).
-- Returns { hp, broken, cond, lines } or nil when the character has no limb data.
function L.describe(char, regionId, twoHanded)
	if not char then return nil end
	local hp = char:GetAttribute("Limb_" .. regionId)
	if hp == nil then return nil end
	local broken = char:GetAttribute("LimbBroken_" .. regionId) == true
	return {
		hp = hp, broken = broken, cond = L.condition(hp, broken),
		lines = L.effectLines(regionId, hp, broken, twoHanded),
	}
end

-- The worst-hurt region of a character (for the low-health pose: where to clutch).
function L.worst(char)
	local best, bestHp = nil, L.CFG.MaxHP
	for _, id in ipairs(L.Regions) do
		local hp = char:GetAttribute("Limb_" .. id)
		if hp and hp < bestHp then best, bestHp = id, hp end
	end
	return best, bestHp
end

return L
]==========])
put("ReplicatedStorage.EquipmentData", "ModuleScript", 2074370457, [==========[
-- Elysium: Ringbearers — equipment: slots, armor, rings, accessories, sets (shared)
-- Put this ModuleScript in ReplicatedStorage, named "EquipmentData".
--
-- ItemData merges Items below into its own table, so armor sits in the pack
-- like any other item and the inventory draws it. Equipping moves the item
-- from the pack into its slot (EquipmentService on the server).
--
-- Item fields on top of ItemData's (name, rarity, weight, desc, caption):
--   kind   "armor" | "ring" | "accessory"
--   slot   the slot type it goes in (see SlotTypes); rings fit any free ring
--          slot but the first, accessories any accessory slot
--   stats  { Armor =, Poise =, Health =, Resolve =, Speed =, Ward = } (see Stats)
--   set    key in Sets: wearing several pieces of a set gives its bonuses
--   look   how ArmorVisuals draws it: style (cloth | leather | mail | plate),
--          color, trim, and per-slot extras (hood, crest, visor, cape ...)
--   hidesHair  helmets: hide hair by default (the player can override it)
-- Stats are shown and totalled (character attributes Gear<Stat>) but not
-- wired into combat yet: balance comes later, by the owner's call.

local function hex(s) return Color3.fromHex(s) end

local E = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
E.CFG = {
	RingSlots = 5, -- ring slot 1 always holds the Ringbearer Ring
	AccessorySlots = 4,
	LockedRing = "RingbearerRing",
}

-- Slot types and the slots the menu draws, in order. Ids are saved, so
-- don't rename them.
E.SlotTypes = {
	Helmet = { name = "Helmet" },
	Chest = { name = "Chestpiece" },
	Underarmor = { name = "Underarmour", note = "Worn beneath the chestpiece" },
	Belt = { name = "Belt" },
	Gloves = { name = "Gloves" },
	Pants = { name = "Pants" },
	Boots = { name = "Boots" },
	Ring = { name = "Ring" },
	Accessory = { name = "Accessory" },
}

E.Slots = {} -- { id =, type =, index = } in display order
E.SlotById = {}
local function addSlot(id, type, index)
	local s = { id = id, type = type, index = index }
	table.insert(E.Slots, s)
	E.SlotById[id] = s
end
for _, t in ipairs({ "Helmet", "Chest", "Underarmor", "Belt", "Gloves", "Pants", "Boots" }) do addSlot(t, t) end
for i = 1, E.CFG.RingSlots do addSlot("Ring" .. i, "Ring", i) end
for i = 1, E.CFG.AccessorySlots do addSlot("Accessory" .. i, "Accessory", i) end

-- Stats in display order. fmt: how a value reads; better: higher is better.
E.Stats = {
	{ id = "Armor", name = "Armour", fmt = "%d" },
	{ id = "Poise", name = "Poise", fmt = "%d" },
	{ id = "Health", name = "Health", fmt = "%d" },
	{ id = "Resolve", name = "Resolve", fmt = "%d" },
	{ id = "Ward", name = "Ward", fmt = "%d" },
	{ id = "Speed", name = "Speed", fmt = "%+.1f" },
}

---------------------------------------------------------------------------
-- Palettes for the drawn armor
---------------------------------------------------------------------------
local LINEN, WOOL, LEATHER, DARKLEATHER = hex("#d9cdb4"), hex("#6b5a46"), hex("#7a5434"), hex("#4a3424")
local IRON, STEEL, BRASS, GILT = hex("#6d6a66"), hex("#9aa0a6"), hex("#b08d48"), hex("#c9a14a")
local SAGE, CRIMSON = hex("#55705c"), hex("#7e2421")

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
E.Items = {
	-- The Ringbearer Ring: in ring slot 1 for good. Not a pack item.
	RingbearerRing = {
		name = "Ringbearer Ring", kind = "ring", slot = "Ring", rarity = "unique", stack = 1, weight = 0,
		locked = true, icon = "ring", iconColor = GILT,
		caption = "Ring · bound",
		desc = "Given by the Carriage to every soul it brings back. It cracks each time you are executed; on the fifth crack it shatters. It cannot be taken off.",
		stats = {},
		look = { color = GILT, gem = hex("#f4ecdc"), glow = true },
	},

	-- Wayfarer: light leather, for the road
	WayfarerHood = {
		name = "Wayfarer Hood", kind = "armor", slot = "Helmet", set = "Wayfarer", rarity = "common", stack = 1, weight = 1,
		caption = "Helmet · leather", hidesHair = true,
		desc = "Oiled leather and a wool lining. Keeps the Orchard rain off and the wind out of your ears.",
		stats = { Armor = 2, Resolve = 2 },
		look = { style = "leather", color = LEATHER, trim = DARKLEATHER, hood = true },
	},
	WayfarerJerkin = {
		name = "Wayfarer Jerkin", kind = "armor", slot = "Chest", set = "Wayfarer", rarity = "common", stack = 1, weight = 4,
		caption = "Chestpiece · leather",
		desc = "Boiled leather over the chest and back, laced at the sides so it fits anyone the Carriage brings.",
		stats = { Armor = 6, Poise = 2 },
		look = { style = "leather", color = LEATHER, trim = DARKLEATHER },
	},
	WayfarerGloves = {
		name = "Wayfarer Gloves", kind = "armor", slot = "Gloves", set = "Wayfarer", rarity = "common", stack = 1, weight = 0.5,
		caption = "Gloves · leather",
		desc = "Soft enough to string a bow, stiff enough to catch a rope.",
		stats = { Armor = 1 },
		look = { style = "leather", color = DARKLEATHER, trim = LEATHER },
	},
	WayfarerTrousers = {
		name = "Wayfarer Trousers", kind = "armor", slot = "Pants", set = "Wayfarer", rarity = "common", stack = 1, weight = 2,
		caption = "Pants · cloth",
		desc = "Heavy wool with leather knees.",
		stats = { Armor = 3 },
		look = { style = "cloth", color = WOOL, trim = LEATHER },
	},
	WayfarerBoots = {
		name = "Wayfarer Boots", kind = "armor", slot = "Boots", set = "Wayfarer", rarity = "common", stack = 1, weight = 1.5,
		caption = "Boots · leather",
		desc = "Resoled more times than anyone remembers.",
		stats = { Armor = 2, Speed = 0.5 },
		look = { style = "leather", color = DARKLEATHER, trim = LEATHER },
	},

	-- Orchard Warden: mail, the road wardens' issue
	WardenCoif = {
		name = "Warden Coif", kind = "armor", slot = "Helmet", set = "Warden", rarity = "uncommon", stack = 1, weight = 2.5,
		caption = "Helmet · mail", hidesHair = true,
		desc = "A mail hood over an arming cap, as the wardens of the Gilded Path wear it.",
		stats = { Armor = 4, Poise = 2 },
		look = { style = "mail", color = IRON, trim = SAGE, coif = true },
	},
	WardenHauberk = {
		name = "Warden Hauberk", kind = "armor", slot = "Chest", set = "Warden", rarity = "uncommon", stack = 1, weight = 9,
		caption = "Chestpiece · mail",
		desc = "Riveted rings to the thigh, a sage surcoat over it. Heavy on the shoulders, light on the conscience.",
		stats = { Armor = 12, Poise = 6, Speed = -0.5 },
		look = { style = "mail", color = IRON, trim = SAGE, surcoat = SAGE, pauldrons = true },
	},
	WardenGauntlets = {
		name = "Warden Gauntlets", kind = "armor", slot = "Gloves", set = "Warden", rarity = "uncommon", stack = 1, weight = 1.5,
		caption = "Gloves · mail",
		desc = "Mail mittens on leather gloves, with a steel plate over the knuckles.",
		stats = { Armor = 3, Poise = 1 },
		look = { style = "mail", color = IRON, trim = LEATHER },
	},
	WardenChausses = {
		name = "Warden Chausses", kind = "armor", slot = "Pants", set = "Warden", rarity = "uncommon", stack = 1, weight = 5,
		caption = "Pants · mail",
		desc = "Mail leggings laced to a belt under the hauberk.",
		stats = { Armor = 6, Poise = 2 },
		look = { style = "mail", color = IRON, trim = LEATHER },
	},
	WardenSabatons = {
		name = "Warden Boots", kind = "armor", slot = "Boots", set = "Warden", rarity = "uncommon", stack = 1, weight = 2,
		caption = "Boots · leather and steel",
		desc = "Riding boots with steel shin plates.",
		stats = { Armor = 3, Poise = 1 },
		look = { style = "leather", color = DARKLEATHER, trim = STEEL, greaves = true },
	},

	-- Gilded Vanguard: plate, rare and heavy
	VanguardHelm = {
		name = "Vanguard Helm", kind = "armor", slot = "Helmet", set = "Vanguard", rarity = "legendary", stack = 1, weight = 5,
		caption = "Helmet · plate", hidesHair = true,
		desc = "A closed helm with a gilt crest, from the armouries of Auramvale.",
		stats = { Armor = 8, Poise = 5, Ward = 2 },
		look = { style = "plate", color = STEEL, trim = GILT, visor = true, crest = CRIMSON },
	},
	VanguardCuirass = {
		name = "Vanguard Cuirass", kind = "armor", slot = "Chest", set = "Vanguard", rarity = "legendary", stack = 1, weight = 16,
		caption = "Chestpiece · plate",
		desc = "Breastplate, backplate and pauldrons, edged in gilt. Every Ringbearer who has worn it has died in it at least once.",
		stats = { Armor = 22, Poise = 12, Speed = -1 },
		look = { style = "plate", color = STEEL, trim = GILT, pauldrons = true },
	},
	VanguardGauntlets = {
		name = "Vanguard Gauntlets", kind = "armor", slot = "Gloves", set = "Vanguard", rarity = "legendary", stack = 1, weight = 2.5,
		caption = "Gloves · plate",
		desc = "Fingered plate gauntlets with gilt cuffs.",
		stats = { Armor = 5, Poise = 2 },
		look = { style = "plate", color = STEEL, trim = GILT },
	},
	VanguardGreaves = {
		name = "Vanguard Greaves", kind = "armor", slot = "Pants", set = "Vanguard", rarity = "legendary", stack = 1, weight = 9,
		caption = "Pants · plate",
		desc = "Cuisses, poleyns and greaves over padded hose.",
		stats = { Armor = 10, Poise = 6, Speed = -0.5 },
		look = { style = "plate", color = STEEL, trim = GILT },
	},
	VanguardSabatons = {
		name = "Vanguard Sabatons", kind = "armor", slot = "Boots", set = "Vanguard", rarity = "legendary", stack = 1, weight = 3,
		caption = "Boots · plate",
		desc = "Articulated steel shoes. Loud on cobbles.",
		stats = { Armor = 5, Poise = 2 },
		look = { style = "plate", color = STEEL, trim = GILT },
	},

	-- Underarmor, worn beneath the chestpiece
	LinenShirt = {
		name = "Linen Undershirt", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 0.5,
		caption = "Underarmour · cloth",
		desc = "A long-sleeved shirt of undyed linen. Everyone starts somewhere.",
		stats = { Resolve = 2 },
		look = { style = "cloth", color = LINEN, trim = LINEN },
	},
	Gambeson = {
		name = "Quilted Gambeson", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 3,
		caption = "Underarmour · padded",
		desc = "Layers of quilted linen. Under mail it stops the rings from being driven into you.",
		stats = { Armor = 4, Poise = 3 },
		look = { style = "cloth", color = hex("#b9a27c"), trim = hex("#8c7655"), quilted = true },
	},

	-- Belts
	LeatherBelt = {
		name = "Leather Belt", kind = "armor", slot = "Belt", rarity = "common", stack = 1, weight = 0.5,
		caption = "Belt",
		desc = "Brass buckle, room for a pouch.",
		stats = { Resolve = 1 },
		look = { style = "leather", color = DARKLEATHER, trim = BRASS },
	},
	WardenBelt = {
		name = "Warden's Sword Belt", kind = "armor", slot = "Belt", set = "Warden", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Belt",
		desc = "A broad belt with a sage-dyed tassel, the mark of a road warden.",
		stats = { Poise = 2, Resolve = 2 },
		look = { style = "leather", color = DARKLEATHER, trim = SAGE, tassel = SAGE },
	},

	-- Rings (slots 2-5)
	IronBand = {
		name = "Iron Band", kind = "ring", slot = "Ring", rarity = "common", stack = 1, weight = 0.05,
		icon = "ring", iconColor = IRON, caption = "Ring",
		desc = "Plain iron. Some say it keeps the fey honest.",
		stats = { Ward = 1 },
		look = { color = IRON },
	},
	OrchardRing = {
		name = "Ring of the Orchard", kind = "ring", slot = "Ring", rarity = "uncommon", stack = 1, weight = 0.05,
		icon = "ring", iconColor = SAGE, caption = "Ring",
		desc = "A copper ring set with a green stone, cut like an apple seed.",
		stats = { Health = 5 },
		look = { color = BRASS, gem = hex("#5f9a6a") },
	},
	SangrataSignet = {
		name = "Sangrata Signet", kind = "ring", slot = "Ring", rarity = "rare", stack = 1, weight = 0.05,
		icon = "ring", iconColor = CRIMSON, caption = "Ring",
		desc = "The seal of one of the ten Houses of Vessina Sangrata. Which one is scratched off.",
		stats = { Resolve = 4, Ward = 2 },
		look = { color = hex("#2c2624"), gem = CRIMSON },
	},

	-- Accessories (4 slots)
	TravelCloak = {
		name = "Traveler's Cloak", kind = "accessory", slot = "Accessory", rarity = "common", stack = 1, weight = 1.5,
		icon = "cloak", iconColor = WOOL, caption = "Accessory · cloak",
		desc = "A hooded wool cloak, pinned at the shoulder.",
		stats = { Ward = 1 },
		look = { kind = "cloak", color = WOOL, trim = BRASS },
	},
	WardenCloak = {
		name = "Warden's Cloak", kind = "accessory", slot = "Accessory", set = "Warden", rarity = "uncommon", stack = 1, weight = 1.5,
		icon = "cloak", iconColor = SAGE, caption = "Accessory · cloak",
		desc = "Sage wool with an iron clasp: the Gilded Path is under watch.",
		stats = { Ward = 2, Poise = 1 },
		look = { kind = "cloak", color = SAGE, trim = IRON },
	},
	AshPendant = {
		name = "Ash Pendant", kind = "accessory", slot = "Accessory", rarity = "rare", stack = 1, weight = 0.1,
		icon = "pendant", iconColor = hex("#9a8f86"), caption = "Accessory · amulet",
		desc = "A sliver of the ash that buried the old city, sealed in glass.",
		stats = { Ward = 3, Health = 3 },
		look = { kind = "pendant", color = hex("#9a8f86"), trim = GILT },
	},
	HuntersCharm = {
		name = "Hunter's Charm", kind = "accessory", slot = "Accessory", rarity = "common", stack = 1, weight = 0.1,
		icon = "charm", iconColor = hex("#d9cdb4"), caption = "Accessory · charm",
		desc = "A wolf's tooth on a thong, hung from the belt.",
		stats = { Speed = 0.5 },
		look = { kind = "charm", color = hex("#e8ddc8"), trim = LEATHER },
	},
}

-- every equippable item takes one pack slot and never stacks
for id, def in pairs(E.Items) do
	def.id = id
	def.stack = 1
	def.icon = def.icon or ("armor_" .. string.lower(def.slot))
	def.iconColor = def.iconColor or (def.look and def.look.color)
end

---------------------------------------------------------------------------
-- Sets: bonuses by pieces worn
---------------------------------------------------------------------------
E.Sets = {
	Wayfarer = {
		name = "Wayfarer",
		bonuses = {
			{ pieces = 2, stats = { Resolve = 5 }, text = "+5 Resolve" },
			{ pieces = 4, stats = { Speed = 1 }, text = "+1 Speed" },
		},
	},
	Warden = {
		name = "Orchard Warden",
		bonuses = {
			{ pieces = 2, stats = { Poise = 5 }, text = "+5 Poise" },
			{ pieces = 4, stats = { Armor = 10 }, text = "+10 Armour" },
			{ pieces = 6, stats = { Ward = 4, Health = 10 }, text = "+4 Ward, +10 Health" },
		},
	},
	Vanguard = {
		name = "Gilded Vanguard",
		bonuses = {
			{ pieces = 3, stats = { Poise = 15 }, text = "+15 Poise" },
			{ pieces = 5, stats = { Health = 20, Ward = 5 }, text = "+20 Health, +5 Ward" },
		},
	},
}
-- how many pieces each set has (for "2 / 5")
for id, set in pairs(E.Sets) do
	set.id = id
	set.size = 0
	for _, def in pairs(E.Items) do
		if def.set == id then set.size += 1 end
	end
end

---------------------------------------------------------------------------
-- What a new character wears, and the test kit given in Studio
---------------------------------------------------------------------------
E.Starter = { Underarmor = "LinenShirt", Pants = "WayfarerTrousers", Boots = "WayfarerBoots", Belt = "LeatherBelt" }
E.DevKit = {
	"WayfarerHood", "WayfarerJerkin", "WayfarerGloves",
	"WardenCoif", "WardenHauberk", "WardenGauntlets", "WardenChausses", "WardenSabatons", "WardenBelt", "WardenCloak",
	"VanguardHelm", "VanguardCuirass", "VanguardGauntlets", "VanguardGreaves", "VanguardSabatons",
	"Gambeson", "IronBand", "OrchardRing", "SangrataSignet", "TravelCloak", "AshPendant", "HuntersCharm",
}

---------------------------------------------------------------------------
-- Helpers (server and client)
---------------------------------------------------------------------------
function E.isEquipment(def)
	return type(def) == "table" and (def.kind == "armor" or def.kind == "ring" or def.kind == "accessory") and def.slot ~= nil
end

-- Does item def fit in slot id?
function E.fits(def, slotId)
	local slot = E.SlotById[slotId]
	if not (slot and E.isEquipment(def)) then return false end
	if slotId == "Ring1" then return def.id == E.CFG.LockedRing end
	if def.locked then return false end
	return def.slot == slot.type
end

-- The slots an item could go in, in order (first free one is picked on click).
function E.slotsFor(def)
	local out = {}
	for _, s in ipairs(E.Slots) do
		if E.fits(def, s.id) then table.insert(out, s.id) end
	end
	return out
end

-- equipment = { [slotId] = { id = itemId } or false }
local function itemAt(equipment, slotId)
	if slotId == "Ring1" then return E.Items[E.CFG.LockedRing] end
	local e = equipment and equipment[slotId]
	return e and E.Items[e.id] or nil
end
E.itemAt = itemAt

-- Pieces worn per set, and the bonuses that are active.
function E.setsWorn(equipment)
	local count = {}
	for _, s in ipairs(E.Slots) do
		local def = itemAt(equipment, s.id)
		if def and def.set then count[def.set] = (count[def.set] or 0) + 1 end
	end
	local out = {}
	for setId, n in pairs(count) do
		local set = E.Sets[setId]
		if set then
			local active = {}
			for _, b in ipairs(set.bonuses) do
				table.insert(active, { pieces = b.pieces, text = b.text, on = n >= b.pieces, stats = b.stats })
			end
			table.insert(out, { id = setId, name = set.name, worn = n, size = set.size, bonuses = active })
		end
	end
	table.sort(out, function(a, b) return a.worn > b.worn end)
	return out
end

-- Total stats from every worn item plus active set bonuses.
function E.totals(equipment)
	local t = {}
	for _, st in ipairs(E.Stats) do t[st.id] = 0 end
	for _, s in ipairs(E.Slots) do
		local def = itemAt(equipment, s.id)
		if def and def.stats then
			for k, v in pairs(def.stats) do t[k] = (t[k] or 0) + v end
		end
	end
	for _, set in ipairs(E.setsWorn(equipment)) do
		for _, b in ipairs(set.bonuses) do
			if b.on then
				for k, v in pairs(b.stats) do t[k] = (t[k] or 0) + v end
			end
		end
	end
	return t
end

-- Totals if item def were put in slotId (nil def = slot emptied).
function E.totalsWith(equipment, slotId, def)
	local copy = {}
	for k, v in pairs(equipment or {}) do copy[k] = v end
	copy[slotId] = def and { id = def.id } or false
	return E.totals(copy)
end

-- Weight of everything worn (counts toward the carry limit).
function E.weight(equipment)
	local w = 0
	for _, s in ipairs(E.Slots) do
		local def = itemAt(equipment, s.id)
		if def then w += def.weight or 0 end
	end
	return w
end

function E.newEquipment()
	local eq = {}
	for _, s in ipairs(E.Slots) do eq[s.id] = false end
	for slotId, id in pairs(E.Starter) do
		if E.Items[id] then eq[slotId] = { id = id } end
	end
	return eq
end

-- DataStore-safe copies (no holes: empty = 0)
function E.pack(equipment)
	local out = {}
	for _, s in ipairs(E.Slots) do
		local e = equipment and equipment[s.id]
		out[s.id] = (e and s.id ~= "Ring1") and { id = e.id } or 0
	end
	return out
end
function E.unpack(raw)
	if type(raw) ~= "table" then return E.newEquipment() end
	local eq = {}
	for _, s in ipairs(E.Slots) do
		local e = raw[s.id]
		local def = type(e) == "table" and E.Items[e.id]
		eq[s.id] = (def and s.id ~= "Ring1" and E.fits(def, s.id)) and { id = e.id } or false
	end
	return eq
end

return E
]==========])
put("StarterPlayer.StarterPlayerScripts.MenuClient", "LocalScript", 2262996549, [==========[
-- Elysium: Ringbearers — title menu, characters and pause menu (client)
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

-- The title column sits on a plate docked to the left edge, so the title and
-- the menu read over any scenery and the rest of the scene stays clear.
local vignette = UI.new("Frame", {
	Name = "Plate",
	BackgroundColor3 = C.HudPlate,
	BackgroundTransparency = UI.Alpha.HudPlate,
	BorderSizePixel = 0,
	Size = UDim2.new(0, 760, 1, 0),
	Parent = menu,
})
UI.new("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0),
	Size = UDim2.new(0, 1, 1, 0),
	BackgroundColor3 = C.Rule,
	BorderSizePixel = 0,
	Parent = vignette,
})
-- the full seal: the title screen alone may use the foil
do
	local key = UI.Image.SealFoil ~= "" and "SealFoil" or "Seal"
	UI.image(key, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -40, 0, 40), Size = UDim2.fromOffset(96, 96), Parent = vignette })
end

local column = UI.new("Frame", {
	Name = "Column",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 140, 0.5, -10),
	Size = UDim2.fromOffset(560, 660),
	BackgroundTransparency = 1,
	Parent = menu,
})
UI.list(column, 0)

local eyebrow = UI.text("Eyebrow", "The Orchard  ·  103 M.", { LayoutOrder = 1, TextColor3 = C.Wine, Parent = column })
local title = UI.text("Hero", "Elysium", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 112), Parent = column })
local subtitle = UI.text("Eyebrow", "Ringbearers", {
	LayoutOrder = 3,
	TextSize = 16,
	TextColor3 = C.InkSoft,
	Size = UDim2.new(1, 0, 0, 34),
	Parent = column,
})
UI.divider({ LayoutOrder = 4, Size = UDim2.fromOffset(420, 26) }, { wedge = true }).Parent = column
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

local racePreviewObj -- [ElysiumEquip] body preview in character creation
local function clearSide()
	if racePreviewObj then racePreviewObj:destroy() racePreviewObj = nil end
	local rp = menu:FindFirstChild("RacePreview")
	if rp then rp:Destroy() end
	for _, c in ipairs(side:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
end

local function sideHeader(text, order)
	UI.text("WindowTitle", text, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 34), Parent = side })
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
	-- an effect's hue says what it is: pale ink is physical force, alarm is danger
	for i, t in ipairs({
		{ "Light attack", C.Ink },
		{ "Heavy attack", C.Alarm },
		{ "Block", C.InkSoft },
		{ "Stagger", C.Alarm },
		{ "Parry", C.Ink },
	}) do
		local item = UI.new("Frame", { LayoutOrder = i, BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), Parent = tells })
		UI.list(item, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		UI.new("Frame", { LayoutOrder = 1, Size = UDim2.fromOffset(4, 10), BackgroundColor3 = t[2], BorderSizePixel = 0, Parent = item })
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
			BackgroundColor3 = i <= cracks and C.Alarm or C.InkSoft,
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
		})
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
		TextColor3 = c.shattered and C.Alarm or C.InkSoft,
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
		UI.text("Caption", "+ " .. r.passive, { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 14), TextColor3 = C.Verdigris, Parent = card })
		UI.text("Caption", "\u{2212} " .. r.drawback, { Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 14), TextColor3 = C.Danger, Parent = card })
		local mark = UI.new("Frame", {
			-- selected: a wine border on a wine-wash ground
			Position = UDim2.fromOffset(-14, -8),
			Size = UDim2.new(1, 28, 1, 16),
			BackgroundColor3 = C.Wine,
			BackgroundTransparency = UI.Alpha.Wash,
			BorderSizePixel = 0,
			ZIndex = 0,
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
	-- [ElysiumEquip] skin tone and a live preview of the people's body
	local RB = require(ReplicatedStorage:WaitForChild("RaceBodies"))
	local PreviewMod = require(ReplicatedStorage:WaitForChild("CharacterPreview"))
	local skin = 1
	spacer(30, 6)
	UI.text("Label", "Skin", { LayoutOrder = 31, Parent = side })
	local swatchRow = UI.new("Frame", { LayoutOrder = 32, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38), Parent = side })
	UI.list(swatchRow, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local buildLabel = UI.text("Caption", "", { LayoutOrder = 33, Parent = side })
	local box3d = UI.panel({
		Name = "RacePreview",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -700, 0.5, 0),
		Size = UDim2.fromOffset(380, 620),
		Parent = menu,
	})
	UI.text("Caption", "Drag to turn", { Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(200, 14), ZIndex = 3, Parent = box3d })
	racePreviewObj = PreviewMod.new(box3d)
	racePreviewObj:captureWheel(true)
	local rigShown, tries = nil, 0
	local function refreshLook()
		local r = RB.get(chosen)
		if skin > #r.skins then skin = 1 end
		for _, ch in ipairs(swatchRow:GetChildren()) do
			if ch:IsA("GuiObject") then ch:Destroy() end
		end
		for i, s in ipairs(r.skins) do
			local sw = UI.new("TextButton", {
				LayoutOrder = i, AutoButtonColor = false, Text = "", Size = UDim2.fromOffset(34, 34),
				BackgroundColor3 = s.color, BorderSizePixel = 0, Parent = swatchRow,
			})
			UI.corner(sw, 2)
			UI.stroke(sw, i == skin and C.Wine or C.Rule, i == skin and 2 or 1)
			UI.selectable(sw)
			sw.Activated:Connect(function()
				skin = i
				refreshLook()
			end)
		end
		buildLabel.Text = ("%s  ·  %s  ·  about %.1f m"):format(r.skins[skin].name, r.build, RB.heightStuds(chosen) / 3)
		if not racePreviewObj then return end
		local rigs = ReplicatedStorage:FindFirstChild("RaceBodyRigs")
		local rig = rigs and rigs:FindFirstChild(chosen)
		if rig then
			if rigShown ~= chosen then
				rigShown = chosen
				racePreviewObj:setModel(rig:Clone())
			end
			if racePreviewObj.model then RB.decorate(racePreviewObj.model, chosen, { skin = skin }) end
		elseif tries < 10 then
			-- the server is still building the preview bodies
			tries += 1
			task.delay(1, function() if racePreviewObj then refreshLook() end end)
		end
	end
	local basePaint = paint
	paint = function()
		basePaint()
		refreshLook()
	end
	refreshLook()
	spacer(40, 6)
	local err = UI.text("Small", "", { LayoutOrder = 41, TextColor3 = C.Danger, Parent = side })
	local row = UI.new("Frame", { LayoutOrder = 42, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 42), Parent = side })
	UI.list(row, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	local busyCreate = false
	local confirm = UI.button("Board the Carriage", function()
		if busyCreate then return end
		busyCreate = true
		err.Text = ""
		local ok, res = ask("Create", slot, box.Text, chosen, { skin = skin })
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
			label.Position = UDim2.fromOffset(-8, 0)
			task.delay(0.3 + 0.07 * i, function()
				UI.tween(label, UI.Motion.Base, { TextTransparency = 0, Position = UDim2.fromOffset(0, 0) })
			end)
		end
	end
	vignette.BackgroundTransparency = 1
	UI.tween(vignette, UI.Motion.Panel, { BackgroundTransparency = UI.Alpha.HudPlate })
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
]==========])
put("StarterPlayer.StarterPlayerScripts.HUDClient", "LocalScript", 1343948262, [==========[
-- Elysium: Ringbearers — in-game HUD (client)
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
-- Vitals, bottom left: the Bars block on a hud-plate. Health is wine,
-- Poise is verdigris, Resolve is tide; each row carries its word and value.
---------------------------------------------------------------------------
local M = UI.Size.HudMargin
local VITALS_W = 320
local vitals = UI.panel({
	Name = "Vitals",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, M, 1, -M),
	Size = UDim2.fromOffset(VITALS_W, 112),
	Parent = root,
}, { plate = true })

local nameLabel = UI.text("CardTitle", player.DisplayName, {
	Position = UDim2.fromOffset(12, 8),
	Size = UDim2.fromOffset(VITALS_W - 110, 22),
	TextTruncate = Enum.TextTruncate.AtEnd,
	Parent = vitals,
})
local weaponLabel = UI.text("HudLabel", "Ringbearer", {
	Position = UDim2.fromOffset(12, 30),
	Size = UDim2.fromOffset(VITALS_W - 110, 14),
	Parent = vitals,
})

-- the ring: five upright marks, one for each crack it can take
local ring = UI.new("Frame", {
	Name = "Ring",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 10),
	Size = UDim2.fromOffset(86, 14),
	BackgroundTransparency = 1,
	Parent = vitals,
})
UI.list(ring, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
UI.text("HudLabel", "Ring", { LayoutOrder = 0, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 14), Parent = ring })
local pips = {}
for i = 1, 5 do
	pips[i] = UI.new("Frame", {
		LayoutOrder = i,
		Size = UDim2.fromOffset(4, 12),
		BackgroundColor3 = C.InkSoft,
		BorderSizePixel = 0,
		Parent = ring,
	})
end
local crackCount = UI.text("HudValue", "0", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 28),
	Size = UDim2.fromOffset(86, 14),
	TextXAlignment = Enum.TextXAlignment.Right,
	Visible = false, -- the marks carry it; kept for scripts that set its text
	Parent = vitals,
})

local KEY_W, VALUE_W = 58, 62
local function barBlock(y, label, color)
	UI.text("HudLabel", label, {
		Position = UDim2.fromOffset(12, y),
		Size = UDim2.fromOffset(KEY_W, UI.Size.BarHeight),
		Parent = vitals,
	})
	local value = UI.text("HudValue", "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, y),
		Size = UDim2.fromOffset(VALUE_W, UI.Size.BarHeight),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = vitals,
	})
	local bar = UI.bar(color, UI.Size.BarHeight, {
		Position = UDim2.fromOffset(12 + KEY_W, y),
		Size = UDim2.fromOffset(VITALS_W - 24 - KEY_W - VALUE_W - 8, UI.Size.BarHeight),
		Parent = vitals,
	})
	return bar, value
end

local hpBar, hpValue = barBlock(54, "Health", C.Health)
local poiseBar, poiseValue = barBlock(72, "Poise", C.Poise)
local resBar, resValue = barBlock(90, "Resolve", C.Resolve)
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
	Position = UDim2.fromOffset(0, 48),
	Size = UDim2.new(1, 0, 0, 60),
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
-- Combat state and call-outs. The centre of the screen belongs to the
-- world: both sit low, as plain words with a world halo. An effect's hue
-- says what it is: pale ink is physical force, alarm is trouble.
---------------------------------------------------------------------------
local STATE_COLORS = {
	stunned = C.Alarm, staggered = C.Alarm, downed = C.Alarm, dead = C.Alarm,
	windup = C.Ink, recovery = C.InkSoft, blocking = C.Ink,
}
local stateLabel = UI.text("HudLabel", "", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -204),
	Size = UDim2.fromOffset(400, 16),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextSize = 12,
	Parent = root,
})
UI.halo(stateLabel)

local popup = UI.text("Judgement", "", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -226),
	Size = UDim2.fromOffset(700, 34),
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = root,
})
UI.halo(popup)
local popupToken = 0
local function showPopup(text, color)
	popupToken += 1
	local token = popupToken
	popup.Text = UI.styleText("Judgement", text)
	popup.TextColor3 = color or C.Ink
	popup.TextTransparency = 0
	task.delay(0.6, function()
		if popupToken ~= token then return end
		UI.tween(popup, UI.Motion.Panel, { TextTransparency = 1 })
		task.delay(UI.Motion.Panel, function()
			if popupToken == token then popup.Text = "" end
		end)
	end)
end

---------------------------------------------------------------------------
-- Control hints, bottom right
---------------------------------------------------------------------------
local hints = UI.new("Frame", {
	Name = "Hints",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -UI.Size.HudMargin, 1, -UI.Size.HudMargin),
	Size = UDim2.fromOffset(200, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = C.HudPlate,
	BackgroundTransparency = UI.Alpha.HudPlate,
	BorderSizePixel = 0,
	Parent = root,
})
UI.stroke(hints, C.Rule)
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
		TextColor3 = C.InkSoft,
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
		vitals.Position = UDim2.fromOffset(M, 70)
	else
		vitals.AnchorPoint = Vector2.new(0, 1)
		vitals.Position = UDim2.new(0, M, 1, -M)
	end
	applyHints()
end
applyLayout()
UI.InputModeChanged:Connect(applyLayout)

---------------------------------------------------------------------------
-- Place title cards, top centre ("entering Hearthholm")
---------------------------------------------------------------------------
-- The RegionTitle: the kind of place over its name, drawn on the world with
-- a halo, and the wedge rule under it drawing from the centre outward.
local card = UI.new("Frame", {
	Name = "PlaceCard",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.1),
	Size = UDim2.fromOffset(900, 110),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = root,
})
local cardEyebrow = UI.text("Eyebrow", "", {
	Size = UDim2.new(1, 0, 0, 18),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = C.InkSoft,
	Parent = card,
})
UI.halo(cardEyebrow)
local cardTitle = UI.text("RegionTitle", "", {
	Position = UDim2.fromOffset(0, 22),
	Size = UDim2.new(1, 0, 0, 52),
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = card,
})
UI.halo(cardTitle)
local cardLine = UI.divider({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 84),
	Size = UDim2.fromOffset(420, 9),
	ClipsDescendants = true,
	Parent = card,
}, { wedge = true, color = C.InkFaint })
local cardToken = 0
local function showPlace(name, kind)
	cardToken += 1
	local token = cardToken
	-- "HearthholmSpawn" -> "Hearthholm"; split CamelCase into words
	local pretty = name:gsub("Spawn$", ""):gsub("(%l)(%u)", "%1 %2")
	cardTitle.Text = UI.styleText("RegionTitle", pretty)
	cardEyebrow.Text = UI.styleText("Eyebrow", kind ~= "" and kind or "Aster Eve")
	card.Visible = true
	for _, t in ipairs({ cardTitle, cardEyebrow }) do
		t.TextTransparency = 1
		UI.tween(t, UI.Motion.Reveal, { TextTransparency = 0 })
	end
	cardLine.Size = UDim2.fromOffset(0, 9)
	UI.tween(cardLine, UI.Motion.Reveal, { Size = UDim2.fromOffset(420, 9) })
	task.delay(UI.Motion.Reveal + 3, function()
		if cardToken ~= token then return end
		for _, t in ipairs({ cardTitle, cardEyebrow }) do
			UI.tween(t, UI.Motion.Reveal, { TextTransparency = 1 })
		end
		task.delay(UI.Motion.Reveal, function()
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
}, { plate = true })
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
	Parent = channel,
})
UI.halo(channelLabel)
local channelBar = UI.bar(C.InkSoft, 4, { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 4), Parent = channel })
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
			channelLabel.Text = UI.styleText("Caption", a == "Bandage" and "Binding wounds" or ("Using " .. def.name))
			channel.Visible = true
			channelBar.fill.Size = UDim2.fromScale(0, 1)
			UI.tweenLinear(channelBar.fill, b, { Size = UDim2.fromScale(1, 1) })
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
		if a == char then showPopup("Parry", C.Ink)
		elseif b == char then showPopup("Parried", C.Alarm) end
	elseif event == "Knockback" then
		showPopup("Pushed back", C.Alarm)
	elseif event == "Pushed" then
		if b == char then showPopup("Finisher", C.Ink) end
	elseif event == "GuardBreak" then
		if a == char then showPopup("Guard broken", C.Alarm)
		else showPopup("Guard break", C.Ink) end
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
	-- under a quarter the value turns alarm; the fill does not flash or pulse
	hpValue.TextColor3 = (hp / math.max(1, maxHp) < 0.25) and C.Alarm or C.Ink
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
		stateLabel.Text = UI.styleText("HudLabel", state)
		stateLabel.TextColor3 = STATE_COLORS[state] or C.Ink
	end

	local weapon = char:GetAttribute("Weapon")
	local wdef = weapon and ITEMS.Items[weapon]
	weaponLabel.Text = UI.styleText("HudLabel", (wdef and wdef.name) or (weapon == "Fists" and "Bare hands") or "Ringbearer")
	nameLabel.Text = player:GetAttribute("CharacterName") or player.DisplayName

	local cracks = player:GetAttribute("RingCracks") or 0
	if cracks ~= lastCracks then
		for i, pip in ipairs(pips) do
			local cracked = i <= cracks
			UI.tween(pip, UI.Motion.Base, { BackgroundColor3 = cracked and C.Alarm or C.InkSoft })
		end
		crackCount.Text = tostring(5 - cracks)
		if lastCracks >= 0 and cracks > lastCracks then showPopup("Your ring cracks", C.Alarm) end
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
]==========])
put("StarterPlayer.StarterPlayerScripts.InventoryClient", "LocalScript", 2361623717, [==========[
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
			if v and v ~= 0 then table.insert(stats, { k == "Armor" and "Armour" or k, (k == "Speed" and "%+.1f" or "%d"):format(v) }) end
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
		caption = def.caption or def.kind,
		grade = def.grade or def.rarity,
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
	-- the held weapon: a wine border on a wine-wash ground
	local mark = UI.new("Frame", {
		Name = "Held",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.Wine,
		BackgroundTransparency = UI.Alpha.Wash,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 0,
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
	-- the border carries the grade from Fine upward; the wedges count it
	local grade = s and DEF[s.id] and (DEF[s.id].grade or DEF[s.id].rarity)
	local color = ((picked == entry or held) and C.Wine) or (entry.hovered and C.WineSoft) or (grade and UI.gradeBorder(grade)) or C.Rule
	entry.stroke.Color = color
	entry.stroke.Thickness = 1
	entry.button.BackgroundTransparency = 0
	local gradeKey = grade and UI.gradeKey(grade) or nil
	if entry.gradeKey ~= gradeKey then
		entry.gradeKey = gradeKey
		local old = entry.button:FindFirstChild("Grade")
		if old then old:Destroy() end
		if gradeKey then
			UI.grade(gradeKey, {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 4, 1, -4),
				ZIndex = 3,
				Parent = entry.button,
			}, { pips = true, size = 7 })
		end
	end
end

---------------------------------------------------------------------------
-- Hotbar (HUD layer)
---------------------------------------------------------------------------
local hudRoot, hudGui = UI.screen("ElysiumHotbar", 11)
local hotbar = UI.new("Frame", {
	Name = "Hotbar",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -UI.Size.HudMargin),
	Size = UDim2.fromOffset(0, UI.Size.Slot),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundTransparency = 1,
	Parent = hudRoot,
})
UI.list(hotbar, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
local hudSlots = {}
for i = 1, ITEMS.BarSize do
	hudSlots[i] = makeSlot(hotbar, UI.Size.Slot, "bar", i, i, { LayoutOrder = i })
	hudSlots[i].button.Selectable = false
end
local heldName = UI.text("Label", "", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -100),
	Size = UDim2.fromOffset(400, 18),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = C.Ink,
	TextTransparency = 1,
	Parent = hudRoot,
})
UI.halo(heldName)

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
	BackgroundTransparency = 1, -- the world is never dimmed behind a menu
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
	Parent = invRoot,
})

local PANEL_W, PANEL_H = 960, 600
local panel = UI.panel({
	Name = "Inventory",
	-- docked left: the character and the world stay visible beside it
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0),
	Size = UDim2.fromOffset(PANEL_W, PANEL_H),
	Parent = invRoot,
})
local panelScale = UI.new("UIScale", { Parent = panel })

-- header
UI.text("WindowTitle", "Inventory", { Position = UDim2.fromOffset(32, 20), Size = UDim2.fromOffset(400, 44), Parent = panel })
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
local heldCaption = UI.text("Caption", "", { Position = UDim2.fromOffset(16, 166), Size = UDim2.new(1, -32, 0, 16), Parent = heldCard })
local heldStats = UI.new("Frame", { Position = UDim2.fromOffset(16, 192), Size = UDim2.new(1, -32, 0, 100), BackgroundTransparency = 1, Parent = heldCard })
UI.list(heldStats, 2)

UI.text("Label", "Ring", { Position = UDim2.fromOffset(0, 340), Size = UDim2.new(1, 0, 0, 18), Parent = left })
local ringRow = UI.new("Frame", { Position = UDim2.fromOffset(0, 364), Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Parent = left })
UI.list(ringRow, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
local ringPips = {}
for i = 1, 5 do
	local pip = UI.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(5, 14), BackgroundColor3 = C.InkSoft, BorderSizePixel = 0, Parent = ringRow })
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
local loadBar = UI.bar(C.InkSoft, 6, { Position = UDim2.fromOffset(0, loadTop + 22), Size = UDim2.new(1, 0, 0, 6), Parent = right })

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
local pickedLabel = UI.text("Label", "", { LayoutOrder = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34), TextColor3 = C.Ink, Parent = actions })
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
	UI.itemIcon(def, heldIcon)
	heldTitle.Text = def.name
	heldCaption.Text = UI.styleText("Caption", def.caption or "")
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
		loadBar.fill.BackgroundColor3 = over and C.Alarm or C.InkSoft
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
		pip.BackgroundColor3 = i <= cracks and C.Alarm or C.InkSoft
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
		e.stroke.Color = C.Wine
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
end

local function place(target)
	if not picked then return end
	if target ~= picked then
		remote:FireServer("Move", picked.container, picked.index, target.container, target.index)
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
		-- a panel fades and slides 8px from the edge it belongs to; it does not zoom
		panel.Position = UDim2.new(0, UI.Size.HudMargin - 8, 0.5, 0)
		UI.tween(panel, UI.Motion.Panel, { Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0) })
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
		paintSlot(e)
		if not dragging and (invOpen or e.container == "bar") then tooltipFor(slotData(e), e.container) end
	end)
	b.MouseLeave:Connect(function()
		e.hovered = false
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
]==========])

local text = table.concat(report, "\n")
local out = game:GetService("ServerStorage"):FindFirstChild("DesignInstallReport1") or Instance.new("StringValue")
out.Name = "DesignInstallReport1"
out.Value = text
out.Parent = game:GetService("ServerStorage")
print("Elysium design system, part 1:\n" .. text)

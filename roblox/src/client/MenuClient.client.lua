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
	local hp = menu:FindFirstChild("HairPicker") -- [ElysiumHair]
	if hp then hp:Destroy() end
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
	-- QualityService follows the player's Quality attribute (0 lowest to 3 high, names as in QualityConfig.Levels)
	local quality = player:GetAttribute("Quality")
	UI.choice("Graphics", { { "Lowest", 0 }, { "Low", 1 }, { "Medium", 2 }, { "High", 3 } }, typeof(quality) == "number" and quality or 3, function(v)
		player:SetAttribute("Quality", v)
	end, { LayoutOrder = 13, Parent = side })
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
	-- [ElysiumRaces] ten peoples in a two-column grid, then the look: skin, eyes, brows or
	-- fur, markings, race-part colour and shape, body type. The server cleans every value.
	clearSide()
	openSide = "Create"
	sideHeader("A new Ringbearer", 1)
	local chosen = RACES.Order[1]
	local RB = require(ReplicatedStorage:WaitForChild("RaceBodies"))
	local PreviewMod = require(ReplicatedStorage:WaitForChild("CharacterPreview"))
	-- the face is the server's roll (FaceRolls); the client only shows it and asks for rerolls
	local rollRemote = ReplicatedStorage:FindFirstChild("FaceRollRemote")
	local rolled, rerollsLeft = nil, 0
	if rollRemote then
		local ok, face, left = pcall(function() return rollRemote:InvokeServer("Get") end)
		if ok and typeof(face) == "string" then rolled, rerollsLeft = face, left end
	end
	local function clean(l)
		local out = RB.cleanLook(chosen, l)
		if rolled then out.face = rolled end
		return out
	end
	local look = clean(nil)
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
	spacer(12, 6)
	UI.text("Label", "People", { LayoutOrder = 13, Parent = side })
	local grid = UI.new("Frame", { LayoutOrder = 14, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = side })
	UI.new("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 0, 38), CellPadding = UDim2.fromOffset(8, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	local info = UI.new("Frame", { LayoutOrder = 15, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 70), Parent = side })
	local blurb = UI.text("Small", "", { Size = UDim2.new(1, 0, 0, 32), TextWrapped = true, TextSize = 12, FontFace = UI.Font.BodyItalic, TextColor3 = C.Muted, TextYAlignment = Enum.TextYAlignment.Top, Parent = info })
	local plus = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 14), TextColor3 = C.Verdigris, Parent = info })
	local minus = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 14), TextColor3 = C.Danger, Parent = info })
	local cards = {}
	local refreshLook
	local function paint()
		for id, e in pairs(cards) do
			local on = id == chosen
			e.stroke.Color = on and C.Wine or C.Line
			e.stroke.Thickness = on and 2 or 1
			e.mark.Visible = on
		end
		local r = RACES[chosen]
		blurb.Text = r.blurb
		plus.Text = "+ " .. r.passive
		minus.Text = "\u{2212} " .. r.drawback
	end
	for i, id in ipairs(RACES.Order) do
		local r = RACES[id]
		local card = UI.new("TextButton", { LayoutOrder = i, AutoButtonColor = false, Text = "", BackgroundColor3 = C.Panel2, BackgroundTransparency = 0.1, BorderSizePixel = 0, Parent = grid })
		UI.corner(card, 2)
		local st = UI.stroke(card, C.Line)
		UI.selectable(card)
		UI.new("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = r.tint, BorderSizePixel = 0, Parent = card })
		UI.text("Subheading", r.name, { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -18, 1, 0), Parent = card })
		local mark = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Wine, BackgroundTransparency = UI.Alpha.Wash, BorderSizePixel = 0, ZIndex = 0, Visible = false, Parent = card })
		cards[id] = { stroke = st, mark = mark }
		card.Activated:Connect(function()
			if chosen == id then return end
			chosen = id
			look = clean({ hair = look.hair, hairDye = look.hairDye }) -- [ElysiumHair] another people keeps the hair
			paint()
			refreshLook()
		end)
	end
	-- the look rows
	local rows = UI.new("Frame", { LayoutOrder = 16, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = side })
	UI.list(rows, 4)
	local buildLabel = UI.text("Caption", "", { LayoutOrder = 17, Parent = side })
	local function swatchRow(order, label, list, current, onPick, offChoice)
		local row = UI.new("Frame", { LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Parent = rows })
		UI.text("Label", label, { Size = UDim2.new(0, 120, 1, 0), Parent = row })
		local strip = UI.new("Frame", { Position = UDim2.fromOffset(124, 0), Size = UDim2.new(1, -124, 1, 0), BackgroundTransparency = 1, Parent = row })
		UI.list(strip, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		for i, s in ipairs(list) do
			local sw = UI.new("TextButton", { LayoutOrder = i, AutoButtonColor = false, Text = "", Size = UDim2.fromOffset(26, 26), BackgroundColor3 = s.color, BorderSizePixel = 0, Parent = strip })
			UI.corner(sw, 2)
			UI.stroke(sw, i == current and C.Wine or C.Rule, i == current and 2 or 1)
			UI.selectable(sw)
			sw.Activated:Connect(function() onPick(i) end)
		end
		if offChoice then
			local off = UI.new("TextButton", { LayoutOrder = #list + 1, AutoButtonColor = false, Text = "Off", TextColor3 = C.Muted, FontFace = UI.Font.Body, TextSize = 12, Size = UDim2.fromOffset(40, 26), BackgroundTransparency = 1, Parent = strip })
			UI.stroke(off, offChoice.on and C.Wine or C.Rule, offChoice.on and 2 or 1)
			UI.selectable(off)
			off.Activated:Connect(offChoice.toggle)
		end
	end
	local box3d = UI.panel({ Name = "RacePreview", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -700, 0.5, 0), Size = UDim2.fromOffset(380, 620), Parent = menu })
	UI.text("Caption", "Drag to turn", { Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(200, 14), ZIndex = 3, Parent = box3d })
	racePreviewObj = PreviewMod.new(box3d)
	racePreviewObj:captureWheel(true)
	local rigShown, tries = nil, 0
	local function set(key, value)
		look[key] = value
		look = clean(look)
		refreshLook()
	end
	-- [ElysiumHair] hair: the kind of cut, the cut, its dye. Its own panel under the body, so the side panel stays short.
	local HAIR = require(ReplicatedStorage:WaitForChild("HairData"))
	local hairBox = UI.panel({ Name = "HairPicker", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -700, 0.5, 318), Size = UDim2.fromOffset(380, 176), Parent = menu })
	UI.padding(hairBox, 12, 16)
	local OWN = "Your avatar's"
	local function hairKinds()
		local kinds = { OWN, HAIR.BALD }
		for _, group in ipairs(HAIR.Groups) do table.insert(kinds, group) end
		return kinds
	end
	local function hairRows()
		for _, ch in ipairs(hairBox:GetChildren()) do
			if ch:IsA("GuiObject") then ch:Destroy() end
		end
		local style = look.hair and HAIR.ById[look.hair]
		local kinds = hairKinds()
		local kind = table.find(kinds, if style then style.group elseif look.hair == HAIR.BALD then HAIR.BALD else OWN) or 1
		-- one row: label, back arrow, the current value, forward arrow
		local function stepper(y, label, text, step)
			UI.text("Label", label, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(70, 30), Parent = hairBox })
			UI.text("Body", text, { Position = UDim2.fromOffset(108, y), Size = UDim2.fromOffset(202, 30), TextXAlignment = Enum.TextXAlignment.Center, Parent = hairBox })
			for x, arrow in pairs({ [76] = { "\u{2039}", -1 }, [316] = { "\u{203A}", 1 } }) do
				local b = UI.new("TextButton", { Position = UDim2.fromOffset(x, y + 1), Size = UDim2.fromOffset(28, 28), AutoButtonColor = false, Text = arrow[1], TextColor3 = C.Ink, FontFace = UI.Font.Body, TextSize = 14, BackgroundTransparency = 1, Parent = hairBox })
				UI.stroke(b, C.Rule, 1)
				UI.selectable(b)
				b.Activated:Connect(function() step(arrow[2]) end)
			end
		end
		stepper(0, "Hair", kinds[kind], function(by)
			local to = kinds[(kind - 1 + by) % #kinds + 1]
			local list = HAIR.InGroup[to]
			set("hair", if list then list[1].id elseif to == HAIR.BALD then HAIR.BALD else nil)
		end)
		if not style then
			UI.text("Small", look.hair == HAIR.BALD and "No hair at all." or "The hair your Roblox avatar wears. It shows once you wake.", {
				Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 36), TextWrapped = true, TextColor3 = C.Muted, Parent = hairBox })
			return
		end
		local list = HAIR.InGroup[style.group]
		local at = table.find(list, style) or 1
		stepper(36, "Style", ("%s  %d/%d"):format(style.name, at, #list), function(by) set("hair", list[(at - 1 + by) % #list + 1].id) end)
		local brow = RB.get(chosen).brows[look.brow].color
		local dyes = UI.new("Frame", { Position = UDim2.fromOffset(0, 78), Size = UDim2.new(1, 0, 0, 66), BackgroundTransparency = 1, Parent = hairBox })
		UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(28, 28), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = dyes })
		for i, dye in ipairs(HAIR.Dyes) do
			local sw = UI.new("TextButton", { LayoutOrder = i, AutoButtonColor = false, Text = i == HAIR.MATCH_BROWS and "=" or "", TextColor3 = C.Ink, FontFace = UI.Font.Body, TextSize = 14, BackgroundColor3 = dye.color or brow, BorderSizePixel = 0, Parent = dyes })
			UI.corner(sw, 2)
			UI.stroke(sw, i == look.hairDye and C.Wine or C.Rule, i == look.hairDye and 2 or 1)
			UI.selectable(sw)
			sw.Activated:Connect(function() set("hairDye", i) end)
		end
	end -- [ElysiumHair] end
	-- face style: the rolled face, its grade, and a reroll button while rerolls are left
	local rolling = false
	local function faceRow()
		local st = RB.FaceById[look.face]
		local row = UI.new("Frame", { LayoutOrder = 0, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Parent = rows })
		UI.text("Label", "Face", { Size = UDim2.new(0, 120, 1, 0), Parent = row })
		UI.text("Body", st.name, { Position = UDim2.fromOffset(124, 0), Size = UDim2.fromOffset(90, 30), Parent = row })
		UI.grade(st.grade, { Position = UDim2.fromOffset(216, 8), Size = UDim2.fromOffset(110, 14), Parent = row })
		local can = rollRemote ~= nil and rerollsLeft > 0
		local b = UI.new("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 2), Size = UDim2.fromOffset(96, 26), AutoButtonColor = false, Text = can and ("Reroll (%d)"):format(rerollsLeft) or "No rerolls", TextColor3 = can and C.Ink or C.Muted, FontFace = UI.Font.Body, TextSize = 12, BackgroundTransparency = 1, Parent = row })
		UI.stroke(b, can and C.Wine or C.Rule, 1)
		UI.selectable(b)
		b.Activated:Connect(function()
			if not can or rolling then return end
			rolling = true
			local ok, face, left = pcall(function() return rollRemote:InvokeServer("Reroll") end)
			rolling = false
			if ok and typeof(face) == "string" then
				rolled, rerollsLeft = face, left
				look.face = face
				refreshLook()
			end
		end)
	end
	-- face extras: a stepper over None and the extras, then the extra's colour
	local function extraRow(i)
		local cur = look.extras[i]
		local ids = { false }
		for _, e in ipairs(RB.FaceExtras) do table.insert(ids, e.id) end
		local at = 1
		for k, id in ipairs(ids) do
			if cur and id == cur.id then at = k end
		end
		local function name(id)
			for _, e in ipairs(RB.FaceExtras) do
				if e.id == id then return e.name end
			end
			return "None"
		end
		local row = UI.new("Frame", { LayoutOrder = 40 + i * 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Parent = rows })
		UI.text("Label", "Extra " .. i, { Size = UDim2.new(0, 120, 1, 0), Parent = row })
		local function pickAt(k)
			local id = ids[k]
			local list = table.clone(look.extras)
			if id then list[i] = { id = id, color = cur and cur.color or 1 } else table.remove(list, i) end
			set("extras", list)
		end
		local function arrow(x, glyph, step)
			local b = UI.new("TextButton", { Position = UDim2.new(0, x, 0, 2), Size = UDim2.fromOffset(26, 26), AutoButtonColor = false, Text = glyph, TextColor3 = C.Ink, FontFace = UI.Font.Body, TextSize = 14, BackgroundTransparency = 1, Parent = row })
			UI.stroke(b, C.Rule, 1)
			UI.selectable(b)
			b.Activated:Connect(function() pickAt((at - 1 + step) % #ids + 1) end)
		end
		arrow(124, "\u{2039}", -1)
		UI.text("Body", name(ids[at]), { Position = UDim2.fromOffset(154, 0), Size = UDim2.fromOffset(120, 30), TextXAlignment = Enum.TextXAlignment.Center, Parent = row })
		arrow(278, "\u{203A}", 1)
		if cur then
			swatchRow(41 + i * 2, "  Colour", RB.ExtraColors, cur.color, function(k)
				local list = table.clone(look.extras)
				list[i] = { id = cur.id, color = k }
				set("extras", list)
			end)
		end
	end
	refreshLook = function()
		for _, ch in ipairs(rows:GetChildren()) do
			if ch:IsA("GuiObject") then ch:Destroy() end
		end
		local r = RB.get(chosen)
		faceRow()
		hairRows() -- [ElysiumHair]
		for i = 1, math.min(#look.extras + 1, RB.CFG.MaxExtras) do extraRow(i) end
		swatchRow(1, "Skin", r.skins, look.skin, function(i) set("skin", i) end)
		swatchRow(2, "Eyes", r.eyes, look.eye, function(i) set("eye", i) end)
		swatchRow(3, r.furFromBrow and "Fur" or (chosen == "Dwarf" and "Brows, beard" or "Brows"), r.brows, look.brow, function(i) set("brow", i) end)
		if #r.marks > 1 or chosen ~= "Human" then
			swatchRow(4, "Markings", r.marks, look.mark, function(i) look.marks = nil set("mark", i) end,
				{ on = look.marks == false, toggle = function() set("marks", look.marks == false and nil or false) end })
		end
		if r.partDyes and #r.partDyes > 1 then swatchRow(5, "Race parts", r.partDyes, look.part, function(i) set("part", i) end) end
		for i, s in ipairs(r.slots or {}) do
			if #s.shapes > 1 or s.optional then
				local choices = {}
				for k, sh in ipairs(s.shapes) do table.insert(choices, { (sh.shape:match("_(.+)$") or sh.shape), k }) end
				if s.optional then table.insert(choices, { "Off", 0 }) end
				local row = UI.choice(s.slot, choices, look.parts[i], function(v)
					look.parts[i] = v
					look = clean(look)
					refreshLook()
				end)
				row.LayoutOrder = 10 + i
				row.Parent = rows
			end
		end
		local bodies = {}
		for k, bt in ipairs(RB.CFG.BodyTypes) do table.insert(bodies, { bt.name, k }) end
		local bodyRow = UI.choice("Body", bodies, look.body, function(v) set("body", v) end)
		bodyRow.LayoutOrder = 30
		bodyRow.Parent = rows
		buildLabel.Text = ("%s  ·  %s  ·  about %.1f m"):format(r.skins[look.skin].name, r.build, RB.heightStuds(chosen) / 3)
		if not racePreviewObj then return end
		local rigs = ReplicatedStorage:FindFirstChild("RaceBodyRigs")
		local rig = rigs and rigs:FindFirstChild(chosen)
		if rig then
			if rigShown ~= chosen then
				rigShown = chosen
				racePreviewObj:setModel(rig:Clone())
			end
			if racePreviewObj.model then RB.decorate(racePreviewObj.model, chosen, look) end
		elseif tries < 10 then
			-- the server is still building the preview bodies
			tries += 1
			task.delay(1, function() if racePreviewObj then refreshLook() end end)
		end
	end
	paint()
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
		local ok, res = ask("Create", slot, box.Text, chosen, look)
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
		entries = { { "Resume", "resume" }, { "Journal", "journal" }, { "Characters", "tomenu" }, { "Controls", "Controls" }, { "Settings", "Settings" } } -- [ElysiumLore] Journal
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
			elseif e[2] == "journal" then -- [ElysiumLore] the journal opens once the menu has closed
				closeMenu()
				if _G.LoreUI then task.delay(0.2, _G.LoreUI.journal, true) end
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

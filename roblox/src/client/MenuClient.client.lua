-- Elysium: Ringbearers — main menu and pause menu (client)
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

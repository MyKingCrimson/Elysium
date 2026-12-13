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

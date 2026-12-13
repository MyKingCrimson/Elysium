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

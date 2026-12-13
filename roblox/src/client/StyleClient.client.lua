-- Elysium: Ringbearers — fighting style picker (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "StyleClient".
-- K (the printed letter), the "Fighting styles" button in the Equipment menu,
-- or the Styles button on touch opens it. Pick a weapon on the left, then a
-- style for it on the right. Styles you have not learned are shown greyed.
-- The server (StyleService) checks and saves the choice.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local STYLES = require(ReplicatedStorage:WaitForChild("FightingStyles"))
local remote = ReplicatedStorage:WaitForChild("StyleRemote")
local player = Players.LocalPlayer
local C = UI.Color

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
local CFG = {
	OpenKey = "K", -- printed letter
	PanelSize = Vector2.new(1180, 720),
	BlurSize = 12,
	TouchButtonX = -386, -- beside the Gear button (-268) on touch
	WeaponNames = { Dagger = "Dagger", Sword = "Sword", Spear = "Spear", Greataxe = "Greataxe", Fists = "Bare hands" },
}

local data = { chosen = {}, known = {} }
local weapon = "Sword"
local isOpen = false

---------------------------------------------------------------------------
-- Screen
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumStyles", 33)
gui.Enabled = false
local dim = UI.new("TextButton", {
	AutoButtonColor = false, Text = "", Modal = true, Selectable = false,
	BackgroundColor3 = C.Bg, BackgroundTransparency = 0.3, BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1), Parent = root,
})
local panel = UI.panel({
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(CFG.PanelSize.X, CFG.PanelSize.Y), Parent = root,
})
local panelScale = UI.new("UIScale", { Parent = panel })
local function fit()
	local s = root.AbsoluteSize
	local ui = root:FindFirstChildOfClass("UIScale")
	local k = ui and ui.Scale or 1
	panelScale.Scale = math.min(1, (s.X / k - 24) / CFG.PanelSize.X, (s.Y / k - 24) / CFG.PanelSize.Y)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

local blur = Instance.new("BlurEffect")
blur.Name = "ElysiumStylesBlur"
blur.Size = 0
blur.Enabled = false
blur.Parent = Lighting

UI.text("Title", "Fighting Styles", { Position = UDim2.fromOffset(32, 22), Size = UDim2.fromOffset(500, 46), TextSize = 38, Parent = panel })
UI.text("Small", "Each weapon can be fought in more than one way. Styles are learned from trainers and old masters; pick one per weapon.", {
	Position = UDim2.fromOffset(34, 70), Size = UDim2.fromOffset(820, 22), FontFace = UI.Font.BodyItalic, TextColor3 = C.Muted, Parent = panel,
})
local closeButton = UI.button("Close", nil, {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 26), Size = UDim2.fromOffset(110, 36), Parent = panel,
}, "ghost")
UI.divider({ Position = UDim2.fromOffset(32, 100), Size = UDim2.new(1, -64, 0, 9), Parent = panel })

-- weapons column
local weaponCol = UI.new("Frame", { Position = UDim2.fromOffset(32, 126), Size = UDim2.fromOffset(220, 560), BackgroundTransparency = 1, Parent = panel })
UI.list(weaponCol, 8)
-- styles column
local list = UI.new("ScrollingFrame", {
	Position = UDim2.fromOffset(280, 126), Size = UDim2.new(1, -312, 0, 560),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.Accent,
	AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = panel,
})
UI.list(list, 10)
local status = UI.text("Caption", "", {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 34, 1, -14), Size = UDim2.fromOffset(700, 16), TextColor3 = C.Accent2, Parent = panel,
})

local weaponButtons = {}
local render -- forward

for i, w in ipairs(STYLES.WeaponOrder) do
	local b, label = UI.button(CFG.WeaponNames[w] or w, function()
		weapon = w
		render()
	end, { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 50), Parent = weaponCol }, "ghost")
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Position = UDim2.fromOffset(16, 0)
	label.Size = UDim2.new(1, -16, 1, 0)
	local current = UI.text("Caption", "", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(110, 16),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Muted, Parent = b,
	})
	weaponButtons[w] = { button = b, label = label, current = current }
end

local function styleInUse(w)
	local id = data.chosen[w]
	local s = id and STYLES.ById[id]
	if s and data.known[id] then return s end
	return STYLES.ById[STYLES.BaseOf[w]]
end

function render()
	for w, wb in pairs(weaponButtons) do
		local s = styleInUse(w)
		wb.current.Text = s and string.upper(s.name) or ""
		wb.label.TextColor3 = w == weapon and C.AccentHi or C.Ink
		local stroke = wb.button:FindFirstChildOfClass("UIStroke")
		if stroke then stroke.Color = w == weapon and C.Accent or C.Line end
	end
	for _, ch in ipairs(list:GetChildren()) do
		if ch:IsA("GuiObject") then ch:Destroy() end
	end
	local inUse = styleInUse(weapon)
	local firstButton
	for i, s in ipairs(STYLES.ByWeapon[weapon] or {}) do
		local known = data.known[s.id] == true
		local using = inUse and inUse.id == s.id
		local rarity = UI.Rarity[s.rarity] or UI.Rarity.common
		local card = UI.new("Frame", {
			LayoutOrder = i, Size = UDim2.new(1, -8, 0, 132), BackgroundColor3 = C.Black,
			BackgroundTransparency = 0.45, BorderSizePixel = 0, Parent = list,
		})
		UI.corner(card, 2)
		UI.stroke(card, using and C.Accent or C.Line, using and 2 or 1)
		UI.padding(card, 12, 18)
		UI.text("Heading", s.name, {
			Size = UDim2.new(1, -200, 0, 30), TextColor3 = known and rarity.color or C.Muted, Parent = card,
		})
		UI.text("Caption", rarity.name .. "  ·  " .. (s.origin or ""), {
			Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, -200, 0, 16), Parent = card,
		})
		UI.text("Small", s.desc or "", {
			Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, -200, 0, 54), TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = known and C.Ink or C.Muted, Parent = card,
		})
		local chain = (s.Chain or (STYLES.resolve(weapon, nil) or {}).Chain or 4)
		UI.text("Caption", ("%d-hit combo"):format(chain), {
			AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(180, 16),
			TextXAlignment = Enum.TextXAlignment.Right, Parent = card,
		})
		if using then
			UI.text("Label", "In use", {
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 6), Size = UDim2.fromOffset(160, 20),
				TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Accent, Parent = card,
			})
		elseif known then
			local b = UI.button("Use", function()
				local ok, msg = remote:InvokeServer("Choose", weapon, s.id)
				status.Text = msg or ""
				status.TextColor3 = ok and C.Accent2 or C.Danger
				if ok then
					data.chosen[weapon] = (not s.base) and s.id or nil
					render()
				end
			end, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(150, 36), Parent = card }, "primary")
			firstButton = firstButton or b
		else
			UI.text("Label", s.weapon == "Fists" and "Needs the fist style" or "Not learned", {
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 6), Size = UDim2.fromOffset(180, 20),
				TextXAlignment = Enum.TextXAlignment.Right, Parent = card,
			})
		end
	end
	if UI.isGamepad() then UI.select(firstButton or weaponButtons[weapon].button) end
end

local function refresh()
	local ok, res = pcall(function() return remote:InvokeServer("Get") end)
	if ok and type(res) == "table" then
		data.chosen = res.chosen or {}
		data.known = res.known or {}
	end
	render()
end

local function setOpen(open)
	if open == isOpen then return end
	if open then
		if not player.Character or UI.Overlay.Menu then return end
		if UI.Overlay.Equipment then
			-- swap from the equipment screen to this one
			local eq = player.PlayerScripts:FindFirstChild("EquipmentClient")
			local hook = eq and eq:FindFirstChild("ToggleEquipment")
			if hook then hook:Fire() end
			task.delay(0.05, function() setOpen(true) end)
			return
		end
		if UI.anyOverlay("Styles") then return end
		-- start on the weapon in hand
		local held = player.Character:GetAttribute("Weapon")
		if held and STYLES.ByWeapon[held] then weapon = held end
	end
	isOpen = open
	UI.setOverlay("Styles", open)
	if open then
		gui.Enabled = true
		fit()
		status.Text = ""
		refresh()
		blur.Enabled = true
		UI.tween(blur, UI.Motion.Base, { Size = CFG.BlurSize })
		local target = panelScale.Scale
		panelScale.Scale = target * 0.96
		UI.tween(panelScale, UI.Motion.Base, { Scale = target })
	else
		UI.clearSelection()
		UI.tween(blur, UI.Motion.Fast, { Size = 0 })
		task.delay(UI.Motion.Fast, function() if not isOpen then blur.Enabled = false end end)
		gui.Enabled = false
	end
end

closeButton.Activated:Connect(function() setOpen(false) end)
dim.Activated:Connect(function() setOpen(false) end)

UserInputService.InputBegan:Connect(function(input, processed)
	if UserInputService:GetFocusedTextBox() then return end
	if UI.keyIs(input, CFG.OpenKey) and not processed then
		setOpen(not isOpen)
	elseif isOpen and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape or UI.keyIs(input, "M")) then
		setOpen(false)
	end
end)

-- for the Equipment menu's "Fighting styles" button and other scripts
local hook = Instance.new("BindableEvent")
hook.Name = "ToggleStyles"
hook.Parent = script
hook.Event:Connect(function() setOpen(not isOpen) end)

-- touch: a Styles button beside Gear
local touchRoot, touchGui = UI.screen("ElysiumStylesTouch", 12)
touchGui.Enabled = false
UI.button("Styles", function() setOpen(not isOpen) end, {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, CFG.TouchButtonX, 0, 24), Size = UDim2.fromOffset(110, 50),
	Selectable = false, Parent = touchRoot,
}, "ghost")
local function refreshTouch()
	touchGui.Enabled = UI.isTouch() and player.Character ~= nil and not UI.anyOverlay()
end
UI.InputModeChanged:Connect(refreshTouch)
UI.OverlayChanged:Connect(function(name, open)
	if name == "Menu" and open then setOpen(false) end
	refreshTouch()
end)
player.CharacterAdded:Connect(function() task.defer(refreshTouch) end)
player.CharacterRemoving:Connect(function() setOpen(false) task.defer(refreshTouch) end)
refreshTouch()

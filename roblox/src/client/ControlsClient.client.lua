-- Elysium: Ringbearers — touch and gamepad controls (client)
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
	if UI.Overlay.Menu or UI.Overlay.Inventory or UI.Overlay.Equipment then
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
	root.Visible = not (UI.Overlay.Inventory or UI.Overlay.Equipment)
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
	if UI.Overlay.Menu or UI.Overlay.Inventory or UI.Overlay.Equipment then return end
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

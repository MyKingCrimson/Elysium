--!strict
-- Purpose: shows every player's face cover up or down, and lets this player toggle their own (^ key, right stick twice, Visor button on touch).
-- Dependencies: ReplicatedStorage.ItemModels, ElysiumUI (touch button, input mode), ElysiumTheme (motion), FaceCoverEvent from FaceCoverServer.
-- Public API: none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ItemModels = require(ReplicatedStorage:WaitForChild("ItemModels"))
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))

local CFG = ItemModels.CFG.FaceCover
local HINGE = ItemModels.CFG.HingeAttribute
local TOUCH = { Label = "Visor", Position = UDim2.new(1, -386, 0, 24), Size = UDim2.fromOffset(110, 50), Order = 12 }

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild(CFG.Remote) :: RemoteEvent

---------------------------------------------------------------------------
-- Showing: the character attribute is the truth; the hinge follows it
---------------------------------------------------------------------------
local swings: { [Model]: Tween } = {}

local function stopSwing(model: Model)
	local tween = swings[model]
	if not tween then return end
	swings[model] = nil
	tween:Cancel()
	tween:Destroy()
end

local function show(char: Model, instant: boolean)
	local model = ItemModels.hinged(char)
	if not model then return end
	local target = if char:GetAttribute(CFG.Attribute) == true then 1 else 0
	stopSwing(model)
	if instant then
		ItemModels.setHinge(model, target)
		return
	end
	local driver = Instance.new("NumberValue")
	driver.Value = (model:GetAttribute(HINGE) :: number?) or 0
	local tween = TweenService:Create(driver, TweenInfo.new(Theme.Motion.Panel, Theme.Motion.Ease, Enum.EasingDirection.Out), { Value = target })
	swings[model] = tween
	driver.Changed:Connect(function(value: number)
		if model.Parent then ItemModels.setHinge(model, value) end
	end)
	tween.Completed:Once(function()
		if swings[model] == tween then swings[model] = nil end
		tween:Destroy()
		driver:Destroy()
	end)
	tween:Play()
end

local refreshTouch: () -> ()

local watched: { [Player]: { RBXScriptConnection } } = {}

local function unwatch(other: Player)
	for _, connection in ipairs(watched[other] or {}) do
		connection:Disconnect()
	end
	watched[other] = nil
end

local function watch(other: Player, char: Model)
	unwatch(other)
	watched[other] = {
		char:GetAttributeChangedSignal(CFG.Attribute):Connect(function()
			show(char, false)
		end),
		-- armour is rebuilt on every equipment change, and its parts can stream in late
		char.DescendantAdded:Connect(function(d: Instance)
			local model = ItemModels.hinged(char)
			if model and (d == model or d.Parent == model) then
				task.defer(show, char, true)
				if other == player then task.defer(refreshTouch) end
			end
		end),
		char.DescendantRemoving:Connect(function(d: Instance)
			if d:IsA("Model") then
				stopSwing(d)
				if other == player then task.defer(refreshTouch) end
			end
		end),
	}
	show(char, true)
end

local function track(other: Player)
	other.CharacterAdded:Connect(function(char: Model)
		watch(other, char)
	end)
	if other.Character then watch(other, other.Character) end
end

Players.PlayerAdded:Connect(track)
Players.PlayerRemoving:Connect(unwatch)
for _, other in ipairs(Players:GetPlayers()) do
	track(other)
end

---------------------------------------------------------------------------
-- Asking: key, gamepad, touch. The server decides.
---------------------------------------------------------------------------
local function toggle()
	local char = player.Character
	if char and ItemModels.hinged(char) then remote:FireServer() end
end

local function isToggleKey(input: InputObject): boolean
	local ok, printed = pcall(UserInputService.GetStringForKeyCode, UserInputService, input.KeyCode)
	if ok and printed == CFG.Key then return true end
	return input.KeyCode == CFG.KeyPosition or input.KeyCode == Enum.KeyCode.Caret
end

local lastStickPress = 0
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then return end
	if input.KeyCode == CFG.Gamepad then
		local now = os.clock()
		if now - lastStickPress <= CFG.DoubleTap then toggle() end
		lastStickPress = now
	elseif input.UserInputType == Enum.UserInputType.Keyboard and isToggleKey(input) then
		toggle()
	end
end)

local touchRoot, touchGui = UI.screen("ElysiumFaceCoverTouch", TOUCH.Order)
touchGui.Enabled = false
UI.button(TOUCH.Label, toggle, {
	AnchorPoint = Vector2.new(1, 0),
	Position = TOUCH.Position,
	Size = TOUCH.Size,
	Selectable = false,
	Parent = touchRoot,
}, "ghost")

function refreshTouch()
	local char = player.Character
	touchGui.Enabled = UI.isTouch() and char ~= nil and ItemModels.hinged(char) ~= nil
		and not UI.Overlay.Menu and not UI.Overlay.Inventory
end
UI.InputModeChanged:Connect(refreshTouch)
UI.OverlayChanged:Connect(refreshTouch)
refreshTouch()

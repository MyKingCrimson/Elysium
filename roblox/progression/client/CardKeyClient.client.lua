--!strict
-- Purpose: the perk cards you use yourself: one key, and their tiles beside the abilities. Tap the key to use the chosen card, hold it to step to the next one. The server decides everything.
-- Dependencies: CardDeeds through ReplicatedStorage.AbilityRemote ("card", id, aim); ProgressionKit, ProgressionArt, PerkDeck, ProgressionConfig.Perks.Keyed; player attributes Card<id> (ProgressionService), CD_<id> (AbilityService), Left_<id> (CardDeeds).
-- Public API: none.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer :: Player
local Folder = ReplicatedStorage:WaitForChild("Progression")
local C = require(Folder:WaitForChild("ProgressionConfig")) :: any
local Deck = require(Folder:WaitForChild("PerkDeck")) :: any
local Kit = require(Folder:WaitForChild("ProgressionKit")) :: any
local Art = require(Folder:WaitForChild("ProgressionArt")) :: any
local remote = ReplicatedStorage:WaitForChild("AbilityRemote") :: RemoteEvent
local UI = Kit.UI
local Col = UI.Color
local KEYED = C.Perks.Keyed

local CFG = {
	Tile = 40, TouchTile = 88, Gap = 6, Bottom = 176, TouchBottom = 218, -- pixels at 1080p: a smaller row above the abilities
	Order = 6, Hold = 0.25, -- seconds of holding that mean "the next card"
	Priority = Enum.ContextActionPriority.High.Value - 50,
}

local order: { string } = {} -- every card with a key, in the deck's order
for _, card in ipairs(Deck.List) do if KEYED[card.id] then table.insert(order, card.id) end end

local hudRoot, hudGui = UI.screen("CardKeyHUD", CFG.Order)
local bar = UI.new("Frame", { Name = "Cards", AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1, Parent = hudRoot })
UI.list(bar, CFG.Gap, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
local label = UI.text("Small", "", { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(260, 18), TextXAlignment = Enum.TextXAlignment.Center, Parent = hudRoot })
UI.halo(label)

type Tile = { button: any, shade: any, count: any, stroke: any }
local tiles: { [string]: Tile } = {}
local mine: { string } = {}
local chosen: string? = nil

local function left(id: string): number
	local at = player:GetAttribute("CD_" .. id)
	return typeof(at) == "number" and at - workspace:GetServerTimeNow() or 0
end
local function free(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0 and player:GetAttribute("CharacterName") ~= nil and not UI.anyOverlay("SkillsHUD")
end
local function use(id: string?)
	if not id or not free() or left(id) > 0 then return end
	local cam = workspace.CurrentCamera
	remote:FireServer("card", id, cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1))
end
local function choose(id: string?)
	chosen = id
	label.Text = id and Deck.ById[id].name or ""
end
local function nextOne()
	if #mine > 0 then choose(mine[(table.find(mine, chosen or "") or 0) % #mine + 1]) end
end

local function refresh()
	hudGui.Enabled = #mine > 0 and player.Character ~= nil and player:GetAttribute("CharacterName") ~= nil and not UI.anyOverlay("SkillsHUD")
end
-- The key is also the one that opens Roblox's list of players. It stays in the Esc menu; only while you have such a card the key is the card's.
local listOff = false
local function playerList()
	local off = #mine > 0
	if off == listOff then return end
	local ok = pcall(function()
		if off and not StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList) then return end
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not off)
		listOff = off
	end)
	if not ok then listOff = false end
end
local function build()
	for id, t in pairs(tiles) do
		t.button:Destroy()
		tiles[id] = nil
	end
	table.clear(mine)
	for _, id in ipairs(order) do if player:GetAttribute("Card" .. id) then table.insert(mine, id) end end
	local touch = UI.isTouch()
	local size = touch and CFG.TouchTile or CFG.Tile
	for i, id in ipairs(mine) do
		local b = UI.new("TextButton", { Name = id, LayoutOrder = i, Text = "", AutoButtonColor = false, Selectable = false, Active = touch, Size = UDim2.fromOffset(size, size), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = bar })
		local stroke = UI.stroke(b, Col.Rule)
		Kit.picture(Art.card(Deck.ById[id]), { Size = UDim2.fromScale(1, 1), Parent = b })
		local shade = UI.new("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Col.Bg, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 2, Parent = b })
		local count = UI.text("Number", "", { TextSize = 18, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 4, Parent = b })
		UI.halo(count)
		if touch then b.Activated:Connect(function() choose(id) use(id) end) end
		tiles[id] = { button = b, shade = shade, count = count, stroke = stroke }
	end
	local bottom = touch and CFG.TouchBottom or CFG.Bottom
	bar.Size, bar.Position = UDim2.fromOffset(#mine * (size + CFG.Gap), size), UDim2.new(0.5, 0, 1, -bottom)
	label.Position, label.Visible = UDim2.new(0.5, 0, 1, -bottom - size - 2), not touch
	if not (chosen and table.find(mine, chosen)) then choose(mine[1]) end
	if chosen and not touch then UI.keycap("Tab", { Position = UDim2.fromOffset(-34, 12), Size = UDim2.fromOffset(30, 16), TextSize = 10, Parent = tiles[mine[1]].button }) end
	playerList()
	refresh()
end

local function put(o: any, name: string, v: any) if o[name] ~= v then o[name] = v end end -- a resting row writes nothing
local function paint()
	for id, t in pairs(tiles) do
		local wait, n = left(id), player:GetAttribute("Left_" .. id)
		put(t.shade, "Size", UDim2.fromScale(1, wait > 0 and math.clamp(wait / math.max(0.1, KEYED[id].wait), 0, 1) or 0))
		local words = wait >= 1 and tostring(math.ceil(wait)) or wait <= 0 and n ~= nil and tostring(n) or ""
		if t.count.Text ~= words then t.count.Text = words end
		put(t.stroke, "Color", id == chosen and Col.Ink or Col.Rule)
	end
end

---------------------------------------------------------------------------
-- The key: a tap uses, holding steps on
---------------------------------------------------------------------------
local down: number? = nil
local function pressed()
	local at = os.clock()
	down = at
	task.delay(CFG.Hold, function()
		while down == at do
			nextOne()
			task.wait(CFG.Hold * 2)
		end
	end)
end
local function released()
	local at = down
	down = nil
	if at and os.clock() - at < CFG.Hold then use(chosen) end
end
ContextActionService:BindActionAtPriority("CardKey", function(_, state: Enum.UserInputState): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		released()
		return Enum.ContextActionResult.Pass
	end
	if #mine == 0 or not free() then return Enum.ContextActionResult.Pass end
	pressed()
	return Enum.ContextActionResult.Sink
end, false, CFG.Priority, (Enum.KeyCode :: any)[C.Perks.Key])
ContextActionService:BindActionAtPriority("CardPad", function(_, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin or #mine == 0 or not free() or not UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2) then return Enum.ContextActionResult.Pass end
	if input.KeyCode == (Enum.KeyCode :: any)[C.Perks.Pad] then use(chosen) else nextOne() end
	return Enum.ContextActionResult.Sink
end, false, CFG.Priority + 5, (Enum.KeyCode :: any)[C.Perks.Pad], (Enum.KeyCode :: any)[C.Perks.PadNext])
UserInputService.WindowFocusReleased:Connect(function() down = nil end)

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
local waiting = false
local function later() -- several cards change at once when a character starts
	if waiting then return end
	waiting = true
	task.defer(function()
		waiting = false
		build()
	end)
end
for _, id in ipairs(order) do player:GetAttributeChangedSignal("Card" .. id):Connect(later) end
player:GetAttributeChangedSignal("CharacterName"):Connect(refresh)
player.CharacterAdded:Connect(refresh)
UI.OverlayChanged:Connect(refresh)
UI.InputModeChanged:Connect(later)
build()
RunService.RenderStepped:Connect(function() if hudGui.Enabled then paint() end end)

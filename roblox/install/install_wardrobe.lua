-- Elysium: Wardrobe installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[WardrobeInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.WardrobeConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number for underarmour as a permanent, wearing, repairable part of the character (the wardrobe).
-- Dependencies: none. Read by Wardrobe (server), EquipmentService, EquipmentData and WardrobeClient.
-- Public API: the returned table (read only).

-- Owner's rules (Dec 17): underarmour is crafted from recipes, never dropped or lost,
-- stays on the character, wears out and must be repaired. Owned pieces wait in the
-- character's wardrobe, outside the pack, and are changed only at a station.
return {
	Slot = "Underarmor", -- the EquipmentData slot this governs
	MaxDurability = 100,
	WearPerDamage = 0.25, -- durability lost per point of health lost (a full piece lasts about 400 damage taken)
	WarnAt = 20, -- durability at which the wearer is told it is wearing thin
	WardrobeSize = 24, -- pieces kept besides the one worn; a craft beyond this goes to the station's collection box
	-- Where the wardrobe opens: a station prompt's Station attribute, or a teacher prompt's Teacher attribute.
	Stations = { Workbench = true },
	Teachers = { HearthholmTailor = true },
	Reach = 12, -- studs from the station part (as SmithingService.atStation)
	-- Repairing costs this share of the piece's recipe, times how worn it is (rounded up, at least one of each).
	RepairShare = 0.5,
	RepairFallback = { { "Comp_ClothWrap", 2 } }, -- for a piece with no recipe (old starter items)
	SyncStep = 5, -- the client hears of wear every this many points, and at once when it breaks
	-- The client's own "Wardrobe" prompt, made beside each station prompt (U and Y are free near stations)
	Prompt = { ActionText = "Wardrobe", KeyboardKeyCode = Enum.KeyCode.U, GamepadKeyCode = Enum.KeyCode.ButtonY, UIOffset = Vector2.new(0, 76) },
	PanelWidth = 470, -- the wardrobe window (pixels before UI scale)
	Remote = "EquipmentRemote", -- actions WardrobeWear / WardrobeRepair ride the equipment remote
}
]=] })
table.insert(NEW, { path = 'ServerScriptService.Wardrobe', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: underarmour as a permanent part of the character: owned pieces wait in a wardrobe (never in the pack, never dropped or lost), the worn one wears out from damage taken and is repaired at a station.
-- Dependencies: WardrobeConfig, ItemData, ReplicatedStorage.Craft.Recipes (repair costs; optional). EquipmentService calls it with the character table.
-- Public API: isUnder(id), claim(c, id, n) -> left, migrate(c), pack(c), unpack(c, raw), list(c), wear(c, damage) -> event?, atStation(player, part), swap(c, index) -> ok, msg, repairCost(c, which), repair(c, which) -> ok, msg

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CFG = require(ReplicatedStorage:WaitForChild("WardrobeConfig")) :: any
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData")) :: any
local DEF = ITEMS.Items

local Wardrobe = {}

type Piece = { id: string, dur: number }
type Char = { [string]: any }

local recipes: any = nil -- ReplicatedStorage.Craft.Recipes, found on first use
local function recipesModule(): any
	if recipes == nil then
		local craft = ReplicatedStorage:FindFirstChild("Craft")
		local m = craft and craft:FindFirstChild("Recipes")
		local ok, r = false, nil
		if m and m:IsA("ModuleScript") then ok, r = pcall(require, m) end
		recipes = ok and r or false
	end
	return recipes or nil
end

function Wardrobe.isUnder(id: string): boolean
	local def = type(id) == "string" and DEF[id]
	return def ~= nil and def ~= false and def.slot == CFG.Slot
end

local function clampDur(v: any): number
	return type(v) == "number" and math.clamp(math.floor(v + 0.5), 0, CFG.MaxDurability) or CFG.MaxDurability
end

local function ensure(c: Char): { Piece }
	if type(c.wardrobe) ~= "table" then c.wardrobe = {} end
	local worn = c.equipment and c.equipment[CFG.Slot]
	if worn and worn.dur == nil then worn.dur = CFG.MaxDurability end
	return c.wardrobe
end

-- Puts n of an underarmour into the wardrobe. Returns how many did not fit (0 when all went in).
function Wardrobe.claim(c: Char, id: string, n: number): number
	if not Wardrobe.isUnder(id) then return n end
	local list = ensure(c)
	while n > 0 and #list < CFG.WardrobeSize do
		table.insert(list, { id = id, dur = CFG.MaxDurability })
		n -= 1
	end
	return n
end

-- Old saves kept underarmour in the pack: move it to the wardrobe (what does not fit stays put).
function Wardrobe.migrate(c: Char)
	ensure(c)
	if not c.inv then return end
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for i, s in ipairs(list) do
			if s and Wardrobe.isUnder(s.id) then
				local left = Wardrobe.claim(c, s.id, s.count)
				if left > 0 then s.count = left else list[i] = false end
			end
		end
	end
end

-- Saved inside the equipment table under its own key, so GameServer's save needs no change.
function Wardrobe.pack(c: Char): { { id: string, dur: number } }
	local out = {}
	for _, p in ipairs(ensure(c)) do table.insert(out, { id = p.id, dur = p.dur }) end
	return out
end

function Wardrobe.unpack(c: Char, raw: any)
	local list = {}
	if type(raw) == "table" then
		for _, p in ipairs(raw) do
			if type(p) == "table" and Wardrobe.isUnder(p.id) and #list < CFG.WardrobeSize then
				table.insert(list, { id = p.id, dur = clampDur(p.dur) })
			end
		end
	end
	c.wardrobe = list
	Wardrobe.migrate(c)
end

-- What the client shows: the worn piece (index 0), then the wardrobe, each with what mending it costs.
function Wardrobe.list(c: Char): { worn: any, owned: { any }, max: number }
	local list = ensure(c)
	local worn = c.equipment and c.equipment[CFG.Slot]
	local owned = {}
	for i, p in ipairs(list) do
		owned[i] = { id = p.id, dur = p.dur, cost = Wardrobe.repairCost(c, i) }
	end
	return {
		worn = worn and { id = worn.id, dur = worn.dur or CFG.MaxDurability, cost = Wardrobe.repairCost(c, 0) } or nil,
		owned = owned,
		max = CFG.MaxDurability,
		size = CFG.WardrobeSize,
	}
end

-- Damage taken wears the worn piece. Returns "broke", "thin", "step" (crossed a sync step) or nil.
function Wardrobe.wear(c: Char, damage: number): string?
	local worn = c.equipment and c.equipment[CFG.Slot]
	if not worn or damage <= 0 then return nil end
	local before = worn.dur or CFG.MaxDurability
	if before <= 0 then return nil end
	local after = math.max(0, before - damage * CFG.WearPerDamage)
	worn.dur = after
	if after <= 0 then
		worn.dur = 0
		return "broke"
	end
	if before > CFG.WarnAt and after <= CFG.WarnAt then return "thin" end
	if math.floor(before / CFG.SyncStep) ~= math.floor(after / CFG.SyncStep) then return "step" end
	return nil
end

-- The station kind a part is, if the player stands close enough to change there.
function Wardrobe.atStation(player: Player, part: any): boolean
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then return false end
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then return false end
	local station, teacher = prompt:GetAttribute("Station"), prompt:GetAttribute("Teacher")
	if not ((station and CFG.Stations[station]) or (teacher and CFG.Teachers[teacher])) then return false end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and hum and hum.Health > 0) then return false end
	return (root.Position - part.Position).Magnitude <= CFG.Reach
end

-- Puts on the wardrobe piece at index; the one worn takes its place. Never leaves the slot empty.
function Wardrobe.swap(c: Char, index: any): (boolean, string?)
	local list = ensure(c)
	if typeof(index) ~= "number" or index ~= math.floor(index) or not list[index] then return false, nil end
	local piece = list[index]
	local worn = c.equipment[CFG.Slot]
	c.equipment[CFG.Slot] = { id = piece.id, dur = piece.dur }
	if worn then list[index] = { id = worn.id, dur = worn.dur or CFG.MaxDurability } else table.remove(list, index) end
	local def = DEF[piece.id]
	return true, ("You change into the %s."):format(def and def.name or piece.id)
end

local function pieceAt(c: Char, which: any): Piece?
	if which == 0 then return c.equipment and c.equipment[CFG.Slot] or nil end
	local list = ensure(c)
	if typeof(which) == "number" and which == math.floor(which) then return list[which] end
	return nil
end

-- Materials to mend a piece: a share of its recipe, scaled by the wear. { { item, qty } } or nil when whole.
function Wardrobe.repairCost(c: Char, which: any): { { any } }?
	local piece = pieceAt(c, which)
	if not piece or (piece.dur or CFG.MaxDurability) >= CFG.MaxDurability then return nil end
	local worn = 1 - (piece.dur or 0) / CFG.MaxDurability
	local base = string.match(piece.id, "^([%w]+)@") or piece.id
	local r = recipesModule()
	local rec = r and r.get and r.get("Crafting:" .. base)
	local cost = {}
	if rec and rec.materials then
		for _, m in ipairs(rec.materials) do
			table.insert(cost, { m.item, math.max(1, math.ceil(m.qty * CFG.RepairShare * worn)) })
		end
	else
		for _, m in ipairs(CFG.RepairFallback) do
			table.insert(cost, { m[1], math.max(1, math.ceil(m[2] * worn)) })
		end
	end
	return cost
end

local function countOf(c: Char, id: string): number
	local n = 0
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for _, s in ipairs(list) do
			if s and s.id == id then n += s.count end
		end
	end
	return n
end

local function take(c: Char, id: string, n: number)
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for i, s in ipairs(list) do
			if n == 0 then return end
			if s and s.id == id then
				local m = math.min(n, s.count)
				s.count -= m
				n -= m
				if s.count <= 0 then list[i] = false end
			end
		end
	end
end

-- Mends a piece fully, paying from the pack in one step (all or nothing).
function Wardrobe.repair(c: Char, which: any): (boolean, string?)
	local piece = pieceAt(c, which)
	if not piece then return false, nil end
	local cost = Wardrobe.repairCost(c, which)
	if not cost then return false, "It needs no mending." end
	for _, m in ipairs(cost) do
		if countOf(c, m[1]) < m[2] then
			local def = DEF[m[1]]
			return false, ("You need %d %s to mend it."):format(m[2], def and def.name or m[1])
		end
	end
	for _, m in ipairs(cost) do take(c, m[1], m[2]) end
	piece.dur = CFG.MaxDurability
	local def = DEF[piece.id]
	return true, ("The %s is mended."):format(def and def.name or piece.id)
end

return Wardrobe
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.WardrobeClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: the wardrobe window at a workbench or tailor: the underarmour worn, the ones owned, their wear, Wear and Mend buttons.
-- Dependencies: ElysiumUI (design system), ItemData, WardrobeConfig, ObjectPool; EquipmentRemote (Sync payload .wardrobe; actions WardrobeWear / WardrobeRepair).
-- Public: none. A "Wardrobe" prompt appears beside each station's own prompt; the window closes on Close, B, Escape, walking away or another menu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData")) :: any
local CFG = require(ReplicatedStorage:WaitForChild("WardrobeConfig")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local remote = ReplicatedStorage:WaitForChild(CFG.Remote) :: RemoteEvent

local DEF = ITEMS.Items
local C = UI.Color
local player = Players.LocalPlayer

local ROW_H = 60
local LIST_MAX = 6
local PANEL_W = CFG.PanelWidth -- wider than PanelNarrow: a row holds a name, a wear bar and two buttons
local OVERLAY = "Wardrobe"
local FRIENDS = { CraftBook = true, CraftBookResult = true } -- the recipe book may stay open beside it

local root, gui = UI.screen("ElysiumWardrobe", 41)
gui.Enabled = false

local panel = UI.panel({ Name = "WardrobePanel", Visible = false, Parent = root }, { frieze = false })
local dock = UI.dock(panel, "left", PANEL_W, 200 + ROW_H * (LIST_MAX + 1))
UI.padding(panel, UI.Space.l, UI.Space.l)
UI.topRule(panel)

UI.text("Eyebrow", "Underarmour", { Position = UDim2.fromOffset(0, 0), Parent = panel })
UI.text("WindowTitle", "Wardrobe", { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 28), Parent = panel })
local count = UI.text("Small", "", { Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 0, 18), Parent = panel })

local list = UI.new("ScrollingFrame", {
	Name = "Rows",
	Position = UDim2.fromOffset(0, 72),
	Size = UDim2.new(1, 0, 0, ROW_H * (LIST_MAX + 1)),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.Rule,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = panel,
})
UI.list(list, 4, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

local footer = UI.new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 38),
	BackgroundTransparency = 1,
	Parent = panel,
})
UI.list(footer, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
local closeButton = UI.button("Close", nil, { LayoutOrder = 1, Size = UDim2.fromOffset(96, 34), Parent = footer }, "ghost")
UI.selectable(closeButton)

---------------------------------------------------------------------------
-- Rows from a pool: icon, name, a wear bar, and Wear / Mend
---------------------------------------------------------------------------
local function makeRow(): Instance
	local row = UI.panel({ Size = UDim2.new(1, -8, 0, ROW_H), BackgroundTransparency = 0 }, { raised = true })
	local well = UI.new("Frame", { Name = "Well", Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(ROW_H - 8, ROW_H - 8), BackgroundTransparency = 1, Parent = row })
	well:SetAttribute("ItemId", "")
	UI.text("CardTitle", "", { Name = "ItemName", Position = UDim2.fromOffset(ROW_H + 4, 4), Size = UDim2.new(1, -ROW_H - 190, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	UI.bar(C.Verdigris, 6, { Name = "Wear", Position = UDim2.fromOffset(ROW_H + 4, 30), Size = UDim2.new(1, -ROW_H - 190, 0, 6), Parent = row })
	UI.text("Small", "", { Name = "Detail", Position = UDim2.fromOffset(ROW_H + 4, 38), Size = UDim2.new(1, -ROW_H - 190, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	local buttons = UI.new("Frame", { Name = "Buttons", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(176, 32), BackgroundTransparency = 1, Parent = row })
	UI.list(buttons, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	UI.selectable(UI.button("Mend", nil, { Name = "Mend", LayoutOrder = 1, Size = UDim2.fromOffset(84, 32), Parent = buttons }, "ghost"))
	UI.selectable(UI.button("Wear", nil, { Name = "Wear", LayoutOrder = 2, Size = UDim2.fromOffset(84, 32), Parent = buttons }, "primary"))
	return row
end
local rowPool = ObjectPool.new(makeRow, CFG.WardrobeSize + 1)
local rows: { { frame: any, conns: { RBXScriptConnection } } } = {}
local bars: { [Instance]: any } = {} -- row frame -> its UI.bar object

local data: any = nil -- the last Sync's wardrobe: { worn, owned, max, size }
local station: BasePart? = nil -- the station part the window was opened at
local isOpen = false

local function clearRows()
	for _, r in ipairs(rows) do
		for _, c in ipairs(r.conns) do c:Disconnect() end
		rowPool:give(r.frame)
	end
	table.clear(rows)
end

local function setIcon(well: any, id: string)
	if well:GetAttribute("ItemId") == id then return end
	for _, ch in ipairs(well:GetChildren()) do ch:Destroy() end
	well:SetAttribute("ItemId", id)
	local def = DEF[id]
	if def then UI.itemIcon(def, well) end
end

local function costText(cost: any): string
	if not cost then return "" end
	local parts = {}
	for _, m in ipairs(cost) do
		local def = DEF[m[1]]
		table.insert(parts, ("%d %s"):format(m[2], def and def.name or m[1]))
	end
	return "Mend: " .. table.concat(parts, ", ")
end

local function barFor(frame: any): any
	local bar = bars[frame]
	if not bar then
		bar = { frame = frame:FindFirstChild("Wear") }
		bar.fill = bar.frame and bar.frame:FindFirstChild("Fill")
		bars[frame] = bar
	end
	return bar
end

local function addRow(order: number, piece: any, index: number)
	local def = DEF[piece.id]
	local frame = rowPool:take()
	frame.LayoutOrder = order
	setIcon(frame.Well, piece.id)
	local name = def and def.name or piece.id
	frame.ItemName.Text = UI.styleText("CardTitle", index == 0 and (name .. "  (worn)") or name)
	local frac = math.clamp((piece.dur or data.max) / data.max, 0, 1)
	local bar = barFor(frame)
	if bar.fill then
		bar.fill.Size = UDim2.fromScale(frac, 1)
		bar.fill.BackgroundColor3 = frac <= 0 and C.Danger or (frac * data.max <= CFG.WarnAt and C.Gold or C.Verdigris)
	end
	local status = frac <= 0 and "Broken: no protection until mended" or ("%d / %d"):format(math.floor(piece.dur or data.max), data.max)
	local cost = costText(piece.cost)
	frame.Detail.Text = UI.styleText("Small", cost ~= "" and (status .. "  ·  " .. cost) or status)
	local mend, wear = frame.Buttons.Mend, frame.Buttons.Wear
	mend.Visible = piece.cost ~= nil
	wear.Visible = index ~= 0
	local conns = {
		mend.Activated:Connect(function()
			if station then remote:FireServer("WardrobeRepair", station, index) end
		end),
		wear.Activated:Connect(function()
			if station then remote:FireServer("WardrobeWear", station, index) end
		end),
	}
	frame.Parent = list
	table.insert(rows, { frame = frame, conns = conns })
end

local function render()
	clearRows()
	if not data then
		count.Text = UI.styleText("Small", "Loading…")
		return
	end
	if data.worn then addRow(0, data.worn, 0) end
	for i, piece in ipairs(data.owned) do addRow(i, piece, i) end
	count.Text = UI.styleText("Small", ("%d of %d kept besides the one worn. Change or mend here."):format(#data.owned, data.size or CFG.WardrobeSize))
end

---------------------------------------------------------------------------
-- Open and close
---------------------------------------------------------------------------
local watch: { RBXScriptConnection } = {}
local function stopWatching()
	for _, c in ipairs(watch) do c:Disconnect() end
	table.clear(watch)
end

local function close()
	if not isOpen then return end
	isOpen = false
	station = nil
	stopWatching()
	clearRows()
	UI.setOverlay(OVERLAY, false)
	UI.clearSelection()
	dock.hide()
	task.delay(UI.dur(UI.Motion.Panel), function()
		if not isOpen then gui.Enabled = false end
	end)
end

local function open(part: BasePart, prompt: ProximityPrompt)
	station = part
	stopWatching()
	table.insert(watch, prompt.PromptHidden:Connect(close)) -- walked away
	table.insert(watch, part.AncestryChanged:Connect(function(_, parent)
		if not parent then close() end -- streamed out or removed
	end))
	if not isOpen then
		isOpen = true
		gui.Enabled = true
		UI.setOverlay(OVERLAY, true)
		dock.show()
	end
	render()
	remote:FireServer("Request") -- fresh wear and costs from the server
	UI.select(rows[1] and rows[1].frame.Buttons.Mend.Visible and rows[1].frame.Buttons.Mend or closeButton)
end

closeButton.Activated:Connect(close)

---------------------------------------------------------------------------
-- The "Wardrobe" prompt: made once beside each station prompt the player
-- comes near (event driven: no scan of the world). It is destroyed with its part.
---------------------------------------------------------------------------
local function isStation(prompt: ProximityPrompt): boolean
	local s, t = prompt:GetAttribute("Station"), prompt:GetAttribute("Teacher")
	return (s ~= nil and CFG.Stations[s] == true) or (t ~= nil and CFG.Teachers[t] == true)
end

ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
	if not isStation(prompt) then return end
	local part = prompt.Parent
	if not (part and part:IsA("BasePart")) or part:FindFirstChild("WardrobePrompt") then return end
	local p = Instance.new("ProximityPrompt")
	p.Name = "WardrobePrompt"
	p.ActionText = CFG.Prompt.ActionText
	p.ObjectText = prompt.ObjectText
	p.KeyboardKeyCode = CFG.Prompt.KeyboardKeyCode
	p.GamepadKeyCode = CFG.Prompt.GamepadKeyCode
	p.MaxActivationDistance = math.min(prompt.MaxActivationDistance, CFG.Reach)
	p.RequiresLineOfSight = false
	p.UIOffset = CFG.Prompt.UIOffset
	p:SetAttribute("Wardrobe", true)
	p.Parent = part
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
	if prompt:GetAttribute("Wardrobe") and prompt.Parent and prompt.Parent:IsA("BasePart") then
		open(prompt.Parent :: BasePart, prompt)
	end
end)

remote.OnClientEvent:Connect(function(event, payload)
	if event ~= "Sync" or type(payload) ~= "table" then return end
	data = payload.wardrobe
	if isOpen then render() end
end)

UserInputService.InputBegan:Connect(function(input)
	if isOpen and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape) then close() end
end)

UI.OverlayChanged:Connect(function(name, opened)
	if opened and isOpen and name ~= OVERLAY and not FRIENDS[name] then close() end
end)
player.CharacterRemoving:Connect(close)
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.EquipmentService', hunks = { { [=[
local RACEBODY = require(ReplicatedStorage:WaitForChild("RaceBodies"))
local FACEROLLS = require(script.Parent:WaitForChild("FaceRolls")) -- [ElysiumRaces] makes FaceRollRemote
local VIS = require(ReplicatedStorage:WaitForChild("ArmorVisuals"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items
]=], [=[
local RACEBODY = require(ReplicatedStorage:WaitForChild("RaceBodies"))
local FACEROLLS = require(script.Parent:WaitForChild("FaceRolls")) -- [ElysiumRaces] makes FaceRollRemote
local VIS = require(ReplicatedStorage:WaitForChild("ArmorVisuals"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items
local WARD = require(script.Parent:WaitForChild("Wardrobe")) -- [Wardrobe] underarmour: owned, worn, worn out, mended
local WCFG = require(ReplicatedStorage:WaitForChild("WardrobeConfig")) -- [Wardrobe]
]=] }, { [=[
function S.newCharacter(c, look, player)
	c.look = RACEBODY.cleanLook(c.race, look) -- [ElysiumRaces] face from the server's roll
	c.look.face = FACEROLLS.take(player)
	c.equipment = EQ.newEquipment()
	c.body = BODY.newBody()
]=], [=[
function S.newCharacter(c, look, player)
	c.look = RACEBODY.cleanLook(c.race, look) -- [ElysiumRaces] face from the server's roll
	c.look.face = FACEROLLS.take(player)
	c.equipment = EQ.newEquipment()
	c.body = BODY.newBody()
	c.wardrobe = {} -- [Wardrobe]
]=] }, { [=[
	end
end

-- For GameServer's serialize / deserialize
function S.packEquipment(c)
	return EQ.pack(c.equipment)
end
function S.packLook(c)
	return RACEBODY.cleanLook(c.race, c.look, true) -- [ElysiumRaces] every look field (ids and numbers)
end
function S.unpackInto(c, raw)
	c.look = RACEBODY.cleanLook(c.race, raw and raw.look, true) -- [ElysiumRaces] stored by the server
	c.equipment = raw and raw.equipment and EQ.unpack(raw.equipment) or EQ.newEquipment()
	c.body = BODY.unpack(raw and raw.body)
]=], [=[
	end
end

-- For GameServer's serialize / deserialize
function S.packEquipment(c)
	local out = EQ.pack(c.equipment)
	out.Wardrobe = WARD.pack(c) -- [Wardrobe] rides in the equipment table, so the save format keeps its shape
	return out
end
function S.packLook(c)
	return RACEBODY.cleanLook(c.race, c.look, true) -- [ElysiumRaces] every look field (ids and numbers)
end
function S.unpackInto(c, raw)
	c.look = RACEBODY.cleanLook(c.race, raw and raw.look, true) -- [ElysiumRaces] stored by the server
	c.equipment = raw and raw.equipment and EQ.unpack(raw.equipment) or EQ.newEquipment()
	c.body = BODY.unpack(raw and raw.body)
	WARD.unpack(c, raw and type(raw.equipment) == "table" and raw.equipment.Wardrobe) -- [Wardrobe] also moves old pack underarmour in
end

-- [Wardrobe] an underarmour coming to this character goes to its wardrobe. Returns how many did not fit, or nil when id is not underarmour.
function S.claimUnder(c, id, n)
	if not (c and WARD.isUnder(id)) then return nil end
	return WARD.claim(c, id, n)
]=] }, { [=[

local function payload(c)
	return {
		equipment = c.equipment, look = c.look, race = c.race, body = c.body,
		totals = totals(c), name = c.name, cracks = c.cracks or 0,
]=], [=[

local function payload(c)
	return {
		equipment = c.equipment, look = c.look, race = c.race, body = c.body,
		totals = totals(c), name = c.name, cracks = c.cracks or 0,
		wardrobe = WARD.list(c), -- [Wardrobe]
]=] }, { [=[
-- slot, else the first fitting one, swapping).
local function equipFrom(player, c, list, i, slotId)
	local s = list[i]
	local def = s and DEF[s.id]
	if not EQ.isEquipment(def) then return false end
]=], [=[
-- slot, else the first fitting one, swapping).
local function equipFrom(player, c, list, i, slotId)
	local s = list[i]
	local def = s and DEF[s.id]
	if not EQ.isEquipment(def) then return false end
	if WARD.isUnder(s.id) then -- [Wardrobe] underarmour is put on at a station, from the wardrobe
		local left = WARD.claim(c, s.id, s.count)
		if left > 0 then s.count = left else list[i] = false end
		api.notify(player, "Underarmour goes to your wardrobe. Change into it at a workbench or tailor.")
		return true
	end
]=] }, { [=[
		api.notify(player, "The Ringbearer Ring cannot be taken off.")
		return false
	end
	local e = c.equipment[slotId]
	if not e then return false end
]=], [=[
		api.notify(player, "The Ringbearer Ring cannot be taken off.")
		return false
	end
	local e = c.equipment[slotId]
	if not e then return false end
	if slotId == WCFG.Slot then -- [Wardrobe] it stays on: it can only be changed for another at a station
		api.notify(player, "Your underarmour stays on. Change it at a workbench or tailor.")
		return false
	end
]=] }, { [=[
		c.look.hideHair = a
		applyToCharacter(player)
		S.sync(player)
	elseif action == "Request" then
		S.sync(player)
]=], [=[
		c.look.hideHair = a
		applyToCharacter(player)
		S.sync(player)
	elseif action == "Request" then
		S.sync(player)
	elseif action == "WardrobeWear" or action == "WardrobeRepair" then
		-- [Wardrobe] a = the station part the player stands at; b = wardrobe index (0 = the worn piece, repair only)
		if not WARD.atStation(player, a) then
			api.notify(player, "Go to a workbench or tailor to change or mend underarmour.")
			S.sync(player)
			return
		end
		local char = player.Character
		local state = char and char:GetAttribute("CombatState")
		if state and state ~= "idle" then
			api.notify(player, "You can't do that now.")
			return
		end
		local ok, msg
		if action == "WardrobeWear" then ok, msg = WARD.swap(c, b) else ok, msg = WARD.repair(c, b) end
		if msg then api.notify(player, msg) end
		if ok then changed(player) else S.sync(player) end
]=] }, { [=[
				local cur = api.current(player)
				if cur then VIS.setHairHidden(char, VIS.hairHidden(cur.equipment, cur.look)) end
			end)
		end
	end)
]=], [=[
				local cur = api.current(player)
				if cur then VIS.setHairHidden(char, VIS.hairHidden(cur.equipment, cur.look)) end
			end)
		end
	end)
	-- [Wardrobe] damage taken wears the underarmour; it stops counting when it breaks
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		local last = hum.Health
		hum.HealthChanged:Connect(function(h)
			local lost = last - h
			last = h
			local cur = api.current(player)
			if lost <= 0 or not cur or player.Character ~= char then return end
			local event = WARD.wear(cur, lost)
			if event == "broke" then
				api.notify(player, "Your underarmour has torn through. Mend it at a workbench or tailor.")
				changed(player)
			elseif event == "thin" then
				api.notify(player, "Your underarmour is wearing thin.")
				S.sync(player)
			elseif event == "step" then
				S.sync(player)
			end
		end)
	end
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
-- Adds items to the pack, filling stacks first. Returns how many did not fit.
local function addItem(player, id, count)
	local inv = inventory(player)
	local def = DEF[id]
	if not (inv and def) then return count end
]=], [=[
-- Adds items to the pack, filling stacks first. Returns how many did not fit.
local function addItem(player, id, count)
	local inv = inventory(player)
	local def = DEF[id]
	if not (inv and def) then return count end
	local under = EQUIP.claimUnder(current(player), id, count) -- [Wardrobe] underarmour goes to the wardrobe, never the pack
	if under then
		if under < count then notify(player, ("%s went to your wardrobe."):format(def.name or id)) EQUIP.sync(player) end
		return under
	end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.EquipmentData', hunks = { { [=[
function E.totals(equipment)
	local t = {}
	for _, st in ipairs(E.Stats) do t[st.id] = 0 end
	for _, s in ipairs(E.Slots) do
		local def = itemAt(equipment, s.id)
]=], [=[
function E.totals(equipment)
	local t = {}
	for _, st in ipairs(E.Stats) do t[st.id] = 0 end
	for _, s in ipairs(E.Slots) do
		local def = itemAt(equipment, s.id)
		local worn = equipment and equipment[s.id]
		if worn and worn.dur == 0 then def = nil end -- [Wardrobe] broken underarmour gives nothing until it is repaired
]=] }, { [=[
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
]=], [=[
-- DataStore-safe copies (no holes: empty = 0)
function E.pack(equipment)
	local out = {}
	for _, s in ipairs(E.Slots) do
		local e = equipment and equipment[s.id]
		out[s.id] = (e and s.id ~= "Ring1") and { id = e.id, dur = e.dur } or 0 -- [Wardrobe] dur: underarmour wear
	end
	return out
end
function E.unpack(raw)
	if type(raw) ~= "table" then return E.newEquipment() end
	local eq = {}
	for _, s in ipairs(E.Slots) do
		local e = raw[s.id]
		local def = type(e) == "table" and E.Items[e.id]
		eq[s.id] = (def and s.id ~= "Ring1" and E.fits(def, s.id)) and { id = e.id, dur = type(e.dur) == "number" and e.dur or nil } or false -- [Wardrobe]
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ItemModels', hunks = { { [=[
		Chest = { { "Torso", "UpperTorso" }, { "Pauldron", "UpperArm", true }, { "Bracer", "LowerArm", true } },
		Gloves = { { "Glove", "Hand", true } },
		Pants = { { "Greave", "LowerLeg", true } },
		Boots = { { "Boot", "Foot", true } },
	},
]=], [=[
		Chest = { { "Torso", "UpperTorso" }, { "Pauldron", "UpperArm", true }, { "Bracer", "LowerArm", true } },
		Gloves = { { "Glove", "Hand", true } },
		Pants = { { "Greave", "LowerLeg", true } },
		Boots = { { "Boot", "Foot", true } },
	},
	-- Worn armour stands this many studs off its body part on every side, so the body and its drawn underarmour
	-- never show through and the layers never z-fight. Outer layers stand further off than the ones they overlap:
	-- the pauldron (UpperArm) sits over the chestpiece's shoulder even as the arm swings.
	Clearance = { Default = 0.03, Head = 0.025, UpperTorso = 0.04, UpperArm = 0.075, LowerArm = 0.035, Hand = 0.025, LowerLeg = 0.035, Foot = 0.025 },
]=] }, { [=[
function ItemModels.wear(name: string, bodyPart: BasePart, tint: Color3?): Model?
	local data = Data[name]
	if not (data and data.unit) then return nil end
	local model = cloneMeshes(name, tint)
	if not model then return nil end
	local size = bodyPart.Size
]=], [=[
function ItemModels.wear(name: string, bodyPart: BasePart, tint: Color3?): Model?
	local data = Data[name]
	if not (data and data.unit) then return nil end
	local model = cloneMeshes(name, tint)
	if not model then return nil end
	-- The unit model is fitted to the part's box grown by the clearance, so it stands that far off the body.
	local partName = string.gsub((string.gsub(bodyPart.Name, "^Left", "")), "^Right", "")
	local pad = CFG.Clearance[partName] or CFG.Clearance.Default
	local size = bodyPart.Size + Vector3.one * (2 * pad)
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.RecipeService', hunks = { { [=[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Craft = ReplicatedStorage:WaitForChild("Craft")
local Recipes = require(Craft:WaitForChild("Recipes"))
]=], [=[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Craft = ReplicatedStorage:WaitForChild("Craft")
local Recipes = require(Craft:WaitForChild("Recipes"))
-- [Wardrobe] underarmour goes to the character's wardrobe; looked up on first use (absent in the offline tests)
local ward
local function wardrobe()
	if ward == nil then
		local ok, w = pcall(function()
			return require(game:GetService("ServerScriptService"):FindFirstChild("Wardrobe", true))
		end)
		ward = ok and w or false
	end
	return ward or nil
end
]=] }, { [=[
---------------------------------------------------------------------------
-- Giving items: the pack first, then the station's collection box
---------------------------------------------------------------------------
-- adds to a character that may not be the one playing (a slot switched mid-craft)
local function addInto(player, c, id, n)
]=], [=[
---------------------------------------------------------------------------
-- Giving items: the pack first, then the station's collection box
---------------------------------------------------------------------------
-- adds to a character that may not be the one playing (a slot switched mid-craft)
local function addInto(player, c, id, n)
	local w = wardrobe()
	if w and w.isUnder(id) then return w.claim(c, id, n) end -- [Wardrobe] underarmour never goes in the pack (the wardrobe, else the box)
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.RecipeConfig', hunks = { { [=[
--   station: Workbench. levelReq, xp, outputQty, category, unlockSources.
---------------------------------------------------------------------------
R.Crafting = {
	{ output = "Bandage", qty = 3, level = 1, xp = 12, category = "Bandages",
		materials = { { "Comp_ClothWrap", 2 } }, unlock = { { type = "starter" } } },
	{ output = "LinenShirt", level = 3, xp = 20, category = "Clothing",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
]=], [=[
--   station: Workbench. levelReq, xp, outputQty, category, unlockSources.
---------------------------------------------------------------------------
R.Crafting = {
	{ output = "Bandage", qty = 3, level = 1, xp = 12, category = "Bandages",
		materials = { { "Comp_ClothWrap", 2 } }, unlock = { { type = "starter" } } },
]=] }, { [=[
		materials = { { "Comp_LeatherStrap", 4 }, { "Comp_ClothWrap", 4 } }, unlock = { { type = "quest", quest = "WayfarerKit" } } },
	{ output = "Satchel", level = 20, xp = 70, category = "Bags",
		materials = { { "Comp_LeatherStrap", 4 }, { "Comp_ClothWrap", 2 } }, unlock = { { type = "scroll", item = "Scroll_SatchelPattern" } } },
	{ output = "TravelCloak", level = 22, xp = 76, category = "Clothing",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "Gambeson", level = 30, xp = 104, category = "Clothing",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 2 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "HuntersCharm", level = 45, xp = 150, category = "Charms",
		materials = { { "Comp_LeatherStrap", 1 }, { "Gem_Amethyst", 1 } }, unlock = { { type = "component", item = "Gem_Amethyst" } } },
}
R.CraftingCategoryOrder = { "Bandages", "Clothing", "Leather", "Bags", "Charms" }
]=], [=[
		materials = { { "Comp_LeatherStrap", 4 }, { "Comp_ClothWrap", 4 } }, unlock = { { type = "quest", quest = "WayfarerKit" } } },
	{ output = "Satchel", level = 20, xp = 70, category = "Bags",
		materials = { { "Comp_LeatherStrap", 4 }, { "Comp_ClothWrap", 2 } }, unlock = { { type = "scroll", item = "Scroll_SatchelPattern" } } },
	{ output = "TravelCloak", level = 22, xp = 76, category = "Clothing",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "HuntersCharm", level = 45, xp = 150, category = "Charms",
		materials = { { "Comp_LeatherStrap", 1 }, { "Gem_Amethyst", 1 } }, unlock = { { type = "component", item = "Gem_Amethyst" } } },
	-- [Wardrobe] underarmour recipes: generated by tools/make_underarmour_recipes.py, do not edit by hand
	{ output = "LinenShirt", level = 3, xp = 20, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
	{ output = "Gambeson", level = 30, xp = 104, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 2 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "WoolTunic", level = 7, xp = 34, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
	{ output = "PilgrimWrap", level = 16, xp = 64, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "LeatherJack", level = 23, xp = 88, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "MailShirt", level = 48, xp = 173, category = "Underarmour",
		materials = { { "Bar_Iron", 4 }, { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "ArmingDoublet", level = 18, xp = 71, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "Wardweave", level = 55, xp = 197, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "FighterWraps", level = 20, xp = 78, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "DeckhandStripes", level = 9, xp = 41, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
	{ output = "Brocade", level = 48, xp = 173, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "Shroud", level = 55, xp = 197, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "ScaleVest", level = 71, xp = 251, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 12 }, { "Comp_ClothWrap", 6 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "FurTunic", level = 22, xp = 85, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "MailHauberk", level = 35, xp = 129, category = "Underarmour",
		materials = { { "Bar_Iron", 4 }, { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "Brigandine", level = 35, xp = 129, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 8 }, { "Comp_ClothWrap", 4 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "PlateHarness", level = 79, xp = 279, category = "Underarmour",
		materials = { { "Bar_Steel", 6 }, { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 6 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "LamellarCorselet", level = 46, xp = 166, category = "Underarmour",
		materials = { { "Bar_Iron", 4 }, { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "SplintedGambeson", level = 27, xp = 102, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "ViaticCoat", level = 20, xp = 78, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "InquisitorCassock", level = 34, xp = 126, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "VigilShirt", level = 21, xp = 81, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "ShudderingCoat", level = 47, xp = 170, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "WailRags", level = 48, xp = 173, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "SangiovessaDoublet", level = 61, xp = 217, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "SyrahvorraJack", level = 42, xp = 153, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 8 }, { "Comp_ClothWrap", 4 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "BelethHides", level = 26, xp = 98, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "AesirWeave", level = 47, xp = 170, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "GuildLivery", level = 6, xp = 30, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
	{ output = "GreenGuildSmock", level = 4, xp = 24, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
	{ output = "SwampbornWrap", level = 7, xp = 34, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
	{ output = "ShipwrightRig", level = 32, xp = 119, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "StormwallOilskin", level = 24, xp = 92, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "AshMournerShift", level = 62, xp = 221, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "ShamanBindings", level = 58, xp = 207, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "RebelCoat", level = 27, xp = 102, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "ValleyVestment", level = 82, xp = 289, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "Tidecloth", level = 54, xp = 194, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "Emberwrap", level = 39, xp = 143, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "AglioneroDoublet", level = 54, xp = 194, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "BarolerisCoat", level = 60, xp = 214, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "AmarantisRobe", level = 54, xp = 194, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "BrunelciaVest", level = 39, xp = 143, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "MontefalcorTunic", level = 24, xp = 92, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "NebbiarnoHabit", level = 53, xp = 190, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "MalbecariSilks", level = 60, xp = 214, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "TempranissioCoat", level = 34, xp = 126, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 8 }, { "Comp_ClothWrap", 4 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "LevitharCoat", level = 40, xp = 146, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 8 }, { "Comp_ClothWrap", 4 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "NoNameWaistcoat", level = 21, xp = 81, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "CaptainsCoat", level = 41, xp = 149, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "NaturalistCoat", level = 21, xp = 81, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	-- [/Wardrobe]
}
R.CraftingCategoryOrder = { "Bandages", "Underarmour", "Clothing", "Leather", "Bags", "Charms" }
]=] }, { [=[
		name = "Tailor", title = "Hearthholm tailor (placeholder)", anchor = "Hearthholm", besideSmithy = true,
		greeting = "Mind the pins. Looking to learn a pattern or two?",
		teaches = {
			{ recipe = "Crafting:TravelCloak", skill = "Crafting", level = 15 },
			{ recipe = "Crafting:Gambeson", skill = "Crafting", level = 25, flag = "WayfarerKit" },
]=], [=[
		name = "Tailor", title = "Hearthholm tailor (placeholder)", anchor = "Hearthholm", besideSmithy = true,
		greeting = "Mind the pins. Looking to learn a pattern or two?",
		teaches = {
			{ recipe = "Crafting:TravelCloak", skill = "Crafting", level = 15 },
			{ recipe = "Crafting:Gambeson", skill = "Crafting", level = 25, flag = "WayfarerKit" },
			-- [Wardrobe] tailor teaches the rarer underarmours
			{ recipe = "Crafting:MailShirt", skill = "Crafting", level = 43 },
			{ recipe = "Crafting:Wardweave", skill = "Crafting", level = 50 },
			{ recipe = "Crafting:Brocade", skill = "Crafting", level = 43 },
			{ recipe = "Crafting:Shroud", skill = "Crafting", level = 50 },
			{ recipe = "Crafting:ScaleVest", skill = "Crafting", level = 66 },
			{ recipe = "Crafting:MailHauberk", skill = "Crafting", level = 30 },
			{ recipe = "Crafting:Brigandine", skill = "Crafting", level = 30 },
			{ recipe = "Crafting:PlateHarness", skill = "Crafting", level = 74 },
			{ recipe = "Crafting:LamellarCorselet", skill = "Crafting", level = 41 },
			{ recipe = "Crafting:InquisitorCassock", skill = "Crafting", level = 29 },
			{ recipe = "Crafting:ShudderingCoat", skill = "Crafting", level = 42 },
			{ recipe = "Crafting:WailRags", skill = "Crafting", level = 43 },
			{ recipe = "Crafting:SangiovessaDoublet", skill = "Crafting", level = 56 },
			{ recipe = "Crafting:SyrahvorraJack", skill = "Crafting", level = 37 },
			{ recipe = "Crafting:AesirWeave", skill = "Crafting", level = 42 },
			{ recipe = "Crafting:AshMournerShift", skill = "Crafting", level = 57 },
			{ recipe = "Crafting:ShamanBindings", skill = "Crafting", level = 53 },
			{ recipe = "Crafting:ValleyVestment", skill = "Crafting", level = 77 },
			{ recipe = "Crafting:Tidecloth", skill = "Crafting", level = 49 },
			{ recipe = "Crafting:Emberwrap", skill = "Crafting", level = 34 },
			{ recipe = "Crafting:AglioneroDoublet", skill = "Crafting", level = 49 },
			{ recipe = "Crafting:BarolerisCoat", skill = "Crafting", level = 55 },
			{ recipe = "Crafting:AmarantisRobe", skill = "Crafting", level = 49 },
			{ recipe = "Crafting:BrunelciaVest", skill = "Crafting", level = 34 },
			{ recipe = "Crafting:NebbiarnoHabit", skill = "Crafting", level = 48 },
			{ recipe = "Crafting:MalbecariSilks", skill = "Crafting", level = 55 },
			{ recipe = "Crafting:TempranissioCoat", skill = "Crafting", level = 29 },
			{ recipe = "Crafting:LevitharCoat", skill = "Crafting", level = 35 },
			{ recipe = "Crafting:CaptainsCoat", skill = "Crafting", level = 36 },
			-- [/Wardrobe] tailor
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("WardrobeInstallBackup") or Instance.new("Folder")
backup.Name = "WardrobeInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("WardrobeInstallReport") or Instance.new("StringValue")
rv.Name = "WardrobeInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[WardrobeInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


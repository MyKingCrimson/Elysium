-- Elysium: Loot installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[LootInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.LootConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number and look for loot bags on the ground (dropped items, death pouches), read by server and client.
-- Dependencies: ElysiumTheme (colours, through the world tone).
-- Public: the config table: Reach, Seconds, MaxEntries, MaxBags, MergeRadius, RateLimit, Look, Prompt, Marks, Remote, Folder, Tag.

local Theme = require(script.Parent:WaitForChild("ElysiumTheme"))

local LootConfig = {
	Remote = "LootRemote", -- RemoteEvent in ReplicatedStorage
	Folder = "LootBags", -- Folder in workspace that holds every bag model
	Tag = "LootBag", -- CollectionService tag on every bag model
	BagAttribute = "LootBagId", -- number attribute: the bag's id, the only thing the client sends back

	-- how far (studs, from the root to the bag) a player may open or take from a bag;
	-- a little over the prompt's range so lag does not refuse a fair take
	Reach = 12,
	-- how long a bag lies on the ground before it and what is left in it are gone
	-- (a death pouch keeps ItemData.DeathLoss.PouchSeconds)
	Seconds = { Drop = 300, Admin = 300 },
	-- most item stacks in one bag; a drop next to your own full bag starts a new one
	MaxEntries = 24,
	-- most bags one player may have lying about from drops (death pouches do not count);
	-- past it a drop is refused, so nobody can push other people's bags out
	MaxOwnBags = 12,
	-- most bags in the server at once; past it the oldest bag goes first
	MaxBags = 300,
	-- a drop within this many studs of your own recent bag goes into that bag
	MergeRadius = 6,
	-- drop and take requests per player: at most Burst at once, refilled at PerSecond
	RateLimit = { Burst = 8, PerSecond = 4 },
	-- seconds between housekeeping passes (expiry); one loop for every bag
	HousekeepSeconds = 5,
	-- how far in front of the body a dropped item lands, and how far down we look for ground
	DropAhead = 3.5,
	GroundProbe = 12,

	Prompt = {
		ActionText = "Search",
		HoldDuration = 0.25,
		MaxActivationDistance = 9,
		KeyboardKeyCode = Enum.KeyCode.E,
		GamepadKeyCode = Enum.KeyCode.ButtonX,
	},

	-- what marks a sack for players near it (LootMarks, client): an outline on the nearest one in reach,
	-- and how many items it holds over each of the nearest few. Seconds = how often the nearest are found.
	Marks = {
		OutlineRange = 24, CountRange = 40, MaxCounts = 6, Seconds = 0.2,
		Outline = Theme.Color.Ink, DeathOutline = Theme.Color.Wine, OutlineFill = 0.88,
		BadgeHeight = 2.6, -- studs over the sack's top
	},

	-- the bag model: a tied sack in four anchored parts, no collision, no shadow.
	-- Colours pass through the world tone so the bag sits in the painted map.
	Look = {
		Sack = Theme.worldTone(Color3.fromRGB(184, 146, 98)),
		DeathSack = Theme.worldTone(Color3.fromRGB(128, 88, 70)),
		Cord = Theme.Color.Wax,
		Material = Enum.Material.Fabric,
		Size = Vector3.new(1.7, 1.35, 1.6), -- the sack's body
	},
}

return LootConfig
]=] })
table.insert(NEW, { path = 'ServerScriptService.LootService', class = 'ModuleScript', source = [=[
-- Purpose: loot bags on the ground. Players drop items into them and anyone near can take them out; death pouches use them too.
-- Dependencies: LootConfig, ItemData; GameServer hands in the profile functions through LootService.init.
-- Public: init(hooks), drop(player, list, index, count?) -> ok, msg; spawn(position, items, ownerName, kind, ownerId?) -> bagId?; contents(bagId); count().

-- Server decides everything: what is in a bag, who may take, and how much fits.
-- The client only ever sends a bag id, an entry index and the item id it saw
-- there. A take moves items from the bag into the pack in one step with no
-- yield in between, so two players cannot take the same stack, and a stale or
-- repeated request takes nothing (the id it names no longer matches).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local CFG = require(ReplicatedStorage:WaitForChild("LootConfig"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items

local LootService = {}

type Slot = { id: string, count: number, dur: number? }
type Bag = {
	id: number,
	items: { Slot },
	model: Model,
	ownerId: number?,
	ownerName: string,
	kind: string,
	expires: number,
	born: number,
	viewers: { [Player]: boolean },
}

local hooks -- { current, inventory, sync, notify }
local bags: { [number]: Bag } = {}
local bagCount = 0
local nextId = 0
local buckets: { [Player]: { tokens: number, at: number } } = {}

local remote = ReplicatedStorage:FindFirstChild(CFG.Remote)
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = CFG.Remote
	remote.Parent = ReplicatedStorage
end

local folder = workspace:FindFirstChild(CFG.Folder)
if not folder then
	folder = Instance.new("Folder")
	folder.Name = CFG.Folder
	folder.Parent = workspace
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false

---------------------------------------------------------------------------
-- Rate limit: a token bucket per player for drops and takes
---------------------------------------------------------------------------
local function allowed(player: Player): boolean
	local now = os.clock()
	local b = buckets[player]
	if not b then
		b = { tokens = CFG.RateLimit.Burst, at = now }
		buckets[player] = b
	end
	b.tokens = math.min(CFG.RateLimit.Burst, b.tokens + (now - b.at) * CFG.RateLimit.PerSecond)
	b.at = now
	if b.tokens < 1 then return false end
	b.tokens -= 1
	return true
end

---------------------------------------------------------------------------
-- The bag model: built once, cloned for each bag
---------------------------------------------------------------------------
-- shape "Sphere" is an ellipsoid (a SpecialMesh), since a Ball part is always round
local function part(name: string, parent: Instance, size: Vector3, cf: CFrame, color: Color3, shape: (Enum.PartType | string)?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = CFG.Look.Material
	if shape == "Sphere" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	elseif typeof(shape) == "EnumItem" then
		p.Shape = shape :: Enum.PartType
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local template: Model
do
	local m = Instance.new("Model")
	m.Name = "LootBag"
	local s = CFG.Look.Size
	-- the body sits on the ground: its bottom at y = 0 of the model's pivot
	local body = part("Sack", m, s, CFrame.new(0, s.Y * 0.5, 0), CFG.Look.Sack, "Sphere")
	part("Neck", m, Vector3.new(0.55, s.X * 0.42, s.X * 0.42), CFrame.new(0, s.Y * 1.0, 0) * CFrame.Angles(0, 0, math.rad(90)), CFG.Look.Sack, Enum.PartType.Cylinder)
	part("Cord", m, Vector3.new(0.14, s.X * 0.47, s.X * 0.47), CFrame.new(0, s.Y * 0.93, 0) * CFrame.Angles(0, 0, math.rad(90)), CFG.Look.Cord, Enum.PartType.Cylinder)
	part("Tuft", m, Vector3.new(0.5, 0.3, 0.5), CFrame.new(0, s.Y * 1.2, 0), CFG.Look.Sack, "Sphere")
	m.PrimaryPart = body
	-- the pivot is the spot on the ground under the sack
	body.PivotOffset = CFrame.new(0, -s.Y * 0.5, 0)
	-- the whole bag streams in at once, so the prompt never arrives without its sack
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LootPrompt"
	prompt.ActionText = CFG.Prompt.ActionText
	prompt.HoldDuration = CFG.Prompt.HoldDuration
	prompt.MaxActivationDistance = CFG.Prompt.MaxActivationDistance
	prompt.KeyboardKeyCode = CFG.Prompt.KeyboardKeyCode
	prompt.GamepadKeyCode = CFG.Prompt.GamepadKeyCode
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	template = m
end

---------------------------------------------------------------------------
-- Contents, as the client sees them
---------------------------------------------------------------------------
local function payload(bag: Bag)
	local list = table.create(#bag.items)
	for i, s in ipairs(bag.items) do list[i] = { id = s.id, count = s.count, dur = s.dur } end
	return { id = bag.id, title = bag.ownerName, kind = bag.kind, items = list }
end

local function pushToViewers(bag: Bag)
	local data = payload(bag)
	for viewer in pairs(bag.viewers) do
		if viewer.Parent then remote:FireClient(viewer, "Update", data) end
	end
end

local function removeBag(bag: Bag)
	if not bags[bag.id] then return end
	bags[bag.id] = nil
	bagCount -= 1
	for viewer in pairs(bag.viewers) do
		if viewer.Parent then remote:FireClient(viewer, "Close", bag.id) end
	end
	bag.model:Destroy()
end

local function refreshLabel(bag: Bag)
	local prompt = bag.model.PrimaryPart and bag.model.PrimaryPart:FindFirstChild("LootPrompt")
	local n = 0
	for _, s in ipairs(bag.items) do n += s.count end
	-- the count clients show over the sack from further away than the prompt (LootMarks)
	bag.model:SetAttribute("Items", n)
	bag.model:SetAttribute("Death", bag.kind == "Death")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.ObjectText = ("%s's %s (%d)"):format(bag.ownerName, bag.kind == "Death" and "pouch" or "bag", n)
	end
	bag.model:SetAttribute("Entries", #bag.items)
end

-- A bag lost its last stack, or changed: tell the people looking, or remove it.
local function changed(bag: Bag)
	if #bag.items == 0 then
		removeBag(bag)
		return
	end
	refreshLabel(bag)
	pushToViewers(bag)
end

---------------------------------------------------------------------------
-- Putting items into a pack (keeps tool wear, fills stacks first)
---------------------------------------------------------------------------
-- Moves up to s.count of one bag entry into the player's pack. Returns how many moved.
-- No yields: the caller changes the bag in the same step.
local function moveIntoPack(inv, s: Slot): number
	local def = DEF[s.id]
	if not def then return 0 end
	local want = s.count
	local left = want
	-- a worn tool keeps its own slot and its wear
	if s.dur == nil then
		for _, list in ipairs({ inv.bar, inv.bag }) do
			for _, t in ipairs(list) do
				if left == 0 then break end
				if t and t.id == s.id and t.dur == nil and t.count < def.stack then
					local n = math.min(left, def.stack - t.count)
					t.count += n
					left -= n
				end
			end
		end
	end
	for i, t in ipairs(inv.bag) do
		if left == 0 then break end
		if not t then
			local n = s.dur ~= nil and left or math.min(left, def.stack)
			inv.bag[i] = { id = s.id, count = n, dur = s.dur }
			left -= n
		end
	end
	return want - left
end

---------------------------------------------------------------------------
-- Spawning bags
---------------------------------------------------------------------------
local function groundAt(position: Vector3, ignore: { Instance }): CFrame
	-- bags lie on the world, never on someone's head
	table.insert(ignore, folder)
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ignore, p.Character) end
	end
	rayParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -CFG.GroundProbe, 0), rayParams)
	local spot = hit and hit.Position or position
	-- a slight random turn so a pile of bags does not look stamped
	return CFrame.new(spot) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
end

local function oldestBag(): Bag?
	local oldest: Bag? = nil
	for _, b in pairs(bags) do
		if not oldest or b.born < oldest.born then oldest = b end
	end
	return oldest
end

local function bagsOf(userId: number): number
	local n = 0
	for _, b in pairs(bags) do
		if b.kind == "Drop" and b.ownerId == userId then n += 1 end
	end
	return n
end

-- Builds and shows the bag, and registers it only as the very last step, so a
-- failure part-way leaves no bag that could hold an item twice.
local function newBag(cf: CFrame, items: { Slot }, ownerName: string, kind: string, ownerId: number?): Bag
	while bagCount >= CFG.MaxBags do
		local o = oldestBag()
		if not o then break end
		removeBag(o)
	end
	local id = nextId + 1
	local model = template:Clone()
	local ok, err = pcall(function()
		model:PivotTo(cf)
		model:SetAttribute(CFG.BagAttribute, id)
		model:SetAttribute("Kind", kind)
		if kind == "Death" then
			for _, name in ipairs({ "Sack", "Neck", "Tuft" }) do
				local p = model:FindFirstChild(name)
				if p and p:IsA("BasePart") then p.Color = CFG.Look.DeathSack end
			end
		end
		CollectionService:AddTag(model, CFG.Tag)
	end)
	if not ok then
		model:Destroy()
		error(err)
	end
	local now = os.clock()
	local bag: Bag = {
		id = id,
		items = items,
		model = model,
		ownerId = ownerId,
		ownerName = ownerName,
		kind = kind,
		born = now,
		expires = now + (kind == "Death" and ITEMS.DeathLoss.PouchSeconds or CFG.Seconds[kind] or CFG.Seconds.Drop),
		viewers = {},
	}
	refreshLabel(bag)
	model.Parent = folder
	nextId = id
	bags[id] = bag
	bagCount += 1
	return bag
end

-- Lays a bag of items on the ground at position. items are { id, count, dur? }.
-- kind is "Drop", "Death" or "Admin". Returns the new bag's id.
function LootService.spawn(position: Vector3, items: { Slot }, ownerName: string, kind: string, ownerId: number?): number?
	local clean: { Slot } = {}
	for _, s in ipairs(items) do
		if DEF[s.id] and type(s.count) == "number" and s.count > 0 then
			table.insert(clean, { id = s.id, count = math.floor(s.count), dur = s.dur })
		end
	end
	if #clean == 0 then return nil end
	local bag = newBag(groundAt(position, {}), clean, ownerName, kind, ownerId)
	return bag.id
end

-- Your own recent drop bag close by, with room left: drops pile into it.
local function ownBagNear(player: Player, position: Vector3): Bag?
	for _, b in pairs(bags) do
		if b.kind == "Drop" and b.ownerId == player.UserId and #b.items < CFG.MaxEntries then
			local pivot = b.model:GetPivot().Position
			if (pivot - position).Magnitude <= CFG.MergeRadius then return b end
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Dropping from the pack or hotbar
---------------------------------------------------------------------------
-- list is the player's inv.bag or inv.bar, index the slot. count nil = the whole stack.
-- GameServer has already checked the slot, the held weapon and the character.
function LootService.drop(player: Player, list, index: number, count: number?): (boolean, string?)
	if not allowed(player) then return false, "Slow down." end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and hum and hum.Health > 0) then return false, nil end
	local s = list[index]
	if not s then return false, nil end
	local n = s.count
	if count ~= nil then
		if typeof(count) ~= "number" or count ~= count or count < 1 then return false, nil end
		n = math.min(math.floor(count), s.count)
	end

	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local at = root.Position + look * CFG.DropAhead
	local entry: Slot = { id = s.id, count = n, dur = s.dur }

	-- a drop next to your own bag joins it: a plain table insert that cannot fail
	-- part-way, so the item is never in the bag and the pack at once
	local bag = ownBagNear(player, at)
	if bag then
		if n >= s.count then list[index] = false else s.count -= n end
		table.insert(bag.items, entry)
		bag.expires = os.clock() + CFG.Seconds.Drop
		local shown, err = pcall(changed, bag)
		if not shown then warn("LootService: bag display failed:", err) end
		return true, nil
	end
	if bagsOf(player.UserId) >= CFG.MaxOwnBags then
		return false, "You have left too many bags lying about."
	end
	-- a new bag: take it out of the pack, then make the bag; if that fails the
	-- item goes straight back, and the bag was never registered
	if n >= s.count then list[index] = false else s.count -= n end
	local name = player:GetAttribute("CharacterName") or player.DisplayName
	local ok, err = pcall(newBag, groundAt(at, { char }), { entry }, tostring(name), "Drop", player.UserId)
	if not ok then
		warn("LootService: drop failed, item returned:", err)
		local back = list[index]
		if back and back.id == entry.id and back.dur == nil and entry.dur == nil then
			back.count += n
		else
			list[index] = { id = entry.id, count = n, dur = entry.dur }
		end
		return false, "Could not drop that."
	end
	return true, nil
end

---------------------------------------------------------------------------
-- Opening and taking
---------------------------------------------------------------------------
local function inReach(player: Player, bag: Bag): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and hum and hum.Health > 0) then return false end
	return (root.Position - bag.model:GetPivot().Position).Magnitude <= CFG.Reach
end

local function open(player: Player, bag: Bag)
	if not (hooks.current(player) and inReach(player, bag)) then return end
	for _, other in pairs(bags) do other.viewers[player] = nil end
	bag.viewers[player] = true
	remote:FireClient(player, "Open", payload(bag))
end

-- Takes one entry (index, which must still hold expectId) or, with index nil, all that fits.
local function take(player: Player, bag: Bag, index: number?, expectId: string?)
	local inv = hooks.inventory(player)
	if not (inv and inReach(player, bag)) then return end
	local moved, full = 0, false
	if index ~= nil then
		local s = bag.items[index]
		if not s or s.id ~= expectId then
			-- someone else took it first, or the request repeated: show what is there now
			remote:FireClient(player, "Update", payload(bag))
			return
		end
		local n = moveIntoPack(inv, s)
		moved += n
		s.count -= n
		if s.count <= 0 then table.remove(bag.items, index) else full = true end
	else
		local i = 1
		while i <= #bag.items do
			local s = bag.items[i]
			local n = moveIntoPack(inv, s)
			moved += n
			s.count -= n
			if s.count <= 0 then
				table.remove(bag.items, i)
			else
				full = true
				i += 1
			end
		end
	end
	if moved > 0 then hooks.sync(player) end
	if full then hooks.notify(player, "Your pack is full.") end
	changed(bag)
end

remote.OnServerEvent:Connect(function(player: Player, action, bagId, index, expectId)
	if not hooks or typeof(bagId) ~= "number" then return end
	local bag = bags[bagId]
	if action == "Close" then
		if bag then bag.viewers[player] = nil end
		return
	end
	if not bag then
		remote:FireClient(player, "Close", bagId)
		return
	end
	if not allowed(player) then return end
	if action == "Open" then
		open(player, bag)
	elseif action == "Take" then
		if typeof(index) ~= "number" or index ~= math.floor(index) or typeof(expectId) ~= "string" then return end
		take(player, bag, index, expectId)
	elseif action == "TakeAll" then
		take(player, bag, nil, nil)
	end
end)

-- The prompt opens the bag on the server too, so a client that missed the
-- prompt's own event still gets the window.
local function hookPrompt(model: Instance)
	local body = model:IsA("Model") and model.PrimaryPart
	local prompt = body and body:FindFirstChild("LootPrompt")
	if not (prompt and prompt:IsA("ProximityPrompt")) then return end
	prompt.Triggered:Connect(function(player)
		local id = model:GetAttribute(CFG.BagAttribute)
		local bag = typeof(id) == "number" and bags[id]
		if hooks and bag and allowed(player) then open(player, bag) end
	end)
end
folder.ChildAdded:Connect(hookPrompt)

---------------------------------------------------------------------------
-- Housekeeping: one loop for every bag
---------------------------------------------------------------------------
task.spawn(function()
	while true do
		task.wait(CFG.HousekeepSeconds)
		local now = os.clock()
		for _, bag in pairs(bags) do
			if now >= bag.expires or not bag.model.Parent then removeBag(bag) end
		end
		for viewer in pairs(buckets) do
			if not viewer.Parent then buckets[viewer] = nil end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	buckets[player] = nil
	for _, bag in pairs(bags) do bag.viewers[player] = nil end
end)

function LootService.init(h)
	hooks = h
end

-- Admin and test hook: ServerStorage.SpawnLootBag:Invoke(position, items?) -> bagId.
-- With no items it fills the bag with a few random items that the F2 menu lists.
local function randomItems(): { Slot }
	local ids = {}
	for id, def in pairs(DEF) do
		if not (def.hidden or def.secret or def.dev or def.boss) then table.insert(ids, id) end
	end
	table.sort(ids)
	local out: { Slot } = {}
	for _ = 1, math.min(4, #ids) do
		local id = table.remove(ids, math.random(1, #ids))
		table.insert(out, { id = id, count = math.random(1, math.min(DEF[id].stack or 1, 5)) })
	end
	return out
end
do
	local ServerStorage = game:GetService("ServerStorage")
	local hook = ServerStorage:FindFirstChild("SpawnLootBag") or Instance.new("BindableFunction")
	hook.Name = "SpawnLootBag"
	hook.OnInvoke = function(position: Vector3, items: { Slot }?)
		if typeof(position) ~= "Vector3" then return nil end
		return LootService.spawn(position, items or randomItems(), "Admin", "Admin")
	end
	hook.Parent = ServerStorage
end

function LootService.contents(bagId: number)
	local bag = bags[bagId]
	return bag and payload(bag) or nil
end

function LootService.count(): number
	return bagCount
end

return LootService
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.LootClient', class = 'LocalScript', source = [=[
-- Purpose: the loot bag window: what a bag on the ground holds, with Take and Take all.
-- Dependencies: ElysiumUI (design system), ItemData, LootConfig, ObjectPool; LootRemote from LootService.
-- Public: none. Opens when the server says so (the bag's prompt); closes on Close, walking away, or the bag going.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local CFG = require(ReplicatedStorage:WaitForChild("LootConfig"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local remote = ReplicatedStorage:WaitForChild(CFG.Remote)

local DEF = ITEMS.Items
local C = UI.Color
local player = Players.LocalPlayer

local ROW_H = 52
local PANEL_W = UI.Size.PanelNarrow
local LIST_MAX = 6 -- rows shown before the list scrolls

local root, gui = UI.screen("ElysiumLoot", 40)
gui.Enabled = false

local panel = UI.panel({ Name = "LootPanel", Visible = false, Parent = root }, { frieze = false })
local dock = UI.dock(panel, "right", PANEL_W, 140 + ROW_H * LIST_MAX)
UI.padding(panel, UI.Space.l, UI.Space.l)
UI.topRule(panel)

UI.text("Eyebrow", "On the ground", { Position = UDim2.fromOffset(0, 0), Parent = panel })
local title = UI.text("WindowTitle", "", { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 28), TextTruncate = Enum.TextTruncate.AtEnd, Parent = panel })

local list = UI.new("ScrollingFrame", {
	Name = "Rows",
	Position = UDim2.fromOffset(0, 58),
	Size = UDim2.new(1, 0, 0, ROW_H * LIST_MAX),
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

local current -- the payload being shown: { id, title, kind, items }
local takeAllButton = UI.button("Take all", function()
	if current then remote:FireServer("TakeAll", current.id) end
end, { LayoutOrder = 2, Size = UDim2.fromOffset(120, 34), Parent = footer }, "primary")
local closeButton = UI.button("Close", nil, { LayoutOrder = 1, Size = UDim2.fromOffset(96, 34), Parent = footer }, "ghost")
UI.selectable(takeAllButton)
UI.selectable(closeButton)

---------------------------------------------------------------------------
-- Rows come from a pool; each keeps its icon until the item changes
---------------------------------------------------------------------------
local function makeRow(): Instance
	local row = UI.panel({ Size = UDim2.new(1, -8, 0, ROW_H), BackgroundTransparency = 0 }, { raised = true })
	local well = UI.new("Frame", {
		Name = "Well",
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.fromOffset(ROW_H - 8, ROW_H - 8),
		BackgroundTransparency = 1,
		Parent = row,
	})
	well:SetAttribute("ItemId", "")
	UI.text("CardTitle", "", { Name = "ItemName", Position = UDim2.fromOffset(ROW_H + 4, 6), Size = UDim2.new(1, -ROW_H - 110, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	UI.text("Small", "", { Name = "Detail", Position = UDim2.fromOffset(ROW_H + 4, 27), Size = UDim2.new(1, -ROW_H - 110, 0, 18), Parent = row })
	local take = UI.button("Take", nil, {
		Name = "Take",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(84, 32),
		Parent = row,
	}, "ghost")
	UI.selectable(take)
	return row
end
local rowPool = ObjectPool.new(makeRow, CFG.MaxEntries)
local rows = {} -- live rows in order: { frame, conn }

local function clearRows()
	for _, r in ipairs(rows) do
		r.conn:Disconnect()
		rowPool:give(r.frame)
	end
	table.clear(rows)
end

local function setIcon(well: Frame, id: string)
	if well:GetAttribute("ItemId") == id then return end
	for _, ch in ipairs(well:GetChildren()) do ch:Destroy() end
	well:SetAttribute("ItemId", id)
	local def = DEF[id]
	if def then UI.itemIcon(def, well) end
end

local function render()
	clearRows()
	if not current then return end
	title.Text = UI.styleText("WindowTitle", ("%s's %s"):format(current.title, current.kind == "Death" and "pouch" or "bag"))
	for i, s in ipairs(current.items) do
		local def = DEF[s.id]
		local frame = rowPool:take()
		frame.LayoutOrder = i
		setIcon(frame.Well, s.id)
		frame.ItemName.Text = def and def.name or s.id
		frame.Detail.Text = UI.styleText("Small", s.count > 1 and ("x%d"):format(s.count) or (def and def.kind or ""))
		local itemId = s.id
		local conn = frame.Take.Activated:Connect(function()
			if current then remote:FireServer("Take", current.id, i, itemId) end
		end)
		frame.Parent = list
		table.insert(rows, { frame = frame, conn = conn })
	end
	takeAllButton.Visible = #current.items > 0
end

---------------------------------------------------------------------------
-- Open and close. The window closes when the bag's prompt hides (walked
-- away), when the bag streams out or is gone, or on Close / B / Escape.
---------------------------------------------------------------------------
local watch = {} -- connections that end the window

local function stopWatching()
	for _, c in ipairs(watch) do c:Disconnect() end
	table.clear(watch)
end

local function bagModel(id: number): Model?
	local folder = workspace:FindFirstChild(CFG.Folder)
	if not folder then return nil end
	for _, m in ipairs(folder:GetChildren()) do
		if m:GetAttribute(CFG.BagAttribute) == id then return m :: Model end
	end
	return nil
end

local close

local function watchBag(id: number)
	stopWatching()
	local m = bagModel(id)
	if not m then return end
	table.insert(watch, m.AncestryChanged:Connect(function(_, parent)
		if not parent then close(true) end
	end))
	local prompt = m:FindFirstChild("LootPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		table.insert(watch, prompt.PromptHidden:Connect(function() close(true) end))
	end
end

close = function(tellServer: boolean)
	if not current then return end
	local id = current.id
	current = nil
	stopWatching()
	clearRows()
	UI.setOverlay("Loot", false)
	UI.clearSelection()
	dock.hide()
	task.delay(UI.dur(UI.Motion.Panel), function()
		if not current then gui.Enabled = false end
	end)
	if tellServer then remote:FireServer("Close", id) end
end

local function open(data)
	local fresh = not current or current.id ~= data.id
	current = data
	gui.Enabled = true
	render()
	if fresh then
		watchBag(data.id)
		UI.setOverlay("Loot", true)
		dock.show()
		UI.select(rows[1] and rows[1].frame.Take or takeAllButton)
	end
end

closeButton.Activated:Connect(function() close(true) end)

remote.OnClientEvent:Connect(function(event, data)
	if event == "Open" then
		open(data)
	elseif event == "Update" then
		if current and current.id == data.id then
			current = data
			render()
			if UI.isGamepad() then UI.select(rows[1] and rows[1].frame.Take or takeAllButton) end
		end
	elseif event == "Close" then
		if current and current.id == data then close(false) end
	end
end)

-- B on a gamepad closes; F is block in combat, so Take all has no letter key
UserInputService.InputBegan:Connect(function(input)
	if current and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape) then
		close(true)
	end
end)

-- another menu taking the screen closes the bag
UI.OverlayChanged:Connect(function(name, isOpen)
	if isOpen and name ~= "Loot" and current then close(true) end
end)
player.CharacterRemoving:Connect(function() close(true) end)
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
local function dropPouch(position, items, ownerName)
	if #items == 0 then return end
	local pouch = Instance.new("Part")
	pouch.Name = "LootPouch"
	pouch.Size = Vector3.new(1.4, 1, 1.4)
	pouch.Shape = Enum.PartType.Ball
	pouch.Color = Color3.fromHex("#8a6a44")
	pouch.Material = Enum.Material.Fabric
	pouch.Anchored = false
	pouch.CanCollide = true
	pouch.CFrame = CFrame.new(position + Vector3.new(0, 1.5, 0))
	pouch.Parent = workspace
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Take"
	prompt.ObjectText = ownerName .. "'s pouch"
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = pouch
	prompt.Triggered:Connect(function(player)
		if not current(player) then return end
		local left = {}
		for _, it in ipairs(items) do
			local rest = addItem(player, it.id, it.count)
			if rest > 0 then table.insert(left, { id = it.id, count = rest }) end
		end
		items = left
		if #items == 0 then
			pouch:Destroy()
		else
			notify(player, "Your pack is full.")
		end
	end)
	task.delay(ITEMS.DeathLoss.PouchSeconds, function()
		if pouch.Parent then pouch:Destroy() end
	end)
end
]=], [=[
-- [ElysiumLoot] the pouch is a loot bag (LootService): anyone near can open it and take what fits
local LOOT = require(game:GetService("ServerScriptService"):WaitForChild("LootService"))
LOOT.init({ current = current, inventory = inventory, sync = sync, notify = notify })
local function dropPouch(position, items, ownerName)
	if #items == 0 then return end
	LOOT.spawn(position, items, ownerName, "Death")
end
]=] }, { [=[
	elseif action == "Sort" then
		sortBag(inv)
		sync(player)]=], [=[
	elseif action == "Drop" then
		-- [ElysiumLoot] a, b = container, index; cc = how many (nil drops the stack). It lands in a bag on the ground.
		local list = container(inv, a)
		if not (list and validIndex(list, b) and list[b]) then return end
		local char = player.Character
		local state = char and char:GetAttribute("CombatState")
		if state and state ~= "idle" then
			notify(player, "You can't do that now.")
			return
		end
		local def = DEF[list[b].id]
		local held = list == inv.bar and b == inv.active and def and def.kind == "weapon"
		if held and not c.proficiencies.Fist then
			notify(player, "Hold another weapon first. You have not learned to fight barehanded.")
			sync(player)
			return
		end
		local ok, msg = LOOT.drop(player, list, b, cc)
		if msg then notify(player, msg) end
		if ok and held and not list[b] then holster(player, c) end
		sync(player)
	elseif action == "Sort" then
		sortBag(inv)
		sync(player)]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.InventoryClient', hunks = { { [=[
local cancelButton = UI.button("Cancel", nil, { LayoutOrder = 3, Size = UDim2.fromOffset(96, 32), Parent = actions }, "ghost")]=], [=[
-- [ElysiumLoot] drop the picked stack into a bag on the ground
local dropButton = UI.button("Drop", nil, { LayoutOrder = 3, Size = UDim2.fromOffset(96, 32), Parent = actions }, "ghost")
UI.selectable(dropButton)
local cancelButton = UI.button("Cancel", nil, { LayoutOrder = 4, Size = UDim2.fromOffset(96, 32), Parent = actions }, "ghost")]=] }, { [=[
		list = { { "LMB", "Drag or pick" }, { "RMB", "Use or hold" }, { "B", "Close" } }]=], [=[
		list = { { "LMB", "Drag or pick" }, { "RMB", "Use or hold" }, { "Drag out", "Drop" }, { "B", "Close" } } -- [ElysiumLoot]]=] }, { [=[
cancelButton.Activated:Connect(function() setPicked(nil) end)]=], [=[
cancelButton.Activated:Connect(function() setPicked(nil) end)
dropButton.Activated:Connect(function() -- [ElysiumLoot]
	local e = picked
	setPicked(nil)
	if e and slotData(e) then remote:FireServer("Drop", e.container, e.index) end
end)]=] }, { [=[
	local target = slotAt(UserInputService:GetMouseLocation())
	if target and target ~= d.from then
		remote:FireServer("Move", d.from.container, d.from.index, target.container, target.index)
	end]=], [=[
	local m = UserInputService:GetMouseLocation()
	local target = slotAt(m)
	if target and target ~= d.from then
		remote:FireServer("Move", d.from.container, d.from.index, target.container, target.index)
	elseif not target then
		-- [ElysiumLoot] let go outside the inventory panel: drop it on the ground
		local p, s = panel.AbsolutePosition, panel.AbsoluteSize
		local inside = m.X >= p.X and m.X <= p.X + s.X and m.Y >= p.Y and m.Y <= p.Y + s.Y
		if not inside then remote:FireServer("Drop", d.from.container, d.from.index) end
	end]=] }, { [=[
dim.Activated:Connect(function() setOpen(false) end)]=], [=[
local droppedAt = 0 -- [ElysiumLoot] when an item was last dragged out and dropped
dim.Activated:Connect(function()
	-- deferred: the drag's own mouse-up runs first and marks a drop
	task.defer(function()
		if os.clock() - droppedAt < 0.5 then return end
		setOpen(false)
	end)
end)]=] }, { [=[
		if not inside then remote:FireServer("Drop", d.from.container, d.from.index) end]=], [=[
		if not inside then
			droppedAt = os.clock()
			remote:FireServer("Drop", d.from.container, d.from.index)
		end]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
local lastCall = {}
local function invoke(player, action, a, b)]=], [=[
-- [ElysiumLoot] a bag of a few random items on the ground ahead, for testing drops and looting
handlers.LootBag = function(player)
	local hook = ServerStorage:FindFirstChild("SpawnLootBag")
	if not hook then return { ok = false, msg = "Loot bags are not installed." } end
	local pos = spotFor(player, 1, 1, 6)
	if not pos then return { ok = false, msg = "You have no character." } end
	local id = hook:Invoke(pos)
	return { ok = id ~= nil, msg = id and "A loot bag lies ahead of you." or "Could not make a bag." }
end

local lastCall = {}
local function invoke(player, action, a, b)]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
	row(tl, "Swing and hook course", nil, "THREE SWING BARS AND TWO HOOK RINGS AHEAD OF YOU", { { text = "Build", onClick = function() call("TraverseCourse") end } }, 32)]=], [=[
	row(tl, "Swing and hook course", nil, "THREE SWING BARS AND TWO HOOK RINGS AHEAD OF YOU", { { text = "Build", onClick = function() call("TraverseCourse") end } }, 32)
	-- [ElysiumLoot] a bag of random items on the ground, to test dropping and looting
	row(tl, "Loot bag", nil, "A BAG OF RANDOM ITEMS AHEAD OF YOU", { { text = "Spawn", onClick = function() call("LootBag") end } }, 33)]=] } } })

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
local backup = ServerStorage:FindFirstChild("LootInstallBackup") or Instance.new("Folder")
backup.Name = "LootInstallBackup"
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
	if s:IsA("LuaSourceContainer") then s.Source = n.source end
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("LootInstallReport") or Instance.new("StringValue")
rv.Name = "LootInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[LootInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


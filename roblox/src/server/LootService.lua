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
local WM = require(script.Parent:WaitForChild("WorkplaceModels")) -- [Workplaces]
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
	-- [Workplaces] a tied leather sack over the unseen body
	if WM.put("LootBag", CFrame.identity, m, { tint = WM.CFG.Sack }) then
		WM.veil(m, { "Sack" })
		WM.clear(m, { "Neck", "Cord", "Tuft" })
	end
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
			local look = model:FindFirstChild("Look") -- [Workplaces]
			if look and look:IsA("BasePart") then WM.tint(look, WM.CFG.DeathSack) end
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

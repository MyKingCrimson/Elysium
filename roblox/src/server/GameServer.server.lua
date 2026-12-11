-- Elysium: Ringbearers — game flow and inventory (server)
-- Put this Script in ServerScriptService, named "GameServer".
--
-- Game flow: characters do not load on join. The client shows the main menu
-- and sends "Play"; only then does the Ringbearer appear. On death the
-- character reloads after Players.RespawnTime.
--
-- Inventory: a backpack (ItemData.BagSize slots) and a hotbar (ItemData.BarSize,
-- keys 1-9). The server owns the data; clients send requests and get a full
-- "Sync" back. Weapons equip through the combat server's CombatEquip hook,
-- so a player can only hold a weapon they carry. Not saved between sessions
-- yet (no DataStore while the place is unpublished).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items

local function remoteEvent(name)
	local r = ReplicatedStorage:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = ReplicatedStorage
	end
	return r
end
local gameRemote = remoteEvent("GameRemote")
local invRemote = remoteEvent("InventoryRemote")

Players.CharacterAutoLoads = false

---------------------------------------------------------------------------
-- Map hooks: where the menu camera looks, and the named places for the
-- "entering" title cards. Read from the world map if it is in the place.
---------------------------------------------------------------------------
local function findFocus()
	local spawnMarker = workspace:FindFirstChild("HearthholmSpawn", true)
	if spawnMarker and spawnMarker:IsA("BasePart") then return spawnMarker end
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	return spawn
end

local focusPart = findFocus()
ReplicatedStorage:SetAttribute("MenuFocus", focusPart and focusPart.Position or Vector3.new(0, 5, 0))

local index = ReplicatedStorage:FindFirstChild("LocationIndex") or Instance.new("Folder")
index.Name = "LocationIndex"
index:ClearAllChildren()
local map = workspace:FindFirstChild("ElysiumMap")
local locations = map and map:FindFirstChild("Locations")
if locations then
	for _, marker in ipairs(locations:GetChildren()) do
		local pos = marker:IsA("BasePart") and marker.Position or (marker:IsA("Model") and marker:GetPivot().Position)
		if pos then
			local v = Instance.new("Vector3Value")
			v.Name = marker.Name
			v.Value = pos
			v:SetAttribute("Radius", marker:GetAttribute("Radius") or 200)
			v:SetAttribute("Kind", marker:GetAttribute("Kind") or "")
			v.Parent = index
		end
	end
end
index.Parent = ReplicatedStorage

---------------------------------------------------------------------------
-- Inventory data
---------------------------------------------------------------------------
-- inv = { bag = {slot...}, bar = {slot...}, active = hotbar index or 0 }
-- slot = false (empty) or { id = "Sword", count = 1 }
local inventories = {}
local cooldowns = {} -- [player] = { [itemId] = readyAt }

local function newInventory()
	local inv = { bag = {}, bar = {}, active = ITEMS.Starter.active or 0 }
	for i = 1, ITEMS.BagSize do inv.bag[i] = false end
	for i = 1, ITEMS.BarSize do inv.bar[i] = false end
	for i, e in ipairs(ITEMS.Starter.bar) do inv.bar[i] = { id = e[1], count = e[2] } end
	for i, e in ipairs(ITEMS.Starter.bag) do inv.bag[i] = { id = e[1], count = e[2] } end
	return inv
end

local function sync(player, notice)
	local inv = inventories[player]
	if not inv then return end
	invRemote:FireClient(player, "Sync", inv, notice)
end

local function notify(player, text)
	invRemote:FireClient(player, "Notice", text)
end

local function container(inv, name)
	if name == "bag" then return inv.bag end
	if name == "bar" then return inv.bar end
	return nil
end

-- Adds items to the bag, filling stacks first. Returns how many did not fit.
local function addItem(player, id, count)
	local inv = inventories[player]
	local def = DEF[id]
	if not (inv and def) then return count end
	for _, list in ipairs({ inv.bar, inv.bag }) do
		for _, s in ipairs(list) do
			if s and s.id == id and s.count < def.stack then
				local n = math.min(count, def.stack - s.count)
				s.count += n
				count -= n
				if count == 0 then break end
			end
		end
		if count == 0 then break end
	end
	for i, s in ipairs(inv.bag) do
		if count == 0 then break end
		if not s then
			local n = math.min(count, def.stack)
			inv.bag[i] = { id = id, count = n }
			count -= n
		end
	end
	sync(player)
	return count
end

---------------------------------------------------------------------------
-- Equipping through the combat server
---------------------------------------------------------------------------
local function combatEquip(char, weapon)
	local hook = ServerStorage:FindFirstChild("CombatEquip")
	if not hook then return false end
	local ok, result = pcall(function() return hook:Invoke(char, weapon) end)
	return ok and result
end

local function equipActive(player)
	local inv = inventories[player]
	local char = player.Character
	if not (inv and char) then return end
	local s = inv.bar[inv.active]
	local def = s and DEF[s.id]
	if def and def.kind == "weapon" then
		combatEquip(char, def.weapon)
	end
end

---------------------------------------------------------------------------
-- Using items
---------------------------------------------------------------------------
local healing = {} -- [player] = token

local function useItem(player, list, i)
	local inv = inventories[player]
	local s = list[i]
	local def = s and DEF[s.id]
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (def and hum and hum.Health > 0) then return end
	local use = def.use
	if not use then
		if def.kind == "currency" and s.id == "PathCoin" then
			notify(player, "Press it into a Path shrine to mark where you wake.")
		end
		return
	end
	local state = char:GetAttribute("CombatState")
	if use.needIdle and state and state ~= "idle" then
		notify(player, "You can't do that now.")
		return
	end
	cooldowns[player] = cooldowns[player] or {}
	local t = os.clock()
	if (cooldowns[player][s.id] or 0) > t then
		notify(player, ("%s is not ready."):format(def.name))
		return
	end
	if hum.Health >= hum.MaxHealth then
		notify(player, "You are not hurt.")
		return
	end
	cooldowns[player][s.id] = t + (use.cooldown or 1)
	s.count -= 1
	if s.count <= 0 then list[i] = false end
	sync(player)

	if (use.over or 0) <= 0 then
		hum.Health = math.min(hum.MaxHealth, hum.Health + use.heal)
		invRemote:FireClient(player, "Used", s.id, 0)
		return
	end
	-- heal over time; a hit breaks it
	local token = (healing[player] or 0) + 1
	healing[player] = token
	invRemote:FireClient(player, "Used", s.id, use.over)
	task.spawn(function()
		local steps = math.max(1, math.floor(use.over / 0.25))
		local per = use.heal / steps
		local last = hum.Health
		for _ = 1, steps do
			task.wait(use.over / steps)
			if healing[player] ~= token or not hum.Parent or hum.Health <= 0 then return end
			if hum.Health < last - 0.01 then
				notify(player, "The bandage slips.")
				invRemote:FireClient(player, "UseBroken", s.id)
				return
			end
			hum.Health = math.min(hum.MaxHealth, hum.Health + per)
			last = hum.Health
		end
	end)
end

---------------------------------------------------------------------------
-- Requests from the client
---------------------------------------------------------------------------
local function validIndex(list, i)
	return typeof(i) == "number" and i == math.floor(i) and i >= 1 and i <= #list
end

local function sortBag(inv)
	local items = {}
	for _, s in ipairs(inv.bag) do
		if s then table.insert(items, s) end
	end
	-- merge stacks of the same item
	local merged, byId = {}, {}
	for _, s in ipairs(items) do
		local def = DEF[s.id]
		local into = byId[s.id]
		if into and def and into.count < def.stack then
			local n = math.min(s.count, def.stack - into.count)
			into.count += n
			s.count -= n
		end
		if s.count > 0 then
			table.insert(merged, s)
			byId[s.id] = s
		end
	end
	table.sort(merged, function(a, b)
		local da, db = DEF[a.id], DEF[b.id]
		local ka, kb = ITEMS.KindOrder[da.kind] or 9, ITEMS.KindOrder[db.kind] or 9
		if ka ~= kb then return ka < kb end
		return da.name < db.name
	end)
	for i = 1, ITEMS.BagSize do inv.bag[i] = merged[i] or false end
end

invRemote.OnServerEvent:Connect(function(player, action, a, b, c, d)
	local inv = inventories[player]
	if not inv then return end
	if action == "Move" then
		-- a, b = from container, index; c, d = to container, index
		local from, to = container(inv, a), container(inv, c)
		if not (from and to and validIndex(from, b) and validIndex(to, d)) then return end
		if from == to and b == d then return end
		local s, t = from[b], to[d]
		if not s then return end
		local def = DEF[s.id]
		if t and t.id == s.id and def and def.stack > 1 then
			local n = math.min(s.count, def.stack - t.count)
			t.count += n
			s.count -= n
			if s.count <= 0 then from[b] = false end
		else
			from[b], to[d] = t, s
		end
		-- the held weapon follows its slot
		if from == inv.bar and b == inv.active then
			if to == inv.bar then inv.active = d end
		elseif to == inv.bar and d == inv.active and from == inv.bar then
			inv.active = b
		end
		sync(player)
		equipActive(player)
	elseif action == "Activate" then
		-- a = hotbar index (keys 1-9 or a click on the hotbar)
		if not validIndex(inv.bar, a) then return end
		local s = inv.bar[a]
		local def = s and DEF[s.id]
		if not def then return end
		if def.kind == "weapon" then
			local char = player.Character
			if char and combatEquip(char, def.weapon) then
				inv.active = a
				sync(player)
			end
		else
			useItem(player, inv.bar, a)
		end
	elseif action == "Use" then
		-- a, b = container, index (right-click in the inventory)
		local list = container(inv, a)
		if not (list and validIndex(list, b)) then return end
		local s = list[b]
		local def = s and DEF[s.id]
		if not def then return end
		if def.kind == "weapon" then
			if list == inv.bag then
				-- move it to the first free hotbar slot (or swap into the active one), then hold it
				local target
				for i, slot in ipairs(inv.bar) do
					if not slot then target = i break end
				end
				target = target or (inv.active > 0 and inv.active or 1)
				list[b], inv.bar[target] = inv.bar[target], s
				inv.active = target
				sync(player)
				equipActive(player)
			else
				if player.Character and combatEquip(player.Character, def.weapon) then
					inv.active = b
					sync(player)
				end
			end
		else
			useItem(player, list, b)
		end
	elseif action == "Sort" then
		sortBag(inv)
		sync(player)
	elseif action == "Request" then
		sync(player)
	end
end)

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------
local playing = {}

local function spawnCharacter(player)
	if not player.Parent then return end
	player:LoadCharacter()
end

local function onCharacter(player, char)
	local hum = char:WaitForChild("Humanoid")
	hum.Died:Connect(function()
		healing[player] = nil
		task.wait(Players.RespawnTime)
		if player.Parent and player.Character == char then spawnCharacter(player) end
	end)
	-- the combat server gives every new character its default weapon;
	-- once it has, swap to the weapon held in the hotbar
	task.spawn(function()
		local t0 = os.clock()
		while char.Parent and char:GetAttribute("Weapon") == nil and os.clock() - t0 < 10 do
			task.wait(0.1)
		end
		for _ = 1, 20 do
			if not char.Parent then return end
			local inv = inventories[player]
			local s = inv and inv.bar[inv.active]
			local def = s and DEF[s.id]
			if not (def and def.kind == "weapon") then
				-- holding no weapon slot: point the active slot at the weapon the character has
				for i, slot in ipairs(inv and inv.bar or {}) do
					local sd = slot and DEF[slot.id]
					if sd and sd.weapon == char:GetAttribute("Weapon") then
						inv.active = i
						sync(player)
						break
					end
				end
				return
			end
			if combatEquip(char, def.weapon) then return end
			task.wait(0.25)
		end
	end)
end

local function onPlayer(player)
	player:SetAttribute("UsesInventory", true)
	inventories[player] = newInventory()
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then onCharacter(player, player.Character) end
	if focusPart then
		pcall(function() player.ReplicationFocus = focusPart end)
	end
	sync(player)
end

gameRemote.OnServerEvent:Connect(function(player, action)
	if action == "Play" then
		if playing[player] and player.Character then return end
		playing[player] = true
		pcall(function() player.ReplicationFocus = nil end)
		spawnCharacter(player)
	end
end)

Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end
Players.PlayerRemoving:Connect(function(player)
	inventories[player] = nil
	cooldowns[player] = nil
	healing[player] = nil
	playing[player] = nil
end)

-- For other server scripts (loot, shops, quests): give an item.
local give = ServerStorage:FindFirstChild("GiveItem") or Instance.new("BindableFunction")
give.Name = "GiveItem"
give.OnInvoke = function(player, id, count)
	return addItem(player, id, count or 1)
end
give.Parent = ServerStorage

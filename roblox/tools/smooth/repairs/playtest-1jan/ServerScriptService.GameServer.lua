-- Elysium: Ringbearers — characters, saving, game flow and inventory (server)
-- Put this Script in ServerScriptService, named "GameServer".
--
-- Characters: each player has up to MAX_SLOTS Ringbearers (name, people, ring
-- cracks, inventory, proficiencies, attributes). The title menu lists them,
-- creates new ones and picks one to play. Saved with DataStores; while the
-- place is unpublished (or Studio API access is off) it runs without saving
-- and tells the menu so.
--
-- Game flow: characters do not load on join; "Play" on a slot spawns it.
-- On death the character reloads after Players.RespawnTime, minus some of
-- the pack (dropped in a pouch others can loot). When the ring shatters the
-- Ringbearer is lost: the slot is marked Shattered and the player goes back
-- to the title menu. (A way to restore a shattered character, by beating a
-- hard boss and surviving its timer, is planned and not built.)
--
-- Inventory: a pack (ItemData.BagSize slots) and a hotbar (ItemData.BarSize,
-- keys 1-9). The server owns the data; clients send requests and get a full
-- "Sync" back. Weapons equip through the combat server's CombatEquip hook.
-- Pressing the held weapon's key again holsters it, only for characters
-- proficient in the fist style, who then fight barehanded (WeaponData.Fists).
-- Carry weight over the limit (from Strength, and a little from Vigor) slows
-- you (CarrySlow attribute).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DataStoreService = game:GetService("DataStoreService")
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")

local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local RACES = require(ReplicatedStorage:WaitForChild("RaceData"))
local DEF = ITEMS.Items
-- [ElysiumEquip] race bodies, worn gear and body upgrades
local EQUIP = require(game:GetService("ServerScriptService"):WaitForChild("EquipmentService"))
-- [ElysiumSkills] Strength, Dexterity, Magic Attunement, Hunting
local SKILLS = require(game:GetService("ServerScriptService"):WaitForChild("SkillService"))
local PROG = SKILLS.PROG -- [ElysiumProgression] ProgressionService: stats, cards, abilities, shared jobs
-- [ElysiumCraft] skills, gold, market journal, session locks
local CRAFT = require(game:GetService("ServerScriptService"):WaitForChild("CraftService"))
-- [ElysiumRecipe] recipe book: scrolls, component discovery
local RECIPES = require(game:GetService("ServerScriptService"):WaitForChild("RecipeService"))
local function isRace(id)
	return type(id) == "string" and table.find(RACES.Order, id) ~= nil
end

local MAX_SLOTS = 3
-- [ElysiumProgression] this file saves apart from the main game: see Save in ProgressionConfig before changing it
local STORE_NAME = require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("ProgressionConfig")).Save.Store
local AUTOSAVE = 60
-- In Studio, new characters start proficient in the fist style so holstering
-- can be tested. Live servers start everyone without it.
local DEV_PROFICIENCIES = RunService:IsStudio() and { Fist = true } or {}

local function remote(class, name)
	local r = ReplicatedStorage:FindFirstChild(name)
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = ReplicatedStorage
	end
	return r
end
local gameRemote = remote("RemoteEvent", "GameRemote")
local invRemote = remote("RemoteEvent", "InventoryRemote")
local profileRemote = remote("RemoteFunction", "ProfileRemote")

Players.CharacterAutoLoads = false

---------------------------------------------------------------------------
-- Map hooks: where the menu camera looks, and the named places for the
-- "entering" title cards. Read from the world map if it is in the place.
---------------------------------------------------------------------------
local function findFocus()
	local spawnMarker = workspace:FindFirstChild("HearthholmSpawn", true)
	if spawnMarker and spawnMarker:IsA("BasePart") then return spawnMarker end
	return workspace:FindFirstChildWhichIsA("SpawnLocation", true)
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
			v:SetAttribute("Radius", marker:GetAttribute("Radius") or (marker:GetAttribute("Kind") or marker:GetAttribute("Title")) and 200 or 0) -- a bare marker only places people: no banner
			v:SetAttribute("Kind", marker:GetAttribute("Kind") or "")
			v:SetAttribute("Title", marker:GetAttribute("Title")) -- the name to show, where the marker's own is an id
			v.Parent = index
		end
	end
end
index.Parent = ReplicatedStorage

---------------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------------
local store
do
	local ok, result = pcall(function() return DataStoreService:GetDataStore(STORE_NAME) end)
	if ok then store = result else warn("GameServer: DataStores unavailable, not saving (" .. tostring(result) .. ")") end
end

local profiles = {} -- [player] = { data = profile, saving = bool, slot = index or nil }

local function newInventory()
	local inv = { bag = {}, bar = {}, active = ITEMS.Starter.active or 0 }
	for i = 1, ITEMS.BagSize do inv.bag[i] = false end
	for i = 1, ITEMS.BarSize do inv.bar[i] = false end
	for i, e in ipairs(ITEMS.Starter.bar) do inv.bar[i] = { id = e[1], count = e[2] } end
	for i, e in ipairs(ITEMS.Starter.bag) do inv.bag[i] = { id = e[1], count = e[2] } end
	return inv
end

-- DataStores keep JSON: arrays with holes do not survive, so empty slots
-- are stored as 0 and turned back into false on load.
local function packList(list)
	local out = {}
	for i, s in ipairs(list) do out[i] = s and { id = s.id, count = s.count, dur = s.dur } or 0 end -- [ElysiumCraft] tool wear
	return out
end
local function unpackList(list, size)
	local out = {}
	for i = 1, size do
		local s = list and list[i]
		out[i] = (type(s) == "table" and DEF[s.id]) and { id = s.id, count = s.count, dur = tonumber(s.dur) } or false -- [ElysiumCraft]
	end
	return out
end

local function serialize(profile)
	-- [ElysiumProgression] version 2: jobs lie in account (shared by the slots), the fighting build in each slot
	local out = { version = 2, slots = {}, account = PROG.packAccount(profile) }
	for i = 1, MAX_SLOTS do
		local c = profile.slots[i]
		if c then
			out.slots[i] = {
				name = c.name, race = c.race, created = c.created, cracks = c.cracks, shattered = c.shattered,
				deaths = c.deaths, proficiencies = c.proficiencies, attributes = c.attributes,
				equipment = EQUIP.packEquipment(c), body = c.body or {}, look = EQUIP.packLook(c), -- [ElysiumEquip]
				styles = c.styles, -- [ElysiumFight]
				lore = (type(c.lore) == "table" and c.lore.nf ~= nil) and { v = c.lore.v, q = c.lore.q, f = c.lore.f, r = c.lore.r, sw = c.lore.sw, pm = c.lore.pm } or c.lore, -- [ElysiumLore]
				sea = c.sea, -- [ElysiumLeviathans] the sea goddess's favour (SeaFavourService)
				ship = c.ship, -- [ElysiumShips] ships, crew, hold, officers and the log (CompanyService)
				skills = SKILLS.pack(c), -- [ElysiumSkills]
				build = c.build, -- [ElysiumProgression]
				craft = CRAFT.pack(c), -- [ElysiumCraft]
				inv = { bag = packList(c.inv.bag), bar = packList(c.inv.bar), active = c.inv.active },
			}
		else
			out.slots[i] = 0
		end
	end
	return out
end

local function deserialize(raw)
	local profile = { slots = {} }
	for i = 1, MAX_SLOTS do
		local c = raw and raw.slots and raw.slots[i]
		if type(c) == "table" then
			profile.slots[i] = {
				name = c.name or "Ringbearer", race = isRace(c.race) and c.race or "Human",
				created = c.created or os.time(), cracks = c.cracks or 0, shattered = c.shattered or false,
				deaths = c.deaths or 0, proficiencies = c.proficiencies or {}, attributes = c.attributes or { Strength = 0, Vigor = 0 },
				styles = type(c.styles) == "table" and c.styles or {}, -- [ElysiumFight]
				lore = type(c.lore) == "table" and c.lore or nil, -- [ElysiumLore] quests, flags, standing (QuestService)
				sea = type(c.sea) == "table" and c.sea or nil, -- [ElysiumLeviathans] cleaned by SeaFavour.clean on first use
				ship = type(c.ship) == "table" and c.ship or nil, -- [ElysiumShips] checked by CompanyService on first use
				inv = {
					bag = unpackList(c.inv and c.inv.bag, ITEMS.BagSize),
					bar = unpackList(c.inv and c.inv.bar, ITEMS.BarSize),
					active = (c.inv and c.inv.active) or 0,
				},
			}
			EQUIP.unpackInto(profile.slots[i], c) -- [ElysiumEquip]
			SKILLS.unpackInto(profile.slots[i], c) -- [ElysiumSkills]
			CRAFT.unpackInto(profile.slots[i], c) -- [ElysiumCraft]
		else
			profile.slots[i] = false
		end
	end
	PROG.load(profile, raw) -- [ElysiumProgression] moves a version 1 save over
	return profile
end

local function key(player) return "u_" .. player.UserId end

-- [ElysiumCraft] session-locked saves: one server owns a save at a time (a
-- second server waits, or the player is told to rejoin), saves for one player
-- never overlap or land out of order, and a server that lost its lock stops
-- writing. With the market journal this keeps items and gold from doubling.
local function loadProfile(player)
	local entry = { data = deserialize(nil), saving = false }
	if store then
		local ok, raw = CRAFT.lockedLoad(store, key(player))
		if ok then
			entry.data = deserialize(raw)
			entry.saving = true
			-- [ElysiumProgression] the save as it was before version 2 is kept once, untouched
			if type(raw) == "table" and (raw.version or 1) < 2 then
				local kept, err = pcall(function()
					store:UpdateAsync(key(player) .. "_v1", function(old) return old == nil and raw or nil end)
				end)
				if not kept then warn("GameServer: no copy of the old save of " .. player.Name .. ": " .. tostring(err)) end
			end
		else
			warn("GameServer: could not load " .. player.Name .. ": " .. tostring(raw))
			entry.blocked = tostring(raw)
		end
	end
	return entry
end

-- returns true when the save is on disk (or this server runs without saving)
local function saveProfile(player, release)
	local entry = profiles[player]
	if not entry then return false end
	if not store then return true end
	if not entry.saving then return false end
	while entry.busy do task.wait(0.05) end
	if not entry.saving then return false end
	entry.busy = true
	local data = serialize(entry.data) -- taken after the queue: the newest state wins
	local ok, lost = CRAFT.lockedSave(store, key(player), data, release)
	entry.busy = false
	if release and ok then entry.saving = false end
	if lost then
		entry.saving = false
		warn("GameServer: " .. player.Name .. "'s save was taken by another server")
		if player.Parent then player:Kick("Your save was opened on another server. Rejoin to continue.") end
	end
	return ok
end

local function current(player)
	local entry = profiles[player]
	return entry and entry.slot and entry.data.slots[entry.slot] or nil
end

local function inventory(player)
	local c = current(player)
	return c and c.inv or nil
end

---------------------------------------------------------------------------
-- Carry weight
---------------------------------------------------------------------------
local JOBS = require(game:GetService("ServerScriptService"):WaitForChild("JobPerkService")) -- [ElysiumJobPerks]
local function carry(c, player)
	local share = JOBS.weights(player) -- [ElysiumJobPerks] ore, hides and meat
	local load, bagBonus = 0, 0
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for _, s in ipairs(list) do
			local def = s and DEF[s.id]
			if def then
				load += (def.weight or 0) * s.count * share(s.id, def) -- [ElysiumJobPerks]
				if def.capacity then bagBonus = math.max(bagBonus, def.capacity) end
			end
		end
	end
	load += EQUIP.load(c) -- [ElysiumEquip] worn gear
	local a = c.attributes or {}
	local capacity = ITEMS.Carry.Base -- [ElysiumSkills] old Strength stat retired; the Strength skill sets carry now
		+ (a.Vigor or 0) * ITEMS.Carry.PerVigor + bagBonus
	local strong, cards = SKILLS.carryMul(c) -- [ElysiumSkills] Strength; [ElysiumProgression] what cards add
	capacity = capacity * strong + cards
	return load, capacity
end

local function applyCarry(player)
	local c = current(player)
	local char = player.Character
	if not (c and char) then return end
	local load, capacity = carry(c, player)
	local slow = 0
	if load > capacity * ITEMS.Carry.HeavyAt then
		slow = ITEMS.Carry.HeavySlow
	elseif load > capacity * (char:GetAttribute("CarryGrace") or 1) then -- [ElysiumAbilities]
		slow = ITEMS.Carry.Slow
	end
	if char:GetAttribute("CarrySlow") ~= slow then char:SetAttribute("CarrySlow", slow) end
end

---------------------------------------------------------------------------
-- Inventory sync
---------------------------------------------------------------------------
-- [ItemModels] a forged weapon in the hand shows its metal
local ITEM_MODELS_MODULE = game:GetService("ReplicatedStorage"):FindFirstChild("ItemModels")
local ITEM_MODELS = ITEM_MODELS_MODULE and require(ITEM_MODELS_MODULE)
local function tintHeld(player)
	local c, char = current(player), player.Character
	if not (ITEM_MODELS and c and char) then return end
	local s = c.inv.bar[c.inv.active]
	local def = s and DEF[s.id]
	ITEM_MODELS.showHeld(char, def)
end

local function sync(player)
	local c = current(player)
	if not c then return end
	tintHeld(player) -- [ItemModels]
	local load, capacity = carry(c)
	invRemote:FireClient(player, "Sync", {
		bag = c.inv.bag, bar = c.inv.bar, active = c.inv.active,
		load = load, capacity = capacity,
		fist = c.proficiencies.Fist == true,
	})
	applyCarry(player)
	RECIPES.onInventory(player, c) -- [ElysiumRecipe] first time an item is obtained
end

local function notify(player, text)
	invRemote:FireClient(player, "Notice", text)
end

-- [ElysiumFight] fighting styles saved per character; bandages treat hurt limbs
local LIMBS = require(game:GetService("ServerScriptService"):WaitForChild("LimbService"))
require(game:GetService("ServerScriptService"):WaitForChild("StyleService")).init({ current = current, notify = notify })
require(game:GetService("ServerScriptService"):WaitForChild("SeaFavourService")).init({ current = current, notify = notify }) -- [ElysiumLeviathans]
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
require(game:GetService("ServerScriptService"):WaitForChild("CompanyService")).init({ current = current, notify = notify }) -- [ElysiumShips]
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
require(game:GetService("ServerScriptService"):WaitForChild("CompanyService")).init({ current = current, notify = notify }) -- [ElysiumShips]
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end

-- [ElysiumEquip] hand the equipment service the profile functions
EQUIP.init({ current = current, sync = sync, notify = notify })

local function container(inv, name)
	if name == "bag" then return inv.bag end
	if name == "bar" then return inv.bar end
	return nil
end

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
	for _, list in ipairs({ inv.bar, inv.bag }) do
		for _, s in ipairs(list) do
			if count == 0 then break end
			if s and s.id == id and s.count < def.stack then
				local n = math.min(count, def.stack - s.count)
				s.count += n
				count -= n
			end
		end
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

-- What the character should hold: the active hotbar weapon, or bare hands
-- when holstered (active = 0) and proficient.
local function wantedWeapon(c)
	local s = c.inv.bar[c.inv.active]
	local def = s and DEF[s.id]
	if def and def.kind == "weapon" then return def.weapon end
	if c.inv.active == 0 and c.proficiencies.Fist then return "Fists" end
	return nil
end

local function equipActive(player)
	local c = current(player)
	local char = player.Character
	if not (c and char) then return end
	local w = wantedWeapon(c)
	if w and combatEquip(char, w) then tintHeld(player) end -- [ItemModels]
end

---------------------------------------------------------------------------
-- Using items
---------------------------------------------------------------------------
local cooldowns = {} -- [player] = { [itemId] = readyAt }
local healing = {} -- [player] = token

local CARDS = require(game:GetService("ServerScriptService"):WaitForChild("CardEffects")) -- [ElysiumCards]
local function useItem(player, list, i)
	local s = list[i]
	local def = s and DEF[s.id]
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (def and hum and hum.Health > 0) then return end
	if EQUIP.handles(def) then EQUIP.use(player, list, i) return end -- [ElysiumEquip]
	if DIVE.handles(def) then DIVE.use(player, list, i) return end -- [ElysiumDiving]
	if def.scroll then RECIPES.useScroll(player, list, i) return end -- [ElysiumRecipe] read a recipe scroll
	local use = def.use
	if not use then
		if s.id == "PathCoin" then
			notify(player, "Press it into a Path shrine to mark where you wake.")
		elseif def.kind == "bag" then
			notify(player, ("Carried in your pack, it adds %d to your carry limit."):format(def.capacity))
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
	if hum.Health >= hum.MaxHealth and not LIMBS.isHurt(char) then -- [ElysiumFight] hurt limbs count
		notify(player, "You are not hurt.")
		return
	end
	cooldowns[player][s.id] = t + (use.cooldown or 1)
	s.count -= 1
	if s.count <= 0 then list[i] = false end
	sync(player)

	if (use.over or 0) <= 0 then
		hum.Health = math.min(hum.MaxHealth, hum.Health + use.heal)
		LIMBS.treat(char, use.heal) -- [ElysiumFight]
		invRemote:FireClient(player, "Used", s.id, 0)
		return
	end
	-- heal over time; a hit breaks it
	local token = (healing[player] or 0) + 1
	healing[player] = token
	local over = CARDS.bandageTime(player, use.over) -- [ElysiumCards]
	invRemote:FireClient(player, "Used", s.id, over)
	task.spawn(function()
		local steps = math.max(1, math.floor(over / 0.25))
		local per = use.heal / steps
		local last = hum.Health
		for _ = 1, steps do
			task.wait(over / steps)
			if healing[player] ~= token or not hum.Parent or hum.Health <= 0 then return end
			if hum.Health < last - 0.01 and not CARDS.unshaken(char) then -- [ElysiumCards]
				notify(player, "The bandage slips.")
				invRemote:FireClient(player, "UseBroken", s.id)
				return
			end
			hum.Health = math.min(hum.MaxHealth, hum.Health + per)
			LIMBS.treat(char, per) -- [ElysiumFight]
			last = hum.Health
		end
	end)
end

---------------------------------------------------------------------------
-- Death: drop some of the pack in a pouch anyone can loot
---------------------------------------------------------------------------
-- [ElysiumLoot] the pouch is a loot bag (LootService): anyone near can open it and take what fits
local LOOT = require(game:GetService("ServerScriptService"):WaitForChild("LootService"))
LOOT.init({ current = current, inventory = inventory, sync = sync, notify = notify })
local function dropPouch(position, items, ownerName)
	if #items == 0 then return end
	LOOT.spawn(position, items, ownerName, "Death")
end

local function loseItems(player, position)
	local c = current(player)
	if not c then return end
	if CARDS.spared(player) then -- [ElysiumCards]
		notify(player, "Beneath You: your bag stayed shut.")
		return
	end
	local lost, names = {}, {}
	for i, s in ipairs(c.inv.bag) do
		if s and not s.dur and math.random() < ITEMS.DeathLoss.Chance then -- [ElysiumCraft] worn tools are not dropped
			table.insert(lost, { id = s.id, count = s.count })
			table.insert(names, ("%s%s"):format(DEF[s.id].name, s.count > 1 and (" x" .. s.count) or ""))
			c.inv.bag[i] = false
		end
	end
	if #lost > 0 then
		dropPouch(position, lost, c.name)
		invRemote:FireClient(player, "Lost", names)
	end
end

---------------------------------------------------------------------------
-- Inventory requests from the client
---------------------------------------------------------------------------
local function validIndex(list, i)
	return typeof(i) == "number" and i == math.floor(i) and i >= 1 and i <= #list
end

local function sortBag(inv)
	local merged, byId = {}, {}
	for _, s in ipairs(inv.bag) do
		if s then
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
	end
	table.sort(merged, function(a, b)
		local da, db = DEF[a.id], DEF[b.id]
		local ka, kb = ITEMS.KindOrder[da.kind] or 9, ITEMS.KindOrder[db.kind] or 9
		if ka ~= kb then return ka < kb end
		return da.name < db.name
	end)
	for i = 1, ITEMS.BagSize do inv.bag[i] = merged[i] or false end
end

local function holster(player, c)
	if not c.proficiencies.Fist then
		notify(player, "You have not learned to fight barehanded.")
		return
	end
	if player.Character and combatEquip(player.Character, "Fists") then
		c.inv.active = 0
		sync(player)
	end
end

invRemote.OnServerEvent:Connect(function(player, action, a, b, cc, d)
	local c = current(player)
	if not c then return end
	local inv = c.inv
	if action == "Move" then
		-- a, b = from container, index; cc, d = to container, index
		local from, to = container(inv, a), container(inv, cc)
		if not (from and to and validIndex(from, b) and validIndex(to, d)) then return end
		if from == to and b == d then return end
		local s, t = from[b], to[d]
		if not s then return end
		local def = DEF[s.id]
		local stacking = t and t.id == s.id and def and def.stack > 1
		-- does the held weapon leave the hotbar (packed away, or swapped out
		-- for something that is not a weapon)?
		local heldLeaves = not stacking and inv.active ~= 0 and (
			(from == inv.bar and b == inv.active and to ~= inv.bar)
			or (to == inv.bar and d == inv.active and from ~= inv.bar and not (def and def.kind == "weapon"))
		)
		if heldLeaves and not c.proficiencies.Fist then
			notify(player, "Hold another weapon first. You have not learned to fight barehanded.")
			sync(player)
			return
		end
		if stacking then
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
		if heldLeaves then inv.active = 0 end -- empty hands (fist style)
		sync(player)
		equipActive(player)
	elseif action == "Activate" then
		-- a = hotbar index (keys 1-9 or a click/tap on the hotbar)
		if not validIndex(inv.bar, a) then return end
		local s = inv.bar[a]
		local def = s and DEF[s.id]
		if not def then return end
		if def.kind == "weapon" then
			if a == inv.active then
				-- the held weapon's key again: holster (fist style only)
				holster(player, c)
			elseif player.Character and combatEquip(player.Character, def.weapon) then
				inv.active = a
				sync(player)
			end
		else
			useItem(player, inv.bar, a)
		end
	elseif action == "Holster" then
		if inv.active ~= 0 then
			holster(player, c)
		else
			equipActive(player)
		end
	elseif action == "Cycle" then
		-- gamepad: hold the next (a = 1) or previous (a = -1) weapon on the hotbar
		if a ~= 1 and a ~= -1 then return end
		local n = #inv.bar
		local i = inv.active
		for _ = 1, n do
			i = ((i - 1 + a) % n) + 1
			local s = inv.bar[i]
			local def = s and DEF[s.id]
			if def and def.kind == "weapon" then
				if i ~= inv.active and player.Character and combatEquip(player.Character, def.weapon) then
					inv.active = i
					sync(player)
				end
				return
			end
		end
	elseif action == "Use" then
		-- a, b = container, index (right-click, X on a gamepad, or the Use button)
		local list = container(inv, a)
		if not (list and validIndex(list, b)) then return end
		local s = list[b]
		local def = s and DEF[s.id]
		if not def then return end
		if def.kind == "weapon" then
			if list == inv.bag then
				-- move it to the first free hotbar slot (or swap into the held one), then hold it
				local target
				for i, slot in ipairs(inv.bar) do
					if not slot then target = i break end
				end
				target = target or (inv.active > 0 and inv.active or 1)
				list[b], inv.bar[target] = inv.bar[target], s
				inv.active = target
				sync(player)
				equipActive(player)
			elseif player.Character and combatEquip(player.Character, def.weapon) then
				inv.active = b
				sync(player)
			end
		else
			useItem(player, list, b)
		end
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
		sync(player)
	elseif action == "Request" then
		sync(player)
	end
end)

---------------------------------------------------------------------------
-- Characters (slots) from the title menu
---------------------------------------------------------------------------
local function summary(c)
	if not c then return false end
	return { name = c.name, race = c.race, cracks = c.cracks, shattered = c.shattered, created = c.created, deaths = c.deaths }
end

local function slotsPayload(player)
	local entry = profiles[player]
	local list = {}
	for i = 1, MAX_SLOTS do list[i] = summary(entry.data.slots[i]) end
	return { saving = entry.saving, slots = list, max = MAX_SLOTS, playing = entry.slot }
end

local function cleanName(player, name)
	if typeof(name) ~= "string" then return nil, "Give your Ringbearer a name." end
	name = name:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
	if #name < 3 or #name > 20 then return nil, "Names are 3 to 20 letters long." end
	if not name:match("^[%a][%a '%-]*$") then return nil, "Use letters, spaces, hyphens and apostrophes only." end
	local ok, filtered = pcall(function()
		return TextService:FilterStringAsync(name, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if not ok then return nil, "Could not check that name. Try again." end
	if filtered ~= name then return nil, "That name is not allowed." end
	return name
end

local function spawnCharacter(player)
	if player.Parent and current(player) then EQUIP.spawn(player) end -- [ElysiumEquip] race body
end

local function play(player, slot)
	local entry = profiles[player]
	local c = entry.data.slots[slot]
	if not c then return false, "That slot is empty." end
	if c.shattered then return false, "This ring has shattered." end
	entry.slot = slot
	SKILLS.onPlay(player, c) -- [ElysiumSkills] skill levels and bonuses
	CRAFT.onPlay(player, c) -- [ElysiumCraft] gold, skills, unfinished market steps
	player:SetAttribute("CharacterName", c.name)
	player:SetAttribute("Race", c.race)
	player:SetAttribute("RingCracks", c.cracks)
	player:SetAttribute("Proficiencies", (c.proficiencies.Fist and "Fist") or "")
	pcall(function() player.ReplicationFocus = nil end)
	sync(player) -- the hotbar fills right away, before the weapon swap below finishes
	spawnCharacter(player)
	return true
end

local function toMenu(player)
	local entry = profiles[player]
	if not entry then return end
	saveProfile(player)
	entry.slot = nil
	player:SetAttribute("CharacterName", nil)
	if player.Character then player.Character:Destroy() end
	player.Character = nil
	if focusPart then pcall(function() player.ReplicationFocus = focusPart end) end
	gameRemote:FireClient(player, "ToMenu")
end

profileRemote.OnServerInvoke = function(player, action, a, b, cc, dd)
	local entry = profiles[player]
	if not entry then return false, "Still loading. Try again in a moment." end
	if action == "Slots" then
		return slotsPayload(player)
	elseif action == "Create" then
		local slot, name, race = a, b, cc
		if typeof(slot) ~= "number" or slot < 1 or slot > MAX_SLOTS or slot ~= math.floor(slot) then return false, "No such slot." end
		if entry.data.slots[slot] then return false, "That slot is taken." end
		if not isRace(race) then return false, "Choose a people." end
		local clean, err = cleanName(player, name)
		if not clean then return false, err end
		local profs = {}
		for k, v in pairs(DEV_PROFICIENCIES) do profs[k] = v end
		entry.data.slots[slot] = {
			name = clean, race = race, created = os.time(), cracks = 0, shattered = false, deaths = 0,
			proficiencies = profs, attributes = { Strength = 0, Vigor = 0 }, inv = newInventory(),
		}
		EQUIP.newCharacter(entry.data.slots[slot], dd, player) -- [ElysiumEquip] skin, starter clothes; [ElysiumRaces] face roll
		saveProfile(player)
		return true, slotsPayload(player)
	elseif action == "Delete" then
		local slot = a
		if typeof(slot) ~= "number" or not entry.data.slots[slot] then return false, "No such character." end
		if entry.slot == slot then return false, "You are playing that character." end
		entry.data.slots[slot] = false
		saveProfile(player)
		return true, slotsPayload(player)
	elseif action == "Play" then
		if entry.slot and player.Character then return false, "Already playing." end
		if typeof(a) ~= "number" then return false, "No such slot." end
		return play(player, a)
	elseif action == "ToMenu" then
		local char = player.Character
		local state = char and char:GetAttribute("CombatState")
		if state and state ~= "idle" then return false, "Not while fighting." end
		toMenu(player)
		return true, slotsPayload(player)
	end
	return false, "Unknown request."
end

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------
local function onCharacter(player, char)
	local hum = char:WaitForChild("Humanoid")
	local c = current(player)
	if c then
		hum.DisplayName = c.name
		char:SetAttribute("Race", c.race)
		sync(player)
		task.spawn(EQUIP.onCharacter, player, char) -- [ElysiumEquip]
	end
	hum.Died:Connect(function()
		healing[player] = nil
		local root = char:FindFirstChild("HumanoidRootPart")
		local cur = current(player)
		if cur and root then
			cur.deaths += 1
			loseItems(player, root.Position)
			sync(player)
		end
		task.wait(Players.RespawnTime)
		local now = current(player)
		if player.Parent and player.Character == char and now and not now.shattered then
			spawnCharacter(player)
		end
	end)
	-- the combat server gives every new character its default weapon;
	-- once it has, swap to the weapon held in the hotbar
	task.spawn(function()
		local t0 = os.clock()
		while char.Parent and char:GetAttribute("Weapon") == nil and os.clock() - t0 < 10 do
			task.wait(0.1)
		end
		local cur = current(player)
		if not cur then return end
		local want = wantedWeapon(cur)
		if not want then
			-- no weapon in the held slot: point it at the weapon the character has
			for i, slot in ipairs(cur.inv.bar) do
				local sd = slot and DEF[slot.id]
				if sd and sd.weapon == char:GetAttribute("Weapon") then
					cur.inv.active = i
					break
				end
			end
			sync(player)
			return
		end
		for _ = 1, 20 do
			if not char.Parent then return end
			if combatEquip(char, want) then break end
			task.wait(0.25)
		end
		sync(player)
	end)
end

local function onPlayer(player)
	player:SetAttribute("UsesInventory", true)
	profiles[player] = loadProfile(player)
	if profiles[player].blocked then player:Kick(profiles[player].blocked) return end -- [ElysiumCraft]
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if focusPart then pcall(function() player.ReplicationFocus = focusPart end) end

	-- the combat server keeps the ring on the player: mirror it into the save
	player:GetAttributeChangedSignal("RingCracks"):Connect(function()
		local c = current(player)
		if c then c.cracks = player:GetAttribute("RingCracks") or 0 end
	end)
	player:GetAttributeChangedSignal("RingShattered"):Connect(function()
		local c = current(player)
		if not c then return end
		c.shattered = true
		c.cracks = 5
		PROG.onLost(player, c) -- [ElysiumProgression]
		saveProfile(player)
		gameRemote:FireClient(player, "Shattered", c.name)
		task.delay(Players.RespawnTime + 1, function()
			if player.Parent and current(player) == c then toMenu(player) end
		end)
	end)
	gameRemote:FireClient(player, "Ready")
end

-- kept for older clients: "Play" with no slot plays the first living character
gameRemote.OnServerEvent:Connect(function(player, action)
	if action == "Play" and profiles[player] and not profiles[player].slot then
		for i = 1, MAX_SLOTS do
			local c = profiles[player].data.slots[i]
			if c and not c.shattered then play(player, i) return end
		end
	end
end)

Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayer, p) end
Players.PlayerRemoving:Connect(function(player)
	saveProfile(player, true) -- [ElysiumCraft] and release the lock
	profiles[player] = nil
	cooldowns[player] = nil
	healing[player] = nil
end)

task.spawn(function()
	while true do
		task.wait(AUTOSAVE)
		for _, p in ipairs(Players:GetPlayers()) do task.spawn(saveProfile, p) end
	end
end)
game:BindToClose(function()
	-- [ElysiumCraft] everyone at once, releasing the locks, within the shutdown window
	local left = 0
	for _, p in ipairs(Players:GetPlayers()) do
		left += 1
		task.spawn(function()
			pcall(saveProfile, p, true)
			left -= 1
		end)
	end
	local t0 = os.clock()
	while left > 0 and os.clock() - t0 < 25 do task.wait(0.1) end
end)

-- For other server scripts (loot, shops, quests, trainers):
--   ServerStorage.GiveItem:Invoke(player, id, count) -> how many did not fit
--   ServerStorage.SetProficiency:Invoke(player, "Fist", true)
--   ServerStorage.SetAttributePoints:Invoke(player, "Strength", value)
local function bindable(name, fn)
	local b = ServerStorage:FindFirstChild(name) or Instance.new("BindableFunction")
	b.Name = name
	b.OnInvoke = fn
	b.Parent = ServerStorage
end
bindable("GiveItem", function(player, id, count) return addItem(player, id, count or 1) end)
-- [ElysiumLore] quests, dialogue, standing and NPCs (roblox/lore). TakeItem removes up to count of an item
-- (a coin pressed into the road) and returns how many it took.
local function takeItem(player, id, count)
	local inv = inventory(player)
	if not (inv and type(count) == "number" and count > 0) then return 0 end
	local left = count
	for _, list in ipairs({ inv.bag, inv.bar }) do
		for i, s in ipairs(list) do
			if left > 0 and s and s.id == id then
				local n = math.min(left, s.count)
				s.count -= n
				left -= n
				if s.count <= 0 then list[i] = false end
			end
		end
	end
	sync(player)
	return count - left
end
bindable("TakeItem", takeItem)
require(game:GetService("ServerScriptService"):WaitForChild("LoreServer")).start({ current = current, notify = notify, give = addItem, take = takeItem })
-- [ElysiumLore] end
-- [ElysiumTraverse] how many of an item the player carries (pack and hotbar)
bindable("CountItem", function(player, id)
	local inv = inventory(player)
	local total = 0
	if not inv then return total end
	for _, list in ipairs({ inv.bar, inv.bag }) do
		for _, s in ipairs(list) do
			if s and s.id == id then total += s.count end
		end
	end
	return total
end)
bindable("SetProficiency", function(player, name, on)
	local c = current(player)
	if not c then return false end
	c.proficiencies[name] = on and true or nil
	player:SetAttribute("Proficiencies", c.proficiencies.Fist and "Fist" or "")
	sync(player)
	return true
end)
bindable("SetAttributePoints", function(player, name, value)
	local c = current(player)
	if not c then return false end
	c.attributes[name] = value
	sync(player)
	return true
end)

-- [ElysiumCraft] hand the crafting core the profile functions
CRAFT.init({ current = current, sync = sync, notify = notify, addItem = addItem, save = saveProfile })

-- [ElysiumSkills] hand the skills service the profile functions
SKILLS.init({ current = current, sync = sync, notify = notify,
	account = function(player) local e = profiles[player] return e and e.data.account end }) -- [ElysiumProgression]

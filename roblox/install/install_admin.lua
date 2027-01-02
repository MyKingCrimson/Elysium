-- Elysium admin menu installer. Run in Studio (Edit mode) via the command bar or MCP.
-- Installs ServerScriptService.AdminServer, StarterPlayerScripts.AdminClient and
-- patches CombatServer with a ServerStorage.SpawnDummy hook (idempotent).
-- Rerun after anything reinstalls CombatServer.

local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local report = {}

local function put(parent, class, name, source)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= class then s:Destroy() s = nil end
	if not s then
		s = Instance.new(class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = source
	table.insert(report, "wrote " .. s:GetFullName() .. " (" .. #source .. ")")
end

put(SSS, "Script", "AdminServer", [==========[-- Elysium: Ringbearers — admin tools (server)
-- Put this Script in ServerScriptService, named "AdminServer".
--
-- Lets the owner and admins spawn items, horses and NPCs from the admin
-- menu (F2, AdminClient). Every request is checked here: a player who is not
-- an admin gets nothing, whatever their client sends.
--
-- Admins: anyone in Studio, the place's owner (or rank 254+ in the owning
-- group), and the user ids in ADMINS below.
--
-- Hooks it uses (each is optional; the menu says so if one is missing):
--   ServerStorage.GiveItem    (GameServer)    give an ItemData item
--   ServerStorage.SpawnDummy  (CombatServer)  spawn a fighter NPC
--   ServerStorage.StableAdmin (MountServer)   add a horse to a stable

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(game:GetService("ReplicatedStorage"):WaitForChild("ElysiumTheme"))
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local ADMINS = {
	-- [userId] = true,
}

local ItemData = require(ReplicatedStorage:WaitForChild("ItemData"))
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local H = require(ReplicatedStorage:WaitForChild("HorseData"))
local Look = require(ReplicatedStorage:WaitForChild("HorseLook"))
local template = ReplicatedStorage:WaitForChild("HorseModel")

local remote = ReplicatedStorage:FindFirstChild("AdminRemote") or Instance.new("RemoteFunction")
remote.Name = "AdminRemote"
remote.Parent = ReplicatedStorage

local rng = Random.new()
local TAG = "AdminSpawned"
local MAX_COUNT = 10
local SPOT_CLEAR = 7 -- studs kept free round each spawn, so spawns never land inside each other
local SPOT_TURNS = { 0, 25, -25, 50, -50 } -- degrees tried either side of the first spot

---------------------------------------------------------------------------
-- Who is an admin
---------------------------------------------------------------------------
local adminCache = {}
local function isAdmin(player)
	if adminCache[player] ~= nil then return adminCache[player] end
	local yes = RunService:IsStudio() or ADMINS[player.UserId] == true
	if not yes then
		if game.CreatorType == Enum.CreatorType.User then
			yes = player.UserId == game.CreatorId
		elseif game.CreatorType == Enum.CreatorType.Group then
			local ok, rank = pcall(function() return player:GetRankInGroup(game.CreatorId) end)
			yes = ok and rank >= 254
		end
	end
	adminCache[player] = yes
	player:SetAttribute("IsAdmin", yes)
	return yes
end
Players.PlayerAdded:Connect(isAdmin)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(isAdmin, p) end
Players.PlayerRemoving:Connect(function(p) adminCache[p] = nil end)

---------------------------------------------------------------------------
-- What can be spawned
---------------------------------------------------------------------------
local ENTITIES = {
	{ id = "training", name = "Training Dummy", desc = "Stands at its post and fights back once struck." },
	{ id = "passive", name = "Punching Bag", desc = "Never moves or attacks. For testing damage and combos." },
	{ id = "wanderer", name = "Wanderer", desc = "Walks about the area and fights back once struck." },
	{ id = "bandit", name = "Bandit", desc = "Hostile. Attacks any player who comes near." },
	{ id = "horse", name = "Loose Horse", desc = "A random rideable horse with no owner." },
}

---------------------------------------------------------------------------
-- Optional systems: crafting (gold, forged items) and pets
---------------------------------------------------------------------------
local function craftService()
	local m = game:GetService("ServerScriptService"):FindFirstChild("CraftService")
	if not m then return nil end
	local ok, S = pcall(require, m)
	return ok and S or nil
end

local function craftConfig()
	local f = ReplicatedStorage:FindFirstChild("Craft")
	local m = f and f:FindFirstChild("CraftConfig")
	if not m then return nil end
	local ok, C = pcall(require, m)
	return ok and C or nil
end

-- Pets are not in the game yet. When they are, a ReplicatedStorage.PetData
-- module ({ Pets = { [id] = { name, rarity, source, desc } } }) lists them and
-- ServerStorage.GrantPet:Invoke(player, id) gives one; the menu picks both up.
local function petData()
	local m = ReplicatedStorage:FindFirstChild("PetData")
	if not m then return nil end
	local ok, P = pcall(require, m)
	return ok and type(P) == "table" and P or nil
end

-- Forged items are never listed in ItemData (the combinations resolve on
-- demand), so the menu builds their ids from the smithing tables.
local function metalsOf(typeId, T) -- also the metals a type has no recipe for
	local ok, metals = pcall(function() return require(ReplicatedStorage.Craft.CraftData).metalsOf(typeId) end)
	return ok and metals or T.metals
end

local function forgeCatalog()
	local C = craftConfig()
	if not (C and C.Smithing and C.Smithing.Types and C.Materials) then return nil end
	local types, metals, gems = {}, {}, {}
	local seen = {}
	for id, T in pairs(C.Smithing.Types) do
		if not T.cut and T.metals then
			table.insert(types, { id = id, name = T.name or id })
			for _, m in ipairs(metalsOf(id, T)) do
				if not seen[m] and C.Materials[m] then
					seen[m] = true
					table.insert(metals, { id = m, name = C.Materials[m].name or m, lvl = C.Materials[m].smith or 0 })
				end
			end
		end
	end
	for id, M in pairs(C.Materials) do
		if M.gem then table.insert(gems, { id = id, name = M.name or id, lvl = M.smith or 0 }) end
	end
	table.sort(types, function(a, b) return a.name < b.name end)
	table.sort(metals, function(a, b) return a.lvl < b.lvl end)
	table.sort(gems, function(a, b) return a.lvl < b.lvl end)
	return { types = types, metals = metals, gems = gems, grades = C.Smithing.Grades and C.Smithing.Grades.Order or { "Common" } }
end

-- Everything craftable, read from the game data every time the menu opens, so
-- new forge types, metals and craft items show up without touching this file:
--   forged: one row per smithing type and metal (grade and gem picked in the menu)
--   items:  every ItemData entry with a craft table (ores, bars, gems, components...)
local KIND_ORDER = { tool = 1, weapon = 2, armor = 3, ring = 4, accessory = 5, material = 6, crafted = 7 }
local function craftCatalog()
	local C = craftConfig()
	local forged = {}
	if C and C.Smithing and C.Smithing.Types then
		for typeId, T in pairs(C.Smithing.Types) do
			if not T.cut and T.metals then
				local group = { id = typeId, name = T.name or typeId, kind = T.kind or "material", gems = T.gems and true or false, rows = {} }
				for _, m in ipairs(metalsOf(typeId, T)) do
					local base = typeId .. "_" .. m
					local def = ItemData.Items[base .. "@Common"]
					if def then
						table.insert(group.rows, { base = base, name = def.name or base, rarity = def.rarity or "common",
							lvl = def.craft and def.craft.lvl or 0, stack = def.stack or 1 })
					end
				end
				table.sort(group.rows, function(a, b) return a.lvl < b.lvl end)
				if #group.rows > 0 then table.insert(forged, group) end
			end
		end
	end
	-- crafting framework: graded workbench items (<ItemId>@<Grade>), one group per recipe category
	local okR, Recipes = pcall(function() return require(ReplicatedStorage.Craft.Recipes) end)
	if okR and Recipes and Recipes.forSkill then
		local groups = {}
		for _, rec in ipairs(Recipes.forSkill("Crafting")) do
			local g = groups[rec.category]
			if not g then
				g = { id = "Crafted_" .. rec.category, name = rec.category, kind = "crafted", skill = "Crafting", gems = false, rows = {} }
				groups[rec.category] = g
				table.insert(forged, g)
			end
			local d = ItemData.Items[rec.outputItem]
			table.insert(g.rows, { base = rec.outputItem, name = d and d.name or rec.outputItem, rarity = d and d.rarity or "common", lvl = rec.levelReq, stack = d and d.stack or 1 })
		end
	end
	table.sort(forged, function(a, b)
		local ka, kb = KIND_ORDER[a.kind] or 9, KIND_ORDER[b.kind] or 9
		if ka ~= kb then return ka < kb end
		-- pickaxes first: the tool every new player looks for
		if (a.id == "Pickaxe") ~= (b.id == "Pickaxe") then return a.id == "Pickaxe" end
		return a.name < b.name
	end)
	local cats, catList = {}, {}
	for id, def in pairs(ItemData.Items) do
		if type(def) == "table" and def.craft then
			local cat = def.craft.cat or "other"
			if not cats[cat] then
				cats[cat] = { id = cat, rows = {} }
				table.insert(catList, cats[cat])
			end
			table.insert(cats[cat].rows, { id = id, name = def.name or id, rarity = def.rarity or "common", stack = def.stack or 1,
				lvl = def.craft.lvl or (def.craft.level) or 0 })
		end
	end
	local CAT_ORDER = { gear = 1, ore = 2, bar = 3, gem = 4, component = 5, scroll = 6 }
	table.sort(catList, function(a, b)
		local oa, ob = CAT_ORDER[a.id] or 9, CAT_ORDER[b.id] or 9
		if oa ~= ob then return oa < ob end
		return a.id < b.id
	end)
	for _, c in ipairs(catList) do
		table.sort(c.rows, function(a, b) if a.lvl ~= b.lvl then return a.lvl < b.lvl end return a.name < b.name end)
	end
	local forge = forgeCatalog()
	return { forged = forged, items = catList, grades = forge and forge.grades or { "Common" }, gems = forge and forge.gems or {},
		recipes = ServerStorage:FindFirstChild("CraftDebug") ~= nil and game:GetService("ServerScriptService"):FindFirstChild("RecipeService") ~= nil }
end

-- [ElysiumLore] lore NPCs, quest objects and townsfolk join the NPC list; the Lore tab reads loreCatalog
local function loreCatalog()
	local hook = ServerStorage:FindFirstChild("LoreAdmin")
	if not hook then return nil end
	local ok, res = pcall(function() return hook:Invoke("catalog") end)
	return ok and res or nil
end
local function loreEntities()
	local list = table.clone(ENTITIES)
	local lore = loreCatalog()
	for _, n in ipairs(lore and lore.npcs or {}) do
		table.insert(list, { id = "lore:" .. n.id, name = n.name, desc = n.desc })
	end
	return list
end
-- [ElysiumLore] end

-- [ElysiumCreatures] every creature body filed in ReplicatedStorage.Creatures is listed here by itself
local CREATURE_STATES = { "still", "speaking", "fighting", "letting_go" }
local CREATURE_LEAVES = 10 -- seconds it takes to let its host go

local function creatureList()
	local list = {}
	local folder = ReplicatedStorage:FindFirstChild("Creatures")
	for _, body in ipairs(folder and folder:GetChildren() or {}) do
		table.insert(list, { id = body.Name, name = body:GetAttribute("DisplayName") or body.Name })
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end
-- [ElysiumCreatures] end

local function currencyList()
	local list = {}
	if craftService() then table.insert(list, { id = "Gold", name = "Gold", attr = "Gold", desc = "Market and smithing money." }) end
	if ServerStorage:FindFirstChild("StableAdmin") then table.insert(list, { id = "Marks", name = "Silver Marks", attr = "Marks", desc = "Spent at the Stablemaster." }) end
	if ItemData.Items.PathCoin then table.insert(list, { id = "PathCoin", name = "Path Coins", item = true, desc = "Shrine coins, carried in the pack." }) end
	return list
end

local function catalog()
	local items = {}
	for id, def in pairs(ItemData.Items) do
		table.insert(items, { id = id, name = def.name or id, kind = def.kind or "material", rarity = def.rarity or "common", stack = def.stack or 1, caption = def.caption,
			hidden = (def.hidden or def.secret or def.dev or def.boss) and true or nil })
	end
	local order = ItemData.KindOrder or {}
	table.sort(items, function(a, b)
		local ka, kb = order[a.kind] or 99, order[b.kind] or 99
		if ka ~= kb then return ka < kb end
		return a.name < b.name
	end)
	local breeds = {}
	for id, b in pairs(H.Breeds) do table.insert(breeds, { id = id, name = b.name or id }) end
	table.sort(breeds, function(a, b) return a.name < b.name end)
	-- iconics the stable can roll, then the ones it never rolls (boss rewards
	-- such as the Primordial Steed: noRoll, boss, or simply left out of IconicOrder)
	local iconics, bossMounts, listed = {}, {}, {}
	for _, id in ipairs(H.IconicOrder) do
		local I = H.Iconic[id]
		if I and not I.noRoll and not I.boss then
			listed[id] = true
			table.insert(iconics, { id = id, name = I.name, breed = I.breed, desc = I.desc })
		end
	end
	for id, I in pairs(H.Iconic) do
		if not listed[id] then
			table.insert(bossMounts, { id = id, name = I.name, breed = I.breed, desc = I.desc, source = I.source or I.bossName })
		end
	end
	table.sort(bossMounts, function(a, b) return a.name < b.name end)
	local weapons = {}
	for _, w in ipairs(WEAPONS.Order or {}) do table.insert(weapons, w) end
	local P = petData()
	local pets = {}
	if P then
		for id, def in pairs(P.Pets or P) do
			if type(def) == "table" then
				table.insert(pets, { id = id, name = def.name or id, rarity = def.rarity or "common", source = def.source or def.boss, desc = def.desc })
			end
		end
		table.sort(pets, function(a, b) return a.name < b.name end)
	end
	return {
		items = items,
		forge = forgeCatalog(),
		crafting = craftCatalog(),
		currencies = currencyList(),
		pets = pets,
		petHook = ServerStorage:FindFirstChild("GrantPet") ~= nil,
		bossMounts = bossMounts,
		breeds = breeds,
		iconics = iconics,
		rarities = { "common", "uncommon", "rare", "legendary" },
		entities = loreEntities(), -- [ElysiumLore]
		creatures = creatureList(), -- [ElysiumCreatures]
		lore = loreCatalog(),
		weapons = weapons,
		hooks = {
			give = ServerStorage:FindFirstChild("GiveItem") ~= nil,
			dummy = ServerStorage:FindFirstChild("SpawnDummy") ~= nil,
			stable = ServerStorage:FindFirstChild("StableAdmin") ~= nil,
		},
	}
end

---------------------------------------------------------------------------
-- Placement: in front of the admin, on the ground
---------------------------------------------------------------------------
local function groundAt(pos, ignore)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 12, 0), Vector3.new(0, -80, 0), params)
	return hit and hit.Position or pos
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include

-- the i-th of n spots in an arc in front of the player, clear of earlier spawns
local function spotFor(player, i, n, dist)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
	look = look.Unit
	local spread = n > 1 and math.rad(70) or 0
	local a = n > 1 and (-spread / 2 + spread * (i - 1) / (n - 1)) or 0
	local dir = CFrame.Angles(0, a, 0):VectorToWorldSpace(look)
	-- step outwards until the spot is clear of anything the menu spawned before
	overlap.FilterDescendantsInstances = CollectionService:GetTagged(TAG)
	for ring = 0, 3 do
		for _, turn in ipairs(SPOT_TURNS) do
			local d = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(dir)
			local pos = groundAt(root.Position + d * ((dist or 9) + ring * SPOT_CLEAR), { player.Character })
			if pos and #workspace:GetPartBoundsInRadius(pos, SPOT_CLEAR / 2, overlap) == 0 then return pos, look end
		end
	end
	return groundAt(root.Position + dir * (dist or 9), { player.Character }), look
end

local function mark(model, player)
	model:SetAttribute("SpawnedBy", player.UserId)
	CollectionService:AddTag(model, TAG)
end

---------------------------------------------------------------------------
-- Horses: a spawned horse works like a summoned one (E to ride, Space off)
-- but is not tied to anyone's stable. Anyone can ride it.
---------------------------------------------------------------------------
local function nameTag(horse, h)
	local head = horse:FindFirstChild("Head")
	if not head then return end
	local gui = Instance.new("BillboardGui")
	gui.Name = "HorseTag"
	gui.Size = UDim2.fromOffset(200, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	gui.Parent = head
	-- text on the world: ink with the world halo. Rarity is not shown by colour alone.
	local n = Instance.new("TextLabel")
	n.BackgroundTransparency = 1
	n.Size = UDim2.new(1, 0, 0, 22)
	Theme.worldLabel(n, "CardTitle")
	n.Text = h.name
	n.Parent = gui
	local b = Instance.new("TextLabel")
	b.BackgroundTransparency = 1
	b.Position = UDim2.fromOffset(0, 21)
	b.Size = UDim2.new(1, 0, 0, 16)
	Theme.worldLabel(b, "HudLabel")
	local breed = H.Breeds[h.breed] and H.Breeds[h.breed].name or h.breed or "Horse"
	b.Text = string.upper((h.iconic and "Iconic · " or "") .. breed .. " · spawned")
	b.Parent = gui
end

local function spawnHorse(player, h, pos, look)
	local stats = H.derive(h)
	local horse = template:Clone()
	Look.apply(horse, h.look, h.breed)
	local scale = horse:GetAttribute("Scale") or 1
	horse.Name = h.name .. " (spawned)"
	horse:SetAttribute("HorseId", h.id)
	horse:SetAttribute("HorseName", h.name)
	horse:SetAttribute("Rarity", h.rarity)
	horse:SetAttribute("CanterSpeed", stats.canter)
	horse:SetAttribute("GallopSpeed", stats.gallop)
	horse:SetAttribute("StaminaSecs", stats.staminaSecs)
	horse:SetAttribute("RegenSecs", stats.regenSecs)
	horse:SetAttribute("AccelTime", stats.accelTime)
	horse:SetAttribute("TurnRate", stats.turnRate)
	horse:SetAttribute("Swimmer", stats.swimmer)
	horse:SetAttribute("Embers", h.look.embers or false)
	horse:SetAttribute("TurnFalloff", stats.turnFalloff)
	horse:SetAttribute("BrakeDecel", stats.brake)
	horse:SetAttribute("DashCooldown", stats.dashCooldown)
	horse:SetAttribute("Hush", stats.hush)
	horse:PivotTo(CFrame.lookAt(pos, pos - look) * CFrame.new(0, 3.8 * scale, 0))
	nameTag(horse, h)
	mark(horse, player)
	horse.Parent = workspace
	CollectionService:AddTag(horse, "ElysiumHorse")

	local hh = horse:FindFirstChildOfClass("Humanoid")
	if hh then
		hh.MaxHealth = stats.vitality
		hh.Health = stats.vitality
		hh.MaxSlopeAngle = stats.slope
		hh.WalkSpeed = stats.canter
		for _, s in ipairs({ Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Climbing, Enum.HumanoidStateType.Seated }) do
			hh:SetStateEnabled(s, false)
		end
		hh.Died:Connect(function()
			task.wait(2)
			horse:Destroy()
		end)
	end
	local root = horse:FindFirstChild("HumanoidRootPart")
	local seat = horse:FindFirstChild("Saddle Seat")
	local prompt = horse:FindFirstChild("RidePrompt", true)
	if prompt then
		prompt.ObjectText = h.name
		prompt.Triggered:Connect(function(who)
			local c = who.Character
			local ch = c and c:FindFirstChildOfClass("Humanoid")
			if ch and ch.Health > 0 and seat and not seat.Occupant then seat:Sit(ch) end
		end)
	end
	if seat then
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			if prompt then prompt.Enabled = seat.Occupant == nil end
			local rider = seat.Occupant and Players:GetPlayerFromCharacter(seat.Occupant.Parent)
			-- whoever rides it drives it
			pcall(function() root:SetNetworkOwner(rider) end)
			if not seat.Occupant and hh then hh:Move(Vector3.zero) end
		end)
	end
	pcall(function() root:SetNetworkOwner(nil) end)
	return horse
end

local function rollHorse(opts)
	opts = type(opts) == "table" and opts or {}
	local o = {}
	if type(opts.iconic) == "string" and H.Iconic[opts.iconic] then
		o.rarity = "unique"
		o.iconic = opts.iconic
	else
		if type(opts.rarity) == "string" and H.Rarity[opts.rarity] and opts.rarity ~= "unique" then o.rarity = opts.rarity end
		if type(opts.breed) == "string" and H.Breeds[opts.breed] then o.breed = opts.breed end
	end
	return H.roll(rng, o)
end

---------------------------------------------------------------------------
-- Requests
---------------------------------------------------------------------------
local function count(n)
	n = tonumber(n) or 1
	return math.clamp(math.floor(n), 1, MAX_COUNT)
end

local handlers = {}

handlers.Catalog = function()
	return { ok = true, catalog = catalog() }
end

handlers.GiveItem = function(player, id, n)
	local def = type(id) == "string" and ItemData.Items[id]
	if not def then return { ok = false, msg = "No such item." } end
	local give = ServerStorage:FindFirstChild("GiveItem")
	if not give then return { ok = false, msg = "The inventory (GameServer) is not running." } end
	n = math.clamp(math.floor(tonumber(n) or 1), 1, 999)
	local left = give:Invoke(player, id, n) or 0
	local got = n - left
	if got <= 0 then return { ok = false, msg = "Nothing given: your pack is full, or no character is loaded." } end
	return { ok = true, msg = ("Gave %d × %s%s."):format(got, def.name or id, left > 0 and (" (%d did not fit)"):format(left) or "") }
end

handlers.SpawnHorse = function(player, opts)
	opts = type(opts) == "table" and opts or {}
	local n = count(opts.count)
	local names = {}
	for i = 1, n do
		local pos, look = spotFor(player, i, n, 10)
		if not pos then return { ok = false, msg = "You have no character." } end
		local h = rollHorse(opts)
		spawnHorse(player, h, pos, look)
		table.insert(names, h.name)
	end
	return { ok = true, msg = "Spawned " .. table.concat(names, ", ") .. "." }
end

handlers.GiveHorse = function(player, opts)
	local hook = ServerStorage:FindFirstChild("StableAdmin")
	if not hook then return { ok = false, msg = "The stable has no admin hook yet. Spawned horses still work." } end
	local h = rollHorse(opts)
	h.price = 0
	local ok, res = pcall(function() return hook:Invoke("give", player, h) end)
	if not ok then return { ok = false, msg = "Stable error: " .. tostring(res) } end
	if res == false or type(res) == "string" then return { ok = false, msg = type(res) == "string" and res or "The stable refused." } end
	return { ok = true, msg = ("%s is in your stable."):format(h.name) }
end

handlers.SpawnEntity = function(player, opts)
	opts = type(opts) == "table" and opts or {}
	if type(opts.kind) == "string" and string.sub(opts.kind, 1, 5) == "lore:" then -- [ElysiumLore]
		local hook = ServerStorage:FindFirstChild("LoreAdmin")
		if not hook then return { ok = false, msg = "The lore system is not installed." } end
		local ok, res = pcall(function() return hook:Invoke("spawn", player, { id = string.sub(opts.kind, 6) }) end)
		return ok and res or { ok = false, msg = "Lore error: " .. tostring(res) }
	end
	local kind = opts.kind
	local n = count(opts.count)
	if kind == "horse" then
		return handlers.SpawnHorse(player, { count = n })
	end
	local valid = false
	for _, e in ipairs(ENTITIES) do if e.id == kind then valid = true end end
	if not valid then return { ok = false, msg = "Unknown entity." } end
	local hook = ServerStorage:FindFirstChild("SpawnDummy")
	if not hook then return { ok = false, msg = "Combat (CombatServer) has no SpawnDummy hook." } end
	local weapon = type(opts.weapon) == "string" and WEAPONS[opts.weapon] and opts.weapon or nil
	local made = 0
	for i = 1, n do
		local pos = spotFor(player, i, n, 12)
		if not pos then return { ok = false, msg = "You have no character." } end
		local ok, model = pcall(function()
			return hook:Invoke(pos + Vector3.new(0, 3, 0), { mode = kind, weapon = weapon, respawn = false })
		end)
		if ok and model then
			mark(model, player)
			made += 1
		elseif not ok then
			warn("Admin spawn:", model)
		end
	end
	if made == 0 then return { ok = false, msg = "Nothing spawned (see the output)." } end
	return { ok = true, msg = ("Spawned %d %s."):format(made, made == 1 and "NPC" or "NPCs") }
end

-- [ElysiumCreatures] a creature on a sleeping host (passive) or a fighting one; and the mood of those you spawned
handlers.SpawnCreature = function(player, id, fights)
	local listed = nil
	for _, c in ipairs(creatureList()) do if c.id == id then listed = c end end
	local module = ReplicatedStorage:FindFirstChild("CreatureVisuals")
	local hook = ServerStorage:FindFirstChild("SpawnDummy")
	if not (listed and module) then return { ok = false, msg = "This creature is not installed." } end
	if not hook then return { ok = false, msg = "Combat (CombatServer) has no SpawnDummy hook." } end
	local body = ReplicatedStorage.Creatures[id]
	local pos, look = spotFor(player, 1, 1, 12)
	if not pos then return { ok = false, msg = "You have no character." } end
	local weapon = body:GetAttribute("Weapon")
	local armed = weapon ~= nil and WEAPONS[weapon] ~= nil
	local ok, model = pcall(function()
		return hook:Invoke(pos + Vector3.new(0, 3, 0), { mode = fights and "bandit" or "passive", weapon = armed and weapon or nil, respawn = false,
			knockdown = false, yields = true, hit = body:GetAttribute("HitRadius") and { radius = body:GetAttribute("HitRadius"), below = body:GetAttribute("HitBelow"),
				above = body:GetAttribute("HitAbove"), back = body:GetAttribute("HitBack") } or nil })
	end)
	if not (ok and model) then return { ok = false, msg = "Nothing spawned: " .. tostring(model) } end
	mark(model, player)
	model:PivotTo(CFrame.lookAt(model:GetPivot().Position, model:GetPivot().Position - look)) -- it faces you
	model:SetAttribute("KeeperState", fights and "fighting" or "still")
	local worn, err = pcall(function() require(module).attach(model, id) end)
	if not worn then
		model:Destroy()
		return { ok = false, msg = "It could not be put together: " .. tostring(err) }
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then hum.DisplayName = listed.name end -- SpawnDummy names it after its weapon
	if not armed then -- SpawnDummy hands out a random weapon; a host's hands are empty
		for _, n in ipairs({ "EquippedWeapon", "OffHandWeapon" }) do
			local held = model:FindFirstChild(n)
			if held then held:Destroy() end
		end
	end
	model:GetAttributeChangedSignal("KeeperState"):Connect(function()
		if model:GetAttribute("KeeperState") ~= "letting_go" then return end
		task.wait(CREATURE_LEAVES)
		if model:GetAttribute("KeeperState") == "letting_go" then model:Destroy() end
	end)
	model:GetAttributeChangedSignal("Yielded"):Connect(function() -- beaten: CombatServer leaves it at 1 health
		if model:GetAttribute("Yielded") then model:SetAttribute("KeeperState", "letting_go") end
	end)
	return { ok = true, msg = listed.name .. (fights and " spawned: it will attack." or " spawned.") }
end

handlers.CreatureMood = function(player, state)
	if not table.find(CREATURE_STATES, state) then return { ok = false, msg = "Unknown mood." } end
	local n = 0
	for _, m in ipairs(CollectionService:GetTagged(TAG)) do
		if m.Parent and m:GetAttribute("SpawnedBy") == player.UserId and m:GetAttribute("KeeperState") then
			m:SetAttribute("KeeperState", state)
			n += 1
		end
	end
	return { ok = n > 0, msg = n > 0 and ("Changed %d."):format(n) or "Spawn a creature first." }
end
-- [ElysiumCreatures] end

-- [ElysiumLore] quest stages, standing, oaths and quest fights for testing (Lore tab)
handlers.Lore = function(player, op, args)
	local hook = ServerStorage:FindFirstChild("LoreAdmin")
	if not hook then return { ok = false, msg = "The lore system is not installed." } end
	if type(op) ~= "string" or op == "catalog" then return { ok = false, msg = "Unknown lore tool." } end
	local ok, res = pcall(function() return hook:Invoke(op, player, args) end)
	if not ok then return { ok = false, msg = "Lore error: " .. tostring(res) } end
	return res
end

handlers.Clear = function(player, mine)
	local n = 0
	for _, m in ipairs(CollectionService:GetTagged(TAG)) do
		if m.Parent and (not mine or m:GetAttribute("SpawnedBy") == player.UserId) then
			-- never delete a horse someone is still sitting on
			local seat = m:FindFirstChild("Saddle Seat")
			if seat and seat.Occupant then
				seat.Occupant.Sit = false
				seat.Occupant.Jump = true
			end
			m:Destroy()
			n += 1
		end
	end
	return { ok = true, msg = ("Removed %d spawned %s."):format(n, n == 1 and "thing" or "things") }
end

-- amount > 0 adds, amount < 0 takes away
handlers.Currency = function(player, id, amount)
	amount = math.floor(tonumber(amount) or 0)
	if amount == 0 then return { ok = false, msg = "Enter an amount." } end
	amount = math.clamp(amount, -1e9, 1e9)
	if id == "Gold" then
		local S = craftService()
		if not S then return { ok = false, msg = "Crafting (CraftService) is not installed." } end
		local ok
		if amount > 0 then ok = S.addGold(player, amount) else ok = S.spendGold(player, math.min(-amount, S.gold(player))) end
		if not ok then return { ok = false, msg = "No gold purse yet: play a character first." } end
		return { ok = true, msg = ("%s %d gold. You have %d."):format(amount > 0 and "Added" or "Took", math.abs(amount), S.gold(player)) }
	elseif id == "Marks" then
		local hook = ServerStorage:FindFirstChild("StableAdmin")
		if not hook then return { ok = false, msg = "The stable has no admin hook." } end
		local ok, res = pcall(function() return hook:Invoke("marks", player, amount) end)
		if not ok or type(res) ~= "number" then return { ok = false, msg = tostring(ok and res or "Stable error.") } end
		return { ok = true, msg = ("%s %d Silver Marks. You have %d."):format(amount > 0 and "Added" or "Took", math.abs(amount), res) }
	elseif id == "PathCoin" then
		if amount < 0 then return { ok = false, msg = "Path Coins are items: drop them from the pack." } end
		return handlers.GiveItem(player, "PathCoin", amount)
	end
	return { ok = false, msg = "Unknown currency." }
end

-- a forged item: <Type>_<Metal>[_<Gem>]@<Grade>. ItemData resolves the id or
-- rejects the combination.
handlers.GiveForged = function(player, opts)
	opts = type(opts) == "table" and opts or {}
	local function word(s) return type(s) == "string" and s:match("^%a+$") end
	local t, m, g, gr = word(opts.type), word(opts.metal), word(opts.gem), word(opts.grade)
	if not (t and m and gr) then return { ok = false, msg = "Pick a type, metal and grade." } end
	local id = t .. "_" .. m .. (g and ("_" .. g) or "") .. "@" .. gr
	if not ItemData.Items[id] then
		return { ok = false, msg = ("A %s can't be forged from %s%s."):format(t, m, g and (" with " .. g) or "") }
	end
	return handlers.GiveItem(player, id, opts.count)
end

-- crafting framework: learn or forget every recipe (testing the recipe book)
handlers.Recipes = function(player, what)
	local hook = ServerStorage:FindFirstChild("CraftDebug")
	if not hook then return { ok = false, msg = "Crafting is not installed." } end
	if what == "learn" then
		local ok, n = pcall(function() return hook:Invoke("learnall", player) end)
		if not ok then return { ok = false, msg = tostring(n) } end
		return { ok = true, msg = ("Learned %d recipes."):format(tonumber(n) or 0) }
	elseif what == "forget" then
		local ok, err = pcall(function() return hook:Invoke("forgetall", player) end)
		if not ok then return { ok = false, msg = tostring(err) } end
		return { ok = true, msg = "Forgot every recipe (starter recipes come back next time you play)." }
	end
	return { ok = false, msg = "Unknown." }
end

-- boss and other never-rolled horses go straight into the stable
handlers.GrantMount = function(player, id)
	if type(id) ~= "string" or not H.Iconic[id] then return { ok = false, msg = "No such mount." } end
	local grant = ServerStorage:FindFirstChild("StableGrant")
	if grant then
		local ok, res = pcall(function() return grant:Invoke(player, id) end)
		if not ok then return { ok = false, msg = "Stable error: " .. tostring(res) } end
		if res ~= true then return { ok = false, msg = tostring(res) } end
		return { ok = true, msg = ("%s is in your stable."):format(H.Iconic[id].name) }
	end
	return handlers.GiveHorse(player, { iconic = id })
end

handlers.GrantPet = function(player, id)
	local hook = ServerStorage:FindFirstChild("GrantPet")
	if not hook then return { ok = false, msg = "Pets are not in the game yet." } end
	local ok, res = pcall(function() return hook:Invoke(player, id) end)
	if not ok then return { ok = false, msg = "Pet error: " .. tostring(res) } end
	if res ~= true then return { ok = false, msg = tostring(res or "Refused.") } end
	return { ok = true, msg = "Pet granted." }
end

handlers.Heal = function(player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return { ok = false, msg = "You have no living character." } end
	hum.Health = hum.MaxHealth
	return { ok = true, msg = "Healed." }
end

-- [ElysiumMagic] spells go through the real spell service, so cast time and cooldown apply
handlers.CastSpell = function(player, spellId)
	local hook = ServerStorage:FindFirstChild("CastSpell")
	if not hook then return { ok = false, msg = "Magic is not installed." } end
	if not player.Character then return { ok = false, msg = "You have no character." } end
	local ok, reason = hook:Invoke(player.Character, tostring(spellId))
	if not ok then return { ok = false, msg = tostring(reason or "Refused.") } end
	return { ok = true, msg = "Casting " .. tostring(spellId) .. "." }
end

-- [ElysiumMagic] for testing healing: breaks every limb region of your character
handlers.BreakLimbs = function(player)
	local hook = ServerStorage:FindFirstChild("DamageLimb")
	if not hook then return { ok = false, msg = "Limb damage is not installed." } end
	if not player.Character then return { ok = false, msg = "You have no character." } end
	for _, region in ipairs({ "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Torso" }) do
		hook:Invoke(player.Character, region, 1000)
	end
	return { ok = true, msg = "Limbs broken." }
end

-- [ElysiumMagic] for testing healing: one injury of every kind (a = "Bruise" | "Wound" | "Break" | "Mix")
local INJURY_DAMAGE = { Bruise = 40, Wound = 80, Break = 1000 }
local INJURY_MIX = { Head = "Wound", Eyes = "Break", Torso = "Break", Core = "Wound", LeftArm = "Bruise", RightArm = "Break", LeftLeg = "Wound", RightLeg = "Bruise" }
local INJURY_BY = { Head = "blunt", Eyes = "cut", Torso = "cut", Core = "pierce", LeftArm = "pierce", RightArm = "cut", LeftLeg = "blunt", RightLeg = "cut" }
-- [ElysiumWounds] optional cause for every region at once, to see each wound on skin, cloth and every armour material
local INJURY_CAUSES = { cut = true, pierce = true, blunt = true }
handlers.Injure = function(player, kind, by)
	if by ~= nil and not INJURY_CAUSES[by] then return { ok = false, msg = "Unknown cause." } end
	local hook = ServerStorage:FindFirstChild("DamageLimb")
	local heal = ServerStorage:FindFirstChild("HealLimbs")
	if not hook then return { ok = false, msg = "Limb damage is not installed." } end
	if not player.Character then return { ok = false, msg = "You have no character." } end
	if kind ~= "Mix" and not INJURY_DAMAGE[kind] then return { ok = false, msg = "Unknown injury." } end
	if heal then heal:Invoke(player.Character) end -- start from a whole body so the result is the same every time
	for region, mixed in pairs(INJURY_MIX) do
		player.Character:SetAttribute("LimbHurt_" .. region, by or INJURY_BY[region]) -- what made it, as a real hit would say
		hook:Invoke(player.Character, region, INJURY_DAMAGE[kind == "Mix" and mixed or kind])
	end
	return { ok = true, msg = "Injured: " .. string.lower(kind) .. (if by then " by " .. by else "") .. "." }
end

-- [ElysiumTraverse] swing bars and hook rings in front of you, for testing pole swing and the grappling hook
handlers.TraverseCourse = function(player)
	local hook = ServerStorage:FindFirstChild("SpawnTraverseCourse")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hook then return { ok = false, msg = "Pole swing and grapple are not installed." } end
	if not root then return { ok = false, msg = "You have no character." } end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local origin = CFrame.lookAlong(root.Position - Vector3.new(0, 3, 0), if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis)
	hook:Invoke(origin)
	return { ok = true, msg = "Swing bars and hook rings are ahead of you." }
end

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
local function invoke(player, action, a, b)
	if not isAdmin(player) then return { ok = false, msg = "Admins only." } end
	local fn = type(action) == "string" and handlers[action]
	if not fn then return { ok = false, msg = "Unknown request." } end
	local t = os.clock()
	if action ~= "Catalog" and lastCall[player] and t - lastCall[player] < 0.15 then
		return { ok = false, msg = "Slow down." }
	end
	if action ~= "Catalog" then lastCall[player] = t end
	local ok, res = pcall(fn, player, a, b)
	if not ok then
		warn("AdminServer:", res)
		return { ok = false, msg = "Error: " .. tostring(res) }
	end
	return res
end
remote.OnServerInvoke = invoke

-- Test hook: ServerStorage.AdminDebug:Invoke(action, a, b) runs as the first player
local dbg = ServerStorage:FindFirstChild("AdminDebug") or Instance.new("BindableFunction")
dbg.Name = "AdminDebug"
dbg.OnInvoke = function(action, a, b)
	local p = Players:GetPlayers()[1]
	if not p then return { ok = false, msg = "no player" } end
	return invoke(p, action, a, b)
end
dbg.Parent = ServerStorage
]==========])
put(SPS, "LocalScript", "AdminClient", [==========[-- Elysium: Ringbearers — admin menu (client)
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "AdminClient".
--
-- F2 opens the menu for admins (AdminServer sets the IsAdmin attribute; the
-- server checks every request again). Tabs: Items, Horses, NPCs, Tools.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local remote = ReplicatedStorage:WaitForChild("AdminRemote")
local C = UI.Color

local TOGGLE = Enum.KeyCode.F2

-- wait to learn whether we are an admin; non-admins never build the menu
local t0 = os.clock()
while player:GetAttribute("IsAdmin") == nil and os.clock() - t0 < 15 do task.wait(0.2) end
if player:GetAttribute("IsAdmin") ~= true then return end

---------------------------------------------------------------------------
-- Small builders
---------------------------------------------------------------------------
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end

local function label(text, size, color, font, parent, props)
	local l = new("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size,
		TextColor3 = color or C.Ink,
		FontFace = font or UI.Font.Label,
		TextXAlignment = Enum.TextXAlignment.Left,
		RichText = true,
		Size = UDim2.new(1, 0, 0, size + 6),
	}, parent)
	for k, v in pairs(props or {}) do l[k] = v end
	return l
end

local function btn(text, onClick, parent, props, variant)
	local b = UI.button(text, onClick, props, variant)
	b.Parent = parent
	return b
end

-- a small toggle chip used for picking rarity / breed / weapon
local function chip(text, parent, onClick)
	local b = new("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = C.Panel2,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Text = string.upper(text),
		TextSize = 13,
		FontFace = UI.Font.LabelBold,
		TextColor3 = C.Muted,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, b)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, b)
	local s = new("UIStroke", { Color = C.Line, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	b.Activated:Connect(onClick)
	local function set(on)
		-- the current choice: wine-wash ground, wine-soft border, ink text
		b.BackgroundColor3 = C.Wine
		b.BackgroundTransparency = on and UI.Alpha.Wash or 1
		b.TextColor3 = on and C.WineOnSurface or C.InkSoft
		s.Color = on and C.WineSoft or C.Rule
	end
	return b, set
end

-- a row of chips where one is picked; returns a getter
local function chipRow(parent, title, options, default, order)
	local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order or 0 }, parent)
	label(title, 12, C.Muted, UI.Font.LabelBold, holder, { Text = string.upper(title) })
	local row = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, holder)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	new("UIPadding", { PaddingBottom = UDim.new(0, 4) }, holder)
	local value = default
	local setters = {}
	for i, opt in ipairs(options) do
		local b, set = chip(opt.name, row, function()
			value = opt.id
			for id, s in pairs(setters) do s(id == value) end
		end)
		b.LayoutOrder = i
		setters[opt.id] = set
	end
	for id, s in pairs(setters) do s(id == value) end
	return function() return value end
end

local function textBox(parent, placeholder, width, default)
	local box = new("TextBox", {
		BackgroundColor3 = C.Panel2,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		PlaceholderText = placeholder,
		PlaceholderColor3 = C.Muted,
		Text = default or "",
		TextColor3 = C.Ink,
		TextSize = 15,
		FontFace = UI.Font.Label,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromOffset(width, 30),
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, box)
	new("UIStroke", { Color = C.Line, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, box)
	return box
end

local function scroller(parent, props)
	local s = new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.LineHi,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, parent)
	for k, v in pairs(props or {}) do s[k] = v end
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, s)
	new("UIPadding", { PaddingRight = UDim.new(0, 8) }, s)
	return s
end

-- a list row: title (coloured), caption, and buttons on the right
local function row(parent, title, color, caption, buttons, order)
	local r = new("Frame", {
		BackgroundColor3 = C.Panel2,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 40),
		LayoutOrder = order or 0,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, r)
	label(title, 17, color or C.Ink, UI.Font.Display, r, { Position = UDim2.fromOffset(12, 2), Size = UDim2.new(1, -24, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd })
	if caption then
		label(caption, 12, C.Muted, UI.Font.Label, r, { Position = UDim2.fromOffset(12, 21), Size = UDim2.new(1, -24, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
	end
	local x = -8
	for i = #buttons, 1, -1 do
		local spec = buttons[i]
		local w = spec.width or 84
		local b = UI.button(spec.text, spec.onClick, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, x, 0.5, 0),
			Size = UDim2.fromOffset(w, 28),
		}, spec.variant)
		b.Parent = r
		x -= w + 6
	end
	return r
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local root, gui = UI.screen("AdminMenu", 40)
gui.Enabled = false

local window = UI.panel({
	Name = "Window",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -UI.Size.HudMargin, 0.5, 0),
	Size = UDim2.fromOffset(900, 620),
	Parent = root,
})
-- frees the mouse while the menu is open, even in first person
new("TextButton", { Name = "Modal", Modal = true, BackgroundTransparency = 1, Text = "", Size = UDim2.fromOffset(0, 0) }, window)

UI.text("Title", "Admin", { Parent = window, Position = UDim2.fromOffset(24, 14), Size = UDim2.new(1, -48, 0, 46) })
label("F2 to close  ·  spawns appear in front of you", 13, C.Muted, UI.Font.Label, window, {
	Position = UDim2.fromOffset(26, 58), Size = UDim2.new(1, -52, 0, 18),
})
local closeBtn = btn("Close", function() end, window, {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 20), Size = UDim2.fromOffset(90, 32),
})

local tabBar = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 86), Size = UDim2.new(1, -48, 0, 34) }, window)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)

local body = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 130), Size = UDim2.new(1, -48, 1, -180) }, window)

local status = label("", 14, C.InkSoft, UI.Font.Label, window, {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 26, 1, -14), Size = UDim2.new(1, -52, 0, 20),
	TextTruncate = Enum.TextTruncate.AtEnd,
})

local statusToken = 0
local function say(msg, good)
	statusToken += 1
	local token = statusToken
	status.Text = msg or ""
	status.TextColor3 = good == false and C.Alarm or C.InkSoft
	task.delay(6, function() if statusToken == token then status.Text = "" end end)
end

local function call(action, a, b)
	local ok, res = pcall(function() return remote:InvokeServer(action, a, b) end)
	if not ok then say("Request failed: " .. tostring(res), false) return nil end
	if type(res) == "table" and res.msg then say(res.msg, res.ok) end
	return res
end

local pages, tabSetters = {}, {}
local function showTab(name)
	for n, p in pairs(pages) do p.Visible = n == name end
	for n, set in pairs(tabSetters) do set(n == name) end
end
local function addTab(name, order)
	local page = new("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, body)
	pages[name] = page
	local b, set = chip(name, tabBar, function() showTab(name) end)
	b.LayoutOrder = order
	b.Size = UDim2.fromOffset(0, 32)
	b.TextSize = 15
	tabSetters[name] = set
	return page
end

local function rarityColor(r)
	return UI.Rarity[r] and UI.Rarity[r].color or C.Ink
end

local function countBox(parent, x, y)
	label("COUNT", 12, C.Muted, UI.Font.LabelBold, parent, { Position = UDim2.fromOffset(x, y + 6), Size = UDim2.fromOffset(46, 18) })
	local box = textBox(parent, "1", 56, "1")
	box.Position = UDim2.fromOffset(x + 48, y)
	return function()
		return math.max(1, math.floor(tonumber(box.Text) or 1))
	end
end

---------------------------------------------------------------------------
-- Build the tabs from the server's catalog
---------------------------------------------------------------------------
local built = false
local function build()
	local res = call("Catalog")
	if not (res and res.ok) then return false end
	local cat = res.catalog
	status.Text = ""

	-- Items ---------------------------------------------------------------
	local items = addTab("Items", 1)
	local search = textBox(items, "Search items…", 260)
	local itemCount = countBox(items, 276, 0)
	local hint = label(cat.hooks.give and "Click Give to put it in your pack." or "Inventory (GameServer) is not running: items cannot be given.",
		12, cat.hooks.give and C.Muted or C.Danger, UI.Font.Label, items, { Position = UDim2.fromOffset(400, 6), Size = UDim2.new(1, -400, 0, 18) })
	local list = scroller(items, { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 1, -42) })
	local rows = {}
	for i, it in ipairs(cat.items) do
		if it.hidden then continue end
		local rarity = UI.Rarity[it.rarity] and UI.Rarity[it.rarity].name or it.rarity
		local caption = string.upper(rarity .. "  ·  " .. (it.caption or it.kind) .. (it.stack > 1 and ("  ·  stacks to " .. it.stack) or "") .. "  ·  " .. it.id)
		local buttons = { { text = "Give", onClick = function() call("GiveItem", it.id, itemCount()) end } }
		if it.stack > 1 then
			table.insert(buttons, { text = "Stack", width = 70, onClick = function() call("GiveItem", it.id, it.stack) end })
		end
		local r = row(list, it.name, rarityColor(it.rarity), caption, buttons, i)
		rows[r] = string.lower(it.name .. " " .. it.id .. " " .. it.kind .. " " .. it.rarity)
	end
	search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(search.Text)
		for r, key in pairs(rows) do r.Visible = q == "" or string.find(key, q, 1, true) ~= nil end
	end)
	local _ = hint

	-- Horses --------------------------------------------------------------
	local horses = addTab("Horses", 5)
	local hscroll = scroller(horses, { Size = UDim2.fromScale(1, 1) })
	local top = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 }, hscroll)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, top)
	local rarOpts = { { id = "random", name = "Random" } }
	for _, r in ipairs(cat.rarities) do table.insert(rarOpts, { id = r, name = UI.Rarity[r] and UI.Rarity[r].name or r }) end
	local getRarity = chipRow(top, "Rarity", rarOpts, "random")
	local breedOpts = { { id = "random", name = "Random" } }
	for _, b in ipairs(cat.breeds) do table.insert(breedOpts, { id = b.id, name = b.name }) end
	local getBreed = chipRow(top, "Breed", breedOpts, "random")
	local actions = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 3 }, top)
	local horseCount = countBox(actions, 0, 3)
	local function rolled()
		local o = {}
		if getRarity() ~= "random" then o.rarity = getRarity() end
		if getBreed() ~= "random" then o.breed = getBreed() end
		return o
	end
	btn("Spawn horse", function()
		local o = rolled()
		o.count = horseCount()
		call("SpawnHorse", o)
	end, actions, { Position = UDim2.fromOffset(118, 0), Size = UDim2.fromOffset(150, 34) }, "primary")
	btn("Add to my stable", function() call("GiveHorse", rolled()) end, actions,
		{ Position = UDim2.fromOffset(276, 0), Size = UDim2.fromOffset(170, 34) })
	if not cat.hooks.stable then
		label("Adding to the stable needs the stable's admin hook.", 12, C.Muted, UI.Font.Label, actions,
			{ Position = UDim2.fromOffset(456, 8), Size = UDim2.new(1, -456, 0, 18) })
	end
	label("ICONIC HORSES", 12, C.Muted, UI.Font.LabelBold, hscroll, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 26), TextYAlignment = Enum.TextYAlignment.Bottom })
	for i, ic in ipairs(cat.iconics) do
		row(hscroll, ic.name, rarityColor("unique"), string.upper("Iconic  ·  " .. ic.breed), {
			{ text = "Spawn", onClick = function() call("SpawnHorse", { iconic = ic.id }) end },
			{ text = "Stable", width = 74, onClick = function() call("GiveHorse", { iconic = ic.id }) end },
		}, 10 + i)
	end

	-- Crafting: every craftable, built from the game data ---------------
	-- (forged tools, weapons and armour per type and metal, then ores, bars,
	-- gems, components and any other item with a craft table)
	if cat.crafting and (#cat.crafting.forged > 0 or #cat.crafting.items > 0) then
		local cr = cat.crafting
		local craftTab = addTab("Crafting", 2)
		local csearch = textBox(craftTab, "Search craftables…", 240)
		local craftCount = countBox(craftTab, 256, 0)
		local gradeOpts, gemOpts = {}, { { id = "none", name = "No gem" } }
		for _, g in ipairs(cr.grades) do table.insert(gradeOpts, { id = g, name = g }) end
		for _, g in ipairs(cr.gems) do table.insert(gemOpts, { id = g.id, name = g.name }) end
		local opts = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, craftTab)
		new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, opts)
		local getGrade = chipRow(opts, "Grade (forged and crafted items)", gradeOpts, table.find(cr.grades, "Common") and "Common" or gradeOpts[1].id, 1)
		local getGem = chipRow(opts, "Gem (rings and amulets)", gemOpts, "none", 2)
		local clist = scroller(craftTab, { Position = UDim2.fromOffset(0, 150), Size = UDim2.new(1, 0, 1, -150) })
		local crows, headers = {}, {}
		local order = 0
		local function header(text)
			order += 1
			local h = label(string.upper(text), 12, C.Muted, UI.Font.LabelBold, clist, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 26), TextYAlignment = Enum.TextYAlignment.Bottom })
			headers[h] = {}
			return h
		end
		local function plural(s) return (s:sub(-1) == "s" or s:sub(-1) == "x") and s or s .. "s" end
		if cr.recipes then
			-- crafting framework: the recipe book's knowledge, for testing
			order += 1
			local rb = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = order }, clist)
			label("RECIPE BOOK", 12, C.Muted, UI.Font.LabelBold, rb, { Size = UDim2.fromOffset(120, 32) })
			btn("Learn every recipe", function() call("Recipes", "learn") end, rb, { Position = UDim2.fromOffset(126, 0), Size = UDim2.fromOffset(190, 32) }, "primary")
			btn("Forget all", function() call("Recipes", "forget") end, rb, { Position = UDim2.fromOffset(324, 0), Size = UDim2.fromOffset(120, 32) })
		end
		for _, g in ipairs(cr.forged) do
			local crafted = g.skill == "Crafting"
			local h = header(crafted and (g.name .. "  ·  crafted (graded)") or (plural(g.name) .. "  ·  forged"))
			for _, r in ipairs(g.rows) do
				order += 1
				local rr = row(clist, r.name, rarityColor(r.rarity), string.upper((g.skill or "Smithing") .. " " .. r.lvl .. "  ·  " .. r.base .. (g.gems and "  ·  takes a gem" or "")), {
					{ text = "Give", onClick = function()
						local gem = getGem()
						local id = r.base .. ((g.gems and gem ~= "none") and ("_" .. gem) or "") .. "@" .. getGrade()
						call("GiveItem", id, craftCount())
					end },
				}, order)
				crows[rr] = string.lower(r.name .. " " .. r.base .. " " .. g.name .. " " .. g.kind)
				table.insert(headers[h], rr)
			end
		end
		local CAT_NAMES = { ore = "Ores", bar = "Bars", gem = "Cut gems", component = "Components", gear = "Ready-made gear", scroll = "Recipe scrolls" }
		for _, c in ipairs(cr.items) do
			local h = header(CAT_NAMES[c.id] or (c.id:sub(1, 1):upper() .. c.id:sub(2)))
			for _, r in ipairs(c.rows) do
				order += 1
				local buttons = { { text = "Give", onClick = function() call("GiveItem", r.id, craftCount()) end } }
				if r.stack > 1 then
					table.insert(buttons, { text = "Stack", width = 70, onClick = function() call("GiveItem", r.id, r.stack) end })
				end
				local rr = row(clist, r.name, rarityColor(r.rarity), string.upper(r.id .. (r.stack > 1 and ("  ·  stacks to " .. r.stack) or "")), buttons, order)
				crows[rr] = string.lower(r.name .. " " .. r.id .. " " .. c.id)
				table.insert(headers[h], rr)
			end
		end
		csearch:GetPropertyChangedSignal("Text"):Connect(function()
			local q = string.lower(csearch.Text)
			for r, key in pairs(crows) do r.Visible = q == "" or string.find(key, q, 1, true) ~= nil end
			for h, list in pairs(headers) do
				local any = false
				for _, r in ipairs(list) do if r.Visible then any = true break end end
				h.Visible = any
			end
		end)
	end

	-- Hidden: any item by id, forged items, items marked hidden ------------
	local hiddenTab = addTab("Hidden", 3)
	local hs = scroller(hiddenTab, { Size = UDim2.fromScale(1, 1) })
	hs:FindFirstChildOfClass("UIListLayout").Padding = UDim.new(0, 8)
	local function section(text, order)
		label(string.upper(text), 12, C.Muted, UI.Font.LabelBold, hs, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 22), TextYAlignment = Enum.TextYAlignment.Bottom })
	end
	section("Any item by id", 1)
	local byId = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 2 }, hs)
	local idBox = textBox(byId, "Item id, e.g. Sword_Steel_Ruby@Masterwork", 360)
	local idCount = countBox(byId, 372, 0)
	btn("Give", function()
		local id = idBox.Text:gsub("^%s+", ""):gsub("%s+$", "")
		if id == "" then say("Type an item id.", false) return end
		call("GiveItem", id, idCount())
	end, byId, { Position = UDim2.fromOffset(490, 0), Size = UDim2.fromOffset(110, 32) }, "primary")

	if cat.forge then
		section("Forged items (never listed in the item table)", 3)
		local f = cat.forge
		local typeOpts, metalOpts, gemOpts, gradeOpts = {}, {}, { { id = "none", name = "No gem" } }, {}
		for _, t in ipairs(f.types) do table.insert(typeOpts, { id = t.id, name = t.name }) end
		for _, m in ipairs(f.metals) do table.insert(metalOpts, { id = m.id, name = m.name }) end
		for _, g in ipairs(f.gems) do table.insert(gemOpts, { id = g.id, name = g.name }) end
		for _, g in ipairs(f.grades) do table.insert(gradeOpts, { id = g, name = g }) end
		local getType = chipRow(hs, "Type", typeOpts, typeOpts[1] and typeOpts[1].id, 4)
		local getMetal = chipRow(hs, "Metal", metalOpts, metalOpts[1] and metalOpts[1].id, 5)
		local getGem = chipRow(hs, "Gem (rings, amulets and some weapons)", gemOpts, "none", 6)
		local getGrade = chipRow(hs, "Grade", gradeOpts, table.find(f.grades, "Common") and "Common" or gradeOpts[1].id, 7)
		local fbar = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 8 }, hs)
		local forgeCount = countBox(fbar, 0, 2)
		btn("Forge and give", function()
			local g = getGem()
			call("GiveForged", { type = getType(), metal = getMetal(), gem = g ~= "none" and g or nil, grade = getGrade(), count = forgeCount() })
		end, fbar, { Position = UDim2.fromOffset(118, 0), Size = UDim2.fromOffset(170, 34) }, "primary")
	end

	section("Items marked hidden", 20)
	local anyHidden = false
	for i, it in ipairs(cat.items) do
		if it.hidden then
			anyHidden = true
			local rarity = UI.Rarity[it.rarity] and UI.Rarity[it.rarity].name or it.rarity
			row(hs, it.name, rarityColor(it.rarity), string.upper(rarity .. "  ·  " .. (it.caption or it.kind) .. "  ·  " .. it.id), {
				{ text = "Give", onClick = function() call("GiveItem", it.id, 1) end },
			}, 20 + i)
		end
	end
	if not anyHidden then
		label("None yet. Give an item hidden = true in ItemData (or EquipmentData) and it shows here instead of on the Items tab.",
			13, C.Muted, UI.Font.Label, hs, { LayoutOrder = 21, Size = UDim2.new(1, 0, 0, 20), TextWrapped = true })
	end

	-- Currency -----------------------------------------------------------
	local cur = addTab("Currency", 4)
	local cl = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, cur)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, cl)
	if #cat.currencies == 0 then
		label("No currencies are installed.", 14, C.Muted, UI.Font.Label, cl)
	end
	for i, c in ipairs(cat.currencies) do
		local r = new("Frame", { BackgroundColor3 = C.Panel2, BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 92), LayoutOrder = i }, cl)
		new("UICorner", { CornerRadius = UDim.new(0, 3) }, r)
		label(c.name, 17, C.Ink, UI.Font.Display, r, { Position = UDim2.fromOffset(12, 6), Size = UDim2.new(0.5, 0, 0, 24) })
		label(string.upper(c.desc), 12, C.Muted, UI.Font.Label, r, { Position = UDim2.fromOffset(12, 30), Size = UDim2.new(0.6, 0, 0, 16) })
		local have = label("", 15, C.Ink, UI.Font.LabelBold, r, {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(220, 22), TextXAlignment = Enum.TextXAlignment.Right,
		})
		if c.attr then
			local function refresh() have.Text = "You have " .. tostring(player:GetAttribute(c.attr) or 0) end
			refresh()
			player:GetAttributeChangedSignal(c.attr):Connect(refresh)
		end
		local amount = textBox(r, "Amount", 120, "100")
		amount.Position = UDim2.fromOffset(12, 52)
		local function n() return math.max(0, math.floor(tonumber(amount.Text) or 0)) end
		local x = 142
		local function quick(text, fn, w, variant)
			btn(text, fn, r, { Position = UDim2.fromOffset(x, 52), Size = UDim2.fromOffset(w, 30) }, variant)
			x += w + 6
		end
		quick("Add", function() call("Currency", c.id, n()) end, 80, "primary")
		if not c.item then quick("Take", function() call("Currency", c.id, -n()) end, 80) end
		quick("+1,000", function() call("Currency", c.id, 1000) end, 84)
		quick("+10,000", function() call("Currency", c.id, 10000) end, 92)
	end

	-- Rewards: boss mounts and pets --------------------------------------
	local rewards = addTab("Rewards", 6)
	local rs = scroller(rewards, { Size = UDim2.fromScale(1, 1) })
	label("BOSS AND SPECIAL MOUNTS", 12, C.Muted, UI.Font.LabelBold, rs, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 22) })
	if #cat.bossMounts == 0 then
		label("None yet.", 13, C.Muted, UI.Font.Label, rs, { LayoutOrder = 2 })
	end
	for i, m in ipairs(cat.bossMounts) do
		row(rs, m.name, rarityColor("unique"), string.upper("Never rolled  ·  " .. m.breed .. (m.source and ("  ·  from " .. m.source) or "")), {
			{ text = "Spawn", onClick = function() call("SpawnHorse", { iconic = m.id }) end },
			{ text = "To stable", width = 96, onClick = function() call("GrantMount", m.id) end },
		}, 1 + i)
	end
	label("PETS", 12, C.Muted, UI.Font.LabelBold, rs, { LayoutOrder = 100, Size = UDim2.new(1, 0, 0, 30), TextYAlignment = Enum.TextYAlignment.Bottom })
	if #cat.pets == 0 then
		label("No pets in the game yet. When a PetData module and a GrantPet hook exist, pets appear here.", 13, C.Muted, UI.Font.Label, rs,
			{ LayoutOrder = 101, Size = UDim2.new(1, 0, 0, 20), TextWrapped = true })
	end
	for i, p in ipairs(cat.pets) do
		row(rs, p.name, rarityColor(p.rarity), string.upper("Pet" .. (p.source and ("  ·  from " .. p.source) or "")), {
			{ text = "Give", onClick = function() call("GrantPet", p.id) end },
		}, 101 + i)
	end

	-- NPCs ----------------------------------------------------------------
	local npcs = addTab("NPCs", 7)
	local ntop = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, npcs)
	local wOpts = { { id = "random", name = "Any" } }
	for _, w in ipairs(cat.weapons) do table.insert(wOpts, { id = w, name = w }) end
	local getWeapon = chipRow(ntop, "Weapon", wOpts, "random")
	local cbar = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 34) }, npcs)
	local npcCount = countBox(cbar, 0, 2)
	if not cat.hooks.dummy then
		label("Combat has no SpawnDummy hook: only horses can be spawned here.", 12, C.Danger, UI.Font.Label, cbar,
			{ Position = UDim2.fromOffset(118, 8), Size = UDim2.new(1, -118, 0, 18) })
	end
	local nlist = scroller(npcs, { Position = UDim2.fromOffset(0, 104), Size = UDim2.new(1, 0, 1, -104) })
	for i, e in ipairs(cat.entities) do
		local r = row(nlist, e.name, e.id == "bandit" and C.Danger or C.Ink, string.upper(e.desc), {
			{ text = "Spawn", onClick = function()
				local w = getWeapon()
				call("SpawnEntity", { kind = e.id, weapon = w ~= "random" and w or nil, count = npcCount() })
			end },
		}, i)
		r.Size = UDim2.new(1, 0, 0, 44)
	end

	-- [ElysiumCreatures] every creature body in ReplicatedStorage.Creatures
	for i, c in ipairs(cat.creatures or {}) do
		row(nlist, c.name, nil, "CREATURE ON ITS HOST", {
			{ text = "Spawn", variant = "primary", onClick = function() call("SpawnCreature", c.id) end },
			{ text = "Hostile", width = 80, onClick = function() call("SpawnCreature", c.id, true) end },
		}, 200 + i).Size = UDim2.new(1, 0, 0, 44)
	end
	if cat.creatures and #cat.creatures > 0 then
		row(nlist, "Creature mood", nil, "THE CREATURES YOU SPAWNED", {
			{ text = "Still", width = 64, onClick = function() call("CreatureMood", "still") end },
			{ text = "Speak", width = 70, onClick = function() call("CreatureMood", "speaking") end },
			{ text = "Fight", width = 64, onClick = function() call("CreatureMood", "fighting") end },
			{ text = "Let go", width = 74, onClick = function() call("CreatureMood", "letting_go") end },
		}, 300).Size = UDim2.new(1, 0, 0, 44)
	end
	-- [ElysiumCreatures] end

	-- Tools ---------------------------------------------------------------
	local tools = addTab("Tools", 8)
	local tl = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, tools)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, tl)
	row(tl, "Heal", nil, "RESTORE YOUR HEALTH TO FULL", { { text = "Heal", variant = "primary", onClick = function() call("Heal") end } }, 1)
	row(tl, "Clear my spawns", nil, "REMOVE EVERYTHING YOU SPAWNED", { { text = "Clear", onClick = function() call("Clear", true) end } }, 2)
	row(tl, "Clear all spawns", nil, "REMOVE EVERYTHING ANY ADMIN SPAWNED", { { text = "Clear all", width = 100, onClick = function() call("Clear", false) end } }, 3)
	-- [ElysiumMagic] every spell in SpellData is listed here by itself
	local okSpells, spellData = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("SpellData")) end)
	if okSpells and type(spellData) == "table" then
		for i, id in ipairs(spellData.Order) do
			local spell = spellData.Spells[id]
			row(tl, "Spell: " .. spell.name, nil, spell.caption, { { text = "Cast", variant = "primary", onClick = function() call("CastSpell", id) end } }, 10 + i)
		end
		row(tl, "Break my limbs", nil, "FOR TESTING HEALING AND LIMB REGROWTH", { { text = "Break", onClick = function() call("BreakLimbs") end } }, 30)
		row(tl, "Injure me", nil, "EVERY BODY REGION: BRUISES, WOUNDS, BREAKS OR A MIX", {
			{ text = "Bruise", width = 80, onClick = function() call("Injure", "Bruise") end },
			{ text = "Wound", width = 80, onClick = function() call("Injure", "Wound") end },
			{ text = "Break", width = 80, onClick = function() call("Injure", "Break") end },
			{ text = "Mix", width = 70, onClick = function() call("Injure", "Mix") end },
		}, 31)
		-- [ElysiumWounds] one cause on every region, to check each wound look on skin, cloth and armour
		for i, cause in ipairs({ { "cut", "Cut" }, { "pierce", "Stab" }, { "blunt", "Blunt" } }) do
			local by = cause[1]
			row(tl, "Injure me: " .. string.lower(cause[2]), nil, "EVERY REGION, ONE CAUSE: " .. string.upper(cause[2]) .. " WOUNDS ON SKIN, CLOTH OR ARMOUR", {
				{ text = "Bruise", width = 80, onClick = function() call("Injure", "Bruise", by) end },
				{ text = "Wound", width = 80, onClick = function() call("Injure", "Wound", by) end },
				{ text = "Break", width = 80, onClick = function() call("Injure", "Break", by) end },
			}, 33 + i)
		end
	end -- [ElysiumMagic] end
	-- [ElysiumTraverse] test course for pole swing and the grappling hook
	row(tl, "Swing and hook course", nil, "THREE SWING BARS AND TWO HOOK RINGS AHEAD OF YOU", { { text = "Build", onClick = function() call("TraverseCourse") end } }, 32)
	-- [ElysiumLoot] a bag of random items on the ground, to test dropping and looting
	row(tl, "Loot bag", nil, "A BAG OF RANDOM ITEMS AHEAD OF YOU", { { text = "Spawn", onClick = function() call("LootBag") end } }, 33)

	-- [ElysiumLore] Lore: quest stages, standing, oaths, quest fights (lore NPCs are in the NPCs tab)
	if cat.lore then
		local lt = addTab("Lore", 9)
		local ll = scroller(lt, { Size = UDim2.fromScale(1, 1) })
		local o = 0
		local function nextO() o += 1 return o end
		row(ll, "Reset my story", C.Danger, "CLEAR QUESTS, FLAGS, STANDING AND OATHS OF THIS CHARACTER", {
			{ text = "Reset", onClick = function() call("Lore", "resetAll") end },
		}, nextO())
		row(ll, "Journal", nil, "OPEN THE JOURNAL (O)", { { text = "Open", onClick = function() if _G.LoreUI then _G.LoreUI.journal(true) end end } }, nextO())
		for _, q in ipairs(cat.lore.quests) do
			row(ll, "Quest: " .. q.title, nil, string.upper(q.region), {
				{ text = "Back", width = 64, onClick = function() call("Lore", "stage", { quest = q.id, how = "back" }) end },
				{ text = "Next", width = 64, variant = "primary", onClick = function() call("Lore", "stage", { quest = q.id, how = "next" }) end },
				{ text = "Done", width = 64, onClick = function() call("Lore", "stage", { quest = q.id, how = "done" }) end },
				{ text = "Reset", width = 64, onClick = function() call("Lore", "stage", { quest = q.id, how = "reset" }) end },
			}, nextO())
		end
		for _, f in ipairs(cat.lore.foes) do
			row(ll, "Quest fight: " .. f.name, C.Danger, string.upper(f.quest), {
				{ text = "Spawn", onClick = function() call("Lore", "foe", { id = f.id }) end },
			}, nextO())
		end
		for _, fe in ipairs(cat.lore.feuds or {}) do -- [ElysiumLore] feuds (faction PvP missions)
			row(ll, "Feud: " .. fe.title, nil, string.upper(fe.faction) .. " · " .. fe.marks .. " MARKS (SWEAR FIRST)", {
				{ text = "Take", width = 56, onClick = function() call("Lore", "feud", { how = "take", id = fe.id }) end },
				{ text = "+Mark", width = 60, variant = "primary", onClick = function() call("Lore", "feud", { how = "mark" }) end },
				{ text = "Drop", width = 56, onClick = function() call("Lore", "feud", { how = "drop" }) end },
				{ text = "No wait", width = 72, onClick = function() call("Lore", "feud", { how = "cooldown" }) end },
			}, nextO())
		end
		for _, f in ipairs(cat.lore.factions) do
			row(ll, "Standing: " .. f.name, nil, string.upper(f.bloc), {
				{ text = "-500", width = 60, onClick = function() call("Lore", "rep", { faction = f.id, amount = -500 }) end },
				{ text = "+500", width = 60, onClick = function() call("Lore", "rep", { faction = f.id, amount = 500 }) end },
				{ text = "Swear", width = 64, onClick = function() call("Lore", "swear", { faction = f.id }) end },
			}, nextO())
		end
	end -- [ElysiumLore] end
	showTab("Items")
	built = true
	return true
end

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
local open = false
local function setOpen(on)
	if on and not built and not build() then return end
	open = on
	gui.Enabled = on
	UI.setOverlay("Admin", on)
end
closeBtn.Activated:Connect(function() setOpen(false) end)

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == TOGGLE then
		setOpen(not open)
	elseif input.KeyCode == Enum.KeyCode.Escape and open and not processed then
		setOpen(false)
	end
end)

-- test hook for Studio: _G.AdminMenu.open(true) / .tab("Horses")
_G.AdminMenu = { open = setOpen, tab = showTab, call = call }
]==========])

-- CombatServer: spawnDummy(position, opts) + SpawnDummy bindable
local cs = SSS:FindFirstChild("CombatServer")
if not cs then
	table.insert(report, "CombatServer missing: NPC spawning disabled")
elseif cs.Source:find("[ElysiumAdmin]", 1, true) then
	table.insert(report, "CombatServer already patched")
else
	local src = cs.Source:gsub("\r\n", "\n")
	local edits = {
		{
			"local function spawnDummy(position)\n\tlocal ok, model = pcall(function()\n\t\treturn Players:CreateHumanoidModelFromDescription(Instance.new(\"HumanoidDescription\"), Enum.HumanoidRigType.R15)",
			[[-- [ElysiumAdmin] NPC looks for admin-spawned modes
local SKIN = { "#f3d4b5", "#e0b48c", "#c68c5f", "#9a643f", "#6b4228", "#4a2e1d" }
local CLOTH = {
	wanderer = { "#6b5a40", "#4f5d3a", "#7a6a52", "#5a4632", "#3f4a52" },
	bandit = { "#3a1f1c", "#2a2420", "#4a2a20", "#1f1b18" },
}
local function npcLook(mode)
	local d = Instance.new("HumanoidDescription")
	local cloth = CLOTH[mode]
	if not cloth then return d end
	local skin = Color3.fromHex(SKIN[math.random(#SKIN)])
	local top = Color3.fromHex(cloth[math.random(#cloth)])
	local legs = Color3.fromHex(cloth[math.random(#cloth)])
	d.HeadColor, d.LeftArmColor, d.RightArmColor = skin, skin, skin
	d.TorsoColor, d.LeftLegColor, d.RightLegColor = top, legs, legs
	return d
end
local function spawnDummy(position, opts) -- [ElysiumAdmin] opts: mode (training|passive|wanderer|bandit), weapon, respawn
	opts = opts or {}
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(npcLook(opts.mode), Enum.HumanoidRigType.R15)]],
		},
		{
			"\tdummyWeaponIndex = dummyWeaponIndex % #WEAPONS.Order + 1\n\tf.weapon = WEAPONS.Order[dummyWeaponIndex]\n\tgiveWeapon(model, f.weapon)\n\tupdateSpeed(f)\n\tf.hum.DisplayName = \"Training Dummy (\" .. f.weapon .. \")\"",
			[[	if opts.weapon and WEAPONS[opts.weapon] then
		f.weapon = opts.weapon
	else
		dummyWeaponIndex = dummyWeaponIndex % #WEAPONS.Order + 1
		f.weapon = WEAPONS.Order[dummyWeaponIndex]
	end
	giveWeapon(model, f.weapon)
	updateSpeed(f)
	local title = ({ passive = "Punching Bag", wanderer = "Wanderer", bandit = "Bandit" })[opts.mode] or "Training Dummy"
	model.Name = title
	model:SetAttribute("NpcMode", opts.mode or "training")
	f.hum.DisplayName = title .. " (" .. f.weapon .. ")"]],
		},
		{
			"\t\ttask.wait(3)\n\t\tmodel:Destroy()\n\t\tspawnDummy(position)",
			"\t\ttask.wait(3)\n\t\tmodel:Destroy()\n\t\tif opts.respawn ~= false then spawnDummy(position, opts) end",
		},
		{
			"\ttask.spawn(function()\n\t\twhile model.Parent and f.state ~= \"dead\" do\n\t\t\ttask.wait(0.25)\n\t\t\tlocal nearest, dist\n\t\t\tlocal t = now()\n",
			[[	if opts.mode == "passive" then
		f.hum.WalkSpeed = 0
		f.hum.JumpPower = 0
		f.hum.JumpHeight = 0
		f.hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
			if f.hum.WalkSpeed ~= 0 then f.hum.WalkSpeed = 0 end
		end)
		return model
	end
	local wanderAt = 0
	task.spawn(function()
		while model.Parent and f.state ~= "dead" do
			task.wait(0.25)
			local nearest, dist
			local t = now()
			if opts.mode == "bandit" then
				-- hostile: anyone close enough is fair game
				for _, pl in ipairs(Players:GetPlayers()) do
					local pf = pl.Character and fighters[pl.Character]
					if pf and pf.state ~= "dead" and pf.state ~= "downed"
						and (pf.root.Position - f.root.Position).Magnitude < 30 then
						f.provoked[pf] = t + CFG.DummyEngageTime
					end
				end
			end
]],
		},
		{
			"\t\t\t\tif Vector3.new(off.X, 0, off.Z).Magnitude > 3 then\n\t\t\t\t\tf.hum:MoveTo(position)\n\t\t\t\tend",
			[[				if opts.mode == "wanderer" then
					if t >= wanderAt then
						wanderAt = t + 3 + math.random() * 5
						local a = math.random() * math.pi * 2
						local r = 4 + math.random() * 16
						f.hum:MoveTo(position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
					end
				elseif Vector3.new(off.X, 0, off.Z).Magnitude > 3 then
					f.hum:MoveTo(position)
				end]],
		},
		{
			"\tend)\nend\n\nlocal spawnPoint",
			"\tend)\n\treturn model\nend\n\nlocal spawnPoint",
		},
	}
	local okAll = true
	for i, e in ipairs(edits) do
		local s, f = src:find(e[1], 1, true)
		if not s then
			okAll = false
			table.insert(report, "CombatServer patch " .. i .. " did not match: NOT patched")
			break
		end
		src = src:sub(1, s - 1) .. e[2] .. src:sub(f + 1)
	end
	if okAll then
		src ..= [[

-- [ElysiumAdmin] for AdminServer and other scripts:
--   ServerStorage.SpawnDummy:Invoke(position, { mode = "training"|"passive"|"wanderer"|"bandit", weapon = "Sword", respawn = false }) -> model
local dummyHook = game:GetService("ServerStorage"):FindFirstChild("SpawnDummy") or Instance.new("BindableFunction")
dummyHook.Name = "SpawnDummy"
dummyHook.OnInvoke = function(position, opts) return spawnDummy(position, opts) end
dummyHook.Parent = game:GetService("ServerStorage")
]]
		cs.Source = src
		table.insert(report, "patched CombatServer (" .. #src .. ")")
	end
end

-- MountServer: ServerStorage.StableAdmin hook ("give" a horse, "marks" add/take Silver Marks)
local ms = SSS:FindFirstChild("MountServer")
if not ms then
	table.insert(report, "MountServer missing: stable features disabled")
else
	local src = ms.Source
	local s = src:find("\n-- [ElysiumAdmin]", 1, true)
	local hook = [==========[-- [ElysiumAdmin] for AdminServer: ServerStorage.StableAdmin:Invoke("give", player, horse) -> true or a reason
local adminHook = ServerStorage:FindFirstChild("StableAdmin") or Instance.new("BindableFunction")
adminHook.Name = "StableAdmin"
adminHook.OnInvoke = function(cmd, player, horse)
	local d = data[player]
	if not d then return "That player's stable has not loaded." end
	if cmd == "give" then
		if type(horse) ~= "table" or not horse.id or not H.Breeds[horse.breed] then return "Not a horse." end
		if #d.horses >= H.MaxHorses then return ("The stable is full (%d). Sell a horse first."):format(H.MaxHorses) end
		table.insert(d.horses, horse)
		if not find(d, d.active) then d.active = horse.id end
		changed(player)
		stableEvent:FireClient(player, "Notice", ("%s is in your stable."):format(horse.name))
		return true
	elseif cmd == "marks" then
		d.marks = math.max(0, d.marks + math.floor(tonumber(horse) or 0))
		changed(player)
		return d.marks
	end
	return "Unknown command."
end
adminHook.Parent = ServerStorage
]==========]
	if s then
		if src:sub(s + 1) == hook then
			table.insert(report, "MountServer hook already current")
		else
			ms.Source = src:sub(1, s) .. hook
			table.insert(report, "updated MountServer hook")
		end
	else
		ms.Source = src:gsub("%s+$", "") .. "\n\n" .. hook
		table.insert(report, "added MountServer hook")
	end
end

return table.concat(report, "\n")

-- Elysium: Ringbearers — admin tools (server)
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
-- [Workplaces] every ore vein and every piece of the mine and the smithy, listed from the modules themselves
local function workplaceModels()
	local m = game:GetService("ServerScriptService"):FindFirstChild("WorkplaceModels")
	local ok, WM = pcall(function() return m and require(m) end)
	return ok and WM or nil
end
local function workplaceEntities()
	local list, C, WM = {}, craftConfig(), workplaceModels()
	for _, ore in ipairs(C and C.OreOrder or {}) do
		table.insert(list, { id = "vein:" .. ore, name = "Vein: " .. C.Ores[ore].name, desc = "A vein to mine. Strike it to see it crack, split and burst." })
	end
	if not WM then return list end
	for kind in pairs(WM.CFG.VeinGlow) do
		if not (C and C.Ores[kind]) and WM.ready("Vein" .. kind) then table.insert(list, { id = "vein:" .. kind, name = "Vein: " .. kind, desc = "A seam that grows out of a wall." }) end
	end
	for id, name in pairs(WM.CFG.Props) do
		if WM.ready(id) then table.insert(list, { id = "prop:" .. id, name = name, desc = "Mine and smithy, looks only." }) end
	end
	table.sort(list, function(a, b) return a.id < b.id end)
	return list
end

local function loreEntities()
	local list = table.clone(ENTITIES)
	for _, e in ipairs(workplaceEntities()) do table.insert(list, e) end -- [Workplaces]
	local lore = loreCatalog()
	for _, n in ipairs(lore and lore.npcs or {}) do
		table.insert(list, { id = "lore:" .. n.id, name = n.name, desc = n.desc })
	end
	return list
end
-- [ElysiumLore] end

-- [ElysiumCreatures] every creature that is worn by a host is listed here by itself; those that walk alone are listed by the creature service
local CREATURE_STATES = { "still", "speaking", "fighting", "letting_go" }
local CREATURE_LEAVES = 10 -- seconds it takes to let its host go

local function creatureList()
	local list = {}
	local folder = ReplicatedStorage:FindFirstChild("Creatures")
	for _, body in ipairs(folder and folder:GetChildren() or {}) do
		if body:GetAttribute("BodyTag") ~= "CreatureBody" then table.insert(list, { id = body.Name, name = body:GetAttribute("DisplayName") or body.Name }) end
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
		lore = loreCatalog(),
		creatures = creatureList(), -- [ElysiumCreatures]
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

-- [Workplaces]
local function spawnWorkplace(player, kind, n)
	local what, id = string.match(kind, "^(%a+):(%w+)$")
	local C, WM = craftConfig(), workplaceModels()
	local wall = string.match(id or "", "^(%a+)Wall")
	local ore = wall or id
	local W
	if what == "vein" then
		if not (C and C.Ores[ore]) then return { ok = false, msg = "Unknown ore." } end
		local ok, world = pcall(function() return require(game:GetService("ServerScriptService").CraftWorld) end)
		if not ok then return { ok = false, msg = "The mines (CraftWorld) are not installed." } end
		W = world
	elseif not (what == "prop" and WM and WM.CFG.Props[id] and WM.ready(id)) then
		return { ok = false, msg = "That model is not in the place yet." }
	end
	local made = 0
	for i = 1, n do
		local pos, look = spotFor(player, i, n, 14)
		if not pos then return { ok = false, msg = "You have no character." } end
		local at = CFrame.lookAt(pos, pos - look) -- its front to you
		local model
		if W then
			if wall then at *= CFrame.new(0, 4, 0) end -- a seam hangs at breast height
			model = W.makeVein("Admin", ore, "active", 1, at, rng, nil, wall and id or nil)
			local vein = model:GetAttribute("VeinId")
			model.Destroying:Once(function() W.veins[vein] = nil end)
			if W.added then W.added(model) end
		else
			model = Instance.new("Model")
			model.Name = id
			WM.put(id, at * CFrame.new(0, WM.CFG.Hang[id] or 0, 0), model, { shadow = true, tint = id == "LootBag" and WM.CFG.Sack or nil })
			model.Parent = workspace
		end
		mark(model, player)
		made += 1
	end
	return { ok = true, msg = ("Spawned %d."):format(made) }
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
	if type(kind) == "string" and (string.sub(kind, 1, 5) == "vein:" or string.sub(kind, 1, 5) == "prop:") then return spawnWorkplace(player, kind, n) end -- [Workplaces]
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

-- Elysium: Ringbearers — Alchemy: flower sites and picking (server)
-- Put this Script in ServerScriptService, named "AlchemyServer".
--
-- The server owns the sites, every pick, the items and the XP. A client asks for the site
-- cells around it ("Cells") and asks to pick a site ("Pick"); both are checked here: rate,
-- range, the flower is open (night / season), the picker's Alchemy level, the site is not
-- picked by this player yet, the pack has room.
--
-- Sites come from the map, cell by cell, the first time a client asks for a cell. Each
-- candidate spot (a grid, jittered by a hash) is raycast onto the ground the grass grows on
-- (ElysiumMap.Ground / .Terrain or GrassGround, the facet's Ground kind in CFG.Ground), and
-- the biome mix there (GrassBiomes.sample, the same mix the grass shows) picks the flower.
-- Picked sites: per player, kept for the server's life (like mining veins).
--
-- Hooks for other scripts:
--   ServerStorage.AlchemyAdmin (BindableFunction): ("level", player, n) | ("grow", player, position)
--     -> ok, msg. Used by the F2 menu ([ElysiumAlchemy] in AdminServer).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CollectionService = game:GetService("CollectionService")

local Alchemy = ReplicatedStorage:WaitForChild("Alchemy")
local A = require(Alchemy:WaitForChild("AlchemyData"))
local F = A.Flowers
local CFG = A.CFG
local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime"))
local okB, Biomes = pcall(require, ReplicatedStorage:WaitForChild("GrassBiomes", 10))
if not okB then Biomes = nil end
local okS, SKILLS = pcall(require, ServerScriptService:WaitForChild("SkillService", 10))
if not okS then SKILLS = nil end
-- faction standing (lore system); optional: without it Amaria-touched blooms cost nothing
local REP = nil
task.spawn(function()
	local m = ServerScriptService:WaitForChild("ReputationService", 30)
	if m then
		local ok, r = pcall(require, m)
		if ok then REP = r end
	end
end)

local rng = Random.new()

local remote = Alchemy:FindFirstChild("AlchemyRemote") or Instance.new("RemoteFunction")
remote.Name = "AlchemyRemote"
remote.Parent = Alchemy

---------------------------------------------------------------------------
-- Ground
---------------------------------------------------------------------------
local map = workspace:WaitForChild("ElysiumMap", 30)
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local function isGround(inst)
	if CollectionService:HasTag(inst, "GrassGround") or inst:GetAttribute("GrassGround") then return true end
	local node = inst
	while node and node ~= workspace do
		if node:GetAttribute("NoGrass") or CollectionService:HasTag(node, "NoGrass") then return false end
		if map and (node.Parent == map) then return node.Name == "Ground" or node.Name == "Terrain" end
		node = node.Parent
	end
	return false
end

local function groundKind(inst)
	local k = inst:GetAttribute("Ground")
	if typeof(k) == "string" then return k end
	return "Grass" -- ground without a kind (older map pieces) counts as grass
end

local function characters()
	local list = {}
	for _, p in Players:GetPlayers() do
		if p.Character then table.insert(list, p.Character) end
	end
	return list
end

-- y, kind of the ground at x, z (nil when flowers cannot grow there)
local function groundAt(x, z)
	rayParams.FilterDescendantsInstances = characters()
	local hit = workspace:Raycast(Vector3.new(x, 4000, z), Vector3.new(0, -8000, 0), rayParams)
	if not hit or hit.Instance:IsA("Terrain") then return nil end
	if hit.Normal.Y < CFG.MaxSlope then return nil end
	if not isGround(hit.Instance) then return nil end
	local kind = groundKind(hit.Instance)
	if not CFG.Ground[kind] then return nil end
	return hit.Position.Y, kind
end

---------------------------------------------------------------------------
-- Sites
---------------------------------------------------------------------------
local cells = {} -- [key] = { sites }
local sites = {} -- [id] = site  { id, f, x, y, z, n, seed, admin }
local adminSeq = 0

local function chooseFlower(setName, roll, rare)
	local total = 0
	for _, id in ipairs(F.Order) do
		local f = F[id]
		local w = (f.rare == true) == (rare == true) and f.sets[setName]
		if w then total += w * f.weight end
	end
	if total <= 0 then return nil end
	-- roll is 0..1 across max(total, 1): weights that sum below 1 leave room for "no flower"
	local r = roll * math.max(total, 1)
	for _, id in ipairs(F.Order) do
		local f = F[id]
		local w = (f.rare == true) == (rare == true) and f.sets[setName]
		if w then
			r -= w * f.weight
			if r < 0 then return id end
		end
	end
	return nil
end

local function buildCell(cx, cz)
	local list = {}
	local C, S = CFG.Cell, CFG.Spacing
	local steps = math.floor(C / S)
	for i = 0, steps - 1 do
		for j = 0, steps - 1 do
			if #list >= CFG.MaxPerCell then break end
			local gx, gz = cx * steps + i, cz * steps + j
			if A.hash01(gx, gz, 11) < CFG.SiteChance then
				local x = cx * C + (i + A.hash01(gx, gz, 12)) * S
				local z = cz * C + (j + A.hash01(gx, gz, 13)) * S
				local y, kind = groundAt(x, z)
				if y then
					local setName = "Meadow"
					if Biomes then
						local mix = Biomes.sample(x, y, z, kind)
						local set = Biomes.pick(mix, A.hash01(gx, gz, 14))
						setName = set and set.Name or setName
					end
					local id = chooseFlower(setName, A.hash01(gx, gz, 15))
					if id then
						local seed = math.floor(A.hash01(gx, gz, 16) * 1e6)
						local n = CFG.Cluster.Min + math.floor(A.hash01(gx, gz, 17) * (CFG.Cluster.Max - CFG.Cluster.Min + 1))
						local site = { id = ("%d:%d:%d"):format(cx, cz, #list + 1), f = id, x = x, y = y, z = z, n = n, seed = seed }
						table.insert(list, site)
						sites[site.id] = site
					end
				end
			end
		end
	end
	-- the rare lore bloom of this cell, if it has one (shown only to players at its level)
	local R = CFG.Rare
	if A.hash01(cx, cz, 31) < R.CellChance then
		for t = 1, R.Tries do
			local x = cx * C + (0.1 + 0.8 * A.hash01(cx, cz, 40 + t)) * C
			local z = cz * C + (0.1 + 0.8 * A.hash01(cx, cz, 60 + t)) * C
			local y, kind = groundAt(x, z)
			if y then
				local setName = "Meadow"
				if Biomes then
					local mix = Biomes.sample(x, y, z, kind)
					local set = Biomes.pick(mix, A.hash01(cx, cz, 32))
					setName = set and set.Name or setName
				end
				-- the roll is spread over max(total, 1), so a biome where rare blooms are thin often has none
				local id = chooseFlower(setName, A.hash01(cx, cz, 33), true)
				if id then
					local f = F[id]
					local n = (f.vfx == "Step") and R.Prints
						or (R.Cluster.Min + math.floor(A.hash01(cx, cz, 34) * (R.Cluster.Max - R.Cluster.Min + 1)))
					local site = { id = ("%d:%d:r"):format(cx, cz), f = id, x = x, y = y, z = z, n = n,
						seed = math.floor(A.hash01(cx, cz, 35) * 1e6) }
					table.insert(list, site)
					sites[site.id] = site
				end
				break
			end
		end
	end
	return list
end

-- The forest part of the biome mix needs the server's tree index: wait for its first scan.
local indexReady = not (Biomes and Biomes.indexStats)
if Biomes and Biomes.start then
	pcall(Biomes.start)
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 60 do
			local ok, st = pcall(Biomes.indexStats)
			if not ok or type(st) ~= "table" or (st.scans or 1) >= 1 then break end
			task.wait(0.5)
		end
		indexReady = true
	end)
end

local function cell(cx, cz)
	local key = A.cellKey(cx, cz)
	local c = cells[key]
	if not c then
		c = buildCell(cx, cz)
		cells[key] = c
	end
	return c, key
end

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------
local picked = {} -- [userId] = { [siteId] = untilT }
local busyUntil = {} -- [player] = os.clock()
local buckets = {} -- [player] = { t, tokens }

local function now() return workspace:GetServerTimeNow() end

local function allow(player, cost)
	local b = buckets[player]
	local t = os.clock()
	if not b then
		b = { t = t, tokens = 20 }
		buckets[player] = b
	end
	b.tokens = math.min(20, b.tokens + (t - b.t) * 6)
	b.t = t
	if b.tokens < cost then return false end
	b.tokens -= cost
	return true
end

Players.PlayerRemoving:Connect(function(p)
	busyUntil[p] = nil
	buckets[p] = nil
end)

local function pickedOf(player)
	local p = picked[player.UserId]
	if not p then
		p = {}
		picked[player.UserId] = p
	end
	return p
end

local function levelOf(player)
	if SKILLS and SKILLS.level then
		local ok, lvl = pcall(SKILLS.level, player, CFG.Skill)
		if ok and type(lvl) == "number" then return lvl end
	end
	return tonumber(player:GetAttribute(CFG.Skill .. "Level")) or 1
end

local function give(player, id, n)
	local hook = ServerStorage:FindFirstChild("GiveItem")
	if not hook then return n end
	local ok, left = pcall(hook.Invoke, hook, player, id, n)
	return ok and (left or 0) or n
end

local function notify(player, text)
	if SKILLS and SKILLS.notify then pcall(SKILLS.notify, player, text) end
end

-- compact site rows for the client: { id, flower, x, y, z, n, seed }
local function rowsOf(list, player, lvl)
	local mine = pickedOf(player)
	local t = now()
	local rows, gone = {}, {}
	for _, s in ipairs(list) do
		local f = F[s.f]
		if f.rare and lvl < f.level then continue end -- a lore bloom does not exist for those below its level
		table.insert(rows, { s.id, s.f, s.x, s.y, s.z, s.n, s.seed, s.admin and true or nil })
		local untilT = mine[s.id]
		if untilT and untilT > t then gone[s.id] = untilT end
	end
	return rows, gone
end

local function cellsFor(player, keys)
	if type(keys) ~= "table" or #keys > 25 then return nil end
	if not indexReady then return { wait = true } end
	local lvl = levelOf(player)
	player:SetAttribute(CFG.Skill .. "Level", lvl) -- clients reload their cells when this changes (rare blooms)
	local out = {}
	for _, key in ipairs(keys) do
		if type(key) == "string" then
			local cx, cz = string.match(key, "^(%-?%d+):(%-?%d+)$")
			cx, cz = tonumber(cx), tonumber(cz)
			if cx and cz and math.abs(cx) < 4000 and math.abs(cz) < 4000 then
				local list = cell(cx, cz)
				local rows, gone = rowsOf(list, player, lvl)
				out[key] = { rows = rows, gone = gone }
			end
		end
	end
	return out
end

local function pick(player, siteId)
	if type(siteId) ~= "string" then return false, "?" end
	local site = sites[siteId]
	if not site then return false, "There is nothing to pick here." end
	local f = F[site.f]
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum and hum.Health > 0) then return false, "?" end
	if (root.Position - Vector3.new(site.x, site.y, site.z)).Magnitude > CFG.PickRange then return false, "Too far away." end
	if (busyUntil[player] or 0) > os.clock() then return false, nil end
	local mine = pickedOf(player)
	if (mine[site.id] or 0) > now() then return false, "Already picked. It will grow back." end
	if not site.admin and not A.isOpen(f, WorldTime.state()) then
		return false, f.when == "night" and (f.name .. " is closed until dusk.") or f.opens and (f.name .. " has closed. It opens again early next season.") or (f.name .. " does not grow this season.")
	end
	local lvl = levelOf(player)
	if lvl < f.level then return false, ("Needs Alchemy level %d."):format(f.level) end
	if f.vfx == "Unstill" and not site.admin and (player:GetAttribute("AlchemyUnstillUntil") or 0) < now() then
		return false, "It has already moved on. Lythania's rose shows itself only to those still growing."
	end
	local n, fine = A.yieldFor(f, lvl, rng)
	local left = give(player, site.f, n)
	local got = n - left
	if got <= 0 then return false, "Your pack is full." end
	busyUntil[player] = os.clock() + CFG.PickSeconds
	mine[site.id] = now() + f.regrow * CFG.Regrow.Mult
	local xp = f.xp * (got / n)
	if SKILLS and SKILLS.addXP then pcall(SKILLS.addXP, player, CFG.Skill, xp, "pick") end
	player:SetAttribute("AlchemyUnstillUntil", now() + CFG.Rare.UnstillSeconds) -- still growing: the Unstill Rose shows
	player:SetAttribute(CFG.Skill .. "Level", levelOf(player))
	local watched = false
	if f.inquisition and REP then
		watched = pcall(REP.add, player, "inquisition", -CFG.Rare.InquisitionCost)
	end
	-- everyone around sees the picker kneel (AlchemyClient reads this)
	char:SetAttribute("AlchemyPick", ("%s@%.2f"):format(site.f, now()))
	return true, { flower = site.f, n = got, fine = fine, xp = xp, untilT = mine[site.id], full = left > 0, watched = watched }
end

remote.OnServerInvoke = function(player, action, a)
	if action == "Cells" then
		if not allow(player, 1) then return nil end
		return cellsFor(player, a)
	elseif action == "Pick" then
		if not allow(player, 2) then return false, nil end
		return pick(player, a)
	end
	return nil
end

---------------------------------------------------------------------------
-- Admin hook (F2): set the Alchemy level, grow one site of every flower around a spot
---------------------------------------------------------------------------
local adminHook = ServerStorage:FindFirstChild("AlchemyAdmin") or Instance.new("BindableFunction")
adminHook.Name = "AlchemyAdmin"
adminHook.Parent = ServerStorage
adminHook.OnInvoke = function(op, player, arg)
	if op == "level" then
		local n = math.clamp(math.floor(tonumber(arg) or 1), 1, 99)
		if not (SKILLS and SKILLS.setXP and SKILLS.D) then return false, "Skills are not installed." end
		local ok = SKILLS.setXP(player, CFG.Skill, SKILLS.D.xpForLevel(CFG.Skill, n))
		if ok then player:SetAttribute(CFG.Skill .. "Level", n) end
		return ok, ok and ("Alchemy is level %d."):format(n) or "Could not set the level (no character loaded?)."
	elseif op == "grow" then
		if typeof(arg) ~= "Vector3" then return false, "No spot." end
		local count = 0
		for i, id in ipairs(F.Order) do
			local ang = (i - 1) / #F.Order * math.pi * 2
			local rad = F[id].rare and 24 or 14 -- the rare blooms in an outer ring
			local x, z = arg.X + math.cos(ang) * rad, arg.Z + math.sin(ang) * rad
			rayParams.FilterDescendantsInstances = characters()
			local hit = workspace:Raycast(Vector3.new(x, arg.Y + 40, z), Vector3.new(0, -120, 0), rayParams)
			if hit then
				adminSeq += 1
				local cx, cz = A.cellOf(x, z)
				local list = cell(cx, cz)
				local n = (F[id].vfx == "Step") and CFG.Rare.Prints or (F[id].rare and 2) or 4
				local site = { id = ("a%d"):format(adminSeq), f = id, x = x, y = hit.Position.Y, z = z, n = n, seed = adminSeq * 7919, admin = true }
				table.insert(list, site)
				sites[site.id] = site
				count += 1
			end
		end
		-- clients holding the cell refresh it
		remote:SetAttribute("Version", (remote:GetAttribute("Version") or 0) + 1)
		return true, ("%d flowers grow around you (every one open, any time)."):format(count)
	end
	return false, "Unknown."
end

-- the pick hook other systems may use (quests, tests)
local pickHook = ServerStorage:FindFirstChild("AlchemyPick") or Instance.new("BindableFunction")
pickHook.Name = "AlchemyPick"
pickHook.Parent = ServerStorage
pickHook.OnInvoke = function(player, siteId) return pick(player, siteId) end

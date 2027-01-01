--!native
--!optimize 2
-- GrassCover: how high the grass stands at a spot, and what that means for someone who hides in it or walks through it.
-- Put this ModuleScript in ReplicatedStorage, named "GrassCover". Owner: grass thread. Made for hunting, free for others.
-- The grass itself is drawn on every player's own screen. This works out the same grass from the same rules, so the server
-- can decide, and the answer does not depend on anyone's graphics quality. Where a lower quality draws fewer weeds, the
-- bramble still counts.
--
-- API (server or client)
--   Cover.at(position) -> spot                 one table per spot, read only: { Height (studs), Kind, Plant }
--                                              Kind = "Bare" | "Short" | "Tall" | "Fern" | "Bramble"; Plant = "Bracken", "Stand1" ... or nil
--   Cover.hide(position, bodyHeight) -> 0..0.9 how much of a body the grass hides: 5 = standing, 3 = crouched. Position = the feet.
--   Cover.noise(position) -> factor            how loud a step is there: see NOISE
--   Cover.soil(position) -> point, normal      where a print can be left, or nil on stone, floors and roads (one ray, not remembered)
--   Cover.ready() -> bool                      false in the first seconds of a server, while it still looks for the roads and woods:
--                                              answers are good by then too, only the edges of paths and woods may still shift
-- Spots are 1.5 studs wide and remembered; asking again costs next to nothing.
-- It does not know what a player burnt, cut or trod down a moment ago.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Meadow = require(ReplicatedStorage:WaitForChild("GrassMeadow"))
local Biomes = require(ReplicatedStorage:WaitForChild("GrassBiomes"))
local MESH = Meadow.mesh
local floor, clamp = math.floor, math.clamp

local Cover = {}

local CFG = {
	Cell = 1.5, -- studs
	Keep = 6000, KeepTiles = 400, -- spots and tiles of weeds remembered
	Above = 3, Below = 8, -- studs over and under the asked position in which the ground is looked for
	Steep = 0.72, -- the same limit as GrassSystem
	Short = 0.3, Tall = 1.7, -- studs: below Short it is bare, from Tall up it is tall
	Blade = 1.75, -- studs of an average clump at height 1 (GrassSystem, Cover.growMeadow)
	Trodden = 0.4, -- pressed grass of a camp
	BudgetMs = 1, -- most milliseconds a frame spends looking for roads when the server starts
}
Cover.CFG = CFG
-- PROPOSALS, to be tuned with hunting. A body is hidden from Floor studs up; Share = how much of it that much grass hides.
local HIDE = { Floor = 0.5, Share = 1.25, Most = 0.9 }
local NOISE = { Bare = 0.85, Short = 1, Tall = 1.15, Fern = 1.3, Bramble = 2 }
Cover.HIDE, Cover.NOISE = HIDE, NOISE

local BARE = table.freeze({ Height = 0, Kind = "Bare" })

---------------------------------------------------------------------------
-- The ground: the same rules as groundAt in GrassSystem (a test holds the two together)
---------------------------------------------------------------------------
local KINDS = { Grass = true, Earth = true, Ash = true, Sand = true }
local GREENS = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true }
local BUILT = {}
for _, name in { "Brick", "Cobblestone", "Concrete", "WoodPlanks", "Wood", "Slate", "Marble", "Granite",
	"Pebble", "Metal", "CorrodedMetal", "DiamondPlate", "Glass", "Fabric", "Pavement", "Asphalt", "Basalt",
	"Limestone", "Sandstone", "Sand", "Rock", "Salt", "Ice", "Glacier", "Snow", "ClayRoofTiles",
	"RoofShingles", "CeramicTiles", "Plaster", "Carpet", "Leather", "Cardboard", "Rubber", "Foil", "Neon" } do
	local ok, material = pcall(function() return (Enum.Material :: any)[name] end)
	if ok and material then BUILT[material] = true end
end

-- What a part is, read once: false = nothing grows on it, "Bank" / "Trodden" = ask further, "Grass", "Earth" ..., "" = green without a label
local partKind = setmetatable({}, { __mode = "k" })
local function colourKind(inst, y)
	local h, s, v = inst.Color:ToHSV()
	h *= 360
	local painted = inst.Material == Enum.Material.Plaster
	if s <= 0.12 or h > 170 or v < 0.16 then return false end
	if h >= (if painted then 60 else 48) and (v >= 0.33 or h >= 60) then return "" end
	local node, mine = inst.Parent, false
	for _ = 1, 4 do
		if not node or node == workspace then break end
		if node.Name == "NewLandGround" then mine = true break end
		node = node.Parent
	end
	if not mine or h < 20 or v < 0.33 - (if painted then 0.05 else 0) or y < 0.3 then return false end
	return if v >= 0.58 then "Sand" else "Earth"
end
local function readKind(inst, y)
	if inst.Transparency > 0.5 then return false end
	local label = inst:GetAttribute("Ground")
	local folder, tagged, node = false, false, inst
	local map = workspace:FindFirstChild("ElysiumMap")
	while node and node ~= workspace do
		if node:GetAttribute("NoGrass") or CollectionService:HasTag(node, "NoGrass") then return false end
		if node.Parent == map and (node.Name == "Ground" or node.Name == "Terrain") then folder = true end
		if node:GetAttribute("GrassGround") or CollectionService:HasTag(node, "GrassGround") then tagged = true end
		if node.Name == "Common" and node:IsA("BasePart") and node.Material == Enum.Material.Grass then tagged = true end
		node = node.Parent
	end
	if label == "Trodden" then return "Trodden" end
	if not (folder or tagged) then return false end
	if label == "Bank" then return "Bank" end
	if BUILT[inst.Material] and inst.Material ~= Enum.Material.Plaster then return false end
	if type(label) == "string" then return if KINDS[label] then label else false end
	if GREENS[inst.Material] then return "" end
	return colourKind(inst, y)
end

local Use = nil -- GrassGround, where it is installed: how far down a bank the meadow comes
do
	local m = ReplicatedStorage:FindFirstChild("GrassGround")
	if m then
		local ok, mod = pcall(require, m)
		if ok then Use = mod end
	end
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
params.RespectCanCollide = true -- leaves and crowns do not hide the ground
-- Trees are one mesh each and a ray stops at the block round the crown: their folders are left out (as GrassSystem does).
local woods, woodsAt = {}, -math.huge
local WOODS = { MeadowLife = true, Wood = true, Forests = true }
local function findWoods(now)
	woodsAt = now + 20
	local map = workspace:FindFirstChild("ElysiumMap")
	table.clear(woods)
	for _, f in if map then map:GetChildren() else {} do
		if WOODS[f.Name] then
			table.insert(woods, f)
		elseif f:IsA("Folder") or f:IsA("Model") then
			for name in WOODS do
				local w = f:FindFirstChild(name)
				if w and not w:IsA("BasePart") then table.insert(woods, w) end
			end
		end
	end
end

local filterAt = -math.huge
local function groundAt(x, y, z, soil) -- soil: a print is asked for, so the bare part of a bank counts too
	local now = os.clock()
	if now > woodsAt then findWoods(now) end
	if now > filterAt then
		filterAt = now + 1
		local out = table.clone(woods)
		for _, player in Players:GetPlayers() do
			if player.Character then table.insert(out, player.Character) end
		end
		params.FilterDescendantsInstances = out
	end
	local from = y + CFG.Above
	for _ = 1, 4 do
		local hit = workspace:Raycast(Vector3.new(x, from, z), Vector3.new(0, y - CFG.Below - from, 0), params)
		if not hit then return nil end
		local inst = hit.Instance
		if inst:IsA("Terrain") then
			if hit.Normal.Y < CFG.Steep or not GREENS[hit.Material] then return nil end
			return hit.Position, "", hit.Normal
		end
		if inst.Anchored then
			if hit.Normal.Y < CFG.Steep then return nil end
			local kind = partKind[inst]
			if kind == nil then
				kind = readKind(inst, hit.Position.Y)
				partKind[inst] = kind
			end
			if not kind then return nil end
			if kind == "Bank" then
				if not soil and not (Use and Use.meadow(inst, hit.Position)) then return nil end
				kind = "Grass"
			end
			return hit.Position, kind, hit.Normal
		end
		from = hit.Position.Y - 0.05 -- an animal, a cart, something dropped: look under it
	end
	return nil
end

---------------------------------------------------------------------------
-- The grass of a spot
---------------------------------------------------------------------------
local spots, spotCount = {}, 0
local tiles, tileCount = {}, 0
local function forget()
	table.clear(spots)
	table.clear(tiles)
	spotCount, tileCount = 0, 0
end
Cover.forget = forget

local function plantsOf(cx, cz)
	local k = cx * 131072 + cz
	local list = tiles[k]
	if not list then
		if tileCount >= CFG.KeepTiles then table.clear(tiles) tileCount = 0 end
		list = Meadow.plants(cx, cz)
		tiles[k] = list
		tileCount += 1
	end
	return list
end

local WEED = { Bramble = "Bramble", Bracken = "Fern" }
local THIN = { Parsley = true, Mullein = true, Poppy = true, Thistle = true, Dandelion = true } -- a single stalk hides nobody
local function work(x, y, z)
	local pos, ground = groundAt(x, y, z)
	if not pos then return BARE end
	if ground == "Trodden" then return { Height = CFG.Trodden, Kind = "Short" } end
	if ground == "" then ground = nil end
	local s = Meadow.spot(x, pos.Y, z, ground)
	local grown, share = Meadow.grows(x, z, s.density)
	local height = if grown then CFG.Blade * s.height * share else 0
	local kind, plant = nil, nil
	-- the weeds and tall patches whose leaves reach this spot, also from the next tile
	local size = Meadow.CFG.Tile
	for cx = (x - 3) // size, (x + 3) // size do
		for cz = (z - 3) // size, (z + 3) // size do
			for _, p in plantsOf(cx, cz) do
				local dx, dz = x - p.x, z - p.z
				local d2 = dx * dx + dz * dz
				if d2 > 9 or THIN[p.kind] then continue end
				local mesh = MESH[p.kind]
				local reach = math.max(mesh.W * p.size * 0.4, 0.75)
				if d2 > reach * reach then continue end
				local at = Meadow.spot(p.x, pos.Y, p.z, ground)
				if not Meadow.plantGrows(p, at) then continue end
				local h = mesh.H * p.size * clamp(at.height, 0.7, 1.15)
				-- thorns and fern are felt underfoot whatever stands over them
				if WEED[p.kind] and kind ~= "Bramble" then kind, plant = WEED[p.kind], p.kind end
				if h > height then
					height = h
					if not kind then plant = p.kind end
				end
			end
		end
	end
	if not kind then
		kind = if height >= CFG.Tall then "Tall" elseif height >= CFG.Short then "Short" else "Bare"
	end
	return { Height = height, Kind = kind, Plant = plant }
end

local started = false
function Cover.at(position)
	if not started then Cover.start() end
	local c = CFG.Cell
	local i, j, k = position.X // c, position.Z // c, position.Y // 6
	if i ~= i or j ~= j or k ~= k then return BARE end
	local row = spots[i]
	if not row then
		row = {}
		spots[i] = row
	end
	local key = j * 1024 + k
	local spot = row[key]
	if not spot then
		if spotCount >= CFG.Keep then
			table.clear(spots)
			spotCount, row = 0, {}
			spots[i] = row
		end
		spot = work((i + 0.5) * c, position.Y, (j + 0.5) * c)
		row[key] = spot
		spotCount += 1
	end
	return spot
end

function Cover.hide(position, bodyHeight)
	local h = Cover.at(position).Height - HIDE.Floor
	return clamp(h / math.max((bodyHeight or 5) - HIDE.Floor, 1) * HIDE.Share, 0, HIDE.Most)
end

-- The ground a foot can sink into: the point and its slope, or nil (stone, floors, roads, nothing there).
function Cover.soil(position)
	local pos, kind, normal = groundAt(position.X, position.Y, position.Z, true)
	if pos then return pos, normal, kind end
	return nil
end

function Cover.noise(position)
	return NOISE[Cover.at(position).Kind]
end

---------------------------------------------------------------------------
-- The server's own look at the map: where the roads, the paths and the woods are. On a client GrassSystem has done it.
---------------------------------------------------------------------------
-- The same rule as Cover.way in GrassSystem.
local function way(d)
	local reach
	if d.Name == "NoGrass" then
		reach = 4
	elseif d.Name == "Walk" then
		local at = d.Parent
		at = at and at.Parent
		at = at and at.Parent
		if at and at.Name == "Roads" then reach = 12 end
	end
	if not reach then return end
	local cf, size = d.CFrame, d.Size
	local along, long, wide = cf.RightVector, size.X, size.Z
	if wide > long then along, long, wide = cf.LookVector, size.Z, size.X end
	local flat = math.max(math.sqrt(along.X * along.X + along.Z * along.Z), 1e-3)
	Meadow.addWay(cf.X, cf.Z, along.X / flat, along.Z / flat, long / 2, wide / 2, reach)
end

local walked, scansSeen = not RunService:IsServer(), 0
function Cover.ready()
	return walked and (not RunService:IsServer() or Biomes.indexStats().scans > 0)
end
function Cover.start()
	if started then return end
	started = true
	if not RunService:IsServer() then return end -- there GrassSystem feeds the same GrassMeadow
	local floor, parts = ReplicatedStorage:FindFirstChild("GrassWoodFloor"), ReplicatedStorage:FindFirstChild("GrassMeadowParts")
	if floor and parts and Meadow.hasFloor and Meadow.hasFloor(parts) then Meadow.Floor = require(floor) end -- the grass of the five woods
	Biomes.start()
	local map = workspace:FindFirstChild("ElysiumMap")
	local queue = { map }
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local stopAt = os.clock() + CFG.BudgetMs / 1000
		while #queue > 0 and os.clock() < stopAt do
			local at = table.remove(queue)
			for _, d in at:GetChildren() do
				if d.ClassName == "Part" then
					way(d)
				elseif d:IsA("Folder") or d:IsA("Model") then
					table.insert(queue, d)
				end
			end
		end
		if #queue == 0 and not walked then
			walked = true
			forget()
		end
		local seen = Biomes.indexStats().scans
		if seen ~= scansSeen then
			scansSeen = seen
			forget()
		end
		if walked and scansSeen > 0 then conn:Disconnect() end
	end)
end

return Cover

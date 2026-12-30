--!native
--!optimize 2
-- Elysium: Ringbearers — which grass grows where (biome grass sets and how they blend)
-- ModuleScript in ReplicatedStorage, named "GrassBiomes". Used by GrassSystem (client only).
--
-- Every spot of the world gets a MIX of grass sets, worked out from smooth fields:
--   * regions: the remade map's ground palettes (same centres, radii and noise as the map builder's
--     BIOMES table, so the grass changes where the ground colour changes);
--   * height: upland grass from ~200 studs up, alpine cushions from ~600 up;
--   * forests: how many trees stand around (an index of the map's trees, built on the client);
--   * rivers: distance to the nearest river bank (GrassField, generated from the height plan);
--   * the ground facet's kind (its "Ground" attribute): Ash grows ash grass, Sand only sparse dune tufts.
-- Colour, height and density follow the mix continuously; each blade then draws ONE set from the mix by
-- a random roll (its kind of sprig and its flowers). Near a border the two sets' plants stand mixed,
-- thinning out over a wide band, so biomes melt into each other instead of meeting at a line.
-- Meadow is the original grass (GrassSystem's own lush / dry / clover rules) and fills wherever no
-- other set claims the ground.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local IS_SERVER = RunService:IsServer()

local Biomes = {}

local noise, sqrt, clamp, floor, max, min = math.noise, math.sqrt, math.clamp, math.floor, math.max, math.min
local function ss(a, b, v)
	local q = clamp((v - a) / (b - a), 0, 1)
	return q * q * (3 - 2 * q)
end
local rgb = Color3.fromRGB

local CFG = {
	-- Kinds a set may ask for, and the sprig kind drawn instead while that kind's meshes are not installed.
	Fallback = { Reed = "Tall", Tuft = "Grass", Fern = "Clover", Cushion = "Clover" },
	-- Region borders: the map's own blend (distance / radius, 0.55 -> 1.05) plus this much extra noise,
	-- so grass borders wander a little further than the ground colour does.
	RegionNoise = { Scale = 1 / 900, Amount = 0.18, Fine = 1 / 260, FineAmount = 0.06 },
	Upland = { From = 170, To = 330, Wobble = 60 }, -- studs above sea level (a wide band: the climb changes the grass slowly)
	Alpine = { From = 520, To = 780, Wobble = 80 },
	Forest = { Cell = 48, Full = 1.2, Reach = 2 }, -- trees per cell (averaged over the cells around a spot) that count as deep forest; Reach 2 = a ~200 stud fade at a forest edge. The map's groves hold about one tree per cell (measured Dec 17), so 4 never read as forest.
	Bank = { Near = 6, Far = 34, Bucket = 256 }, -- reed band past the water's half width; segment bucket size
	EarthDensity = 0.85, -- bare-earth facets grow this share of the grass (close to 1, so facet edges do not show as gaps)
	-- Seamless ground: a blade's base colour is pulled from its facet's own colour towards the smooth biome
	-- colour field, so neighbouring facets (grass / earth / ash) do not show as hard-edged patches.
	-- Pull by the facet's Ground kind; Grass is kept light so the approved meadow look stays.
	BasePull = { Grass = 0.25, Earth = 0.86, Ash = 0.86, Sand = 0.9 },
	TreeFolders = { "ForestPilot", "Forest", "Nature", "Trees", "Woods" }, -- under workspace.ElysiumMap
	WoodFolders = { "Wood", "Forests" }, -- the same under any child of ElysiumMap: there one mesh is a whole tree
	WholeTree = 14, -- studs a mesh in those is at least high to count as a tree
	TreeTag = "WindTree",
	IndexBudget = 0.25, -- ms per frame the tree index may spend
	StartBudget = 1.5, -- ms per frame for the first StartTime seconds (index the forests before grass grows)
	StartTime = 8,
	Rescan = 3, -- seconds between tree index rebuilds (trees stream in and out around the player)
	-- Within a biome: plants of one kind gather in clumps (patch noise shifts the kind roll), flowers grow
	-- in drifts, and the blades wander between the set's tint and a second, lighter and drier one.
	Clump = { Scale = 1 / 9, Shift = 0.32 }, -- studs-scale of a clump; how far it shifts the kind roll
	Drift = { Scale = 1 / 22, From = -0.15, To = 0.4, Low = 0.2, High = 2.1 }, -- flower drift noise -> chance factor
	TintVary = { Scale = 1 / 38, Hue = 0.03, Sat = 0.85, Val = 1.12 }, -- second tint: hue shift, saturation and value factors
}
Biomes.CFG = CFG

-- Grass sets. Ground = the grass colour of the map's own ground there (the smooth base field that bare and
-- off-colour facets are pulled to, so facet edges do not show); Tint = colour the blades lean towards (TintK = how far); Density = share of attempts that
-- grow; Height = size factor; Kinds = share of each sprig kind (nil = the original meadow rules);
-- Flowers = { chance, colours }; Straw = how far seed stalks and tufts ripen.
local SETS = {
	-- Meadow: TintK 0, its blades keep the original colours
	Meadow = { Ground = rgb(117, 133, 90), Tint = rgb(117, 133, 90), TintK = 0, Density = 1, Height = 1, Kinds = nil, Flowers = nil },
	Lush = { Ground = rgb(111, 143, 88), -- Valley of Amaria
		Tint = rgb(92, 150, 66), TintK = 0.22, Density = 1, Height = 1.18,
		Kinds = { Grass = 0.5, Tall = 0.36, Clover = 0.14 },
		Flowers = { 0.075, { rgb(246, 232, 120), rgb(250, 250, 244), rgb(236, 120, 150), rgb(130, 170, 240), rgb(250, 170, 90) } },
	},
	Causse = { Ground = rgb(141, 143, 92), -- Vessina's dry limestone country
		Tint = rgb(168, 160, 96), TintK = 0.34, Density = 0.82, Height = 0.86, Straw = 0.5,
		Kinds = { Grass = 0.45, Tuft = 0.34, Tall = 0.16, Clover = 0.05 },
		Flowers = { 0.05, { rgb(176, 128, 196), rgb(240, 212, 92), rgb(248, 246, 236) } }, -- thyme, rockrose, chamomile
	},
	Coast = { Ground = rgb(110, 132, 104), -- Beleth west coast, StormWall, Bound Isle: short, cool, wind-combed turf
		Tint = rgb(92, 132, 108), TintK = 0.3, Density = 0.92, Height = 0.76,
		Kinds = { Grass = 0.7, Tuft = 0.14, Clover = 0.16 },
		Flowers = { 0.045, { rgb(236, 160, 190), rgb(248, 248, 242) } }, -- sea pink, sea campion
	},
	Heath = { Ground = rgb(127, 138, 102), -- Siren's End
		Tint = rgb(120, 124, 88), TintK = 0.3, Density = 0.86, Height = 0.8,
		Kinds = { Cushion = 0.38, Tuft = 0.3, Grass = 0.32 },
		Flowers = { 0.13, { rgb(176, 110, 172), rgb(150, 94, 160), rgb(198, 140, 196) } }, -- heather
	},
	Ash = { Ground = rgb(154, 148, 132), -- Sunless Wastes: sparse silvered tufts
		Tint = rgb(148, 144, 126), TintK = 0.55, Density = 0.3, Height = 0.72, Straw = 0.2,
		Kinds = { Tuft = 0.72, Grass = 0.28 },
		Flowers = { 0.008, { rgb(226, 224, 214) } },
	},
	Marsh = { Ground = rgb(95, 117, 96), -- Kairos
		Tint = rgb(76, 110, 82), TintK = 0.34, Density = 1, Height = 1.12,
		Kinds = { Reed = 0.32, Grass = 0.48, Tall = 0.2 },
		Flowers = { 0.03, { rgb(238, 206, 70), rgb(246, 246, 236) } }, -- yellow flag iris, meadowsweet
	},
	Upland = { Ground = rgb(138, 140, 92),
		Tint = rgb(148, 148, 92), TintK = 0.28, Density = 0.86, Height = 0.86, Straw = 0.35,
		Kinds = { Grass = 0.46, Tuft = 0.34, Cushion = 0.2 },
		Flowers = { 0.04, { rgb(246, 232, 120), rgb(250, 250, 244), rgb(196, 140, 230) } },
	},
	Alpine = { Ground = rgb(124, 138, 96),
		Tint = rgb(108, 130, 90), TintK = 0.3, Density = 0.5, Height = 0.56,
		Kinds = { Cushion = 0.6, Tuft = 0.25, Grass = 0.15 },
		Flowers = { 0.09, { rgb(246, 246, 240), rgb(86, 116, 222), rgb(244, 220, 96) } }, -- edelweiss, gentian, globeflower
	},
	Forest = { Ground = rgb(92, 112, 76), -- forest floor: ferns and shade grass, thinner under the crowns
		Tint = rgb(66, 110, 66), TintK = 0.4, Density = 0.66, Height = 1,
		Kinds = { Fern = 0.4, Grass = 0.42, Clover = 0.18 },
		Flowers = { 0.03, { rgb(118, 128, 222), rgb(246, 246, 240) } }, -- bluebell, wood anemone
	},
	Bank = { Ground = rgb(111, 127, 86), -- along rivers
		Tint = rgb(82, 124, 78), TintK = 0.3, Density = 1, Height = 1.18,
		Kinds = { Reed = 0.4, Tall = 0.15, Grass = 0.45 },
		Flowers = { 0.04, { rgb(238, 206, 70), rgb(204, 160, 222) } }, -- iris, purple loosestrife
	},
	Dune = { Ground = rgb(181, 169, 142), -- sparse marram on coastal sand
		Tint = rgb(172, 168, 118), TintK = 0.55, Density = 0.15, Height = 1, Straw = 0.3,
		Kinds = { Tuft = 1 },
		Flowers = nil,
	},
}
Biomes.Sets = SETS

-- The map's regions (Elysium Remake ground builder, lowpoly-build BIOMES; world studs), their set, and the
-- map's own two grass colours there (g, g2), so the grass can rebuild the exact colour the map paints.
local hx = Color3.fromHex
local REGIONS = {
	{ x = -6213, z = 1651, r = 2720, set = "Causse", g = hx("8D8F5C"), g2 = hx("82855A") }, -- Vessina causse
	{ x = -12480, z = -6400, r = 3680, set = "Coast", g = hx("6E8468"), g2 = hx("617A60") }, -- Beleth west coast
	{ x = -17223, z = -4866, r = 2080, set = "Coast", g = hx("6A7D6A"), g2 = hx("5E7262") }, -- StormWall isle
	{ x = -14746, z = 6724, r = 2080, set = "Coast", g = hx("708660"), g2 = hx("647A56") }, -- Bound Isle
	{ x = -11993, z = 10174, r = 4160, set = "Lush", g = hx("6F8F58"), g2 = hx("62824F") }, -- Valley of Amaria
	{ x = 1534, z = 6458, r = 2080, set = "Lush", g = hx("7E9060"), g2 = hx("718457") }, -- Arrendell valley
	{ x = 4090, z = -3450, r = 2080, set = "Heath", g = hx("7F8A66"), g2 = hx("737E5E") }, -- Siren's End heath
	{ x = 6560, z = 9760, r = 3680, set = "Ash", g = hx("9A9484"), g2 = hx("8C8678") }, -- Sunless Wastes
	{ x = 11954, z = 8022, r = 2400, set = "Marsh", g = hx("5F7560"), g2 = hx("546B5A") }, -- Kairos marsh
}
-- the map builder's default grass and upland colours (lowpoly-build CFG.colors)
local MAP_GRASS, MAP_GRASS2, MAP_UPLAND = hx("75855A"), hx("67774F"), hx("8A8C5C")
Biomes.Regions = REGIONS

-- Set index order (weights are kept in a flat array in this order).
local ORDER = { "Meadow", "Lush", "Causse", "Coast", "Heath", "Ash", "Marsh", "Upland", "Alpine", "Forest", "Bank", "Dune" }
local INDEX = {}
local KIND_ORDER = { "Grass", "Tall", "Clover", "Reed", "Tuft", "Fern", "Cushion" }
for i, name in ORDER do
	INDEX[name] = i
	local set = SETS[name]
	set.Name = name
	-- kind shares as a fixed-order list, so every client draws the same kinds
	if set.Kinds then
		local list = {}
		for _, kind in KIND_ORDER do
			local share = set.Kinds[kind]
			if share then table.insert(list, { kind, share }) end
		end
		set.KindList = list
	end
end
local NSETS = #ORDER
for _, name in { "Alpine", "Forest", "Bank", "Dune" } do SETS[name].Layer = true end
-- each set's second tint (lighter, a little drier), for the colour wander inside a biome
for _, set in SETS do
	if set.Tint then
		local h, sat, v = set.Tint:ToHSV()
		local TV = CFG.TintVary
		set.Tint2 = Color3.fromHSV((h - TV.Hue) % 1, math.clamp(sat * TV.Sat, 0, 1), math.clamp(v * TV.Val, 0, 1))
	end
end
for _, r in REGIONS do r.i = INDEX[r.set] end
local I_MEADOW, I_UPLAND, I_ALPINE, I_FOREST, I_BANK, I_DUNE, I_ASH =
	INDEX.Meadow, INDEX.Upland, INDEX.Alpine, INDEX.Forest, INDEX.Bank, INDEX.Dune, INDEX.Ash

---------------------------------------------------------------------------
-- Rivers (GrassField), bucketed so a spot only looks at the segments near it
---------------------------------------------------------------------------
local buckets = {} -- [key] = { segment, ... }; segment = { x1, z1, x2, z2, hw }
local function bkey(bx, bz) return bx * 65536 + bz end
do
	local ok, field = pcall(function()
		local m = script.Parent:FindFirstChild("GrassField") or ReplicatedStorage:FindFirstChild("GrassField")
		return m and require(m)
	end)
	if ok and field then
		local B, reach = CFG.Bank.Bucket, CFG.Bank.Far
		for _, river in field.Rivers do
			local p, hw = river.pts, river.hw
			for i = 1, #p - 3, 2 do
				local s = { p[i], p[i + 1], p[i + 2], p[i + 3], hw }
				local pad = hw + reach
				for bx = floor((min(s[1], s[3]) - pad) / B), floor((max(s[1], s[3]) + pad) / B) do
					for bz = floor((min(s[2], s[4]) - pad) / B), floor((max(s[2], s[4]) + pad) / B) do
						local k = bkey(bx, bz)
						local list = buckets[k]
						if not list then
							list = {}
							buckets[k] = list
						end
						table.insert(list, s)
					end
				end
			end
		end
	end
end

-- 0..1: how much of a riverbank this spot is (1 right at the water's edge).
local function bankAt(x, z)
	local list = buckets[bkey(floor(x / CFG.Bank.Bucket), floor(z / CFG.Bank.Bucket))]
	if not list then return 0 end
	local best = 0
	for _, s in list do
		local dx, dz = s[3] - s[1], s[4] - s[2]
		local t = clamp(((x - s[1]) * dx + (z - s[2]) * dz) / (dx * dx + dz * dz + 1e-6), 0, 1)
		local ex, ez = x - s[1] - dx * t, z - s[2] - dz * t
		local beyond = sqrt(ex * ex + ez * ez) - s[5]
		local w = 1 - ss(CFG.Bank.Near, CFG.Bank.Far, beyond)
		if w > best then best = w end
	end
	return best
end

---------------------------------------------------------------------------
-- Forest index: tree counts per cell, rebuilt every few seconds from the trees the client holds now.
-- The world streams: trees near the player stream in and far ones stream out, and a tree model can
-- arrive before its parts. An index kept up by add events alone drifts away from the trees around the
-- player (measured Dec 17: 157 trees around the player, the old index read 0 forest there), so the
-- whole index is rebuilt from scratch in the background, inside a small per-frame budget, and swapped
-- in when the scan is done.
---------------------------------------------------------------------------
local treeCells = {} -- [key] = weight (the finished index that forestAt reads)
local building = {} -- the index being scanned
local seen = {} -- instances already counted in this scan
local whole = {} -- [folder] = true: what lies in it are whole trees
local scan, sHead = {}, 1
local tagged, taggedAt = {}, {} -- WindTree instances the client holds (array + index), kept by tag signals
local conns = {}
local indexConn
local startedAt, scanDoneAt = 0, -math.huge
local stats = { cells = 0, trees = 0, scans = 0 }

local function cellKey(cx, cz) return cx * 131072 + cz end

local function addTree(pos, w)
	local C = CFG.Forest.Cell
	local k = cellKey(floor(pos.X / C), floor(pos.Z / C))
	building[k] = (building[k] or 0) + w
end

local function addTagged(inst)
	if taggedAt[inst] then return end
	table.insert(tagged, inst)
	taggedAt[inst] = #tagged
end

local function removeTagged(inst)
	local i = taggedAt[inst]
	if not i then return end
	local last = tagged[#tagged]
	tagged[i] = last
	taggedAt[last] = i
	tagged[#tagged] = nil
	taggedAt[inst] = nil
end

-- Where a tree model stands, or nil while none of its parts has streamed in. A streamed-out model is
-- still in the tree with no parts, and its pivot then reads near the world origin (measured Dec 17:
-- the index put a forest on the open field at 0, 0), so only parts the client holds are trusted.
local function treeSpot(model)
	local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	return part and part.Position
end

local function visit(inst)
	if seen[inst] or not inst.Parent then return end
	seen[inst] = true
	if inst:IsA("Model") and (CollectionService:HasTag(inst, CFG.TreeTag) or (inst.PrimaryPart ~= nil and inst.Name ~= "Chunk")) then
		local pos = treeSpot(inst)
		if pos then addTree(pos, 1) end
	elseif whole[inst.Parent] and inst:IsA("BasePart") then
		if inst.Size.Y >= CFG.WholeTree then addTree(inst.Position, 1) end
	elseif inst:IsA("BasePart") then
		addTree(inst.Position, 0.35) -- a loose part of a tree (trunk, crown): a few make one tree
	elseif inst:IsA("Folder") or inst:IsA("Model") then
		if whole[inst.Parent] then whole[inst] = true end
		for _, child in inst:GetChildren() do table.insert(scan, child) end
	end
end

local function beginScan()
	table.clear(scan)
	sHead = 1
	table.clear(seen)
	table.clear(whole)
	building = {}
	local map = workspace:FindFirstChild("ElysiumMap")
	if map then
		for _, name in CFG.TreeFolders do
			local f = map:FindFirstChild(name)
			if f then table.insert(scan, f) end
		end
		for _, child in map:GetChildren() do
			for _, name in CFG.WoodFolders do
				local f = if child.Name == name then child else child:FindFirstChild(name)
				if f and not f:IsA("BasePart") then
					whole[f] = true
					table.insert(scan, f)
				end
			end
		end
	end
	table.move(tagged, 1, #tagged, #scan + 1, scan)
end

local function finishScan()
	treeCells = building
	local cells, trees = 0, 0
	for _, v in treeCells do
		cells += 1
		trees += v
	end
	stats.cells, stats.trees, stats.scans = cells, trees, stats.scans + 1
	table.clear(scan)
	sHead = 1
	table.clear(seen)
	scanDoneAt = os.clock()
end

local function indexStep()
	local now = os.clock()
	if sHead > #scan then
		-- the server holds the whole map (nothing streams there): one scan is enough
		if now - scanDoneAt < (if IS_SERVER then math.huge else CFG.Rescan) then return end
		beginScan()
	end
	local stopAt = now + (if now < startedAt + CFG.StartTime then CFG.StartBudget else CFG.IndexBudget) / 1000
	while sHead <= #scan and os.clock() < stopAt do
		local inst = scan[sHead]
		scan[sHead] = nil
		sHead += 1
		visit(inst)
	end
	if sHead > #scan then finishScan() end
end

function Biomes.start()
	if indexConn then return end
	startedAt, scanDoneAt = os.clock(), -math.huge
	for _, t in CollectionService:GetTagged(CFG.TreeTag) do addTagged(t) end
	table.insert(conns, CollectionService:GetInstanceAddedSignal(CFG.TreeTag):Connect(addTagged))
	table.insert(conns, CollectionService:GetInstanceRemovedSignal(CFG.TreeTag):Connect(removeTagged))
	indexConn = RunService.Heartbeat:Connect(indexStep)
end

function Biomes.stop()
	if indexConn then indexConn:Disconnect() end
	indexConn = nil
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	table.clear(scan)
	sHead = 1
	table.clear(seen)
	table.clear(tagged)
	table.clear(taggedAt)
	treeCells, building = {}, {}
end

-- 0..1 forest depth at a spot: trees in the cells around it, eased so a lone tree does little.
local function forestAt(x, z)
	local C, R = CFG.Forest.Cell, CFG.Forest.Reach
	local fx, fz = x / C - 0.5, z / C - 0.5
	local cx, cz = floor(fx), floor(fz)
	local tx, tz = fx - cx, fz - cz
	local sum, wsum = 0, 0
	for i = -R, R + 1 do
		local wx = if i < 0 then 1 - tx elseif i > R then tx else 1
		for j = -R, R + 1 do
			local wz = if j < 0 then 1 - tz elseif j > R then tz else 1
			local w = wx * wz
			sum += (treeCells[cellKey(cx + i, cz + j)] or 0) * w
			wsum += w
		end
	end
	return ss(0.15, 1, sum / wsum / CFG.Forest.Full)
end

---------------------------------------------------------------------------
-- Sampling
---------------------------------------------------------------------------
-- The mix at a spot is written into a reused table (no garbage per blade):
--   mix.w[i]   weight of set ORDER[i] (sum 1)
--   mix.density, mix.height, mix.tint (Color3 or nil), mix.tintK
local mix = { w = table.create(NSETS, 0), density = 1, height = 1, tint = nil, tintK = 0, base = nil, basePull = 0, clump = 0, drift = 1 }

local function blendIn(w, i, layer)
	if layer <= 0 then return end
	local keep = 1 - layer
	for k = 1, NSETS do w[k] *= keep end
	w[i] += layer
end

-- groundKind: the facet's Ground attribute ("Grass", "Earth", "Ash", "Sand", ...) or nil.
function Biomes.sample(x, y, z, groundKind)
	local w = mix.w
	for k = 1, NSETS do w[k] = 0 end
	-- regions (the map's own distance blend, with a little extra wander)
	local RN = CFG.RegionNoise
	local wander = noise(x * RN.Scale, z * RN.Scale, 31.7) * RN.Amount + noise(x * RN.Fine, z * RN.Fine, 47.3) * RN.FineAmount
	local claimed = 0
	-- the map's grass colour here, rebuilt with the map builder's own formula (same noise, same blend), so
	-- bare and off-colour facets are pulled to exactly what the grass facets around them are painted
	local mapWander = noise(x / 900, z / 900, 31.7) * 0.18
	local g, g2 = MAP_GRASS, MAP_GRASS2
	for _, r in REGIONS do
		local dx, dz = x - r.x, z - r.z
		local dist = sqrt(dx * dx + dz * dz) / r.r
		local d = dist + wander
		if d < 1.05 then
			local rw = 1 - ss(0.55, 1.05, d)
			w[r.i] += rw
			claimed += rw
		end
		local dm = dist + mapWander
		if dm < 1.05 then
			local mw = 1 - ss(0.55, 1.05, dm)
			g, g2 = g:Lerp(r.g, mw), g2:Lerp(r.g2, mw)
		end
	end
	local field = g:Lerp(g2, ss(-0.3, 0.3, noise(x / 150, z / 150, 13.1) * 2))
	field = field:Lerp(MAP_UPLAND, ss(190, 250, y) * 0.5)
	field = field:Lerp(g:Lerp(g2, 0.5), 0.45)
	if claimed > 1 then
		for k = 1, NSETS do w[k] /= claimed end
	else
		w[I_MEADOW] += 1 - claimed
	end
	-- height
	local U, A = CFG.Upland, CFG.Alpine
	local hw = noise(x / 700, z / 700, 5.3)
	local alpine = ss(A.From, A.To, y + hw * A.Wobble)
	local upland = ss(U.From, U.To, y + hw * U.Wobble) * (1 - alpine)
	blendIn(w, I_UPLAND, upland * 0.85)
	blendIn(w, I_ALPINE, alpine)
	-- forest and riverbank
	blendIn(w, I_FOREST, forestAt(x, z) * (1 - alpine * 0.6))
	blendIn(w, I_BANK, bankAt(x, z) * (1 - alpine))
	-- the ground itself
	if groundKind == "Sand" then
		for k = 1, NSETS do w[k] = 0 end
		w[I_DUNE] = 1
	elseif groundKind == "Ash" then
		blendIn(w, I_ASH, 0.85)
	end
	-- continuous properties
	local TV = CFG.TintVary
	local vary = clamp(noise(x * TV.Scale, z * TV.Scale, 61.9) * 1.2 + 0.5, 0, 1)
	local density, height, tk, tr, tg, tb = 0, 0, 0, 0, 0, 0
	local br, bg, bb = 0, 0, 0 -- the smooth base colour field (every set's ground colour, by weight)
	for k = 1, NSETS do
		local wk = w[k]
		if wk > 0 then
			local s = SETS[ORDER[k]]
			density += wk * s.Density
			height += wk * s.Height
			if s.Layer then -- forest floor, riverbank, alpine, dune: their own ground colour; the rest: the map's
				local gc = s.Ground
				br += wk * gc.R
				bg += wk * gc.G
				bb += wk * gc.B
			else
				br += wk * field.R
				bg += wk * field.G
				bb += wk * field.B
			end
			if s.Tint then
				local kk = wk * s.TintK
				local t = s.Tint:Lerp(s.Tint2, vary)
				tk += kk
				tr += kk * t.R
				tg += kk * t.G
				tb += kk * t.B
			end
		end
	end
	if groundKind == "Earth" then
		density *= CFG.EarthDensity
	end
	-- (tk can be 0 in pure meadow: no extra tint there, only the base field)
	mix.density, mix.height, mix.tintK = density, height, tk
	local CL, DR = CFG.Clump, CFG.Drift
	mix.clump = noise(x * CL.Scale, z * CL.Scale, 73.1) * CL.Shift * 2
	mix.drift = DR.Low + (DR.High - DR.Low) * ss(DR.From, DR.To, noise(x * DR.Scale, z * DR.Scale, 88.7))
	mix.tint = if tk > 0 and tk > 1e-4 then Color3.new(tr / tk, tg / tk, tb / tk) else nil
	mix.base = Color3.new(br, bg, bb)
	mix.basePull = CFG.BasePull[groundKind or "Grass"] or CFG.BasePull.Grass
	return mix
end

-- One set drawn from the mix by a roll in 0..1 (blades near a border draw either side's set).
function Biomes.pick(m, roll)
	local w = m.w
	local acc = 0
	for k = 1, NSETS do
		acc += w[k]
		if roll < acc then return SETS[ORDER[k]] end
	end
	return SETS.Meadow
end

-- A sprig kind drawn from a set's kind shares by a roll in 0..1 (nil for the meadow rules).
function Biomes.kindOf(set, roll)
	local list = set.KindList
	if not list then return nil end
	local acc = 0
	for _, entry in list do
		acc += entry[2]
		if roll < acc then return entry[1] end
	end
	return "Grass"
end

-- How much of a forest a spot is (for debugging and other systems).
Biomes.forestAt = forestAt
Biomes.bankAt = bankAt
Biomes.ORDER = ORDER

function Biomes.indexStats()
	return { cells = stats.cells, trees = stats.trees, scans = stats.scans, tagged = #tagged, scanning = #scan - sHead + 1 }
end

return Biomes

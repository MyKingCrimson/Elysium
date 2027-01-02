-- What stands and lives on the open sea's ground: pooled, on the slope, in the rock of its coast, fading close by; crabs run, flatfish start up, shells shut. Stand-in models; the real ones are bpy's.
LEVELS = {}
local RS, MS = services.ReplicatedStorage, services.MaterialService
local set = make("Folder", "Diving", RS)
for _, n in { "DiveConfig", "DiveGround", "DiveRules", "DivePlaces", "DivePlaceFinds", "DiveSites", "DiveFloor", "DiveStrew", "DiveCrawl" } do place(n, set) end
for _, n in { "SeaWater", "Sea", "SeaConfig", "SeaField", "SeaBedData", "SeaShoreData", "SeaClear", "SeaWhirl", "SeaBeast", "SeaChurn" } do if MODS[n] then place(n, RS) end end
local Sea = lib("Sea") Sea.setClock(0, 1)
local level = 3
place("QualityService", RS, { GetLevel = function() return level end, OnChanged = function() end })
local hex = Color3.fromHex
local theme = { Color = {}, Sea = { foam = hex("#ffffff") } } THEME(theme, hex) place("ElysiumTheme", RS, theme)
make("Folder", "DivePlaces", RS)
make("Folder", "WD_sand", MS)
local Ground, Floor, Strew, Crawl, Cfg = lib("DiveGround"), lib("DiveFloor"), lib("DiveStrew"), lib("DiveCrawl"), lib("DiveConfig")
local sea = make("Folder", "Sea", workspace)
check(not Strew.on(), "without the models nothing stands")
local models = RS:FindFirstChild("DiveModels") or make("Folder", "DiveModels", RS)
for kind in Ground.Wide do
	local m = make("Model", "Sea_" .. kind) local p = make("Part", "Rock", m) p.Size, p.CFrame = Vector3.new(2, 3, 4), CFrame.new(0, 1, 0) m.PrimaryPart = p
	local q = make("MeshPart", "Painted", m) q.TextureID = "rbxassetid://1" q.Size, q.CFrame = Vector3.one, CFrame.new(1, 2, 0) m.Parent = models
end
Floor.start(sea) Strew.start(sea)
check(Strew.on(), "the models are there")
-- no heap of sand hangs over the slope: its rim lies in the ground
do
	local n, worst = 0, 0
	for _, at in { { 19500, -6500 }, { -11000, 2300 }, { 2500, -16500 } } do for i = -3, 3 do for j = -3, 3 do
		for _, t in Ground.scene(math.floor(at[1] / Ground.Scene) + i, math.floor(at[2] / Ground.Scene) + j, Strew.land) do
			if t.kind == "drift" then
				n += 1
				for k = 0, 7 do local dx, dz = 11 * t.size * math.cos(k * math.pi / 4), 11 * t.size * math.sin(k * math.pi / 4)
					worst = math.max(worst, t.y - (t.down or 0) + t.gx * dx + t.gz * dz - Strew.land.floor(t.x + dx, t.z + dz) - 0.9 * t.size) end
			end
		end
	end end end
	check(n > 50 and worst < 0.01, ("a heap hangs %.2f studs over the sand"):format(worst)) print("  " .. n .. " heaps lie in the sand")
end
-- a reef is banks: where corals stand they stand close, and there is sand between; no reef coral in the lanes
do
	local n, coral, sand, lanes = 0, 0, 0, 0
	for i = 690, 720 do for j = -250, -220 do
		local x, z = (i + 0.5) * Ground.Small, (j + 0.5) * Ground.Small
		if Ground.bank(x, z) < 0.42 then sand += 1 end n += 1
		local list = Ground.strewn(i, j, Strew.land, {})
		check(#list <= 12, "a square holds too much: " .. #list)
		for _, t in list do if t.kind:sub(1, 5) == "coral" then coral += 1 if Ground.bank(t.x, t.z) < 0.3 then lanes += 1 end end end
	end end
	check(coral > 300 and sand > 0.3 * n and lanes == 0, ("corals %d, squares of sand %d of %d, in the lanes %d"):format(coral, sand, n, lanes)) print("  " .. coral .. " corals in " .. n .. " squares, " .. sand .. " squares of sand")
end
-- what lives in the dark carries its small lights, on a copy: the model itself stays as it came
do
	RS:SetAttribute("DiveSeaPieceAt", Vector3.new(-11009, 0, 636)) RS:SetAttribute("DiveSeaPiece", "tubes_sea:9") Strew.step(Vector3.new(-11009, -40, 636), false, 0, 1 / 60)
	local n = 0 for _, m in sea:GetDescendants() do if m.Name == "Glint" then n += 1 check(m.Color == theme.Dive.Glint.tubes_sea and not m.CanCollide, "a light of its own colour") end end
	check(n == #Cfg.Strew.Glints.tubes_sea, "its lights: " .. n)
	for _, m in models:GetDescendants() do check(m.Name ~= "Glint", "the model stays as it came") end
	RS:SetAttribute("DiveSeaPiece", nil) Strew.step(Vector3.new(-11009, -40, 636), false, 0, 1 / 60)
end
-- a channel dug for ships: our ground is the sea's own there, and nothing stands up from it
for x = -8700, -6950, 50 do for z = 6200, 6500, 50 do check(Ground.y(x, z, -54) == -54, "the channel is not filled up") end end
check(Ground.y(-7800, 7000, -90) ~= -90 and Ground.way(-7800, 6700) == 0, "and beside it the land goes on")
local deep = { floor = function() return -54 end, region = function() return "bay" end, free = function() return true end }
for i = -59, -47 do for j = 40, 44 do for _, t in Ground.scene(i, j, deep) do check(Ground.way(t.x, t.z) == 0 or Ground.Lies[t.kind], "stands in the channel: " .. t.kind) end end end
for i = -323, -257 do for j = 229, 241 do for _, t in Ground.strewn(i, j, deep, {}) do check(Ground.way(t.x, t.z) == 0 or Ground.Lies[t.kind], "stands in the channel: " .. t.kind) end end end
-- what lies flat asks for the facets' own height: at the corners the land's, half way along the long side the mean of its ends; and no folded clam, no flat shard is sown any more
do
	local off, step = 0, Cfg.Floor.Tile / Cfg.Floor.Cells[level]
	for i = 1390, 1400 do for j = -465, -455 do
		local x, z, f = i * step, j * step, Strew.land.floor
		check(math.abs(Floor.y(x, z) - f(x, z)) < 1e-6, "a facet's corner")
		check(math.abs(Floor.y(x + step / 2, z + step / 2) - (f(x + step, z) + f(x, z + step)) / 2) < 1e-6, "a facet's long side")
		off = math.max(off, math.abs(Floor.y(x + 5, z + 5) - f(x + 5, z + 5)))
		for _, t in Ground.fine(i, j, Strew.land) do check(t.kind == "tuft" or t.kind == "stars", "no shard: " .. t.kind) end
		local c = Ground.crawler(i, j, Strew.land) check(not c or c.kind ~= "clam", "no folded clam")
	end end
	check(off < 4, "facets follow the land") print("  between two corners the land stands up to " .. math.floor(off * 100) / 100 .. " studs off its facets")
end
-- every sea: what its scenes are made of has a size, a depth and a picture
local seen = {}
for _, at in { { -11000, 2300, "orchard" }, { -21000, -7000, "storm" }, { 2500, -16500, "north" }, { 19500, -6500, "reefs" }, { -7500, 15300, "south" }, { 9000, 4300, "sunless" }, { 4300, 3300, "cradle" }, { 2500, -4200, "bay" } } do
	check(Cfg.Strew.Rock[Sea.region(at[1], at[2])], "a rock for " .. at[3])
	check(theme.Dive.Land[Sea.region(at[1], at[2])], "ground colours for " .. at[3])
	for i = -4, 4 do for j = -4, 4 do
		for _, t in Ground.scene(math.floor(at[1] / Ground.Scene) + i, math.floor(at[2] / Ground.Scene) + j, Strew.land) do
			seen[t.kind] = Sea.region(t.x, t.z)
			check(Ground.Wide[t.kind], "no size for " .. t.kind)
			if t.kind == "terrace" or t.kind == "gondola" then check((t.x + 9800) ^ 2 + (t.z - 2600) ^ 2 < 3700 ^ 2, "vineyards only by the River of Wine") end
			if t.kind == "cottage" or t.kind == "press" or t.kind == "tree_picked" or t.kind == "tree_dead" then check(Sea.region(t.x, t.z) == "sunless" or t.z > 0, "the East Orchard lies under the Sunless Sea") end
		end
	end end
end
for _, k in { "terrace", "gondola", "longship", "logs", "cottage", "tree_dead", "tree_picked", "press", "great_stones", "bones", "net", "reef_tower", "pillars_tall", "anchor" } do check(seen[k], "never seen: " .. k) end
-- stand and swim on: everything comes, fades in, goes back to the pool
local x, z = -11009, 636
local function eye(dx) return Vector3.new(x + dx, Strew.land.floor(x + dx, z) + 12, z) end
for _ = 1, 400 do Floor.step(eye(0), true, 190) Strew.step(eye(0), true, 190, 1 / 60) end
local stand, missing = Strew.count()
check(stand > 150 and missing == 0, "things stand: " .. stand .. ", missing " .. missing)
local rocks, clear, tinted = 0, 0, 0
for _, m in sea:GetDescendants() do
	if m.ClassName == "Part" or m.ClassName == "MeshPart" then
		if m.Name == "Rock" and m.MaterialVariant == "WS_rock_pass_a" then rocks += 1 elseif m.MaterialVariant == "WD_sand" then tinted += 1 end
		if m.Transparency == 0 then clear += 1 end
		check(m.Transparency >= 0 and m.Transparency <= 1, "transparency")
	elseif m.ClassName == "WedgePart" then check(m.MaterialVariant == "WD_sand" or m.MaterialVariant == "WD_silt", "the floor is painted") end
end
check(rocks > 50 and tinted > 5, "rock of this coast " .. rocks .. ", heaps like the ground " .. tinted)
check(clear >= 2 * stand - 4, "all there after the fade: " .. clear .. " of " .. 2 * stand)
-- corals without their picture wear one of this sea's own colours on the land's sand, the others keep their picture; a part never has both
do
	local plain, painted, colours, shapes = 0, 0, {}, 0
	for _, m in sea:GetDescendants() do if m.ClassName == "MeshPart" then
		if m.TextureID == "" then
			plain += 1
			check(m.Name == "Growth" and m.MaterialVariant == "WD_sand", "a plain coral wears the sand's surface")
			local mine = false for _, list in theme.Dive.Growth do for _, c in list do mine = mine or c == m.Color end end
			check(mine, "its colour comes from the theme") colours[m.Color.R * 1e6 + m.Color.G * 1e3 + m.Color.B] = true
			if math.abs(m.Size.X - m.Size.Y) > 0.01 then shapes += 1 end
		else painted += 1 check(m.Name == "Painted", "its picture stays") end
	end end
	local n = 0 for _ in colours do n += 1 end
	check(plain > 0 and painted > 0 and n >= 2 and shapes > 0, ("plain %d, painted %d, colours %d, stretched %d"):format(plain, painted, n, shapes))
	print(("  %d plain corals in %d colours, %d stretched, %d keep their picture"):format(plain, n, shapes, painted))
end
local most = stand
for k = 1, 600 do
	local e = eye(k * 0.5)
	Floor.step(e, true, 190) Strew.step(e, true, 190, 1 / 60) Crawl.step(1 / 60, k / 60, e, true, e)
	most = math.max(most, (Strew.count()))
end
check(most < 1.6 * stand + 80, "no growing heap: " .. most)
check(Crawl.count() > 0 and Crawl.count() <= Cfg.Crawl.Most[3], "something crawls: " .. Crawl.count())
for _ = 1, 500 do Strew.step(eye(300), false, 0, 1 / 60) Crawl.step(1 / 60, 20, eye(300), false) Floor.step(eye(300), false, 0) end
check(Crawl.count() == 0, "the crawlers went with the water")
-- the F2 menu's piece
RS:SetAttribute("DiveSeaPieceAt", eye(20)) RS:SetAttribute("DiveSeaPiece", "longship:1")
local before = Strew.count() Strew.step(eye(0), false, 0, 1 / 60)
check(Strew.count() == before, "the piece asked for stands in the place of the one before")
Strew.step(eye(0), false, 0, 1 / 60) check(Strew.count() == before, "once")
-- the three ways of moving, by themselves
local flat = function() return -50 end
local function one(kind) return Crawl.new({ kind = kind, x = 0, y = -50, z = 0, yaw = 1, size = 1, lean = 0, gx = 0, gz = 0 }) end
local c, last, far = one("crab"), Vector3.new(0, -50, 0), 0
for k = 1, 3600 do
	local at = Crawl.move(c, 1 / 30, k / 30, nil, flat) local p = at.Position
	check((p - last).Magnitude < 1, "a crab does not jump") last = p far = math.max(far, Vector3.new(p.X, 0, p.Z).Magnitude)
end
check(far > 2 and far < 32, "it stays round its home: " .. far)
c = one("crab") local diver = Vector3.new(6, -48, 0)
for k = 1, 60 do Crawl.move(c, 1 / 30, k / 30, diver, flat) end
check((Vector3.new(c.x, -50, c.z) - diver).Magnitude > 12, "it runs from a diver")
local f, high = one("flatfish"), 0
for k = 1, 90 do local at = Crawl.move(f, 1 / 30, k / 30, Vector3.new(4, -47, 0), flat) high = math.max(high, at.Position.Y + 50) end
check(high > 1 and high < 4 and math.sqrt(f.x ^ 2 + f.z ^ 2) > 10, "a flatfish starts up and glides off: " .. high)
for k = 1, 90 do Crawl.move(f, 1 / 30, 3 + k / 30, nil, flat) end
check(f.lift < 0.1, "and lies down again")
local s, shut = one("clam"), 0
for k = 1, 20 do _, shut = Crawl.move(s, 1 / 30, k / 30, Vector3.new(2, -48, 0), flat) end
check(shut > 0.95, "a shell shuts")
for k = 1, 150 do _, shut = Crawl.move(s, 1 / 30, k / 30, nil, flat) end
check(shut < 0.05, "and opens")

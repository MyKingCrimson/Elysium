--!native
--!optimize 2
-- GrassWoodFloor: what grows on the floor of each of the five woods, every wood its own.
-- ModuleScript for ReplicatedStorage, client only. Owner: grass thread. NOT in the game yet; the drawings use the same rules
-- (tools/grass/wood_floor.py). GrassGround adds Floor.tile to its own plants once the shapes in Floor.NEW are there.
--
--   Floor.WOODS[name]                       the recipe, layer by layer, large plants first
--   Floor.plants(name, cx, cz, ask) -> list everything on a 16-stud tile, always the same for the same tile:
--                                          { x, y, z, sx, sz, kind, w, h, turn, r, g, b }   w, h in studs; sx, sz = slope, for what lies low; r, g, b multiplies the mesh's colours
--       ask.ground(x, z) -> y               or nil where nothing may grow (water, a floor, a building)
--       ask.path(x, z) -> studs from the nearest path's edge
--       ask.near(x, z, group, reach) -> d, turn   studs to the edge of the nearest Trunk, Stone, Wall, Stump, Yard, Bed, and how it
--                                       is turned (leaves lie along a wall); nil beyond reach. Edge = the rim of a yard
--       ask.inside(x, z) -> 0..1            how deep in the wood, near its rim less grows (may be left out)
--       ask.things(cx, cz, group) -> list   the things of a group whose middle lies on this tile: { x, z, size }
--   Floor.start(groundAt), Floor.stop()     groundAt(x, z, fromY) -> position or nil: where the meadow could grow
--   Floor.tile(cx, cz, topY, rest) -> list  Floor.plants on the real world, remembered; nil outside the five woods
--   Floor.woodAt(x, z) -> name or nil       which wood a spot belongs to
--   Floor.meadow(x, z, shade) -> { Density, Height, Color, Mix, Bare } or nil   what the wood does to the meadow's own grass
--   Floor.forget(x0, z0, x1, z1)            something arrived over this box: work it out again when asked
--   Floor.world(cx, cz, topY, rest) -> ask  the questions above, answered by the real world round a tile (PlantLayer asks them too)
--   Floor.Changed = fn(x0, z0, x1, z1)      called by Floor.forget
--   The grass layers (Grass = true) are for drawings: in the game the meadow's own blades follow Floor.meadow instead.
--   Kinds named Game_ are stand-ins for the woods' own models, for drawings (ask.extra = true). In the game a layer with
--   Own grows that model itself: Floor.BORROWED says which one, the installer copies it into GrassMeadowParts, nothing is
--   uploaded. OwnColor = its tint. A layer without Own is left to the models that stand there.

local Floor = {}
local TILE = 16
Floor.TILE = TILE

local noise, clamp = math.noise, math.clamp
local function fbm(x, z, s) return noise(x, z, s) + 0.5 * noise(x * 2.1, z * 2.1, s + 3.3) end
local function rgb(r, g, b) return { r / 255, g / 255, b / 255 } end
local WHITE = { rgb(228, 228, 228), rgb(255, 255, 255) }

-- A layer: Kinds (one is picked), Cell (studs between two places), Base (chance 0..1 before anything else), Patch (how much
-- drifts add or take, over Scale studs; patches with the same Seed lie in the same spots), By = { group = { reach, gain } },
-- Path = nothing nearer than this to a path, Verge = { reach, gain } more beside the path, W and H = { low, high },
-- Room = no other roomy plant nearer than this, Clear = studs kept from trunks and stones, Color = { one, other }.
local function grass(t)
	return { Kinds = { "Tuft1", "Tuft2" }, Cell = t.Cell or 1.6, Base = t.Base, Patch = t.Patch or 0.6, Scale = t.Scale or 15, Seed = t.Seed or 3, Path = t.Path or 1.2,
		By = t.By, W = { 1.9, 2.7 }, H = t.H or { 0.5, 1.1 }, Color = t.Color, Clear = 0.3, Verge = t.Verge, Under = true, Grass = true }
end
-- the last studs to a path: pressed and short, so that grass never stops in a line
local function pressed(color, base)
	return { Kinds = { "Trodden1", "Trodden2" }, Cell = 1.9, Base = base or 0.05, Patch = 0.5, Scale = 7, Seed = 9, Path = 0.3, Verge = { 7, 0.55 },
		W = { 2.2, 3.4 }, H = { 0.3, 0.5 }, Color = color, Clear = 0.3, Under = true, Grass = true }
end

local GREEN = { rgb(88, 112, 66), rgb(120, 136, 78) }
Floor.WOODS = {
	-- moss over everything; lacy fern in drifts; small pale mushrooms and one ring of them
	Elven = {
		{ Kinds = { "Game_MossPad" }, Own = "WoodMoss", OwnColor = { rgb(196, 222, 214), rgb(226, 236, 226) }, Cell = 4.2, Base = -0.05, Patch = 0.5, Scale = 19, Seed = 1, Path = 4, By = { Trunk = { 6, 0.7 }, Stone = { 6, 0.7 } }, W = { 3, 6 }, H = { 0.4, 0.8 }, Room = 1.2, Color = { rgb(88, 116, 94), rgb(108, 126, 98) } },
		{ Kinds = { "LaceFern" }, Cell = 2.2, Base = 0.24, Patch = 1.5, Scale = 21, Seed = 21, Path = 2.6, W = { 2.6, 4.2 }, H = { 1.1, 1.9 }, Room = 1.05, Clear = 1, Color = { rgb(180, 204, 186), rgb(232, 226, 190) } },
		{ Kinds = { "PaleCaps" }, Cell = 3, Base = -0.16, Patch = 0.4, Scale = 9, Seed = 33, Path = 1, By = { Trunk = { 4, 0.35 } }, W = { 0.8, 1.4 }, H = { 0.4, 0.75 }, Color = WHITE },
		{ Ring = "PaleCaps", Around = "Ring", At = { -12.5, 9.5 }, Radius = 4.2, Count = 21, W = { 0.7, 1.15 }, H = { 0.45, 0.8 }, Color = WHITE },
		grass({ Cell = 1.25, Base = 0.5, Patch = 0.8, Scale = 17, Seed = 44, H = { 0.4, 1 }, Color = { rgb(112, 138, 92), rgb(160, 172, 110) } }),
		pressed({ rgb(120, 146, 88), rgb(158, 172, 104) }),
	},
	-- needles: bare. Bilberry and pale moss only where the stones are warm; grass lies flat where the deer sleep
	Hollow = {
		{ Kinds = { "Bilberry" }, Cell = 2.9, Base = -0.34, Patch = 0.55, Scale = 15, Seed = 5, Path = 2.4, By = { Stone = { 17, 0.95 } }, W = { 2.4, 4.2 }, H = { 0.8, 1.5 }, Room = 1.1, Clear = 0.6, Color = { rgb(220, 224, 200), rgb(255, 244, 214) } },
		{ Kinds = { "Game_MossPad" }, Own = "WoodMoss", Cell = 3.4, Base = -0.3, Patch = 0.4, Scale = 11, Seed = 1, Path = 1.2, By = { Stone = { 11, 0.95 } }, W = { 2.2, 4.8 }, H = { 0.35, 0.8 }, Room = 1.2, Color = { rgb(212, 208, 186), rgb(236, 230, 206) } },
		{ Ring = "Trodden1", Around = "Bed", At = { 0, 0 }, Radius = 3.2, Count = 11, Fill = true, W = { 2.6, 3.6 }, H = { 0.3, 0.5 }, Color = { rgb(178, 160, 108), rgb(204, 182, 124) } },
		grass({ Base = -0.2, Patch = 0.42, Scale = 13, Seed = 47, By = { Stone = { 15, 0.3 }, Bed = { 9, 0.5 } }, H = { 0.4, 1.0 }, Color = { rgb(160, 150, 98), rgb(192, 174, 114) } }),
	},
	-- bluebells lead, in wide drifts up to three studs from the path; short gold-green grass; oak leaves blown against the old walls
	Golden = {
		{ Kinds = { "Game_Drift" }, Own = "WoodDrift", Along = true, Cell = 4, Base = -0.6, Patch = 0.3, Scale = 11, Seed = 6, Path = 1.8, By = { Wall = { 5, 1.6 }, Built = { 4, 1.1 } }, W = { 6, 10 }, H = { 0.7, 1.5 }, Room = 2.5, Clear = -1, Color = WHITE },
		{ Kinds = { "Game_Bell" }, Own = "WoodBell", Cell = 2.9, Base = 0.3, Patch = 2.4, Scale = 30, Seed = 61, Path = 3.2, W = { 3.6, 5.2 }, H = { 1.7, 2.6 }, Room = 0.8, Clear = 0.5, Color = WHITE },
		{ Kinds = { "LaceFern" }, Cell = 4, Base = -0.25, Patch = 0.5, Scale = 23, Seed = 21, Path = 5, By = { Wall = { 7, 0.45 }, Trunk = { 7, 0.25 } }, W = { 2.4, 3.6 }, H = { 1.1, 1.8 }, Room = 1.2, Clear = 0.8, Color = { rgb(255, 232, 168), rgb(255, 214, 140) } },
		{ Kinds = { "Game_Caps" }, Cell = 5, Base = -0.2, Patch = 0.15, Scale = 9, Seed = 33, Path = 2, By = { Trunk = { 3.5, 0.5 } }, W = { 2, 3.4 }, H = { 0.8, 1.4 }, Color = WHITE },
		grass({ Base = 0.5, Patch = 0.6, Scale = 15, Seed = 44, H = { 0.55, 1.2 }, Color = { rgb(160, 154, 62), rgb(212, 182, 74) } }),
		pressed({ rgb(178, 164, 72), rgb(212, 186, 82) }, 0.12),
	},
	-- the burner's yard is trodden black; whatever boots leave alone stands at its edge, and the stumps shoot again
	Working = {
		{ Ring = "Shoots", Around = "Stump", At = { 0, 0 }, Radius = 0, Count = 1, Chance = 0.7, Sized = true, W = { 1, 1.15 }, H = { 2.4, 4 }, Color = { rgb(226, 232, 200), rgb(255, 250, 214) } },
		{ Kinds = { "Bramble" }, Cell = 3.8, Base = -0.3, Patch = 0.7, Scale = 15, Seed = 71, Path = 2.4, By = { Edge = { 15, 1.05 } }, W = { 4.6, 6.6 }, H = { 1.3, 2.2 }, Room = 1.8, Clear = 1, Color = { rgb(214, 214, 190), rgb(240, 232, 204) } },
		{ Kinds = { "Nettle" }, Cell = 1.9, Base = -0.3, Patch = 1, Scale = 11, Seed = 73, Path = 1.4, By = { Edge = { 11, 0.95 }, Built = { 6, 0.5 } }, W = { 2.2, 3.2 }, H = { 1.8, 3.1 }, Room = 0.8, Clear = 0.4, Color = { rgb(196, 198, 164), rgb(228, 222, 188) } },
		{ Kinds = { "Dock" }, Cell = 5, Base = -0.05, Patch = 0.3, Scale = 9, Seed = 75, Path = 1.2, By = { Edge = { 10, 0.25 } }, W = { 2, 2.8 }, H = { 1.5, 2.3 }, Clear = 0.5, Color = WHITE },
		grass({ Base = 0.4, Patch = 0.75, Scale = 14, Seed = 44, By = { Yard = { 26, -1.2 } }, H = { 0.5, 1.15 }, Color = { rgb(132, 144, 80), rgb(172, 172, 98) } }),
		pressed({ rgb(122, 124, 78), rgb(154, 148, 96) }, 0.18),
	},
	-- wine-red leaves blown against the terraces; ivy over the ground; tall dry grass
	Vine = {
		{ Kinds = { "Game_DriftWine" }, Own = "WoodDrift", OwnColor = { rgb(214, 112, 100), rgb(255, 150, 120) }, Along = true, Cell = 3.6, Base = -0.5, Patch = 0.4, Scale = 11, Seed = 6, Path = 0.4, By = { Wall = { 6, 1.7 }, Trunk = { 4, 0.5 } }, W = { 6, 11 }, H = { 0.8, 1.7 }, Room = 2.2, Clear = -1, Color = WHITE },
		{ Kinds = { "Ivy" }, Cell = 2.6, Base = 0.05, Patch = 0.9, Scale = 17, Seed = 81, Path = 1.2, By = { Wall = { 9, 0.6 }, Trunk = { 6, 0.45 } }, W = { 3.4, 5.4 }, H = { 0.4, 0.75 }, Room = 1, Color = { rgb(226, 230, 200), rgb(255, 250, 220) } },
		{ Kinds = { "Bramble" }, Cell = 5, Base = -0.3, Patch = 0.6, Scale = 21, Seed = 71, Path = 5, By = { Wall = { 9, 0.25 } }, W = { 4.4, 6 }, H = { 1.2, 2 }, Room = 2, Clear = 1, Color = { rgb(232, 196, 170), rgb(250, 220, 190) } },
		{ Kinds = { "Stand1", "Stand2" }, Cell = 2.6, Base = -0.12, Patch = 0.95, Scale = 19, Seed = 83, Path = 4.5, W = { 2.8, 4 }, H = { 1.7, 2.7 }, Room = 0.8, Clear = 0.5, Color = { rgb(196, 168, 104), rgb(224, 194, 122) } },
		grass({ Base = 0.3, Patch = 0.7, Scale = 15, Seed = 44, H = { 0.55, 1.35 }, Color = { rgb(168, 150, 88), rgb(208, 178, 106) } }),
		pressed({ rgb(164, 140, 88), rgb(192, 160, 102) }, 0.1),
	},
}

-- the newest kinds have a lighter form for further off, like the meadow's weeds
Floor.NEW = { "LaceFern", "LaceFernFar", "PaleCaps", "Bilberry", "BilberryFar", "Ivy", "IvyFar", "Shoots", "ShootsFar", "WoodBellFar" }
-- and these stand in the woods already: [name in GrassMeadowParts] = the part's name there
Floor.BORROWED = { WoodBell = "Bell1", WoodMoss = "MossPad0", WoodDrift = "Drift1" }

-- What each wood does to the meadow's own blades: how many stand, how high, and the colour they lean to.
local MEADOW = {
	Elven = { Density = 1, Height = 0.72, Color = Color3.fromRGB(92, 118, 72), Mix = 0.45 },
	Hollow = { Density = 0.14, Height = 0.7, Color = Color3.fromRGB(128, 116, 76), Mix = 0.7 },
	Golden = { Density = 1, Height = 0.8, Color = Color3.fromRGB(150, 136, 58), Mix = 0.65 },
	Working = { Density = 0.7, Height = 0.75, Color = Color3.fromRGB(104, 108, 62), Mix = 0.45 },
	Vine = { Density = 0.85, Height = 1.05, Color = Color3.fromRGB(150, 128, 76), Mix = 0.6 },
}

local BARE = { Density = 0, Height = 0.6, Color = Color3.fromRGB(96, 88, 62), Mix = 0.7, Bare = true } -- a trodden yard
local OPEN = 0.15 -- thinner shade than this is no wood

local CLEAR = { "Trunk", "Stone", "Wall", "Stump", "Built" }

local LOW = { Game_MossPad = true, Game_Drift = true, Game_DriftWine = true, Ivy = true, Bilberry = true, Trodden1 = true, Trodden2 = true, WoodMoss = true, WoodDrift = true }
local function add(list, L, ask, x, z, kind, b, c, turn, size, size2)
	local y = ask.ground(x, z)
	if not y then return end
	local colors = if kind == L.Own and L.OwnColor then L.OwnColor else L.Color
	local one, other = colors[1], colors[2]
	local t = clamp(0.5 + 0.9 * noise(x / 11, z / 11, 90.1) + 0.35 * (c - 0.5), 0, 1)
	-- what lies low follows the slope: how much the ground rises per stud along x and z
	local sx, sz = 0, 0
	if LOW[kind] then
		local e = math.max(size * 0.35, 0.8)
		sx, sz = ((ask.ground(x + e, z) or y) - (ask.ground(x - e, z) or y)) / (2 * e), ((ask.ground(x, z + e) or y) - (ask.ground(x, z - e) or y)) / (2 * e)
	end
	table.insert(list, { x = x, y = y, z = z, sx = sx, sz = sz, kind = kind, w = size, h = size2, turn = turn,
		r = one[1] + (other[1] - one[1]) * t, g = one[2] + (other[2] - one[2]) * t, b = one[3] + (other[3] - one[3]) * t })
end

local function scatter(list, taken, index, L, cx, cz, ask)
	local rest = ask.rest
	local rng = Random.new(cx * 73856093 + cz * 19349663 + index * 83492791 + 17)
	local n = math.max(1, math.round(TILE / L.Cell))
	local cell = TILE / n
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local x, z = (cx * n + i + rng:NextNumber()) * cell, (cz * n + j + rng:NextNumber()) * cell
			local a, b, c, d = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
			if rest then rest() end
			local path = ask.path(x, z) + 1.1 * noise(x / 4.3, z / 4.3, 15.2)
			if path < L.Path then continue end
			local v, along = L.Base + L.Patch * fbm(x / L.Scale, z / L.Scale, L.Seed), nil
			if ask.inside then v -= 0.8 * (1 - ask.inside(x, z)) end
			if L.Verge then v += L.Verge[2] * math.max(0, 1 - path / L.Verge[1]) end
			if L.By then
				for group, rule in L.By do
					local far, lies = ask.near(x, z, group, rule[1])
					if far and L.Along then along = lies end
					if far then v += rule[2] * (1 - far / rule[1]) end
				end
			end
			if a > v then continue end
			local free = true
			local keep = L.Clear or 0
			if keep >= 0 then
				for _, group in CLEAR do
					if ask.near(x, z, group, keep + 0.01) then free = false break end
				end
			end
			if free and L.Room then
				for _, t in taken do
					local r = L.Room + t[3]
					if (t[1] - x) ^ 2 + (t[2] - z) ^ 2 < r * r then free = false break end
				end
			elseif free then -- small things stay out from under the middle of a large one
				for _, t in taken do
					local r = t[3] * (if t[4] then 1 elseif L.Under then 0.55 else 0.8)
					if t[4] and L.H[2] < 0.5 then r = 0 end
					if (t[1] - x) ^ 2 + (t[2] - z) ^ 2 < r * r then free = false break end
				end
			end
			if not free then continue end
			-- plants grow smaller towards a path and towards the rim of their own patch
			local k = (0.62 + 0.38 * clamp((path - L.Path) / 5, 0, 1)) * (0.78 + 0.22 * clamp((v - a) * 2.5, 0, 1))
			add(list, L, ask, x, z, if L.Own and not ask.extra then L.Own else L.Kinds[1 + math.floor(d * #L.Kinds)], b, c, if along then along + 0.3 * (c - 0.5) else d * 97 % 6.283, (L.W[1] + (L.W[2] - L.W[1]) * b) * k, (L.H[1] + (L.H[2] - L.H[1]) * (0.5 * b + 0.5 * c)) * k)
			if L.Room then table.insert(taken, { x, z, L.Room * k }) end
		end
	end
end

local function gather(ask, cx, cz, n, group)
	local found = {}
	for i = -n, n do
		for j = -n, n do
			for _, s in ask.things(cx + i, cz + j, group) do table.insert(found, s) end
		end
	end
	return found
end

-- a ring, a bed or a single plant at something that stands there
local function around(list, taken, index, L, cx, cz, ask)
	local reach = math.max(math.abs(L.At[1]), math.abs(L.At[2])) + L.Radius
	local n = if L.Radius > 0 then math.ceil(reach / TILE) else 0
	for _, s in gather(ask, cx, cz, n, L.Around) do
		local rng = Random.new(math.floor(s.x) * 73856093 + math.floor(s.z) * 19349663 + index)
		if rng:NextNumber() > (L.Chance or 1) then continue end
		for i = 1, L.Count do
			local a, b, c = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
			local turn = (i + 0.55 * (a - 0.5)) / L.Count * 6.283
			local r = L.Radius * (if L.Fill then math.sqrt(a) else 0.93 + 0.14 * c)
			local x, z = s.x + L.At[1] + math.cos(turn) * r, s.z + L.At[2] + math.sin(turn) * r
			local w = L.W[1] + (L.W[2] - L.W[1]) * b
			if n > 0 and (x // TILE ~= cx or z // TILE ~= cz) then continue end -- its neighbour grows that one
			if not L.Fill and n > 0 and ask.path(x, z) < 0.5 then continue end
			if L.Sized then w *= s.size * 1.25 end -- the shoots stand just outside the stump, whatever its width
			add(list, L, ask, x, z, L.Ring, b, c, turn * 7 % 6.283, w, L.H[1] + (L.H[2] - L.H[1]) * c)
		end
	end
end

function Floor.plants(name, cx, cz, ask)
	local list, taken = {}, {}
	for _, L in Floor.WOODS[name] do -- inside a ring nothing tall grows, also where it reaches into the next tile
		if L.Ring and L.Radius > 0 and not L.Fill then
			for i = -2, 2 do
				for j = -2, 2 do
					for _, s in ask.things(cx + i, cz + j, L.Around) do table.insert(taken, { s.x + L.At[1], s.z + L.At[2], L.Radius + 0.9, true }) end
				end
			end
		end
	end
	for index, L in Floor.WOODS[name] do
		if L.Ring then
			around(list, taken, index, L, cx, cz, ask)
		elseif ask.extra or L.Own or not L.Grass and string.sub(L.Kinds[1], 1, 5) ~= "Game_" then
			scatter(list, taken, index, L, cx, cz, ask)
		end
	end
	return list
end

---------------------------------------------------------------------------
-- The real world
---------------------------------------------------------------------------
local LOOK = 14 -- studs around a tile in which paths and standing things count
local ABOVE = 40 -- a tile's ground is looked for from this far above its middle
local groundAt, isWay = nil, nil
-- Walls, stones and stumps have CanCollide and CanQuery off in the map, so no ray and no box query finds them: they are baked
-- (GrassWoodPlaces.Things, by tools/grass/bake_wood_things.py). Only trunks and paths are looked for in the world.
local GROUPS = { S = "Stone", W = "Wall", U = "Stump", D = "Bed", B = "Built" }
-- In the woods a part named Walk is the solid side of a trunk, a stone or a wall. People walk on NoGrass plates, on the roads'
-- own Walk pieces and on the held ways.
local function pathLike(p)
	if p.Name ~= "Walk" then return isWay ~= nil and isWay(p.Name) end
	local at = p.Parent
	if at and at.Name == "HeldWays" then return true end
	at = at and at.Parent
	at = at and at.Parent
	return at ~= nil and at.Name == "Roads"
end

-- Where the foot of a tree stands in its Trunk part's box, which holds the limbs too: x, y, z in shares of the box, then how thick
-- it is at the ground and at five studs, in shares of its height, that height at scale 1, and how the stem
-- stands on that foot: off by x, z and leaning x, z a stud. Made from trunks-v3.fbx.
Floor.TREES = {
	Cypress1 = { -0.000, -0.340, -0.000, 0.1168, 0.0944, 12.5 },
	Cypress2 = { -0.000, -0.340, -0.000, 0.1168, 0.0944, 12.5 },
	ForestBirch1 = { 0.006, -0.474, 0.032, 0.0230, 0.0172, 76.1, -0.529, 0.488, 0.043, 0.002 },
	ForestBirch2 = { -0.013, -0.476, 0.004, 0.0251, 0.0238, 81.8, -0.386, -0.712, -0.011, 0.033 },
	ForestBirch3 = { -0.003, -0.471, -0.002, 0.0293, 0.0299, 68.5, -0.092, -0.7, -0.035, 0.025 },
	ForestOak1 = { -0.037, -0.455, -0.016, 0.0778, 0.0510, 44.1, -0.367, -0.189, -0.083, -0.031 },
	ForestOak2 = { -0.059, -0.459, -0.066, 0.0708, 0.0474, 49.2, -0.451, -0.424, 0.029, 0.193 },
	ForestOak3 = { -0.007, -0.462, -0.018, 0.0628, 0.0390, 52.9, -0.625, -0.371, 0.112, 0.081 },
	ForestOak4 = { 0.034, -0.456, -0.003, 0.0769, 0.0496, 45.8, -0.49, -0.107, 0.078, 0.046 },
	ForestOak5 = { -0.015, -0.467, 0.035, 0.0530, 0.0308, 60.7, -0.474, -0.206, 0.052, -0.02 },
	ForestOak6 = { -0.017, -0.461, -0.002, 0.0660, 0.0432, 51.8, -0.331, -0.326, -0.052, 0.083 },
	ForestOak7 = { 0.023, -0.458, 0.018, 0.0693, 0.0441, 47.6, -0.285, -0.362, -0.054, 0.106 },
	ForestWillow1 = { -0.023, -0.458, 0.017, 0.0884, 0.0723, 48.2, 0.385, 0.102, 0.035, 0.024 },
	ForestWillow2 = { -0.064, -0.454, 0.032, 0.0991, 0.0802, 43.3, 0.198, 0.029, 0.058, 0.035 },
	Linden1 = { -0.018, -0.468, -0.041, 0.0456, 0.0279, 61.6 },
	Linden2 = { 0.028, -0.465, 0.018, 0.0501, 0.0291, 57.7 },
	Linden3 = { 0.004, -0.469, 0.005, 0.0442, 0.0268, 65.4 },
	Plane1 = { 0.070, -0.469, 0.060, 0.0636, 0.0483, 64.0 },
	Plane2 = { 0.055, -0.470, 0.033, 0.0614, 0.0451, 66.3 },
	Plane3 = { -0.030, -0.462, -0.046, 0.0614, 0.0243, 53.1 },
	Poplar1 = { -0.000, -0.382, -0.000, 0.0876, 0.0706, 17.0 },
	Poplar2 = { -0.000, -0.382, -0.000, 0.0876, 0.0706, 17.0 },
	Scots1 = { -0.175, -0.476, 0.163, 0.0476, 0.0274, 82.9 },
	Scots2 = { -0.111, -0.474, 0.060, 0.0509, 0.0308, 76.9 },
	Scots3 = { -0.200, -0.478, 0.025, 0.0446, 0.0256, 90.4 },
	Spruce1 = { -0.004, -0.481, -0.022, 0.0320, 0.0252, 106.0 },
	Spruce2 = { 0.006, -0.482, -0.023, 0.0294, 0.0236, 114.0 },
	Spruce3 = { 0.029, -0.479, -0.004, 0.0358, 0.0270, 94.0 },
}
function Floor.tree(name) -- also RedForestOak1 and other dyed ones
	return Floor.TREES[name] or Floor.TREES[string.match(name, "(Forest%a+%d)$") or string.match(name, "(%u%l+%d)$") or ""]
end

local cells, places = nil, nil -- [key] = name of the wood
local function key(cx, cz) return cx * 131072 + cz end
local function read()
	cells = {}
	local m = game:GetService("ReplicatedStorage"):FindFirstChild("GrassWoodPlaces")
	places = if m then require(m) else nil
	for name, text in if places then places.Cells else {} do
		for _, row in string.split(text, ";") do
			local x, runs = string.match(row, "^(%-?%d+):(.+)$")
			for _, run in string.split(runs, ",") do
				local z, n = string.match(run, "^(%-?%d+)%+?(%d*)$")
				for i = 0, tonumber(n) or 0 do cells[key(tonumber(x), tonumber(z) + i)] = name end
			end
		end
	end
end
function Floor.woodAt(x, z)
	if not cells then read() end
	return places and cells[key(x // places.Cell, z // places.Cell)]
end

function Floor.start(ground, way) groundAt, isWay = ground, way end
function Floor.meadow(x, z, shade)
	if not cells then read() end
	for _, q in if places then places.Yards else {} do
		local dx, dz = x - q.x, z - q.z
		local d = dx * dx + dz * dz
		if d < (q.r + 4) ^ 2 and math.sqrt(d) + 4 * noise(x / 6.1, z / 6.1, 15.2) < q.r then return BARE end
	end
	if shade and shade <= OPEN then return nil end
	local name = Floor.woodAt(x, z)
	return name and MEADOW[name]
end

-- what is baked of a wood, as it stands now: with the trees of trees-v3 (ElysiumMap.<Wood>Wood5) or without
local stands = {} -- [name of the wood and state] = list
local function standing(name)
	if not name then return {} end -- PlantLayer asks past a wood's edge too
	local map = workspace:FindFirstChild("ElysiumMap")
	local state = if map and map:FindFirstChild(name .. "Wood5") then "After" else "Before"
	local id = name .. state
	if stands[id] then return stands[id] end
	local list, t = {}, places.Things and places.Things[name]
	for _, text in if t then { t.Both, t[state] } else {} do
		for row in string.gmatch(text, "[^;]+") do
			local q = string.split(string.sub(row, 2), ",")
			local a, b, turn = tonumber(q[3]), tonumber(q[4]), math.rad(tonumber(q[5]))
			table.insert(list, { g = GROUPS[string.sub(row, 1, 1)], x = tonumber(q[1]), z = tonumber(q[2]), a = a, b = b, c = math.cos(turn), s = -math.sin(turn), turn = turn, size = math.min(a, b), r = math.sqrt(a * a + b * b) })
		end
	end
	stands[id] = list
	return list
end

local lists, building, count = {}, {}, 0
function Floor.stop() groundAt, lists, building, count = nil, {}, {}, 0 end
function Floor.forget(x0, z0, x1, z1)
	if Floor.Changed then Floor.Changed(x0, z0, x1, z1) end -- PlantLayer lays by the same paths, trunks and stones
	if next(lists) == nil and next(building) == nil then return end
	local a, b, c, d = (x0 - LOOK) // TILE, (x1 + LOOK) // TILE, (z0 - LOOK) // TILE, (z1 + LOOK) // TILE
	if (b - a) * (d - c) > 900 then
		lists, building, count = {}, {}, 0
		return
	end
	for cx = a, b do
		for cz = c, d do
			local k = key(cx, cz)
			if lists[k] then lists[k] = nil count -= 1 end
			building[k] = nil
		end
	end
end

-- studs from a spot to the edge of a turned box, seen from above
local function off(q, x, z)
	local dx, dz = x - q.x, z - q.z
	local u, v = math.abs(dx * q.c + dz * q.s) - q.a, math.abs(dz * q.c - dx * q.s) - q.b
	if u < 0 and v < 0 then return 0 end
	u, v = math.max(u, 0), math.max(v, 0)
	return math.sqrt(u * u + v * v)
end

local function world(cx, cz, topY, rest)
	local middle = groundAt((cx + 0.5) * TILE, (cz + 0.5) * TILE, topY) or groundAt((cx + 0.2) * TILE, (cz + 0.3) * TILE, topY) or groundAt((cx + 0.8) * TILE, (cz + 0.7) * TILE, topY)
	if not middle then return nil end
	local size = TILE + 2 * LOOK
	local ways, things = {}, {}
	for _, p in workspace:GetPartBoundsInBox(CFrame.new((cx + 0.5) * TILE, middle.Y, (cz + 0.5) * TILE), Vector3.new(size, 36, size)) do
		local g = if p.Name == "Trunk" then "Trunk" else nil
		local way = not g and pathLike(p)
		if not (g or way) then continue end
		local cf, sz = p.CFrame, p.Size
		local r, l = cf.RightVector, cf.LookVector
		-- the side that lies flattest gives the turn
		local flat = math.sqrt(r.X * r.X + r.Z * r.Z)
		local c, s = 1, 0
		if flat > 0.3 then c, s = r.X / flat, r.Z / flat else local f = math.max(math.sqrt(l.X * l.X + l.Z * l.Z), 1e-3) c, s = -l.Z / f, l.X / f end
		local q = { x = cf.X, z = cf.Z, a = sz.X / 2, b = sz.Z / 2, c = c, s = s, turn = math.atan2(-s, c), size = math.min(sz.X, sz.Z) / 2 }
		if g == "Trunk" then
			q.a = math.clamp(sz.Y * 0.022, 0.5, 3) -- its block holds the limbs too
			q.b = q.a
			local t = p.Parent and Floor.tree(p.Parent.Name)
			if t then
				local foot = cf * Vector3.new(t[1] * sz.X, t[2] * sz.Y, t[3] * sz.Z)
				q.x, q.z, q.a = foot.X, foot.Z, math.max(0.5, t[4] * sz.Y * 0.85)
				q.b = q.a
			end
		end
		if way then table.insert(ways, q) else
			things[g] = things[g] or {}
			table.insert(things[g], q)
		end
	end
	local name = Floor.woodAt((cx + 0.5) * TILE, (cz + 0.5) * TILE)
	for _, q in standing(name) do
		local reach = TILE / 2 + LOOK + q.r
		if math.abs(q.x - (cx + 0.5) * TILE) < reach and math.abs(q.z - (cz + 0.5) * TILE) < reach then
			things[q.g] = things[q.g] or {}
			table.insert(things[q.g], q)
		end
	end
	local ask = { rest = rest }
	function ask.ground(x, z)
		local pos = groundAt(x, z, middle.Y + ABOVE)
		return pos and pos.Y
	end
	local function toYard(x, z)
		local best = 99
		for _, q in places.Yards do best = math.min(best, math.max(0, math.sqrt((x - q.x) ^ 2 + (z - q.z) ^ 2) - q.r)) end
		return best
	end
	function ask.path(x, z)
		local best = toYard(x, z)
		for _, q in ways do best = math.min(best, off(q, x, z)) end
		return best
	end
	function ask.inside(x, z)
		local n = 0
		for i = -1, 1, 2 do
			if Floor.woodAt(x + i * 24, z) == name then n += 0.25 end
			if Floor.woodAt(x, z + i * 24) == name then n += 0.25 end
		end
		return n
	end
	function ask.near(x, z, g, reach)
		if g == "Edge" then
			local d = ask.path(x, z)
			return if d < reach then d else nil
		end
		local best, turn = nil, nil
		for _, q in things[g] or {} do
			local d = off(q, x, z)
			if d < reach and (not best or d < best) then best, turn = d, q.turn end
		end
		return best, turn
	end
	function ask.things(tx, tz, g)
		local found = {}
		for _, q in if g == "Ring" then places.Rings else things[g] or {} do
			if q.x // TILE == tx and q.z // TILE == tz then table.insert(found, q) end
		end
		return found
	end
	return ask
end

Floor.world = function(...) return if groundAt then world(...) else nil end

function Floor.tile(cx, cz, topY, rest)
	local name = groundAt and Floor.woodAt((cx + 0.5) * TILE, (cz + 0.5) * TILE)
	if not name then return nil end
	local k = key(cx, cz)
	if lists[k] then return lists[k] end
	local ask = world(cx, cz, topY, rest)
	if not ask then return nil end -- not there yet: asked again when it arrives
	building[k] = true
	local list = Floor.plants(name, cx, cz, ask)
	if building[k] then
		building[k] = nil
		if count >= 900 then lists, count = {}, 0 end
		count += 1
		lists[k] = list
	end
	return list
end

return Floor

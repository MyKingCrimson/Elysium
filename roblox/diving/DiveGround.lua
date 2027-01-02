--!strict
-- Purpose: the land under the sea: hills, ridges, shelves and a few deliberate drops, laid over the sea's own coarse bed so that a diver has ground in sight almost everywhere; and what stands on it.
-- Dependencies: none (plain numbers: server, client, tests and the drawings read the same land).
-- Public: y(x, z, bed) -> height of the ground; drop(x, z) -> 0..1, inside one of the deep drops; G (the numbers); scene(i, j, land) -> the large things of a square of Scene studs, strewn(i, j, land) -> the small ones of a square of Small studs (lists of Thing); Wide (studs each piece fills).
-- The sea's bed itself is never changed: ships, waves and leviathans go on reading Sea.bed.

local Ground = {}

Ground.G = {
	From = 34, Full = 95, -- studs of water: shallower than From is the shore's own ground (harbours, beaches); from Full on the land is all ours
	Knee = 40, Rise = 58, Ease = 90, -- depth 40 stays 40; the plain at 320 comes up to Knee + Rise
	Hill = { 560, 34 }, Ridge = { 290, 26 }, Knoll = { 104, 11 }, Dune = { 38, 3.2 }, -- studs across, studs high
	Top = 42, Soft = 14, -- no summit comes nearer to the still water than this (ships); how softly it is rounded off
	Drop = { 2100, 0.3, 0.44 }, -- studs across; the noise at which the edge begins and ends: about a tenth of the sea
	Deep = { { 7077, 13775 }, { -6500, 14100 }, { -23200, -17600 } }, DeepFrom = 320, DeepTo = 900, -- places that lie deeper than the new land (H, N, Q): round them the sea keeps its depth
	Whirl = { 9770, 2260, 950, 1500 }, -- the great whirlpool: nothing of ours near it
}
local G = Ground.G
local noise, exp, max, min, abs, clamp, sqrt = math.noise, math.exp, math.max, math.min, math.abs, math.clamp, math.sqrt

local function smooth(from: number, to: number, v: number): number
	local t = clamp((v - from) / (to - from), 0, 1)
	return t * t * (3 - 2 * t)
end

function Ground.drop(x: number, z: number): number
	local most = smooth(G.Drop[2], G.Drop[3], noise(x / G.Drop[1] + 3.7, z / G.Drop[1] - 8.2, 2.3))
	for _, at in G.Deep do
		local dx, dz = x - at[1], z - at[2]
		local r2 = dx * dx + dz * dz
		if r2 < G.DeepTo * G.DeepTo then
			most = max(most, 1 - smooth(G.DeepFrom, G.DeepTo, sqrt(r2)))
		end
	end
	return most
end

function Ground.y(x: number, z: number, bed: number): number
	local d = -bed
	if d <= G.From then
		return bed
	end
	local own = smooth(G.From, G.Full, d)
	local wx, wz = x - G.Whirl[1], z - G.Whirl[2]
	local w2 = wx * wx + wz * wz
	if w2 < G.Whirl[4] * G.Whirl[4] then
		own *= smooth(G.Whirl[3], G.Whirl[4], sqrt(w2))
		if own == 0 then
			return bed
		end
	end
	local knoll = noise(x / G.Knoll[1], z / G.Knoll[1], 5.1) * G.Knoll[2] * 1.6
	local dune = noise(x / G.Dune[1] + z / G.Dune[1] * 0.35, z / G.Dune[1] * 0.6, 7.9) * G.Dune[2] * 1.6
	-- a hill, and over it a crest with two flanks
	local bendX = x + noise(x / 400, z / 400, 9.3) * 120
	local hill = noise(x / G.Hill[1] - 4.4, z / G.Hill[1] + 1.9, 1.7) * G.Hill[2] * 1.7
	local crest = (0.62 - 2.4 * abs(noise(bendX / G.Ridge[1], z / G.Ridge[1], 3.3))) * G.Ridge[2]
	local plain = if d < G.Knee then d else G.Knee + G.Rise * (1 - exp((G.Knee - d) / G.Ease))
	local deep = plain - (hill + crest + knoll)
	local over = G.Top + G.Soft - deep -- rounded off before it comes too near the keels
	if over > 0 then
		deep = G.Top + G.Soft * exp(-over / G.Soft)
	end
	local drop = Ground.drop(x, z)
	if drop > 0 then
		deep += (max(d - knoll * 1.5 - hill * 0.3, deep) - deep) * drop
	end
	return -(d + (deep - dune - d) * own)
end

---------------------------------------------------------------------- what stands on it: the same squares hold the same things for everybody

export type Land = { floor: (number, number) -> number, region: (number, number) -> string, free: (number, number) -> boolean } -- free = no built place here
export type Thing = { kind: string, x: number, y: number, z: number, yaw: number, size: number }
Ground.Scene, Ground.Small, Ground.Lit, Ground.Dark = 150, 27, 112, 135 -- studs; plants that need light end at Lit, what shines by itself begins at Dark
Ground.Wide = { rocks_a = 6, rocks_b = 11, rocks_dark = 7, outcrop_a = 17, outcrop_b = 17, pillars_tall = 17, pillars_low = 16, terrace = 19, steps = 8, tree = 8, grass = 5, kelp = 7, coral_warm = 9, coral_plum = 9, fan_warm = 7, fan_gold = 7, reef_tower = 13, reef_arch = 27, stars = 6, jars = 7, anchor = 11, anchor_bronze = 11, traps = 7, net = 16, lilies = 8, wreck = 25, ribs = 20, bones = 33, tubes_amber = 5, tubes_sea = 5 }

local function hash(a: number, b: number, c: number): number
	return (math.sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453) % 1
end
Ground.hash = hash

-- A scene is a handful of pieces that belong together: piece, where it stands (across the slope, up the slope), turned by, size. turned nil = any way.
type Part = { any }
local vines: { Part }, n = {}, 0
for row = -1, 1 do
	for k = -1, 1 do
		n += 1
		vines[n] = if k == 0 and row ~= 0 then { "steps", 3 * row, row * 25 - 3, 0, 1 } else { "terrace", k * 31 + row * 3, row * 25, 0, 1 }
	end
end
table.insert(vines, { "tree", 50, 12, nil, 1 })
local SCENES: { [string]: { Part } } = {
	vineyard = vines,
	orchard = { { "tree", 0, 0, nil, 1.15 }, { "tree", 27, 9, nil, 0.9 }, { "tree", -24, 14, nil, 1 }, { "tree", 8, 34, nil, 1.1 }, { "tree", -14, -25, nil, 0.85 }, { "jars", 12, -14, nil, 1 }, { "rocks_a", 40, -20, nil, 1 } },
	pillars = { { "pillars_tall", 0, 0, nil, 1 }, { "pillars_tall", 31, 13, nil, 0.8 }, { "pillars_tall", -25, 27, nil, 1.15 }, { "pillars_low", 20, -23, nil, 1 }, { "pillars_low", -14, -29, nil, 0.9 }, { "rocks_dark", -38, -6, nil, 1 } },
	gate = { { "pillars_tall", -29, 0, nil, 1.1 }, { "pillars_tall", 29, 4, nil, 1 }, { "ribs", 0, 2, 0.2, 1.15 }, { "pillars_low", 4, -34, nil, 1 }, { "pillars_low", -6, 34, nil, 0.9 } },
	shelves = { { "outcrop_a", 0, 0, nil, 1.1 }, { "outcrop_a", 34, 14, nil, 0.8 }, { "outcrop_a", -30, 20, nil, 1.3 }, { "rocks_b", 12, -28, nil, 1 }, { "kelp", -18, -14, nil, 1 }, { "kelp", 20, 31, nil, 1.1 } },
	steppes = { { "outcrop_b", 0, 0, nil, 1.2 }, { "outcrop_b", 33, 8, nil, 0.9 }, { "outcrop_b", -34, 12, nil, 1.05 }, { "jars", 14, -24, nil, 1.1 }, { "jars", -16, -22, nil, 0.9 }, { "fan_gold", 28, -18, nil, 1 } },
	reef = { { "reef_tower", -6, 6, nil, 1 }, { "reef_tower", 32, 24, nil, 1.15 }, { "reef_tower", -42, 30, nil, 0.8 }, { "coral_warm", 14, -15, nil, 1.3 }, { "coral_plum", -28, -14, nil, 1.2 }, { "fan_warm", 30, -6, nil, 1.1 } },
	arch = { { "reef_arch", 0, 0, 0, 1.1 }, { "reef_tower", 42, 12, nil, 0.9 }, { "coral_warm", -14, -18, nil, 1.2 }, { "coral_warm", 18, -14, nil, 1 }, { "fan_gold", 2, 20, nil, 1.2 } },
	anchors = { { "anchor", 0, 0, nil, 1 }, { "anchor", 27, 16, nil, 1.25 }, { "anchor", -29, 9, nil, 0.9 }, { "anchor", 6, 36, nil, 1.1 }, { "anchor_bronze", -18, -27, nil, 1.35 }, { "rocks_a", 24, -18, nil, 1 } },
	nets = { { "net", -18, 0, 0, 1 }, { "net", 20, 7, -0.25, 1 }, { "net", 2, 32, 0.15, 1 }, { "traps", 2, -14, nil, 1.1 }, { "traps", -28, 20, nil, 1 }, { "anchor", 34, -18, nil, 0.7 } },
	quay = { { "traps", -12, 4, nil, 1.2 }, { "traps", 9, -9, nil, 1 }, { "anchor", 20, 12, nil, 0.8 }, { "jars", -4, 19, nil, 1 }, { "jars", -26, -12, nil, 0.9 }, { "anchor", -34, 18, nil, 0.65 }, { "ribs", 34, -24, nil, 0.8 } },
	wreck = { { "wreck", 0, 0, nil, 1.15 }, { "rocks_b", 33, 15, nil, 0.9 }, { "anchor", -31, -10, nil, 0.8 }, { "jars", 15, -25, nil, 0.9 } },
	bones = { { "bones", 0, 0, nil, 1.1 }, { "stars", 10, -15, nil, 1 }, { "rocks_b", -32, 22, nil, 1 } },
	moraine = { { "rocks_b", 0, 0, nil, 1.7 }, { "rocks_b", 32, 10, nil, 1.1 }, { "rocks_a", -23, -10, nil, 1.3 }, { "rocks_b", -28, 24, nil, 1.35 }, { "stars", 16, -17, nil, 1 }, { "outcrop_a", 12, 38, nil, 1 } },
	lights = { { "tubes_amber", 0, 0, nil, 1.5 }, { "tubes_sea", 15, 9, nil, 1.2 }, { "tubes_amber", -17, 14, nil, 1 }, { "lilies", 26, -8, nil, 1.1 }, { "lilies", -28, -7, nil, 1.3 }, { "rocks_dark", 6, 24, nil, 1.2 } },
}
-- What a region's ground is made of. scenes = the large groups; green = what grows in the thickets; bare = what lies between them.
local KINDS: { [string]: { scenes: { string }, green: { string }, bare: { string }, full: number, finds: number } } = {
	orchard = { scenes = { "vineyard", "orchard", "vineyard", "shelves", "wreck" }, green = { "grass", "kelp", "grass", "grass", "fan_gold" }, bare = { "rocks_a", "jars", "grass", "stars" }, full = 0.86, finds = 0.4 },
	storm = { scenes = { "pillars", "gate", "pillars", "wreck", "pillars" }, green = { "kelp", "rocks_dark", "grass", "coral_plum" }, bare = { "rocks_dark", "pillars_low", "stars" }, full = 0.9, finds = 0.4 },
	north = { scenes = { "moraine", "bones", "moraine", "shelves", "wreck" }, green = { "kelp", "rocks_a", "tubes_sea", "grass" }, bare = { "stars", "rocks_a", "rocks_b" }, full = 0.84, finds = 0.4 },
	reefs = { scenes = { "reef", "arch", "reef", "reef", "wreck" }, green = { "coral_warm", "fan_warm", "coral_plum", "grass", "fan_gold" }, bare = { "stars", "coral_warm", "rocks_a", "grass" }, full = 0.94, finds = 0.4 },
	south = { scenes = { "steppes", "steppes", "bones", "wreck" }, green = { "fan_gold", "grass", "coral_plum", "tubes_amber" }, bare = { "jars", "rocks_a", "stars" }, full = 0.86, finds = 0.4 },
	cradle = { scenes = { "anchors", "wreck", "shelves", "anchors" }, green = { "grass", "kelp", "fan_gold", "grass" }, bare = { "rocks_a", "jars", "stars" }, full = 0.86, finds = 0.4 },
	bay = { scenes = { "nets", "nets", "orchard", "wreck" }, green = { "grass", "grass", "kelp" }, bare = { "traps", "rocks_a", "stars" }, full = 0.8, finds = 0.4 },
}
-- Under a town's keels: what sailors drop and lose. Nothing here stands tall.
-- The still water round the great whirlpool: what it has drawn in and let go of.
KINDS.sunless = { scenes = { "pillars", "wreck", "lights", "bones" }, green = { "tubes_sea", "rocks_dark", "lilies" }, bare = { "rocks_dark", "stars", "anchor" }, full = 0.85, finds = 0.9 }
KINDS.harbour = { scenes = { "quay", "quay", "wreck" }, green = { "grass", "grass", "kelp" }, bare = { "traps", "jars", "anchor", "stars", "rocks_a" }, full = 0.95, finds = 0.4 }
local HARBOURS = { { -5983, 5214, 620 }, { 4660, -3450, 620 } } -- Hearthholm, Siren's End: x, z, reach
local NIGHT = { scenes = { "lights", "bones", "lights", "wreck" }, green = { "lilies", "tubes_sea", "tubes_amber" }, bare = { "rocks_dark", "stars", "lilies" }, full = 0.8, finds = 0.5 }
local NEEDS = { terrace = 32, steps = 32, tree = 42, kelp = 46, reef_tower = 72, reef_arch = 70, net = 46, pillars_tall = 66, pillars_low = 28, wreck = 58, anchor = 46, anchor_bronze = 46, lilies = 52, outcrop_a = 46, outcrop_b = 46, ribs = 36, bones = 40, rocks_b = 30, rocks_dark = 24, fan_warm = 24, fan_gold = 24, coral_warm = 20, coral_plum = 20, tubes_amber = 28, tubes_sea = 28, traps = 24, jars = 20, rocks_a = 16 } -- studs of water over the ground before it may stand there (anything else: 9): its own height and 20 over it: nothing breaks the surface, nothing hard reaches a keel
local PLANT = { grass = true, kelp = true, tree = true, terrace = false }

local function deepOf(y: number, chance: number): boolean -- dark ground? between Lit and Dark both kinds mix
	return -y > Ground.Lit + (Ground.Dark - Ground.Lit) * chance
end

local function kindOf(land: Land, x: number, z: number)
	for _, h in HARBOURS do
		if (x - h[1]) ^ 2 + (z - h[2]) ^ 2 < h[3] * h[3] then
			return KINDS.harbour
		end
	end
	return KINDS[land.region(x, z)] or KINDS.orchard
end

local function set(list: { Thing }, land: Land, kind: string, x: number, z: number, yaw: number, size: number)
	local y = land.floor(x, z)
	if -y < (NEEDS[kind] or 9) * size or not land.free(x, z) or PLANT[kind] and -y > Ground.Dark then
		return
	end
	-- it stands as deep in the slope as its lower side needs
	local r = Ground.Wide[kind] * size * 0.55
	local low = min(land.floor(x + r, z), land.floor(x - r, z), land.floor(x, z + r), land.floor(x, z - r))
	table.insert(list, { kind = kind, x = x, y = y - min((y - low) * 0.5, 4), z = z, yaw = yaw, size = size })
end

function Ground.scene(i: number, j: number, land: Land): { Thing }
	local list: { Thing } = {}
	local s = Ground.Scene
	local x, z = (i + 0.3 + 0.4 * hash(i, j, 1)) * s, (j + 0.3 + 0.4 * hash(i, j, 2)) * s
	local y = land.floor(x, z)
	if y > -24 or not land.free(x, z) then
		return list
	end
	local own = if deepOf(y, hash(i, j, 3)) then NIGHT else kindOf(land, x, z)
	if hash(i, j, 4) > own.full then
		return list
	end
	local name = own.scenes[1 + math.floor(hash(i, j, 5) * #own.scenes)]
	if (name == "wreck" or name == "bones") and hash(i, j, 7) > own.finds then -- a ship or a whale is a find, not a stone
		name = own.scenes[1]
	end
	local parts = SCENES[name]
	-- it lies along the slope: walls and rows follow the ground's own lines
	local gx, gz = land.floor(x + 14, z) - land.floor(x - 14, z), land.floor(x, z + 14) - land.floor(x, z - 14)
	local turn = if gx * gx + gz * gz > 4 then math.atan2(gx, gz) else hash(i, j, 6) * 2 * math.pi
	local c, sn = math.cos(turn), math.sin(turn)
	for k, part in parts do
		local px, pz = x + part[2] * c + part[3] * sn, z - part[2] * sn + part[3] * c
		set(list, land, part[1], px, pz, turn + (part[4] or hash(i, j, 10 + k) * 2 * math.pi), part[5] * (0.92 + 0.16 * hash(i, j, 30 + k)))
	end
	return list
end

-- near = the large things round here (scene of this square and its neighbours): the small ones leave them room.
function Ground.strewn(i: number, j: number, land: Land, near: { Thing }): { Thing }
	local list: { Thing } = {}
	local s = Ground.Small
	local x, z = (i + 0.15 + 0.7 * hash(i, j, 41)) * s, (j + 0.15 + 0.7 * hash(i, j, 42)) * s
	local y = land.floor(x, z)
	if y > -9 or not land.free(x, z) then
		return list
	end
	local own = if deepOf(y, hash(i, j, 43)) then NIGHT else kindOf(land, x, z)
	local thick = noise(x / 130, z / 130, 12.6) + 0.5 -- thickets and clearings
	local h = hash(i, j, 44)
	local from = if thick > 0.5 then own.green else own.bare
	local most = if thick > 0.62 then 3 elseif thick > 0.5 then 2 elseif h < 0.62 then 1 else 0
	local main = from[1 + math.floor(hash(math.floor(x / 70), math.floor(z / 70), 45) * #from)] -- neighbours are of one kind, as plants are
	for k = 1, most do
		local kind = if k == 1 or hash(i, j, 50 + k) < 0.5 then main else from[1 + math.floor(hash(i, j, 60 + k) * #from)]
		local px, pz = x + (hash(i, j, 70 + k) - 0.5) * 20, z + (hash(i, j, 80 + k) - 0.5) * 20
		local size = 0.7 + 0.75 * hash(i, j, 90 + k) ^ 1.6
		local room = true
		for _, t in near do
			local r = (Ground.Wide[t.kind] * t.size + Ground.Wide[kind] * size) * 0.85
			if (t.x - px) ^ 2 + (t.z - pz) ^ 2 < r * r then
				room = false
				break
			end
		end
		for _, t in list do
			local r = (Ground.Wide[t.kind] * t.size + Ground.Wide[kind] * size) * 0.6
			if (t.x - px) ^ 2 + (t.z - pz) ^ 2 < r * r then
				room = false
				break
			end
		end
		if room then
			set(list, land, kind, px, pz, hash(i, j, 100 + k) * 2 * math.pi, size)
		end
	end
	return list
end

return Ground

--!strict
-- Purpose: the land under the sea: hills, ridges, shelves and a few deliberate drops, laid over the sea's own coarse bed so that a diver has ground in sight almost everywhere; and what stands on it.
-- Dependencies: none (plain numbers: server, client, tests and the drawings read the same land).
-- Public: y(x, z, bed) -> height of the ground; way(x, z) -> 1 in a ships' channel; drop(x, z) -> 0..1, inside one of the deep drops; G (the numbers); scene(i, j, land) -> the large things of a square of Scene studs, strewn(i, j, land, near) -> the small ones of a square of Small studs, fine(i, j, land) -> pebbles and shells of a square of Fine studs (lists of Thing); crawler(i, j, land) -> who lives on the ground of a square of Crawl studs; flow(x, z) -> which way the weed is pulled; Wide (studs each piece fills).
-- The sea's bed itself is never changed: ships, waves and leviathans go on reading Sea.bed.

local Ground = {}

Ground.G = {
	From = 34, Full = 95, -- studs of water: shallower than From is the shore's own ground (harbours, beaches); from Full on the land is all ours
	Knee = 40, Rise = 58, Ease = 90, -- depth 40 stays 40; the plain at 320 comes up to Knee + Rise
	Hill = { 560, 34 }, Ridge = { 290, 22 }, Knoll = { 104, 11 }, -- studs across, studs high
	Top = 42, Soft = 14, -- no summit comes nearer to the still water than this (ships); how softly it is rounded off
	Drop = { 2100, 0.34, 0.385 }, -- studs across; the noise at which the brink begins and ends: about a tenth of the sea, and its edge breaks off within some sixty studs
	Deep = { { 7077, 13775 }, { -6500, 14100 }, { -23200, -17600 } }, DeepFrom = 320, DeepTo = 900, -- places that lie deeper than the new land (H, N, Q): round them the sea keeps its depth
	Whirl = { 9770, 2260, 950, 1500 }, -- the great whirlpool: nothing of ours near it
	Ways = { { -8700, -6950, 6200, 6500 } }, WayEdge = 120, -- channels dug for ships (x from, to, z from, to): the ground is the sea's own there and nothing stands up from it. Hearthholm's bar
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

function Ground.way(x: number, z: number): number -- 1 in a ships' channel, 0 from WayEdge studs beside it
	local most = 0
	for _, w in G.Ways do
		local dx, dz = max(w[1] - x, x - w[2], 0), max(w[3] - z, z - w[4], 0)
		most = max(most, 1 - smooth(0, G.WayEdge, sqrt(dx * dx + dz * dz)))
	end
	return most
end

function Ground.y(x: number, z: number, bed: number): number
	local d = -bed
	if d <= G.From then
		return bed
	end
	local own = smooth(G.From, G.Full, d) * (1 - Ground.way(x, z))
	if own == 0 then
		return bed
	end
	local wx, wz = x - G.Whirl[1], z - G.Whirl[2]
	local w2 = wx * wx + wz * wz
	if w2 < G.Whirl[4] * G.Whirl[4] then
		own *= smooth(G.Whirl[3], G.Whirl[4], sqrt(w2))
		if own == 0 then
			return bed
		end
	end
	local knoll = noise(x / G.Knoll[1], z / G.Knoll[1], 5.1) * G.Knoll[2] * 1.6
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
	return -(d + (deep - d) * own)
end

---------------------------------------------------------------------- what stands on it: the same squares hold the same things for everybody

export type Land = { floor: (number, number) -> number, region: (number, number) -> string, free: (number, number) -> boolean } -- free = no built place here
export type Thing = { kind: string, x: number, y: number, z: number, yaw: number, size: number, lean: number, gx: number, gz: number, tone: number?, build: { number }?, down: number? }
Ground.Scene, Ground.Small, Ground.Fine, Ground.Lit, Ground.Dark = 150, 27, 11, 112, 135 -- studs; Fine = the squares of what is only seen close by; plants that need light end at Lit, what shines by itself begins at Dark
Ground.Wide = { rocks_a = 6, rocks_b = 11, rocks_dark = 7, outcrop_a = 17, outcrop_b = 17, pillars_tall = 17, pillars_low = 16, terrace = 19, steps = 8, tree = 8, grass = 5, kelp = 7, coral_warm = 9, coral_plum = 9, fan_warm = 7, fan_gold = 7, reef_tower = 13, reef_arch = 27, stars = 6, jars = 7, anchor = 11, anchor_bronze = 11, traps = 7, net = 16, lilies = 8, wreck = 25, ribs = 20, bones = 33, tubes_amber = 5, tubes_sea = 5, drift = 10, ripples = 11, mounds = 7, gravel = 8, pebbles = 3, shells = 2.5, tuft = 2, crab = 2, flatfish = 3, clam = 2.5,
	longship = 28, logs = 16, cottage = 17, great_stones = 20, gondola = 14, tree_dead = 8, tree_picked = 9, press = 9 }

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
	pillars = { { "pillars_tall", 0, 0, nil, 1 }, { "pillars_tall", 31, 13, nil, 0.8 }, { "pillars_tall", -25, 27, nil, 1.15 }, { "pillars_low", 20, -23, nil, 1 }, { "pillars_low", -14, -29, nil, 0.9 }, { "rocks_dark", -38, -6, nil, 1 }, { "pillars_tall", 56, -14, nil, 0.55 }, { "pillars_tall", 4, 54, nil, 0.95 }, { "pillars_low", -52, 30, nil, 1.1 }, { "pillars_tall", -58, 4, nil, 0.7 } },
	gate = { { "pillars_tall", -29, 0, nil, 1.1 }, { "pillars_tall", 29, 4, nil, 1 }, { "ribs", 0, 2, 0.2, 1.15 }, { "pillars_low", 4, -34, nil, 1 }, { "pillars_low", -6, 34, nil, 0.9 } },
	shelves = { { "outcrop_a", 0, 0, nil, 1.1 }, { "outcrop_a", 34, 14, nil, 0.8 }, { "outcrop_a", -30, 20, nil, 1.3 }, { "rocks_b", 12, -28, nil, 1 }, { "kelp", -18, -14, nil, 1 }, { "kelp", 20, 31, nil, 1.1 } },
	steppes = { { "outcrop_b", 0, 0, nil, 1.2 }, { "outcrop_b", 33, 8, nil, 0.9 }, { "outcrop_b", -34, 12, nil, 1.05 }, { "jars", 14, -24, nil, 1.1 }, { "jars", -16, -22, nil, 0.9 }, { "fan_gold", 28, -18, nil, 1 } },
	reef = { { "reef_tower", -6, 6, nil, 1 }, { "reef_tower", 24, 20, nil, 1.15 }, { "reef_tower", -30, 22, nil, 0.8 } }, -- the corals round them are the bank's: see strewn
	arch = { { "reef_arch", 0, 0, 0, 1.1 }, { "reef_tower", 42, 12, nil, 0.9 } },
	anchors = { { "anchor", 0, 0, nil, 1 }, { "anchor", 27, 16, nil, 1.25 }, { "anchor", -29, 9, nil, 0.9 }, { "anchor", 6, 36, nil, 1.1 }, { "anchor_bronze", -18, -27, nil, 1.35 }, { "rocks_a", 24, -18, nil, 1 } },
	nets = { { "net", -18, 0, 0, 1 }, { "net", 20, 7, -0.25, 1 }, { "net", 2, 32, 0.15, 1 }, { "traps", 2, -14, nil, 1.1 }, { "traps", -28, 20, nil, 1 }, { "anchor", 34, -18, nil, 0.7 } },
	quay = { { "traps", -12, 4, nil, 1.2 }, { "traps", 9, -9, nil, 1 }, { "anchor", 20, 12, nil, 0.8 }, { "jars", -4, 19, nil, 1 }, { "jars", -26, -12, nil, 0.9 }, { "rocks_a", -34, 18, nil, 0.9 }, { "ribs", 34, -24, nil, 0.8 } },
	wreck = { { "wreck", 0, 0, nil, 1.15 }, { "rocks_b", 33, 15, nil, 0.9 }, { "anchor", -31, -10, nil, 0.8 }, { "jars", 15, -25, nil, 0.9 } },
	longship = { { "longship", 0, 0, nil, 1.1 }, { "rocks_b", 36, 15, nil, 0.9 }, { "anchor", -33, -12, nil, 0.7 }, { "logs", -3, -22, 1.05, 0.95 } },
	gondola = { { "gondola", 0, 0, nil, 1.1 }, { "jars", 17, -9, nil, 1 }, { "rocks_a", -24, 10, nil, 1 } },
	logs = { { "logs", 0, 0, nil, 1.1 }, { "logs", 26, 20, nil, 0.85 }, { "rocks_a", -26, 12, nil, 1 }, { "kelp", 10, -20, nil, 1 } },
	farm = { { "cottage", 0, 0, 0, 1.1 }, { "press", 24, -6, nil, 1 }, { "tree_picked", 33, 14, nil, 1.1 }, { "tree_dead", -28, 14, nil, 0.95 }, { "tree_dead", 36, -22, nil, 0.85 }, { "jars", 12, -18, nil, 0.9 }, { "rocks_dark", -24, -18, nil, 0.8 } },
	deadorchard = { { "tree_picked", 0, 0, nil, 1.15 }, { "tree_dead", 26, 3, nil, 0.95 }, { "tree_dead", -26, -3, nil, 1 }, { "tree_dead", 2, 27, nil, 1.05 }, { "tree_dead", 28, 30, nil, 0.9 }, { "tree_dead", -24, 25, nil, 1.1 }, { "tubes_sea", 12, -15, nil, 1 }, { "lilies", -38, 8, nil, 0.9 } }, -- planted in rows, once
	stones = { { "great_stones", 0, 0, 0, 1.1 }, { "great_stones", 42, 12, nil, 0.7 }, { "jars", -26, -14, nil, 1 }, { "fan_gold", 20, -24, nil, 1 }, { "rocks_a", -32, 16, nil, 1 } },
	keel = { { "ribs", 0, 0, nil, 1.2 }, { "rocks_dark", 28, 12, nil, 1.1 }, { "anchor", -28, -8, nil, 1 }, { "rocks_dark", -18, 20, nil, 0.9 } },
	bones = { { "bones", 0, 0, nil, 1.1 }, { "stars", 10, -15, nil, 1 }, { "rocks_b", -32, 22, nil, 1 } },
	moraine = { { "rocks_b", 0, 0, nil, 1.7 }, { "rocks_b", 32, 10, nil, 1.1 }, { "rocks_a", -23, -10, nil, 1.3 }, { "rocks_b", -28, 24, nil, 1.35 }, { "stars", 16, -17, nil, 1 }, { "outcrop_a", 12, 38, nil, 1 } },
	lights = { { "tubes_amber", 0, 0, nil, 1.5 }, { "tubes_sea", 15, 9, nil, 1.2 }, { "tubes_amber", -17, 14, nil, 1 }, { "lilies", 26, -8, nil, 1.1 }, { "lilies", -28, -7, nil, 1.3 }, { "rocks_dark", 6, 24, nil, 1.2 } },
}
-- What a region's ground is made of. scenes = the large groups; green = what grows in the thickets; bare = what lies between them.
local KINDS: { [string]: { scenes: { string }, green: { string }, bare: { string }, full: number, finds: number } } = {
	-- what lies in a sea fell from the land and the ships above it (sourcebook, Book VII and IX); wine = round the River of Wine's mouth only
	wine = { scenes = { "vineyard", "vineyard", "gondola", "shelves", "wreck" }, green = { "grass", "kelp", "grass", "grass", "fan_gold" }, bare = { "rocks_a", "jars", "grass", "stars" }, full = 0.9, finds = 0.5 },
	orchard = { scenes = { "shelves", "orchard", "logs", "shelves", "wreck" }, green = { "grass", "kelp", "grass", "grass", "fan_gold" }, bare = { "rocks_a", "jars", "grass", "stars" }, full = 0.86, finds = 0.4 },
	storm = { scenes = { "pillars", "gate", "pillars", "keel", "logs" }, green = { "kelp", "rocks_dark", "grass", "coral_plum" }, bare = { "rocks_dark", "pillars_low", "stars" }, full = 0.9, finds = 0.4 }, -- ships of iron and oak that sailed without leave; pine from the river ports
	north = { scenes = { "moraine", "longship", "bones", "logs", "moraine" }, green = { "kelp", "rocks_a", "tubes_sea", "grass" }, bare = { "stars", "rocks_a", "rocks_b" }, full = 0.84, finds = 0.5 }, -- Dalbry's longships, Axholm's timber
	reefs = { scenes = { "reef", "arch", "reef", "reef", "longship" }, green = { "grass", "fan_warm", "kelp", "grass" }, bare = { "stars", "stars", "rocks_a", "grass" }, full = 0.94, finds = 0.4 }, -- Onsrun's white oak
	south = { scenes = { "stones", "steppes", "stones", "bones" }, green = { "fan_gold", "grass", "coral_plum", "tubes_amber" }, bare = { "jars", "rocks_a", "stars" }, full = 0.86, finds = 0.4 }, -- the builders before the ash
	cradle = { scenes = { "anchors", "bones", "shelves", "anchors" }, green = { "grass", "kelp", "fan_gold", "grass" }, bare = { "rocks_a", "jars", "stars" }, full = 0.86, finds = 0.5 }, -- Siren's End lives on bones
	bay = { scenes = { "nets", "nets", "logs", "orchard" }, green = { "grass", "grass", "kelp" }, bare = { "traps", "rocks_a", "stars" }, full = 0.8, finds = 0.4 },
	sunless = { scenes = { "farm", "deadorchard", "lights", "farm", "deadorchard", "bones" }, green = { "tubes_sea", "rocks_dark", "lilies" }, bare = { "rocks_dark", "stars", "jars" }, full = 0.9, finds = 0.5 }, -- the East Orchard, drowned a hundred years ago
}
KINDS.harbour = { scenes = { "quay", "quay", "wreck" }, green = { "grass", "grass", "kelp" }, bare = { "traps", "jars", "traps", "stars", "rocks_a" }, full = 0.95, finds = 0.4 } -- under a town's keels: what sailors drop and lose; nothing here stands tall
local WINE = { -9800, 2600, 3400 } -- the River of Wine's mouth and how far its drowned vineyards reach
local FINDS = { wreck = true, bones = true, longship = true, gondola = true }
local HARBOURS = { { -5983, 5214, 620 }, { 4660, -3450, 620 } } -- Hearthholm, Siren's End: x, z, reach
-- Below the brink: almost nothing, and what there is stands alone.
local DROP = { scenes = { "bones", "bones" }, green = { "rocks_dark" }, bare = { "rocks_dark", "lilies" }, full = 0.25, finds = 0.6 }
local NIGHT = { scenes = { "lights", "bones", "lights", "wreck" }, green = { "tubes_sea", "lilies", "tubes_amber", "tubes_sea" }, bare = { "tubes_amber", "rocks_dark", "stars", "lilies", "tubes_sea" }, full = 0.86, finds = 0.5 }
local NEEDS = { longship = 50, logs = 28, cottage = 40, great_stones = 38, gondola = 44, tree_dead = 44, tree_picked = 46, press = 34, terrace = 32, steps = 32, tree = 42, kelp = 46, reef_tower = 72, reef_arch = 70, net = 46, pillars_tall = 66, pillars_low = 28, wreck = 58, anchor = 46, anchor_bronze = 46, lilies = 52, outcrop_a = 46, outcrop_b = 46, ribs = 36, bones = 40, rocks_b = 30, rocks_dark = 24, fan_warm = 24, fan_gold = 24, coral_warm = 20, coral_plum = 20, tubes_amber = 28, tubes_sea = 28, traps = 24, jars = 20, rocks_a = 16 } -- studs of water over the ground before it may stand there (anything else: 9): its own height and 20 over it: nothing breaks the surface, nothing hard reaches a keel
local PLANT = { grass = true, kelp = true, tree = true, terrace = false }

-- The skin of each sea's ground: what lies everywhere (wide), and what is only seen close by (fine).
type Skin = { wide: { string }, fine: { string } }
-- (the first pebbles and shells read as flat shards in the game: out until they have better models)
local SKINS: { [string]: Skin } = {
	orchard = { wide = { "drift", "mounds" }, fine = { "tuft", "tuft", "stars" } },
	storm = { wide = { "drift", "gravel" }, fine = { "stars", "tuft" } },
	sunless = { wide = { "mounds", "drift" }, fine = { "tuft", "tuft", "stars" } },
	north = { wide = { "drift", "gravel", "mounds" }, fine = { "tuft", "tuft", "stars" } },
	reefs = { wide = { "drift" }, fine = { "tuft", "tuft", "stars" } },
	south = { wide = { "drift", "drift", "mounds" }, fine = { "tuft", "tuft", "stars" } },
	cradle = { wide = { "drift", "mounds" }, fine = { "tuft", "tuft", "stars" } },
	bay = { wide = { "mounds", "drift" }, fine = { "tuft", "tuft", "stars" } },
}
local BLACK: Skin = { wide = { "mounds", "mounds", "drift" }, fine = { "stars" } } -- mud
Ground.Tinted = { drift = true, ripples = true, mounds = true, gravel = true } -- these take the colour of the ground they lie on
local LIES = { drift = true, ripples = true, mounds = true, gravel = true, pebbles = true, shells = true, tuft = true, stars = true, crab = true, flatfish = true, clam = true } -- follows the slope
Ground.Lies = LIES
local HEAP = { great_stones = 0.9, tree_dead = 0.9, tree_picked = 0.55, press = 0.6, rocks_a = 1.3, rocks_b = 1.25, rocks_dark = 1.3, outcrop_a = 1.2, outcrop_b = 1.2, pillars_tall = 1.1, pillars_low = 1.1, steps = 0.9, reef_tower = 1.35, coral_warm = 1.1, coral_plum = 1.1, fan_warm = 0.9, fan_gold = 0.9, jars = 1.25, anchor = 0.9, anchor_bronze = 0.9, traps = 1.2, ribs = 0.8, tubes_amber = 1.4, tubes_sea = 1.4, tree = 0.9 } -- sand heaped against it, times its own width
local FEET = { bones = { { -12, 5, 10 }, { 9, -6, 10 }, { 24, 3, 9 }, { -26, 0, 8 } }, reef_arch = { { -25, 0, 14 }, { 25, 0, 14 } }, net = { { -15, 0, 5 }, { 0, -3.5, 5 }, { 15, 1, 5 } },
	longship = { { -17, 6, 10 }, { -3, 8, 9 }, { 13, -7, 11 }, { -6, -8, 10 }, { 26, -2, 11 } }, wreck = { { -13, 8, 9 }, { 13, -8, 10 } }, gondola = { { -10, 3, 6.5 }, { 4, 5, 6 }, { 10, -4, 5 }, { -6, -5.5, 5 } }, logs = { { -10, 6, 7 }, { 9, -6, 7 } }, cottage = { { -11, -8, 9 }, { 11, 7, 9 }, { -12, 8, 7 } } } -- where a thing with feet stands: x, z, width of the heap
local LEAN = { anchor = 0.12, anchor_bronze = 0.12, tubes_amber = 0.3, tubes_sea = 0.3, lilies = 0.16, pillars_tall = 0.07, pillars_low = 0.1, traps = 0.2, reef_tower = 0.06, tree = 0.1, tree_dead = 0.1, gondola = 0.12 } -- at most so far out of the upright
local BENDS = { orchard = 0.14, storm = 0.5, reefs = 0.16, north = 0.3, bay = 0.1 } -- how far the current lays the weed over

-- Corals and sea fans are never twice the same: most wear a plain soft colour of their sea (tone = which of ElysiumTheme.Dive.Growth, as a share 0..1) instead of their picture, and each has its own build (broad, high, deep).
local GROWTH = { coral_warm = 0.5, coral_plum = 0.5, fan_warm = 0.85, fan_gold = 1 }
local BUILDS = {
	fan = { { 1, 1, 1 }, { 1.2, 1.05, 0.3 }, { 1.1, 1.2, 0.35 }, { 0.75, 1.35, 0.75 }, { 1.3, 0.55, 1.25 } }, -- a bush, two flat fans, a whip, a low cushion
	coral = { { 1, 1, 1 }, { 0.8, 1.45, 0.8 }, { 1.3, 0.7, 1.2 } },
}
Ground.Growth = GROWTH

-- A reef is banks: many corals of one kind side by side, tall in the middle, low at the rim, with lanes of sand between.
local BANK = { Across = 78, Along = 132, Bend = 60, Share = 0.27, Ring = 52, Lane = 50, Gap = 0.055, From = 0.42, Core = 0.74, Rim = 0.56, Patch = 40, Same = 0.74 } -- studs across and along a bank; how much of the ground they take; how far a bank reaches round the towers of a scene; how far apart the lanes lie and how wide they are; from which value corals stand, where the tall ones begin and the low rim ends; one kind a patch of so many studs, and this share of it
local BANKS = { "coral_warm", "coral_plum", "coral_warm", "fan_warm", "coral_plum" }
function Ground.bank(x: number, z: number): number -- 0 sand .. 1 the middle of a bank
	local bend = noise(x / 170, z / 170, 15.5) * BANK.Bend
	local v = noise((x + bend) / BANK.Across, (z + bend) / BANK.Along, 17.3) * 1.5 + BANK.Share
	local s = Ground.Scene
	local i, j = math.floor(x / s), math.floor(z / s)
	local own = KINDS.reefs
	if hash(i, j, 4) <= own.full then
		local name = own.scenes[1 + math.floor(hash(i, j, 5) * #own.scenes)]
		if name ~= "longship" then
			local cx, cz = (i + 0.3 + 0.4 * hash(i, j, 1)) * s, (j + 0.3 + 0.4 * hash(i, j, 2)) * s
			v = max(v, 1.15 * (1 - sqrt((x - cx) ^ 2 + (z - cz) ^ 2) / BANK.Ring))
		end
	end
	return clamp(v, 0, 1) * smooth(BANK.Gap * 0.4, BANK.Gap * 1.6, abs(noise(x / BANK.Lane, z / BANK.Lane, 19.1)))
end
local function grow(t: Thing)
	local plain = GROWTH[t.kind]
	if plain then
		if hash(t.x, t.z, 21) < plain then
			local near = hash(math.floor(t.x / 42), math.floor(t.z / 42), 22) -- neighbours often share a colour
			t.tone = if hash(t.x, t.z, 23) < 0.55 then near else hash(t.x, t.z, 24)
		end
		local list = if string.sub(t.kind, 1, 3) == "fan" then BUILDS.fan else BUILDS.coral
		local b = list[1 + math.floor(hash(t.x, t.z, 25) * #list)]
		t.build = { b[1] * (0.86 + 0.28 * hash(t.x, t.z, 26)), b[2] * (0.84 + 0.32 * hash(t.x, t.z, 27)), b[3] * (0.86 + 0.28 * hash(t.x, t.z, 28)) }
	end
end

function Ground.flow(x: number, z: number): number -- which way the weed is pulled
	return noise(x / 1400, z / 1400, 6.6) * 5
end

local function kindAt(land: Land, x: number, z: number, skins: any, night: any): any
	return if night then BLACK else skins[land.region(x, z)] or skins.orchard
end

local function deepOf(y: number, chance: number): boolean -- dark ground? between Lit and Dark both kinds mix
	return -y > Ground.Lit + (Ground.Dark - Ground.Lit) * chance
end

local function kindOf(land: Land, x: number, z: number)
	for _, h in HARBOURS do
		if (x - h[1]) ^ 2 + (z - h[2]) ^ 2 < h[3] * h[3] then
			return KINDS.harbour
		end
	end
	local region = land.region(x, z)
	if region == "orchard" and (x - WINE[1]) ^ 2 + (z - WINE[2]) ^ 2 < WINE[3] * WINE[3] then
		return KINDS.wine
	end
	return KINDS[region] or KINDS.orchard
end

local function put(list: { Thing }, land: Land, kind: string, x: number, z: number, yaw: number, size: number, down: number?, lean: number?): Thing
	local gx, gz = (land.floor(x + 5, z) - land.floor(x - 5, z)) / 10, (land.floor(x, z + 5) - land.floor(x, z - 5)) / 10
	local t = { kind = kind, x = x, y = land.floor(x, z) - (down or 0), z = z, yaw = yaw, size = size, lean = lean or 0, gx = gx, gz = gz }
	table.insert(list, t)
	return t
end

-- A heap is stiff and the ground bends away under it: it goes down until its rim is in the sand all round, or there is no dark gap under its edge.
local RIM = { Out = 11, Skirt = 0.9, Most = 2.6 } -- studs at size 1: how far out the rim lies, how deep it reaches by itself, how far down the heap may go
local function bed(t: Thing, land: Land): boolean
	local r, gap = RIM.Out * t.size, 0
	for k = 0, 7 do
		local dx, dz = r * math.cos(k * math.pi / 4), r * math.sin(k * math.pi / 4)
		gap = max(gap, t.y + t.gx * dx + t.gz * dz - land.floor(t.x + dx, t.z + dz))
	end
	t.down = max(gap - RIM.Skirt * t.size, 0)
	return t.down :: number <= RIM.Most * t.size
end

local function set(list: { Thing }, land: Land, kind: string, x: number, z: number, yaw: number, size: number, close: boolean?): Thing? -- close = it stands among others, without a heap of its own
	local y = land.floor(x, z)
	if -y < (NEEDS[kind] or 9) * size or not land.free(x, z) or PLANT[kind] and -y > Ground.Dark or not LIES[kind] and Ground.way(x, z) > 0 then
		return nil
	end
	local steep = not close and (HEAP[kind] or FEET[kind])
	-- it stands as deep in the slope as its lower side needs
	local r = Ground.Wide[kind] * size * 0.55
	local low = min(land.floor(x + r, z), land.floor(x - r, z), land.floor(x, z + r), land.floor(x, z - r))
	if y - low > r * 1.3 then
		return nil -- on a wall nothing stands
	end
	local lean = (LEAN[kind] or 0) * (hash(x, z, 3) * 2 - 1)
	if kind == "anchor" or kind == "anchor_bronze" then -- it has fallen over, or at least half: upright they look like crosses on graves
		lean = LEAN[kind] * (if lean < 0 then -1 else 1) * (0.7 + 0.3 * hash(x, z, 7))
	end
	if PLANT[kind] and kind ~= "tree" then
		yaw, lean = Ground.flow(x, z) + (hash(x, z, 4) - 0.5) * 0.7, (BENDS[land.region(x, z)] or 0.14) * (0.8 + 0.4 * hash(x, z, 5))
	end
	local t = put(list, land, kind, x, z, yaw, size, if LIES[kind] then 0 else min((y - low) * 0.8, 5) + 0.35 * size, lean)
	grow(t)
	if steep then
		for _, foot in FEET[kind] or { { 0, 0, Ground.Wide[kind] * (HEAP[kind] or 1) } } do
			local c, sn = math.cos(yaw), math.sin(yaw)
			local heap = put(list, land, "drift", x + (foot[1] * c + foot[2] * sn) * size, z + (foot[2] * c - foot[1] * sn) * size, hash(x, z, 6) * 6.28, min(foot[3] * size / 10 * 1.15, 1.7))
			if not bed(heap, land) then
				heap.size *= 0.6
				if not bed(heap, land) then
					table.remove(list)
				end
			end
		end
	end
	return t
end

-- One square of a reef's bank: nine places, each with its coral.
local function banks(list: { Thing }, i: number, j: number, land: Land, near: { Thing })
	local s = Ground.Small
	for k = 0, 8 do
		local px, pz = (i + (k % 3 + 0.5 + 0.7 * (hash(i, j, 160 + k) - 0.5)) / 3) * s, (j + (math.floor(k / 3) + 0.5 + 0.7 * (hash(i, j, 170 + k) - 0.5)) / 3) * s
		local b = Ground.bank(px, pz)
		if b < BANK.From or not land.free(px, pz) then
			continue
		end
		local p, q = math.floor(px / BANK.Patch), math.floor(pz / BANK.Patch)
		local kind = BANKS[1 + math.floor((if hash(i, j, 180 + k) < BANK.Same then hash(p, q, 151) else hash(i, j, 190 + k)) * #BANKS)]
		local h = hash(i, j, 200 + k)
		local size = if b > BANK.Core then 1.15 + 0.75 * h elseif b > BANK.Rim then 0.8 + 0.5 * h else 0.5 + 0.35 * h
		local room = true
		for _, t in near do
			local r = Ground.Wide[t.kind] * t.size * (if t.kind == "reef_arch" then 0.75 else 0.5) + Ground.Wide[kind] * size * 0.3
			if (t.x - px) ^ 2 + (t.z - pz) ^ 2 < r * r then
				room = false
				break
			end
		end
		if room then
			local t = set(list, land, kind, px, pz, hash(i, j, 210 + k) * 6.28, size, true)
			if t and t.build then
				local own = t.build :: { number }
				if b > BANK.Core then -- tall in the middle
					own[2] *= 1.25
				elseif b <= BANK.Rim then -- low plates at the rim: they lean out over the sand
					local gx, gz = Ground.bank(px + 4, pz) - b, Ground.bank(px, pz + 4) - b
					own[1], own[2], own[3] = own[1] * 1.35, math.min(own[2], 1) * 0.75, own[3] * 1.35
					t.yaw, t.lean = math.atan2(-gx, -gz), 0.12 + 0.2 * h
				end
			end
		end
	end
end

-- bank(x, z) is also asked by the fish that live among the corals.
function Ground.scene(i: number, j: number, land: Land): { Thing }
	local list: { Thing } = {}
	local s = Ground.Scene
	local x, z = (i + 0.3 + 0.4 * hash(i, j, 1)) * s, (j + 0.3 + 0.4 * hash(i, j, 2)) * s
	local y = land.floor(x, z)
	if y > -24 or not land.free(x, z) then
		return list
	end
	local own = if Ground.drop(x, z) > 0.5 then DROP elseif deepOf(y, hash(i, j, 3)) and land.region(x, z) ~= "sunless" then NIGHT else kindOf(land, x, z)
	if hash(i, j, 4) > own.full then
		return list
	end
	local name = own.scenes[1 + math.floor(hash(i, j, 5) * #own.scenes)]
	if FINDS[name] and hash(i, j, 7) > own.finds then -- a ship or a whale is a find, not a stone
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
	local own = if Ground.drop(x, z) > 0.5 then DROP elseif deepOf(y, hash(i, j, 43)) then NIGHT else kindOf(land, x, z)
	if own == KINDS.reefs then
		banks(list, i, j, land, near)
	end
	local among = #list > 0
	local thick = noise(x / 130, z / 130, 12.6) + 0.5 -- thickets and clearings
	local h = hash(i, j, 44)
	local from = if thick > 0.5 then own.green else own.bare
	local most = if thick > 0.62 then 3 elseif thick > 0.5 then 2 elseif h < 0.62 then 1 else 0
	local main = from[1 + math.floor(hash(math.floor(x / 70), math.floor(z / 70), 45) * #from)] -- neighbours are of one kind, as plants are
	for k = 1, if among then 0 else most do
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
	local skin = kindAt(land, x, z, SKINS, deepOf(y, hash(i, j, 43)))
	for k = 1, 2 do -- the ground is never just a plane
		if not among and hash(i, j, 110 + k) < 0.55 then
			local px, pz = (i + hash(i, j, 112 + k)) * s, (j + hash(i, j, 114 + k)) * s
			if land.free(px, pz) and land.floor(px, pz) < -9 then
				local kind = skin.wide[1 + math.floor(hash(i, j, 116 + k) * #skin.wide)]
				local yaw = if kind == "ripples" then Ground.flow(px, pz) + 1.57 + (hash(i, j, 118 + k) - 0.5) * 0.5 else hash(i, j, 118 + k) * 6.28
				local size = 0.7 + 0.8 * hash(i, j, 120 + k)
				local r, mid = Ground.Wide[kind] * size * 0.9, land.floor(px, pz)
				local bent = max(abs((land.floor(px + r, pz) + land.floor(px - r, pz)) / 2 - mid), abs((land.floor(px, pz + r) + land.floor(px, pz - r)) / 2 - mid))
				if bent < 0.9 then -- a stiff piece lies badly on a crest or in a fold
					put(list, land, kind, px, pz, yaw, size)
				elseif bent < 3 then
					put(list, land, kind, px, pz, yaw, size * 0.5)
				end
			end
		end
	end
	return list
end

-- Short weed and small starfish: only round the diver's own feet.
function Ground.fine(i: number, j: number, land: Land): { Thing }
	local list: { Thing } = {}
	local s = Ground.Fine
	local x, z = (i + hash(i, j, 131)) * s, (j + hash(i, j, 132)) * s
	local y = land.floor(x, z)
	if y > -7 or not land.free(x, z) then
		return list
	end
	local skin = kindAt(land, x, z, SKINS, deepOf(y, hash(i, j, 133)))
	local kind = skin.fine[1 + math.floor(hash(i, j, 134) * #skin.fine)]
	local size = 0.7 + 0.9 * hash(i, j, 136)
	if hash(i, j, 137) < (if kind == "stars" then 0.35 else 0.7) then -- bare sand between them
		put(list, land, kind, x, z, hash(i, j, 135) * 6.28, if kind == "stars" then size * 0.3 else size)
	end
	return list
end

-- What lives on the ground itself: crabs that run, flatfish that start up. One in most squares of Crawl studs.
Ground.Crawl = 30
function Ground.crawler(i: number, j: number, land: Land): Thing?
	local s = Ground.Crawl
	local x, z = (i + 0.1 + 0.8 * hash(i, j, 141)) * s, (j + 0.1 + 0.8 * hash(i, j, 142)) * s
	local y = land.floor(x, z)
	if hash(i, j, 143) > 0.72 or y > -9 or not land.free(x, z) then
		return nil
	end
	local h, region = hash(i, j, 144), land.region(x, z)
	-- (no giant clams until they have a better model: this one reads as folded strips)
	local kind = if region == "storm" or region == "sunless" or h > 0.55 then "crab" else "flatfish"
	if h > 0.85 then
		return nil
	end
	return put({}, land, kind, x, z, hash(i, j, 145) * 6.28, 0.7 + 0.7 * hash(i, j, 146))
end

return Ground

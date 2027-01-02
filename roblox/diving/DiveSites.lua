--!strict
-- Purpose: the eight dive sites: where they lie, who holds them, what stands there, what can be taken, where air is caught and where eels wait (data only).
-- Dependencies: DiveConfig, DiveGround (the land of the open sea), DivePlaces (the ground under the new places), DivePlaceFinds (what lies in them). Heights follow Sea.bed, so the sea's own numbers stay true. The site models are built from this same list (diving/model/).
-- Public: .Sites, .ById, .Kinds (finds), .near(x, z, reach) -> Site?, .place(site, x, z) -> world x, z; .floor(x, z, bed) -> y; .ground(x, z, bed) -> y (the same, but with the hills and terraces of the new places); .inside(site, x, z) -> boolean (does the leviathan of a held place hear you there?); .air(site, x, y, z) -> boolean

export type Find = { kind: string, x: number, y: number, z: number } -- studs from the middle of the site; y above its floor
export type Site = {
	id: string, name: string, line: string?, region: string?,
	x: number, z: number, yaw: number, floor: number, radius: number,
	guard: string?, -- the leviathan that comes for whoever is heard there, until she lets go or is slain (LeviathanData ids)
	laid: boolean?, -- one of the new places: heights are counted from its own middle, not from the levelled ground
	model: string, finds: { Find }, air: { { x: number, y: number, z: number, r: number } }, eels: { { x: number, y: number, z: number, yaw: number } },
	glow: { { x: number, y: number, z: number, tint: number } }?, -- where the reef's living light is strongest (tint of ElysiumTheme.Dive.Life.Glow); printed by model/build.py
}

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local Places = require((script.Parent :: any):WaitForChild("DivePlaces")) :: any
local Ground = require((script.Parent :: any):WaitForChild("DiveGround")) :: any
local Laid = require((script.Parent :: any):WaitForChild("DivePlaceFinds")) :: any

local Sites = {}
Sites.Edge = 120 -- studs over which the levelled ground runs out into the sea's own

-- hold = seconds to work it loose; sealed = a diver's hook helps; hand = where a hand takes it, in the model's own space (front = it opens towards its -Z); items = id, least, most, chance
Sites.Kinds = {
	amphorae = { name = "Amphorae", hold = 0.8, items = { { "DrownedAmphora", 1, 3, 1 } } },
	iron = { name = "Ship's iron", hold = 1.4, sealed = true, items = { { "OldShipIron", 3, 7, 1 } } },
	oak = { name = "Black timber", hold = 1.6, sealed = true, items = { { "BogOak", 2, 4, 1 } } },
	copper = { name = "Copper plates", hold = 1.6, sealed = true, items = { { "CopperSheathing", 2, 5, 1 } } },
	cask = { name = "Sealed cask", hold = 1, items = { { "SealedCask", 1, 1, 1 } } },
	bell = { name = "Ship's bell", hold = 3, sealed = true, items = { { "ShipsBell", 1, 1, 1 } } },
	chest = { name = "Drowned chest", hand = { 0, 1.95, 0, front = true }, hold = 2.6, sealed = true, items = { { "PathCoin", 10, 26, 1 }, { "OldHackSilver", 1, 4, 0.7 }, { "BoneScrimshaw", 1, 1, 0.35 }, { "SeaPearl", 1, 2, 0.3 } } },
	silver = { name = "Hack-silver", hold = 0.6, items = { { "OldHackSilver", 2, 6, 1 } } },
	red = { name = "Red coral", hold = 1.1, items = { { "RedCoral", 1, 3, 1 } } },
	clam = { name = "Giant clam", hand = { 0, 2.1, -0.7, front = true }, hold = 1.8, sealed = true, items = { { "SeaPearl", 1, 2, 1 }, { "BlackPearl", 1, 1, 0.22 } } },
	dark_clam = { name = "Black clam", hand = { 0, 2.1, -0.7, front = true }, hold = 2.2, sealed = true, items = { { "BlackPearl", 1, 2, 1 }, { "AbyssalPearl", 1, 1, 0.04 } } },
	glass = { name = "Storm-glass", hold = 1.2, items = { { "StormGlass", 1, 2, 1 } } },
	toll = { name = "Tolled coins", hold = 1, robbed = true, items = { { "TollCoin", 4, 12, 1 } } },
	idol = { name = "Lapis votive", hand = { 0, 2, 0 }, hold = 3.5, robbed = true, items = { { "LapisIdol", 1, 1, 1 } } },
	hoard = { name = "What she kept", hand = { 0, 1.9, 0 }, hold = 4, sealed = true, items = { { "PathCoin", 40, 90, 1 }, { "OldHackSilver", 3, 8, 1 }, { "BlackPearl", 1, 2, 0.7 }, { "StormGlass", 1, 2, 0.5 }, { "LapisIdol", 1, 1, 0.12 }, { "AbyssalPearl", 1, 1, 0.12 } } }, -- only where a leviathan holds the place
	name = { name = "A sailor's name", hold = 0.8, given = true, items = { { "DrownedName", 1, 1, 1 } } }, -- given: never counts as taking
} :: { [string]: { name: string, hold: number, hand: any?, sealed: boolean?, robbed: boolean?, given: boolean?, items: { { any } } } }

local function f(kind: string, x: number, y: number, z: number): Find
	return { kind = kind, x = x, y = y, z = z }
end

Sites.Sites = {
	{ -- at the lowest water it falls dry for a while and can be walked: the place to learn
		id = "street", name = "The Drowned Street", line = "Doors on both sides, all of them open.", region = "orchard",
		x = -10340, z = -1180, yaw = 0.35, floor = -22, radius = 120, model = "Street",
		finds = { f("amphorae", -14, 0, 22), f("amphorae", 17, 0, -30), f("iron", 12, 0, 44), f("chest", -22, 0, -46), f("silver", 21, 0, 8), f("clam", -4, 0, 66), f("name", -20, 0, 4) },
		air = {}, eels = { { x = 24, y = 0.2, z = -14, yaw = 1.6 } },
	},
	{
		id = "barge", name = "The Wine Barge", line = "She went down full. Nobody drank.", region = "orchard",
		x = -9842, z = 2895, yaw = -0.7, floor = -45, radius = 110, model = "Barge",
		finds = { f("amphorae", 0, 0.6, 6), f("amphorae", -8, 0, 16), f("amphorae", 12, 0, -10), f("oak", 5, 0.9, 24), f("iron", -10, 0, -22), f("bell", 2, 5, -30), f("name", 9, 0, 34) },
		air = { { x = 0, y = 7, z = 14, r = 5 } }, eels = { { x = -13, y = 0.2, z = 2, yaw = -1.6 } },
	},
	{
		id = "gardens", name = "The Pearl Gardens", line = "The merfolk count them. They will not say why.", guard = "Labbu", region = "reefs",
		x = 14420, z = -7180, yaw = 0, floor = -62, radius = 150, model = "Gardens",
		finds = { f("clam", 18, 0, 12), f("clam", -26, 0, 30), f("clam", 44, 0, -34), f("clam", -52, 0, -18), f("red", 30, 0, 47), f("red", -19, 0, -52), f("red", 57, 0, 2), f("dark_clam", -70, 0, -60), f("hoard", 4, 0, -14) },
		glow = { { x = -52, y = 11, z = -63, tint = 1 }, { x = 79, y = 9, z = 48, tint = 1 }, { x = 16, y = 12, z = 60, tint = 2 }, { x = 51, y = 9, z = 80, tint = 1 }, { x = 46, y = 10, z = 36, tint = 1 }, { x = -41, y = 10, z = 46, tint = 2 }, { x = 77, y = 20, z = -52, tint = 1 }, { x = 51, y = 4, z = -12, tint = 1 }, { x = 54, y = 4, z = -56, tint = 1 }, { x = -41, y = 3, z = -4, tint = 2 }, { x = -35, y = 2, z = -89, tint = 2 }, { x = -80, y = 3, z = -7, tint = 1 } },
		air = {}, eels = { { x = 40, y = 0.2, z = 52, yaw = 2.4 }, { x = -46, y = 0.2, z = -30, yaw = -0.8 } },
	},
	{
		id = "jaeger", name = "The Broken Jaeger", line = "Siren's End buries its ships loudly. Not this one.", region = "cradle",
		x = 6120, z = -3890, yaw = 0.5, floor = -89, radius = 150, model = "Jaeger",
		finds = { f("chest", 2, 1, 27), f("iron", -16, 0, 8), f("cask", 7, 2, -12), f("cask", -11, 0, 36), f("copper", 14, 0, 18), f("bell", 0, 1.5, -34), f("oak", -6, 1, -26), f("name", 4, 1, 34), f("name", -20, 0, -16) },
		air = { { x = 1, y = 13, z = 31, r = 5 } }, eels = { { x = 15, y = 0.2, z = -4, yaw = 1.5 }, { x = -17, y = 0.2, z = 25, yaw = -1.7 } },
	},
	{ -- the walking island crossed it once, and lies on it when she is not walking
		id = "press", name = "The Drowned Press", line = "Kishar walked over it once. The cellars held.", guard = "Kishar", region = "orchard",
		x = -15500, z = -3700, yaw = 0.2, floor = -136, radius = 160, model = "Press",
		finds = { f("hoard", 0, -1, -6), f("amphorae", -18, 0, 12), f("amphorae", -22, 0, 18), f("amphorae", 16, 0, 26), f("cask", 24, 0, -14), f("chest", 30, 0, 8), f("dark_clam", -46, 0, -40), f("red", -34, 0, 36), f("oak", 12, 0, -34), f("name", 6, 0, 16), f("name", -10, 0, -28) },
		air = { { x = 0, y = 9, z = -18, r = 6 } }, eels = { { x = -28, y = 0.2, z = -8, yaw = -1.2 } },
	},
	{ -- at full ebb the stream here is stronger than a swimmer
		id = "toll", name = "The Toll Fleet", line = "Three captains would not pay StormWall. The storm collected.", guard = "Lotan", region = "storm",
		x = -18893, z = -4500, yaw = 1.2, floor = -112, radius = 180, model = "TollFleet",
		finds = { f("glass", 26, 0, 10), f("glass", -34, 0, -22), f("glass", 6, 0, 58), f("copper", 40, 2, -30), f("copper", -48, 0.1, 26), f("chest", 52, 1, -8), f("chest", -20, 0, 44), f("silver", 8, 0, -48), f("name", 44, 1, 2), f("hoard", 14, 0, 4) },
		air = { { x = -44, y = 9, z = 30, r = 5 } }, eels = { { x = 30, y = 0.2, z = -26, yaw = 0.4 } },
	},
	{
		id = "grave", name = "The White Grave", line = "The cold kept them. Knock on the ice and they look up.", guard = "Shaqum", region = "north",
		x = -998, z = -14825, yaw = -0.3, floor = -79, radius = 130, model = "Grave",
		finds = { f("oak", -8, -0.1, 12), f("oak", 6, 0, -20), f("silver", 1, -1.4, 4), f("silver", -3, -1.2, -8), f("hoard", 0, -0.2, 30), f("iron", 12, 0, 20), f("name", -5, 1, 18), f("name", 4, 1, 22), f("name", -2, 0, -28) },
		air = {}, eels = {},
	},
	{ -- the coin, the fish and the name of twelve hundred years of sailors
		id = "offering", name = "The Offering Floor", line = "Everything here was given.", guard = "Nuru", region = "south",
		x = 7077, z = 13775, yaw = 0, floor = -178, radius = 170, model = "Offering",
		finds = { f("toll", 0, 1, 0), f("toll", 22, 1, 26), f("toll", -28, 1, 18), f("toll", -16, -0.3, -34), f("idol", 0, 6, -62), f("hoard", 30, 0, -40), f("dark_clam", 58, 0, 34), f("dark_clam", -64, 0, -12), f("red", 40, 8, -44) },
		air = { { x = 0, y = 17, z = -58, r = 7 } }, eels = {},
	},
} :: { Site }

Sites.ById = {} :: { [string]: Site }
for _, site in Sites.Sites do
	Sites.ById[site.id] = site
end

-- Once the new places stand in the game, finds, eels and air lie as their models have them, and the nine that never were a site become one.
local settled = false
local function settle()
	settled = true
	for _, place in Places.List do
		local has = Laid[place.id]
		if has then
			local site = place.site and Sites.ById[place.site]
			if not site then
				site = { id = place.id, name = place.name, x = place.x, z = place.z, yaw = place.yaw, floor = 0, radius = 0, model = "", finds = {}, air = {}, eels = {} } :: Site
				Sites.ById[place.id] = site
				table.insert(Sites.Sites, site)
			end
			site.laid, site.floor, site.radius = true, place.y, Places.Radius
			site.finds, site.eels, site.air = has.finds, has.eels, has.air
		end
	end
end

function Sites.near(x: number, z: number, reach: number): Site?
	if not settled and Places.on() then
		settle()
	end
	for _, site in Sites.Sites do
		local r = site.radius + reach
		if (x - site.x) ^ 2 + (z - site.z) ^ 2 < r * r then
			return site
		end
	end
	return nil
end

-- A place given in the site's own space, in the world.
function Sites.place(site: Site, x: number, z: number): (number, number)
	local c, s = math.cos(site.yaw), math.sin(site.yaw)
	return site.x + x * c + z * s, site.z - x * s + z * c
end

-- The sea floor there: the sea's own bed, levelled where a site stands, so that wreck, finds and sand meet.
-- A place of the new kind keeps its own fish, animals and plants: what the open sea sows stays away from it.
function Sites.kept(x: number, z: number, reach: number): boolean
	return Places.on() and Places.near(x, z, reach) ~= nil
end

function Sites.floor(x: number, z: number, bed: number): number
	bed = Ground.y(x, z, bed)
	if Places.on() and Places.near(x, z, Places.Edge) then
		return Places.floor(x, z, bed)
	end
	local site = Sites.near(x, z, Sites.Edge)
	if not site then
		return bed
	end
	local far = math.sqrt((x - site.x) ^ 2 + (z - site.z) ^ 2)
	local k = math.clamp((site.radius + Sites.Edge - far) / (Sites.Edge + site.radius * 0.3), 0, 1)
	k = k * k * (3 - 2 * k)
	return bed + (site.floor - bed) * k
end

local GRID = { Cell = 8, Wide = 30, Deep = 23, X = -120, Z = 47, Zero = 80 } -- how game-places/lay_finds.py wrote it
function Sites.ground(x: number, z: number, bed: number): number
	local place = Places.on() and Places.near(x, z, 0)
	local map = place and Laid[place.id]
	if place and map then
		local c, s, dx, dz = math.cos(place.yaw), math.sin(place.yaw), x - place.x, z - place.z
		local i, j = math.floor((dx * c - dz * s - GRID.X) / GRID.Cell), math.floor((GRID.Z - dx * s - dz * c) / GRID.Cell)
		if i >= 0 and i < GRID.Wide and j >= 0 and j < GRID.Deep then
			local letter = string.byte(map.ground, j * GRID.Wide + i + 1)
			if letter > 33 then
				return place.y + letter - GRID.Zero
			end
		end
	end
	return Sites.floor(x, z, bed)
end

-- Is this inside the part of a held place that its leviathan listens to?
function Sites.inside(site: Site, x: number, z: number): boolean
	local r = site.radius * Config.Guard.Inside
	return (x - site.x) ^ 2 + (z - site.z) ^ 2 < r * r
end

-- Air caught under a deck or a vault: a mouth inside it breathes.
function Sites.air(site: Site, x: number, y: number, z: number): boolean
	for _, pocket in site.air do
		local px, pz = Sites.place(site, pocket.x, pocket.z)
		if (x - px) ^ 2 + (y - site.floor - pocket.y) ^ 2 + (z - pz) ^ 2 < pocket.r * pocket.r then
			return true
		end
	end
	return false
end

return Sites

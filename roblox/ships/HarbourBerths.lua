--!strict
-- Purpose: where a ship lies at every harbour, pier and landing, above and below: fixed places that hold her at the lowest tide, clear of rock and piers, with an open way out to sea.
-- Dependencies: ShipConfig (sizes). The places were made by roblox/ships/harbours (plan.py, below.py) from the sea bed and the solid shapes of the saved place; play_harbours.luau tries every one.
-- Public: Places, class(hullId) -> "S" | "M" | "G", at(x, y, z) -> the harbour somebody stands or lies at, berths(place, hullId) -> places for her, nearest first; whence(x, z, toX, toZ) -> "north-west".

local ShipConfig = require("./ShipConfig") :: any

-- S: up to 105 studs long and 5 deep. M: up to 156 and 11.2. G: the great ones. Each place: x, z, yaw; the first lies nearest to the desk.
local SIZES = { { id = "S", long = 105, draft = 5 }, { id = "M", long = 160, draft = 11.5 }, { id = "G", long = math.huge, draft = math.huge } }
local REACH = 650 -- studs round the desk that count as "at the pier"
local BEYOND = 200 -- and round the farthest place

export type Berth = { number }
-- desk: where the ship's book opens (x, y, z). at: its marker in ElysiumMap.Locations, when it has one. town: the place above it that has no water of its own: the book opens there too.
-- post: the map has nothing there yet, so a mooring post with a lamp stands at the desk. least: the desk lies on a height, and only somebody above this is there. most: no longer ship fits. bar: the highest spot of the sand that lies across the way to sea at low tide (x, z); dug away, it says nothing any more.
export type Place = { id: string, name: string, desk: { number }, at: string?, town: { any }?, post: boolean?, least: number?, most: number?, bar: { number }?, S: { Berth }, M: { Berth }, G: { Berth }, reach: number? }

local HarbourBerths = {}

HarbourBerths.Places = {
	{ id = "hearthholm", name = "Hearthholm wharf", desk = { -6657, 4, 5244 }, at = "hearthholm.wharf", bar = { -7850, 6344 },
		S = { { -6555, 5365, 2.75 }, { -6665, 5435, 2.75 }, { -6465, 5355, -3.14 }, { -6565, 5475, -1.96 }, { -6395, 5335, -3.14 } },
		M = { { -6645, 5545, -1.57 }, { -6405, 5455, -1.57 }, { -6325, 5335, -3.14 }, { -6495, 5575, -0.79 } },
		G = { { -6415, 5635, -0.79 }, { -6215, 5405, 2.75 } } },
	{ id = "sirens_end", name = "Siren's End", desk = { 4672, 9, -3457 }, at = "sirens_end.quay",
		S = { { 4765, -3505, -1.57 }, { 4735, -3365, -3.14 }, { 4805, -3365, -3.14 }, { 4815, -3575, -1.57 }, { 4875, -3365, -3.14 } },
		M = { { 4915, -3505, -1.57 }, { 4785, -3725, -1.57 }, { 4785, -3175, -1.57 }, { 4965, -3575, -1.57 } },
		G = { { 4995, -3285, -3.14 }, { 4845, -3085, -1.57 } } },
	{ id = "dalbry", name = "Dalbry landing", desk = { -13515, 7, -5945 }, town = { "Dalbry", -13173, -6282 }, post = true,
		S = { { -13735, -5725, 0.79 }, { -13825, -5815, 0.79 }, { -13695, -5625, 1.57 }, { -13905, -5945, -3.14 }, { -13815, -5695, 0.79 } },
		M = { { -13925, -5805, 0.79 }, { -13745, -5555, 1.57 }, { -13985, -5975, -3.14 }, { -13895, -5665, 0.79 } },
		G = { { -14075, -5875, -3.14 }, { -14045, -5615, 1.18 } } },
	{ id = "stormwall", name = "StormWall landing", desk = { -18175, 2, -4955 }, town = { "StormWall", -17223, -4866 }, post = true,
		S = { { -18425, -5085, -0.39 }, { -18485, -4965, -0.39 }, { -18365, -5205, -0.39 }, { -18495, -5115, -0.39 }, { -18515, -4835, -3.14 } },
		M = { { -18565, -4965, -0.39 }, { -18435, -5255, -0.39 }, { -18565, -5155, -0.39 }, { -18585, -4785, -3.14 } },
		G = { { -18685, -4955, -3.14 }, { -18485, -5385, -0.39 } } },
	{ id = "ashenfell", name = "AshenFell landing", desk = { 3085, 8, -13425 }, town = { "AshenFell", 2870, -10263 }, post = true,
		S = { { 3145, -13695, 0.39 }, { 3215, -13725, 0.39 }, { 3135, -13805, -1.18 }, { 3315, -13745, 1.96 }, { 3255, -13835, 0.39 } },
		M = { { 3095, -13915, -1.96 }, { 3325, -13885, 0.39 }, { 3145, -13975, 1.18 }, { 2935, -13995, -1.96 } },
		G = { { 3155, -14075, 1.18 }, { 3345, -14105, 0.79 } } },
	{ id = "vessina", name = "Vessina's harbour", desk = { -5951, 101, 2239 }, at = "vessina.harbour", least = 60, most = 260, closed = true,
		S = { { -5913, 2091, -1.5708 }, { -6133, 2151, 0 }, { -5673, 2111, 1.5708 }, { -6133, 2291, 0 } },
		M = { { -5963, 2121, 1.83 }, { -6133, 2151, 0 }, { -5673, 2111, 1.5708 }, { -6133, 2291, 0 } },
		G = { { -5975, 2093, 1.7 } } },
	{ id = "fishing_bay", name = "The fishing bay", desk = { 346, 3, -2552 }, at = "fishing_bay.beach",
		S = { { 295, -2675, 0.79 }, { 325, -2765, 1.18 }, { 175, -2735, -0.39 }, { 395, -2845, 0.79 }, { 245, -2845, -0.39 } },
		M = { { 185, -2905, -0.39 }, { 345, -2945, 1.57 }, { 345, -3015, 1.57 }, { 165, -3035, -1.57 } },
		G = { { 445, -3155, -1.18 }, { 275, -3215, -0.79 } } },
	{ id = "ferry_isle", name = "Ferry Isle landing", desk = { 15645, 3, -4265 }, town = { "Ferry Isle", 15218, -4070 }, post = true,
		S = { { 15755, -4385, 0.39 }, { 15845, -4285, -2.36 }, { 15825, -4425, -2.75 }, { 15735, -4505, -1.18 }, { 15915, -4205, -0.79 } },
		M = { { 15915, -4385, 0 }, { 15835, -4555, -2.36 }, { 15985, -4345, -3.14 }, { 15965, -4095, -3.14 } },
		G = { { 16075, -4265, -3.14 }, { 15975, -4565, -2.36 } } },
	{ id = "below_RopeHarbour", name = "Rope Harbour", desk = { -12590, -2992, -2369.4 },
		S = { { -12585, -2265, 2.36 }, { -12645, -2465, -0.79 }, { -12445, -2285, -3.14 }, { -12745, -2445, 0 }, { -12685, -2225, -2.75 } },
		M = { { -12585, -2565, 1.57 }, { -12565, -2175, 2.36 }, { -12815, -2395, 0 }, { -12765, -2545, 1.57 } },
		G = { { -12395, -2145, 1.96 }, { -12705, -2075, -2.36 } } },
	{ id = "below_HalfwayRock", name = "Halfway Rock", desk = { 948, -2995.6, -2463 },
		S = { { 855, -2515, 0 }, { 945, -2355, -1.96 }, { 785, -2465, -3.14 }, { 835, -2325, -2.36 }, { 1035, -2305, 2.75 } },
		M = { { 845, -2625, 1.96 }, { 715, -2465, -3.14 }, { 895, -2235, 2.36 }, { 1105, -2265, 2.75 } },
		G = { { 835, -2725, -1.18 }, { 685, -2285, -2.36 } } },
	{ id = "below_HearthSpur", name = "Hearth Spur", desk = { -6030, -2995.8, 4190 },
		S = { { -5975, 4305, -3.14 }, { -6085, 4325, -3.14 }, { -6165, 4105, 0 }, { -5905, 4325, -3.14 }, { -6185, 4325, 1.57 } },
		M = { { -6035, 4425, -1.57 }, { -5835, 4355, -3.14 }, { -6215, 4395, -1.57 }, { -6175, 3955, 0 } },
		G = { { -6035, 4515, -1.57 }, { -5745, 4415, -3.14 } } },
	{ id = "below_Spine", name = "The Spine", desk = { -8427.7, -2995, 2116.6 },
		S = { { -8375, 2145, -0.79 }, { -8335, 2045, -1.96 }, { -8335, 2215, -0.79 }, { -8405, 2295, -2.36 }, { -8345, 1955, -1.96 } },
		M = { { -8235, 2125, -3.14 }, { -8645, 2065, 2.75 }, { -8285, 2305, -0.39 }, { -8345, 1875, -1.96 } },
		G = { { -8145, 2115, -3.14 }, { -8725, 2005, 2.75 } } },
	{ id = "below_QuietIsle", name = "Quiet Isle", desk = { -7456, -2997.4, -4980 },
		S = { { -7455, -4925, -1.57 }, { -7555, -4925, -3.14 }, { -7455, -4855, -1.57 }, { -7355, -4895, -3.14 }, { -7625, -4935, -3.14 } },
		M = { { -7455, -4785, -1.57 }, { -7285, -4865, -3.14 }, { -7635, -4825, -1.57 }, { -7695, -4965, -3.14 } },
		G = { { -7455, -4695, -1.57 }, { -7195, -4815, -3.14 } } },
	{ id = "below_FallsIsle", name = "Falls' Isle", desk = { 5578, -2995.6, -982 },
		S = { { 5515, -985, -3.14 }, { 5575, -1085, 1.57 }, { 5515, -885, 1.57 }, { 5445, -985, -3.14 }, { 5445, -1085, 1.57 } },
		M = { { 5535, -1155, 1.57 }, { 5535, -805, 1.57 }, { 5375, -965, -3.14 }, { 5575, -1225, 1.57 } },
		G = { { 5505, -715, 1.57 }, { 5285, -985, -3.14 } } },
	{ id = "below_Tether", name = "The Tether", desk = { 7746.8, -2995.1, -2797.8 },
		S = { { 7715, -2725, -1.96 }, { 7815, -2685, 2.75 }, { 7615, -2795, -3.14 }, { 7685, -2655, -1.96 }, { 7915, -2735, -3.14 } },
		M = { { 7545, -2795, -3.14 }, { 7685, -2575, -1.96 }, { 7595, -2975, -0.39 }, { 7855, -2585, -0.79 } },
		G = { { 8005, -2705, -3.14 }, { 7455, -2795, -3.14 } } },
	{ id = "below_Coil", name = "The Coil", desk = { 13128, -2995, -410 },
		S = { { 13225, -355, -2.75 }, { 13155, -285, -2.36 }, { 13295, -405, -2.75 }, { 13075, -225, -1.57 }, { 12955, -285, -3.14 } },
		M = { { 13275, -255, -0.79 }, { 13375, -415, -2.75 }, { 13125, -155, -1.57 }, { 12885, -255, -3.14 } },
		G = { { 13365, -195, -0.79 }, { 13415, -565, -2.75 } } },
	{ id = "below_BurningShore", name = "Burning Shore", desk = { 10534, -2995.6, -5360 },
		S = { { 10535, -5305, -1.96 }, { 10425, -5295, -3.14 }, { 10645, -5295, -3.14 }, { 10525, -5225, -1.96 }, { 10355, -5295, -3.14 } },
		M = { { 10715, -5265, -3.14 }, { 10465, -5165, -1.96 }, { 10625, -5145, -3.14 }, { 10285, -5265, -3.14 } },
		G = { { 10435, -5065, -1.96 }, { 10805, -5195, -3.14 } } },
	{ id = "below_LongWall", name = "Long Wall's gap", desk = { 10077.4, -2995, 3372.6 },
		S = { { 10095, 3315, 1.18 }, { 10075, 3475, -1.57 }, { 9995, 3275, -0.39 }, { 10125, 3245, 1.18 }, { 10175, 3495, -3.14 } },
		M = { { 10055, 3545, -1.57 }, { 10235, 3265, 0 }, { 9915, 3265, -0.39 }, { 10075, 3155, -1.57 } },
		G = { { 10095, 3635, -1.57 }, { 9825, 3225, -0.39 } } },
	{ id = "below_BellColumn", name = "The Bell Column", desk = { -1730, -2995, -6056 },
		S = { { -1675, -5995, 2.36 }, { -1805, -5995, -1.96 }, { -1875, -6075, 1.96 }, { -1775, -5905, -1.57 }, { -1615, -5945, -0.79 } },
		M = { { -1545, -6085, -0.39 }, { -1875, -6205, -3.14 }, { -1925, -5975, -2.36 }, { -1735, -5835, -1.57 } },
		G = { { -1485, -5965, -0.39 }, { -1695, -6345, -1.57 } } },
	{ id = "below_BreathingWater", name = "The Breathing Water", desk = { -13808, -2970.8, 3780 },
		S = { { -13725, 3785, -3.14 }, { -13785, 3905, -0.79 }, { -13765, 3645, -2.36 }, { -13655, 3775, -3.14 }, { -13895, 3625, -1.57 } },
		M = { { -13695, 3925, -0.79 }, { -13675, 3625, -2.36 }, { -13945, 3935, -1.96 }, { -13585, 3785, -3.14 } },
		G = { { -13905, 3525, -1.57 }, { -13805, 4065, -1.57 } } },
	{ id = "below_LowRoof", name = "The Low Roof", desk = { -9796, -2955.7, -4998.5 },
		S = { { -9795, -4935, -1.57 }, { -9795, -5065, 1.57 }, { -9905, -4995, -3.14 }, { -9685, -4995, -3.14 }, { -9795, -4865, -1.57 } },
		M = { { -9755, -4685, -1.57 }, { -9645, -5305, -1.96 }, { -9825, -5345, -1.57 }, { -9935, -4675, -1.57 } },
		G = { { -9515, -4735, 2.36 }, { -10065, -5295, -1.18 } } },
	{ id = "below_LampField", name = "The Lamp Field", desk = { 3620, -2998, -2942 },
		S = { { 3575, -2895, -2.75 }, { 3695, -2885, -1.57 }, { 3495, -2885, -2.75 }, { 3685, -2815, -1.57 }, { 3585, -3095, -1.18 } },
		M = { { 3795, -2895, -3.14 }, { 3535, -2775, -1.57 }, { 3445, -3025, -0.39 }, { 3765, -3085, -2.36 } },
		G = { { 3625, -2685, -1.57 }, { 3565, -3205, -1.57 } } },
	{ id = "below_Upright", name = "The Upright", desk = { -2102, -2994, -880 },
		S = { { -2125, -815, -1.96 }, { -2025, -895, -3.14 }, { -2125, -985, -1.18 }, { -2035, -755, -0.79 }, { -2245, -875, -3.14 } },
		M = { { -1955, -885, -3.14 }, { -2195, -745, -1.96 }, { -2155, -1055, -1.18 }, { -1975, -1015, -1.57 } },
		G = { { -2335, -905, -3.14 }, { -1865, -835, -3.14 } } },
	{ id = "below_GiantsTools", name = "The Giant's Tools", desk = { -4046, -2997.5, 1222 },
		S = { { -4105, 1255, -2.75 }, { -3985, 1275, 1.96 }, { -4085, 1135, -1.18 }, { -3985, 1105, 0.39 }, { -4045, 1365, -1.57 } },
		M = { { -4185, 1255, -2.75 }, { -4145, 1075, -1.18 }, { -3895, 1345, -1.57 }, { -3915, 1055, 0.39 } },
		G = { { -4045, 1455, -1.57 }, { -4285, 1265, -2.75 } } },
	{ id = "below_PaleBanks", name = "The Pale Banks", desk = { -5740, -2998.6, -2434 },
		S = { { -5735, -2375, -1.57 }, { -5635, -2395, -3.14 }, { -5745, -2305, -1.57 }, { -5845, -2345, -3.14 }, { -5615, -2295, -1.57 } },
		M = { { -5915, -2345, -3.14 }, { -5765, -2235, -1.57 }, { -5515, -2375, -1.57 }, { -5985, -2435, -3.14 } },
		G = { { -5735, -2145, -1.57 }, { -5805, -2725, 1.57 } } },
	{ id = "below_DriftLine", name = "The Drift Line", desk = { 4885, -2998.9, 2645 },
		S = { { 4845, 2695, -2.36 }, { 4955, 2725, 2.75 }, { 4885, 2525, 1.57 }, { 4795, 2755, -2.36 }, { 4765, 2545, -0.39 } },
		M = { { 5025, 2765, 2.75 }, { 4885, 2455, -1.57 }, { 4865, 2845, 1.96 }, { 4695, 2755, -2.75 } },
		G = { { 4885, 2365, -1.57 }, { 5095, 2845, 2.75 } } },
} :: { Place }

for _, p in HarbourBerths.Places do
	local far = REACH
	for _, size in SIZES do
		for _, b in (p :: any)[size.id] do
			far = math.max(far, math.sqrt((b[1] - p.desk[1]) ^ 2 + (b[2] - p.desk[3]) ^ 2) + BEYOND)
		end
	end
	p.reach = far
end

function HarbourBerths.class(hullId: string): string
	local hull = ShipConfig.hull(hullId)
	for _, size in SIZES do
		if hull.length <= size.long and hull.draft <= size.draft then
			return size.id
		end
	end
	return "G"
end

-- The nearest harbour within reach, in the same water. In the town above a landing one is at that landing.
function HarbourBerths.at(x: number, y: number, z: number): Place?
	local best, near = nil :: Place?, math.huge
	for _, p in HarbourBerths.Places do
		if math.abs(p.desk[2] - y) < 1400 and (not p.least or y > p.least) then
			local d = math.sqrt((x - p.desk[1]) ^ 2 + (z - p.desk[3]) ^ 2)
			local t = p.town
			if t then
				d = math.min(d, math.sqrt((x - t[2]) ^ 2 + (z - t[3]) ^ 2))
			end
			if d < (p.reach :: number) and d < near then
				best, near = p, d
			end
		end
	end
	return best
end

-- Every place there that carries her: her own size first, then the larger ones.
function HarbourBerths.berths(place: Place, hullId: string): { Berth }
	local list, own, found = {}, HarbourBerths.class(hullId), false
	if place.most and ShipConfig.hull(hullId).length > place.most then
		return list
	end
	for _, size in SIZES do
		found = found or size.id == own
		if found then
			for _, b in (place :: any)[size.id] do
				table.insert(list, b)
			end
		end
	end
	return list
end

local WINDS = { "east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east" }
function HarbourBerths.whence(x: number, z: number, toX: number, toZ: number): string
	return WINDS[math.round(math.atan2(toZ - z, toX - x) / (math.pi / 4)) % 8 + 1]
end

return HarbourBerths

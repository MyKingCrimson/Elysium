--!strict
-- Purpose: the seventeen places under the sea: where each lies, its water, lamps, falling sand, fish, animals, and the path of the camera that films it (data only, written by game-places/out_luau.py).
-- Dependencies: none. The meshes are ReplicatedStorage.DivePlaces.Place_<letter>.
-- Public: .List, .ById (letter), .on() -> are its models in the game, .near(x, z, reach) -> Place?, .floor(x, z, bed) -> y (the ground under a place, a little lower than its own)

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

export type Place = any
local Places = {}
Places.Radius, Places.Edge, Places.Film, Places.Mid = 125, 120, 13, 5.5 -- studs a place fills, studs until the sea's own bed; seconds a place is filmed; the second at which everything stands as in the picture
Places.List = {
	{
		id = "A", name = "The Drowned Street", x = -10340, y = -34, z = -1180, yaw = 0.35, sink = 1.62, site = "street",
		water = { near = 54, far = 120, tones = { hex("#dcdcae"), hex("#a5b890"), hex("#648872"), hex("#3f635b") }, light = 0.8, sun = 2.9, sunTone = hex("#fff3d8"), shaft = hex("#fff6c4"), shafts = 9, mote = hex("#fff7cf") },
		fish = { { at = Vector3.new(6, 24, -34), n = 42, spread = Vector3.new(9, 2.4, 4), back = hex("#e9b35a"), belly = hex("#b06a2a"), long = 1.5, yaw = 2.9 }, { at = Vector3.new(-22, 24, -14), n = 20, spread = Vector3.new(5, 1.6, 3), back = hex("#e9b35a"), belly = hex("#b06a2a"), long = 1.3, yaw = 0 } },
		animals = { { kind = "cobbleshark", at = CFrame.new(1, 0.9, 13, 0.78801, 0, -0.61566, 0, 1, 0, 0.61566, 0, 0.78801), size = 1, drift = Vector3.new(0, 0, 0) } },
		film = { from = Vector3.new(23.884, 18, 54.075), to = Vector3.new(-0.705, 13.735, 44.022), look = Vector3.new(0, 8.5, -10), view = 41.112, swim = Vector3.new(4, 15, 9), drift = Vector3.new(-4.648, -0.73, 1.692) },
	},
	{
		id = "B", name = "The Wine Barge", x = -9842, y = -58, z = 2895, yaw = -0.7, sink = 2.366, site = "barge",
		water = { near = 60, far = 112, tones = { hex("#ccb8ae"), hex("#988a99"), hex("#5a5873"), hex("#2c3049") }, light = 0.72, sun = 2.5, sunTone = hex("#ffe2b8"), mist = { tone = hex("#4d3f63"), high = 4.6, strong = 0.72 }, shaft = hex("#ffe6bd"), shafts = 8, mote = hex("#ffe6bd") },
		lamps = { { Vector3.new(26.847, 13.72, 2.148), hex("#ffc06a"), 19, 0.6 } }, -- where, tone, reach, strength
		fish = { { at = Vector3.new(24, 31, -6), n = 26, spread = Vector3.new(7, 2, 3), back = hex("#f0c890"), belly = hex("#a06a6a"), long = 1.4, yaw = 3 } },
		animals = { { kind = "kraken", at = CFrame.new(-15, 21, 3, 0.96863, -0.13613, -0.20791, 0.13917, 0.99027, 0, 0.20589, -0.02894, 0.97815), size = 1, drift = Vector3.new(-2.345, -0.118, -0.498) } },
		film = { from = Vector3.new(12.986, 24, 64.666), to = Vector3.new(-9.654, 19.921, 50.756), look = Vector3.new(0, 15, -8), view = 40.493, swim = Vector3.new(9, 22, 12), drift = Vector3.new(-5.876, -0.627, 1.036) },
	},
	{
		id = "C", name = "The Pearl Gardens", x = 14420, y = -62, z = -7180, yaw = 0, sink = 2.137, site = "gardens",
		water = { near = 62, far = 132, tones = { hex("#c3e4d9"), hex("#7dbab2"), hex("#437f85"), hex("#21505b") }, light = 0.72, sun = 2, sunTone = hex("#fffbe8"), shaft = hex("#ffffff"), shafts = 9, mote = hex("#ffffff") },
		lamps = { { Vector3.new(-18.121, 3.7, 33.592), hex("#fff2dc"), 9.02, 0.6 }, { Vector3.new(-2.38, 2.43, 13.137), hex("#fff2dc"), 9.02, 0.6 }, { Vector3.new(62.271, 3.2, -9.183), hex("#fff2dc"), 9.02, 0.6 }, { Vector3.new(-11.593, 2.742, -25.339), hex("#fff2dc"), 9.02, 0.6 }, { Vector3.new(57.847, 3.126, -26.636), hex("#fff2dc"), 9.02, 0.6 }, { Vector3.new(12.673, 3.59, -45.543), hex("#fff2dc"), 9.02, 0.6 }, { Vector3.new(-14.649, 2.412, 0.002), hex("#fff2dc"), 5.94, 0.6 }, { Vector3.new(79.383, 2.229, -44.401), hex("#fff2dc"), 5.94, 0.6 }, { Vector3.new(-80.862, 2.316, -62.164), hex("#fff2dc"), 5.94, 0.6 }, { Vector3.new(-15.857, 2.283, -65.808), hex("#fff2dc"), 5.94, 0.6 }, { Vector3.new(49.25, 3.059, -64.111), hex("#fff2dc"), 5.94, 0.6 }, { Vector3.new(48.3, 1.931, 18.629), hex("#fff2dc"), 3.74, 0.6 }, { Vector3.new(36.751, 2.437, 1.112), hex("#fff2dc"), 3.74, 0.6 }, { Vector3.new(-51.65, 2.359, -11.54), hex("#fff2dc"), 3.74, 0.6 }, { Vector3.new(-63.525, 2.575, -30.11), hex("#fff2dc"), 3.74, 0.6 }, { Vector3.new(-63.107, 2.673, -45.049), hex("#fff2dc"), 3.74, 0.6 }, { Vector3.new(105.007, 1.609, -64.45), hex("#fff2dc"), 3.74, 0.6 } }, -- where, tone, reach, strength
		fish = { { at = Vector3.new(-24, 33, -30), n = 46, spread = Vector3.new(10, 2.6, 4), back = hex("#ffd36a"), belly = hex("#d98a3a"), long = 1.5, yaw = 0 }, { at = Vector3.new(30, 38, -36), n = 32, spread = Vector3.new(8, 2.2, 4), back = hex("#ff9d62"), belly = hex("#c25a30"), long = 1.5, yaw = 3.1 } },
		animals = { { kind = "ray", at = CFrame.new(5, 14, 4, 0.8808, -0.26116, -0.39496, 0.06976, 0.8966, -0.4373, 0.46833, 0.35762, 0.80794), size = 1, drift = Vector3.new(5.296, 0.147, 2.816) } },
		film = { from = Vector3.new(16, 30, 60), to = Vector3.new(-7.2, 24.253, 47.294), look = Vector3.new(0, 11, -14), view = 41.112, swim = Vector3.new(-20, 16, 8), drift = Vector3.new(5.607, -0.627, -2.041) },
	},
	{
		id = "D", name = "The Broken Jaeger", x = 6120, y = -89, z = -3890, yaw = 0.5, sink = 2.275, site = "jaeger",
		water = { near = 62, far = 112, tones = { hex("#ada083"), hex("#7a6f58"), hex("#46443a"), hex("#222722") }, light = 0.72, sun = 2.3, sunTone = hex("#ffe6bd"), shaft = hex("#f1d9a8"), shafts = 5, mote = hex("#e8d9bb") },
		lamps = { { Vector3.new(-3, 5.7, -20), hex("#ff9a3c"), 14.08, 0.75 }, { Vector3.new(-22, 5.5, 6), hex("#ff9a3c"), 13.2, 0.75 }, { Vector3.new(16, 5.3, 9), hex("#ff9a3c"), 12.32, 0.75 }, { Vector3.new(-44, 5.3, -8), hex("#ff9a3c"), 12.32, 0.75 }, { Vector3.new(34, 5.1, -4), hex("#ff9a3c"), 11.44, 0.75 } }, -- where, tone, reach, strength
		animals = { { kind = "saltdrake", at = CFrame.new(3, 13, 9, 0.9541, -0.11715, -0.27564, 0.12187, 0.99255, 0, 0.27358, -0.03359, 0.96126), size = 1, drift = Vector3.new(0, 0, 0) } },
		film = { from = Vector3.new(23.945, 20, 75.329), to = Vector3.new(1.904, 16.615, 60.453), look = Vector3.new(15, 14.5, -10), view = 42.406, swim = Vector3.new(-17, 26.5, 10), drift = Vector3.new(5.93, -0.377, 0.833) },
	},
	{
		id = "E", name = "The Drowned Press", x = -15500, y = -136, z = -3700, yaw = 0.2, sink = 3.2, site = "press",
		water = { near = 60, far = 92, tones = { hex("#527c60"), hex("#254f40"), hex("#0f302b"), hex("#061a1a") }, light = 0.7, sun = 1.7, sunTone = hex("#d6f0d0"), shaft = hex("#d8f58a"), shafts = 7, mote = hex("#e6ffb0") },
		lamps = { { Vector3.new(0, 7.2, -20), hex("#b6e85a"), 20.9, 0.34 }, { Vector3.new(-21, 6, -20), hex("#b6e85a"), 18.7, 0.34 }, { Vector3.new(21, 6, -20), hex("#b6e85a"), 18.7, 0.34 }, { Vector3.new(-20.5, 1.6, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(-15.75, 1.6, -22.6), hex("#9bd04a"), 3.4, 0.5 }, { Vector3.new(-24.3, 3.7, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(-19.55, 3.7, -22.6), hex("#55b07a"), 3.4, 0.5 }, { Vector3.new(-28.1, 5.8, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(-24.3, 5.8, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(-16.7, 5.8, -22.6), hex("#55b07a"), 3.4, 0.5 }, { Vector3.new(-25.25, 10, -22.6), hex("#9bd04a"), 3.4, 0.5 }, { Vector3.new(-24.3, 10, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(-15.75, 10, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(-17.65, 12.1, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(-15.75, 12.1, -22.6), hex("#55b07a"), 3.4, 0.5 }, { Vector3.new(5.2, 1.6, -22.6), hex("#9bd04a"), 3.4, 0.5 }, { Vector3.new(-8.1, 3.7, -22.6), hex("#e0d860"), 3.4, 0.5 }, { Vector3.new(-4.3, 3.7, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(1.4, 3.7, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(-7.15, 5.8, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(-4.3, 5.8, -22.6), hex("#e0d860"), 3.4, 0.5 }, { Vector3.new(-2.4, 5.8, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(4.25, 5.8, -22.6), hex("#e0d860"), 3.4, 0.5 }, { Vector3.new(7.1, 10, -22.6), hex("#9bd04a"), 3.4, 0.5 }, { Vector3.new(-6.2, 12.1, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(-4.3, 12.1, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(2.35, 12.1, -22.6), hex("#e0d860"), 3.4, 0.5 }, { Vector3.new(3.3, 12.1, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(7.1, 12.1, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(-4.3, 14.2, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(0.45, 14.2, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(25.3, 3.7, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(25.3, 5.8, -22.6), hex("#e0d860"), 3.4, 0.5 }, { Vector3.new(26.25, 5.8, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(20.55, 7.9, -22.6), hex("#55b07a"), 3.4, 0.5 }, { Vector3.new(18.65, 10, -22.6), hex("#3fae62"), 3.4, 0.5 } }, -- where, tone, reach, strength
		fish = { { at = Vector3.new(-16, 35, 2), n = 36, spread = Vector3.new(8, 2, 4), back = hex("#d6d25a"), belly = hex("#7f8f35"), long = 1.4, yaw = 0 } },
		animals = { { kind = "caskbreaker", at = CFrame.new(-9, 4.6, 17, 0.96126, 0, -0.27564, 0, 1, 0, 0.27564, 0, 0.96126), size = 1.25, drift = Vector3.new(1.538, 0, 0.441) } },
		film = { from = Vector3.new(17.998, 19, 61.778), to = Vector3.new(-5.38, 15.91, 49.102), look = Vector3.new(1, 15.5, -10), view = 41.112, swim = Vector3.new(16, 15, 12), drift = Vector3.new(-5.775, -0.502, -1.547) },
	},
	{
		id = "F", name = "The Toll Fleet", x = -18893, y = -112, z = -4500, yaw = 1.2, sink = 2.605, site = "toll",
		water = { near = 62, far = 98, tones = { hex("#5d6484"), hex("#393f5f"), hex("#1f243e"), hex("#0d1023") }, light = 0.85, sun = 1.95, sunTone = hex("#d6dcff"), shaft = hex("#c8c6ec"), shafts = 6, mote = hex("#f7f3c0") },
		lamps = { { Vector3.new(-46, 10.4, -14), hex("#f4f0a6"), 9.1, 0.14 }, { Vector3.new(42, 9.6, -6), hex("#f4f0a6"), 8.4, 0.14 }, { Vector3.new(-30, 9.2, 10), hex("#f4f0a6"), 8.05, 0.14 }, { Vector3.new(34, 8, 12), hex("#f4f0a6"), 7, 0.14 }, { Vector3.new(8, 5.6, 14), hex("#f4f0a6"), 4.9, 0.14 }, { Vector3.new(-12, 4.8, 22), hex("#f4f0a6"), 4.2, 0.14 }, { Vector3.new(20, 4.4, 24), hex("#f4f0a6"), 3.85, 0.14 }, { Vector3.new(-27.634, 15.161, 11.826), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-25.998, 14.677, 11.137), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-30.635, 13.564, 16.223), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-30.676, 14.381, 15.073), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-30.502, 15.73, 11.995), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-32.354, 14.873, 10.758), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-27.291, 15.567, 11.533), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-27.174, 14.859, 13.616), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-30.225, 14.814, 6.793), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-31.671, 15.468, 7.55), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-35.035, 14.445, 7.551), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-36.026, 13.922, 7.049), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(37.839, 12.56, 14.793), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(38.868, 12.372, 13.772), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(38.089, 11.941, 15.852), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(37.637, 11.706, 16.53), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(34.749, 12.6, 8.329), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(36.76, 11.966, 7.901), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(38.584, 12.45, 12.794), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(37.815, 12.89, 12.316), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(31.08, 11.892, 7.505), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(31.134, 12.22, 8.271), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(33.695, 13.382, 8.478), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(34.163, 12.779, 7.063), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-10.384, 8.497, 21.866), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-9.499, 8.082, 22.052), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-9.511, 8.021, 21.507), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-10.667, 8.336, 22.045), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-9.938, 7.875, 23.219), hex("#f4f0a6"), 1.3, 0.22 } }, -- where, tone, reach, strength
		animals = { { kind = "thresher", at = CFrame.new(-4, 24, 10, 0.97576, -0.06823, -0.20791, 0.06976, 0.99756, 0, 0.20741, -0.0145, 0.97815), size = 1, drift = Vector3.new(6.356, 0.159, 1.351) } },
		film = { from = Vector3.new(16, 20, 64), to = Vector3.new(-7.2, 17.176, 51.001), look = Vector3.new(0, 18, -10), view = 41.112, swim = Vector3.new(22, 13, 14), drift = Vector3.new(-5.178, 0.502, -2.989) },
	},
	{
		id = "G", name = "The White Grave", x = -998, y = -66, z = -14825, yaw = -0.3, sink = 2.378, site = "grave",
		water = { near = 60, far = 118, tones = { hex("#e9f2f0"), hex("#b9d2d1"), hex("#7ba3a8"), hex("#456f7b") }, light = 0.85, sun = 2.2, sunTone = hex("#fffdf2"), shaft = hex("#ffffff"), shafts = 5, mote = hex("#ffffff") },
		lamps = { { Vector3.new(24, 52, -6), hex("#fff4dc"), 30, 0.65 } }, -- where, tone, reach, strength
		animals = { { kind = "seal", at = CFrame.new(-17, 17, 14, 0.98786, 0.06908, -0.13917, -0.06976, 0.99756, 0, 0.13883, 0.00971, 0.99027), size = 1, drift = Vector3.new(4.455, -0.11, 0.626) }, { kind = "seal", at = CFrame.new(27, 31, -4, -0.84459, 0.41193, -0.34202, 0.43837, 0.89879, 0, 0.30741, -0.14993, -0.93969), size = 0.92, drift = Vector3.new(-5.558, 1.01, 2.023) } },
		film = { from = Vector3.new(16, 20, 64), to = Vector3.new(-7.2, 17.876, 51.03), look = Vector3.new(0, 22, -10), view = 43.779, swim = Vector3.new(15, 19, 14), drift = Vector3.new(-5.033, 1.492, -2.906) },
	},
	{
		id = "H", name = "The Offering Floor", x = 7077, y = -178, z = 13775, yaw = 0, sink = 2.629, site = "offering",
		water = { near = 62, far = 96, tones = { hex("#153c3a"), hex("#0c2828"), hex("#061817"), hex("#030c0c") }, light = 0.95, sun = 1.25, sunTone = hex("#bfe8d8"), shaft = hex("#4fa08e"), shafts = 5, mote = hex("#ffe7a0") },
		lamps = { { Vector3.new(0, 35.9, -31), hex("#5fe0b0"), 17, 0.8 }, { Vector3.new(15.228, 10.687, 14.238), hex("#ffc25a"), 7, 0.8 }, { Vector3.new(6.021, 2.457, 5.83), hex("#ffd07a"), 4.672, 0.62 }, { Vector3.new(37.38, 1.632, 20.902), hex("#ffd07a"), 4.647, 0.62 }, { Vector3.new(-39.11, 2.305, 20.805), hex("#ffb347"), 4.634, 0.62 }, { Vector3.new(4.462, 2.351, 4.431), hex("#ffb347"), 4.626, 0.62 }, { Vector3.new(-32.918, 1.14, 10.547), hex("#ffb347"), 4.473, 0.62 }, { Vector3.new(-18.887, 0.837, 7.046), hex("#6fe0b4"), 4.435, 0.62 }, { Vector3.new(14.156, 2.124, 15.5), hex("#ffb347"), 4.416, 0.62 }, { Vector3.new(10.861, 2.359, 11.896), hex("#ffb347"), 4.4, 0.62 }, { Vector3.new(31.77, 1.802, 18.389), hex("#6fe0b4"), 4.398, 0.62 }, { Vector3.new(-41.288, 1.672, 14.413), hex("#ffb347"), 4.397, 0.62 }, { Vector3.new(-17.447, 0.723, 4.418), hex("#ffb347"), 4.393, 0.62 }, { Vector3.new(-26.712, 0.661, 6.392), hex("#ffb347"), 4.388, 0.62 }, { Vector3.new(-44.678, 2.521, 30.543), hex("#6fe0b4"), 4.338, 0.62 }, { Vector3.new(-44.253, 2.468, 27.833), hex("#6fe0b4"), 4.336, 0.62 }, { Vector3.new(-40.055, 0.888, -0.553), hex("#ffd07a"), 4.305, 0.62 }, { Vector3.new(18.602, 3.238, 0.438), hex("#6fe0b4"), 4.289, 0.62 }, { Vector3.new(-10.554, 1.156, 6.624), hex("#ffd07a"), 4.287, 0.62 }, { Vector3.new(1.245, 1.908, 15.586), hex("#ffb347"), 4.28, 0.62 }, { Vector3.new(43.97, 1.468, 24.279), hex("#ffd07a"), 4.268, 0.62 }, { Vector3.new(37.8, 2.785, 7.47), hex("#ffb347"), 4.266, 0.62 }, { Vector3.new(-4.319, 1.536, 5.321), hex("#ffb347"), 4.239, 0.62 }, { Vector3.new(37.573, 2.108, 15.224), hex("#ffb347"), 4.236, 0.62 }, { Vector3.new(-15.039, 1.379, 12.689), hex("#ffb347"), 4.205, 0.62 }, { Vector3.new(-7.051, 1.34, 6.192), hex("#ffd07a"), 4.186, 0.62 }, { Vector3.new(-1.888, 1.737, 11.406), hex("#6fe0b4"), 4.048, 0.62 }, { Vector3.new(18.079, 2.063, 15.397), hex("#ffd07a"), 4.027, 0.62 }, { Vector3.new(11.561, 2.625, 6.327), hex("#ffd07a"), 4.021, 0.62 }, { Vector3.new(15.508, 2.68, 8.528), hex("#ffd07a"), 4.012, 0.62 }, { Vector3.new(-29.869, 1.001, 10.938), hex("#ffd07a"), 3.997, 0.62 }, { Vector3.new(-34.007, 1.661, 16.46), hex("#ffb347"), 3.889, 0.62 }, { Vector3.new(7.449, 25.371, 12.814), hex("#ffc25a"), 4, 0.6 }, { Vector3.new(31.05, 0.623, 27.778), hex("#ffd07a"), 3.867, 0.62 }, { Vector3.new(29.776, 1.093, 22.823), hex("#ffb347"), 3.865, 0.62 }, { Vector3.new(-30.099, 1.601, 16.145), hex("#ffb347"), 3.86, 0.62 } }, -- where, tone, reach, strength
		animals = { { kind = "viper", at = CFrame.new(1, 17, 11, 0.9697, 0.03386, -0.24192, -0.0349, 0.99939, 0, 0.24177, 0.00844, 0.9703), size = 1, drift = Vector3.new(4.366, -0.055, 1.089) } },
		film = { from = Vector3.new(16, 20, 64), to = Vector3.new(-7.2, 17.263, 51.003), look = Vector3.new(0, 18.5, -10), view = 41.112, swim = Vector3.new(-22, 9.5, 16), drift = Vector3.new(5.864, -0.251, -1.246) },
	},
	{
		id = "I", name = "Open water", x = -19500, y = -52, z = 5200, yaw = 0.3, sink = 56.873,
		water = { near = 56, far = 130, tones = { hex("#d8ecca"), hex("#93bfa6"), hex("#4f8a84"), hex("#27555c") }, light = 1.1, sun = 3.2, sunTone = hex("#fbffe6"), shaft = hex("#fbffe0"), shafts = 12, mote = hex("#ffffff") },
		fish = { { at = Vector3.new(-34, 22, -10), n = 60, spread = Vector3.new(10, 4, 5), back = hex("#e8dca0"), belly = hex("#8aa08a"), long = 1.5, yaw = 0.2 } },
		animals = { { kind = "whale", at = CFrame.new(-2, 16, -2, 0.9384, -0.0011, -0.34554, 0.05234, 0.98891, 0.13898, 0.34155, -0.14851, 0.92806), size = 1, drift = Vector3.new(3.758, 0.073, 1.368) }, { kind = "whale", at = CFrame.new(38, 28, -62, 0.91132, -0.06373, -0.40674, 0.06976, 0.99756, 0, 0.40575, -0.02837, 0.91355), size = 0.95, drift = Vector3.new(3.653, 0.098, 1.626) }, { kind = "whale", at = CFrame.new(-66, 24, -96, 0.95048, -0.03319, -0.30902, 0.0349, 0.99939, 0, 0.30883, -0.01078, 0.95106), size = 1, drift = Vector3.new(3.804, 0.049, 1.236) }, { kind = "whale", at = CFrame.new(-25, 3, 3, 0.956, -0.10048, -0.27564, 0.10453, 0.99452, 0, 0.27413, -0.02881, 0.96126), size = 0.42, drift = Vector3.new(3.842, 0.147, 1.102) } },
		film = { from = Vector3.new(19.981, 11, 71.22), to = Vector3.new(-3.823, 8.948, 59.401), look = Vector3.new(0, 14, -10), view = 41.112, swim = Vector3.new(25, 8, 20), drift = Vector3.new(-5.936, 0.876, 0) },
	},
	{
		id = "J", name = "The Drowned Terraces", x = -11050, y = -62, z = 1100, yaw = 0.2, sink = 1.989,
		water = { near = 58, far = 125, tones = { hex("#dfe0b4"), hex("#a6bf98"), hex("#648f7a"), hex("#3a6358") }, light = 0.8, sun = 2.9, sunTone = hex("#fff3d8"), shaft = hex("#fff6c4"), shafts = 9, mote = hex("#fff7cf") },
		fish = { { at = Vector3.new(24, 31, -22), n = 60, spread = Vector3.new(12, 3, 6), back = hex("#d9d0a0"), belly = hex("#8d9568"), long = 1.5, yaw = 2.9 }, { at = Vector3.new(-34, 42, -40), n = 36, spread = Vector3.new(8, 2.4, 5), back = hex("#d9d0a0"), belly = hex("#8d9568"), long = 1.4, yaw = 0.2 } },
		animals = { { kind = "cobbleshark", at = CFrame.new(8, 1.4, 17, -0.92718, 0, 0.37461, 0, 1, 0, -0.37461, 0, -0.92718), size = 0.9, drift = Vector3.new(0, 0, 0) } },
		film = { from = Vector3.new(9.889, 22, 63.882), to = Vector3.new(-11.625, 18.152, 48.271), look = Vector3.new(3, 14, -14), view = 41.112, swim = Vector3.new(-12, 18, 7), drift = Vector3.new(5.594, -0.752, 2.036) },
	},
	{
		id = "K", name = "The Storm Pillars", x = -19000, y = -120, z = -8000, yaw = 0.6, sink = 4.2,
		water = { near = 60, far = 112, tones = { hex("#7a819c"), hex("#4b5170"), hex("#282d48"), hex("#121629") }, light = 0.85, sun = 2, sunTone = hex("#d6dcff"), shaft = hex("#c8c6ec"), shafts = 7, mote = hex("#e8e6d0") },
		animals = { { kind = "thresher", at = CFrame.new(-9, 17, 6, 0.94585, -0.09941, -0.30902, 0.10453, 0.99452, 0, 0.30732, -0.0323, 0.95106), size = 1, drift = Vector3.new(3.089, 0.119, 1.004) }, { kind = "thresher", at = CFrame.new(20, 49, -52, -0.9374, -0.06555, -0.34202, -0.06976, 0.99756, 0, 0.34119, 0.02386, -0.93969), size = 0.8, drift = Vector3.new(-4.58, -0.119, 1.667) } },
		film = { from = Vector3.new(19, 17, 66), to = Vector3.new(-4.2, 15.023, 53.04), look = Vector3.new(3, 20, -10), view = 41.112, swim = Vector3.new(12, 27, 14), drift = Vector3.new(-3.435, 0.377, -4.905) },
	},
	{
		id = "L", name = "The Ploughed Floor", x = -6800, y = -51, z = -14800, yaw = 0, sink = 6.741,
		water = { near = 60, far = 120, tones = { hex("#d9e6e4"), hex("#9db8bd"), hex("#5b808a"), hex("#2d4f5b") }, light = 0.8, sun = 2.3, sunTone = hex("#fffdf2"), shaft = hex("#ffffff"), shafts = 6, mote = hex("#ffffff") },
		fish = { { at = Vector3.new(24, 30, -12), n = 70, spread = Vector3.new(9, 4, 5), back = hex("#eef2ea"), belly = hex("#8fa6a8"), long = 1.3, yaw = 2.8 } },
		animals = { { kind = "seal", at = CFrame.new(-15, 19, 12, 0.96985, -0.17101, -0.17365, 0.17365, 0.98481, 0, 0.17101, -0.03015, 0.98481), size = 1, drift = Vector3.new(5.898, 0.37, 1.04) }, { kind = "seal", at = CFrame.new(4, 31, -16, 0.87811, 0.09229, -0.46947, -0.10453, 0.99452, 0, 0.4669, 0.04907, 0.88295), size = 0.75, drift = Vector3.new(0, 0, 0) } },
		film = { from = Vector3.new(17.999, 18, 63.784), to = Vector3.new(-5.375, 15.702, 51.117), look = Vector3.new(1, 19, -10), view = 42.406, swim = Vector3.new(21, 14, 16), drift = Vector3.new(-4.888, 0.627, -3.423) },
	},
	{
		id = "M", name = "The Reef Towers", x = 16600, y = -88, z = -1500, yaw = -0.4, sink = 42.328,
		water = { near = 58, far = 130, tones = { hex("#c6e6da"), hex("#78b7b2"), hex("#3c7f89"), hex("#1a4858") }, light = 0.8, sun = 2.4, sunTone = hex("#fffbe8"), shaft = hex("#ffffff"), shafts = 10, mote = hex("#ffffff") },
		fish = { { at = Vector3.new(4, 22, -16), n = 80, spread = Vector3.new(14, 5, 6), back = hex("#f3e3a8"), belly = hex("#c79a58"), long = 1.5, yaw = 0.3 }, { at = Vector3.new(34, 56, -30), n = 50, spread = Vector3.new(9, 3, 6), back = hex("#dfeade"), belly = hex("#7ea6a4"), long = 1.4, yaw = 3 } },
		animals = { { kind = "ray", at = CFrame.new(-8, 31, -2, 0.90465, -0.28158, -0.31986, 0.13917, 0.90465, -0.40278, 0.40278, 0.31986, 0.85759), size = 0.9, drift = Vector3.new(0, 0, 0) }, { kind = "ray", at = CFrame.new(17, 12, -34, -0.93454, 0.02468, -0.35499, -0.10453, 0.93454, 0.34015, 0.34015, 0.35499, -0.87079), size = 0.8, drift = Vector3.new(-2.817, -0.11, 1.025) } },
		film = { from = Vector3.new(17.999, 20, 65.789), to = Vector3.new(-5.37, 17.342, 53.1), look = Vector3.new(1, 19, -10), view = 41.749, swim = Vector3.new(9, 14, 10), drift = Vector3.new(-3.405, -0.876, -4.862) },
	},
	{
		id = "N", name = "The Sandfalls", x = -6500, y = -140, z = 14100, yaw = 0, sink = 3.999,
		water = { near = 62, far = 104, tones = { hex("#2c5b55"), hex("#173a38"), hex("#0b2324"), hex("#041113") }, light = 0.95, sun = 1.9, sunTone = hex("#d6ecd8"), shaft = hex("#7fc0ac"), shafts = 6, mote = hex("#ecdca8") },
		lamps = { { Vector3.new(-9.5, 24, -13), hex("#ffb347"), 7, 0.8 }, { Vector3.new(-6.534, 7.784, -5.409), hex("#b9a676"), 13.606, 0.216 }, { Vector3.new(-4.71, 3.057, -5.409), hex("#b9a676"), 13.04, 0.216 }, { Vector3.new(-19.097, 5.994, -5.409), hex("#b9a676"), 12.966, 0.216 }, { Vector3.new(-13.457, 5.075, -5.409), hex("#b9a676"), 11.298, 0.216 }, { Vector3.new(-19.955, 8.779, -5.409), hex("#b9a676"), 11.188, 0.216 }, { Vector3.new(-15, 1.9, 8), hex("#ffb347"), 4, 0.6 }, { Vector3.new(7, 1.9, -2), hex("#ffb347"), 4, 0.6 }, { Vector3.new(30, 1.9, -8), hex("#ffb347"), 4, 0.6 }, { Vector3.new(-34, 1.9, -4), hex("#ffb347"), 4, 0.6 }, { Vector3.new(45.538, 6.958, -18.705), hex("#b9a676"), 10.521, 0.216 }, { Vector3.new(-9.649, 8.572, -5.409), hex("#b9a676"), 10.074, 0.216 }, { Vector3.new(49.669, 4.166, -18.705), hex("#b9a676"), 9.944, 0.216 }, { Vector3.new(-10.52, 4.928, -5.409), hex("#b9a676"), 9.899, 0.216 }, { Vector3.new(-19.556, 3.708, -5.409), hex("#b9a676"), 9.712, 0.216 }, { Vector3.new(-9.734, 4.226, -5.409), hex("#b9a676"), 9.476, 0.216 }, { Vector3.new(-38.821, 3.447, -7.378), hex("#b9a676"), 9.192, 0.216 }, { Vector3.new(-36.475, 5.663, -7.378), hex("#b9a676"), 9.092, 0.216 }, { Vector3.new(51.53, 2.973, -18.705), hex("#b9a676"), 9.057, 0.216 }, { Vector3.new(50.727, 2.586, -18.705), hex("#b9a676"), 8.367, 0.216 }, { Vector3.new(57.95, 5.63, -18.705), hex("#b9a676"), 8.292, 0.216 }, { Vector3.new(-34.876, 2.581, -7.378), hex("#b9a676"), 8.033, 0.216 }, { Vector3.new(-37.475, 3.989, -7.378), hex("#b9a676"), 7.645, 0.216 }, { Vector3.new(-34.689, 2.711, -7.378), hex("#b9a676"), 7.412, 0.216 }, { Vector3.new(14.556, 2.52, -22.251), hex("#b9a676"), 7.343, 0.216 }, { Vector3.new(53.06, 2.828, -18.705), hex("#b9a676"), 7.191, 0.216 }, { Vector3.new(52.782, 4.225, -18.705), hex("#b9a676"), 7.109, 0.216 }, { Vector3.new(13.497, 4.872, -22.251), hex("#b9a676"), 6.614, 0.216 }, { Vector3.new(53.277, 3.104, -18.705), hex("#b9a676"), 6.599, 0.216 }, { Vector3.new(-39.648, 5.526, -7.378), hex("#b9a676"), 6.476, 0.216 }, { Vector3.new(47.856, 7.6, -18.705), hex("#b9a676"), 6.447, 0.216 }, { Vector3.new(14.372, 2.301, -22.251), hex("#b9a676"), 6.398, 0.216 }, { Vector3.new(-39.377, 6.015, -7.378), hex("#b9a676"), 6.295, 0.216 }, { Vector3.new(-40.546, 4.898, -7.378), hex("#b9a676"), 6.26, 0.216 }, { Vector3.new(13.563, 4.93, -22.251), hex("#b9a676"), 5.985, 0.216 }, { Vector3.new(-37.171, 2.787, -7.378), hex("#b9a676"), 5.919, 0.216 } }, -- where, tone, reach, strength
		sand = { { Vector3.new(-44.347, 22.5, -18.653), Vector3.new(-43.913, 2.187, -13.853), 0.839, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(-40.585, 22.5, -18.653), Vector3.new(-40.237, 0.8, -13.853), 1.787, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(-46.021, 41.5, -40.654), Vector3.new(-45.587, 21.965, -35.854), 0.823, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(-42.504, 41.5, -40.654), Vector3.new(-42.156, 21.8, -35.854), 1.696, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(-46.826, 61.5, -65.747), Vector3.new(-46.391, 45.924, -60.947), 0.653, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(-44.076, 61.5, -65.747), Vector3.new(-43.728, 40.8, -60.947), 1.377, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(-47.564, 79.5, -72.57), Vector3.new(-47.13, 64.372, -67.77), 0.664, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(-45.621, 79.5, -72.57), Vector3.new(-45.273, 60.8, -67.77), 1.209, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(-15.886, 22.5, -19.872), Vector3.new(-16.268, 3.885, -15.072), 1.435, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(-11.378, 22.5, -19.872), Vector3.new(-11.792, 0.8, -15.072), 2.473, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(-5.984, 22.5, -19.872), Vector3.new(-6.051, 5.609, -15.072), 1.415, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(-13.42, 41.5, -46.178), Vector3.new(-13.802, 23.253, -41.378), 1.274, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(-9.785, 41.5, -46.178), Vector3.new(-10.199, 21.8, -41.378), 2.47, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(-4.508, 41.5, -46.178), Vector3.new(-4.574, 26.941, -41.378), 0.981, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(-12.389, 61.5, -56.373), Vector3.new(-12.77, 43.322, -51.573), 1.103, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(-8.766, 61.5, -56.373), Vector3.new(-9.18, 40.8, -51.573), 1.781, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(-4.467, 61.5, -56.373), Vector3.new(-4.533, 41.998, -51.573), 1.13, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(-11.806, 79.5, -68.671), Vector3.new(-12.188, 65.477, -63.871), 0.941, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(-7.926, 79.5, -68.671), Vector3.new(-8.34, 60.8, -63.871), 1.905, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(-4.874, 79.5, -68.671), Vector3.new(-4.941, 60.949, -63.871), 0.894, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(13.055, 22.5, -32.506), Vector3.new(13.504, 4.34, -27.706), 0.762, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(16.439, 22.5, -32.506), Vector3.new(16.625, 0.8, -27.706), 1.301, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(11.206, 41.5, -43.928), Vector3.new(11.655, 24.995, -39.128), 0.607, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(14.146, 41.5, -43.928), Vector3.new(14.332, 21.8, -39.128), 1.121, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(9.851, 61.5, -47.411), Vector3.new(10.301, 42.242, -42.611), 0.487, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(12.052, 61.5, -47.411), Vector3.new(12.237, 40.8, -42.611), 0.971, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(8.229, 79.5, -67.848), Vector3.new(8.678, 62.901, -63.048), 0.55, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(9.85, 79.5, -67.848), Vector3.new(10.035, 60.8, -63.048), 1.103, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(49.481, 22.5, -31.765), Vector3.new(49.104, 5.633, -26.965), 1.016, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(52.682, 22.5, -31.765), Vector3.new(52.692, 0.8, -26.965), 2.322, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(57.543, 22.5, -31.765), Vector3.new(57.931, 5.601, -26.965), 1.205, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(51.438, 41.5, -32.305), Vector3.new(51.061, 24.057, -27.505), 0.832, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(54.776, 41.5, -32.305), Vector3.new(54.786, 21.8, -27.505), 1.816, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(58.655, 41.5, -32.305), Vector3.new(59.043, 25.138, -27.505), 0.84, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(53.14, 61.5, -56.662), Vector3.new(52.763, 45.828, -51.862), 0.888, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(56.768, 61.5, -56.662), Vector3.new(56.778, 40.8, -51.862), 1.944, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(59.512, 61.5, -56.662), Vector3.new(59.9, 44.651, -51.862), 0.746, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(55.655, 79.5, -77.817), Vector3.new(55.278, 62.626, -73.017), 0.871, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(59.085, 79.5, -77.817), Vector3.new(59.095, 60.8, -73.017), 1.343, hex("#84774f"), hex("#cfbf8e"), 0.46 } }, -- from, to, width, dark, light, strength
		animals = { { kind = "viper", at = CFrame.new(12, 22, 6, -0.9374, -0.06555, 0.34202, -0.06976, 0.99756, 0, -0.34119, -0.02386, -0.93969), size = 0.95, drift = Vector3.new(-4.227, -0.11, -1.539) } },
		film = { from = Vector3.new(15.999, 20, 62.216), to = Vector3.new(-7.024, 17.702, 48.923), look = Vector3.new(1, 21, -12), view = 41.749, swim = Vector3.new(-25, 15, 15), drift = Vector3.new(5.946, 0.502, 0.625) },
	},
	{
		id = "O", name = "The Anchor Field", x = 5000, y = -78, z = -2150, yaw = 0.4, sink = 3.934,
		water = { near = 60, far = 116, tones = { hex("#cfc09a"), hex("#968a68"), hex("#585a48"), hex("#2c352f") }, light = 0.78, sun = 2.7, sunTone = hex("#ffedc8"), shaft = hex("#fff0c8"), shafts = 7, mote = hex("#f4e6c0") },
		fish = { { at = Vector3.new(24, 30, -14), n = 46, spread = Vector3.new(10, 3, 4), back = hex("#ecd9a6"), belly = hex("#a08a5a"), long = 1.5, yaw = 3 } },
		animals = { { kind = "saltdrake", at = CFrame.new(12, 6, 13, -0.97576, -0.06823, 0.20791, -0.06976, 0.99756, 0, -0.20741, -0.0145, -0.97815), size = 0.85, drift = Vector3.new(0, 0, 0) } },
		film = { from = Vector3.new(13.994, 20, 64.432), to = Vector3.new(-8.846, 16.737, 50.813), look = Vector3.new(0, 15.5, -10), view = 41.112, swim = Vector3.new(-21, 22, 12), drift = Vector3.new(5.862, -0.752, 1.034) },
	},
	{
		id = "P", name = "The Net Rows", x = 2300, y = -33.5, z = -4450, yaw = 0, sink = 2.225,
		water = { near = 58, far = 118, tones = { hex("#d8e2c2"), hex("#a5bf9f"), hex("#6b8f7b"), hex("#456a5d") }, light = 0.85, sun = 2.7, sunTone = hex("#fff8dc"), shaft = hex("#fffbd8"), shafts = 11, mote = hex("#fffbe0") },
		fish = { { at = Vector3.new(-26, 18, -30), n = 110, spread = Vector3.new(9, 5, 5), back = hex("#eef0dc"), belly = hex("#94a694"), long = 1.5, yaw = 0.2 }, { at = Vector3.new(6, 21, 2), n = 44, spread = Vector3.new(7, 2.4, 3), back = hex("#eef0dc"), belly = hex("#94a694"), long = 1.4, yaw = 3 } },
		animals = {  },
		film = { from = Vector3.new(16, 17, 62), to = Vector3.new(-7.2, 14, 49), look = Vector3.new(0, 14, -10), view = 41.112, swim = Vector3.new(14, 16, 12), drift = Vector3.new(-5.764, -0.627, -1.544) },
	},
	{
		id = "Q", name = "The Black Plain", x = -23200, y = -318, z = -17600, yaw = 0.2, sink = 8.89,
		water = { near = 56, far = 170, tones = { hex("#1c3346"), hex("#102132"), hex("#081320"), hex("#030810") }, light = 0.9, sun = 1.5, sunTone = hex("#c2dcf0"), mote = hex("#fff0c0") },
		lamps = { { Vector3.new(0, 74, -104), hex("#3c6480"), 130, 0.55 }, { Vector3.new(-26, 24, 2), hex("#ffe9a8"), 12, 0.22 }, { Vector3.new(42, 20, 2), hex("#ffe9a8"), 10, 0.18 } }, -- where, tone, reach, strength
		animals = { { kind = "kraken", at = CFrame.new(21, 25, -4, -0.97522, 0.17196, -0.13917, 0.17365, 0.98481, 0, 0.13706, -0.02417, -0.99027), size = 0.82, drift = Vector3.new(1.581, -0.099, -0.222) } },
		film = { from = Vector3.new(15.994, 20, 64.432), to = Vector3.new(-6.847, 17.701, 50.829), look = Vector3.new(2, 21, -10), view = 41.749, swim = Vector3.new(0, 16, 13), drift = Vector3.new(-5.775, 0.502, 1.547) },
	},
} :: { Place }

Places.ById = {} :: { [string]: Place }
for _, place in Places.List do
	place.cf = CFrame.new(place.x, place.y, place.z) * CFrame.Angles(0, place.yaw, 0)
	Places.ById[place.id] = place
end

-- Are the models in the game? Until they are, the older dive sites stand.
local ready = false
function Places.on(): boolean
	ready = ready or game:GetService("ReplicatedStorage"):FindFirstChild("DivePlaces") ~= nil
	return ready
end

function Places.near(x: number, z: number, reach: number): Place?
	local r = Places.Radius + reach
	for _, place in Places.List do
		if (x - place.x) ^ 2 + (z - place.z) ^ 2 < r * r then
			return place
		end
	end
	return nil
end

function Places.floor(x: number, z: number, bed: number): number
	local place = Places.near(x, z, Places.Edge)
	if not place then
		return bed
	end
	local far = math.sqrt((x - place.x) ^ 2 + (z - place.z) ^ 2)
	local k = math.clamp((Places.Radius + Places.Edge - far) / Places.Edge, 0, 1)
	k = k * k * (3 - 2 * k)
	return bed + (place.y - place.sink - bed) * k
end

return Places

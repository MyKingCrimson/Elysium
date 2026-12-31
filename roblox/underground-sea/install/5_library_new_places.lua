-- Elysium, the underground sea: files the imported meshes as a library. Built by /underground-sea/studio-turn/src/gen.py. Edit mode, after each import group; safe to run again.
-- Every mesh is checked for its size and place against the table; a wrong one is named and NOT filed. Undo: _G.BelowUndo = true, then run again.
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end

local FILES = {
	Below_East1 = {
		{ "BellLink", "palette2", -0.001, -3.9, 0.048, 3.649, 7.951, 0.905, 0 },
		{ "Bend", "rock", 30.351, 9.325, -9.2, 12.898, 19.25, 18.4, 3 },
		{ "Bend", "step", 30.358, 4.2, -8.973, 12.083, 9.1, 18.454, 3 },
		{ "BendDark", "palette2", 32.25, 5, -0, 10.5, 12, 0, 3 },
		{ "BendRock", "rock", 22.483, 16.562, -20.248, 37.034, 45.125, 40.495, 3 },
		{ "Chisel", "crag", -62.263, 45.13, -15.884, 146.259, 115.59, 65.297, 3 },
		{ "Chisel", "step", -78.207, 36.233, -13.198, 77.459, 62.605, 12.267, 3 },
		{ "Counter", "palette2", -2, 4.635, -0, 1.9, 2.67, 1.9, 3 },
		{ "Counter", "slate", 0, 1.65, -0, 9, 3.3, 3.8, 3 },
		{ "Counter", "woodpale", 2.55, 3.45, 0.1, 3.32, 0.32, 2.22, 3 },
		{ "Counterstone", "rope", -0.002, -4.001, -0, 5.235, 6.781, 0.339, 3 },
		{ "Counterstone", "step", 0, -4, -0, 4.4, 6, 3.8, 3 },
		{ "Cradle", "palette2", -0.006, 10, -0, 1.927, 1.939, 0.339, 3 },
		{ "Cradle", "rope", 0, 6.45, -0, 6.687, 6.034, 6.09, 3 },
		{ "Cradle", "wood", 0, -0.3, -0, 6.9, 0.6, 6.6, 3 },
		{ "Cradle", "woodtar", 0, 1.1, -0, 7.2, 5, 6.2, 3 },
		{ "CradleBoom", "palette2", 30.076, 7.81, -1.775, 22.147, 13.82, 5.15, 3 },
		{ "CradleBoom", "rope", 34.042, 8.574, -0.598, 14.2, 12.348, 1.506, 3 },
		{ "CradleBoom", "woodpale", 41, 2.2, -1, 1.8, 1.8, 4.8, 3 },
		{ "CradleBoom", "woodtar", 35, 8.109, -1, 30.079, 16.28, 5.9, 3 },
		{ "CradleRope", "rope", 0.05, -60, -0, 0.383, 120, 0.283, 0 },
		{ "CutterFloor", "rope", 0, 14.503, -0, 29.456, 31.027, 21.812, 3 },
		{ "CutterFloor", "wood", 0, 0.9, -0, 30, 6, 22.385, 3 },
		{ "CutterFloor", "woodpale", 0, -0.014, -0, 25.8, 0.55, 22.146, 3 },
		{ "Dome", "rock", 0.004, 346.399, 0.497, 93.992, 15.136, 94.639, 3 },
		{ "DripGroup1", "rock", 5.004, -6.851, 2.366, 15.144, 19.758, 7.63, 0 },
		{ "DropRope", "rope", 1.551, -20.905, -0.211, 3.466, 46.199, 0.904, 0 },
		{ "DryLamp", "palette2", 6, 3.9, -0, 3.5, 3.8, 3.5, 3 },
		{ "DryLamp", "oldiron", 3.847, 3.251, -0, 8.506, 12.518, 4.2, 3 },
		{ "FarColumn", "rock", 6.65, 322, -9.043, 461.03, 676, 462.625, 3 },
		{ "FishBasket", "rope", 0, 1.15, -0, 4.2, 2.3, 3.994, 3 },
		{ "FishBasket", "white", -0.107, 3.211, 0.018, 2.795, 2.732, 2.992, 3 },
		{ "FishLine", "rope", 0, -0.25, -0, 13.011, 0.641, 0.141, 0 },
		{ "FishLine", "palette2", 0.375, -1.452, -0.084, 11.13, 2.656, 0.347, 0 },
		{ "FishLine", "white", -0.575, -1.406, -0.039, 11.13, 2.619, 0.258, 0 },
		{ "Flotsam", "wood", 1.901, 0.05, 8.884, 7.817, 0.5, 15.247, 3 },
		{ "Flotsam", "woodpale", -7.537, 0.05, -1.485, 7.214, 0.5, 12.464, 3 },
		{ "Flotsam", "woodrust", 2.21, 0.05, 6.622, 18.065, 0.5, 12.835, 3 },
		{ "Flotsam", "woodteal", 0, 0.1, -0, 8.326, 0.45, 6.197, 3 },
		{ "Garland", "palette2", -0.021, -1.132, -0, 15.172, 3.065, 0.06, 0 },
		{ "Garland", "worm", -0.31, -1.592, -0.255, 15.536, 2.769, 2.422, 0 },
		{ "Garland", "wormdim", -0.389, -1.685, -0.324, 15.845, 2.991, 2.842, 0 },
		{ "GreatAnvil", "crag", 23.676, 22.256, 0.366, 120.649, 89.488, 41.647, 3 },
		{ "GreatBell", "bell", 0, 12.262, -0, 23.8, 24.523, 23.558, 3 },
		{ "GreatBell", "palette2", 1.1, 9.31, -0, 3, 19.42, 3, 3 },
		{ "Hammer", "crag", 9.765, 40.051, -0.818, 61.566, 124.776, 46.357, 3 },
		{ "LampOne", "palette2", -0.568, 0, -1.539, 1.761, 0.087, 0.791, 0 },
		{ "LampOne", "worm", -0.718, 0.09, -0.596, 1.447, 0.207, 0.89, 0 },
		{ "LampOne", "wormdim", -0.632, -0.019, -0.664, 1.699, 0.463, 1.308, 0 },
		{ "Lamps1", "palette2", -1.558, 0, -1.361, 15.398, 0.087, 16.378, 0 },
		{ "Lamps1", "worm", -0.816, 0.132, -0.739, 15.804, 0.304, 15.473, 0 },
		{ "Lamps1", "wormdim", -0.996, -0.028, -0.89, 16.235, 0.679, 15.837, 0 },
		{ "Lamps2", "palette2", -0.345, 0, 0.62, 22.903, 0.087, 21.304, 0 },
		{ "Lamps2", "worm", -0.273, 0.138, 1.343, 23.115, 0.318, 21.789, 0 },
		{ "Lamps2", "wormdim", -0.269, -0.03, 1.384, 23.172, 0.71, 22.399, 0 },
		{ "Landing", "rope", 1, 9.5, -0, 14.218, 19.151, 16.545, 3 },
		{ "Landing", "wood", 0.75, -6.546, -0.088, 17.5, 13.61, 18, 3 },
		{ "Landing", "woodpale", -1.15, -0.019, 0.331, 13.45, 0.515, 17.904, 3 },
		{ "LeeRope", "oldiron", -1, 0.6, -0, 0.8, 0.8, 4, 0 },
		{ "LeeRope", "rope", 1.741, -27.917, -0.211, 3.886, 60.18, 0.904, 0 },
		{ "Lid", "palette2", 0.079, 0.136, 13.177, 204.222, 20.524, 17.966, 3 },
		{ "Lid", "hide", 0, -0.577, 14.677, 208, 54.845, 41.354, 3 },
		{ "LittleBells", "bell", -1.321, -5.884, -0, 40.192, 5.712, 3.364, 0 },
		{ "LittleBells", "palette2", 0.287, -5.938, -0, 48.271, 6.364, 3.295, 0 },
		{ "LittleBells", "rope", 0, -3.152, -0, 52.065, 6.491, 0.198, 0 },
		{ "LittleBells", "woodteal", 3.947, -7.395, -0, 22.683, 2.964, 0.5, 0 },
		{ "LongLadder", "wood", 0, 17.5, -0, 0.5, 35, 3.3, 3 },
		{ "LongRungs", "rope", 0.003, 22.999, -0, 0.63, 46.003, 2.94, 3 },
		{ "LongRungs", "wood", 0, 23.276, -0, 0.539, 44.093, 3.23, 3 },
		{ "LookLadder", "wood", 0, 9.7, -1.1, 3.4, 21.446, 2.648, 3 },
		{ "LookOut", "rock", 62.8, -7.85, -0, 52.4, 16.3, 20.4, 3 },
		{ "LookOut", "step", 62.8, 0.115, -0, 52.4, 0.37, 20.4, 3 },
		{ "LookPost", "palette2", 4.8, 11.225, 0.242, 9, 4.35, 0.983, 3 },
		{ "LookPost", "wood", -3.66, 6.249, -1.65, 8.48, 15.513, 4.1, 3 },
		{ "LookPost", "woodpale", -5, 1.5, -3, 7, 0.45, 1.7, 3 },
		{ "Marks", "palette2", 0.157, 17.91, 0.25, 23.192, 58.18, 0.7, 0 },
		{ "Marks", "rock", 0, 17, -6, 34, 70, 13, 0 },
		{ "Mussels", "palette2", -0.716, -1.093, 0.063, 11.932, 7.259, 1.219, 0 },
		{ "NetRack", "rope", 0.224, 4.376, -0.668, 11.878, 7.685, 1.119, 3 },
		{ "NetRack", "wood", 0, 4.272, -0, 14, 8.656, 4.09, 3 },
		{ "NicheFloor", "step", -44.338, -3.47, 1.272, 25.284, 7.06, 59.544, 3 },
		{ "Pearls", "palette2", -0.338, 1.197, -0.191, 3.277, 0.793, 2.821, 0 },
		{ "Pearls", "salt", 0, 0.1, -0, 5, 1.2, 4, 0 },
		{ "Rag", "palette2", 0, -1.536, -0.018, 22, 18.433, 4.639, 0 },
		{ "Rag", "wood", 0, 7.5, -0, 24.029, 1.699, 0.7, 0 },
		{ "RailArc", "palette2", 26.463, 6.491, -7.131, 3.739, 11.427, 12.604, 3 },
		{ "RailArc", "rope", 26.169, 7.72, -6.818, 3.994, 8.977, 14.656, 3 },
		{ "Ring", "oldiron", 0.071, -0, -0, 69.058, 69.199, 9.513, 3 },
		{ "RoofRock", "wetrock", 19.428, 298.047, -5.055, 1243.19, 461.193, 829.517, 3 },
		{ "RopeDown", "rope", 0, -30, -0.05, 3.04, 60.002, 0.34, 0 },
		{ "RopeDown", "woodpale", 0, -29.8, -0.025, 3.005, 57.92, 0.37, 0 },
		{ "SalvorsHut", "palette2", 1.325, 4.488, -0, 13.85, 7.625, 9.2, 3 },
		{ "SalvorsHut", "wood", 1.824, 3.95, 0.921, 15.647, 9.073, 10.257, 3 },
		{ "Scar", "palette2", 0.518, 0.1, -1.976, 53.85, 0, 2.312, 0 },
		{ "SeaChest", "oldiron", 0, 1.475, 0.1, 3.4, 3.05, 3.2, 3 },
		{ "SeaChest", "woodtar", 0, 1.85, -0, 4.52, 3.7, 2.9, 3 },
		{ "Shells", "palette2", 0.089, 0.548, -0.744, 11.374, 0.446, 14.599, 0 },
		{ "Shells", "white", 0.014, 0.912, -0.947, 13.67, 3.112, 17.69, 0 },
		{ "Shoal", "palette2", 1.072, -0.779, -1.02, 40.791, 2.829, 23.715, 0 },
		{ "SilkRack", "palette2", -0.2, 4.807, -0, 7.72, 4.187, 0.6, 0 },
		{ "SilkRack", "wood", 0, 3.5, -0, 9.6, 7, 0.5, 0 },
		{ "SkinRope", "palette2", -1.527, -14.761, -0.022, 30.461, 29.522, 0.428, 0 },
		{ "SmokeHouse", "palette2", 0, 6.4, -0.5, 17.85, 3.8, 5, 3 },
		{ "SmokeHouse", "slate", 0, 13.38, -1, 23, 8.06, 21.2, 3 },
		{ "SmokeHouse", "wood", 0, 8.875, -0, 34, 20.55, 24.858, 3 },
		{ "SmokeHouse", "woodpale", 1, 0.024, -0, 31.8, 0.598, 24.917, 3 },
		{ "SmokeHouse", "woodtar", 0, -3.542, -0, 30.617, 41.084, 21.663, 3 },
		{ "SplitCollar", "rope", -0.008, -9.9, -0, 4.408, 2.224, 4.424, 3 },
		{ "SplitCollar", "wetrock", 0.005, 0.831, -0.479, 18.635, 9.57, 17.581, 3 },
		{ "SplitCollar", "woodpale", 0.011, -6.036, 0.836, 10.37, 8.531, 9.575, 3 },
		{ "StairArc", "rock", 31.481, -0.1, -9.7, 14.638, 17.2, 19.4, 3 },
		{ "StairArc", "step", 31.342, 4.217, -9.565, 14.914, 9.133, 19.671, 3 },
		{ "StairBroken", "rock", 31.481, -0.1, -9.7, 14.638, 17.2, 19.4, 3 },
		{ "StairBroken", "step", 31.113, 4.213, -9.565, 15.372, 9.188, 19.671, 3 },
		{ "StairBroken", "wood", 31.818, 4.704, -8.7, 12.591, 5.773, 12.544, 3 },
		{ "StairWorn", "rock", 31.481, -0.1, -9.7, 14.638, 17.2, 19.4, 3 },
		{ "StairWorn", "step", 31.117, 4.2, -9.565, 15.364, 9.1, 19.671, 3 },
		{ "Staple", "oldiron", 0.958, 1.5, -0, 30.466, 28.506, 6.2, 3 },
		{ "Staple", "rock", 11, 1.5, -0, 9, 30, 13, 3 },
		{ "StepStone", "shore", 0.012, -1.594, -0, 14.976, 4.389, 11.5, 3 },
		{ "SternFloor", "rope", 0, 3.4, -0, 18.009, 0.612, 19.412, 3 },
		{ "SternFloor", "wood", 0, 1.275, -0, 20, 5.25, 19.908, 3 },
		{ "SternFloor", "woodpale", 1, 0.002, -0, 13.8, 0.594, 20.35, 3 },
		{ "SternFloor", "woodrust", -1, 0.01, -0, 13.8, 0.546, 18.896, 3 },
		{ "Striker", "palette2", 0.8, 0, -0, 2.8, 3.6, 3.6, 3 },
		{ "Striker", "rope", 13.639, 15.2, 0.008, 17.674, 65.6, 3.881, 3 },
		{ "Striker", "woodtar", 12.511, 0.1, -0, 25.022, 3.399, 3.2, 3 },
		{ "Stub1", "rock", 0.371, 24.82, 0.397, 23.675, 18.36, 23.115, 3 },
		{ "Stub1", "shore", 0.659, 4.08, 0.706, 42.054, 23.12, 41.059, 3 },
		{ "Stub2", "shore", 0.267, 6.63, -0.883, 30.925, 20.74, 28.937, 3 },
		{ "StuckDoor", "palette2", 29.522, 4.9, -4.397, 4.706, 6.1, 7.338, 3 },
		{ "StuckDoor", "wood", 32.05, 5.125, -3.523, 12.5, 12.65, 8.745, 3 },
		{ "Tangle", "rope", 0.108, 2.855, 0.263, 17.865, 13.333, 17.414, 3 },
		{ "Tangle", "palette2", 1.01, 1.303, -0.063, 9.772, 12.017, 11.714, 3 },
		{ "Tangle", "wood", 0.082, 1.518, 1.73, 19.587, 7.163, 18.093, 3 },
		{ "Tangle", "woodpale", 3.911, 4.272, 2.596, 19.086, 6.127, 23.747, 3 },
		{ "Tangle", "woodrust", -3.591, 3.758, -0.755, 11.564, 7.287, 18.164, 3 },
		{ "Tangle", "woodtar", 4.179, 3.82, -2.278, 10.553, 12.329, 21.057, 3 },
		{ "TornRope", "rope", 0.039, -11.365, -0.148, 2.211, 22.766, 1.417, 0 },
		{ "TornRope", "woodtar", -0.351, -18.651, -0.155, 1.1, 1.7, 0.8, 0 },
		{ "Vent", "palette2", 0, -25.9, -0, 32, 0.2, 31.198, 3 },
		{ "Vent", "hide", 1.099, -7.5, -0.09, 61.444, 37, 54.758, 3 },
		{ "WallHook", "palette2", 3.151, 0.253, 0.021, 6.721, 3.513, 0.398, 0 },
	},
	Below_East2 = {
		{ "WardenStone", "palette2", 4.6, 2.25, 3.4, 5, 1.728, 4.755, 3 },
		{ "WardenStone", "rope", 4.6, 1.1, 3.4, 4.2, 2.2, 3.994, 3 },
		{ "WardenStone", "white", 1.85, 0.9, -0.248, 7.7, 2.2, 3.895, 3 },
		{ "WardenStone", "wood", -4.324, 5.571, -0.932, 3.111, 11.257, 4.317, 3 },
		{ "Weed", "rope", 0.101, -2.794, 0.001, 5.869, 5.589, 0.497, 0 },
		{ "Weir", "wood", 0.002, 0.818, 0, 24.159, 6.22, 1.319, 3 },
		{ "Weir", "woodrust", 0, -0.144, 0, 24.145, 6.233, 1.314, 3 },
		{ "Weir", "woodtar", -0.087, -0.622, -0.123, 24.826, 16.802, 1.635, 3 },
		{ "WeirWalk", "rope", 0, 3.45, -2.2, 22.01, 0.712, 0.212, 3 },
		{ "WeirWalk", "wood", 0, 1.514, -0.249, 18.6, 4.628, 4.898, 3 },
		{ "WeirWalk", "woodpale", 0, 0, -0, 22.6, 0.4, 3.2, 3 },
		{ "WeirWalk", "woodtar", 0, -6.1, -0, 18.6, 11.851, 4.398, 3 },
		{ "Worms1", "palette2", 0.601, -5.709, -0.099, 15.722, 13.018, 14.652, 0 },
		{ "Worms1", "worm", 1.112, 0.025, -0.179, 13.763, 0.496, 15.884, 0 },
		{ "Worms2", "palette2", 0.262, -6.728, 1.035, 23.733, 15.057, 20.503, 0 },
		{ "Worms2", "worm", 0.787, 0.025, 1.333, 23.527, 0.496, 19.685, 0 },
		{ "Wrack1", "rope", 6.539, 0.471, -0.003, 12.594, 2.07, 20.182, 3 },
		{ "Wrack1", "wood", -1.672, 0.001, -0.979, 38.27, 2.384, 18.697, 3 },
		{ "Wrack1", "woodpale", -1.466, -0.054, -0.237, 33.158, 2.449, 24.171, 3 },
		{ "Wrack1", "woodrust", -3.514, 0.67, 1.621, 23.872, 0.407, 17.598, 3 },
		{ "Wrack1", "woodtar", 0.618, 1.672, -1.139, 44.882, 5.763, 19.883, 3 },
		{ "Wrack1", "woodteal", -10.191, 0.67, 1.535, 6.186, 0.356, 10.773, 3 },
		{ "Wrack2", "rope", 1.352, 0.474, 0.011, 17.49, 2.051, 20.151, 3 },
		{ "Wrack2", "wood", -1.101, -0.062, -2.761, 35.612, 2.408, 11.988, 3 },
		{ "Wrack2", "woodpale", -0.525, -0.085, 1.426, 40.938, 2.145, 20.882, 3 },
		{ "Wrack2", "woodrust", 1.345, 0.849, 2.713, 37.414, 0.546, 21.429, 3 },
		{ "Wrack2", "woodtar", -1.772, 1.902, -3.288, 32.9, 6.32, 21.383, 3 },
		{ "Wrack2", "woodteal", 2.965, 0.83, -1.858, 35.557, 0.739, 18.303, 3 },
		{ "Yoke", "palette2", 1, 0.4, -0, 47.1, 2.9, 5.728, 3 },
		{ "Yoke", "woodtar", 0, -2.64, -0.499, 82.034, 9.98, 8.335, 3 },
		{ "roof.StarsColdA", "worm", 3.146, -3.049, -15.669, 1980.63, 126.003, 1967.83, 0 },
		{ "roof.StarsColdB", "worm", -11.43, -1.02, -7.801, 1990.85, 121.112, 1988.14, 0 },
		{ "roof.StarsWarmA", "glow", 19.705, -7.005, 19.454, 1961.25, 121.282, 1940.87, 0 },
		{ "roof.StarsWarmB", "glow", 57.914, -14.651, -40.425, 1772.81, 98.533, 1917.04, 0 },
		{ "roof.ToothA", "wetrock", 49.034, -445.29, -31.786, 845.23, 909.42, 900.252, 0 },
		{ "roof.ToothB", "wetrock", 158.793, -303.81, -5.839, 1164.14, 632.38, 1178.46, 0 },
		{ "roof.ToothC", "wetrock", -6.274, -615.753, 13.818, 887.77, 1268.49, 780.595, 0 },
		{ "bell-column.Crown1", "rock", -1.625, 504, -113.242, 439.516, 312, 226.484, 3 },
		{ "bell-column.Crown2", "rock", -1.788, 504, 109.074, 436.789, 312, 218.147, 3 },
		{ "bell-column.Ground1", "shingle", -0.052, -3.1, 5.956, 193.875, 20.2, 206.118, 3 },
		{ "bell-column.Ground1", "shore", 27.585, -3.225, 44.92, 138.81, 19.951, 128.153, 3 },
		{ "bell-column.Shell1", "rock", 46.875, 181, -33.521, 54.425, 334, 67.043, 3 },
		{ "bell-column.Shell1", "shore", 59.689, 0, -37.736, 62.947, 28, 75.472, 3 },
		{ "bell-column.Shell2", "rock", 0.418, 181, -55.921, 76.578, 334, 44.793, 3 },
		{ "bell-column.Shell2", "shore", 0.52, 0, -71.494, 86.107, 28, 45.334, 3 },
		{ "bell-column.Shell3", "rock", -47.858, 181, -32.797, 57.006, 334, 65.595, 3 },
		{ "bell-column.Shell3", "shore", -57.142, 0, -36.835, 57.903, 28, 73.67, 3 },
		{ "bell-column.Shell4", "rock", -49.886, 181, 31.642, 61.172, 334, 63.284, 3 },
		{ "bell-column.Shell4", "shore", -57.743, 0, 38.874, 58.545, 28, 77.748, 3 },
		{ "bell-column.Shell5", "rock", 0.713, 181, 52.969, 74.5, 334, 39.082, 3 },
		{ "bell-column.Shell5", "shore", -1.408, 1.435, 66.405, 86.959, 30.871, 34.186, 3 },
		{ "bell-column.Shell6", "rock", 49.069, 181, 32.876, 59.537, 334, 65.753, 3 },
		{ "bell-column.Shell6", "shore", 60.075, 0, 36.434, 62.718, 28, 72.869, 3 },
		{ "breathing-water.Back1", "hide", -294.237, 76.409, -198.787, 238.236, 148.817, 317.574, 3 },
		{ "breathing-water.Back1", "hide_foot", -215.958, -16.012, -219.055, 131.182, 59.976, 358.111, 3 },
		{ "breathing-water.Back1", "salt", -311.016, 77.744, -186.47, 237.969, 132.288, 292.941, 3 },
		{ "breathing-water.Back2", "hide", -343.063, 81.19, -349.456, 173.875, 158.38, 291.274, 3 },
		{ "breathing-water.Back2", "hide_foot", -322.172, -16.044, -435.983, 215.656, 59.911, 206.084, 3 },
		{ "breathing-water.Back2", "salt", -355.775, 77.81, -309.652, 148.451, 132.42, 301.392, 3 },
		{ "breathing-water.Back3", "hide", -510.125, 79.575, -349.313, 160.251, 155.151, 291.561, 3 },
		{ "breathing-water.Back3", "hide_foot", -523.351, -16.021, -436.181, 186.702, 59.958, 205.63, 3 },
		{ "breathing-water.Back3", "salt", -504.438, 77.81, -309.548, 148.876, 132.42, 301.6, 3 },
		{ "breathing-water.Back4", "hide", -565.761, 79.077, -191.975, 236.642, 154.155, 303.95, 3 },
		{ "breathing-water.Back4", "hide_foot", -654.913, -16.18, -204.579, 152.074, 59.639, 329.158, 3 },
		{ "breathing-water.Back4", "salt", -540.492, 77.745, -186.683, 220.985, 132.289, 293.366, 3 },
		{ "breathing-water.Back5", "hide", -565.246, 74.476, 125.486, 238.601, 144.951, 330.971, 3 },
		{ "breathing-water.Back5", "hide_foot", -664.947, -16.089, 137.26, 135.92, 59.823, 354.52, 3 },
		{ "breathing-water.Back5", "salt", -540.492, 73.317, 115.739, 220.985, 123.435, 311.477, 3 },
		{ "breathing-water.Back6", "hide", -523.636, 56.434, 256.263, 187.272, 119.639, 268.735, 3 },
		{ "breathing-water.Back6", "hide_foot", -536.032, -16.007, 358.564, 212.065, 59.986, 174.173, 3 },
		{ "breathing-water.Back6", "salt", -513.494, 62.969, 219.644, 166.987, 109.822, 284.169, 3 },
		{ "breathing-water.Back7", "hide", -334.714, 52.986, 262.506, 190.571, 113.587, 244.801, 3 },
		{ "breathing-water.Back7", "hide_foot", -327.867, -16.098, 349.831, 204.266, 59.804, 188.943, 3 },
		{ "breathing-water.Back7", "salt", -354.566, 62.636, 219.645, 150.869, 109.155, 275.981, 3 },
	},
	Below_East3 = {
		{ "breathing-water.Back8", "hide", -294.223, 69.975, 126.797, 237.56, 144.871, 333.594, 3 },
		{ "breathing-water.Back8", "hide_foot", -214.752, -16.048, 133.36, 128.758, 59.903, 346.721, 3 },
		{ "breathing-water.Back8", "salt", -311.236, 71.871, 107.68, 237.528, 126.327, 295.359, 3 },
		{ "breathing-water.Ground1", "rock", -20.826, 28.796, 2.796, 82.289, 98.687, 122.182, 3 },
		{ "breathing-water.Ground1", "shingle", -35.449, 20.83, 13.618, 111.638, 119.235, 213.396, 3 },
		{ "breathing-water.Ground1", "shore", -35.725, -11.813, 9.629, 111.085, 58.468, 221.376, 3 },
		{ "breathing-water.Ground2", "rock", 44.797, 39.168, -5.058, 52.202, 76.214, 106.475, 3 },
		{ "breathing-water.Ground2", "shingle", 74.637, 13.823, 9.413, 112.225, 103.661, 221.031, 3 },
		{ "breathing-water.Ground2", "shore", 74.517, -9.518, 9.354, 111.985, 54.976, 221.15, 3 },
		{ "giants-tools.FringeShoal", "shingle", -128.937, 3.368, 10.998, 35.595, 8.276, 53.397, 3 },
		{ "giants-tools.GroundFeet", "shingle", 54.534, -12.044, 19.306, 191.592, 15.25, 143.487, 3 },
		{ "giants-tools.GroundShoal", "shingle", -137.604, -6.705, 14.764, 85.7, 27.555, 78.535, 3 },
		{ "giants-tools.GroundShoal", "shore", -136.894, -6.654, 15.097, 84.281, 27.454, 77.871, 3 },
		{ "lamp-field.FringeRock", "shingle", 70.218, 17.392, 8.688, 107.705, 43.947, 105.342, 3 },
		{ "lamp-field.GroundRock", "rock", 65.9, 22.739, -3.276, 97.374, 32.271, 95.524, 3 },
		{ "lamp-field.GroundRock", "shingle", 69.527, 9.872, 0.476, 170.113, 60.179, 152.815, 3 },
		{ "lamp-field.GroundRock", "shore", 70.512, -0.857, 0.117, 153.126, 38.05, 152.34, 3 },
		{ "lamp-field.GroundShoal", "shingle", -58.611, -9.482, -6.131, 110.573, 22.182, 95.255, 3 },
		{ "lamp-field.GroundShoal", "shore", -66.829, -9.682, -13.451, 94.137, 21.388, 53.903, 3 },
		{ "pale-banks.GroundSand1", "shingle", -134.053, -3.262, -0.35, 229.666, 11.647, 226.771, 3 },
		{ "pale-banks.GroundSand2", "shingle", 84.448, -2.323, -10.991, 213.859, 13.341, 245.455, 3 },
		{ "pale-banks.GroundSand3", "shingle", 278.536, -3.202, -10.665, 179.612, 11.605, 245.547, 3 },
		{ "upright.FringeRock", "shingle", 83.715, 6.087, 11.679, 64.658, 15.267, 50.618, 3 },
		{ "upright.GroundBow", "shingle", -28.249, -42.086, 0.475, 127.053, 10.434, 162.472, 3 },
		{ "upright.GroundBow", "shore", 28.869, -39.411, -4.955, 9.406, 5.083, 9.914, 3 },
		{ "upright.GroundRock", "shingle", 91.911, -20.203, -0.048, 117.027, 67.164, 122.485, 3 },
		{ "upright.GroundRock", "shore", 92.156, -20.203, -0.064, 116.06, 67.164, 121.08, 3 },
		{ "upright.Mark", "wood", 72.5, 10.962, -17, 1.2, 10.175, 1, 0 },
	},
}
local SURFACES = { "bell", "flute", "flute_foot", "hide", "hide_foot", "oldiron", "salt", "sand", "step", "palette2"
}
local BOTH = { ["BellLink"] = true, ["BendDark"] = true, ["Counter"] = true, ["Counterstone"] = true, ["Cradle"] = true, ["CradleBoom"] = true, ["DryLamp"] = true, ["FarColumn"] = true, ["FishLine"] = true, ["Garland"] = true, ["LampOne"] = true, ["Lamps1"] = true, ["Lamps2"] = true, ["LookPost"] = true, ["Mussels"] = true, ["NetRack"] = true, ["Pearls"] = true, ["Rag"] = true, ["RailArc"] = true, ["SalvorsHut"] = true, ["Scar"] = true, ["SeaChest"] = true, ["Shells"] = true, ["Shoal"] = true, ["SilkRack"] = true, ["SkinRope"] = true, ["SmokeHouse"] = true, ["SplitCollar"] = true, ["Striker"] = true, ["Stub1"] = true, ["Stub2"] = true, ["StuckDoor"] = true, ["Tangle"] = true, ["Vent"] = true, ["WardenStone"] = true, ["Weed"] = true, ["Worms1"] = true, ["Worms2"] = true, ["Yoke"] = true, ["bell-column.Crown1"] = true, ["bell-column.Crown2"] = true, ["bell-column.Shell1"] = true, ["bell-column.Shell2"] = true, ["bell-column.Shell3"] = true, ["bell-column.Shell4"] = true, ["bell-column.Shell5"] = true, ["bell-column.Shell6"] = true
}
local NEON = { glow = { 235, 145, 72 }, lamp = { 235, 145, 72 }, green = { 120, 215, 130 }, flame = { 255, 120, 40 }, magma = { 255, 105, 30 }, ember = { 150, 52, 20 }, worm = { 52, 128, 118 }, wormdim = { 18, 52, 48 }, eyeglint = { 255, 100, 28 }, Glow = { 235, 145, 72 }, Pane = { 235, 145, 72 } }
local SHINE = { core_fire = 2.2, holder_hot = 0.7 } -- how strong a surface glows where its picture says so
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
if undo then
	local old = ServerStorage:FindFirstChild("BelowLibrary")
	if old then old.Parent = nil end
	log("library taken out")
	return done("Library")
end
local lib = ServerStorage:FindFirstChild("BelowLibrary") or Instance.new("Folder")
lib.Name, lib.Parent = "BelowLibrary", ServerStorage
local plates = lib:FindFirstChild("Surfaces") or Instance.new("Folder")
plates.Name, plates.Parent = "Surfaces", lib
local pieces = lib:FindFirstChild("Pieces") or Instance.new("Folder")
pieces.Name, pieces.Parent = "Pieces", lib

-- what lies in Workspace, by name (the importer may put files inside each other or add .001)
local seen = {}
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and (string.find(d.Name, "__", 1, true)) then seen[(string.gsub(d.Name, "%.%d%d%d$", ""))] = d end
end
local function sorted(v) local t = { v.X, v.Y, v.Z } table.sort(t) return t end
local filed, wrong, missing = 0, {}, {}
for _, name in SURFACES do
	local p = seen["Surf__" .. name]
	if p then
		p.Name, p.Anchored, p.Parent = name, true, plates
		if not p:FindFirstChildOfClass("SurfaceAppearance") and p.TextureID == "" then table.insert(wrong, "surface without a picture: " .. name) end
		local a = p:FindFirstChildOfClass("SurfaceAppearance")
		if a and SHINE[name] then
			local ok, mask = pcall(function() (a :: any).EmissiveStrength = SHINE[name] return (a :: any).EmissiveMaskContent end)
			log(("%s glows: %s"):format(name, tostring(ok and mask ~= nil and mask ~= Content.none)))
		end
		filed += 1
	elseif not plates:FindFirstChild(name) then table.insert(missing, "surface " .. name) end
end
for file, list in FILES do
	local o, x, y = seen["MarkO__" .. file], seen["MarkX__" .. file], seen["MarkY__" .. file]
	if o and x and y then
		local s = (x.Position - o.Position).Magnitude / 40
		local ex, ez = (x.Position - o.Position).Unit, -(y.Position - o.Position).Unit
		local T = CFrame.fromMatrix(o.Position, ex, ez:Cross(ex), ez)
		if math.abs(s - 1) > 0.001 then log(("%s came in %.3f times its size, put right"):format(file, s)) end
		local good = 0
		for _, m in list do
			local piece, surface, cx, cy, cz, sx, sy, sz = table.unpack(m)
			local name = piece .. "__" .. surface
			local p = seen[name]
			if p then
				local rel = T:ToObjectSpace(p.CFrame)
				local at, size = rel.Position / s, p.Size / s
				local a, b = sorted(size), sorted(Vector3.new(sx, sy, sz))
				local off = math.max(math.abs(a[1] - b[1]), math.abs(a[2] - b[2]), math.abs(a[3] - b[3]))
				local far = (at - Vector3.new(cx, cy, cz)).Magnitude
				local most = math.max(sx, sy, sz)
				if off > 0.06 + 0.004 * most or far > 0.06 + 0.004 * most then
					table.insert(wrong, ("%s: size off %.2f, place off %.2f"):format(name, off, far))
				else
					local q = p:Clone()
					q.Name = name
					q.Size = size
					q.CFrame = rel - rel.Position + at
					q:SetAttribute("Surface", surface)
					q.Anchored, q.CanTouch, q.CanQuery, q.Massless = true, false, true, true
					q.Material, q.Color = Enum.Material.Slate, Color3.new(1, 1, 1)
					local neon = NEON[surface]
					if neon then
						for _, c in q:GetChildren() do if c:IsA("SurfaceAppearance") then c.Parent = nil end end
						q.TextureID = ""
						q.Material, q.Color = Enum.Material.Neon, Color3.fromRGB(neon[1], neon[2], neon[3])
					end
					if BOTH[piece] then q.DoubleSided = true end
					q.CanCollide = m[9] ~= 0
					if m[9] == 0 then q.CanQuery = false end
					-- the property alone does not change the real collision and clones lose it: the mesh has to be made with it
					local fidelity = if m[9] == 2 then Enum.CollisionFidelity.Hull
						elseif m[9] == 0 or m[9] == 1 then Enum.CollisionFidelity.Box
						else Enum.CollisionFidelity.PreciseConvexDecomposition
					q:ApplyMesh(game:GetService("AssetService"):CreateMeshPartAsync(q.MeshContent,
						{ CollisionFidelity = fidelity, RenderFidelity = Enum.RenderFidelity.Automatic }))
					q.Size = size
					q.CastShadow = most > 20 and not neon and m[9] ~= 0
					local model = pieces:FindFirstChild(piece) or Instance.new("Folder")
					model.Name, model.Parent = piece, pieces
					local was = model:FindFirstChild(name)
					if was then was.Parent = nil end
					q.Parent = model
					p.Parent = nil
					filed += 1
					good += 1
				end
			else
				local model = pieces:FindFirstChild(piece)
				if not (model and model:FindFirstChild(name)) then table.insert(missing, file .. " / " .. name) end
			end
		end
		if good == #list then -- whole: its marks and empty shell go
			local top = o
			while top.Parent and top.Parent ~= workspace do top = top.Parent end
			o.Parent, x.Parent, y.Parent = nil, nil, nil
			local left = false
			for _, d in top:GetDescendants() do if d:IsA("BasePart") then left = true end end
			if not left then top.Parent = nil end
		end
		log(("%s: %d of %d filed"):format(file, good, #list))
	else
		local n = 0
		for _, m in list do local f = pieces:FindFirstChild(m[1]) if f and f:FindFirstChild(m[1] .. "__" .. m[2]) then n += 1 end end
		if n < #list then table.insert(missing, ("file %s (%d of %d here)"):format(file, n, #list)) end
	end
end
local sky = {} -- the roof's meshes go where the client can copy them
for _, f in pieces:GetChildren() do if string.sub(f.Name, 1, 5) == "roof." then table.insert(sky, f) end end
if #sky > 0 then
	local shelf = RS:FindFirstChild("BelowRoofMeshes") or Instance.new("Folder")
	shelf.Name, shelf.Parent = "BelowRoofMeshes", RS
	for _, f in sky do
		local name = string.sub(f.Name, 6)
		local was, part = shelf:FindFirstChild(name), f:GetChildren()[1]:Clone()
		if was then was.Parent = nil end
		part.Name, part.CanCollide, part.CanQuery, part.CastShadow = name, false, false, false
		part.Parent = shelf
	end
	log(#sky .. " meshes for the roof of stars")
end
log(("filed now %d; wrong %d; missing %d"):format(filed, #wrong, #missing))
for _, w in wrong do log("WRONG " .. w) end
for i, w in missing do if i <= 40 then log("missing " .. w) end end
return done("Library")

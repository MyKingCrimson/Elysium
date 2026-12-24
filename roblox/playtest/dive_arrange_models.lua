-- Elysium: puts the imported diving models where the game looks for them. Built by roblox/diving/model/arrange.py.
-- Command bar, Edit mode, after the import: every file stands in Workspace as a Model with the file's name. Safe to run again.
-- Nothing is moved unless every mesh of every file found is there, in the right size and the right way round.
local PICTURE = { -- the number of each uploaded picture, as "rbxassetid://..."; an empty one leaves the mesh in its corner colours
	bone = "rbxassetid://72710732397921", -- dive_bone.png
	canvas = "", -- dive_canvas.png
	clay = "rbxassetid://98761492018426", -- dive_clay.png
	copper = "rbxassetid://122763828376115", -- dive_copper.png
	coral = "rbxassetid://85632367626349", -- dive_coral.png
	glass = "rbxassetid://127150871612143", -- dive_glass.png
	iron = "rbxassetid://119961637672398", -- dive_iron.png
	lapis = "rbxassetid://138903392337851", -- dive_lapis.png
	rope = "rbxassetid://85951499275217", -- dive_rope.png
	shell = "rbxassetid://82733623964842", -- dive_shell.png
	silt = "rbxassetid://74170606002195", -- dive_silt.png
	silver = "rbxassetid://102724183208046", -- dive_silver.png
	stone = "rbxassetid://136677195350153", -- dive_stone.png
	weed = "rbxassetid://109574179669270", -- dive_weed.png
	wood_deck = "rbxassetid://128874303580318", -- dive_wood_deck.png
	wood_hull = "rbxassetid://70799265826783", -- dive_wood_hull.png
}
local SAME = { ice = "glass" }
local SOLID = { stone = true, wood_hull = true, wood_deck = true, bone = true } -- a swimmer bumps into these
local THIN = { weed = true, canvas = true, coral = true, shell = true, glow = true } -- seen from both sides
local GLOW = { GlowTeal = Color3.fromRGB(70, 235, 210), GlowViolet = Color3.fromRGB(165, 110, 255) }
local FILES = { -- mesh, material, middle, size
	Barge = {
		{ "Hull_wood_deck", "wood_deck", -2.262, 8.687, 3.616, 23.936, 17.787, 81.056 },
		{ "Hull_wood_hull", "wood_hull", -4.709, 11.052, -3.807, 28.778, 27.104, 101.804 },
		{ "Hull_iron", "iron", -4.652, 11.061, 14.498, 27.335, 25.059, 64.395 },
		{ "Cargo_clay", "clay", -2.150, 2.367, -9.304, 29.811, 6.212, 34.065 },
		{ "Cargo_clay_2", "clay", -0.521, 2.197, 23.934, 33.959, 6.134, 33.670 },
		{ "Spar_wood_hull", "wood_hull", 0.270, 6.972, 6.877, 28.297, 8.096, 11.822 },
		{ "Spar_rope", "rope", 17.008, 3.189, 15.978, 10.267, 5.874, 24.115 },
		{ "Silt_silt", "silt", -0.654, 0.717, 3.472, 58.870, 2.533, 103.152 },
		{ "Stones_stone", "stone", -0.750, 2.450, 0.226, 69.696, 7.373, 89.457 },
		{ "Life_shell", "shell", -2.550, 10.178, -2.462, 66.127, 24.368, 99.550 },
		{ "Life_coral", "coral", -9.048, 9.733, -22.899, 34.975, 19.186, 41.729 },
		{ "Life_coral_2", "coral", -6.504, 11.032, 21.931, 60.687, 21.942, 48.024 },
		{ "Life_weed", "weed", 0.018, 10.435, 2.153, 93.796, 22.082, 114.160 },
		{ "Kelp_weed", "weed", -0.048, 17.624, 8.704, 75.838, 35.261, 84.010 },
		{ "Dens_stone", "stone", -12.921, 0.405, 2.208, 6.314, 3.210, 5.750 },
		{ "Dens_coral", "coral", -10.694, 1.225, 0.759, 0.817, 1.469, 0.932 },
		{ "Dens_silt", "silt", -15.559, 0.022, 3.348, 2.291, 1.046, 2.000 },
	},
	Finds = {
		{ "amphorae_clay", "clay", 0.357, 1.557, 1.157, 7.633, 4.134, 5.894 },
		{ "iron_iron", "iron", 0.195, 0.863, 0.075, 4.103, 1.889, 2.928 },
		{ "oak_wood_hull", "wood_hull", 0.003, 0.791, 0.499, 5.283, 1.674, 2.610 },
		{ "copper_copper", "copper", 0.433, 0.576, 0.212, 4.827, 2.607, 3.325 },
		{ "cask_wood_hull", "wood_hull", 0.000, 1.000, 0.000, 2.760, 2.160, 3.396 },
		{ "cask_iron", "iron", 0.000, 1.000, 0.000, 2.830, 2.160, 3.178 },
		{ "bell_copper", "copper", 0.000, 0.880, 0.000, 1.900, 1.760, 1.852 },
		{ "bell_iron", "iron", -0.004, 1.092, -0.006, 0.680, 2.163, 0.333 },
		{ "chest_wood_hull", "wood_hull", 0.002, 1.567, 0.517, 3.195, 3.135, 3.031 },
		{ "chest_iron", "iron", 0.000, 1.640, 0.498, 2.500, 3.279, 3.055 },
		{ "chest_silver", "silver", 0.000, 0.899, -0.002, 2.619, 0.798, 1.658 },
		{ "silver_silver", "silver", 0.043, 0.096, -0.069, 2.618, 0.794, 1.759 },
		{ "red_coral", "coral", -0.142, 1.469, 0.282, 2.780, 3.003, 2.145 },
		{ "red_stone", "stone", 0.028, 0.013, -0.037, 1.527, 0.628, 1.400 },
		{ "clam_shell", "shell", 0.000, 2.422, 0.706, 7.686, 5.217, 3.859 },
		{ "clam_coral", "coral", 0.036, 1.169, 0.404, 5.174, 1.236, 3.300 },
		{ "clam_glow", "glow", 0.000, 2.070, -0.690, 1.242, 1.242, 1.242 },
		{ "dark_clam_shell", "shell", 0.000, 2.400, 0.681, 7.686, 5.175, 3.810 },
		{ "dark_clam_coral", "coral", 0.036, 1.169, 0.404, 5.174, 1.236, 3.300 },
		{ "dark_clam_glow", "glow", 0.000, 2.070, -0.690, 1.242, 1.242, 1.242 },
		{ "glass_glass", "glass", 0.149, 1.035, 0.371, 1.634, 2.130, 1.224 },
		{ "glass_stone", "stone", 0.015, 0.015, -0.027, 1.350, 0.531, 1.230 },
		{ "toll_silver", "silver", -0.081, 0.093, -0.121, 2.693, 0.788, 2.663 },
		{ "idol_stone", "stone", -0.002, 0.207, -0.003, 1.238, 0.443, 1.110 },
		{ "idol_lapis", "lapis", 0.000, 1.936, -0.016, 1.166, 3.057, 0.893 },
		{ "hoard_wood_hull", "wood_hull", -0.060, 2.090, 0.233, 3.551, 3.453, 3.027 },
		{ "hoard_iron", "iron", -0.111, 2.070, 0.175, 2.872, 3.358, 2.883 },
		{ "hoard_silver", "silver", 0.088, 0.652, -0.238, 4.107, 2.326, 2.964 },
		{ "hoard_stone", "stone", 1.875, 0.341, 0.787, 1.137, 0.407, 1.106 },
		{ "hoard_lapis", "lapis", 1.773, 1.521, 0.716, 0.811, 2.162, 0.736 },
		{ "hoard_clay", "clay", -1.995, 0.788, 0.785, 3.892, 1.299, 4.431 },
		{ "name_wood_hull", "wood_hull", 0.025, 0.599, 0.001, 0.299, 1.810, 0.255 },
		{ "name_rope", "rope", 0.202, 1.191, -0.064, 0.280, 0.432, 0.236 },
		{ "name_bone", "bone", 0.319, 0.609, -0.165, 0.615, 0.772, 0.230 },
		{ "name_iron", "iron", 0.310, 0.621, -0.230, 0.340, 0.419, 0.082 },
	},
	Gardens = {
		{ "Reef_stone", "stone", -40.889, 10.707, -44.358, 113.752, 26.598, 75.652 },
		{ "Reef_stone_2", "stone", -40.730, 10.897, 23.920, 111.625, 26.219, 68.056 },
		{ "Reef_stone_3", "stone", 48.585, 10.296, -23.487, 72.214, 25.415, 74.736 },
		{ "Reef_stone_4", "stone", 53.158, 9.870, 43.206, 81.371, 24.268, 62.766 },
		{ "Reef_coral", "coral", -64.403, 13.724, -45.625, 66.432, 28.281, 76.850 },
		{ "Reef_coral_2", "coral", -9.191, 12.292, -33.749, 45.509, 25.430, 43.990 },
		{ "Reef_coral_3", "coral", -67.431, 12.210, 22.401, 52.851, 25.287, 64.634 },
		{ "Reef_coral_4", "coral", -15.160, 13.672, 23.605, 57.331, 28.130, 68.808 },
		{ "Reef_coral_5", "coral", 35.255, 13.623, -21.492, 48.435, 28.056, 73.457 },
		{ "Reef_coral_6", "coral", 72.248, 11.493, -21.641, 29.758, 23.786, 73.796 },
		{ "Reef_coral_7", "coral", 22.127, 11.591, 48.242, 23.871, 24.019, 52.946 },
		{ "Reef_coral_8", "coral", 62.382, 12.698, 42.606, 63.125, 26.270, 59.296 },
		{ "Low_coral", "coral", 1.108, 2.793, -52.085, 175.190, 6.340, 81.010 },
		{ "Low_coral_2", "coral", 3.206, 2.924, 37.738, 173.908, 6.552, 102.138 },
		{ "Low_stone", "stone", 11.734, 2.494, 5.738, 142.778, 5.855, 158.785 },
		{ "Fans_weed", "weed", 9.270, 11.812, -2.079, 101.942, 9.350, 83.525 },
		{ "Fans_coral", "coral", 3.051, 5.337, -11.036, 164.225, 11.266, 152.182 },
		{ "CountingStones_stone", "stone", -0.026, 1.731, 0.541, 94.664, 4.218, 93.568 },
		{ "CountingStones_shell", "shell", 0.026, 2.797, 0.649, 94.134, 3.273, 93.491 },
		{ "Silt_silt", "silt", 9.221, 0.731, 4.383, 112.281, 2.562, 154.410 },
		{ "Life_weed", "weed", -0.250, 1.644, 0.507, 181.701, 3.575, 179.938 },
		{ "GlowTeal_glow", "glow", 0.088, 11.789, -0.068, 179.704, 24.595, 170.224 },
		{ "GlowViolet_glow", "glow", -3.094, 13.757, -8.227, 175.666, 28.499, 166.305 },
		{ "Dens_stone", "stone", -5.840, 0.405, 5.273, 86.151, 3.210, 75.620 },
		{ "Dens_coral", "coral", -3.736, 1.225, 3.778, 80.900, 1.469, 70.893 },
		{ "Dens_silt", "silt", -8.558, 0.022, 6.348, 82.291, 1.046, 72.000 },
	},
	Gardens_Low = {
		{ "Reef_stone", "stone", -40.950, 10.756, -12.104, 113.630, 26.503, 140.145 },
		{ "Reef_stone_2", "stone", 51.570, 10.330, 6.883, 84.547, 25.515, 135.445 },
		{ "Reef_coral", "coral", -64.644, 13.726, -45.603, 65.897, 28.277, 76.806 },
		{ "Reef_coral_2", "coral", -9.783, 12.251, -32.612, 45.928, 25.337, 45.901 },
		{ "Reef_coral_3", "coral", -67.383, 12.015, 22.281, 52.985, 24.898, 64.864 },
		{ "Reef_coral_4", "coral", -15.164, 13.672, 23.605, 56.585, 28.130, 68.807 },
		{ "Reef_coral_5", "coral", 35.255, 13.485, -22.124, 48.435, 27.753, 72.192 },
		{ "Reef_coral_6", "coral", 72.247, 11.347, -22.245, 29.761, 23.486, 72.589 },
		{ "Reef_coral_7", "coral", 22.251, 11.595, 48.224, 22.735, 24.012, 52.910 },
		{ "Reef_coral_8", "coral", 62.436, 12.438, 42.437, 63.016, 25.740, 59.555 },
		{ "Low_coral", "coral", 1.323, 2.800, -49.559, 174.697, 6.354, 86.061 },
		{ "Low_coral_2", "coral", 3.206, 2.913, 40.554, 173.908, 6.548, 96.357 },
		{ "Low_stone", "stone", 11.734, 2.494, 5.738, 142.778, 5.853, 158.785 },
		{ "Fans_weed", "weed", 9.270, 11.812, -2.079, 101.942, 9.350, 83.525 },
		{ "Fans_coral", "coral", 3.102, 4.902, -11.133, 162.999, 10.397, 151.967 },
		{ "CountingStones_stone", "stone", -0.026, 1.731, 0.524, 94.664, 4.313, 93.863 },
		{ "CountingStones_shell", "shell", 0.026, 2.797, 0.649, 94.134, 3.273, 93.491 },
		{ "Silt_silt", "silt", 9.221, 0.720, 4.383, 112.281, 2.584, 154.409 },
		{ "Life_weed", "weed", -0.250, 1.644, 0.507, 181.701, 3.575, 179.938 },
		{ "GlowTeal_glow", "glow", -0.010, 11.789, -0.145, 179.901, 24.595, 170.071 },
		{ "GlowViolet_glow", "glow", -3.079, 13.757, -8.227, 175.696, 28.499, 166.305 },
		{ "Dens_stone", "stone", -5.840, 0.408, 5.265, 86.151, 3.216, 75.624 },
		{ "Dens_coral", "coral", -3.795, 1.102, 3.766, 80.781, 1.224, 70.581 },
		{ "Dens_silt", "silt", -8.548, 0.016, 6.348, 82.271, 1.011, 72.000 },
	},
	Grave = {
		{ "Ship_wood_hull", "wood_hull", 0.000, 6.752, 0.003, 16.444, 17.736, 70.182 },
		{ "Ship_wood_deck", "wood_deck", 0.000, 4.600, -0.100, 16.832, 3.382, 41.200 },
		{ "Others_wood_hull", "wood_hull", -0.456, 5.982, 1.083, 90.412, 18.373, 77.459 },
		{ "Crew_rope", "rope", -0.983, 3.577, -1.014, 52.003, 5.154, 79.956 },
		{ "Ice_ice", "ice", 0.046, 7.119, 0.747, 125.250, 16.066, 114.421 },
		{ "Stones_stone", "stone", -0.115, 4.791, 0.053, 105.758, 11.561, 100.062 },
		{ "Snow_silt", "silt", -0.738, 0.944, -4.538, 113.580, 2.989, 125.301 },
	},
	Jaeger = {
		{ "Stern_wood_hull", "wood_hull", -0.585, 12.862, 28.937, 30.440, 40.257, 55.626 },
		{ "Stern_wood_deck", "wood_deck", -0.384, 12.490, 29.188, 22.035, 10.167, 49.514 },
		{ "Stern_bone", "bone", -0.625, 12.523, 30.655, 30.170, 32.358, 54.988 },
		{ "Stern_iron", "iron", -0.167, 11.510, 30.384, 27.724, 34.195, 56.467 },
		{ "Stern_glow", "glow", -3.687, 11.069, 41.979, 12.118, 6.258, 25.350 },
		{ "Bow_wood_hull", "wood_hull", -10.261, 15.316, -33.952, 42.125, 31.418, 54.958 },
		{ "Bow_wood_deck", "wood_deck", -13.605, 13.273, -35.145, 18.993, 18.231, 41.327 },
		{ "Bow_bone", "bone", -9.368, 19.834, -45.629, 48.780, 42.096, 65.674 },
		{ "Bow_iron", "iron", -10.467, 14.111, -38.780, 33.539, 27.980, 50.131 },
		{ "Bow_glow", "glow", -20.883, 14.946, -57.979, 6.629, 10.207, 2.921 },
		{ "Mast_wood_hull", "wood_hull", 32.135, 5.122, -10.648, 54.732, 10.547, 30.308 },
		{ "Mast_iron", "iron", 30.736, 5.247, -10.000, 33.148, 7.443, 19.041 },
		{ "Mast_bone", "bone", 41.314, 2.841, -12.905, 39.191, 8.582, 35.076 },
		{ "Rigging_rope", "rope", 3.015, 12.156, 0.003, 54.132, 23.965, 92.225 },
		{ "Rigging_canvas", "canvas", 26.420, 4.182, -11.082, 19.162, 8.837, 14.899 },
		{ "Debris_wood_hull", "wood_hull", 0.873, 0.400, -4.920, 55.770, 2.744, 36.364 },
		{ "Debris_bone", "bone", 2.144, 4.531, -1.245, 30.823, 8.557, 8.585 },
		{ "Debris_iron", "iron", 3.020, 0.800, 0.819, 14.868, 1.944, 14.369 },
		{ "Reef_stone", "stone", 0.923, 3.365, -8.259, 68.800, 9.270, 95.432 },
		{ "Reef_silt", "silt", -4.925, 0.954, -1.267, 53.577, 3.007, 117.879 },
		{ "Life_coral", "coral", -1.094, 14.827, -27.206, 60.349, 32.041, 75.766 },
		{ "Life_coral_2", "coral", -0.080, 11.255, 32.608, 65.572, 22.184, 44.228 },
		{ "Life_shell", "shell", 4.889, 13.953, -4.184, 69.939, 29.947, 122.054 },
		{ "Life_weed", "weed", 1.916, 15.578, -0.285, 96.392, 31.469, 128.683 },
		{ "Kelp_weed", "weed", 1.844, 20.274, 0.104, 86.788, 40.561, 115.845 },
		{ "Dens_stone", "stone", -0.839, 0.405, 10.505, 38.150, 3.210, 34.343 },
		{ "Dens_coral", "coral", 1.264, 1.225, 9.322, 32.900, 1.469, 30.059 },
		{ "Dens_silt", "silt", -3.559, 0.022, 11.848, 34.291, 1.046, 31.000 },
	},
	Life = {
		{ "Fish_fish", "fish", -0.027, 0.138, 0.137, 2.514, 1.527, 4.874 },
		{ "JellyBell_glow", "glow", 0.000, 0.406, 0.000, 1.992, 1.188, 1.992 },
		{ "JellyArms1_glow", "glow", 0.000, 0.005, -0.002, 1.074, 1.078, 1.036 },
		{ "JellyArms2_glow", "glow", 0.000, 0.004, -0.002, 0.976, 1.058, 0.938 },
		{ "JellyArms3_glow", "glow", 0.000, 0.002, -0.002, 0.878, 1.038, 0.840 },
	},
	Offering = {
		{ "Rings_stone", "stone", -0.012, 0.348, 0.047, 68.985, 1.617, 68.936 },
		{ "Pillars_stone", "stone", 13.504, 9.496, 27.829, 59.432, 20.085, 150.118 },
		{ "Shrine_stone", "stone", 0.018, 13.918, -62.000, 26.159, 27.963, 22.800 },
		{ "Praying_stone", "stone", -21.998, 4.939, 0.007, 3.280, 8.260, 3.617 },
		{ "Praying_stone_2", "stone", -21.923, 9.635, 0.000, 2.188, 2.711, 2.258 },
		{ "Praying_stone_3", "stone", -11.019, 4.916, 26.006, 4.634, 8.307, 4.426 },
		{ "Praying_stone_4", "stone", -10.991, 9.635, 25.965, 2.212, 2.711, 2.090 },
		{ "Praying_stone_5", "stone", 22.005, 4.916, -0.007, 3.282, 8.307, 3.682 },
		{ "Praying_stone_6", "stone", 21.923, 9.635, 0.000, 2.188, 2.711, 2.258 },
		{ "Praying_stone_7", "stone", 10.999, 4.920, 25.978, 4.581, 8.299, 4.346 },
		{ "Praying_stone_8", "stone", 10.991, 9.635, 25.965, 2.212, 2.711, 2.090 },
		{ "Given_silver", "silver", -0.099, 0.977, -8.600, 32.129, 0.299, 16.411 },
		{ "Given_silver_2", "silver", -0.474, 0.978, 7.935, 31.089, 0.307, 17.424 },
		{ "Given_clay", "clay", -0.858, 2.141, -1.901, 56.751, 4.384, 55.925 },
		{ "Given_silt", "silt", 1.411, 1.032, -1.135, 44.163, 0.938, 47.745 },
		{ "Given_wood_hull", "wood_hull", -0.839, 1.360, -1.201, 55.121, 1.991, 61.322 },
		{ "Given_bone", "bone", -1.094, 1.600, -1.280, 55.456, 0.800, 62.016 },
		{ "Silt_silt", "silt", 3.281, 0.967, -2.827, 111.798, 3.033, 174.843 },
		{ "Life_shell", "shell", 1.042, 13.838, 10.276, 33.173, 28.580, 166.344 },
		{ "Life_coral", "coral", 9.399, 12.772, 8.559, 57.720, 28.261, 164.782 },
	},
	Press = {
		{ "Vault_stone", "stone", -0.011, 9.482, -18.870, 25.248, 19.040, 30.448 },
		{ "Press_wood_hull", "wood_hull", 0.010, 6.597, 24.016, 7.480, 13.511, 26.086 },
		{ "Press_stone", "stone", 0.000, 1.603, 27.043, 7.200, 3.579, 21.287 },
		{ "Court_stone", "stone", 2.795, 7.660, 23.124, 49.092, 16.803, 53.508 },
		{ "Vats_stone", "stone", -0.258, 3.642, 6.024, 73.253, 9.160, 58.005 },
		{ "Footprint_stone", "stone", 57.593, 0.072, 33.902, 52.244, 6.709, 43.766 },
		{ "Rubble_stone", "stone", -0.035, 0.353, 5.150, 73.457, 2.478, 76.105 },
		{ "Silt_silt", "silt", -1.258, 0.769, 13.644, 93.020, 2.639, 90.641 },
		{ "Life_shell", "shell", 22.511, 8.320, 9.639, 116.691, 20.527, 88.925 },
		{ "Life_coral", "coral", 32.715, 9.270, 10.076, 100.100, 22.961, 89.525 },
		{ "Dens_stone", "stone", -27.921, 0.405, -7.792, 6.314, 3.210, 5.750 },
		{ "Dens_coral", "coral", -25.694, 1.225, -9.241, 0.817, 1.469, 0.932 },
		{ "Dens_silt", "silt", -30.559, 0.022, -6.652, 2.291, 1.046, 2.000 },
	},
	Street = {
		{ "West_stone", "stone", -21.436, 10.335, -24.720, 18.702, 20.749, 68.181 },
		{ "West_stone_2", "stone", -21.458, 11.605, 31.519, 18.744, 23.289, 51.546 },
		{ "West_wood_hull", "wood_hull", -21.254, 4.545, -1.194, 16.398, 9.028, 106.780 },
		{ "East_stone", "stone", 21.461, 10.927, -28.074, 18.709, 21.933, 60.712 },
		{ "East_stone_2", "stone", 21.457, 10.645, 27.244, 18.640, 21.369, 56.431 },
		{ "East_wood_hull", "wood_hull", 21.257, 4.539, -1.885, 16.404, 9.019, 104.484 },
		{ "Lane_stone", "stone", -0.019, 0.015, -0.005, 24.380, 0.962, 126.980 },
		{ "Arch_stone", "stone", 0.001, 10.980, -63.994, 26.467, 22.038, 3.381 },
		{ "Rubble_stone", "stone", 0.053, 0.648, -0.572, 61.624, 3.088, 125.569 },
		{ "Silt_silt", "silt", -0.096, 0.914, 6.249, 82.866, 2.927, 137.745 },
		{ "Life_weed", "weed", 0.962, 11.825, 4.195, 95.308, 23.947, 147.163 },
		{ "Life_coral", "coral", 0.656, 8.866, -22.193, 61.176, 18.120, 73.400 },
		{ "Life_coral_2", "coral", 0.335, 10.998, 36.300, 58.932, 23.895, 43.945 },
		{ "Life_shell", "shell", 0.131, 8.116, -2.958, 62.517, 17.978, 119.621 },
		{ "Dens_stone", "stone", 24.079, 0.405, -13.792, 6.314, 3.210, 5.750 },
		{ "Dens_coral", "coral", 26.306, 1.225, -15.241, 0.817, 1.469, 0.932 },
		{ "Dens_silt", "silt", 21.441, 0.022, -12.652, 2.291, 1.046, 2.000 },
	},
	TollFleet = {
		{ "First_wood_deck", "wood_deck", 51.162, 10.289, -18.075, 30.908, 17.386, 79.900 },
		{ "First_wood_hull", "wood_hull", 52.484, 11.865, -25.254, 35.343, 28.729, 100.291 },
		{ "First_iron", "iron", 52.632, 10.378, -7.486, 33.705, 23.771, 61.992 },
		{ "Second_wood_deck", "wood_deck", -52.380, 10.878, 24.986, 55.243, 21.343, 69.435 },
		{ "Second_wood_hull", "wood_hull", -51.936, 13.146, 18.695, 67.375, 26.825, 88.592 },
		{ "Second_iron", "iron", -56.451, 14.284, 33.743, 51.832, 24.320, 57.003 },
		{ "Third_wood_deck", "wood_deck", -0.347, 13.348, 41.181, 32.862, 31.696, 23.536 },
		{ "Third_wood_hull", "wood_hull", -2.293, 20.768, 42.764, 46.898, 46.536, 30.128 },
		{ "Third_iron", "iron", 6.748, 12.972, 41.305, 23.483, 30.945, 23.798 },
		{ "StormGlass_glass", "glass", -14.810, 5.225, 17.035, 48.215, 11.405, 87.039 },
		{ "StormGlass_glass_2", "glass", 40.033, 6.470, -13.308, 56.806, 13.769, 58.399 },
		{ "Debris_wood_hull", "wood_hull", 4.537, 5.427, 12.273, 123.867, 12.420, 109.416 },
		{ "Silt_silt", "silt", -2.051, 1.000, 7.605, 138.282, 3.099, 100.784 },
		{ "Life_weed", "weed", -6.043, 13.570, 5.656, 149.931, 27.434, 123.836 },
		{ "Life_shell", "shell", -6.335, 20.116, -6.184, 144.529, 36.996, 125.333 },
		{ "Dens_stone", "stone", 30.079, 0.405, -25.792, 6.314, 3.210, 5.750 },
		{ "Dens_coral", "coral", 32.306, 1.225, -27.241, 0.817, 1.469, 0.932 },
		{ "Dens_silt", "silt", 27.441, 0.022, -24.652, 2.291, 1.046, 2.000 },
	},
}
local RS = game:GetService("ReplicatedStorage")
local function folder(name)
	local f = RS:FindFirstChild(name) or Instance.new("Folder")
	f.Name = name
	f.Parent = RS
	return f
end
-- 1. look, and complain before anything is touched
local jobs, faults = {}, {}
for file, rows in pairs(FILES) do
	local model = workspace:FindFirstChild(file)
	if model then
		local job = { file = file, model = model, parts = {} }
		local shift
		for _, r in ipairs(rows) do
			local p = model:FindFirstChild(r[1], true)
			local mid, size = Vector3.new(r[3], r[4], r[5]), Vector3.new(r[6], r[7], r[8])
			if not p or not p:IsA("MeshPart") then
				table.insert(faults, file .. ": no mesh " .. r[1])
			elseif (p.Size - size).Magnitude > 0.05 + size.Magnitude * 0.01 then
				table.insert(faults, ("%s: %s is %.2f times its size (import with the unit Studs)"):format(file, r[1], p.Size.Magnitude / size.Magnitude))
			else
				shift = shift or p.Position - mid
				if (p.Position - mid - shift).Magnitude > 0.1 then
					table.insert(faults, file .. ": " .. r[1] .. " stands elsewhere (turned or mirrored by the import?)")
				end
				table.insert(job.parts, { part = p, name = r[1], mat = r[2] })
			end
		end
		job.shift = shift
		table.insert(jobs, job)
	end
end
if #faults > 0 then
	error("nothing moved:\n" .. table.concat(faults, "\n", 1, math.min(#faults, 12)), 0)
end
-- 2. dress and place
local function dress(p, mat, group)
	p.Anchored, p.CanTouch, p.CanQuery = true, false, SOLID[mat] == true
	p.CanCollide = SOLID[mat] == true
	p.CastShadow = SOLID[mat] == true
	p.Transparency = if mat == "ice" then 0.5 else 0
	p.DoubleSided = THIN[mat] == true
	p.Color, p.Material = Color3.new(1, 1, 1), Enum.Material.SmoothPlastic
	p.CollisionFidelity = if SOLID[mat] then Enum.CollisionFidelity.PreciseConvexDecomposition else Enum.CollisionFidelity.Box
	p.RenderFidelity = Enum.RenderFidelity.Automatic
	for _, c in ipairs(p:GetChildren()) do
		if c:IsA("SurfaceAppearance") then
			c.Parent = nil
		end
	end
	local id = PICTURE[SAME[mat] or mat]
	if mat == "glow" then
		p.Material, p.Color = Enum.Material.Neon, GLOW[group] or Color3.fromRGB(190, 225, 235)
	elseif id and id ~= "" then
		p.TextureID = id
	end
end
local function group(name, parent, at)
	local old = parent:FindFirstChild(name)
	if old then
		old.Parent = nil
	end
	local m = Instance.new("Model")
	m.Name = name
	m.WorldPivot = CFrame.new(at)
	m.Parent = parent
	return m
end
for _, job in ipairs(jobs) do
	local kinds, whole = {}, nil
	if job.file ~= "Finds" and job.file ~= "Life" then
		whole = group(job.file, folder("DiveModels"), job.shift)
	end
	for _, one in ipairs(job.parts) do
		local base = one.name:gsub("_%d+$", "")
		base = base:sub(1, #base - #one.mat - 1)
		dress(one.part, one.mat, base)
		if whole then
			one.part.Parent = whole
		elseif job.file == "Life" then
			local meshes = folder("DiveMeshes")
			local old = meshes:FindFirstChild(base)
			if old and old ~= one.part then
				old.Parent = nil
			end
			one.part.Name, one.part.CanCollide, one.part.CanQuery, one.part.Parent = base, false, false, meshes
		else
			local m = kinds[base]
			if not m then
				m = group(base, folder("DiveMeshes"), job.shift)
				kinds[base] = m
			end
			one.part.CanCollide, one.part.CanQuery, one.part.Parent = false, false, m
			if not m.PrimaryPart then
				one.part.PivotOffset = one.part.CFrame:ToObjectSpace(CFrame.new(job.shift)) -- the pivot stays on the ground in its middle
				m.PrimaryPart = one.part
			end
		end
	end
	job.model.Parent = nil
	print(("[DiveModels] %s: %d meshes in place"):format(job.file, #job.parts))
end

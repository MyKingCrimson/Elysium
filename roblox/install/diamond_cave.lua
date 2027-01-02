-- Elysium: the new Diamond Cave, the old volcano that breathes (2 January 2027). Studio, Edit mode, playtest file, after cave_doors_2.lua and amethyst_geode.lua. Safe to run again.
-- Made by roblox/mines/build_diamond.py. The person approved look and upload on 2 January 2027.
-- Before: 1. import DiamondCave.glb (scale 1, "Import only as a model") and put the model DiamondCave into ServerStorage.MineImport.
--         2. upload gem.png and gem-light.png and write their numbers into PICTURES.
-- 1 The old entrance with its jump and loading screen goes to ServerStorage.DiamondUndo. 2 Cliff and ground stand at the mouth, the cave itself becomes
-- ServerStorage.MineModels.DiamondCave: one walks in, nothing loads. 3 The breath (MineBreath, BreathView), the shortcut, light and ore. 4 F2, Mines: go, deep, crust, breath now.
-- First "check", then "install"; "undo" puts everything back.
local MODE = "check"
local PICTURES = { gem = 0, light = 0 } -- the two uploaded pictures
local NEON = false -- true if the diamonds stay dark in Play: small Neon facets glow instead. Also live: workspace:SetAttribute("CaveGlowNeon", true)
local AT = Vector3.new(3504, 478, -10728)
local PIECES = { -- name in the file, surface, place, size, solid, moving piece
	{ "Basalt_Wall_01", "Basalt", -10.41, -78.412, 7.98, 31.65, 8.07, 38.66, true },
	{ "Basalt_Wall_02", "Basalt", -7.598, -78.25, -17.166, 27.09, 7.5, 13.66, true },
	{ "Basalt_Wall_03", "Basalt", 14.545, -78.429, 13.503, 22.29, 8.11, 26.33, true },
	{ "Basalt_Wall_04", "Basalt", 15.509, -78.2, -10.423, 23.2, 7.6, 24.94, true },
	{ "Basalt_Wall_05", "Basalt", -12.7, -74.91, 11.014, 25.08, 1.16, 33.92, true },
	{ "Basalt_Wall_06", "Basalt", -11.379, -74.862, -13.49, 22.51, 1.18, 17.71, true },
	{ "Basalt_Wall_07", "Basalt", 12.13, -74.872, 10.392, 27.89, 1.1, 35.16, true },
	{ "Basalt_Wall_08", "Basalt", 10.044, -74.811, -14.257, 23.93, 1.11, 15.96, true },
	{ "Basalt_Wall_09", "Basalt", -15.692, -3.107, 28.612, 38.71, 157.79, 24.15, true },
	{ "Basalt_Wall_10", "Basalt", -18.681, -74.418, 10.389, 2.54, 0.22, 1.93, true },
	{ "Basalt_Wall_11", "Basalt", -34.839, -5.901, 11.982, 4.78, 152.2, 5.21, true },
	{ "Basalt_Wall_12", "Basalt", -34.701, -3.305, 10.21, 4.56, 157.39, 12.66, true },
	{ "Basalt_Wall_13", "Basalt", -10.441, -11.86, -21.639, 24.39, 140.28, 34.01, true },
	{ "Basalt_Wall_14", "Basalt", -17.283, -3.228, -16.706, 42.17, 157.54, 41.18, true },
	{ "Basalt_Wall_15", "Basalt", -4.352, -9.673, -38.213, 4.64, 144.65, 2.94, true },
	{ "Basalt_Wall_16", "Basalt", 9.44, -25.293, 31.398, 12.08, 113.41, 17.29, true },
	{ "Basalt_Wall_17", "Basalt", 28.588, -5.632, 24.634, 13.23, 152.74, 18.37, true },
	{ "Basalt_Wall_18", "Basalt", 29.287, -12.145, 11.772, 24.05, 139.71, 7.63, true },
	{ "Basalt_Wall_19", "Basalt", 39.1, -6.679, 8.934, 3.12, 150.64, 6.11, true },
	{ "Basalt_Wall_20", "Basalt", 38.287, -5.511, 8.161, 8.06, 152.98, 14.58, true },
	{ "Basalt_Wall_21", "Basalt", 11.481, -8.031, -22.122, 15.2, 147.94, 31.56, true },
	{ "Basalt_Wall_22", "Basalt", 23.695, -3.46, -17.489, 34.37, 157.08, 36.53, true },
	{ "Basalt_Wall_23", "Basalt", -6.651, 1.603, 37.86, 15.96, 167.21, 4.16, true },
	{ "Basalt_Wall_24", "Basalt", -15.152, 1.815, 28.605, 37.63, 167.63, 21.61, true },
	{ "Basalt_Wall_25", "Basalt", -24.816, -5.983, 27.444, 18.13, 152.03, 15.19, true },
	{ "Basalt_Wall_26", "Basalt", 16.275, 0.661, 35.112, 23.32, 165.32, 9.84, true },
	{ "Basalt_Wall_27", "Basalt", 20.05, -6.563, 27.474, 32.78, 150.87, 19.35, true },
	{ "Basalt_Wall_28", "Basalt", -36.902, -2.611, 1.964, 2.91, 158.78, 3.66, true },
	{ "Basalt_Wall_29", "Basalt", -35.582, -2.544, 1.63, 0.27, 158.91, 1.31, true },
	{ "Basalt_Wall_30", "Basalt", -34.498, -9.218, 17.655, 1.15, 145.56, 0.29, true },
	{ "Basalt_Wall_31", "Basalt", -35.576, -8.276, 10.739, 3.31, 147.45, 3.24, true },
	{ "Basalt_Wall_32", "Basalt", -34.487, 0.118, -3.991, 2.4, 164.24, 9.78, true },
	{ "Basalt_Wall_33", "Basalt", -32.349, 0.423, -11.653, 9.98, 164.85, 18.61, true },
	{ "Basalt_Wall_34", "Basalt", 7.322, -7.91, -33.396, 1.63, 148.18, 2.36, true },
	{ "Basalt_Wall_35", "Basalt", 0.473, -6.708, -37.341, 14.29, 150.58, 5.53, true },
	{ "Basalt_Wall_36", "Basalt", 36.464, -6.434, 10.471, 11.15, 151.13, 16.26, true },
	{ "Basalt_Wall_37", "Basalt", 28.157, -0.765, -17.519, 21.54, 162.47, 29.7, true },
	{ "Basalt_Wall_38", "Basalt", 34.809, 0.225, -11.612, 6.16, 164.45, 11.14, true },
	{ "Basalt_Wall_39", "Basalt", 8.904, -8.003, -33.986, 1.53, 147.99, 3.54, true },
	{ "Basalt_Wall_40", "Basalt", 24.926, -6.345, -16.707, 30.38, 151.31, 38.09, true },
	{ "Basalt_Wall_41", "Basalt", -14.205, 1.815, 33.306, 24.99, 167.63, 13.26, true },
	{ "Basalt_Wall_42", "Basalt", 9.765, 1.782, 36.448, 24.18, 167.56, 8.47, true },
	{ "Basalt_Wall_43", "Basalt", 26.573, -2.826, 31.494, 9.2, 158.35, 4.65, true },
	{ "Basalt_Wall_44", "Basalt", 29.113, 0.661, 28.847, 14.51, 165.32, 9.99, true },
	{ "Basalt_Wall_45", "Basalt", 31.872, 66.361, 24.91, 11.47, 4.2, 8.82, true },
	{ "Basalt_Wall_46", "Basalt", 19.673, 76.957, 33.046, 39.8, 17.38, 24.79, true },
	{ "Basalt_Wall_47", "Basalt", -34.464, 2.383, -1.106, 7.81, 168.77, 37.62, true },
	{ "Basalt_Wall_48", "Basalt", -13.396, 0.553, -29.09, 34.17, 165.11, 19.11, true },
	{ "Basalt_Wall_49", "Basalt", 8.511, -0.969, -35.346, 13.52, 162.06, 8.61, true },
	{ "Basalt_Wall_50", "Basalt", 30.483, -1.009, 0.687, 1.66, 161.98, 43.69, true },
	{ "Basalt_Wall_51", "Basalt", 29.655, -0.765, -23.008, 2.6, 162.47, 3.7, true },
	{ "Basalt_Wall_52", "Basalt", 28.287, -0.697, -26.45, 5.67, 162.61, 3.77, true },
	{ "Basalt_Wall_53", "Basalt", 20.932, 2.329, -30.558, 11.33, 168.66, 4.34, true },
	{ "Basalt_Wall_54", "Basalt", 36.228, 3.805, -4.579, 12.21, 171.61, 39.85, true },
	{ "Basalt_Wall_55", "Basalt", 36.57, 64.387, 15.933, 13.08, 13.35, 13.14, true },
	{ "Basalt_Hang_01", "Basalt", -14.515, 39.972, 28.964, 41.82, 40.47, 36.34, false },
	{ "Basalt_Hang_02", "Basalt", 7.662, 25.646, 35.741, 6.22, 13.57, 24.54, false },
	{ "Basalt_Hang_03", "Basalt", 13.697, 25.578, 33.284, 10.56, 13.55, 29.46, false },
	{ "Basalt_Hang_04", "Basalt", 28.101, 38.581, 20.247, 22.63, 40.34, 26.88, false },
	{ "Basalt_Hang_05", "Basalt", -19.798, 80.731, 22.571, 33.65, 46.89, 32.94, false },
	{ "Basalt_Hang_06", "Basalt", 1.489, 81.807, 27.174, 13.8, 44.51, 42.13, false },
	{ "Basalt_Hang_07", "Basalt", 26.011, 79.76, 15.607, 39.18, 48.63, 18.7, false },
	{ "Basalt_Hang_08", "Basalt", 26.004, 79.753, 15.557, 39.2, 48.62, 18.81, false },
	{ "Basalt_Hang_09", "Basalt", -17.423, 81.607, -1.605, 38.45, 44.98, 19.34, false },
	{ "Basalt_Hang_10", "Basalt", -16.257, 79.819, -23.556, 36.07, 48.63, 28.71, false },
	{ "Basalt_Hang_11", "Basalt", 20.226, 80.553, -1.098, 41.11, 47.14, 19.16, false },
	{ "Basalt_Hang_12", "Basalt", 17.129, 80.517, -24.517, 34.75, 47.39, 31.72, false },
	{ "Basalt_Bal_01", "Basalt", -2.862, -56.272, 20.778, 36.48, 31.22, 16.85, false },
	{ "Basalt_Bal_02", "Basalt", 14.481, -30.752, 14.558, 28.21, 21.42, 29.29, false },
	{ "Basalt_Step_01", "Basalt", -20.094, -65.456, 27.15, 27.31, 33.09, 21.14, false },
	{ "Basalt_Step_02", "Basalt", -21.064, -72.343, -2.871, 28.73, 20.15, 41.23, false },
	{ "Basalt_Step_03", "Basalt", -26.931, -72.135, 11.925, 16.39, 19.73, 11.34, false },
	{ "Basalt_Step_04", "Basalt", -20.269, -41, -3.204, 27.02, 82, 41.65, false },
	{ "Basalt_Step_05", "Basalt", 8.575, -57.247, 31.669, 32.11, 49.51, 13.12, false },
	{ "Basalt_Step_06", "Basalt", 17.281, -35.76, 30.319, 21.46, 12.08, 11.38, false },
	{ "Basalt_Step_07", "Basalt", 19.23, -50.047, 14.265, 17.2, 63.91, 22.63, false },
	{ "Basalt_Step_08", "Basalt", 10.881, -41.069, -11.941, 36.32, 81.86, 30.15, false },
	{ "Basalt_Step_09", "Basalt", 21.436, -54.643, 22.735, 17.91, 54.71, 6.16, false },
	{ "Basalt_Step_10", "Basalt", 24.731, -54.202, 18.383, 12.77, 55.6, 4.77, false },
	{ "Basalt_Step_11", "Basalt", 29.579, -43.784, 1.293, 13.51, 76.43, 31.08, false },
	{ "Basalt_Step_12", "Basalt", 8.751, -40.972, -20.631, 31.43, 82.06, 12.76, false },
	{ "Basalt_Step_13", "Basalt", -13.838, 0.246, -10.977, 42, 1.37, 28.66, false },
	{ "Basalt_Step_14", "Basalt", -8.877, 0.094, -32.249, 32.19, 1.02, 16.62, false },
	{ "Basalt_Step_15", "Basalt", 31.377, -17.077, 3.703, 16.69, 19.01, 31.76, false },
	{ "Basalt_Step_16", "Basalt", 20.164, -4.444, -22.375, 27.74, 9.9, 22.51, false },
	{ "Basalt_Over_01", "Basalt", 9.48, 40.86, 42.215, 14.36, 5.15, 9.74, false },
	{ "Basalt_Over_02", "Basalt", 9.187, 63.543, 41.731, 13.77, 50.35, 9.58, false },
	{ "Basalt_Over_03", "Basalt", 11.25, 41.093, 37.38, 9.87, 4.06, 3.92, false },
	{ "Basalt_Over_04", "Basalt", 13.515, 41.093, 35.978, 5.34, 4.06, 2.84, false },
	{ "Basalt_Over_05", "Basalt", 14.662, 39.147, 35.427, 2.36, 0.17, 1.73, false },
	{ "Basalt_Over_06", "Basalt", -22.86, 43.4, -25.085, 2.06, 64.97, 0.31, false },
	{ "Basalt_Over_07", "Basalt", -22.634, 43.221, -26.356, 3.8, 65.31, 2.85, false },
	{ "Basalt_Over_08", "Basalt", -21.189, 43.035, -28.95, 12.68, 71.78, 5.36, false },
	{ "Basalt_Over_09", "Basalt", 9.116, 63.982, 37.107, 12.15, 49.5, 3.37, false },
	{ "Basalt_Over_10", "Basalt", 12.759, 63.984, 35.749, 6.85, 49.51, 2.38, false },
	{ "Basalt_Over_11", "Basalt", 14.662, 60.19, 34.881, 2.36, 41.92, 0.64, false },
	{ "Basalt_Over_12", "Basalt", -22.86, 43.4, -25.085, 2.06, 64.97, 0.31, false },
	{ "Basalt_Over_13", "Basalt", -21.283, 43.4, -26.356, 1.09, 64.97, 2.85, false },
	{ "Basalt_Over_14", "Basalt", -20.126, 44.918, -29.562, 6.1, 68.01, 3.56, false },
	{ "Basalt_Over_15", "Basalt", -16.813, 10.5, -36.74, 24.61, 6.71, 13.98, false },
	{ "Basalt_Over_16", "Basalt", -17.783, 14.179, -35.785, 14.16, 1.41, 13.01, false },
	{ "Basalt_Over_17", "Basalt", -16.164, 43.172, -34.058, 23.31, 71.51, 9.63, false },
	{ "Basalt_Front_01", "Basalt", -84.508, 22.712, -73.373, 59.17, 54.11, 48.36, true },
	{ "Basalt_Front_02", "Basalt", -75.939, 26.33, -71.711, 51.56, 60.66, 52.01, true },
	{ "Basalt_Front_03", "Basalt", -94.104, 6.324, -116.303, 41.08, 21.58, 40.47, true },
	{ "Basalt_Front_04", "Basalt", -65.854, 15.714, -115.945, 21.46, 39.43, 40.32, true },
	{ "Basalt_Front_05", "Basalt", -48.25, 2.665, -106.94, 19.19, 13.33, 43.73, true },
	{ "Basalt_Front_06", "Basalt", -49.771, 27.772, -100.63, 24.95, 63.54, 56.35, true },
	{ "Basalt_Front_07", "Basalt", -7.327, 30.592, -107.248, 66.77, 69.18, 53.52, true },
	{ "Basalt_Front_08", "Basalt", -25.84, 29.6, -105.621, 29.74, 65.2, 41.2, true },
	{ "Basalt_Front_09", "Basalt", 5.06, 33.946, -112.421, 47.68, 73.89, 37.36, true },
	{ "Basalt_Front_10", "Basalt", -40.235, 8.066, -144.818, 35.37, 25.11, 40.59, true },
	{ "Basalt_Front_11", "Basalt", -9.323, 15.787, -146.962, 31.22, 39.57, 43.97, true },
	{ "Basalt_Front_12", "Basalt", -6.302, 19.675, -137.549, 37.07, 47.35, 30.25, true },
	{ "Basalt_Front_13", "Basalt", 5.752, 33.631, -131.721, 48.94, 73.26, 19.48, true },
	{ "Lava_floor_01", "Lava", 22.66, 34.379, 48.993, 37.53, 11.44, 15.06, true },
	{ "Lava_floor_02", "Lava", 20.097, 31.088, 41.197, 34.38, 5.42, 6.4, true },
	{ "Lava_floor_03", "Lava", 19.927, 30.918, 38.071, 34.71, 5.08, 3.36, true },
	{ "Lava_floor_04", "Lava", 20.623, 30.723, 35.901, 34.01, 5.47, 3.21, true },
	{ "Lava_floor_05", "Lava", 21.949, 30.979, 35.683, 30.36, 5.66, 2.92, true },
	{ "Lava_floor_06", "Lava", 13.31, 33.07, 34.295, 1.62, 0.66, 2.1, true },
	{ "Lava_floor_07", "Lava", -23.668, 1.208, -24.52, 2.08, 0.51, 2.13, true },
	{ "Lava_floor_08", "Lava", 40.844, 28.074, 38.32, 9.73, 3.03, 10.85, true },
	{ "Lava_floor_09", "Lava", 40.542, 27.299, 30.914, 9, 2.52, 7.38, true },
	{ "Lava_floor_10", "Lava", 43.481, 26.381, 25.895, 4.27, 2.12, 6.3, true },
	{ "Lava_floor_11", "Lava", 43.994, 20.186, -1.356, 3.06, 12.55, 48.48, true },
	{ "Lava_floor_12", "Lava", 51.56, 24.74, 23.261, 15.44, 7.62, 34.87, true },
	{ "Lava_floor_13", "Lava", 52.261, 17.721, -9.844, 15.66, 8.07, 33.72, true },
	{ "Lava_floor_14", "Lava", -29.202, 1.06, -38.68, 28.86, 2.51, 28.35, true },
	{ "Lava_floor_15", "Lava", 7.253, 4.992, -42.024, 48.43, 10.29, 22.44, true },
	{ "Lava_floor_16", "Lava", 41.637, 14.563, -36.942, 25.32, 11.96, 25.98, true },
	{ "Lava_floor_17", "Lava", -46.53, 1.353, -70.311, 22.1, 3.11, 38.67, true },
	{ "Lava_floor_18", "Lava", -49.371, 1.544, -100.33, 28.05, 3.58, 24.75, true },
	{ "Lava_floor_19", "Lava", -31.432, 1.558, -76.969, 13.81, 3.54, 50.4, true },
	{ "Lava_floor_20", "Lava", -18.897, 1.647, -63.979, 15.18, 3.41, 26.05, true },
	{ "Lava_floor_21", "Lava", 6.759, 5.218, -59.37, 40.58, 6.76, 17.36, true },
	{ "Lava_wall_01", "Lava", 19.324, 37.072, 44.884, 34.49, 17.05, 23.28, true },
	{ "Lava_wall_02", "Lava", 47.399, 30.891, 26.917, 24.82, 18.5, 42.12, true },
	{ "Lava_wall_03", "Lava", -23.611, 8.809, -33.832, 27.07, 15.25, 20.75, true },
	{ "Lava_wall_04", "Lava", 12.6, 11.495, -36.454, 47.32, 20.54, 13.93, true },
	{ "Lava_wall_05", "Lava", 39.843, 17.721, -31.863, 9.48, 13.31, 23.12, true },
	{ "Lava_wall_06", "Lava", 51.609, 22.408, -16.126, 16.97, 19.8, 48.77, true },
	{ "Lava_wall_07", "Lava", -41.458, 8.987, -63.773, 27.45, 15.59, 43.27, true },
	{ "Lava_wall_08", "Lava", -46.065, 9.317, -97.687, 35.83, 16.17, 30.81, true },
	{ "Lava_wall_09", "Lava", -17.478, 9.212, -65.468, 23.3, 15.96, 46.26, true },
	{ "Lava_wall_10", "Lava", 16.408, 12.31, -54.693, 47.92, 17.96, 24.7, true },
	{ "Crust_01", "Crust", 0.645, -77.025, 1.776, 54.18, 1.35, 51.88, true },
	{ "Fire_01", "Fire", 1, -77.25, 1, 54.89, 0.05, 54.89, true },
	{ "Tread_stair_01", "Lava", -25.297, -64.704, 18.846, 23.32, 21.91, 33.34, true },
	{ "Tread_stair_02", "Lava", 2.158, -48.723, 29.759, 35.33, 22.08, 18.48, true },
	{ "Tread_stair_03", "Lava", 24.731, -28.577, 20.102, 28.14, 20.31, 31.09, true },
	{ "Tread_stair_04", "Lava", 28.793, -10.83, -10.826, 20.41, 20.15, 33.32, true },
	{ "Tread_foot_01", "Lava", -21.032, -72.896, 4.821, 9.94, 10.61, 13.22, true },
	{ "Tread_ledge_01", "Lava", -23.87, -0.86, -15.686, 26.26, 1.6, 37.43, true },
	{ "Tread_ledge_02", "Lava", 6.564, -0.86, -28.052, 39.88, 1.6, 17.89, true },
	{ "Tread_crown_01", "Lava", 21.007, 31.14, 26.034, 39.63, 1.6, 33.93, true },
	{ "Tread_balcony_a_01", "Lava", -16.901, -61.26, 18.596, 12.18, 1.6, 12.35, true },
	{ "Tread_balcony_b_01", "Lava", 7.44, -41.76, 24.805, 17.42, 1.6, 6.39, true },
	{ "Tread_balcony_c_01", "Lava", 25.188, -21.26, 6.468, 5.61, 1.6, 16.6, true },
	{ "Back_01", "Lava", -20.531, -58, 22.372, 48.76, 44, 49.08, true },
	{ "Back_02", "Lava", -20.531, -14, 22.372, 48.76, 44, 49.08, true },
	{ "Back_03", "Lava", -20.372, -58, -20.531, 49.08, 44, 48.76, true },
	{ "Back_04", "Lava", -20.372, -16, -20.531, 49.08, 48, 48.76, true },
	{ "Back_05", "Lava", 25.381, -58, 22.531, 43.06, 44, 48.76, true },
	{ "Back_06", "Lava", 25.381, -14, 22.531, 43.06, 44, 48.76, true },
	{ "Back_07", "Lava", 22.531, -58, -23.381, 48.76, 44, 43.06, true },
	{ "Back_08", "Lava", 22.531, -14, -23.381, 48.76, 44, 43.06, true },
	{ "Back_09", "Lava", -20.531, 28, 25.381, 48.76, 48, 43.06, true },
	{ "Back_10", "Lava", -20.575, 70, 24, 48.85, 44, 46, true },
	{ "Back_11", "Lava", -23.381, 28, -20.531, 43.06, 48, 48.76, true },
	{ "Back_12", "Lava", -22, 72, -20.575, 46, 40, 48.85, true },
	{ "Back_13", "Lava", 22.372, 30, 19.547, 49.08, 52, 54.73, true },
	{ "Back_14", "Lava", 22.416, 72, 18.047, 49.17, 40, 57.91, true },
	{ "Back_15", "Lava", 22.531, 28, -23.381, 48.76, 48, 43.06, true },
	{ "Back_16", "Lava", 22.531, 72, -22, 48.76, 40, 46, true },
	{ "Glow_wall_01", "Gem", -17.005, -60.467, 23.676, 34.92, 42.57, 34.05, false },
	{ "Core_wall_01", "Core", -17.109, -60.424, 25.422, 34.34, 42.5, 29.89, false },
	{ "Glow_wall_02", "Gem", 12.847, -57.361, 16.843, 31.41, 35.44, 28.61, false },
	{ "Core_wall_02", "Core", 13.064, -57.023, 16.882, 30.36, 33.79, 27.43, false },
	{ "Glow_wall_03", "Gem", -27.086, -55.75, -0.701, 4.85, 35.46, 6.48, false },
	{ "Core_wall_03", "Core", -26.762, -54.296, -0.827, 3.38, 32.26, 5.25, false },
	{ "Glow_wall_04", "Gem", -17.254, -59.78, -11.248, 22.23, 39.15, 24.89, false },
	{ "Core_wall_04", "Core", -24.161, -59.45, -2.486, 7.84, 37.43, 6.89, false },
	{ "Glow_wall_05", "Gem", 10.8, -58.432, -17.01, 28.99, 34.76, 18.19, false },
	{ "Core_wall_05", "Core", 13.903, -58.082, -16.69, 22.6, 33.33, 17.04, false },
	{ "Glow_wall_06", "Gem", 26.944, -53.455, -3.629, 5.77, 30.29, 18.08, false },
	{ "Core_wall_06", "Core", 26.787, -51.995, -3.746, 4.62, 26.92, 17.65, false },
	{ "Glow_wall_07", "Gem", -14.397, -24.161, 32.357, 24.86, 31.58, 13.92, false },
	{ "Core_wall_07", "Core", -14.167, -24.149, 32.353, 23.75, 31.46, 13.79, false },
	{ "Glow_wall_08", "Gem", -29.864, -18.42, 16.028, 9.56, 29.57, 20.84, false },
	{ "Core_wall_08", "Core", -29.873, -18.631, 16.101, 9.11, 28.44, 20.42, false },
	{ "Glow_wall_09", "Gem", -20.099, -22.22, -9.368, 34.43, 37.58, 31.3, false },
	{ "Core_wall_09", "Core", -19.852, -23.764, -9.182, 33.88, 34.1, 30.73, false },
	{ "Glow_wall_10", "Gem", 17.711, -20.275, 21.814, 42.04, 35.72, 33.5, false },
	{ "Core_wall_10", "Core", 17.765, -20.657, 21.775, 41.74, 34.79, 32.42, false },
	{ "Glow_wall_11", "Gem", 18.399, -22.091, -9.774, 32.64, 36, 30.88, false },
	{ "Core_wall_11", "Core", 17.825, -22.408, -9.641, 28.8, 35.14, 30.5, false },
	{ "Glow_wall_12", "Gem", -9.488, 13.969, 32.159, 32.93, 37.02, 13.41, false },
	{ "Core_wall_12", "Core", -9.533, 14.14, 31.958, 32.58, 36.2, 12.79, false },
	{ "Glow_wall_13", "Gem", -15.668, 13.641, 15.151, 41.81, 35.06, 22.11, false },
	{ "Core_wall_13", "Core", -15.714, 13.427, 15.154, 41.35, 33.76, 21.36, false },
	{ "Glow_wall_14", "Gem", -17.337, 13.891, -15.024, 40.77, 35.17, 44.17, false },
	{ "Core_wall_14", "Core", -35.523, 13.856, 1.234, 3.37, 34.15, 10.16, false },
	{ "Glow_wall_15", "Gem", 21.85, 12.821, 24.922, 34.09, 35.31, 28.25, false },
	{ "Core_wall_15", "Core", 22.064, 11.746, 24.401, 32.46, 32.37, 27.07, false },
	{ "Glow_wall_16", "Gem", 24.064, 13.804, -10.736, 32.01, 35.19, 43.72, false },
	{ "Core_wall_16", "Core", 32.759, 14.751, -8.308, 11.06, 32.71, 36.55, false },
	{ "Glow_wall_17", "Gem", -18.096, 41.304, 29.85, 28.36, 22.15, 20.28, false },
	{ "Core_wall_17", "Core", -18.572, 41.35, 29.758, 27.27, 21.93, 19.58, false },
	{ "Glow_wall_18", "Gem", -16.629, 65.276, 23.499, 26.31, 29.57, 33.58, false },
	{ "Core_wall_18", "Core", -11.184, 65.166, 24.447, 14.9, 29.01, 30.61, false },
	{ "Glow_wall_19", "Gem", 18.074, 40.321, 23.322, 44.96, 18.62, 37.51, false },
	{ "Core_wall_19", "Core", 18.576, 40.347, 22.798, 43.59, 18.27, 36.22, false },
	{ "Glow_wall_20", "Gem", 17.128, 63.489, 21.937, 47.82, 31.74, 37.11, false },
	{ "Core_wall_20", "Core", 16.908, 56.954, 21.919, 46.79, 18.23, 35.41, false },
	{ "Glow_wall_21", "Gem", -35.611, 46.251, -1.723, 6, 28.34, 9.87, false },
	{ "Core_wall_21", "Core", -35.115, 47.101, -1.929, 4.2, 26.57, 9.23, false },
	{ "Glow_wall_22", "Gem", -25.7, 40.405, -17.004, 17.48, 17.45, 27.69, false },
	{ "Core_wall_22", "Core", -31.044, 41.534, -12.873, 6.34, 14.57, 18.52, false },
	{ "Glow_wall_23", "Gem", -26.58, 65.101, -7.191, 17.69, 28.24, 10.52, false },
	{ "Core_wall_23", "Core", -33.726, 54.68, -4.679, 2.36, 6.06, 4.58, false },
	{ "Glow_wall_24", "Gem", 5.194, 53.246, -16.482, 43.46, 42.95, 41.41, false },
	{ "Core_wall_24", "Core", 5.577, 61.179, -21.397, 40.11, 27.08, 31.07, false },
	{ "Glow_wall_25", "Gem", 29.158, 50.401, -11.385, 6.57, 38.21, 31.01, false },
	{ "Core_wall_25", "Core", 28.644, 52.296, -7.929, 5.38, 33.56, 24.03, false },
	{ "Glow_wall_26", "Gem", 36.749, 50.378, -6.397, 11.56, 35.82, 26.42, false },
	{ "Core_wall_26", "Core", 36.786, 50.921, -6.628, 10.67, 34.68, 25.8, false },
	{ "Glow_tube_01", "Gem", 28.842, 40.271, 38.979, 36.12, 10.98, 29.56, false },
	{ "Core_tube_01", "Core", 28.577, 40.163, 38.937, 35.17, 10.33, 29.35, false },
	{ "Glow_tube_02", "Gem", 48.64, 29.604, 11.11, 6.32, 12.03, 26.58, false },
	{ "Core_tube_02", "Core", 48.978, 29.07, 10.907, 5.42, 10.79, 24.14, false },
	{ "Glow_tube_03", "Gem", 47.205, 22.786, -13.498, 9.41, 3.92, 23.79, false },
	{ "Core_tube_03", "Core", 47.045, 22.481, -13.337, 8.8, 2.96, 23.31, false },
	{ "Glow_tube_04", "Gem", -30.505, 7.699, -35.034, 9.75, 11.88, 14.21, false },
	{ "Core_tube_04", "Core", -30.421, 7.698, -35.176, 9.22, 11.51, 13.47, false },
	{ "Glow_tube_05", "Gem", -18.34, 7.251, -34.63, 18.69, 10.55, 15.46, false },
	{ "Core_tube_05", "Core", -18.412, 7.585, -34.272, 17.99, 9.72, 14.55, false },
	{ "Glow_tube_06", "Gem", -9.131, 3.822, -37.612, 1.81, 3.06, 2.74, false },
	{ "Core_tube_06", "Core", -9.13, 4.05, -37.753, 1.3, 2.48, 2.26, false },
	{ "Glow_tube_07", "Gem", 13.033, 12.382, -38.83, 45.04, 19.2, 6.36, false },
	{ "Core_tube_07", "Core", 12.572, 12.432, -38.863, 43.72, 19.09, 6.18, false },
	{ "Glow_tube_08", "Gem", 36.36, 20.528, -38.159, 2.12, 1, 3.41, false },
	{ "Core_tube_08", "Core", 36.225, 20.578, -38.396, 1.49, 0.87, 2.5, false },
	{ "Glow_tube_09", "Gem", 40.128, 21.438, -30.74, 6.22, 3.16, 11.64, false },
	{ "Core_tube_09", "Core", 40.802, 21.553, -30.208, 4.57, 2.45, 9.16, false },
	{ "Glow_tube_10", "Gem", -29.442, 7.553, -51.596, 31.44, 11.59, 21.36, false },
	{ "Core_tube_10", "Core", -29.484, 7.692, -51.119, 30.98, 10.66, 20.17, false },
	{ "Glow_tube_11", "Gem", -12.685, 6.289, -51.714, 4.87, 10.4, 19.26, false },
	{ "Core_tube_11", "Core", -12.773, 6.241, -51.524, 4.28, 9.81, 18.71, false },
	{ "Glow_tube_12", "Gem", 11.126, 11.885, -50.926, 45.79, 20.11, 19.79, false },
	{ "Core_tube_12", "Core", 11.069, 12.088, -50.974, 44.86, 19.72, 19.5, false },
	{ "Glow_tube_13", "Gem", -48.453, 9.568, -72.807, 13.04, 8.36, 24.59, false },
	{ "Core_tube_13", "Core", -48.456, 9.791, -72.822, 12.47, 7.75, 24.15, false },
	{ "Glow_tube_14", "Gem", -50.979, 10.835, -97.183, 25.35, 11.7, 27.78, false },
	{ "Core_tube_14", "Core", -51.197, 11.228, -97.195, 24.7, 10.71, 27.32, false },
	{ "Glow_tube_15", "Gem", -15.676, 6.984, -70.427, 27.71, 11.22, 19.55, false },
	{ "Core_tube_15", "Core", -16.003, 7.016, -70.195, 26.51, 10.98, 18.66, false },
	{ "Glow_tube_16", "Gem", -33.274, 8.964, -92.993, 14.29, 11.59, 29.42, false },
	{ "Core_tube_16", "Core", -33.298, 9.109, -92.763, 13.69, 11.28, 28.5, false },
	{ "Glow_front_01", "Gem", -55.009, 19.577, -91.746, 59.49, 39.08, 32.8, false },
	{ "Core_front_01", "Core", -53.976, 17.099, -92.796, 57.08, 33, 29.66, false },
	{ "Glow_front_02", "Gem", -53, 18.774, -126.62, 56.1, 43.4, 39.84, false },
	{ "Core_front_02", "Core", -51.807, 18.61, -126.446, 53.03, 42.93, 39.17, false },
	{ "Glow_great_01", "Gem", 17.105, 36.944, 23.781, 11.64, 13.97, 11.73, true },
	{ "Core_great_01", "Core", 16.859, 32.001, 24.486, 7.43, 3.02, 6.83, false },
	{ "Move_c0", "Lava", 4.797, 5.355, -60.709, 4.89, 5.25, 6.38, true, "c0" },
	{ "Move_c1", "Lava", 0.623, 5.355, -52.644, 5.02, 5.25, 6.34, true, "c1" },
	{ "Move_c2", "Lava", 2.419, 8.73, -56.765, 3.8, 4.5, 4.87, true, "c2" },
	{ "Move_c3", "Lava", 4.858, 11.73, -60.643, 4.8, 9, 6.47, true, "c3" },
	{ "Move_c4", "Lava", 0.529, 12.105, -52.669, 4.76, 8.25, 6.49, true, "c4" },
	{ "Move_c5", "Lava", 2.739, 13.605, -57.528, 6.36, 5.25, 10.15, true, "c5" },
	{ "Move_c6", "Lava", 2.661, 4.605, -56.656, 3.13, 3.75, 4.92, true, "c6" },
	{ "Ground_turf_01", "Turf", -83.774, 35.662, -78.912, 69.44, 77.58, 62.96, true },
	{ "Ground_turf_02", "Turf", -22.948, 37.014, -80.422, 57.96, 73.86, 59.98, true },
	{ "Ground_turf_03", "Turf", -89.248, 1.206, -138.31, 57.03, 6.87, 59.3, true },
	{ "Ground_turf_04", "Turf", -33.788, 26.962, -139.918, 59.78, 54.27, 62.62, true },
	{ "Ground_rock_01", "Hill", -78.408, 33.385, -74.314, 48.32, 72.88, 55.76, true },
	{ "Ground_rock_02", "Hill", -24.474, 37.228, -84.85, 61.01, 74.45, 76.3, true },
	{ "Ground_rock_03", "Hill", -24.86, 18.019, -137.686, 36.86, 34.51, 32.44, true },
}
local PATCHES = {
	{ "ReplicatedStorage.Mines.MineConfig", [==[
	HearthholmDelve = { -6460, 75, 4560, 0 },
}
]==], [==[
	HearthholmDelve = { -6460, 75, 4560, 0 },
	DiamondCave = { 3504, 478, -10728, 0 },
}
]==] },
	{ "ReplicatedStorage.Mines.MineConfig", [==[
		CoalCave = { Ambient = 1.7, Outdoor = 1.5, Air = 0.9, Exposure = 0.4 },
		AmethystCave = { Ambient = 2.1, Outdoor = 1.8, Air = 1.7, Exposure = 0.55, Haze = 2.6, Crystal = 2.6 },
]==], [==[
		CoalCave = { Ambient = 1.7, Outdoor = 1.5, Air = 0.9, Exposure = 0.4 },
		DiamondCave = { Ambient = 1.5, Outdoor = 1.3, Air = 0.9, Exposure = 0.45, Density = 0.45, Crystal = 1.6 }, -- PROPOSED, by eye in Studio
		AmethystCave = { Ambient = 2.1, Outdoor = 1.8, Air = 1.7, Exposure = 0.55, Haze = 2.6, Crystal = 2.6 },
]==] },
	{ "ReplicatedStorage.Mines.MineConfig", [==[
				stops = { gap = { name = "the gap" }, far = { name = "the far side of the gap" }, crown = { name = "the crown" }, foot = { name = "the foot of the tower" } } },
		},
	},
	CoalCave = {
]==], [==[
				stops = { gap = { name = "the gap" }, far = { name = "the far side of the gap" }, crown = { name = "the crown" }, foot = { name = "the foot of the tower" } } },
		},
	},
	DiamondCave = {
		works = {
			{ id = "plug", pieces = { "@plug" }, solid = "shut", ask = { 5.5, 6.7, -55.2 }, near = { -0.2, 6.7, -58.2 }, text = "Strike the thin crust", thing = "Cold crust", hold = 1.5,
				need = { tier = 1 }, open = 300, saved = true },
		},
		--[[ the mountain breathes: every so often warm air rises through the chimney and carries up whoever stands in it. All PROPOSED.
		  every   seconds from one breath to the next, while somebody is in the cave; warn: rumble before it; blow: how long it takes people along
		  late    whoever steps in this close to its end is only lifted a little and set down again
		  reach   studs from the middle in which it takes hold; over: how far above the gallery they are carried in
		  rise, carry, down   studs a second; most: no ride takes longer than this, then it sets down
		  heat    on the crust: seconds until it burns, health a second, and the share of health it never takes ]]
		breath = { every = 45, warn = 6, blow = 9, late = 2.5, reach = 20, over = 6, rise = 34, carry = 22, down = 7, most = 14, force = 60000,
			axis = { 1, 1 }, low = -78, crown = { 5.50, 32, 29.65 }, spots = { { 0, 0 }, { 3, 0 }, { -3, 0 }, { 0, 3.2 }, { 3, 3.2 }, { -3, 3.2 } },
			heat = { top = -71, r = 26, grace = 4, hurt = 4, leave = 0.15 } },
	},
	CoalCave = {
]==] },
	{ "ReplicatedStorage.Mines.MineRules", [==[
-- Public: inside, bounds, canOpen, rideTime, rideAt, along, nearestOn, pathLength, slab, frameAt, tune
]==], [==[
-- Public: lift, inside, bounds, canOpen, rideTime, rideAt, along, nearestOn, pathLength, slab, frameAt, tune
]==] },
	{ "ReplicatedStorage.Mines.MineRules", [==[

-- a tune of n notes, every note once; roll(a, b) gives a whole number
]==], [==[

-- one look at somebody in the mountain's breath (studs from the mine's zero): the speed they get, and what they do next.
-- phase: "rise" up the middle, "carry" over the gallery, "set" down on it, "sink" back to where there is ground under them, "done"
function R.lift(b: any, phase: string, x: number, y: number, z: number, spot: { number }, ground: boolean): (string, number, number, number)
	local dx, dz = x - b.axis[1], z - b.axis[2]
	local r = math.sqrt(dx * dx + dz * dz)
	if phase == "sink" then
		if ground then return "done", 0, 0, 0 end
		return phase, 0, -b.down, 0
	end
	local top = b.crown[2] + b.over
	if phase == "rise" then
		if y < top - 0.5 then
			local k = r > b.reach * 0.5 and 1.6 or 0 -- clear of balconies and of the great diamond
			return phase, -dx * k, math.min(b.rise, (top - y) * 3 + 2), -dz * k
		end
		phase = "carry"
	end
	local cx, cz = b.crown[1] - b.axis[1], b.crown[3] - b.axis[2]
	local long = math.sqrt(cx * cx + cz * cz)
	local out = spot[2] / long -- people side by side and behind each other, never on one spot
	local gx, gz = b.crown[1] - cz / long * spot[1] + cx * out - x, b.crown[3] + cx / long * spot[1] + cz * out - z
	local far = math.sqrt(gx * gx + gz * gz)
	if phase == "carry" and far < 1.2 then phase = "set" end
	if phase == "set" then
		if ground then return "done", 0, 0, 0 end
		return phase, gx, -b.down, gz
	end
	local v = math.min(b.carry, far * 3 + 2) / math.max(far, 0.01)
	return phase, gx * v, (top - y) * 2, gz * v
end

-- a tune of n notes, every note once; roll(a, b) gives a whole number
]==] },
	{ "ServerScriptService.MineWorks", [==[
			for _, q in ipairs(G.Mines[id].works or {}) do table.insert(w, { id = q.id, name = (q.thing or q.id):lower() }) end
			table.insert(list, { id = id, name = (id:gsub("(%l)(%u)", "%1 %2")), works = w })
]==], [==[
			for _, q in ipairs(G.Mines[id].works or {}) do table.insert(w, { id = q.id, name = (q.thing or q.id):lower() }) end
			table.insert(list, { id = id, name = (id:gsub("(%l)(%u)", "%1 %2")), works = w, breath = G.Mines[id].breath ~= nil })
]==] },
	{ "ServerScriptService.MineWorks", [==[
		return { ok = true, msg = "There." }
	elseif op == "forget" then
]==], [==[
		return { ok = true, msg = "There." }
	elseif op == "breath" then
		if not G.Mines[args.site].breath then return { ok = false, msg = "This mine does not breathe." } end
		(require(SSS:WaitForChild("MineBreath")) :: any).now(args.site)
		return { ok = true, msg = "The mountain breathes in." }
	elseif op == "forget" then
]==] },
	{ "ServerScriptService.MineWorks", [==[
			if cfg.notes then addNotes(rec, cfg.notes, runs) end
		end)
]==], [==[
			if cfg.notes then addNotes(rec, cfg.notes, runs) end
			if cfg.breath then (require(SSS:WaitForChild("MineBreath")) :: any).start(rec, cfg.breath) end
		end)
]==] },
	{ "StarterPlayer.StarterPlayerScripts.AdminClient", [==[
				}, o)
			end
		end
	end -- [ElysiumMines] end
]==], [==[
				}, o)
			end
			if m.breath then
				o += 1
				row(ml, m.name .. ": the mountain's breath", nil, "RUMBLES, THEN CARRIES UP WHOEVER STANDS IN THE CHIMNEY", {
					{ text = "Now", width = 64, onClick = function() call("Mines", "breath", { site = m.id }) end },
				}, o)
			end
		end
	end -- [ElysiumMines] end
]==] },
}
local DATA = [==[
-- DiamondCave: made by mines/build_diamond.py from the model, do not write here. Studs from the mine's zero (3504, 478, -10728), y up.
return {
	look = { rock = { 92, 86, 88 }, floor = { 92, 86, 88 }, mist = { 36, 26, 27 }, timber = { 120, 96, 76 }, old = { 80, 74, 74 } },
	lamps = { { 8.482, -68, 16.265, 3, { 255, 128, 54 } }, { -14.264, -68, 8.483, 3, { 255, 128, 54 } }, { -6.484, -68, -14.264, 3, { 255, 128, 54 } }, { 16.264, -68, -6.485, 3, { 255, 128, 54 } }, { -6.347, -46, -14.33, 1.8, { 255, 128, 54 } }, { 17.95, -46, 2.301, 1.8, { 255, 128, 54 } }, { -8.601, -46, 15.029, 1.8, { 255, 128, 54 } }, { -15.999, -22, 1.15, 1.1, { 255, 128, 54 } }, { 17.999, -22, 0.848, 1.1, { 255, 128, 54 } }, { -4.731, 8, -10.446, 1.1, { 255, 128, 54 } }, { 5.5, 41, 29.649, 1.5, { 206, 222, 255 } }, { 3.25, 50, 15.325, 1.8, { 150, 186, 255 } }, { 1, 66, 1, 2, { 150, 186, 255 } }, { -48.464, 10, -98.959, 0.9, { 206, 222, 255 } }, { -39.466, 10, -81.06, 0.9, { 206, 222, 255 } }, { -32.603, 10, -61.929, 0.9, { 206, 222, 255 } }, { -24.231, 10, -45.979, 0.9, { 206, 222, 255 } }, { 21.302, 38.197, 50.77, 0.7, { 206, 222, 255 } }, { 42.774, 33.987, 35.022, 0.7, { 206, 222, 255 } }, { 53.974, 28.888, 10.811, 0.7, { 206, 222, 255 } }, { 52.187, 23.349, -15.804, 0.7, { 206, 222, 255 } }, { 37.851, 17.815, -38.3, 0.7, { 206, 222, 255 } }, { 14.505, 12.73, -51.327, 0.7, { 206, 222, 255 } } },
	veins = { { ore = "Diamond", zone = 1, at = { -52.372, 2.225, -80.254 }, face = { 0.928, -0.372 } }, { ore = "Diamond", zone = 1, at = { -27.955, 1.58, -83.479 }, face = { -0.928, 0.372 } }, { ore = "Diamond", zone = 1, at = { -43.007, 1.921, -54.25 }, face = { 0.887, -0.462 } }, { ore = "Diamond", zone = 1, at = { 5.762, 0.198, -33.853 }, face = { -0.135, 0.991 } }, { ore = "Diamond", zone = 1, at = { -30.572, 0.15, -16.519 }, face = { 0.874, 0.485 } }, { ore = "Diamond", zone = 1, at = { 30.786, -4.874, -18.729 }, face = { -0.834, 0.552 } }, { ore = "Diamond", zone = 2, at = { 29.914, -26.389, 19.329 }, face = { -0.845, -0.535 } }, { ore = "Diamond", zone = 2, at = { 16.453, -36.78, 32.522 }, face = { -0.44, -0.898 } }, { ore = "Diamond", zone = 2, at = { -2.397, -47.594, 36.949 }, face = { 0.094, -0.996 } }, { ore = "Diamond", zone = 2, at = { -18.595, -56.432, 30.002 }, face = { 0.56, -0.829 } }, { ore = "Diamond", zone = 2, at = { -32.738, -65.129, 18.418 }, face = { 0.889, -0.459 } }, { ore = "Diamond", zone = 3, at = { 30.151, 31.845, 17.498 }, face = { -0.87, -0.493 } }, { ore = "Diamond", zone = 3, at = { -14.499, -76.7, -5.985 }, face = { 0.912, 0.5 } }, { ore = "Diamond", zone = 3, at = { 4.971, -76.7, -15.53 }, face = { -0.234, 0.5 } }, { ore = "Diamond", zone = 3, at = { 17.99, -76.7, 0.405 }, face = { -0.999, 0.5 } }, { ore = "Diamond", zone = 3, at = { -0.599, -76.7, 17.925 }, face = { 0.094, 0.5 } } },
	day = {},
	marks = { seam = { -13.327, 0, -27.614 } },
	steps = {},
	climb = {},
	groups = { plug = { "c0", "c1", "c2", "c3", "c4", "c5", "c6" } },
	poses = { c0 = { { 0, 4.734, 5.303, -60.722, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.25, 4.575, 4.97, -60.907, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.6, 3.843, 3.425, -61.761, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.95, 2.753, 1.13, -63.032, 1, 0, 0, 0, 1, 0, 0, 0, 1 } }, c1 = { { 0, 0.482, 5.382, -52.575, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.25, 0.294, 5.042, -52.569, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.6, -0.578, 3.468, -52.538, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.95, -1.875, 1.13, -52.493, 1, 0, 0, 0, 1, 0, 0, 0, 1 } }, c2 = { { 0, 2.562, 8.658, -56.715, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.25, 2.404, 8.056, -56.797, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.6, 1.672, 5.27, -57.176, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.95, 0.585, 1.13, -57.74, 1, 0, 0, 0, 1, 0, 0, 0, 1 } }, c3 = { { 0, 4.971, 11.305, -61.162, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.25, 4.936, 10.491, -61.294, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.6, 4.773, 6.726, -61.906, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.95, 4.53, 1.13, -62.815, 1, 0, 0, 0, 1, 0, 0, 0, 1 } }, c4 = { { 0, 0.385, 11.684, -52.371, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.25, 0.139, 10.84, -52.389, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.6, -1.002, 6.934, -52.475, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.95, -2.698, 1.13, -52.602, 1, 0, 0, 0, 1, 0, 0, 0, 1 } }, c5 = { { 0, 2.85, 14.014, -57.155, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.25, 2.664, 12.983, -57.263, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.6, 1.804, 8.216, -57.763, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.95, 0.526, 1.13, -58.507, 1, 0, 0, 0, 1, 0, 0, 0, 1 } }, c6 = { { 0, 2.684, 4.412, -56.652, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.25, 2.592, 4.149, -56.7, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.6, 2.163, 2.935, -56.922, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.95, 1.526, 1.13, -57.252, 1, 0, 0, 0, 1, 0, 0, 0, 1 } } },
	rides = {},
	mouth = { -52.104, 0, -106.095 },
	way = { { -52.104, 0, -106.095 }, { -50.321, 0, -102.505 }, { -48.464, 0, -98.959 }, { -46.5, 0, -95.474 }, { -44.5, 0, -92.01 }, { -42.585, 0, -88.497 }, { -40.927, 0, -84.835 }, { -39.466, 0, -81.06 }, { -38.129, 0, -77.214 }, { -36.845, 0, -73.336 }, { -35.544, 0, -69.469 }, { -34.153, 0, -65.653 }, { -32.603, 0, -61.929 }, { -30.82, 0, -58.34 }, { -28.83, 0, -54.87 }, { -26.883, 0, -51.376 }, { -25.087, 0, -47.794 }, { -23.392, 0, -44.153 }, { -21.741, 0, -40.488 }, { -20.075, 0, -36.831 }, { -18.337, 0, -33.216 }, { -16.469, 0, -29.676 }, { -9.194, 0, -29.333 }, { -0.414, 0, -30.969 }, { 8.476, 0, -30.115 }, { 16.783, 0, -26.837 }, { 23.861, -2.045, -21.391 }, { 29.159, -7.251, -14.201 }, { 32.263, -12.457, -5.827 }, { 32.932, -17.663, 3.079 }, { 31.114, -22.869, 11.822 }, { 26.951, -28.075, 19.723 }, { 20.766, -33.281, 26.166 }, { 13.042, -38.487, 30.648 }, { 4.379, -43.693, 32.821 }, { -4.546, -48.899, 32.516 }, { -13.04, -54.106, 29.756 }, { -20.44, -59.312, 24.756 }, { -26.17, -64.518, 17.905 }, { -29.784, -69.724, 9.739 }, { -30.702, -72.327, 5.357 } },
	water = {},
	air = { -60, 0, -88, 36, 4, 4, -60, 0, -96, 32, 4, 8, -60, 4, -92, 32, 8, 4, -60, 4, -100, 28, 8, 8, -60, 0, -100, 28, 4, 4, -60, 12, -100, 24, 4, 4, -56, 0, -84, 32, 4, 8, -56, 4, -88, 32, 4, 8, -56, 8, -88, 28, 4, 4, -56, 12, -92, 24, 4, 4, -56, 12, -96, 20, 4, 4, -52, 0, -68, 44, 4, 4, -52, 0, -76, 32, 8, 8, -52, 8, -80, 28, 4, 8, -52, 4, -80, 28, 4, 4, -52, 8, -84, 24, 8, 4, -52, 12, -88, 20, 4, 4, -52, 16, -96, 12, 4, 4, -52, 16, -104, 8, 4, 8, -52, 0, -104, 20, 8, 4, -52, 8, -104, 16, 4, 4, -52, 12, -104, 12, 4, 4, -48, 0, -64, 44, 4, 8, -48, 4, -64, 56, 4, 4, -48, 4, -68, 48, 8, 4, -48, 8, -72, 24, 8, 4, -48, 12, -80, 20, 4, 8, -48, 16, -92, 8, 4, 4, -44, 0, -56, 32, 8, 8, -44, 8, -64, 32, 4, 12, -44, 4, -60, 60, 4, 4, -44, 12, -64, 48, 4, 4, -44, 12, -68, 32, 4, 4, -44, 16, -88, 8, 4, 12, -44, 0, -108, 8, 8, 4, -44, 8, -108, 4, 8, 4, -40, 0, -44, 32, 8, 4, -40, 0, -48, 28, 12, 4, -40, 8, -52, 28, 4, 4, -40, 12, -56, 24, 4, 4, -40, 12, -60, 20, 4, 4, -40, 16, -76, 8, 4, 12, -36, -80, -12, 72, 144, 28, -36, 0, -40, 28, 8, 4, -36, 8, -44, 24, 4, 4, -36, 12, -52, 20, 4, 8, -36, 16, -60, 12, 4, 4, -36, 16, -64, 8, 4, 4, -32, -80, 16, 64, 144, 8, -32, -80, -16, 68, 144, 4, -32, -80, -20, 64, 144, 4, -32, 0, -32, 56, 4, 4, -32, 0, -36, 48, 12, 4, -32, 8, -40, 24, 4, 4, -32, 12, -44, 16, 4, 4, -32, 16, -52, 12, 4, 4, -32, 16, -56, 8, 4, 4, -28, -80, 24, 56, 144, 4, -28, -80, -24, 60, 144, 4, -28, 0, -28, 56, 8, 4, -28, 4, -32, 52, 8, 4, -28, 12, -36, 44, 4, 4, -28, 12, -40, 16, 4, 4, -28, 16, -48, 8, 4, 4, -24, -80, 28, 48, 144, 4, -24, -80, -28, 52, 80, 4, -24, 8, -28, 52, 56, 4, -24, 12, -32, 48, 4, 4, -20, -80, -32, 44, 80, 4, -20, 16, -32, 44, 48, 4, -16, -80, 32, 36, 144, 4, -16, 0, -72, 4, 8, 4, -12, -80, -36, 28, 80, 4, -12, 16, -36, 28, 48, 4, -12, 8, -60, 28, 4, 4, -12, 8, -64, 20, 4, 4, -12, 4, -72, 4, 4, 4, -8, 4, -56, 28, 8, 4, -8, 12, -60, 20, 4, 4, -4, -80, 36, 12, 144, 4, -4, 12, -56, 28, 4, 4, -4, 0, -64, 4, 4, 4, 0, 32, 40, 20, 4, 4, 0, 4, -52, 24, 12, 4, 0, 16, -56, 16, 4, 4, 0, 16, -60, 8, 4, 4, 4, 32, 44, 36, 8, 4, 4, 40, 44, 32, 4, 4, 4, 36, 40, 12, 8, 4, 8, 44, 36, 4, 4, 8, 8, 32, 36, 8, 12, 4, 8, 4, -48, 12, 4, 4, 12, 8, -48, 28, 4, 4, 12, 16, -52, 20, 4, 4, 16, 12, -48, 20, 4, 4, 20, 8, -44, 20, 8, 4, 20, 16, -48, 16, 4, 4, 20, 8, -56, 4, 4, 4, 24, 28, 44, 16, 4, 4, 24, 16, -44, 20, 4, 4, 24, 20, -48, 8, 4, 4, 24, 8, -52, 8, 8, 4, 28, 28, 40, 20, 4, 4, 28, 32, 40, 16, 8, 4, 28, 8, -40, 12, 8, 4, 28, 20, -44, 12, 4, 4, 32, 40, 40, 8, 4, 4, 32, 28, 32, 16, 4, 8, 32, 32, 36, 16, 4, 4, 32, 36, 36, 12, 4, 4, 32, -80, 16, 4, 144, 4, 32, 12, -36, 20, 8, 4, 32, 16, -40, 16, 8, 4, 36, 32, 32, 16, 4, 4, 36, 36, 32, 12, 4, 4, 36, 28, 28, 20, 4, 4, 36, -80, -4, 4, 144, 12, 36, 12, -32, 16, 12, 4, 36, 20, -36, 12, 4, 4, 40, 24, 20, 12, 4, 16, 40, 32, 24, 16, 4, 8, 40, 36, 28, 12, 4, 4, 40, 28, 20, 16, 4, 8, 40, 16, -24, 20, 4, 4, 40, 12, -28, 12, 12, 4, 40, 24, -32, 12, 4, 4, 40, 12, -40, 8, 4, 4, 40, 12, -44, 4, 4, 4, 44, 36, 24, 8, 4, 4, 44, 32, 16, 12, 4, 8, 44, 24, 16, 16, 8, 4, 44, 16, -20, 16, 8, 8, 44, 24, -24, 12, 4, 8, 44, 12, -24, 8, 4, 4, 44, 20, -24, 12, 4, 4, 44, 24, -28, 8, 4, 4, 48, 28, 32, 4, 4, 4, 48, 36, 20, 4, 4, 4, 48, 20, -12, 12, 8, 28, 48, 28, 0, 12, 4, 16, 48, 32, 12, 8, 4, 4, 48, 16, -12, 12, 4, 8, 48, 24, -16, 8, 4, 4, 52, 24, 20, 4, 4, 12, 52, 32, -4, 4, 4, 16, 52, 28, -4, 8, 4, 4, 52, 28, -12, 4, 4, 8, 52, 16, -28, 4, 8, 4, 56, 24, 20, 4, 4, 8, 56, 28, 20, 4, 4, 4 },
}
]==]
local BREATH = [==[
--!strict
-- Purpose: the Diamond Cave's breath: warm air that carries people up the chimney to the gallery, and the hot crust below. The server times it and decides who is carried.
-- Dependencies: MineRules (lift, the sums), MinePlace's record of the mine, MineConfig.Mines.<Site>.breath. BreathView draws it from the model's attributes BreathAt and BreathFor.
-- Public: start(rec, breath), now(site) for the admin menu and tests. A carried character has the attribute Lifted.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local R = require(ReplicatedStorage:WaitForChild("Mines"):WaitForChild("MineRules")) :: any

type Ride = { char: Model, root: BasePart, force: LinearVelocity, hook: Attachment, phase: string, spot: { number }, since: number }
local M = {}
local wanted: { [string]: boolean } = {}
local STEP, IDLE = 0.1, 0.5 -- seconds between two looks while it blows, and while it rests

local function inside(site: string): { { player: Player, char: Model, root: BasePart, hum: Humanoid } }
	local out = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player:GetAttribute("InCave") == site and player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if char and hum and hum.Health > 0 and char.PrimaryPart then table.insert(out, { player = player, char = char, root = char.PrimaryPart, hum = hum }) end
	end
	return out
end

function M.now(site: string) wanted[site] = true end

function M.start(rec: any, b: any)
	local rides: { [Player]: Ride } = {}
	local hot: { [Player]: number } = {}
	local next_, blowAt, seat = os.clock() + b.every, 0, 0
	local params = RaycastParams.new()
	params.FilterType, params.RespectCanCollide = Enum.RaycastFilterType.Include, true
	params.FilterDescendantsInstances = { rec.model }

	local function free(player: Player)
		local ride = rides[player]
		if not ride then return end
		rides[player] = nil
		ride.force:Destroy()
		ride.hook:Destroy()
		if ride.char.Parent then ride.char:SetAttribute("Lifted", nil) end
	end
	Players.PlayerRemoving:Connect(function(p)
		free(p)
		hot[p] = nil
	end)

	local function take(player: Player, char: Model, root: BasePart, late: boolean)
		local hook = Instance.new("Attachment")
		hook.Name = "BreathHook"
		hook.Parent = root
		local v = Instance.new("LinearVelocity")
		v.Name, v.Attachment0, v.RelativeTo, v.MaxForce = "Breath", hook, Enum.ActuatorRelativeTo.World, b.force
		v.VectorVelocity = Vector3.new(0, late and b.down or b.rise * 0.5, 0)
		v.Parent = root
		seat = seat % #b.spots + 1
		rides[player] = { char = char, root = root, force = v, hook = hook, phase = late and "late" or "rise", spot = b.spots[seat], since = os.clock() }
		char:SetAttribute("Lifted", true)
	end

	local function look()
		local now = os.clock()
		local blowing = blowAt > 0 and now >= blowAt and now < blowAt + b.blow
		local here = inside(rec.site)
		local seen: { [Player]: boolean } = {}
		for _, p in here do
			seen[p.player] = true
			local q = rec.origin:PointToObjectSpace(p.root.Position)
			local dx, dz = q.X - b.axis[1], q.Z - b.axis[2]
			local r = math.sqrt(dx * dx + dz * dz)
			local ride = rides[p.player]
			if ride and ride.char ~= p.char then
				free(p.player)
				ride = nil
			end
			if blowing and not ride and r < b.reach and q.Y < b.crown[2] then
				take(p.player, p.char, p.root, now > blowAt + b.blow - b.late)
				ride = rides[p.player]
			end
			if ride then
				if ride.phase == "late" then
					if not blowing then ride.phase = "sink" end
				else
					if now - ride.since > b.most then ride.phase = "sink" end
					local ground = ride.phase ~= "rise" and ride.phase ~= "carry" and workspace:Raycast(p.root.Position, Vector3.new(0, -3.6, 0), params) ~= nil
					local phase, x, y, z = R.lift(b, ride.phase, q.X, q.Y, q.Z, ride.spot, ground)
					ride.phase = phase
					if phase == "done" then
						free(p.player)
					else
						ride.force.VectorVelocity = rec.origin:VectorToWorldSpace(Vector3.new(x, y, z))
					end
				end
				hot[p.player] = nil
			elseif q.Y < b.heat.top and r < b.heat.r then -- the crust is hot: one cannot stay long
				hot[p.player] = hot[p.player] or now
				local least = p.hum.MaxHealth * b.heat.leave
				if now - hot[p.player] > b.heat.grace and p.hum.Health > least then
					p.hum:TakeDamage(math.min(b.heat.hurt * (next(rides) and STEP or IDLE), p.hum.Health - least))
				end
			else
				hot[p.player] = nil
			end
		end
		for player in pairs(table.clone(rides)) do if not seen[player] then free(player) end end -- died, or taken away by something else
		if wanted[rec.site] then
			wanted[rec.site] = nil
			next_ = now
		end
		if now >= next_ and #here > 0 and (blowAt == 0 or now > blowAt + b.blow) then
			blowAt, next_ = now + b.warn, now + b.every
			local at = workspace:GetServerTimeNow() + b.warn
			rec.model:SetAttribute("BreathFor", b.blow)
			rec.model:SetAttribute("BreathAt", at)
		end
		return (blowing or next(rides) ~= nil) and STEP or IDLE
	end
	task.spawn(function()
		while rec.model.Parent do task.wait(look()) end
		for player in pairs(table.clone(rides)) do free(player) end
	end)
end

return M
]==]
local VIEW = [==[
--!strict
-- Purpose: what one sees and hears of the Diamond Cave's breath: rumble and dust, then rising sparks, warm mist and a wave of light through the seams.
-- Dependencies: MineConfig.Mines.<Site>.breath; attributes NearMine (player), BreathAt and BreathFor (the mine's model, set by MineBreath); GeodeGlow lights what carries the tag CaveGlow (attribute Boost); player attribute Quality (0 to 3).
-- Public: none. Two emitters and one light per breathing mine, made once, asleep while no breath is on.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local G = require(ReplicatedStorage:WaitForChild("Mines"):WaitForChild("MineConfig")) :: any

local CFG = {
	Sparks = { [0] = 14, [1] = 40, [2] = 80, [3] = 130 }, Mist = { [0] = 0, [1] = 4, [2] = 8, [3] = 12 }, -- a second, by quality; 0 still shows when to step in
	Wave = 46, Band = 30, Boost = 1.5, -- studs a second up the seams, how wide the bright part is, how much brighter
	Warm = Color3.fromRGB(255, 142, 62), Ash = Color3.fromRGB(150, 104, 84),
	Light = 3.2, Step = 0.1,
	Rumble = "rbxasset://sounds/impact_water.mp3", RumbleSpeed = 0.22, RumbleVolume = 0.7, -- a deep, slow version of a sound every player has already
}
local player = Players.LocalPlayer
local turn = 0 -- a new mine ends the watch over the old one
local clear: (() -> ())? = nil

local function quality(): number
	local q = player:GetAttribute("Quality")
	return if type(q) == "number" then math.clamp(math.floor(q), 0, 3) else 2
end

local function emitter(parent: BasePart, set: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in set do (e :: any)[k] = v end
	e.Enabled, e.EmissionDirection, e.Shape, e.ShapeStyle = false, Enum.NormalId.Top, Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = parent
	return e
end

local function watch(site: string, mine: number)
	local b = G.Mines[site] and G.Mines[site].breath
	local home = b and workspace:WaitForChild("Mines", 20)
	local model = home and home:WaitForChild(site, 20)
	if not model or turn ~= mine then return end
	local origin = model:GetAttribute("Origin") :: CFrame
	local tall = b.crown[2] - b.low
	local box = Instance.new("Part")
	box.Name, box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch, box.Transparency, box.CastShadow = "Breath", true, false, false, false, 1, false
	box.Size, box.CFrame = Vector3.new(b.reach * 1.5, tall * 0.5, b.reach * 1.5), origin * CFrame.new(b.axis[1], b.low + tall * 0.25, b.axis[2])
	local sparks = emitter(box, { Color = ColorSequence.new(CFG.Warm), LightEmission = 1, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0.05) }), Lifetime = NumberRange.new(1.6, 2.8), Speed = NumberRange.new(26, 40), SpreadAngle = Vector2.new(5, 5), Acceleration = Vector3.new(0, 4, 0), Drag = 0.2 })
	local mist = emitter(box, { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(CFG.Ash), LightEmission = 0.2, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(1, 15) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.84), NumberSequenceKeypoint.new(1, 1) }), Lifetime = NumberRange.new(2.4, 3.6), Speed = NumberRange.new(18, 28), SpreadAngle = Vector2.new(6, 6), RotSpeed = NumberRange.new(-14, 14), Rotation = NumberRange.new(0, 360) })
	local lamp = Instance.new("Part")
	lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch, lamp.Transparency, lamp.Size = true, false, false, false, 1, Vector3.one
	lamp.CFrame = origin * CFrame.new(b.axis[1], b.low + 10, b.axis[2])
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows, glow.Enabled = CFG.Warm, 60, 0, false, false
	glow.Parent = lamp
	local hum = Instance.new("Sound")
	hum.SoundId, hum.PlaybackSpeed, hum.Volume, hum.Looped, hum.RollOffMaxDistance = CFG.Rumble, CFG.RumbleSpeed, 0, true, 260
	hum.Parent = lamp
	box.Parent, lamp.Parent = workspace.CurrentCamera, workspace.CurrentCamera

	local function gems(f: (BasePart, number) -> ())
		for _, p in CollectionService:GetTagged("CaveGlow") do
			if p:IsA("BasePart") and p:IsDescendantOf(model) then f(p, origin:PointToObjectSpace(p.Position).Y - b.low) end
		end
	end
	local playing = false
	local function play()
		if playing then return end
		playing = true
		hum:Play()
		glow.Enabled = quality() >= 1
		while turn == mine and model.Parent do
			local t = workspace:GetServerTimeNow() - (model:GetAttribute("BreathAt") or 0)
			local long = model:GetAttribute("BreathFor") or b.blow
			if t > long + 3 then break end
			local q = quality()
			local warn_ = math.clamp(1 + t / b.warn, 0, 1) -- 0 to 1 while it rumbles
			local out = math.clamp((long + 3 - t) / 3, 0, 1)
			sparks.Enabled, mist.Enabled = t < long, t > -1 and t < long and CFG.Mist[q] > 0
			sparks.Rate, mist.Rate = CFG.Sparks[q] * (if t < 0 then 0.12 * warn_ else 1), CFG.Mist[q]
			hum.Volume = CFG.RumbleVolume * warn_ * out
			local rise = math.max(t, 0) * CFG.Wave
			lamp.CFrame = origin * CFrame.new(b.axis[1], b.low + 10 + math.min(rise, tall * 0.7), b.axis[2])
			glow.Brightness = CFG.Light * out * (if t < 0 then 0.35 * warn_ else 1)
			gems(function(p, y)
				local k = if t < 0 then math.clamp(1 - y / 40, 0, 1) * 0.4 * warn_ else math.clamp(1 - math.max(y - rise, (rise - y) / 4, 0) / CFG.Band, 0, 1)
				p:SetAttribute("Boost", CFG.Boost * k * out)
			end)
			task.wait(CFG.Step)
		end
		sparks.Enabled, mist.Enabled, glow.Enabled = false, false, false
		hum:Stop()
		gems(function(p) p:SetAttribute("Boost", nil) end)
		playing = false
	end
	local again = model:GetAttributeChangedSignal("BreathAt"):Connect(function() task.spawn(play) end)
	if (model:GetAttribute("BreathAt") or 0) + b.blow > workspace:GetServerTimeNow() then task.spawn(play) end -- somebody who comes in while it blows
	clear = function()
		again:Disconnect()
		box:Destroy()
		lamp:Destroy()
	end
end

local function near()
	turn += 1
	if clear then clear() end
	clear = nil
	local site = player:GetAttribute("NearMine")
	if type(site) == "string" then task.spawn(watch, site, turn) end
end
player:GetAttributeChangedSignal("NearMine"):Connect(near)
near()
]==]
local GLOW = [==[
--!strict
-- Purpose: crystals that carry their own light: the ones round the player shine, the rest glimmer, so the light walks along into the geode.
-- Dependencies: CollectionService tag CaveGlow (a MeshPart with a SurfaceAppearance, or a PointLight) with the attributes Low, High and Reach; a MeshPart with the attribute Core is the second way to glow (Neon facets), seen only while workspace has the attribute CaveGlowNeon; player attribute Quality (0 to 3).
-- Public: none. Asleep while no tagged piece is streamed in; far from all of them it looks up once a second.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local TAG = "CaveGlow"
local CFG = {
	Near = 0.1, Far = 1, -- seconds between two looks, close by and away
	Awake = 170, -- studs from the nearest piece
	Follow = 0.22, -- share of the way to its goal a piece takes at each look: the light comes and goes softly
	Core = 0.7, -- how solid a Neon facet gets with somebody beside it
	Step = 0.012, -- smaller changes are not written
}
type Piece = { at: CFrame, half: Vector3, low: number, high: number, reach: number, now: number, set: (number) -> () }
local player = Players.LocalPlayer
local pieces: { [Instance]: Piece } = {}
local running = false

local function quality(): number
	local q = player:GetAttribute("Quality")
	return if type(q) == "number" then q else 2
end

local function add(i: Instance)
	local set: (number) -> ()
	local part: BasePart
	if i:IsA("PointLight") then
		part = i.Parent :: BasePart
		set = function(v) i.Brightness = v i.Enabled = v > 0.02 and quality() >= 1 end
	elseif i:IsA("MeshPart") and i:GetAttribute("Core") then
		part = i
		local most = i:GetAttribute("High") or 1.6
		set = function(v) part.Transparency = if workspace:GetAttribute("CaveGlowNeon") then 1 - CFG.Core * math.clamp(v / most, 0, 1) else 1 end
	elseif i:IsA("MeshPart") then
		local skin = i:FindFirstChildOfClass("SurfaceAppearance")
		if not skin then return end
		part = i
		set = function(v) (skin :: any).EmissiveStrength = v end
	else
		return
	end
	local low = i:GetAttribute("Low") or 0.3
	pieces[i] = { at = part.CFrame, half = part.Size / 2, low = low, high = i:GetAttribute("High") or 1.6, reach = i:GetAttribute("Reach") or 28, now = low, set = set }
	set(low)
end

-- studs from a point to the piece's box
local function away(p: Piece, at: Vector3): number
	local l = p.at:PointToObjectSpace(at)
	return (Vector3.new(math.max(math.abs(l.X) - p.half.X, 0), math.max(math.abs(l.Y) - p.half.Y, 0), math.max(math.abs(l.Z) - p.half.Z, 0))).Magnitude
end

local function run()
	if running then return end
	running = true
	while next(pieces) do
		local root = player.Character and player.Character.PrimaryPart
		local nearest = math.huge
		if root then
			for i, p in pieces do
				local d = away(p, root.Position)
				nearest = math.min(nearest, d)
				local k = math.clamp(1 - d / p.reach, 0, 1)
				local goal = p.low + (p.high - p.low) * k * k * (3 - 2 * k)
				goal += (i:GetAttribute("Boost") or 0) -- a wave of light that somebody else sends through them (BreathView)
				local v = p.now + (goal - p.now) * CFG.Follow
				if math.abs(v - p.now) > CFG.Step then
					p.now = v
					p.set(v)
				end
			end
		end
		task.wait(if nearest < CFG.Awake then CFG.Near else CFG.Far)
	end
	running = false
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(function(i)
	task.defer(function() -- its skin arrives with it, a moment later
		if not i:IsDescendantOf(workspace) then return end
		add(i)
		run()
	end)
end)
workspace:GetAttributeChangedSignal("CaveGlowNeon"):Connect(function() for _, p in pieces do p.set(p.now) end end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(i) pieces[i] = nil end)
for _, i in CollectionService:GetTagged(TAG) do if i:IsDescendantOf(workspace) then add(i) end end
task.spawn(run)
]==]
-- own = a MaterialVariant of the game
local SURFACES: { [string]: any } = {
	Basalt = { own = "WS_rock_pass_a", colour = Color3.fromRGB(112, 112, 124), fine = true },
	Lava = { own = "WS_rock_pass_a", colour = Color3.fromRGB(92, 86, 88), fine = true },
	Crust = { own = "WS_rock_pass_a", colour = Color3.fromRGB(70, 62, 62) },
	Fire = { neon = true, colour = Color3.fromRGB(255, 96, 28) },
	Turf = { own = "Painted_meadow", colour = Color3.fromRGB(128, 124, 88), ground = "Grass" }, -- takes the colour of the land beside it
	Hill = { own = "WS_rock_pass_a", colour = Color3.fromRGB(150, 150, 160) },
	Gem = { picture = "gem", colour = Color3.new(1, 1, 1), glow = true },
	Core = { neon = true, core = true, colour = Color3.fromRGB(168, 204, 255), glow = true },
}
local OUTSIDE = { "^Basalt_Front", "^Ground_", "^Glow_front", "^Core_front" } -- stands on the map for everybody to see; the rest is the mine and comes when somebody is near
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "STOP: this is not the playtest file: " .. game.Name end
if game:GetService("RunService"):IsRunning() then return "STOP: end Play first" end
local ServerStorage, MaterialService, AssetService = game:GetService("ServerStorage"), game:GetService("MaterialService"), game:GetService("AssetService")
local SES, CS, SSS = game:GetService("ScriptEditorService"), game:GetService("CollectionService"), game:GetService("ServerScriptService")
local map = workspace:FindFirstChild("ElysiumMap")
local doors, ground = map and map:FindFirstChild("CaveEntrances"), map and map:FindFirstChild("Ground")
local home = doors and doors:FindFirstChild("DiamondCave")
local starter = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
local mines, models = game:GetService("ReplicatedStorage"):FindFirstChild("Mines"), ServerStorage:FindFirstChild("MineModels")
local data = mines and mines:FindFirstChild("Data")
local kept = ServerStorage:FindFirstChild("DiamondUndo")
if not (home and ground and starter and data and models) then return "NOTHING CHANGED. CaveEntrances.DiamondCave, Ground, StarterPlayerScripts, Mines.Data or MineModels is missing" end
local said, wrong, todo = {}, {}, {}
local function at_(path: string): any
	local at: any = game
	for i, n in ipairs(string.split(path, ".")) do at = at and (i == 1 and game:GetService(n) or at:FindFirstChild(n)) end
	return at
end
local function once(s: string, t: string): number?
	local a, b = s:find(t, 1, true)
	return (a and not s:find(t, b + 1, true)) and a or nil
end
for _, c in ipairs(PATCHES) do
	local at = at_(c[1])
	if not at then table.insert(wrong, c[1] .. " is missing") continue end
	local src = at.Source:gsub("\r\n", "\n")
	local inside = once(src, c[3]) ~= nil -- the new text may hold the old one in it
	local from, to = c[2], c[3]
	if MODE == "undo" then from, to = to, from end
	if inside ~= (MODE == "undo") then table.insert(said, at.Name .. ": already done")
	elseif once(src, from) then table.insert(todo, { at, from, to })
	else table.insert(wrong, at.Name .. ": the text to change is not there once: " .. from:sub(1, 70)) end
end
local found: { [string]: MeshPart } = {}
if MODE ~= "undo" and not kept then
	local box = ServerStorage:FindFirstChild("MineImport")
	local raw = box and box:FindFirstChild("DiamondCave")
	for _, d in ipairs(raw and raw:GetDescendants() or {}) do if d:IsA("MeshPart") then found[(d.Name:gsub("%.%d+$", ""))] = d end end
	for _, q in ipairs(PIECES) do
		local p = found[q[1]]
		if not p then table.insert(wrong, q[1] .. " is not in ServerStorage.MineImport.DiamondCave")
		elseif (p.Size - Vector3.new(q[6], q[7], q[8])).Magnitude > 0.15 then table.insert(wrong, q[1] .. " has another size: import it at scale 1") end
	end
	for n, id in PICTURES do if id == 0 then table.insert(wrong, "PICTURES." .. n .. " has no number yet") end end
	for n, s in SURFACES do if s.own and not MaterialService:FindFirstChild(s.own, true) then table.insert(wrong, n .. ": the surface " .. s.own .. " is not in MaterialService") end end
end
if MODE == "undo" and not kept then table.insert(wrong, "nothing to undo: ServerStorage.DiamondUndo is missing") end
if #wrong > 0 then return "NOTHING CHANGED. " .. table.concat(wrong, "\n") end
if MODE == "check" then return ("ready: %d texts to change, %s, %d old things go to storage\n%s"):format(#todo, kept and "the cave is in" or #PIECES .. " pieces to put in", kept and 0 or #home:GetChildren(), table.concat(said, "\n")) end

local function put(parent: Instance, class: string, name: string, source: string)
	local s = parent:FindFirstChild(name) or Instance.new(class)
	s.Name = name
	s.Parent = parent
	SES:UpdateSourceAsync(s, function() return source end)
end
if MODE == "undo" then
	for _, q in { { home, "Cliff" }, { models, "DiamondCave" }, { ground, "Mine_DiamondCave" }, { data, "DiamondCave" }, { SSS, "MineBreath" }, { starter, "BreathView" } } do
		local g = q[1]:FindFirstChild(q[2])
		if g then g:Destroy() end
	end
	for _, c in ipairs((kept :: Instance):GetChildren()) do c.Parent = home end
	(kept :: Instance):Destroy() -- GeodeGlow stays: the Amethyst Cave uses it too
elseif not kept then
	-- the land beside the mouth gives the turf its colour
	local best, colour = math.huge, nil
	local near = ground:FindFirstChild("NewLandGround")
	for _, w in ipairs(near and near:GetDescendants() or {}) do
		if w:IsA("WedgePart") and w:GetAttribute("Ground") == "Grass" then
			local d = (w.Position - AT - Vector3.new(-52, 0, -105)).Magnitude
			if d < best then best, colour = d, w.Color end
		end
	end
	local cliff, cave, pieces = Instance.new("Model"), Instance.new("Model"), Instance.new("Folder")
	cliff.Name, cliff.WorldPivot, cliff.ModelStreamingMode = "Cliff", CFrame.new(AT), Enum.ModelStreamingMode.Atomic
	cave.Name, cave.WorldPivot = "DiamondCave", CFrame.new() -- a mine's model lies with its zero in the middle of the world; MinePlace puts it where it belongs
	pieces.Name = "Pieces"
	pieces.Parent = cave
	local function skin(s: any): SurfaceAppearance
		local a = Instance.new("SurfaceAppearance") :: any
		a.ColorMapContent = Content.fromAssetId(PICTURES[s.picture])
		a.EmissiveMaskContent = Content.fromAssetId(PICTURES.light)
		a.EmissiveTint, a.EmissiveStrength = Color3.fromRGB(190, 214, 255), 0.3
		return a
	end
	for _, q in ipairs(PIECES) do -- first make them all, then change the place
		local s, solid, out = SURFACES[q[2]], q[9], false
		for _, n in OUTSIDE do out = out or string.match(q[1], n) ~= nil end
		local p = found[q[1]]:Clone()
		p:ClearAllChildren()
		-- the property alone does not change the real collision; rock pieces must meet without cracks, so the fine ones stay whole from afar
		local made = AssetService:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = if solid then Enum.CollisionFidelity.PreciseConvexDecomposition else Enum.CollisionFidelity.Box, RenderFidelity = if s.fine then Enum.RenderFidelity.Precise else Enum.RenderFidelity.Automatic })
		p:ApplyMesh(made)
		p.Name, p.Size = q[1], Vector3.new(q[6], q[7], q[8])
		p.CFrame = CFrame.new((if out then AT else Vector3.zero) + Vector3.new(q[3], q[4], q[5])) * CFrame.Angles(0, math.pi, 0) -- the importer lays every shape down half a turn round
		p.Color = if s.ground and colour then colour else s.colour
		if s.own then
			local v = MaterialService:FindFirstChild(s.own, true) :: MaterialVariant
			p.Material, p.MaterialVariant = v.BaseMaterial, v.Name
		elseif s.neon then
			p.Material, p.Transparency = Enum.Material.Neon, if s.core then 1 else 0
			if s.core then p:SetAttribute("Core", true) end
		else
			p.Material = Enum.Material.SmoothPlastic
			skin(s).Parent = p
		end
		if s.ground then p:SetAttribute("Ground", s.ground) end
		p.Anchored, p.CanTouch, p.CanCollide, p.CanQuery = true, false, solid, solid
		p.CastShadow = not s.neon and (solid or not s.glow)
		if solid and q[2] ~= "Turf" then CS:AddTag(p, "NoParkour") end -- the breath is the only way up
		if s.glow then
			p:SetAttribute("Low", 0.25) p:SetAttribute("High", 1.3) p:SetAttribute("Reach", 34) -- PROPOSED, tune in Play
			CS:AddTag(p, "CaveGlow")
		end
		if q[10] then -- the thin crust: seven pieces, each its own model
			local m = Instance.new("Model")
			m.Name = q[10]
			p:SetAttribute("Solid", true)
			p.Parent = m
			m.WorldPivot = CFrame.new(q[3], q[4], q[5])
			m.Parent = pieces
		else
			p.Parent = if out then cliff else cave
		end
	end
	local box = Instance.new("Folder")
	box.Name = "DiamondUndo"
	box.Parent = ServerStorage
	for _, c in ipairs(home:GetChildren()) do c.Parent = box end
	kept = box
	cliff.Parent, cave.Parent = home, models
	local mark = Instance.new("Folder") -- tells MinePlace that the ground is open here
	mark.Name = "Mine_DiamondCave"
	mark.Parent = ground
end
if MODE == "install" then
	if NEON then workspace:SetAttribute("CaveGlowNeon", true) end
	put(starter, "LocalScript", "GeodeGlow", GLOW)
	put(starter, "LocalScript", "BreathView", VIEW)
	put(SSS, "ModuleScript", "MineBreath", BREATH)
	put(data, "ModuleScript", "DiamondCave", DATA)
end
for _, t in ipairs(todo) do
	SES:UpdateSourceAsync(t[1], function(s: string)
		s = s:gsub("\r\n", "\n")
		local a = once(s, t[2])
		return a and s:sub(1, a - 1) .. t[3] .. s:sub(a + #t[2]) or s
	end)
	table.insert(said, t[1].Name .. ": changed")
end
return MODE .. " done\n" .. table.concat(said, "\n")

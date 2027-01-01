-- Elysium: sets up the Sovereign's bulwark and the Deepmaw in the PLAYTEST file, after their eight files were imported and after 1_install_ship_crews.lua.
-- Edit mode, command bar. MODE "check" changes nothing and says what is missing; "build" does it; "undo" takes both ships out again.
-- Built by roblox/ships/great/package.py. It adds two ships to ReplicatedStorage.ShipMeshes and never touches the ten that are there.
local MODE = "check"

local Storage, Backup = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local meshes = Storage:FindFirstChild("ShipMeshes")
assert(meshes, "no ReplicatedStorage.ShipMeshes: this is not the playtest file")
-- { model, piece, middle in ship space, size, turn (rows) or false, whose picture it wears, sail opens from and to, falls with the mast }
local PIECES: { { any } } = {
	{ "Bulwark", "Bastion", { 0, 44.175, 3.443 }, { 97.964, 85.250, 261.263 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "Bulwark", "Caps", { 0, 114.119, 3.952 }, { 102.144, 115.706, 267.995 }, false, { "JaegerFits", "Fit_CopperSheath" }, false, false },
	{ "Bulwark", "Carving", { 0, 51.002, -135.470 }, { 38.496, 14.970, 17.050 }, false, { "Jaeger", "Carving" }, false, false },
	{ "Bulwark", "Copper", { 0, -6.508, 0.233 }, { 82.396, 30.384, 272.720 }, false, { "JaegerFits", "Fit_CopperSheath" }, false, false },
	{ "Bulwark", "CopperRod", { 0.037, 150.480, 9.701 }, { 68.766, 219.840, 260.243 }, false, { "JaegerFits", "Fit_CopperSheath" }, false, false },
	{ "Bulwark", "DarkGlass", { 0, 98.193, 6.326 }, { 98.336, 156.395, 272.341 }, false, { "Jaeger", "HullPaint" }, false, false },
	{ "Bulwark", "Deck", { 0, 59.443, 3.100 }, { 82.338, 56.885, 279.000 }, false, { "Jaeger", "Carving" }, false, false },
	{ "Bulwark", "Frames", { 0, 106.640, 2.444 }, { 103.678, 188.480, 272.257 }, false, { "Jaeger", "Carving" }, false, false },
	{ "Bulwark", "Furled00", { -2.816, 189.065, -75.104 }, { 67.227, 3.626, 47.231 }, false, { "Jaeger", "FurledA0" }, false, false },
	{ "Bulwark", "Furled01", { -3.563, 141.821, -76.098 }, { 89.473, 4.258, 62.738 }, false, { "Jaeger", "FurledA0" }, false, false },
	{ "Bulwark", "Furled10", { -3.087, 207.322, -1.055 }, { 75.282, 4.032, 52.866 }, false, { "Jaeger", "FurledA0" }, false, true },
	{ "Bulwark", "Furled11", { -3.924, 152.900, -2.198 }, { 100.194, 4.780, 70.261 }, false, { "Jaeger", "FurledA0" }, false, true },
	{ "Bulwark", "Gate", { 0, 55.645, -28.675 }, { 26.350, 83.390, 208.474 }, false, { "Jaeger", "Carving" }, false, false },
	{ "Bulwark", "Glow", { 0, 98.657, 7.450 }, { 98.336, 155.465, 270.093 }, false, { "Jaeger", "Glow" }, false, false },
	{ "Bulwark", "Hull", { 0, 38.723, 10.049 }, { 103.234, 124.116, 291.088 }, false, { "Jaeger", "Hull" }, false, false },
	{ "Bulwark", "HullPaint", { 0, 13.640, 2.945 }, { 100.626, 70.680, 278.690 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "Bulwark", "HullTrim", { 0, 91.217, 4.562 }, { 101.684, 159.185, 273.041 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "Bulwark", "Iron", { 0, 105.260, 8.969 }, { 100.480, 214.305, 291.621 }, false, { "Jaeger", "Iron" }, false, false },
	{ "Bulwark", "Keep", { 0, 132.370, 103.850 }, { 56.420, 91.140, 56.420 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "Bulwark", "Lamp", { 0, 125.627, 37.992 }, { 70.010, 172.205, 221.219 }, false, { "Jaeger", "Glow" }, false, false },
	{ "Bulwark", "Limbs", { 0, 49.073, -39.765 }, { 94.746, 26.899, 164.951 }, false, { "Jaeger", "Carving" }, false, false },
	{ "Bulwark", "MastIron", { 0, 110.856, -71.300 }, { 11.884, 120.404, 11.884 }, false, { "Jaeger", "Iron" }, false, false },
	{ "Bulwark", "MastIronMain", { 0, 119.412, 3.100 }, { 13.312, 133.334, 13.312 }, false, { "Jaeger", "Iron" }, false, true },
	{ "Bulwark", "MastMain", { -1.880, 140.275, 0.4865 }, { 111.016, 165.850, 79.941 }, false, { "Jaeger", "Hull" }, false, true },
	{ "Bulwark", "MastRod", { 0, 217.000, -71.300 }, { 4.744, 27.900, 4.744 }, false, { "JaegerFits", "Fit_CopperSheath" }, false, false },
	{ "Bulwark", "MastRodMain", { 0, 235.600, 3.100 }, { 4.744, 27.900, 4.744 }, false, { "JaegerFits", "Fit_CopperSheath" }, false, true },
	{ "Bulwark", "Masts", { -1.733, 117.800, -73.710 }, { 99.131, 173.600, 71.388 }, false, { "Jaeger", "Hull" }, false, false },
	{ "Bulwark", "Mended", { 0.143, 26.450, 11.425 }, { 84.382, 27.700, 177.222 }, false, { "Jaeger", "Carving" }, false, false },
	{ "Bulwark", "Port", { 0, 35.650, -18.600 }, { 86.670, 8.990, 112.840 }, false, { "Jaeger", "HullPaint" }, false, false },
	{ "Bulwark", "Roof", { 0, 134.695, -1.929 }, { 75.640, 186.310, 258.679 }, false, { "JaegerFits", "Fit_CopperSheath" }, false, false },
	{ "Bulwark", "Rope", { 0, 104.412, 4.967 }, { 92.950, 188.291, 263.326 }, false, { "Jaeger", "Rope" }, false, false },
	{ "Bulwark", "RopeStay", { -0.035, 129.072, 0.831 }, { 62.550, 170.268, 144.466 }, false, { "Jaeger", "Rope" }, false, false },
	{ "Bulwark", "Sail00", { -5.086, 171.174, -78.512 }, { 102.287, 38.750, 10.508 }, { 0.822984, 0.000000, 0.568064, 0.000000, 1.000000, 0.000000, -0.568064, 0.000000, 0.822984 }, { "Jaeger", "FurledA0" }, { 0.5, 0.85 }, false },
	{ "Bulwark", "Sail01", { -6.165, 120.311, -80.035 }, { 114.686, 46.500, 12.493 }, { 0.822984, 0.000000, 0.568064, 0.000000, 1.000000, 0.000000, -0.568064, 0.000000, 0.822984 }, { "Jaeger", "FurledA0" }, { 0, 0.5 }, false },
	{ "Bulwark", "Sail10", { -5.630, 187.273, -4.885 }, { 114.562, 43.400, 11.770 }, { 0.822984, 0.000000, 0.568064, 0.000000, 1.000000, 0.000000, -0.568064, 0.000000, 0.822984 }, { "Jaeger", "FurledA0" }, { 0.7, 1 }, true },
	{ "Bulwark", "Sail11", { -6.838, 128.819, -6.591 }, { 128.449, 52.080, 13.992 }, { 0.822984, 0.000000, 0.568064, 0.000000, 1.000000, 0.000000, -0.568064, 0.000000, 0.822984 }, { "Jaeger", "FurledA0" }, { 0.15, 0.7 }, true },
	{ "Bulwark", "Stump", { 0, 54.070, 3.100 }, { 13.194, 46.141, 13.194 }, false, { "Jaeger", "Hull" }, false, false },
	{ "BulwarkFits", "Fit_BogOakKeel", { 0, -22.502, 6.888 }, { 2.732, 8.251, 218.385 }, false, { "Jaeger", "Hull" }, false, false },
	{ "BulwarkFits", "Fit_CopperSheath", { 0, -0.326, 3.429 }, { 85.286, 35.772, 262.002 }, false, { "JaegerFits", "Fit_CopperSheath" }, false, false },
	{ "BulwarkFits", "Fit_DeepKeel", { 0, -22.501, 6.877 }, { 2.322, 7.569, 218.363 }, false, { "Jaeger", "Hull" }, false, false },
	{ "BulwarkFits", "Fit_DrakeSkull", { -0.086, 58.453, -131.353 }, { 26.020, 41.861, 53.163 }, false, { "Jaeger", "Bone" }, false, false },
	{ "BulwarkFits", "Fit_DrakeSkullDark", { 0, 54.084, -129.313 }, { 14.486, 12.863, 11.626 }, false, { "Jaeger", "Iron" }, false, false },
	{ "BulwarkFits", "Fit_DrownedLantern", { 0.1745, 70.250, -137.346 }, { 11.227, 43.060, 28.932 }, false, { "Jaeger", "Bone" }, false, false },
	{ "BulwarkFits", "Fit_DrownedLanternLight", { 0.21, 75.021, -146.111 }, { 8.062, 12.475, 8.270 }, false, { "Jaeger", "Glow" }, false, false },
	{ "BulwarkFits", "Fit_HidePlating", { 0, 19.499, 4.221 }, { 89.732, 51.154, 261.267 }, false, { "Jaeger", "Bone" }, false, false },
	{ "BulwarkFits", "Fit_IronBeak", { 0, 16.891, -139.287 }, { 9.980, 47.063, 18.409 }, false, { "Jaeger", "Iron" }, false, false },
	{ "BulwarkFits", "Fit_IronStrakes", { 0, 28.512, 5.435 }, { 90.740, 36.278, 255.193 }, false, { "Jaeger", "Iron" }, false, false },
	{ "BulwarkFits", "Fit_PaintedEyes", { 0, 34.425, -96.465 }, { 86.878, 9.976, 18.093 }, false, { "Jaeger", "Bone" }, false, false },
	{ "BulwarkFits", "Fit_PaintedEyesDark", { 0, 34.411, -96.793 }, { 85.656, 6.436, 5.734 }, false, { "Jaeger", "Iron" }, false, false },
	{ "BulwarkFits", "Fit_RedLantern", { 0, 70.250, -137.140 }, { 12.076, 43.060, 28.520 }, false, { "Jaeger", "Iron" }, false, false },
	{ "BulwarkFits", "Fit_RedLanternLight", { 0.21, 75.021, -146.111 }, { 8.062, 12.475, 8.270 }, false, { "Jaeger", "Glow" }, false, false },
	{ "BulwarkFits", "Fit_SeamLantern", { 0, 70.250, -137.689 }, { 12.774, 43.060, 29.618 }, false, { "Jaeger", "Iron" }, false, false },
	{ "BulwarkFits", "Fit_SeamLanternLight", { 0.21, 75.021, -146.111 }, { 8.062, 12.475, 8.270 }, false, { "Jaeger", "Glow" }, false, false },
	{ "BulwarkFits", "Fit_ShodRudder", { 0, -18.226, 100.254 }, { 0.278, 7.104, 64.108 }, false, { "Jaeger", "Iron" }, false, false },
	{ "BulwarkFits", "Fit_WreckBell", { 0, 61.034, -109.120 }, { 71.862, 25.848, 13.288 }, false, { "JaegerFits", "Fit_CopperSheath" }, false, false },
	{ "BulwarkFar", "FarHull", { 0, 13.640, 2.325 }, { 85.374, 70.680, 277.450 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "BulwarkFar", "FarLamp", { 0, 206.150, 103.850 }, { 8.928, 11.160, 8.928 }, false, { "Jaeger", "Glow" }, false, false },
	{ "BulwarkFar", "FarMast", { 2.507, 127.518, 3.100 }, { 1.550, 191.363, 1.550 }, false, { "Jaeger", "Hull" }, false, false },
	{ "BulwarkFar", "FarRoof", { 0, 149.188, -8.912 }, { 72.850, 166.625, 265.825 }, false, { "JaegerFits", "Fit_CopperSheath" }, false, false },
	{ "BulwarkFar", "FarSail", { -4.498, 153.017, -38.105 }, { 104.555, 111.912, 144.451 }, false, { "Jaeger", "FurledA0" }, false, false },
	{ "BulwarkFar", "FarStone", { 0, 87.575, -0.775 }, { 91.450, 165.850, 275.900 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "BulwarkWreck", "BastionAft", { 6.295, 24.939, 24.290 }, { 100.557, 56.455, 17.207 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "BulwarkWreck", "BastionFore", { -9.063, 26.611, -101.225 }, { 99.518, 66.677, 93.480 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "BulwarkWreck", "FloorAft", { 4.212, 21.344, 76.525 }, { 73.973, 26.063, 133.602 }, false, { "Jaeger", "Carving" }, false, false },
	{ "BulwarkWreck", "FloorFore", { -5.416, 21.619, -85.422 }, { 71.246, 32.280, 110.964 }, false, { "Jaeger", "Carving" }, false, false },
	{ "BulwarkWreck", "FramesFallen", { 119.029, 22.889, 97.650 }, { 114.102, 69.203, 69.444 }, false, { "Jaeger", "Carving" }, false, false },
	{ "BulwarkWreck", "HullTrimFallen", { 131.905, 21.801, 97.650 }, { 28.210, 66.603, 66.960 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "BulwarkWreck", "KeepFallen", { 107.570, 25.996, 97.650 }, { 91.140, 55.999, 56.420 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "BulwarkWreck", "RibsAft", { 6.809, 22.837, 83.736 }, { 89.831, 86.903, 146.427 }, false, { "Jaeger", "Hull" }, false, false },
	{ "BulwarkWreck", "RibsFore", { 18.542, 22.901, -29.277 }, { 147.607, 87.032, 263.244 }, false, { "Jaeger", "Hull" }, false, false },
	{ "BulwarkWreck", "RoofFallen", { 138.260, 21.840, 93.232 }, { 129.580, 45.359, 55.955 }, false, { "JaegerFits", "Fit_CopperSheath" }, false, false },
	{ "BulwarkWreck", "Sand", { 76.559, 4.696, -1.542 }, { 345.052, 11.500, 406.848 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "BulwarkWreck", "Weed", { 48.722, 45.670, 2.400 }, { 207.881, 68.691, 308.328 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "BulwarkWreck", "WreckAft", { 6.938, 23.986, 83.176 }, { 92.860, 86.307, 143.406 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "BulwarkWreck", "WreckFore", { -9.373, 23.629, -93.373 }, { 94.945, 86.869, 131.115 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "Deepmaw", "Belly", { -0.065, 29.956, -25.316 }, { 58.580, 55.170, 301.196 }, false, { "Jaeger", "Bone" }, false, false },
	{ "Deepmaw", "Carving", { 0, 35.839, -1.375 }, { 73.562, 28.921, 201.651 }, false, { "Jaeger", "Carving" }, false, false },
	{ "Deepmaw", "Deck", { 0.065, 30.895, 2.600 }, { 68.068, 22.789, 265.200 }, false, { "Jaeger", "Carving" }, false, false },
	{ "Deepmaw", "Eye", { 0.004, 68.892, -199.791 }, { 19.312, 0.898, 1.205 }, false, { "Ironside", "Plates" }, false, false },
	{ "Deepmaw", "Fin", { -0.008, 71.261, 29.268 }, { 5.330, 130.452, 428.290 }, false, { "Deepmaw", "Fin" }, false, false },
	{ "Deepmaw", "Frames", { 0, 41.470, 9.111 }, { 66.816, 31.849, 172.271 }, false, { "Jaeger", "Carving" }, false, false },
	{ "Deepmaw", "FurledFore0", { 0, 68.634, -27.964 }, { 3.974, 21.435, 32.820 }, false, { "Deepmaw", "Fin" }, false, true },
	{ "Deepmaw", "FurledFore1", { 0, 105.299, -19.270 }, { 2.832, 29.736, 47.926 }, false, { "Deepmaw", "Fin" }, false, true },
	{ "Deepmaw", "FurledJib", { 0, 141.201, -62.483 }, { 8.452, 9.845, 10.863 }, false, { "Deepmaw", "Fin" }, false, true },
	{ "Deepmaw", "FurledWingP1", { -25.938, 54.138, -45.812 }, { 20.314, 67.780, 25.744 }, false, { "Deepmaw", "Fin" }, false, false },
	{ "Deepmaw", "FurledWingP2", { -30.992, 66.092, -10.885 }, { 23.650, 94.091, 32.405 }, false, { "Deepmaw", "Fin" }, false, false },
	{ "Deepmaw", "FurledWingP3", { -32.270, 68.517, 19.430 }, { 25.761, 100.370, 38.889 }, false, { "Deepmaw", "Fin" }, false, false },
	{ "Deepmaw", "FurledWingP4", { -29.712, 59.601, 60.915 }, { 23.141, 81.737, 46.455 }, false, { "Deepmaw", "Fin" }, false, false },
	{ "Deepmaw", "FurledWingS1", { 25.948, 54.328, -45.662 }, { 20.334, 68.159, 26.042 }, false, { "Deepmaw", "Fin" }, false, false },
	{ "Deepmaw", "FurledWingS2", { 31.003, 66.289, -10.740 }, { 23.672, 94.486, 32.695 }, false, { "Deepmaw", "Fin" }, false, false },
	{ "Deepmaw", "FurledWingS3", { 32.280, 68.937, 19.761 }, { 25.784, 101.215, 39.545 }, false, { "Deepmaw", "Fin" }, false, false },
	{ "Deepmaw", "FurledWingS4", { 29.703, 59.212, 60.468 }, { 23.123, 80.960, 45.569 }, false, { "Deepmaw", "Fin" }, false, false },
	{ "Deepmaw", "Glow", { 0, 38.948, 34.924 }, { 31.590, 36.556, 225.095 }, false, { "Jaeger", "Glow" }, false, false },
	{ "Deepmaw", "Hearth", { 0, 22.620, 23.400 }, { 19.500, 6.240, 8.320 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "Deepmaw", "Hide", { 0.0004997, 68.230, 10.442 }, { 155.649, 181.261, 440.188 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "Deepmaw", "Hull", { 0, 23.220, -1.762 }, { 66.482, 82.521, 305.031 }, false, { "Jaeger", "Hull" }, false, false },
	{ "Deepmaw", "HullPaint", { 0, 16.250, -3.380 }, { 58.916, 66.300, 300.040 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "Deepmaw", "HullTrim", { 0, 38.304, -3.937 }, { 53.626, 22.611, 299.025 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "Deepmaw", "Iron", { 0.097, 66.649, 48.177 }, { 64.758, 126.813, 305.290 }, false, { "Jaeger", "Iron" }, false, false },
	{ "Deepmaw", "Lamp", { 0, 87.308, 170.746 }, { 42.556, 64.064, 58.572 }, false, { "Jaeger", "Glow" }, false, false },
	{ "Deepmaw", "MastIronMain", { 0, 92.456, -59.237 }, { 7.870, 109.408, 8.266 }, false, { "Jaeger", "Iron" }, false, true },
	{ "Deepmaw", "MastMain", { 0, 107.229, -58.214 }, { 13.000, 141.803, 12.364 }, false, { "Jaeger", "Hull" }, false, true },
	{ "Deepmaw", "MastSpinesMain", { 0, 130.711, -26.239 }, { 4.310, 118.326, 67.726 }, false, { "Deepmaw", "Hide" }, false, true },
	{ "Deepmaw", "Mouth", { 0, 49.873, -190.360 }, { 26.974, 24.868, 33.394 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "Deepmaw", "NearArm2", { -0.003502, 91.187, 32.078 }, { 167.933, 154.462, 73.212 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "Deepmaw", "NearArm3", { -0.002998, 77.171, 85.074 }, { 152.254, 125.889, 79.815 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "Deepmaw", "Oil", { 0.0435, 27.469, 23.400 }, { 16.709, 0.078, 4.272 }, false, { "Jaeger", "HullPaint" }, false, false },
	{ "Deepmaw", "Roof", { 0, 56.615, 109.200 }, { 35.360, 17.550, 37.960 }, false, { "Jaeger", "Hull" }, false, false },
	{ "Deepmaw", "Rope", { -0.0345, 75.171, -1.629 }, { 109.617, 143.580, 191.757 }, false, { "Jaeger", "Rope" }, false, false },
	{ "Deepmaw", "RopeStay", { -0.054, 102.090, -61.722 }, { 46.534, 144.564, 181.113 }, false, { "Jaeger", "Rope" }, false, false },
	{ "Deepmaw", "SailFore0", { 2.600, 116.530, -27.043 }, { 94.082, 42.159, 5.200 }, { -0.000000, 0.000000, -1.000000, 0.505884, 0.862601, 0.000000, 0.862601, -0.505884, -0.000000 }, { "Deepmaw", "Fin" }, { 0.1, 0.5 }, true },
	{ "Deepmaw", "SailFore1", { 2.600, 155.412, -28.389 }, { 85.222, 39.141, 5.200 }, { -0.000000, 0.000000, -1.000000, 0.505338, 0.862922, 0.000000, 0.862922, -0.505338, -0.000000 }, { "Deepmaw", "Fin" }, { 0.4, 0.8 }, true },
	{ "Deepmaw", "SailJib", { 4.443, 106.420, -98.328 }, { 56.726, 95.446, 8.885 }, { -0.000000, -0.000000, -1.000000, -0.318136, 0.948045, 0.000000, 0.948045, 0.318136, -0.000000 }, { "Deepmaw", "Fin" }, { 0.3, 0.7 }, true },
	{ "Deepmaw", "SailWingP1", { -43.189, 85.502, -40.985 }, { 139.841, 51.930, 21.531 }, { -0.251841, 0.175345, -0.951751, 0.918418, 0.353344, -0.177922, 0.305098, -0.918913, -0.250026 }, { "Deepmaw", "Fin" }, { 0.45, 0.85 }, false },
	{ "Deepmaw", "SailWingP2", { -47.782, 91.223, -1.593 }, { 150.906, 57.002, 18.082 }, { -0.219540, 0.054626, -0.974073, 0.932140, 0.306438, -0.192903, 0.287956, -0.950322, -0.118195 }, { "Deepmaw", "Fin" }, { 0.2, 0.65 }, false },
	{ "Deepmaw", "SailWingP3", { -45.854, 80.786, 45.176 }, { 140.412, 82.375, 15.042 }, { -0.214474, -0.054571, -0.975204, 0.918974, 0.326969, -0.220404, 0.330889, -0.943458, -0.019977 }, { "Deepmaw", "Fin" }, { 0, 0.45 }, false },
	{ "Deepmaw", "SailWingP4", { -37.596, 68.392, 95.942 }, { 121.607, 79.607, 13.906 }, { -0.216030, -0.161231, -0.962983, 0.859211, 0.437078, -0.265930, 0.463775, -0.884854, 0.044109 }, { "Deepmaw", "Fin" }, { 0.7, 1 }, false },
	{ "Deepmaw", "SailWingS1", { 43.262, 86.679, -40.460 }, { 142.409, 51.999, 22.036 }, { 0.250887, -0.175209, -0.952028, 0.917951, 0.355253, 0.176527, 0.307281, -0.918203, 0.249962 }, { "Deepmaw", "Fin" }, { 0.45, 0.85 }, false },
	{ "Deepmaw", "SailWingS2", { 47.906, 91.620, -1.356 }, { 151.860, 57.200, 18.337 }, { 0.218848, -0.054598, -0.974230, 0.931817, 0.307943, 0.192063, 0.289521, -0.949837, 0.118268 }, { "Deepmaw", "Fin" }, { 0.2, 0.65 }, false },
	{ "Deepmaw", "SailWingS3", { 45.968, 81.517, 44.870 }, { 141.723, 81.335, 15.131 }, { 0.213047, 0.054510, -0.975520, 0.918236, 0.329988, 0.218976, 0.333847, -0.942410, 0.020250 }, { "Deepmaw", "Fin" }, { 0, 0.45 }, false },
	{ "Deepmaw", "SailWingS4", { 37.493, 67.882, 95.602 }, { 120.186, 79.450, 13.830 }, { 0.217992, 0.161616, -0.962476, 0.860928, 0.432635, 0.267639, 0.459655, -0.886965, -0.044828 }, { "Deepmaw", "Fin" }, { 0.7, 1 }, false },
	{ "Deepmaw", "Shells", { -0.0975, 7.952, -1.264 }, { 58.113, 15.037, 242.331 }, false, { "Deepmaw", "Shells" }, false, false },
	{ "Deepmaw", "Socket", { 0.064, 36.633, -61.485 }, { 58.268, 65.817, 293.759 }, false, { "Jaeger", "HullPaint" }, false, false },
	{ "Deepmaw", "Stitch", { 0.097, 23.028, -10.088 }, { 64.210, 38.530, 229.940 }, false, { "Jaeger", "Rope" }, false, false },
	{ "Deepmaw", "Stump", { 0, 33.762, -59.760 }, { 7.800, 28.679, 7.879 }, false, { "Jaeger", "Hull" }, false, false },
	{ "Deepmaw", "Teeth", { -0.002998, 94.368, -20.715 }, { 160.304, 118.537, 376.061 }, false, { "Jaeger", "Bone" }, false, false },
	{ "DeepmawFits", "Fit_BogOakKeel", { 0, -16.521, 6.431 }, { 1.866, 7.764, 203.976 }, false, { "Jaeger", "Hull" }, false, false },
	{ "DeepmawFits", "Fit_CopperSheath", { 0, 3.174, 0.6645 }, { 56.920, 35.597, 262.437 }, false, { "JaegerFits", "Fit_CopperSheath" }, false, false },
	{ "DeepmawFits", "Fit_DeepKeel", { 0, -16.521, 6.422 }, { 1.586, 7.298, 203.956 }, false, { "Jaeger", "Hull" }, false, false },
	{ "DeepmawFits", "Fit_DrakeSkull", { -0.059, 35.891, -162.355 }, { 17.782, 28.607, 36.331 }, false, { "Jaeger", "Bone" }, false, false },
	{ "DeepmawFits", "Fit_DrakeSkullDark", { 0, 32.906, -160.963 }, { 9.900, 8.791, 7.945 }, false, { "Jaeger", "Iron" }, false, false },
	{ "DeepmawFits", "Fit_DrownedLantern", { 17.612, 57.032, -115.572 }, { 15.867, 29.453, 14.475 }, false, { "Jaeger", "Bone" }, false, false },
	{ "DeepmawFits", "Fit_DrownedLanternLight", { 21.733, 60.295, -118.914 }, { 5.510, 8.525, 5.652 }, false, { "Jaeger", "Glow" }, false, false },
	{ "DeepmawFits", "Fit_HidePlating", { 0, 18.073, -1.221 }, { 59.980, 49.339, 273.838 }, false, { "Jaeger", "Bone" }, false, false },
	{ "DeepmawFits", "Fit_IronBeak", { 0, 25.755, -140.567 }, { 6.820, 35.661, 21.650 }, false, { "Jaeger", "Iron" }, false, false },
	{ "DeepmawFits", "Fit_IronStrakes", { 0, 20.964, -0.096 }, { 60.518, 33.933, 268.922 }, false, { "Jaeger", "Iron" }, false, false },
	{ "DeepmawFits", "Fit_PaintedEyes", { 0, 21.430, -55.139 }, { 53.838, 6.806, 12.505 }, false, { "Jaeger", "Bone" }, false, false },
	{ "DeepmawFits", "Fit_PaintedEyesDark", { 0, 21.542, -55.239 }, { 53.640, 4.499, 3.792 }, false, { "Jaeger", "Iron" }, false, false },
	{ "DeepmawFits", "Fit_RedLantern", { 17.697, 57.032, -115.431 }, { 16.037, 29.453, 14.193 }, false, { "Jaeger", "Iron" }, false, false },
	{ "DeepmawFits", "Fit_RedLanternLight", { 21.733, 60.295, -118.914 }, { 5.510, 8.525, 5.652 }, false, { "Jaeger", "Glow" }, false, false },
	{ "DeepmawFits", "Fit_SeamLantern", { 17.816, 57.032, -115.807 }, { 16.276, 29.453, 14.944 }, false, { "Jaeger", "Iron" }, false, false },
	{ "DeepmawFits", "Fit_SeamLanternLight", { 21.733, 60.295, -118.914 }, { 5.510, 8.525, 5.652 }, false, { "Jaeger", "Glow" }, false, false },
	{ "DeepmawFits", "Fit_ShodRudder", { 0, -12.513, 93.639 }, { 0.234, 8.904, 59.878 }, false, { "Jaeger", "Iron" }, false, false },
	{ "DeepmawFits", "Fit_WreckBell", { 0, 48.740, -101.920 }, { 28.856, 17.659, 9.080 }, false, { "JaegerFits", "Fit_CopperSheath" }, false, false },
	{ "DeepmawFar", "FarHide", { 0, 84.880, 1.757 }, { 121.142, 146.217, 453.314 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "DeepmawFar", "FarHull", { 0, 16.250, -3.900 }, { 55.934, 66.300, 299.000 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "DeepmawFar", "FarLamp", { 0, 115.700, 197.600 }, { 7.488, 9.360, 7.488 }, false, { "Jaeger", "Glow" }, false, false },
	{ "DeepmawFar", "FarMast", { 0, 99.099, -58.981 }, { 1.300, 158.066, 2.262 }, false, { "Jaeger", "Hull" }, false, false },
	{ "DeepmawFar", "FarSail", { 0.0275, 105.403, 6.497 }, { 114.249, 167.364, 293.794 }, false, { "Deepmaw", "Fin" }, false, false },
	{ "DeepmawFar", "FarWood", { 0, 48.100, 109.200 }, { 31.200, 23.400, 33.800 }, false, { "Jaeger", "Hull" }, false, false },
	{ "DeepmawWreck", "FloorAft", { 3.033, 17.241, 75.132 }, { 46.929, 17.920, 117.733 }, false, { "Jaeger", "Carving" }, false, false },
	{ "DeepmawWreck", "FloorFore", { -3.681, 17.303, -97.444 }, { 40.878, 17.295, 68.706 }, false, { "Jaeger", "Carving" }, false, false },
	{ "DeepmawWreck", "HideAft", { 17.356, 77.580, 186.868 }, { 40.715, 121.239, 109.101 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "DeepmawWreck", "HideFallen", { 124.834, 4.829, -26.650 }, { 197.959, 25.852, 164.525 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "DeepmawWreck", "HideFore", { -6.552, 36.309, -165.257 }, { 72.144, 109.159, 120.175 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "DeepmawWreck", "MouthFore", { -23.775, 60.303, -206.346 }, { 28.268, 28.728, 33.349 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "DeepmawWreck", "NearArm2Fallen", { 125.659, 2.109, -13.863 }, { 147.081, 30.865, 90.140 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "DeepmawWreck", "NearArm3Fallen", { 158.667, 0.019, -56.631 }, { 134.985, 28.220, 64.836 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "DeepmawWreck", "RibsAft", { 2.058, 18.367, 85.388 }, { 56.466, 68.844, 149.084 }, false, { "Jaeger", "Hull" }, false, false },
	{ "DeepmawWreck", "RibsFore", { 15.818, 20.854, -37.912 }, { 94.669, 73.819, 266.980 }, false, { "Jaeger", "Hull" }, false, false },
	{ "DeepmawWreck", "Sand", { 97.554, 3.322, -25.029 }, { 319.594, 8.412, 408.143 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "DeepmawWreck", "SocketFore", { -19.629, 57.171, -185.546 }, { 39.190, 48.465, 76.451 }, false, { "Jaeger", "HullPaint" }, false, false },
	{ "DeepmawWreck", "TeethFallen", { 122.488, -5.191, 41.948 }, { 70.871, 14.309, 17.671 }, false, { "Jaeger", "Bone" }, false, false },
	{ "DeepmawWreck", "TeethFore", { -22.876, 60.479, -211.597 }, { 32.432, 29.464, 26.205 }, false, { "Jaeger", "Bone" }, false, false },
	{ "DeepmawWreck", "Weed", { 66.362, 78.458, 2.705 }, { 212.842, 140.076, 454.828 }, false, { "Jaeger", "Hearth" }, false, false },
	{ "DeepmawWreck", "WreckAft", { 2.351, 20.060, 85.044 }, { 57.881, 69.603, 147.069 }, false, { "Deepmaw", "Hide" }, false, false },
	{ "DeepmawWreck", "WreckFore", { -3.000, 21.235, -98.792 }, { 59.115, 70.887, 142.668 }, false, { "Deepmaw", "Hide" }, false, false },
}
local MODELS = { "Bulwark", "BulwarkFits", "BulwarkFar", "BulwarkWreck", "Deepmaw", "DeepmawFits", "DeepmawFar", "DeepmawWreck" }
-- Unseen ground as the other ten have it. floors: x0, x1, z0, z1, top. ramps: middle x, width, foot z, foot y, head z, head y (where the drawn stairs are). sides: x0, x1, y0, y1, z0, z1.
local WALK = {
	Bulwark = {
		floors = {
			{ -41.6, 41.6, -102.3, 59, 31.5 }, { -34, 34, -136, -102.3, 47 }, { -39.6, 39.6, 59, 141, 50.2 }, { 27.2, 41.2, -93, 58, 44 }, { -41.2, -27.2, -93, 58, 44 },
			{ -23.2, 23.2, 45.1, 74.4, 87.9 }, { 23.2, 33.6, 53, 59, 87.9 }, { -33.6, -23.2, 53, 59, 87.9 }, -- the captain's gallery, and the landing at the head of each stair to it
		},
		ramps = { { 20.8, 10.8, 34.1, 31.5, 58.9, 50.2 }, { 20.2, 9.3, -80.6, 31.5, -102.3, 47 }, { 29.7, 7.7, 96.1, 50.2, 58.9, 87.9 } },
		sides = {
			{ 41.6, 42.4, -20.7, 57, -102.3, 59 }, { 34, 34.8, -20.7, 59, -136, -102.3 }, { 39.6, 40.4, -20.7, 62, 59, 141 }, { 34, 42, -20.7, 57, -102.7, -101.9 }, { 39.6, 42, -20.7, 57, 58.6, 59.4 },
			{ 23.2, 23.6, 87.9, 91, 45.1, 53 },
		},
		across = {
			{ -34, 34, -20.7, 59, -136.8, -136 }, { -39.6, 39.6, -20.7, 62, 141, 141.8 }, { -34, 34, 31.5, 46.2, -103.1, -102.3 }, { -39.6, 39.6, 31.5, 49.4, 59, 59.8 },
			{ -23.2, 23.2, 87.9, 91, 44.7, 45.1 }, { -25.6, 25.6, 50.2, 95, 74.4, 131 }, -- the keep is a wall, not a picture of one
		},
	},
	Deepmaw = {
		floors = { { -28.2, 28.2, -78, 52, 19.9 }, { -17, 17, -130, -78, 32.8 }, { -24, 24, 52, 135, 36.8 } },
		ramps = { { 16.9, 6.5, 36.4, 19.9, 52, 36.8 }, { 14.3, 6.5, -65, 19.9, -78, 32.8 } },
		sides = { { 28.2, 29, -15.9, 32, -78, 52 }, { 17, 17.8, -15.9, 45, -130, -78 }, { 24, 24.8, -15.9, 49, 52, 135 }, { 17, 28.6, -15.9, 32, -78.4, -77.6 }, { 24, 28.6, -15.9, 32, 51.6, 52.4 } },
		across = { { -17, 17, -15.9, 45, -130.8, -130 }, { -24, 24, -15.9, 49, 135, 135.8 }, { -17, 17, 19.9, 32, -78.8, -78 }, { -24, 24, 19.9, 36, 52, 52.8 } },
	},
}
-- Both ships go on sale and into F2 once they are whole.
local SALE = {
	{ "ShipConfig", '"Ironside", "Jaeger" }', '"Ironside", "Jaeger", "Bulwark", "Deepmaw" }' },
	{ "CompanyData", 'hulls = { "Skiff", "Coaster", "BellTender", "StormCutter" }', 'hulls = { "Skiff", "Coaster", "BellTender", "StormCutter", "Bulwark" }' },
	{ "CompanyData", 'hulls = { "Skiff", "Coaster", "BellTender", "Jaeger" }', 'hulls = { "Skiff", "Coaster", "BellTender", "Jaeger", "Deepmaw" }' },
}

local function once(s: string, what: string): boolean
	local at = string.find(s, what, 1, true)
	return at ~= nil and not string.find(s, what, at + 1, true)
end

local function sell(from: number, to: number): { { any } } -- what the scripts will read, every line found before anything is written
	local made, order = {}, {}
	for _, s in SALE do
		local m = Storage.Ships:FindFirstChild(s[1])
		assert(m, "missing script Ships." .. s[1])
		local src = made[m] or m.Source
		if not string.find(src, s[to], 1, true) then
			assert(once(src, s[from]), "the list of ships in " .. s[1] .. " has changed")
			local a, b = string.find(src, s[from], 1, true)
			src = string.sub(src, 1, a - 1) .. s[to] .. string.sub(src, b + 1)
		end
		if not made[m] then
			table.insert(order, m)
		end
		made[m] = src
	end
	local out = {}
	for _, m in order do
		table.insert(out, { m, made[m] })
	end
	return out
end

if MODE == "undo" then
	local scripts = sell(3, 2)
	for _, s in scripts do
		s[1].Source = s[2]
	end
	local gone = 0
	for _, name in MODELS do
		local m = meshes:FindFirstChild(name)
		if m and m:GetAttribute("GreatShips") then
			m:Destroy()
			gone += 1
		end
	end
	print(("[GreatShips] undone: %d models out, neither ship for sale"):format(gone))
	return
end

assert(string.find(Storage.Ships.ShipConfig.Source, "\tDeepmaw = {\n", 1, true), "run 1_install_ship_crews.lua first")
local scripts = sell(2, 3)
local wrong, bring = {}, {}
local function note(text: string, ...)
	table.insert(wrong, text:format(...))
end

-- 1. the imported models: whatever holds the pieces of one file, wherever the importer put it, but not what is in use already
local need: { [string]: { [string]: boolean } } = {}
for _, p in PIECES do
	need[p[1]] = need[p[1]] or {}
	need[p[1]][p[2]] = true
end
for _, name in MODELS do
	if meshes:FindFirstChild(name) then
		note("%s is in ShipMeshes already", name)
	end
	for _, place in { workspace, Backup, Storage } do
		for _, m in place:GetDescendants() do
			if m.Name == name and (m:IsA("Model") or m:IsA("Folder")) and not m:IsDescendantOf(meshes) and not (bring[name] and m:IsDescendantOf(bring[name])) and m:FindFirstChildWhichIsA("MeshPart", true) then
				if bring[name] then
					note("%s was imported twice: delete one", name)
				end
				bring[name] = m
			end
		end
	end
	if not bring[name] then
		note("%s.glb is not imported", name)
	end
end

-- 2. every piece there once, in its right size, and turned the way the importer turns them all
local found: { [string]: { [string]: MeshPart } }, facing = {}, {}
for name, m in bring do
	found[name] = {}
	for _, p in m:GetDescendants() do
		if p:IsA("MeshPart") then
			if not need[name][p.Name] then
				note("%s holds an unknown piece %s", name, p.Name)
			elseif found[name][p.Name] then
				note("%s holds %s twice", name, p.Name)
			end
			found[name][p.Name] = p
			local r = p.CFrame.Rotation
			facing[name] = facing[name] or r
			if (r.LookVector - facing[name].LookVector).Magnitude > 0.01 or (r.UpVector - Vector3.yAxis).Magnitude > 0.01 or math.abs(math.abs(r.LookVector.Z) - 1) > 0.01 then
				note("%s.%s lies turned: import again with the up and front axes untouched", name, p.Name)
			end
		end
	end
end
for _, p in PIECES do
	local part = found[p[1]] and found[p[1]][p[2]]
	if found[p[1]] and not part then
		note("%s lacks %s", p[1], p[2])
	elseif part then
		local want = Vector3.new(p[4][1], p[4][2], p[4][3])
		local off = part.Size - want
		if math.max(math.abs(off.X), math.abs(off.Y), math.abs(off.Z)) > 0.1 then
			note("%s.%s measures %s instead of %s: import in studs, scale 1", p[1], p[2], tostring(part.Size), tostring(want))
		end
	end
	local from = found[p[6][1]] and found[p[6][1]][p[6][2]] or meshes:FindFirstChild(p[6][1]) and meshes[p[6][1]]:FindFirstChild(p[6][2])
	if bring[p[1]] and not (from and (from.TextureID ~= "" or from:FindFirstChildWhichIsA("SurfaceAppearance"))) then
		note("no picture for %s.%s at %s.%s", p[1], p[2], p[6][1], p[6][2])
	end
end
if #wrong > 0 then
	for i = 1, math.min(#wrong, 25) do
		warn("[GreatShips] " .. wrong[i])
	end
	error(("[GreatShips] %d things are not right, nothing was changed"):format(#wrong), 0)
end
print(("[GreatShips] all %d pieces there, sizes right, pictures found"):format(#PIECES))
if MODE ~= "build" then
	return
end

-- 3. both ships
local THIN = { "Fin", "Furled", "Hide", "HullPaint", "FarHull", "Spines", "Mouth", "NearArm", "Sail", "WreckAft", "WreckFore" } -- the Deepmaw's hide, one sheet thick and seen from both sides
local made: { [string]: Model } = {}
local byHand = 0
for _, name in MODELS do
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("GreatShips", true)
	made[name] = m
end
for _, p in PIECES do
	local part, from = found[p[1]][p[2]]:Clone(), found[p[6][1]] and found[p[6][1]][p[6][2]] or meshes[p[6][1]][p[6][2]]
	local c, t = p[3], p[5] or { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Size = Vector3.new(p[4][1], p[4][2], p[4][3])
	part.CFrame = CFrame.new(c[1], c[2], c[3], t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8], t[9]) * facing[p[1]]
	part.TextureID = from.TextureID
	local skin = from:FindFirstChildWhichIsA("SurfaceAppearance")
	if skin and not part:FindFirstChildWhichIsA("SurfaceAppearance") then
		skin:Clone().Parent = part
	end
	local thin = string.find(p[2], "^Sail") ~= nil
	for _, w in string.find(p[1], "^Deepmaw") and THIN or {} do
		thin = thin or string.find(p[2], w, 1, true) ~= nil
	end
	if thin and not pcall(function()
		part.DoubleSided = true
	end) then
		byHand += 1
	end
	if p[7] then
		part:SetAttribute("OpensFrom", p[7][1])
		part:SetAttribute("OpensTo", p[7][2])
	end
	if p[8] then
		part:SetAttribute("Falls", true)
	end
	part.Parent = made[p[1]]
end
for hull, w in WALK do
	local function put(class: string, name: string, size: Vector3, cf: CFrame, ground: boolean)
		local b = Instance.new(class)
		b.Name, b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch = name, true, true, ground, false
		b.Transparency, b.CastShadow, b.Material = 1, false, Enum.Material.Wood
		b.Size, b.CFrame = size, cf
		b:SetAttribute("Walk", true)
		b.Parent = made[hull]
	end
	local function box(q: { number })
		put("Part", "WalkSide", Vector3.new(q[2] - q[1], q[4] - q[3], q[6] - q[5]), CFrame.new((q[1] + q[2]) / 2, (q[3] + q[4]) / 2, (q[5] + q[6]) / 2), false)
	end
	for _, f in w.floors do
		put("Part", "WalkFloor", Vector3.new(f[2] - f[1], 0.8, f[4] - f[3]), CFrame.new((f[1] + f[2]) / 2, f[5] - 0.4, (f[3] + f[4]) / 2), true)
	end
	for side = -1, 1, 2 do
		for _, r in w.ramps do -- a wedge is high at its +Z end
			put("WedgePart", "WalkRamp", Vector3.new(r[2], r[6] - r[4], math.abs(r[5] - r[3])), CFrame.new(side * r[1], (r[4] + r[6]) / 2, (r[3] + r[5]) / 2) * CFrame.Angles(0, r[5] > r[3] and 0 or math.pi, 0), true)
		end
		for _, q in w.sides do
			box(side > 0 and q or { -q[2], -q[1], q[3], q[4], q[5], q[6] })
		end
	end
	for _, q in w.across do
		box(q)
	end
end
for _, name in MODELS do
	made[name].Parent = meshes
	bring[name]:Destroy() -- the importer's copy
end
for _, s in scripts do
	s[1].Source = s[2]
end
print("[GreatShips] done: the Sovereign's bulwark and the Deepmaw are in ShipMeshes, for sale and in F2")
if byHand > 0 then
	warn(("[GreatShips] DoubleSided could not be set by script on %d sheets of hide: select them and tick it in Properties"):format(byHand))
end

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
	Below_Core1 = {
		{ "core-hall.Arm0_00", "holder", -4230.86, 721.38, 1622.64, 1253.81, 890.44, 1352.25, 3 },
		{ "core-hall.Arm0_01", "holder", -3409.03, 120.367, 616.25, 1168.74, 1209.7, 1363.51, 3 },
		{ "core-hall.Arm0_02", "holder", -2521.25, -571.465, -318.192, 1363.97, 1011.38, 1268.73, 3 },
		{ "core-hall.Arm0_05", "holder", 1212.58, -383.401, -1237.96, 859.722, 744.909, 840.675, 3 },
		{ "core-hall.Arm0_05", "holder_hot", 1213.15, -263.867, -1045.9, 1062.66, 993.974, 1182.67, 3 },
		{ "core-hall.Arm0_06", "holder", 1661.4, 525.188, 244.195, 367.107, 641.116, 1124.66, 3 },
		{ "core-hall.Arm0_06", "holder_hot", 1611.43, 416.079, 95.905, 435.723, 860.835, 1417.88, 3 },
		{ "core-hall.Arm0_07", "holder", 1223.15, 832.063, 1026.79, 650.634, 275.032, 607.108, 3 },
		{ "core-hall.Arm0_07", "holder_hot", 862.749, 811.708, 1109.03, 1311.13, 316.942, 844.655, 3 },
		{ "core-hall.Arm0_08", "holder_hot", -465.186, 627.9, 1420.83, 1405.57, 518.453, 300.962, 3 },
		{ "core-hall.Arm0_09", "holder_hot", -1200.08, 370.688, 1269.51, 131.829, 109.511, 108.744, 3 },
		{ "core-hall.Arm1_00", "holder", 4148.18, 690.42, 1854.31, 1263.01, 1053.54, 1436.1, 3 },
		{ "core-hall.Arm1_01", "holder", 3407.11, 85.544, 791.476, 1191.83, 1221.78, 1494.88, 3 },
		{ "core-hall.Arm1_02", "holder", 2564.48, -484.419, -266.214, 1377.85, 947.331, 1399.08, 3 },
		{ "core-hall.Arm1_04", "holder", 37.519, -657.469, -1664.92, 1598.46, 600.504, 481.184, 3 },
		{ "core-hall.Arm1_04", "holder_hot", 15.641, -614.632, -1562.69, 1530, 661.13, 501.929, 3 },
		{ "core-hall.Arm1_05", "holder", -1234.68, -206.097, -1160.85, 1075.71, 834.235, 1088.72, 3 },
		{ "core-hall.Arm1_05", "holder_hot", -1175.22, -195.41, -1107.71, 1171.85, 868.363, 1138.38, 3 },
		{ "core-hall.Arm1_06", "holder", -1747.19, 353.294, 44.401, 352.837, 679.487, 1456.22, 3 },
		{ "core-hall.Arm1_06", "holder_hot", -1658.4, 340.352, 42.791, 393.561, 712.229, 1435.59, 3 },
		{ "core-hall.Arm1_07", "holder", -1396.96, 644.857, 956.127, 415.129, 224.403, 437.711, 3 },
		{ "core-hall.Arm1_07", "holder_hot", -950.401, 642.299, 1127.58, 1273.56, 289.832, 923.6, 3 },
		{ "core-hall.Arm1_08", "holder_hot", 142.808, 601.564, 1585.58, 981.75, 259.606, 198.514, 3 },
		{ "core-hall.Arm2_00", "holder", -174.65, 1113.08, -4598.43, 900.975, 1210.09, 1324.34, 3 },
		{ "core-hall.Arm2_01", "holder", 288.872, 177.888, -3599.96, 867.343, 1317.26, 1277.43, 3 },
		{ "core-hall.Arm2_02", "holder", 685.97, -758.891, -2531.2, 701.266, 1140.44, 1383.36, 3 },
		{ "core-hall.Arm2_05", "holder_hot", 537.935, -539.06, 1325.3, 911.011, 1171.61, 927.592, 3 },
		{ "core-hall.Arm2_06", "holder_hot", -250.058, 489.324, 1472.84, 962.769, 1112.98, 691.704, 3 },
		{ "core-hall.Arm2_07", "holder_hot", -838.223, 1134.42, 485.191, 437.225, 388.856, 1421.17, 3 },
		{ "core-hall.Arm2_08", "holder_hot", -1029.52, 1280.2, -312.531, 64.265, 66.163, 182.818, 3 },
		{ "core-hall.Arm3_00", "holder", -3678.84, 1098.3, -2802.27, 911.894, 1169.55, 1263.64, 3 },
		{ "core-hall.Arm3_01", "holder", -3096.42, 144.702, -1870.26, 909.023, 1279.17, 1192.18, 3 },
		{ "core-hall.Arm3_02", "holder", -2390.55, -840.287, -1011.72, 1076.48, 1170.34, 1093.57, 3 },
		{ "core-hall.Arm3_05", "holder", 1290.21, -264.625, 1275.99, 80.204, 155.555, 50.123, 3 },
		{ "core-hall.Arm3_05", "holder_hot", 831.386, -664.803, 1190.49, 1099.08, 1201.46, 360.185, 3 },
		{ "core-hall.Arm3_06", "holder", 1423.08, 85.32, 1126.93, 110.461, 345.668, 184.65, 3 },
		{ "core-hall.Arm3_06", "holder_hot", 1351.49, 470, 765.493, 298.055, 1221.53, 959.197, 3 },
		{ "core-hall.Arm3_07", "holder_hot", 1019.45, 1236.95, -10.13, 532.926, 457.574, 723.911, 3 },
		{ "core-hall.Arm4_00", "holder", 4348.76, 586.691, -1253.94, 1192.16, 520.637, 1183.05, 3 },
		{ "core-hall.Arm4_01", "holder", 3351.14, 586.923, -212.979, 1194.9, 498.268, 1248.09, 3 },
		{ "core-hall.Arm4_02", "holder", 2226.86, 812.953, 696.964, 1389.4, 506.144, 954.345, 3 },
		{ "core-hall.Arm4_03", "holder", 892.094, 925.933, 1274.54, 1459.56, 301.043, 648.754, 3 },
		{ "core-hall.Arm4_03", "holder_hot", 666.769, 908.359, 1347.98, 1039.88, 299.696, 510.07, 3 },
		{ "core-hall.Arm4_04", "holder", -549.276, 689.584, 1447.37, 1460.86, 587.311, 397.343, 3 },
		{ "core-hall.Arm4_04", "holder_hot", -519.696, 695.63, 1432.61, 1426.79, 604.548, 428.816, 3 },
		{ "core-hall.Arm4_05", "holder", -1514.14, 162.563, 826.25, 648.598, 837.607, 1125.59, 3 },
		{ "core-hall.Arm4_05", "holder_hot", -1495.5, 129.849, 752.009, 674.927, 895.717, 1179.45, 3 },
		{ "core-hall.Arm4_06", "holder", -1812.78, -302.049, 71.721, 23.571, 80.952, 94.177, 3 },
		{ "core-hall.Arm4_06", "holder_hot", -1497.83, -526.208, -408.6, 663.802, 707.84, 1301.12, 3 },
		{ "core-hall.Arm5_00", "holder", 2279.56, 809.969, 3913.75, 568.727, 630.53, 1468.02, 3 },
		{ "core-hall.Arm5_01", "holder", 2241.58, 888.686, 2440.45, 535.824, 723.371, 1542.38, 3 },
		{ "core-hall.Arm5_02", "holder", 1972.1, 1175.95, 1036.98, 903.94, 752.862, 1534.68, 3 },
		{ "core-hall.Arm5_03", "holder", 1395.1, 1335.75, -294.965, 1042.28, 473.676, 1498.28, 3 },
		{ "core-hall.Arm5_03", "holder_hot", 1156.06, 1251.08, -454.375, 618.416, 354.382, 1034.53, 3 },
		{ "core-hall.Arm5_04", "holder", 549.202, 1066.46, -1433.41, 1312.34, 852.334, 1153.39, 3 },
		{ "core-hall.Arm5_04", "holder_hot", 536.778, 1086.36, -1254.24, 1160.73, 658.368, 852.263, 3 },
		{ "core-hall.Arm5_05", "holder", -496.642, 313.443, -1774.83, 1254.71, 1264.14, 552.296, 3 },
		{ "core-hall.Arm5_05", "holder_hot", -538.611, 253.782, -1639.25, 1056.21, 1090.32, 364.972, 3 },
		{ "core-hall.Arm5_06", "holder", -1254.15, -643.403, -1085.01, 725.923, 1094.94, 1216.7, 3 },
		{ "core-hall.Arm5_06", "holder_hot", -1201.33, -585.692, -1022.1, 640.358, 967.387, 1089.91, 3 },
		{ "core-hall.Crust00", "flow", 1315.82, 13.381, -446.241, 472.455, 967.537, 892.483, 3 },
		{ "core-hall.Crust01", "flow", 824.164, 14.079, -1138.51, 808.466, 960.345, 708.287, 3 },
		{ "core-hall.Crust02", "flow", 2.612, 24.357, -1433.59, 964.76, 939.79, 318.322, 3 },
		{ "core-hall.Crust03", "flow", -831.822, 19, -1129.47, 832.599, 952.194, 694.211, 3 },
		{ "core-hall.Crust04", "flow", -1330.53, 12.837, -453.407, 507.409, 940.839, 906.814, 3 },
		{ "core-hall.Crust05", "flow", -1336.83, 6.507, 447.657, 494.809, 930.19, 895.314, 3 },
		{ "core-hall.Crust06", "flow", -822.931, 12.793, 1120.24, 818.727, 942.762, 657.444, 3 },
		{ "core-hall.Crust07", "flow", 4.798, 18.534, 1397.08, 951.188, 946.201, 248.502, 3 },
		{ "core-hall.Crust08", "flow", 838.968, 6.43, 1145.98, 826.1, 960.557, 665.022, 3 },
		{ "core-hall.Crust09", "flow", 1333.92, 12.035, 454.822, 428.547, 971.767, 909.644, 3 },
		{ "core-hall.Crust10", "flow", 1125.25, 787.75, -427.981, 737.81, 695.104, 855.962, 3 },
		{ "core-hall.Crust11", "flow", 744.565, 808.448, -983.988, 867.13, 736.5, 868.939, 3 },
		{ "core-hall.Crust12", "flow", 31.061, 805.144, -1177.8, 859.647, 729.891, 575.802, 3 },
		{ "core-hall.Crust13", "flow", -738.166, 777.991, -920.537, 897.429, 675.585, 664.721, 3 },
		{ "core-hall.Crust14", "flow", -1122.2, 781.655, -467.237, 625.283, 682.914, 790.165, 3 },
		{ "core-hall.Crust15", "flow", -1036.19, 739.025, 403.816, 444.676, 597.653, 642.658, 3 },
		{ "core-hall.Crust16", "flow", -708.06, 794.245, 977.734, 821.353, 708.094, 772.866, 3 },
		{ "core-hall.Crust17", "flow", 5.303, 812.779, 1172.16, 897.095, 745.161, 543.289, 3 },
		{ "core-hall.Crust18", "flow", 694.781, 797.171, 981.694, 786.725, 713.946, 830.226, 3 },
		{ "core-hall.Crust19", "flow", 1152.67, 803.233, 395.291, 631.446, 726.07, 790.582, 3 },
		{ "core-hall.Crust20", "flow", 520.724, 1286.14, -194.042, 934.868, 488.194, 388.083, 3 },
		{ "core-hall.Crust21", "flow", 413.233, 1286.22, -518.099, 785.28, 488.369, 958.763, 3 },
		{ "core-hall.Crust22", "flow", 7.521, 1285.48, -552.992, 633.16, 486.881, 979.231, 3 },
		{ "core-hall.Crust23", "flow", -193.09, 1279.24, -511.155, 339.954, 474.396, 880.06, 3 },
		{ "core-hall.Crust24", "flow", -532.15, 1282.59, -127.621, 924.581, 481.092, 255.242, 3 },
		{ "core-hall.Crust25", "flow", -473.86, 1309.73, 272.106, 835.186, 430.088, 544.211, 3 },
		{ "core-hall.Crust26", "flow", -385.542, 1282.75, 479.901, 727.002, 481.415, 878.045, 3 },
		{ "core-hall.Crust27", "flow", -17.567, 1285.32, 561.093, 562.018, 486.571, 995.853, 3 },
		{ "core-hall.Crust28", "flow", 428.734, 1286.31, 436.779, 816.42, 488.549, 769.061, 3 },
		{ "core-hall.Crust29", "flow", 561.061, 1284.51, 304.038, 869.479, 484.949, 608.075, 3 },
		{ "core-hall.Heat0", "core_fire", 689.684, 486.091, -405.354, 1379.15, 1787.82, 810.708, 0 },
		{ "core-hall.Heat1", "core_fire", 557.943, 486.091, -655.916, 1115.8, 1787.82, 1311.68, 0 },
		{ "core-hall.Heat2", "core_fire", 0, 486.091, -689.693, 852.429, 1787.82, 1379.13, 0 },
		{ "core-hall.Heat3", "core_fire", -557.943, 486.091, -655.916, 1115.8, 1787.82, 1311.68, 0 },
		{ "core-hall.Heat4", "core_fire", -689.684, 486.091, -405.354, 1379.15, 1787.82, 810.708, 0 },
		{ "core-hall.Heat5", "core_fire", -689.684, 486.091, 405.354, 1379.15, 1787.82, 810.708, 0 },
		{ "core-hall.Heat6", "core_fire", -557.943, 486.091, 655.916, 1115.8, 1787.82, 1311.68, 0 },
		{ "core-hall.Heat7", "core_fire", 0, 486.091, 689.693, 852.429, 1787.82, 1379.13, 0 },
		{ "core-hall.Heat8", "core_fire", 557.943, 486.091, 655.916, 1115.8, 1787.82, 1311.68, 0 },
		{ "core-hall.Heat9", "core_fire", 689.684, 486.091, 405.354, 1379.15, 1787.82, 810.708, 0 },
		{ "Brow0p0", "holder", -672.812, 1517.19, -1459.1, 511.032, 486.635, 628.199, 0 },
		{ "Brow0p1", "holder", -651.967, 1030.56, -1859.84, 507.072, 486.635, 476.562, 0 },
		{ "Brow0p2", "holder", -296.956, 1030.56, -1383.28, 318.398, 486.635, 476.562, 0 },
		{ "Brow0p3", "holder", -615.354, 1085.15, -1419.37, 318.398, 377.444, 404.38, 0 },
	},
	Below_Core2 = {
		{ "Brow0p4", "holder", -587.263, 543.923, -1990.4, 610.667, 486.635, 545.801, 0 },
		{ "Brow0p5", "holder", -398.957, 57.288, -1886.64, 329.333, 486.635, 338.28, 0 },
		{ "Brow0p6", "holder", -728.29, 57.288, -2152.32, 329.333, 486.635, 275.349, 0 },
		{ "Brow0p7", "holder", -221.011, 543.923, -1431.25, 519.095, 486.635, 572.5, 0 },
		{ "Brow0p8", "holder", -109.503, 57.288, -1431.25, 344.853, 486.635, 572.5, 0 },
		{ "Brow0p9", "holder", -626.177, 1714.36, -858.75, 583.886, 528.184, 572.5, 0 },
		{ "Brow0p10", "holder", -102.089, 1130.88, -858.75, 323.602, 417.575, 572.5, 0 },
		{ "Brow0p11", "holder", -425.691, 1232.28, -858.75, 323.602, 435.976, 572.5, 0 },
		{ "Brow0p12", "holder", -593.323, 1753.17, -286.25, 619.386, 554.058, 572.5, 0 },
		{ "Brow0p13", "holder", -145.654, 1199.12, -286.25, 410.403, 554.058, 572.5, 0 },
		{ "Brow0p14", "holder", -28.889, 645.058, -858.75, 367.557, 554.058, 572.5, 0 },
		{ "Brow0p15", "holder", 134.148, 91, -858.75, 206.666, 554.058, 572.5, 0 },
		{ "Brow0p16", "holder", 121.653, 645.058, -286.25, 220.89, 554.058, 572.5, 0 },
		{ "Brow0p17", "holder", 238.074, 91, -286.25, 217.67, 554.058, 572.5, 0 },
		{ "Brow0p18", "holder", -411.373, -423.393, -1875.58, 333.967, 474.727, 339.538, 0 },
		{ "Brow0p19", "holder", -745.34, -423.393, -2073.69, 333.967, 474.727, 401.454, 0 },
		{ "Brow0p20", "holder", -664.911, -898.12, -1923.47, 533.162, 474.727, 435.329, 0 },
		{ "Brow0p21", "holder", -170.429, -423.393, -1421.51, 455.804, 474.727, 568.603, 0 },
		{ "Brow0p22", "holder", -222.211, -898.12, -1421.51, 382.158, 474.727, 568.603, 0 },
		{ "Brow0p23", "holder", -604.369, -915.709, -1471.36, 382.158, 439.55, 468.911, 0 },
		{ "Brow0p24", "holder", -757.055, -1286.26, -1655.38, 333.631, 301.556, 345.448, 0 },
		{ "Brow0p25", "holder", -635.459, -1372.85, -1309.93, 520.229, 474.727, 345.448, 0 },
		{ "Brow0p26", "holder", 37.387, -463.058, -852.905, 328.664, 554.058, 568.603, 0 },
		{ "Brow0p27", "holder", -243.392, -1017.12, -852.905, 563.545, 554.058, 568.603, 0 },
		{ "Brow0p28", "holder", 175.463, -463.058, -284.302, 278.46, 554.058, 568.603, 0 },
		{ "Brow0p29", "holder", -117.776, -1017.12, -284.302, 379.469, 554.058, 568.603, 0 },
		{ "Brow0p30", "holder", -600.809, -1544.97, -852.905, 586.596, 501.655, 568.603, 0 },
		{ "Brow0p31", "holder", -398.697, -1455.15, -284.302, 326.591, 322.008, 568.603, 0 },
		{ "Brow0p32", "holder", -725.288, -1696.98, -284.302, 326.591, 302.441, 568.603, 0 },
		{ "Brow0p33", "holder", -591.548, 1753.17, 286.25, 615.837, 554.058, 572.5, 0 },
		{ "Brow0p34", "holder", -165.554, 1199.12, 286.25, 409.279, 554.058, 572.5, 0 },
		{ "Brow0p35", "holder", -621.273, 1708.55, 858.75, 547.146, 524.308, 572.5, 0 },
		{ "Brow0p36", "holder", -266.111, 1184.24, 858.75, 581.763, 524.308, 572.5, 0 },
		{ "Brow0p37", "holder", 128.434, 645.058, 286.25, 207.328, 554.058, 572.5, 0 },
		{ "Brow0p38", "holder", 244.284, 91, 286.25, 197.402, 554.058, 572.5, 0 },
		{ "Brow0p39", "holder", -22.126, 645.058, 858.75, 342.315, 554.058, 572.5, 0 },
		{ "Brow0p40", "holder", 134.011, 91, 858.75, 216.692, 554.058, 572.5, 0 },
		{ "Brow0p41", "holder", -659.56, 1519.24, 1308.85, 515.547, 487.219, 327.704, 0 },
		{ "Brow0p42", "holder", -772.343, 1427.53, 1636.56, 293.326, 303.8, 327.704, 0 },
		{ "Brow0p43", "holder", -271.307, 1032.02, 1386.77, 321.918, 487.219, 483.542, 0 },
		{ "Brow0p44", "holder", -593.225, 1081.11, 1425.86, 321.918, 389.043, 405.368, 0 },
		{ "Brow0p45", "holder", -648.527, 1032.02, 1870.31, 530.011, 487.219, 483.542, 0 },
		{ "Brow0p46", "holder", -195.012, 544.799, 1431.25, 500.359, 487.219, 572.5, 0 },
		{ "Brow0p47", "holder", -109.606, 57.58, 1431.25, 328.628, 487.219, 572.5, 0 },
		{ "Brow0p48", "holder", -434.681, 544.799, 1877.8, 321.521, 487.219, 320.603, 0 },
		{ "Brow0p49", "holder", -756.202, 544.799, 2059.54, 321.521, 487.219, 414.034, 0 },
		{ "Brow0p50", "holder", -404.061, 57.58, 1884.68, 336.606, 487.219, 334.353, 0 },
		{ "Brow0p51", "holder", -740.668, 57.58, 2155.64, 336.606, 487.219, 268.714, 0 },
		{ "Brow0p52", "holder", 158.337, -463.058, 284.204, 262.432, 554.058, 568.408, 0 },
		{ "Brow0p53", "holder", -126.575, -1017.12, 284.204, 361.857, 554.058, 568.408, 0 },
		{ "Brow0p54", "holder", 48.893, -463.058, 852.613, 341.065, 554.058, 568.408, 0 },
		{ "Brow0p55", "holder", -242.201, -1017.12, 852.613, 576.444, 554.058, 568.408, 0 },
		{ "Brow0p56", "holder", -404.587, -1459.51, 284.204, 338.37, 330.721, 568.408, 0 },
		{ "Brow0p57", "holder", -742.957, -1702.77, 284.204, 338.37, 290.87, 568.408, 0 },
		{ "Brow0p58", "holder", -617.442, -1548.8, 852.613, 619.877, 509.299, 568.408, 0 },
		{ "Brow0p59", "holder", -177.854, -423.136, 1421.02, 472.41, 474.213, 568.408, 0 },
		{ "Brow0p60", "holder", -245.433, -897.349, 1421.02, 379.021, 474.213, 568.408, 0 },
		{ "Brow0p61", "holder", -624.454, -913.885, 1469.9, 379.021, 441.14, 470.658, 0 },
		{ "Brow0p62", "holder", -408.904, -423.136, 1870.52, 319.355, 474.213, 330.597, 0 },
		{ "Brow0p63", "holder", -728.258, -423.136, 2064.16, 319.355, 474.213, 418.941, 0 },
		{ "Brow0p64", "holder", -660.217, -897.349, 1915.48, 492.316, 474.213, 420.516, 0 },
		{ "Brow0p65", "holder", -653.516, -1371.56, 1302.18, 533.772, 474.213, 330.719, 0 },
		{ "Brow0p66", "holder", -764.712, -1274.36, 1632.89, 282.242, 279.801, 330.719, 0 },
		{ "Brow1p0", "holder", -610.179, 1394.27, -1596.56, 626.329, 684.609, 760.692, 0 },
		{ "Brow1p1", "holder", -453.752, 1526.95, -835.867, 912.917, 949.967, 760.692, 0 },
		{ "Brow1p2", "holder", -444.032, 576.984, -1825.8, 934.189, 949.967, 913.521, 0 },
		{ "Brow1p3", "holder", -70.156, 576.984, -912.282, 583.514, 949.967, 913.521, 0 },
		{ "Brow1p4", "holder", -431.584, 1567.37, 1.239, 937.041, 976.915, 913.521, 0 },
		{ "Brow1p5", "holder", 151.351, 590.457, 1.239, 415.35, 976.915, 913.521, 0 },
		{ "Brow1p6", "holder", -439.82, -378.567, -1832, 929.093, 961.135, 916, 0 },
		{ "Brow1p7", "holder", -33.912, -378.567, -916, 577.768, 961.135, 916, 0 },
		{ "Brow1p8", "holder", -591.812, -1204.49, -1624.18, 675.413, 690.714, 777.456, 0 },
		{ "Brow1p9", "holder", -439.047, -1339.7, -846.728, 928.038, 961.135, 777.456, 0 },
		{ "Brow1p10", "holder", 182.382, -386.458, -0, 344.765, 976.915, 916, 0 },
		{ "Brow1p11", "holder", -421.539, -1363.37, -0, 938.969, 976.915, 916, 0 },
		{ "Brow1p12", "holder", -477.924, 1541.79, 829.174, 866.15, 955.44, 742.348, 0 },
		{ "Brow1p13", "holder", -610.42, 1401.23, 1571.52, 622.476, 674.32, 742.348, 0 },
		{ "Brow1p14", "holder", -68.9, 586.348, 913.765, 643.589, 955.44, 911.531, 0 },
		{ "Brow1p15", "holder", -437.892, 586.348, 1825.3, 967.44, 955.44, 911.531, 0 },
		{ "Brow1p16", "holder", -26.929, -369.092, 916, 555.26, 955.44, 916, 0 },
		{ "Brow1p17", "holder", -434.136, -369.092, 1832, 927.388, 955.44, 916, 0 },
		{ "Brow1p18", "holder", -434.821, -1324.53, 854.818, 987.515, 955.44, 793.636, 0 },
		{ "Brow1p19", "holder", -583.954, -1196.81, 1648.45, 689.111, 699.992, 793.636, 0 },
		{ "Brow2p0", "holder", -432.052, 1279.24, -1461.41, 968.589, 1231.38, 1396.16, 0 },
		{ "Brow2p1", "holder", -359.049, 47.859, -1526.67, 1142.25, 1231.38, 1526.67, 0 },
		{ "Brow2p2", "holder", -413.63, 1384.66, -0, 1032.08, 1301.66, 1526.67, 0 },
		{ "Brow2p3", "holder", 181.929, 83, -0, 335.803, 1301.66, 1526.67, 0 },
		{ "Brow2p4", "holder", -424.766, -1174.99, -1445.33, 994.696, 1214.32, 1472.44, 0 },
		{ "Brow2p5", "holder", -376.73, -1218.66, 27.112, 1093.62, 1301.66, 1472.44, 0 },
		{ "Brow2p6", "holder", -429.892, 1312.22, 1453.77, 945.354, 1220.74, 1380.87, 0 },
		{ "Brow2p7", "holder", -360.792, 91.489, 1526.67, 1123.4, 1220.74, 1526.67, 0 },
		{ "Brow2p8", "holder", -422.11, -1129.25, 1481.82, 978.524, 1220.74, 1436.97, 0 },
		{ "CometNeedle", "basalt", 3.851, 70, 0.295, 71.797, 240, 35.012, 0 },
		{ "Cup", "hide", 0, -1, -0, 132, 50, 128.69, 0 },
		{ "Eye0", "palette2", 244.207, -14.593, -0, 37.826, 28.781, 267.168, 0 },
		{ "Eye0", "eyeglint", 253.905, -2.044, -75.628, 11.674, 17.374, 39.195, 0 },
		{ "Eye0", "oldeye", 139.137, 0, -0, 241.491, 518.697, 518.697, 0 },
		{ "Eye1", "palette2", 244.494, -9.88, -8.096, 36.8, 67.652, 238.832, 0 },
		{ "Eye1", "eyeglint", 257.553, 8.176, 61.32, 9.43, 17.374, 39.195, 0 },
		{ "Eye1", "oldeye", 139.137, 0, -0, 241.491, 518.697, 518.697, 0 },
		{ "Eye2", "palette2", 253.553, -15.61, 10.484, 18.944, 75.669, 169.288, 0 },
		{ "Eye2", "eyeglint", 256.201, -6.132, -67.452, 10.319, 17.374, 39.195, 0 },
		{ "Eye2", "oldeye", 139.137, 0, -0, 241.491, 518.697, 518.697, 0 },
		{ "Shard", "basalt", -13.745, 240, 13.004, 545.692, 800, 407.656, 2 },
	},
}
local SURFACES = { "core_fire", "holder", "holder_hot", "oldeye"
}
local BOTH = { ["CometNeedle"] = true, ["Cup"] = true, ["Shard"] = true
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

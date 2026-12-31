-- Elysium: files the imported leviathan meshes (built by roblox/leviathans/model/lowpoly/build_bodies.py).
-- Run in Edit mode after importing the Lev_*.fbx files. Takes them out of Workspace into ReplicatedStorage.LeviathanMeshes. A leviathan that is not whole is named and stays out. Safe to run again.
local ROWS = { -- file, leviathan, piece, detail, size in studs, bones, colour of what shines
	{ "Lev_Lotan_Body1", "Lotan", "Body1", "Near", { 1273.16, 710.93, 1161.94 }, 31 },
	{ "Lev_Lotan_Body1Mid", "Lotan", "Body1", "Mid", { 1270.01, 711.39, 1161.14 }, 31 },
	{ "Lev_Lotan_Body1Far", "Lotan", "Body1", "Far", { 1286, 702.71, 1138.19 }, 31 },
	{ "Lev_Lotan_Body2", "Lotan", "Body2", "Near", { 1148.75, 622.03, 1125.6 }, 45 },
	{ "Lev_Lotan_Body2Mid", "Lotan", "Body2", "Mid", { 1146.21, 620.06, 1124.08 }, 45 },
	{ "Lev_Lotan_Body2Far", "Lotan", "Body2", "Far", { 1163.04, 620.44, 1124.17 }, 45 },
	{ "Lev_Lotan_Body3", "Lotan", "Body3", "Near", { 764.74, 458.69, 1407.33 }, 43 },
	{ "Lev_Lotan_Body3Mid", "Lotan", "Body3", "Mid", { 760.91, 458.82, 1405.74 }, 43 },
	{ "Lev_Lotan_Body3Far", "Lotan", "Body3", "Far", { 771, 447.36, 1426.96 }, 43 },
	{ "Lev_Lotan_Body4", "Lotan", "Body4", "Near", { 368.59, 425.1, 1447.98 }, 41 },
	{ "Lev_Lotan_Body4Mid", "Lotan", "Body4", "Mid", { 368.92, 425.15, 1447.97 }, 41 },
	{ "Lev_Lotan_Body4Far", "Lotan", "Body4", "Far", { 368.42, 417.38, 1441.1 }, 41 },
	{ "Lev_Lotan_Body5", "Lotan", "Body5", "Near", { 150.35, 274.03, 2010.23 }, 42 },
	{ "Lev_Lotan_Body5Mid", "Lotan", "Body5", "Mid", { 151.22, 273.74, 2010.23 }, 42 },
	{ "Lev_Lotan_Body5Far", "Lotan", "Body5", "Far", { 146.53, 263.55, 2010.45 }, 42 },
	{ "Lev_Lotan_Head", "Lotan", "Head", "Near", { 301.2, 380.73, 551.65 }, 12 },
	{ "Lev_Lotan_HeadMid", "Lotan", "Head", "Mid", { 301.38, 380.52, 552.4 }, 12 },
	{ "Lev_Lotan_HeadFar", "Lotan", "Head", "Far", { 302.24, 383.23, 551.84 }, 12 },
	{ "Lev_Lotan_Jaw", "Lotan", "Jaw", "Near", { 407.42, 688.2, 455.17 }, 16 },
	{ "Lev_Lotan_JawMid", "Lotan", "Jaw", "Mid", { 407.42, 688.62, 455.01 }, 16 },
	{ "Lev_Lotan_JawFar", "Lotan", "Jaw", "Far", { 409.04, 690.84, 464.46 }, 16 },
	{ "Lev_Lotan_Body1Glow", "Lotan", "Body1", "Glow", { 965.79, 567.03, 843.55 }, 29 },
	{ "Lev_Lotan_Body2Glow", "Lotan", "Body2", "Glow", { 780.04, 450.6, 1075.9 }, 42 },
	{ "Lev_Lotan_Body3Glow", "Lotan", "Body3", "Glow", { 577.08, 335.02, 1260.04 }, 42 },
	{ "Lev_Lotan_Body4Glow", "Lotan", "Body4", "Glow", { 331.57, 226.58, 1233.54 }, 40 },
	{ "Lev_Lotan_Body5Glow", "Lotan", "Body5", "Glow", { 133.59, 38.15, 517.03 }, 36, { 0.58, 0.61, 0.74 } },
	{ "Lev_Lotan_HeadGlow", "Lotan", "Head", "Glow", { 144.3, 12.07, 8.77 }, 5, { 0.72, 0.66, 1 } },
	{ "Lev_Kishar_BodyBack", "Kishar", "BodyBack", "Near", { 1554.51, 865.51, 567.62 }, 2 },
	{ "Lev_Kishar_BodyBackMid", "Kishar", "BodyBack", "Mid", { 1546.01, 865.51, 566.04 }, 2 },
	{ "Lev_Kishar_BodyBackFar", "Kishar", "BodyBack", "Far", { 1560.46, 841.66, 562.25 }, 2 },
	{ "Lev_Kishar_BodyMid", "Kishar", "BodyMid", "Near", { 1511.05, 940.33, 569.14 }, 2 },
	{ "Lev_Kishar_BodyMidMid", "Kishar", "BodyMid", "Mid", { 1518.56, 940.82, 569.14 }, 2 },
	{ "Lev_Kishar_BodyMidFar", "Kishar", "BodyMid", "Far", { 1502.2, 936.42, 569.14 }, 2 },
	{ "Lev_Kishar_BodyFront", "Kishar", "BodyFront", "Near", { 1601.87, 652.36, 873.86 }, 2 },
	{ "Lev_Kishar_BodyFrontMid", "Kishar", "BodyFront", "Mid", { 1601.06, 654.53, 878.95 }, 2 },
	{ "Lev_Kishar_BodyFrontFar", "Kishar", "BodyFront", "Far", { 1605.7, 656.9, 887.83 }, 2 },
	{ "Lev_Kishar_Town", "Kishar", "Town", "Near", { 1142.32, 1434.35, 1584.54 }, 2 },
	{ "Lev_Kishar_TownMid", "Kishar", "Town", "Mid", { 1140.85, 1434.35, 1582.08 }, 2 },
	{ "Lev_Kishar_TownFar", "Kishar", "Town", "Far", { 1140.85, 1431.47, 1582.08 }, 2 },
	{ "Lev_Kishar_Head", "Kishar", "Head", "Near", { 620.16, 550.84, 338.73 }, 14 },
	{ "Lev_Kishar_HeadMid", "Kishar", "Head", "Mid", { 622.59, 550.87, 338.95 }, 14 },
	{ "Lev_Kishar_HeadFar", "Kishar", "Head", "Far", { 614, 537.9, 329.21 }, 14 },
	{ "Lev_Kishar_Tail", "Kishar", "Tail", "Near", { 974.54, 1564.98, 1543.02 }, 16 },
	{ "Lev_Kishar_TailMid", "Kishar", "Tail", "Mid", { 973.71, 1566.22, 1542.83 }, 16 },
	{ "Lev_Kishar_TailFar", "Kishar", "Tail", "Far", { 954.07, 1559.45, 1536.01 }, 16 },
	{ "Lev_Kishar_LegsRFront", "Kishar", "LegsRFront", "Near", { 1058.72, 1533.54, 894.02 }, 10 },
	{ "Lev_Kishar_LegsRFrontMid", "Kishar", "LegsRFront", "Mid", { 1065.07, 1535.11, 891.54 }, 10 },
	{ "Lev_Kishar_LegsRFrontFar", "Kishar", "LegsRFront", "Far", { 1082.04, 1526.71, 887.94 }, 10 },
	{ "Lev_Kishar_LegsRBack", "Kishar", "LegsRBack", "Near", { 1027.63, 1498.9, 1046.79 }, 10 },
	{ "Lev_Kishar_LegsRBackMid", "Kishar", "LegsRBack", "Mid", { 1024.84, 1500.64, 1053.57 }, 10 },
	{ "Lev_Kishar_LegsRBackFar", "Kishar", "LegsRBack", "Far", { 1012.84, 1500.93, 1046.59 }, 10 },
	{ "Lev_Kishar_LegsLFront", "Kishar", "LegsLFront", "Near", { 1053.81, 1569.77, 734.54 }, 10 },
	{ "Lev_Kishar_LegsLFrontMid", "Kishar", "LegsLFront", "Mid", { 1054.36, 1571.47, 733.14 }, 10 },
	{ "Lev_Kishar_LegsLFrontFar", "Kishar", "LegsLFront", "Far", { 1078.42, 1571.07, 740.92 }, 10 },
	{ "Lev_Kishar_LegsLBack", "Kishar", "LegsLBack", "Near", { 1028.8, 1483.73, 894.08 }, 10 },
	{ "Lev_Kishar_LegsLBackMid", "Kishar", "LegsLBack", "Mid", { 1029.76, 1485.56, 895.66 }, 10 },
	{ "Lev_Kishar_LegsLBackFar", "Kishar", "LegsLBack", "Far", { 1045.52, 1486.27, 922.13 }, 10 },
	{ "Lev_Kishar_ClawL", "Kishar", "ClawL", "Near", { 608.7, 803.13, 1858.65 }, 6 },
	{ "Lev_Kishar_ClawLMid", "Kishar", "ClawL", "Mid", { 610.85, 800.22, 1852.35 }, 6 },
	{ "Lev_Kishar_ClawLFar", "Kishar", "ClawL", "Far", { 604.54, 783, 1883.94 }, 6 },
	{ "Lev_Kishar_ClawR", "Kishar", "ClawR", "Near", { 792.01, 1085.51, 1158.86 }, 6 },
	{ "Lev_Kishar_ClawRMid", "Kishar", "ClawR", "Mid", { 791.95, 1086.55, 1156.41 }, 6 },
	{ "Lev_Kishar_ClawRFar", "Kishar", "ClawR", "Far", { 803.49, 1083.43, 1174.36 }, 6 },
	{ "Lev_Kishar_HeadGlow", "Kishar", "Head", "Glow", { 400.96, 30.36, 23.43 }, 6, { 0.55, 0.54, 0.45 } },
	{ "Lev_Nuru_Shell", "Nuru", "Shell", "Near", { 722.75, 1184.89, 822.89 }, 2 },
	{ "Lev_Nuru_ShellMid", "Nuru", "Shell", "Mid", { 723.24, 1184.89, 824.89 }, 2 },
	{ "Lev_Nuru_ShellFar", "Nuru", "Shell", "Far", { 733.21, 1162.25, 820.37 }, 2 },
	{ "Lev_Nuru_Wrecks", "Nuru", "Wrecks", "Near", { 900.45, 951.18, 986.68 }, 2 },
	{ "Lev_Nuru_WrecksMid", "Nuru", "Wrecks", "Mid", { 906.08, 952.64, 985.5 }, 2 },
	{ "Lev_Nuru_WrecksFar", "Nuru", "Wrecks", "Far", { 881.53, 952.64, 953.38 }, 2 },
	{ "Lev_Nuru_Head", "Nuru", "Head", "Near", { 825.62, 606.34, 856.88 }, 8 },
	{ "Lev_Nuru_HeadMid", "Nuru", "Head", "Mid", { 826.13, 607.51, 857.19 }, 8 },
	{ "Lev_Nuru_HeadFar", "Nuru", "Head", "Far", { 833.65, 599.47, 857.56 }, 8 },
	{ "Lev_Nuru_Beak", "Nuru", "Beak", "Near", { 331.02, 269.55, 374.04 }, 4 },
	{ "Lev_Nuru_BeakMid", "Nuru", "Beak", "Mid", { 326.82, 267.15, 373.36 }, 4 },
	{ "Lev_Nuru_BeakFar", "Nuru", "Beak", "Far", { 328.98, 268.51, 370.52 }, 4 },
	{ "Lev_Nuru_Arm1", "Nuru", "Arm1", "Near", { 831.82, 1110.96, 1032.37 }, 12 },
	{ "Lev_Nuru_Arm1Mid", "Nuru", "Arm1", "Mid", { 828.01, 1106.25, 1030.35 }, 12 },
	{ "Lev_Nuru_Arm1Far", "Nuru", "Arm1", "Far", { 835.71, 1100.5, 1040.63 }, 12 },
	{ "Lev_Nuru_Arm2", "Nuru", "Arm2", "Near", { 616.81, 904.88, 1188.65 }, 12 },
	{ "Lev_Nuru_Arm2Mid", "Nuru", "Arm2", "Mid", { 615.75, 899.29, 1184.15 }, 12 },
	{ "Lev_Nuru_Arm2Far", "Nuru", "Arm2", "Far", { 615.03, 888.41, 1185.93 }, 12 },
	{ "Lev_Nuru_Arm3", "Nuru", "Arm3", "Near", { 965.17, 603.47, 778.36 }, 12 },
	{ "Lev_Nuru_Arm3Mid", "Nuru", "Arm3", "Mid", { 964.84, 602.49, 777.4 }, 12 },
	{ "Lev_Nuru_Arm3Far", "Nuru", "Arm3", "Far", { 960.33, 598.16, 768 }, 12 },
	{ "Lev_Nuru_Arm4", "Nuru", "Arm4", "Near", { 673.64, 720.47, 1668.19 }, 12 },
	{ "Lev_Nuru_Arm4Mid", "Nuru", "Arm4", "Mid", { 671.61, 718.98, 1665.65 }, 12 },
	{ "Lev_Nuru_Arm4Far", "Nuru", "Arm4", "Far", { 659.16, 712.15, 1664.5 }, 12 },
	{ "Lev_Nuru_Arm5", "Nuru", "Arm5", "Near", { 718.46, 1112.79, 1689.46 }, 12 },
	{ "Lev_Nuru_Arm5Mid", "Nuru", "Arm5", "Mid", { 713.46, 1110.25, 1686.7 }, 12 },
	{ "Lev_Nuru_Arm5Far", "Nuru", "Arm5", "Far", { 712.18, 1104.26, 1685.09 }, 12 },
	{ "Lev_Nuru_Arm6", "Nuru", "Arm6", "Near", { 1046.69, 775.37, 683.39 }, 12 },
	{ "Lev_Nuru_Arm6Mid", "Nuru", "Arm6", "Mid", { 1044.05, 772.46, 684.37 }, 12 },
	{ "Lev_Nuru_Arm6Far", "Nuru", "Arm6", "Far", { 1049.08, 768.81, 684.33 }, 12 },
	{ "Lev_Nuru_Arm7", "Nuru", "Arm7", "Near", { 681.94, 515.19, 2024.07 }, 12 },
	{ "Lev_Nuru_Arm7Mid", "Nuru", "Arm7", "Mid", { 683.27, 509.11, 2022.57 }, 12 },
	{ "Lev_Nuru_Arm7Far", "Nuru", "Arm7", "Far", { 678.42, 509.11, 2021.31 }, 12 },
	{ "Lev_Nuru_Lamps", "Nuru", "Lamps", "Near", { 1434.37, 1003.92, 1813.24 }, 17 },
	{ "Lev_Nuru_LampsMid", "Nuru", "Lamps", "Mid", { 1436.61, 1003.14, 1815.22 }, 17 },
	{ "Lev_Nuru_LampsFar", "Nuru", "Lamps", "Far", { 1450.71, 993.52, 1814.96 }, 17 },
	{ "Lev_Nuru_HeadGlow", "Nuru", "Head", "Glow", { 431.53, 76.65, 281.13 }, 5 },
	{ "Lev_Nuru_LampsGlow", "Nuru", "Lamps", "Glow", { 1113.74, 279.29, 874.32 }, 17, { 0.76, 1, 0.91 } },
	{ "Lev_Labbu_RimBack", "Labbu", "RimBack", "Near", { 1311.6, 589.35, 706.92 }, 4 },
	{ "Lev_Labbu_RimBackMid", "Labbu", "RimBack", "Mid", { 1311.95, 590.07, 707.27 }, 4 },
	{ "Lev_Labbu_RimBackFar", "Labbu", "RimBack", "Far", { 1312.55, 587.22, 708.54 }, 4 },
	{ "Lev_Labbu_Gullet", "Labbu", "Gullet", "Near", { 768.34, 546.15, 768.41 }, 10 },
	{ "Lev_Labbu_GulletMid", "Labbu", "Gullet", "Mid", { 768.06, 546.42, 767.26 }, 10 },
	{ "Lev_Labbu_GulletFar", "Labbu", "Gullet", "Far", { 784.34, 560.99, 774.79 }, 10 },
	{ "Lev_Labbu_RimFront", "Labbu", "RimFront", "Near", { 1311.81, 589.36, 701.6 }, 4 },
	{ "Lev_Labbu_RimFrontMid", "Labbu", "RimFront", "Mid", { 1312.26, 590.07, 702.05 }, 4 },
	{ "Lev_Labbu_RimFrontFar", "Labbu", "RimFront", "Far", { 1311.19, 587.21, 704.05 }, 4 },
	{ "Lev_Labbu_MouthLegs", "Labbu", "MouthLegs", "Near", { 934.88, 114.33, 934.95 }, 50 },
	{ "Lev_Labbu_MouthLegsMid", "Labbu", "MouthLegs", "Mid", { 934.88, 114.46, 934.95 }, 50 },
	{ "Lev_Labbu_MouthLegsFar", "Labbu", "MouthLegs", "Far", { 920.38, 115.55, 919.78 }, 50 },
	{ "Lev_Labbu_Neck", "Labbu", "Neck", "Near", { 1427.08, 1058.27, 1296 }, 8 },
	{ "Lev_Labbu_NeckMid", "Labbu", "Neck", "Mid", { 1429.89, 1058.44, 1296.01 }, 8 },
	{ "Lev_Labbu_NeckFar", "Labbu", "Neck", "Far", { 1409.37, 1059.52, 1287.96 }, 8 },
	{ "Lev_Labbu_Back", "Labbu", "Back", "Near", { 1199.14, 1073.07, 1257.27 }, 14 },
	{ "Lev_Labbu_BackMid", "Labbu", "Back", "Mid", { 1198.67, 1071.2, 1255.62 }, 14 },
	{ "Lev_Labbu_BackFar", "Labbu", "Back", "Far", { 1159.21, 1056.58, 1259.32 }, 14 },
	{ "Lev_Labbu_Tail", "Labbu", "Tail", "Near", { 1070.27, 737.69, 1386.36 }, 21 },
	{ "Lev_Labbu_TailMid", "Labbu", "Tail", "Mid", { 1069.62, 738.27, 1383.21 }, 21 },
	{ "Lev_Labbu_TailFar", "Labbu", "Tail", "Far", { 1055.46, 728.31, 1380.27 }, 21 },
	{ "Lev_Labbu_StonesA", "Labbu", "StonesA", "Near", { 716.66, 879.29, 1439.42 }, 6 },
	{ "Lev_Labbu_StonesAMid", "Labbu", "StonesA", "Mid", { 716.31, 877.28, 1441.41 }, 6 },
	{ "Lev_Labbu_StonesAFar", "Labbu", "StonesA", "Far", { 719.11, 874.08, 1432.49 }, 6 },
	{ "Lev_Labbu_StonesB", "Labbu", "StonesB", "Near", { 604.73, 774.82, 1381.83 }, 6 },
	{ "Lev_Labbu_StonesBMid", "Labbu", "StonesB", "Mid", { 605.09, 777.4, 1381.58 }, 6 },
	{ "Lev_Labbu_StonesBFar", "Labbu", "StonesB", "Far", { 614.86, 782.63, 1376.18 }, 6 },
	{ "Lev_Labbu_RimBackGlow", "Labbu", "RimBack", "Glow", { 778.86, 16.18, 37.56 }, 4 },
	{ "Lev_Labbu_GulletGlow", "Labbu", "Gullet", "Glow", { 463.92, 94.72, 463.62 }, 10 },
	{ "Lev_Labbu_RimFrontGlow", "Labbu", "RimFront", "Glow", { 791.08, 24.06, 88.1 }, 4 },
	{ "Lev_Labbu_NeckGlow", "Labbu", "Neck", "Glow", { 1217.93, 479.87, 51.56 }, 7, { 0.44, 0.35, 0.3 } },
	{ "Lev_Shaqum_Front", "Shaqum", "Front", "Near", { 636.25, 235.14, 1516.81 }, 32 },
	{ "Lev_Shaqum_FrontMid", "Shaqum", "Front", "Mid", { 636.25, 237, 1516.9 }, 32 },
	{ "Lev_Shaqum_FrontFar", "Shaqum", "Front", "Far", { 636.25, 244, 1517.01 }, 32 },
	{ "Lev_Shaqum_Middle", "Shaqum", "Middle", "Near", { 638.48, 225.77, 1842.41 }, 51 },
	{ "Lev_Shaqum_MiddleMid", "Shaqum", "Middle", "Mid", { 638.48, 228.21, 1846.15 }, 51 },
	{ "Lev_Shaqum_MiddleFar", "Shaqum", "Middle", "Far", { 638.48, 228.21, 1846.15 }, 51 },
	{ "Lev_Shaqum_Tail1", "Shaqum", "Tail1", "Near", { 612.23, 221.36, 1842.31 }, 64 },
	{ "Lev_Shaqum_Tail1Mid", "Shaqum", "Tail1", "Mid", { 612.23, 223.69, 1844.63 }, 64 },
	{ "Lev_Shaqum_Tail1Far", "Shaqum", "Tail1", "Far", { 612.23, 223.69, 1845.64 }, 64 },
	{ "Lev_Shaqum_Tail2", "Shaqum", "Tail2", "Near", { 442.41, 162.11, 1834.01 }, 75 },
	{ "Lev_Shaqum_Tail2Mid", "Shaqum", "Tail2", "Mid", { 442.67, 163.86, 1833.99 }, 75 },
	{ "Lev_Shaqum_Tail2Far", "Shaqum", "Tail2", "Far", { 442.67, 162.06, 1834 }, 75 },
	{ "Lev_Shaqum_Head", "Shaqum", "Head", "Near", { 1027.8, 601.44, 796.51 }, 38 },
	{ "Lev_Shaqum_HeadMid", "Shaqum", "Head", "Mid", { 1027.55, 602.44, 796.64 }, 38 },
	{ "Lev_Shaqum_HeadFar", "Shaqum", "Head", "Far", { 1034.84, 603.64, 808.68 }, 38 },
}
local RS = game:GetService("ReplicatedStorage")
local found = {}
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and string.sub(d.Name, 1, 4) == "Lev_" then
		found[string.gsub(d.Name, "%.%d+$", "")] = d
	end
end
local function sorted(a, b, c)
	local t = { a, b, c }
	table.sort(t)
	return t
end
local store = RS:FindFirstChild("LeviathanMeshes") or Instance.new("Folder")
store.Name, store.Parent = "LeviathanMeshes", RS
local wrong, whole = {}, {}
for _, r in ROWS do
	local mesh = found[r[1]]
	local kept = store:FindFirstChild(r[2]) and store[r[2]]:FindFirstChild(r[1])
	whole[r[2]] = whole[r[2]] == nil and true or whole[r[2]]
	if mesh then
		local root = false
		for _, d in mesh:GetDescendants() do
			root = root or (d:IsA("Bone") and d.Name == "Root")
		end
		local is, want, off = sorted(mesh.Size.X, mesh.Size.Y, mesh.Size.Z), sorted(r[5][1], r[5][2], r[5][3]), 0
		for i = 1, 3 do
			off = math.max(off, math.abs(is[i] - want[i]) / math.max(want[i], 20))
		end
		if not root then
			table.insert(wrong, r[1] .. " has no bone Root")
			whole[r[2]] = false
		elseif off > 0.05 then
			table.insert(wrong, ("%s is %.0f x %.0f x %.0f studs, not %.0f x %.0f x %.0f"):format(r[1], is[1], is[2], is[3], want[1], want[2], want[3]))
			whole[r[2]] = false
		end
	elseif not kept then
		table.insert(wrong, r[1] .. " is missing")
		whole[r[2]] = false
	end
end
local n = 0
for _, r in ROWS do
	local mesh = found[r[1]]
	if mesh and whole[r[2]] then
		local folder = store:FindFirstChild(r[2]) or Instance.new("Folder")
		folder.Name, folder.Parent = r[2], store
		local old = folder:FindFirstChild(r[1])
		if old then
			old.Parent = nil
		end
		local holder = mesh.Parent
		mesh.Name, mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery = r[1], true, false, false, false
		mesh:SetAttribute("Piece", r[3])
		mesh:SetAttribute("Detail", r[4])
		mesh:SetAttribute("Colour", r[7] and Color3.new(r[7][1], r[7][2], r[7][3]) or nil) -- a light without a colour is not shown
		mesh.Parent = folder
		if holder and holder ~= workspace and holder:IsA("Model") and not holder:FindFirstChildWhichIsA("BasePart", true) then
			holder.Parent = nil -- the empty shell the importer made round it
		end
		n += 1
	end
end
for _, d in store:GetDescendants() do
	if d:IsA("MeshPart") then
		(d :: any).DoubleSided = true -- fins, hangings and throats are single skins: seen from inside they would be holes
	end
end
for kind, ok in whole do
	print("[LeviathanBodies] " .. kind .. (ok and ": whole" or ": NOT whole, left in Workspace"))
end
for _, w in wrong do
	warn("[LeviathanBodies] " .. w)
end
print("[LeviathanBodies] filed " .. n .. " of " .. #ROWS)

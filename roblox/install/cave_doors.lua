-- Elysium caves after the owner's playtest (2 January 2027). Studio, Edit mode, playtest file, after mine_faults.lua and lift_stop.lua. Safe to run again.
-- Made by roblox/mines/build_cavedoors.py; holes found and tried out by roblox/tools/mines/faults (close.py, a walking body half a stud wide).
-- 1 Lids and plugs: unseen parts where one fell out of a cave, mostly behind the entrance rocks of Ruby and Amethyst (folder Lids_caves in each mine model).
-- 2 F2 Travel: "Caves" lists every cave and sets one down before its real door, looking at it (MineConfig.Stands). Until now it listed five old entrance pieces.
-- 3 A mine loads as one and stays loaded for whoever is near it (MinePlace); each old entrance piece loads as one.
-- No uploads. First "check", then "install"; "undo" puts everything back.
local MODE = "check"
local LIDS = {
	EmeraldCave = { { 57, -65, 14.5, 0.8, 1, 0.8 }, { 55.25, -65, 18.5, 1.3, 1, 0.8 }, { 55, -65, 16.5, 0.8, 1, 1.8 }, { 54, -65, 19.5, 0.8, 1, 0.8 }, { 54, -65, 18, 0.8, 1, 1.8 }, { 54, -65, 14, 0.8, 1, 0.8 }, { 57.5, -56, 17.5, 0.6, 22, 0.6 }, { 57.5, -55, 17, 0.6, 24, 0.6 }, { 56, -56, 18.5, 0.6, 22, 0.6 }, { 55.5, -46, 19, 0.6, 42, 0.6 }, { 54.25, -57, 20, 1.1, 20, 0.6 }, { 54, -57, 20.5, 0.6, 20, 0.6 } },
	HearthholmDelve = { { -37, -51.5, -17.5, 0.8, 1, 0.8 }, { -32, -1, 6, 0.8, 1, 0.8 }, { -31.5, -53.5, -26, 0.8, 1, 0.8 }, { -31, -54, -26.5, 0.8, 1, 0.8 }, { -23, -6, -34, 0.8, 1, 0.8 }, { -22.5, -8.47, -34.5, 0.8, 1, 0.8 }, { -22, -8.45, -34.5, 0.8, 1, 0.8 }, { -16.5, -2, -22, 0.8, 1, 0.8 }, { -14.5, -1, -22, 0.8, 1, 0.8 }, { -2, -1.5, -10, 0.8, 1, 0.8 }, { -35.5, -1.5, -8.5, 0.8, 1, 0.8 }, { -29, -55, -28.5, 0.8, 1, 0.8 }, { -38.5, -50, -10, 0.8, 1, 0.8 }, { -22.5, -56.5, -32.5, 0.8, 1, 0.8 } },
	LeadCave = { { 159, 9, -18.5, 0.8, 1, 0.8 }, { 110.5, -8, 19.5, 0.8, 1, 0.8 }, { 111.5, -21, 23, 0.8, 1, 0.8 }, { 102, -21, 23, 0.8, 1, 0.8 }, { 126, -18, 28, 0.8, 1, 0.8 }, { 124, -18.5, 28.5, 0.8, 1, 0.8 }, { 106, -4, 17, 0.6, 12, 0.6 }, { 112, -6, 17.5, 0.6, 12, 0.6 }, { 111.5, -7, 17.5, 0.6, 10, 0.6 }, { 106.5, -4, 17.5, 0.6, 12, 0.6 }, { 106, -3, 17.5, 0.6, 14, 0.6 }, { 108, -3, 19, 1.6, 14, 0.6 }, { 110, -4, 19.5, 0.6, 16, 0.6 }, { 109.5, -3, 19.5, 0.6, 14, 0.6 }, { 102.5, -16, 23.25, 0.6, 16, 1.1 }, { 95.25, -15, 23, 1.1, 14, 0.6 }, { 97, -15, 23.75, 0.6, 14, 1.1 }, { 96.25, -15, 23.5, 1.1, 14, 0.6 }, { 113, -16, 24.25, 0.6, 16, 1.1 }, { 114, -15, 24.75, 0.6, 14, 1.1 }, { 113.5, -15, 24.5, 0.6, 14, 0.6 }, { 116, -15, 25.25, 0.6, 14, 1.1 }, { 115, -15, 25, 1.6, 14, 0.6 }, { 116.75, -15, 25.5, 1.1, 14, 0.6 }, { 118, -15, 26, 1.6, 14, 0.6 }, { 87.75, -16, 26, 1.1, 12, 0.6 }, { 120.5, -15, 26.75, 0.6, 14, 1.1 }, { 119.5, -15, 26.5, 1.6, 14, 0.6 }, { 121, -15, 27, 0.6, 14, 0.6 }, { 121.75, -15, 27.5, 1.1, 14, 0.6 }, { 125, -15, 28.5, 1.6, 14, 0.6 }, { 158.5, 8.5, -18, 0.8, 1, 0.8 }, { 128, 8.5, 10, 0.8, 1, 0.8 }, { 100.5, -18.5, 23, 2.8, 1, 0.8 }, { 99.5, -17, 23.5, 0.8, 1, 0.8 }, { 100.5, -19, 24, 2.8, 1, 0.8 }, { 106.5, -21, 22.5, 0.8, 1, 0.8 } },
	AmethystCave = { { -99.75, 57.5, 155, 1.3, 1, 0.8 }, { -100.5, 58, 154.5, 0.8, 1, 0.8 }, { -101, 51.5, 175, 0.8, 1, 0.8 }, { -101.25, 58, 154, 1.3, 1, 0.8 }, { -107.5, 57.5, 147, 0.8, 1, 0.8 }, { -118.5, 34.5, 150.5, 0.8, 1, 0.8 }, { -119, 34.5, 151, 0.8, 1, 0.8 }, { -144.5, 31, 246, 0.8, 1, 0.8 }, { -145, 31.5, 245.5, 0.8, 1, 0.8 }, { -146.5, 31.5, 244.5, 0.8, 1, 0.8 }, { -147, 31.5, 244, 0.8, 1, 0.8 }, { -147.5, 31.5, 243.5, 0.8, 1, 0.8 }, { -149, 31.5, 242.5, 0.8, 1, 0.8 }, { -149.5, 31, 242, 0.8, 1, 0.8 }, { -195, 32.5, 206.25, 0.8, 1, 1.3 }, { -195.75, 32.5, 205.75, 1.3, 1, 1.3 }, { -196.25, 32.5, 205, 1.3, 1, 0.8 }, { -196.5, 32.5, 205.5, 0.8, 1, 0.8 }, { -196.75, 32.5, 204.5, 1.3, 1, 0.8 }, { -197.75, 32.5, 204, 1.3, 1, 0.8 }, { -198.25, 32.5, 203.5, 1.3, 1, 0.8 }, { -198.5, 32.5, 203, 0.8, 1, 0.8 }, { -199, 33, 202.75, 0.8, 1, 1.3 }, { -100.25, 55, 175, 1.1, 14, 0.6 }, { -100.5, 52, 174.5, 0.6, 8, 0.6 }, { 168.5, 25.42, -82, 0.8, 1, 0.8 }, { 168.5, 25.9, -82.75, 0.8, 1, 1.3 }, { 168.5, 27, -83.5, 0.8, 1, 0.8 }, { 117.5, -23.2, -20, 0.8, 1, 0.8 }, { 117.25, -23.21, -20.5, 1.3, 1, 0.8 }, { 117.25, -23, -21, 1.3, 1, 0.8 }, { 117.5, -24.67, -21.5, 0.8, 1, 0.8 }, { 117.5, -25.29, -22.5, 0.8, 1, 0.8 }, { 117, -23.13, -19.5, 0.8, 1, 0.8 }, { 117, -23.19, -20, 0.8, 1, 0.8 }, { 117, -23.43, -21.5, 0.8, 1, 0.8 }, { 117, -24.36, -22, 0.8, 1, 0.8 }, { 115.5, -21.5, -3, 0.8, 1, 0.8 }, { 110.5, -2, -36.5, 0.8, 1, 0.8 }, { 109, -24, -20.5, 0.8, 1, 0.8 }, { 105.5, -17, -5, 0.8, 1, 0.8 }, { 104.5, -22.5, -12, 0.8, 1, 0.8 }, { 104.5, -13.19, -34.5, 0.8, 1, 0.8 }, { 104.5, -13.87, -35, 0.8, 1, 0.8 }, { 104.5, -14.55, -35.5, 0.8, 1, 0.8 }, { 102, -22.5, -13.5, 0.8, 1, 0.8 }, { 101, -23, -16, 0.8, 1, 0.8 }, { 98.5, -23, -5.5, 0.8, 1, 0.8 }, { 97.5, -22.5, 27, 1.8, 1, 0.8 }, { 94, -15.5, -2, 0.8, 1, 0.8 }, { 91.5, -15.5, -1.5, 0.8, 1, 0.8 }, { 91, -10, -1.5, 0.8, 1, 0.8 }, { 91, -20.5, -2, 0.8, 1, 0.8 }, { 81.5, 4, -42.5, 0.8, 1, 0.8 }, { 78.5, -20, 0.5, 0.8, 1, 1.8 }, { 78, -20, 0.25, 0.8, 1, 1.3 }, { 77.5, -20, -0.5, 0.8, 1, 0.8 }, { 69.5, -18, 8, 0.8, 1, 0.8 }, { 69.5, -21.64, -33.5, 0.8, 1, 0.8 }, { 69.5, -21.98, -34, 0.8, 1, 0.8 }, { 69, -20.57, -33.5, 0.8, 1, 0.8 }, { 69, -21.62, -34, 0.8, 1, 0.8 }, { 68.5, -20.63, -33.5, 0.8, 1, 0.8 }, { 67.75, -22.5, 6.5, 1.3, 1, 0.8 }, { 67.25, -23.5, 21.5, 1.3, 1, 0.8 }, { 67.5, -22.5, 7, 0.8, 1, 0.8 }, { 67.5, -22.5, 6, 0.8, 1, 0.8 }, { 67.5, -19.11, 5.5, 0.8, 1, 0.8 }, { 65.5, -25.5, 24, 0.8, 1, 0.8 }, { 65, -25.98, 24.5, 0.8, 1, 0.8 }, { 64.5, -25.52, 24.5, 0.8, 1, 0.8 }, { 64, -20, 30, 0.8, 1, 0.8 }, { 63.75, -21.5, 29.5, 1.3, 1, 0.8 }, { 63.75, -25.5, 24.5, 1.3, 1, 0.8 }, { 63.5, -21.5, 28.5, 0.8, 1, 0.8 }, { 63, -25.8, 24, 0.8, 1, 0.8 }, { 62.5, -24, 13, 0.8, 1, 0.8 }, { 60.75, -19, 3, 1.3, 1, 0.8 }, { 61, -19, -22.5, 0.8, 1, 0.8 }, { 58, -21, -1, 0.8, 1, 0.8 }, { 57.25, -21, 0.5, 1.3, 1, 0.8 }, { 56.75, -17, 8.5, 1.3, 1, 0.8 }, { 57, -21, 0, 0.8, 1, 0.8 }, { 57, -19, -7.5, 0.8, 1, 0.8 }, { 55.5, -19, -7.5, 0.8, 1, 0.8 }, { 55, -20, 29.5, 0.8, 1, 0.8 }, { 55, -18, -8, 0.8, 1, 0.8 }, { 54.5, -21, 8.5, 0.8, 1, 0.8 }, { 54.5, -18, -8.5, 0.8, 1, 0.8 }, { 54.5, -17, -9.5, 0.8, 1, 0.8 }, { 54.5, -16, -10, 0.8, 1, 0.8 }, { 53.75, -18, -8, 1.3, 1, 0.8 }, { 53, -18, -7.5, 0.8, 1, 0.8 }, { 52.5, -16.5, -12, 0.8, 1, 0.8 }, { 52.5, -18, -12.5, 0.8, 1, 0.8 }, { 52.5, -22, -14.5, 0.8, 1, 0.8 }, { 50.5, -11, 34, 0.8, 1, 0.8 }, { 50.5, -23.5, 16, 0.8, 1, 0.8 }, { 48.5, 4, -37.5, 0.8, 1, 0.8 }, { 47.25, -15, 6, 1.3, 1, 0.8 }, { 47.5, -15, 5.5, 0.8, 1, 0.8 }, { 47.5, -18, 4.5, 0.8, 1, 1.8 }, { 47.25, -19.5, -31, 1.3, 1, 0.8 }, { 47, -20.5, -15, 0.8, 1, 0.8 }, { 47, -21.5, -30, 0.8, 1, 0.8 }, { 47, -20.6, -30.5, 0.8, 1, 0.8 }, { 47, -13, -31.5, 0.8, 1, 0.8 }, { 46.5, -19.9, -31, 0.8, 1, 0.8 }, { 46.5, -20.04, -31.5, 0.8, 1, 0.8 }, { 46.5, -13.5, -32, 0.8, 1, 0.8 }, { 45, -21, -21.5, 0.8, 1, 0.8 }, { 44.5, -8.5, 38, 0.8, 1, 0.8 }, { 44.5, -20.5, -14.5, 0.8, 1, 0.8 }, { 44.5, -21, -22, 0.8, 1, 0.8 }, { 44, -4.5, -38, 0.8, 1, 0.8 }, { 44, -5, -38.5, 0.8, 1, 0.8 }, { 42.5, -19, 23.5, 0.8, 1, 0.8 }, { 42.5, -20.5, 16.5, 0.8, 1, 0.8 }, { 38.5, -17, 25.5, 0.8, 1, 0.8 }, { 37.5, -21.5, -7, 0.8, 1, 0.8 }, { 37, -24.5, 0.5, 0.8, 1, 0.8 }, { 37, -22, -7, 0.8, 1, 0.8 }, { 36.5, -21.5, -7, 0.8, 1, 0.8 }, { 36, -1, -21, 0.8, 1, 2.8 }, { 36, -6, -22.5, 0.8, 1, 0.8 }, { 35, 3, -28.5, 0.8, 1, 0.8 }, { 34.5, -17, 21, 0.8, 1, 0.8 }, { 34.5, -18, 20.5, 0.8, 1, 0.8 }, { 34.25, -18, 19.5, 1.3, 1, 0.8 }, { 34.5, -17, 19, 0.8, 1, 0.8 }, { 34.5, -20, -16.25, 0.8, 1, 1.3 }, { 34, -12, 20, 0.8, 1, 0.8 }, { 33.75, -20, -16.5, 1.3, 1, 0.8 }, { 33.5, -19, 0.5, 0.8, 1, 0.8 }, { 33, -18, 0.75, 0.8, 1, 1.3 }, { 31.5, -22.5, 15, 0.8, 1, 0.8 }, { 30, -21, -7.75, 0.8, 1, 1.3 }, { 29.5, -23, 6.25, 0.8, 1, 1.3 }, { 29.25, -23.1, 5.5, 1.3, 1, 0.8 }, { 29.5, -25.29, 5, 0.8, 1, 0.8 }, { 29.5, -20.5, -7.5, 0.8, 1, 0.8 }, { 29, -25.05, 6.5, 0.8, 1, 0.8 }, { 29, -23.95, 6, 0.8, 1, 0.8 }, { 29, -23.19, 5, 0.8, 1, 0.8 }, { 28.5, -24.22, 6, 0.8, 1, 0.8 }, { 28.5, -23.47, 5.5, 0.8, 1, 0.8 }, { 27.75, -14, 20, 1.3, 1, 0.8 }, { 27.5, -14.5, 21.5, 0.8, 1, 0.8 }, { 27, -14, 20.5, 1.8, 1, 0.8 }, { 26.75, -15, 21.75, 1.3, 1, 1.3 }, { 26.75, -14.5, 21, 1.3, 1, 0.8 }, { 26.5, -13, 20, 1.8, 1, 0.8 }, { 26.5, -19, 4, 0.8, 1, 0.8 }, { 26, -12.5, 21, 0.8, 1, 0.8 }, { 26, -13, 20.5, 0.8, 1, 0.8 }, { 25.75, -19.5, 4, 1.3, 1, 0.8 }, { 25, -21, 4, 0.8, 1, 0.8 }, { 24.5, -16, 4.5, 0.8, 1, 0.8 }, { 23.5, -21, 4.5, 1.8, 1, 0.8 }, { 23.75, -21, 4, 1.3, 1, 0.8 }, { 22.5, -23, -11, 0.8, 1, 0.8 }, { 20, -16.5, 9.5, 0.8, 1, 0.8 }, { 19.5, -2.5, -26.5, 0.8, 1, 0.8 }, { 16.5, -11, -9.75, 0.8, 1, 1.3 }, { 16.5, -6, -18, 0.8, 1, 0.8 }, { 16, -12, -9, 0.8, 1, 0.8 }, { 16, -11.5, -9.5, 0.8, 1, 0.8 }, { -107.5, 57, 147.5, 0.8, 1, 0.8 }, { 109, -26, -23.5, 0.8, 1, 0.8 }, { 107, 1.5, 41, 0.8, 1, 0.8 }, { 106, -20, -4, 0.8, 1, 0.8 }, { 104.5, -13.5, -34, 0.8, 1, 0.8 }, { 99.5, -23, -5, 0.8, 1, 0.8 }, { 98.5, -14.5, 31, 0.8, 1, 0.8 }, { 95, -21, -21.25, 0.8, 1, 1.3 }, { 92, -16, -1, 0.8, 1, 0.8 }, { 72, -25, 14, 0.8, 1, 0.8 }, { 68, -23, 7, 0.8, 1, 0.8 }, { 65.5, -26.6, 24, 0.8, 1, 0.8 }, { 59, -21, -0.5, 0.8, 1, 0.8 }, { 45.5, -21, -12.5, 0.8, 1, 0.8 }, { 42, -19.5, 23.5, 0.8, 1, 0.8 }, { 36.5, -13, -14, 0.8, 1, 0.8 }, { 36, -13, -14.5, 0.8, 1, 0.8 }, { 98.5, -20, 0.5, 0.8, 1, 0.8 }, { 77, -20.5, -1, 0.8, 1, 0.8 }, { 71, -25, 13.5, 0.8, 1, 0.8 }, { 60.5, -19.5, 2.5, 0.8, 1, 0.8 }, { 60.5, -19, 2, 0.8, 1, 0.8 }, { 59.5, -16.5, 7.5, 0.8, 1, 0.8 }, { 56, -22, 20, 0.8, 1, 0.8 }, { 45, -21, -14, 0.8, 1, 0.8 }, { 43, -21, 10, 0.8, 1, 0.8 }, { 37, -22.5, -6.5, 0.8, 1, 0.8 }, { 26.5, -15.5, 22.5, 0.8, 1, 0.8 }, { 17, -6.5, -18, 0.8, 1, 0.8 }, { 12.5, -12, 9.5, 0.8, 1, 0.8 } },
	RubyCave = { { -108.9, 72.25, 83, 11.8, 26.5, 4 }, { -119.9, 81.4, 83, 10.2, 7.2, 4 }, { -130.5, 71.5, 83, 11, 25, 4 }, { -144.5, 70.75, 83, 17, 23.5, 4 }, { 3, 54.5, -18, 0.8, 1, 0.8 }, { 4.5, 50, -17.5, 0.8, 1, 0.8 }, { -7, 102.5, -3, 0.8, 1, 0.8 }, { -140, 80.5, 91, 0.8, 1, 0.8 }, { -140, 80, 91.75, 0.8, 1, 1.3 }, { -140.5, 80, 92.5, 0.8, 1, 0.8 }, { -140.5, 79.5, 93.5, 0.8, 1, 1.8 }, { -141, 79.5, 93.75, 0.8, 1, 1.3 }, { -141.5, 79.5, 94.5, 0.8, 1, 0.8 }, { -142, 79.5, 95, 0.8, 1, 0.8 }, { -142.5, 79, 95, 0.8, 1, 0.8 }, { -112.5, 75, 101.5, 0.8, 1, 0.8 }, { -113, 76.5, 101.5, 0.8, 1, 0.8 }, { -112.75, 74.5, 102, 1.3, 1, 0.8 }, { -114, 76.5, 102, 1.8, 1, 0.8 }, { -113, 74.5, 102.5, 0.8, 1, 0.8 }, { -114.5, 76.5, 102.5, 0.8, 1, 0.8 }, { -113, 74, 103.25, 0.8, 1, 1.3 }, { -114.5, 76, 103.75, 0.8, 1, 2.3 }, { -113.5, 74, 103.5, 0.8, 1, 0.8 }, { -145, 76, 103.5, 0.8, 1, 0.8 }, { -113.5, 73.5, 104.25, 0.8, 1, 1.3 }, { -145.5, 76, 104.25, 0.8, 1, 1.3 }, { -115, 76, 104.75, 0.8, 1, 1.3 }, { -146, 76.5, 104.5, 0.8, 1, 0.8 }, { -113.75, 73, 105, 1.3, 1, 0.8 }, { -146, 75.5, 105, 1.8, 1, 0.8 }, { -114, 73, 105.75, 0.8, 1, 1.3 }, { -115, 75.5, 105.75, 0.8, 1, 1.3 }, { -145.75, 65, 105.75, 1.3, 1, 1.3 }, { -146.5, 74.5, 105.5, 0.8, 1, 0.8 }, { -114.5, 73, 106.25, 0.8, 1, 1.3 }, { -146.75, 65, 106.25, 1.3, 1, 1.3 }, { -115, 73, 106.75, 0.8, 1, 1.3 }, { -146, 65, 106.5, 0.8, 1, 0.8 }, { -115, 73.5, 107.5, 0.8, 1, 0.8 }, { -145.5, 65, 108.25, 0.8, 1, 1.3 }, { -115.5, 73.5, 108.5, 0.8, 1, 0.8 }, { -146, 65, 108.5, 0.8, 1, 0.8 }, { -145.5, 64, 109.25, 0.8, 1, 1.3 }, { -146, 64, 109, 0.8, 1, 0.8 }, { -119.5, 74, 118.5, 0.8, 1, 0.8 }, { -120, 73, 118.5, 0.8, 1, 0.8 }, { -120.5, 71, 118.75, 0.8, 1, 1.3 }, { -121, 70.5, 118.5, 0.8, 1, 0.8 }, { -121.5, 69, 118.5, 0.8, 1, 0.8 }, { -122, 67, 118.5, 0.8, 1, 0.8 }, { -119.5, 72, 119, 0.8, 1, 0.8 }, { -120, 71, 119, 0.8, 1, 0.8 }, { -136, 75, 88, 0.6, 16, 0.6 }, { -136.5, 75, 89, 0.6, 16, 0.6 }, { -145, 74, 102, 0.6, 10, 0.6 }, { -145, 70, 105.5, 0.6, 14, 1.6 }, { -147, 68, 105.5, 0.6, 10, 0.6 }, { 49, 114, -53.5, 0.8, 1, 0.8 }, { -147.5, 64.5, 106.5, 0.8, 1, 0.8 }, { 4.5, -0.57, -22.5, 0.8, 1, 0.8 }, { 3.75, -0.5, -22.5, 1.3, 1, 0.8 }, { -112.5, 64, 88.5, 1.8, 1, 0.8 }, { -111.5, 69, 89.5, 0.8, 1, 0.8 }, { -111.5, 69, 90.75, 0.8, 1, 1.3 }, { -139, 69, 94, 0.8, 1, 0.8 }, { -139.5, 69, 94.75, 0.8, 1, 1.3 }, { -140.25, 69, 95, 1.3, 1, 0.8 }, { -141, 69, 95.5, 0.8, 1, 0.8 }, { -141.75, 68.5, 95.5, 1.3, 1, 0.8 }, { -143, 67.5, 95.5, 1.8, 1, 0.8 }, { -114, 68.5, 96, 0.8, 1, 0.8 }, { -144.5, 67.5, 96, 0.8, 1, 0.8 }, { -145, 68, 96.5, 0.8, 1, 0.8 }, { -114.5, 68.5, 97, 0.8, 1, 0.8 }, { -114.5, 69, 97.5, 0.8, 1, 0.8 }, { -115, 69, 98.25, 0.8, 1, 1.3 }, { -115.5, 68, 99.5, 0.8, 1, 0.8 }, { -116, 68, 100.5, 0.8, 1, 0.8 }, { -144, 65.5, 101, 0.8, 1, 0.8 }, { -116.5, 68, 101.5, 0.8, 1, 0.8 }, { -117, 68, 102.25, 0.8, 1, 1.3 }, { -113.5, 73.5, 103, 0.8, 1, 0.8 }, { -118, 69, 103.5, 0.8, 1, 0.8 }, { -118.5, 70, 104, 0.8, 1, 0.8 }, { -119, 69, 104.5, 0.8, 1, 0.8 }, { -119, 68.5, 105, 0.8, 1, 0.8 }, { -119.5, 68.5, 106.25, 0.8, 1, 1.3 }, { -149, 22, -36.5, 0.6, 14, 0.6 }, { -111.5, 70, 86.75, 0.6, 18, 2.1 }, { -112.25, 70, 86, 1.1, 18, 0.6 }, { -113, 71, 86, 0.6, 20, 0.6 }, { -135.5, 74, 86.5, 0.6, 18, 1.6 }, { -111.5, 73, 88, 0.6, 24, 0.6 }, { -111.5, 70, 88.5, 0.6, 18, 0.6 }, { -111, 75, 89, 0.6, 20, 0.6 }, { -111, 74, 90.25, 0.6, 18, 2.1 }, { -137.25, 74, 90, 1.1, 18, 0.6 }, { -137.5, 73, 90.75, 0.6, 16, 1.1 }, { -138, 73, 91.5, 0.6, 16, 1.6 }, { -111.25, 75, 91.5, 1.1, 16, 0.6 }, { -112, 74, 91.5, 0.6, 18, 0.6 }, { -112.25, 75, 92, 1.1, 16, 0.6 }, { -138.5, 73, 92.25, 0.6, 16, 1.1 }, { -112.5, 75, 92.5, 0.6, 16, 0.6 }, { -113, 74, 92.5, 0.6, 18, 0.6 }, { -139, 73, 93, 0.6, 16, 1.6 }, { -113, 73, 93.75, 0.6, 16, 2.1 }, { -139.5, 74, 93.75, 0.6, 14, 1.1 }, { -140, 73, 94, 0.6, 12, 0.6 }, { -113.5, 73, 94.75, 0.6, 16, 1.1 }, { -140.5, 72, 94.5, 1.6, 14, 0.6 }, { -142, 72, 95, 2.6, 14, 0.6 }, { -143.75, 73, 95, 1.1, 16, 0.6 }, { -113.5, 74, 95.5, 0.6, 14, 0.6 }, { -144.5, 73, 95.5, 1.6, 16, 0.6 }, { -113.5, 73, 96, 0.6, 16, 0.6 }, { -145.25, 73, 96, 1.1, 16, 0.6 }, { -113.5, 73, 96.5, 0.6, 12, 0.6 }, { -114, 72, 97, 0.6, 14, 1.6 }, { -145.5, 73, 96.5, 0.6, 16, 0.6 }, { -146, 72, 96.75, 0.6, 18, 1.1 }, { -146.5, 72, 97.25, 0.6, 18, 1.1 }, { -147, 72, 97.75, 0.6, 18, 1.1 }, { -114.5, 72, 98.25, 0.6, 14, 1.1 }, { -147.5, 72, 98.25, 0.6, 18, 1.1 }, { -115, 73, 99, 0.6, 12, 0.6 }, { -115, 72, 99.75, 0.6, 14, 1.1 }, { -148.75, 72, 99.5, 1.1, 14, 0.6 }, { -115.5, 72, 100.5, 0.6, 14, 1.6 }, { -149, 72, 100, 0.6, 14, 0.6 }, { -144.5, 68, 100.75, 0.6, 10, 1.1 }, { -116, 72, 101.25, 0.6, 14, 1.1 }, { -116.5, 72, 102.25, 0.6, 14, 1.1 }, { -117, 73, 103, 0.6, 12, 0.6 }, { -117.5, 72, 103, 0.6, 14, 0.6 }, { -145, 70, 103.25, 0.6, 14, 1.1 }, { -117.5, 73, 103.5, 0.6, 12, 0.6 }, { -145.5, 70, 103.75, 0.6, 14, 1.1 }, { -118, 73, 104, 0.6, 12, 0.6 }, { -118.5, 73, 104.5, 0.6, 12, 0.6 }, { -146, 68, 104.5, 0.6, 14, 0.6 }, { -118.5, 72, 105.25, 0.6, 14, 1.1 }, { -119, 72, 106, 0.6, 14, 1.6 }, { -119, 71, 107.25, 0.6, 12, 1.1 }, { -122, 68.5, 118.5, 0.8, 1, 0.8 }, { -110.5, 80, 86.75, 0.6, 10, 2.1 }, { -119.75, 65, 87, 12.5, 2, 5 } },
	SapphireCave = { { 158, 118.5, -92.5, 0.8, 1, 0.8 }, { 153.5, 122, -92.5, 0.8, 1, 0.8 }, { 158, 118.5, -91.5, 0.8, 1, 0.8 }, { 175.5, -26.58, -90, 0.8, 1, 0.8 }, { 175.5, -26.1, -89.25, 0.8, 1, 1.3 }, { 175.5, -25, -88.5, 0.8, 1, 0.8 } },
}
local PATCHES = {
	{ "ReplicatedStorage.Mines.MineConfig", [==[
-- which site already had a mining level or none stays as in CraftConfig; these ways in are open to everybody
G.Inside = { CoalCave = { -9, 4, 0 } } -- where the old entrance lets people in, when it is not the start of the first way
]==], [==[
-- which site already had a mining level or none stays as in CraftConfig; these ways in are open to everybody
-- where F2 Travel sets one down before each cave (feet x, y, z) and what one looks at from there; found with the walking body of tools/mines/faults
G.Stands = {
	EmeraldCave = { -6387, 116.8, -556, -6410, 122, -549 },
	SapphireCave = { 2495.5, 50.9, 2316.5, 2487, 61, 2294 },
	CoalCave = { -11812, 113.3, -4168, -11812, 120, -4192 },
	LeadCave = { -6169, 100.5, -2379, -6162, 104, -2402 },
	AmethystCave = { -5126, 207.1, 4753.5, -5150, 212, 4752.5 },
	RubyCave = { -6192, 221.6, 3861.5, -6216, 226, 3862 },
	HearthholmDelve = { -6520, 130, 4710, -6520, 135, 4684 },
	DiamondCave = { 3441.1, 478.4, -10854.8, 3451.6, 485, -10833.3 },
	PlatinumGoldCave = { 1462.8, 344.9, -6272.7, 1447.8, 353, -6278.7 },
}
G.Inside = { CoalCave = { -9, 4, 0 } } -- where the old entrance lets people in, when it is not the start of the first way
]==] },
	{ "ServerScriptService.MinePlace", [==[
	model:SetAttribute("Placed", placed ~= nil)
	local pieces: { [string]: Model } = {}
]==], [==[
	model:SetAttribute("Placed", placed ~= nil)
	-- a mine arrives on a player's machine as one: loaded piece by piece, a floor can still be missing where somebody already walks
	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	local pieces: { [string]: Model } = {}
]==] },
	{ "ServerScriptService.MinePlace", [==[
	local mine: { [Player]: string } = {}
	Players.PlayerRemoving:Connect(function(p) mine[p] = nil end)
	task.spawn(function()
]==], [==[
	local mine: { [Player]: string } = {}
	local kept: { [Player]: Model } = {} -- the mine that stays loaded for them while they are in it or near it
	Players.PlayerRemoving:Connect(function(p) mine[p], kept[p] = nil, nil end)
	local function keep(player: Player, near: string?)
		local rec = near and P.records[near]
		local model = rec and rec.model
		if kept[player] == model then return end
		if kept[player] then kept[player]:RemovePersistentPlayer(player) end
		kept[player] = model
		if model then model:AddPersistentPlayer(player) end
	end
	task.spawn(function()
]==] },
	{ "ServerScriptService.MinePlace", [==[
					if player:GetAttribute("NearMine") ~= near then player:SetAttribute("NearMine", near) end
					if id and mine[player] ~= id then
]==], [==[
					if player:GetAttribute("NearMine") ~= near then player:SetAttribute("NearMine", near) end
					keep(player, near)
					if id and mine[player] ~= id then
]==] },
	{ "ServerScriptService.TravelService", [==[
hook: { any }? }
]==], [==[
hook: { any }?, set: CFrame? }
]==] },
	{ "ServerScriptService.TravelService", [==[
	for _, cave in map.CaveEntrances:GetChildren() do
		local part = cave:FindFirstChildWhichIsA("BasePart", true)
		if part then
			local cf = if cave:IsA("Model") then cave:GetPivot() else part.CFrame
			add(caves, { id = cave.Name, name = spaced(cave.Name), note = "CAVE MOUTH", rise = CONFIG.caveRise, at = cf.Position, inner = 24, look = cf.Position, own = cave })
		end
	end
]==], [==[
	-- every cave by its real door, on a spot that was walked; the last three old mines stand where the world put them at its start
	local mines = ReplicatedStorage:FindFirstChild("Mines")
	local stands = if mines and mines:FindFirstChild("MineConfig") then (require(mines.MineConfig) :: any).Stands else {}
	for id, s in stands do
		local eye = Vector3.new(s[1], s[2] + 3.2, s[3])
		add(caves, { id = id, name = spaced(id), note = "CAVE MOUTH", at = eye, inner = 0, set = CFrame.lookAt(eye, Vector3.new(s[4], eye.Y, s[6])) })
	end
	local old = workspace:FindFirstChild("CraftWorld") and workspace.CraftWorld:FindFirstChild("Entrances")
	for _, d in if old then old:GetDescendants() else {} do
		local id = if d:IsA("BasePart") and d.Name == "Mouth" then d:GetAttribute("CaveEntrance") else nil
		if id and not stands[id] then
			local foot = (d.CFrame * CFrame.new(0, -5.2, 15)).Position
			add(caves, { id = id, name = spaced(id), note = "CAVE MOUTH", at = foot, inner = 0, rise = CONFIG.caveRise, look = d.Position, own = d.Parent })
		end
	end
]==] },
	{ "ServerScriptService.TravelService", [==[
	if not p or p.hook then
		return nil
	end
]==], [==[
	if not p or p.hook then
		return nil
	end
	if p.set then
		return p.set
	end
]==] },
	{ "ServerScriptService.MiningService", [==[
		S.notify(player, ("You need Mining %d to find your way in here."):format(cave.minLevel))
]==], [==[
		S.notify(player, ("The way on is closed to you: the rock only opens to a miner of level %d. Your Mining is %d."):format(cave.minLevel, S.level(player, "Mining")))
]==] },
}
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "STOP: this is not the playtest file: " .. game.Name end
if game:GetService("RunService"):IsRunning() then return "STOP: end Play first" end
local SES = game:GetService("ScriptEditorService")
local models = game:GetService("ServerStorage"):FindFirstChild("MineModels")
local map = workspace:FindFirstChild("ElysiumMap")
local doors = map and map:FindFirstChild("CaveEntrances")
local said, wrong, todo = {}, {}, {}
local function script_(path: string): any
	local at: any = game
	for i, n in ipairs(string.split(path, ".")) do at = at and (i == 1 and game:GetService(n) or at:FindFirstChild(n)) end
	return at
end
local function once(s: string, t: string): number?
	local a, b = s:find(t, 1, true)
	return (a and not s:find(t, b + 1, true)) and a or nil
end
if not models then table.insert(wrong, "ServerStorage.MineModels is missing") end
if not doors then table.insert(wrong, "ElysiumMap.CaveEntrances is missing") end
for site in pairs(LIDS) do if models and not models:FindFirstChild(site) then table.insert(wrong, site .. " is missing") end end
for _, c in ipairs(PATCHES) do
	local at = script_(c[1])
	if not at then table.insert(wrong, c[1] .. " is missing") continue end
	local src = at.Source:gsub("\r\n", "\n")
	local inside = once(src, c[3]) ~= nil
	local from, to = c[2], c[3]
	if MODE == "undo" then from, to = to, from end
	if inside ~= (MODE == "undo") then table.insert(said, at.Name .. ": already done")
	elseif once(src, from) then table.insert(todo, { at, from, to })
	else table.insert(wrong, at.Name .. ": the text to change is not there once: " .. from:sub(1, 70)) end
end
if #wrong > 0 then return "NOTHING CHANGED. " .. table.concat(wrong, "\n") end
local n = 0
for _, list in pairs(LIDS) do n += #list end
if MODE == "check" then return ("ready: %d texts to change, %d lids\n%s"):format(#todo, n, table.concat(said, "\n")) end

for site, list in pairs(LIDS) do
	local old = models[site]:FindFirstChild("Lids_caves")
	if old then old:Destroy() end
	if MODE == "undo" then continue end
	local home = Instance.new("Folder")
	home.Name = "Lids_caves"
	for _, b in ipairs(list) do -- the models lie with the mouth of the mine in the middle of the world
		local p = Instance.new("Part")
		p.Size, p.CFrame = Vector3.new(b[4], b[5], b[6]), CFrame.new(b[1], b[2], b[3])
		p.Transparency, p.Anchored, p.CanTouch, p.CastShadow, p.Material = 1, true, false, false, Enum.Material.Rock
		p.Parent = home
	end
	home.Parent = models[site]
end
for _, m in doors:GetChildren() do
	if m:IsA("Model") then m.ModelStreamingMode = if MODE == "undo" then Enum.ModelStreamingMode.Default else Enum.ModelStreamingMode.Atomic end
end
for _, t in ipairs(todo) do
	SES:UpdateSourceAsync(t[1], function(s: string)
		s = s:gsub("\r\n", "\n")
		local a = once(s, t[2])
		return a and s:sub(1, a - 1) .. t[3] .. s:sub(a + #t[2]) or s
	end)
	table.insert(said, t[1].Name .. ": changed")
end
return ("%s done, %d lids\n%s"):format(MODE, if MODE == "undo" then 0 else n, table.concat(said, "\n"))

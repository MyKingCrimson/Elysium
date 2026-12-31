-- Elysium, the underground sea: Falls' Isle. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
-- Undo: _G.BelowUndo = true, then run again: island and its water go, nothing else is touched.
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end

local NAME, TITLE, ORIGIN, TURN = "FallsIsle", "Falls' Isle", Vector3.new(5930, -3000, -1020), 0
local SKIN = { rock = "wetrock", shore = "wetrock_foot", shingle = "mossrock" }
local PIECES = { "Basin1", "Basin2", "Basin3", "Basin4", "Bollard", "Boulder1", "Boulder2", "Boulder3", "Boulder4", "Bush", "Drape", "Fern", "HangingLamp", "HullBench", "LampPost", "Lime1", "Lime2", "Lime3", "Lime4", "Lookout", "Pennant", "PierBay", "Plug", "RopeCoil", "SeaBarrel", "SeaCrate", "SeaSack", "ShoreFire", "Slide", "WreckRaft", "falls-isle.Ground1", "falls-isle.Ground2", "falls-isle.Ground3", "falls-isle.Ground4" }
local LAY = [[
2 207.3 -224.07 8.25 403.2 1.085 0 0 0
1 234.36 -198.11 12.18 398.7 0.955 0 0 0
4 -274.52 -115.59 6.92 294.9 1.098 0 0 0
4 -242.2 -172.47 6.1 307.6 1.102 0 0 0
4 -197.61 -219.64 13.92 325.6 1.07 0 0 0
2 -144.66 -249.99 16.39 333.8 0.856 0 0 0
3 -116.21 -260.39 11.56 330.1 0.901 0 0 0
2 -90.18 -267.55 10.89 338.6 1.021 0 0 0
2 -44.32 -275.17 16.4 349.6 0.925 0 0 0
2 3.97 -276.74 14.97 364.4 1.135 0 0 0
4 54.7 -271.34 18.11 371.1 0.865 0 0 0
2 114.12 -252.17 18.9 390.4 0.856 0 0 0
2 150.8 -233.58 22.12 380 0.913 0 0 0
4 187.84 -207.79 29.58 391.6 0.894 0 0 0
1 -261.8 0 5.21 267.3 1.05 0 0 0
3 -160.12 -211.93 22.1 323.2 1.175 0 0 0
1 -129.38 -226.71 22.36 335.3 1.043 0 0 0
4 -78.68 -242.81 27.5 350.3 0.935 0 0 0
2 -12.94 -250.8 33.21 358.9 0.865 0 0 0
4 27.53 -249.05 36.57 364.6 1.156 0 0 0
1 99.42 -230.72 35.74 386.4 1.079 0 0 0
1 148.72 -205.32 37.35 391.3 0.863 0 0 0
4 182.21 -179.82 47.53 392 0.919 0 0 0
2 -240.86 -25.94 18.93 281.6 0.944 0 0 0
3 61.88 -216.38 47.96 383.7 0.914 0 0 0
1 91.98 -206.3 51.82 384.1 0.99 0 0 0
1 138.73 -181.89 60.85 392.1 1.183 0 0 0
3 179.75 -147.68 70.28 411.3 1.177 0 0 0
1 -214.84 0 11.62 260.7 1.11 0 0 0
2 -212.82 -48.33 30.61 291.7 0.906 0 0 0
3 -200.71 -83.52 36.59 302.8 0.966 0 0 0
2 -184.64 -111.4 43.39 295.8 0.92 0 0 0
1 -191.23 -20.6 34.09 285.6 0.974 0 0 0
2 -181.95 -59.73 45.72 298.1 1.153 0 0 0
1 -164.39 -92.78 49.97 299.1 0.865 0 0 0
2 -42.5 -168.81 74.16 344.7 0.857 0 0 0
1 -6.96 -172.53 75.5 358.6 0.961 0 0 0
18 26 186 123.36 0 1.05 0 0 0
16 -44 184 107.72 8 0.95 0 0 0
17 -98 172 79.66 24 1.05 0 0 0
19 -150 142 35.32 38 1.1 0 0 0
17 78 178 109.46 -16 1 0 0 0
16 140 160 87.11 -40 0.8 0 0 0
19 196 112 84.96 -60 1.1 0 0 0
17 232 40 78.43 -84 1.05 0 0 0
17 -196 150 -4.17 40 0.8 0 0 0
19 -226 96 -29.53 60 0.8 0 0 0
19 -60 232 31.72 8 1 0 0 0
17 40 238 17.82 -4 0.9 0 0 0
17 238 -60 70.65 -100 0.8 0 0 0
17 -168 64 -34.36 76 0.62 0 0 0
18 -246 30 -30.12 70 0.36 0 0 0
29 0 0 0 0 1 0 0 0
23 2 142.5 165.2 14 1 0 0 0
20 10 166 170.6 180 1 0 0 0
10 -224.42 -58.95 28.86 227.9 1.63 0 0 0
12 184.33 -127.46 81.59 67.1 0.999 0 0 0
10 74.03 -239.45 29.74 219.1 1.809 0 0 0
10 59.01 -227.93 42.78 3.1 1.716 0 0 0
10 -193.4 -129.33 29.54 272.6 1.883 0 0 0
12 -204.87 -148.08 32.76 286.7 1.394 0 0 0
12 77.47 -268.11 13.85 354.1 0.955 0 0 0
10 -28.79 -258.39 25.86 257.5 1.448 0 0 0
10 78.33 -247.3 29.14 116.5 1.692 0 0 0
10 -155.59 -113.23 48.2 98.8 1.836 0 0 0
12 -164.24 -229.67 16.31 153.7 1.353 0 0 0
10 -43.48 -185.86 62.15 25.8 1.55 0 0 0
10 -156.3 -51.42 45.65 80.2 1.89 0 0 0
12 -266.07 -29.44 17.86 183.9 1.554 0 0 0
12 -211.87 -97.02 31.52 278.4 1.563 0 0 0
12 112.07 -162.49 75.03 185.2 1.26 0 0 0
12 80.9 -269.05 13.55 104.6 1.888 0 0 0
10 -240.55 -44.56 17.6 244 1.528 0 0 0
12 -102.76 -218.44 31.73 49.5 1.144 0 0 0
10 -200.9 -189.38 14.53 317.7 1.328 0 0 0
12 25.72 -283.14 11.45 184.5 1.014 0 0 0
12 163.26 -140.24 76.31 143.6 1.097 0 0 0
10 -266.5 -27.91 17.48 232.5 1.148 0 0 0
12 -183.61 -95.16 44.91 16.7 1.539 0 0 0
12 -246.48 -129.23 13.87 279.4 1.881 0 0 0
10 -155.42 -113.03 48.27 319.2 0.994 0 0 0
10 -48.66 -185.99 62.6 221.6 1.747 0 0 0
12 -154.97 -116.32 47.73 186 1.503 0 0 0
12 -249.14 -130.63 12.41 168.8 1.054 0 0 0
12 -198.47 -122.22 27.56 274.8 0.939 0 0 0
10 -54.4 -216.4 66.5 181.9 1.384 0 0 0
12 88.68 -261.95 13.6 82.5 1.318 0 0 0
12 172.72 -228.37 17.12 21.5 1.491 0 0 0
12 -56.88 -154.84 73.01 66.3 1.65 0 0 0
10 -172.27 -125.36 43.09 256.7 1.697 0 0 0
12 -196.97 -101.72 31.8 231.2 1.193 0 0 0
12 88.87 -266.84 13.13 294.2 1.23 0 0 0
12 -170.48 -121.68 43.82 35.7 1.279 0 0 0
10 -200.05 -66.15 31.16 38.9 1.183 0 0 0
12 -205.24 -100.99 31.49 340.5 1.2 0 0 0
12 -213 -67.02 32.73 150.6 1.167 0 0 0
10 -52.17 -187.35 62.22 88.1 1.455 0 0 0
12 124.78 -215.33 35.75 254.1 1.153 0 0 0
12 -232.81 -144.79 14.09 179.2 1.145 0 0 0
10 -166.18 -195.83 27.27 167.6 1.388 0 0 0
12 -214.15 -163.21 14.77 38.4 1.296 0 0 0
12 -62.04 -176.48 62.74 339.5 1.3 0 0 0
12 116.75 -161.28 75.31 88 1.091 0 0 0
12 -165.21 -190.73 28.58 114.6 1.179 0 0 0
10 -207.43 -182.38 14.95 112.7 1.239 0 0 0
10 -53.61 -151.47 72.92 309.5 1.494 0 0 0
12 -21.89 -278.01 11.81 160.9 1.77 0 0 0
12 -258.86 -27.62 17.04 171.2 1.231 0 0 0
12 107.44 -180.27 62.76 258.6 1.399 0 0 0
12 -101.44 -225.32 31.27 333.2 1.817 0 0 0
12 96.09 -259.78 13.21 87.7 0.943 0 0 0
12 27.33 -282.99 11.62 204.6 1.656 0 0 0
10 -245.38 -121.85 13.43 129.1 1.643 0 0 0
10 -21.33 -189.45 62.87 141.5 0.923 0 0 0
12 174.21 -133.56 81.37 284.1 1.071 0 0 0
12 128.95 -245.31 18.61 183.6 1.458 0 0 0
12 80.64 -268.43 13.57 249.6 1.065 0 0 0
12 72.92 -251.32 28.93 115 1.183 0 0 0
12 -5.48 -225.81 48.04 328.5 1.754 0 0 0
12 -169.63 -234.16 15.34 162.6 1.737 0 0 0
12 -209.9 -192.8 14.74 214.7 1.248 0 0 0
12 -244.27 -49.33 18.06 113.3 1.737 0 0 0
12 -74.4 -213.9 62.92 123.3 1.282 0 0 0
10 -168.68 -231.68 15.74 52.1 1.344 0 0 0
12 -174.03 -38.77 41.19 95.9 0.91 0 0 0
10 -166.51 -232.13 16.01 289.6 1.606 0 0 0
12 -43.84 -252.82 27.99 149 1.126 0 0 0
10 -175.03 -124.56 42.71 109.2 0.941 0 0 0
10 -105.37 -255.27 17.14 113 1.697 0 0 0
10 64.21 -243.59 30.06 242.7 1.854 0 0 0
12 -277.2 -17.03 7.01 244.6 1.033 0 0 0
12 -208.84 -187.69 14.6 11.5 1.628 0 0 0
10 -24.14 -277.31 12.02 258.3 0.905 0 0 0
12 6.63 -221.5 47.22 186.6 1.136 0 0 0
10 122.2 -201.36 48.84 245.1 1.441 0 0 0
12 114.64 -203.11 48.8 86.5 1.715 0 0 0
12 -244.71 -135.94 14.39 119.6 1.121 0 0 0
12 -59.06 -259.93 14.35 192.6 1.644 0 0 0
12 68.5 -246.94 29.69 180.7 1.007 0 0 0
10 133.67 -156.09 75.2 125.3 1.185 0 0 0
10 -27.52 -161.22 72.3 188.3 1.699 0 0 0
10 -176.73 -186.88 26.43 248.5 1.722 0 0 0
10 -126.42 -250.58 16.13 20.7 1.093 0 0 0
10 -211.44 -186.34 14.65 90.6 1.2 0 0 0
12 -163.89 -51.99 41.95 131.1 1.327 0 0 0
12 253.05 -209.4 -12.42 98.2 1.055 0 0 0
12 -214.75 -187.18 15.25 80.5 1.213 0 0 0
12 -202.45 -192.52 15.12 301.4 1.077 0 0 0
12 -129.18 -247.61 17.54 248.7 1.318 0 0 0
12 -60.84 -271.71 13.86 134.8 0.992 0 0 0
12 49.13 -292.98 -1.38 164.4 1.201 0 0 0
12 102.9 -242.49 25.54 279.2 1.22 0 0 0
12 156.93 -219.85 24.63 72.1 1.218 0 0 0
12 195.96 -185.98 31.76 154.5 1.46 0 0 0
12 -107.19 -236.42 19.86 154.1 1.137 0 0 0
12 124.81 -233.85 23.06 234.1 1.149 0 0 0
12 186.49 -203.09 30.77 41.3 1.236 0 0 0
12 66.49 -226.91 43.71 302.2 1.488 0 0 0
12 117.45 -165.75 75.63 183.6 1.397 0 0 0
12 196.15 -145.91 67.79 107.2 0.967 0 0 0
12 -50.27 -180.85 62.93 126 1.087 0 0 0
11 207.37 -183.5 30.05 404.7 0.93 0 0 0
11 237.34 18.5 89.52 95.1 1.248 0 0 0
11 197.08 54.5 109.02 107.5 1.264 0 0 0
11 -38.91 151.61 139.93 192.7 0.959 0 0 0
11 38.01 -236.42 43.76 368 1.133 0 0 0
11 234.65 -60.39 81.09 73.6 0.959 0 0 0
11 133.72 -220.86 34.9 388 0.927 0 0 0
11 -104.5 141.78 86.47 212.9 1.133 0 0 0
11 139.69 -230.47 20.92 388 1.203 0 0 0
11 -10.31 161.24 154.2 183.2 1.253 0 0 0
11 88.31 117.96 136.54 146.7 1.381 0 0 0
11 -17.07 194.11 118.15 184.4 1.048 0 0 0
11 186.73 96.31 107.22 120.5 1.031 0 0 0
11 -55.37 -234.03 30.62 348.3 1.392 0 0 0
11 216.64 135.59 52.72 125.5 1.398 0 0 0
11 -116.08 226.4 19.96 204.2 0.915 0 0 0
11 -106.18 -224.6 31.04 337.5 1.414 0 0 0
11 60.28 182.15 123.18 163.8 1.312 0 0 0
7 125.01 241.8 -6.5 193.8 1.153 0 0 0
6 -30.89 -339.15 -6.5 333.4 0.753 0 0 0
9 -55.55 -330.15 -6.5 24.6 1.321 0 0 0
9 -321.26 -152.45 -6.5 244 1.224 0 0 0
8 -334.49 -143.19 -6.5 24.8 1.039 0 0 0
6 272.46 -176.87 3.85 211.4 0.62 0 0 0
9 302 75.45 3.52 113.3 1.009 0 0 0
8 312.37 74 -6.5 100.2 0.661 0 0 0
6 251.26 143.84 5.54 66.1 0.741 0 0 0
8 282.83 122.93 -6.5 88 0.722 0 0 0
7 -287.05 -185.35 -6.5 42.9 0.901 0 0 0
7 -345.52 -63.48 -6.5 325.9 1.517 0 0 0
9 -325.98 -77.96 -6.5 99.2 1.152 0 0 0
8 100.46 230.4 16.41 174.1 1.392 0 0 0
9 -331.97 -116.1 -6.5 104.3 1.38 0 0 0
8 -305.69 -146.24 -6.5 329.1 0.881 0 0 0
9 -227.45 172.43 -6.5 12.5 1.199 0 0 0
8 298.97 65.35 15.58 196.4 1.351 0 0 0
8 327.14 -5.13 -6.5 123.2 0.898 0 0 0
8 271.01 -189.67 -6.5 44.1 1.046 0 0 0
9 10.55 -321.28 -6.5 137.3 1.435 0 0 0
7 316.81 -74.89 10.23 292.3 1.086 0 0 0
6 -127.18 234.17 -6.5 335.6 0.983 0 0 0
9 208.62 -257.57 -6.5 74.5 1.099 0 0 0
7 -27.05 255.76 -6.5 36.3 1.345 0 0 0
9 301.86 70.38 8.07 74.8 1.326 0 0 0
8 318.12 11.15 -6.5 287.8 0.673 0 0 0
8 260.29 -194.69 -4.14 85 1.21 0 0 0
8 322.4 23.75 -6.5 34 1.597 0 0 0
7 -53.29 -322.86 -6.5 285.4 1.426 0 0 0
9 301.27 100.63 -6.5 295.5 1.144 0 0 0
7 276.92 -201.95 -6.5 177.1 1.072 0 0 0
9 -340.1 13.37 -6.5 249.4 0.639 0 0 0
7 -57.62 253.51 -6.5 39.5 1.212 0 0 0
7 320.8 -114.37 -6.5 203.7 0.705 0 0 0
9 319.89 72.59 -6.5 113.1 1.554 0 0 0
6 76.14 253.09 -6.5 329.5 1.205 0 0 0
6 -210.57 183.23 1.81 187.7 1.359 0 0 0
8 152.45 -279.94 -6.5 35.8 1.589 0 0 0
8 162.18 -294.74 -6.5 138.3 1.284 0 0 0
8 292.33 80.89 17.56 207.5 0.849 0 0 0
22 -303.99 -34.28 0.9 184 1 0 0 0
22 -319.95 -35.4 0.9 184 1 0 0 0
22 -335.91 -36.51 0.9 184 1 0 0 0
22 -351.87 -37.63 0.9 184 1 0 0 0
22 -367.83 -38.74 0.9 184 1 0 0 0
15 -311.62 -39.82 4.3 274 1 0 0 0
13 -311.43 -42.52 14.15 0 1.3 0 0 12
15 -370.18 -33.9 4.3 94 1 0 0 0
13 -370.37 -31.2 14.15 0 1.3 0 0 12
5 -329.59 -40.88 4.4 0 1 0 0 0
5 -348.22 -32.56 4.4 0 1 0 0 0
5 -365.5 -43.39 4.4 0 1 0 0 0
24 -339.67 -40.18 4.55 0 1 0 0 0
26 -320.19 -32 4.5 14 1.1 0 0 0
30 46 -66 0.9 20 1 0 0 0
30 14 -78 0.9 -14 0.95 0 0 0
30 74 -46 0.9 60 1.05 0 0 0
30 58 -92 14.73 40 0.8 7 3 0
30 26 -108 18.27 -24 0.8 -6 5 0
21 82 -84 56.12 30 1 0 0 0
14 44 -93 7.23 20 1 0 0 0
25 38 -101 7.96 0 1.2 0 0 0
27 34 -100 8.28 40 1.1 0 0 0
28 50 -86 6.54 0 1 0 0 40
15 -250 -86 15.41 40 1 0 0 0
13 -247.93 -84.26 25.26 0 1.3 0 0 12
15 -122 -180 53.37 200 1 0 0 0
13 -124.54 -180.92 63.22 0 1.3 0 0 12
15 146 -30 102.22 180 1 0 0 0
13 143.3 -30 112.07 0 1.3 0 0 -1
13 4 164 180.4 0 1.6 0 0 60
31 0 0 0 0 1 0 0 0
32 0 0 0 0 1 0 0 0
33 0 0 0 0 1 0 0 0
34 0 0 0 0 1 0 0 0
]] -- piece, x, y, z, yaw, scale, tilt, lean, light (0 none, -1 a dark lamp, else its strength), 1 = belongs to what rises
local SEA, WIDE, DEEP = -3000, 1600, 40
local RING = nil -- a ring of water instead of a square: from, to, and how far the still dark surface reaches beyond
local function flood(material) -- in blocks of 400, or the call is refused as too large
	if RING then
		for x = -RING[2] + 200, RING[2] - 200, 400 do for z = -RING[2] + 200, RING[2] - 200, 400 do
			local d = math.sqrt(x * x + z * z)
			if d > RING[1] and d < RING[2] then
				workspace.Terrain:FillBlock(CFrame.new(ORIGIN.X + x, SEA - DEEP / 2, ORIGIN.Z + z), Vector3.new(400, DEEP, 400), material)
			end
		end end
		return
	end
	local n = WIDE / 400
	for i = 1, n do for k = 1, n do
		workspace.Terrain:FillBlock(CFrame.new(ORIGIN.X + (i - 0.5 - n / 2) * 400, SEA - DEEP / 2, ORIGIN.Z + (k - 0.5 - n / 2) * 400), Vector3.new(400, DEEP, 400), material)
	end end
end
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local home = workspace:FindFirstChild("Below") or Instance.new("Folder")
home.Name, home.Parent = "Below", workspace
local old = home:FindFirstChild("Below_" .. NAME)
if undo then
	if old then old.Parent = nil end
	flood(Enum.Material.Air)
	log(TITLE .. " taken out")
	return done(NAME)
end
local lib = ServerStorage:FindFirstChild("BelowLibrary")
assert(lib, "run 1_library.lua first")
local bank, plates = lib.Pieces, lib.Surfaces
-- 1. everything there? otherwise nothing is laid
local gone = {}
for _, p in PIECES do if not bank:FindFirstChild(p) then table.insert(gone, p) end end
assert(#gone == 0, "missing in the library: " .. table.concat(gone, ", "))
local function lit(a): boolean -- has this surface a picture of where it glows?
	local ok, mask = pcall(function() return a.EmissiveMaskContent end)
	return ok and mask ~= nil and mask ~= Content.none
end
-- 2. the pieces of this island in its own skin, each made once
local ready = {}
for _, name in PIECES do
	local set = {}
	for _, src in bank[name]:GetChildren() do
		local part = src:Clone()
		local s = part:GetAttribute("Surface")
		local look = SKIN[s] or s
		local plate = plates:FindFirstChild(look)
		if plate then
			local a = plate:FindFirstChildOfClass("SurfaceAppearance")
			if a then
				a:Clone().Parent = part
				if look == "core_fire" and not lit(a) then -- the picture came in without its glow: plain glowing colour instead
					part:FindFirstChildOfClass("SurfaceAppearance").Parent = nil
					part.Material, part.Color = Enum.Material.Neon, Color3.fromRGB(255, 120, 40)
				end
			else part.TextureID = plate.TextureID end
		elseif part.Material ~= Enum.Material.Neon and s ~= "Body" then
			error("no surface " .. look .. " for " .. name)
		end
		part:SetAttribute("Surface", nil)
		table.insert(set, { part = part, at = src.CFrame, size = src.Size, glow = s == "Glow" or s == "Pane", green = s == "green" })
	end
	ready[name] = set
end
-- 3. lay it
local model = Instance.new("Model")
model.Name = "Below_" .. NAME
model:SetAttribute("Title", TITLE)
local origin = CFrame.new(ORIGIN) * CFrame.Angles(0, math.rad(TURN), 0)
local parts, lights, strongest, best = 0, 0, 0, nil
local rising -- what rises and sinks as one: everything in it hangs on one anchored root
for line in string.gmatch(LAY, "[^\n]+") do
	local w = string.split(line, " ")
	local name = PIECES[tonumber(w[1]) :: number]
	local n = {}
	for i = 2, #w do n[i - 1] = tonumber(w[i]) end
	local x, y, z, yaw, scale, tilt, lean, light, rises = table.unpack(n)
	local here = origin * CFrame.new(x, z, -y) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(0, 0, -math.rad(lean)) * CFrame.Angles(math.rad(tilt), 0, 0)
	local holder, green = nil, false
	for _, r in ready[name] do
		local part = r.part:Clone()
		part.Size = r.size * scale
		part.CFrame = here * (r.at - r.at.Position + r.at.Position * scale)
		if r.glow and light <= 0 then part.Material, part.Color = Enum.Material.Glass, Color3.fromRGB(38, 34, 30) end
		if rises == 1 then
			if not rising then
				rising = Instance.new("Model")
				rising.Name = "Rising"
				local root = Instance.new("Part")
				root.Name, root.Size, root.Transparency = "Root", Vector3.one, 1
				root.Anchored, root.CanCollide, root.CanTouch, root.CanQuery = true, false, false, false
				root.CFrame = origin
				root.Parent = rising
				rising.PrimaryPart = root
				rising.Parent = model
			end
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = rising.PrimaryPart, part
			weld.Parent = part
			part.Anchored, part.Massless = false, true
			part.Parent = rising
		else part.Parent = model end
		parts += 1
		if holder == nil or r.glow or r.green then holder = part end
		if r.green then green = true end
	end
	if light > 0 and holder then
		local big = light >= 100
		local lamp = Instance.new("PointLight")
		lamp.Name = "Lamp"
		lamp.Color = if green then Color3.fromRGB(120, 215, 130) else Color3.fromRGB(255, 190, 120)
		lamp.Range = math.clamp(16 + 3.2 * math.sqrt(light), 18, 60)
		lamp.Brightness = if big then 2 else 1.3
		lamp.Shadows = false
		lamp.Parent = holder
		lights += 1
		if light > strongest then strongest, best = light, lamp end
	end
end
for _, f in {  } do -- fires that belong to no lamp: x, y, z, range, green?
	local seat = Instance.new("Part")
	seat.Name, seat.Size, seat.Transparency = "Fire", Vector3.one, 1
	seat.Anchored, seat.CanCollide, seat.CanTouch, seat.CanQuery = true, false, false, false
	seat.CFrame = origin * CFrame.new(f[1], f[3], -f[2])
	seat.Parent = model
	local lamp = Instance.new("PointLight")
	lamp.Name = "Fire"
	lamp.Color = if f[5] then Color3.fromRGB(120, 215, 130) else Color3.fromRGB(255, 150, 70)
	lamp.Range, lamp.Brightness, lamp.Shadows = f[4], 2.2, false
	lamp.Parent = seat
	lights += 1
	if f[4] * 10 > strongest then strongest, best = f[4] * 10, lamp end
end
if best then best.Shadows = true end -- the one light of the island that throws shadows
local function slab(name, y, size, x, z, solid)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanTouch, p.CastShadow, p.CanCollide, p.CanQuery = name, true, false, false, solid, solid
	p.Size, p.Color, p.Material = Vector3.new(size, 4, size), Color3.fromRGB(12, 7, 5), solid and Enum.Material.Slate or Enum.Material.Glass
	p.Reflectance = solid and 0 or 0.12
	p.CFrame = CFrame.new(ORIGIN.X + x, y, ORIGIN.Z + z)
	p.Parent = model
end
if RING then -- the floor under the ring, and far off, where water is not loaded, its still surface
	for x = -2400, 2400, 1600 do for z = -2400, 2400, 1600 do slab("SeaFloor", SEA - DEEP - 2, 1600, x, z, true) end end
	local n = math.ceil(RING[3] / 1000)
	for i = 1, n do for k = 1, n do slab("FarWater", SEA - 10, 2000, (i - 0.5 - n / 2) * 2000, (k - 0.5 - n / 2) * 2000, false) end end
	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer -- BelowServer adds whoever is in the hall
end
for i = -1, RING and -2 or 1, 2 do for k = -1, 1, 2 do -- the sea's floor, so that nobody falls out of the world
	local floor = Instance.new("Part")
	floor.Name, floor.Anchored, floor.CanTouch, floor.CastShadow = "SeaFloor", true, false, false
	floor.Size, floor.Color, floor.Material = Vector3.new(WIDE / 2, 4, WIDE / 2), Color3.fromRGB(8, 12, 14), Enum.Material.Slate
	floor.CFrame = CFrame.new(ORIGIN.X + i * WIDE / 4, SEA - DEEP - 2, ORIGIN.Z + k * WIDE / 4)
	floor.Parent = model
end end
if old then old.Parent = nil end
model.Parent = home
flood(Enum.Material.Water)
log(("%s: %d parts, %d lights"):format(TITLE, parts, lights))
return done(NAME)

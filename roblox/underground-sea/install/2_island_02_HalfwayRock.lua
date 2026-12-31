-- Elysium, the underground sea: Halfway Rock. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "HalfwayRock", "Halfway Rock", Vector3.new(1130, -3000, -2525), 0
local SKIN = {  }
local PIECES = { "BellFrame", "Bollard", "Boulder1", "Boulder2", "Boulder3", "Boulder4", "BrassScales", "ChartTable", "FishRack", "Gallery", "Gate", "HangingLamp", "HullBench", "IronStove", "KeeperCot", "KeeperHouse", "Ladder", "LampHook", "LampPost", "Lectern", "LiftBasket", "LiftBoom", "LiftFoot", "Needle", "NetFrame", "OilFlask", "OilStore", "OverdueBoard", "PierBay", "RockFace1", "RockFace2", "RockFace3", "RockFace4", "RockStep1", "RockStep2", "RockStep3", "RopeBridge", "RopeCoil", "RopeHead", "RowBoat", "SeaBarrel", "SeaCrate", "SeaSack", "ShipLantern", "ShipRib", "ShoreFire", "Spire", "Strakes", "Tower", "TowerStair", "Undercroft", "WreckStall", "halfway-rock.Ground1", "halfway-rock.Ground2", "halfway-rock.Ground3", "halfway-rock.Ground4" }
local LAY = [[
49 10 5 46 0 1 0 0 0
50 10 5 46 0 1 0 0 0
10 10 5 46 0 1 0 0 0
45 51.33 16.85 45.24 196 1.48 0 12 0
45 29.63 46.57 45.01 244.7 1.3 0 15 0
48 16.06 59.34 70 173.6 1.35 6 0 0
48 16.06 59.34 87 173.6 1.35 6 0 0
45 1.92 46.45 44.75 281 1.6 0 9 0
45 -26.12 22.7 45.03 333.9 1.42 0 9 0
45 -32.51 -8.09 44.62 377.1 1.55 0 11 0
45 -9.81 -25.06 45.24 416.6 1.28 0 16 0
45 45.3 -16.14 44.97 509.1 1.62 0 9 0
24 102 65 12 0 1 0 0 0
39 102 65 143.6 0 1 0 0 0
37 10 5 46 0 1 0 0 0
22 10 5 46 0 1 0 0 0
23 -35 -77 6 -28 1 0 0 0
21 -35 -77 98 -28 1 0 0 0
51 10 5 46 0 1 0 0 0
11 20 -50.5 8.2 2 1 0 0 0
17 131 -47 5.6 20 1.05 0 0 0
35 9 -53 5 95 0.62 0 0 0
34 31.5 -53 5 85 0.62 0 0 0
6 20 -50 25.5 20 0.95 0 0 0
19 -52 -70 6 -60 1 0 0 0
12 -50.65 -72.34 15.95 0 1.35 0 0 0
19 8 -66 6.87 60 1 0 0 0
12 9.35 -63.66 16.82 0 1.35 0 0 0
19 40 -70 9.29 120 1 0 0 0
12 38.65 -67.66 19.24 0 1.35 0 0 0
19 128 -28 25.08 -60 1 0 0 0
12 129.35 -30.34 35.03 0 1.35 0 0 0
12 9.5 9 27.82 0 1.62 0 0 0
12 -1.3 -4.1 41.82 0 1.62 0 0 0
12 12.6 -55.6 23.42 0 1.62 0 0 0
12 95.6 73 153.82 0 1.62 0 0 0
18 -1.3 -4.1 39 219 1 0 0 0
18 12.6 -55.6 20.6 90 1.2 0 0 0
40 2 -4 8.4 70 0.8 0 0 0
41 18 18 7.4 0 1.2 0 0 0
42 21 14 7.4 30 1.15 0 0 0
20 10 20 7.4 180 1 0 0 0
16 -98 4 30.2 8 1 0 0 0
27 98 -8 25.4 -7 1 0 0 0
26 86.25 -18.35 28.28 0 1 0 0 0
26 88.14 -18.58 28.28 0 1 0 0 0
26 90.02 -18.81 28.28 0 1 0 0 0
26 91.91 -19.04 28.28 0 1 0 0 0
26 95.68 -19.5 28.28 0 1 0 0 0
26 97.57 -19.73 28.28 0 1 0 0 0
26 99.45 -19.97 28.28 0 1 0 0 0
26 101.34 -20.2 28.28 0 1 0 0 0
26 107 -20.89 28.28 0 1 0 0 0
29 -186.39 -66.12 0.9 212 1 0 0 0
29 -199.96 -74.6 0.9 212 1 0 0 0
29 -213.53 -83.08 0.9 212 1 0 0 0
29 -227.1 -91.56 0.9 212 1 0 0 0
29 -240.67 -100.03 0.9 212 1 0 0 0
29 -254.24 -108.51 0.9 212 1 0 0 0
29 -267.8 -116.99 0.9 212 1 0 0 0
29 -281.37 -125.47 0.9 212 1 0 0 0
19 -187.35 -60.82 4.3 212 1 0 0 0
19 -224.45 -95.8 4.3 32 1 0 0 0
12 -222.16 -94.37 14.25 0 1.35 0 0 0
19 -270.45 -112.75 4.3 212 1 0 0 0
12 -272.74 -114.18 14.25 0 1.35 0 0 0
19 -285.51 -133.95 4.3 32 1 0 0 0
12 -283.22 -132.52 14.25 0 1.35 0 0 0
2 -200.81 -69.47 4.4 0 1 0 0 0
2 -214.38 -89.27 4.4 0 1 0 0 0
2 -241.51 -94.9 4.4 0 1 0 0 0
2 -255.08 -114.7 4.4 0 1 0 0 0
2 -285.61 -122.46 4.4 0 1 0 0 0
38 -276.71 -125.39 4.55 0 1 0 0 0
41 -242.15 -105.21 4.55 0 1.2 0 0 0
41 -245.42 -106.78 4.55 40 1.2 0 0 0
42 -245.76 -103.21 4.55 220 1.15 0 0 0
42 -208.65 -75.78 4.55 200 1.265 0 0 0
38 -210.48 -77.4 4.55 0 0.9 0 0 0
40 -225.88 -78.41 0.1 215 1 0 0 0
40 -148 -96 0.26 60 1 0 0 0
40 -160 -22 9.54 150 1 0 0 0
19 -118 -14 29.57 60 1 0 0 0
12 -116.65 -11.66 39.52 0 1.35 0 0 0
19 -60 -14 29.95 -40 1 0 0 0
12 -57.93 -15.74 39.9 0 1.35 0 0 0
19 -40 -26 39.57 -60 1 0 0 0
12 -38.65 -28.34 49.52 0 1.35 0 0 0
19 24 -31 45.09 -80 1 0 0 0
12 24.47 -33.66 55.04 0 1.35 0 0 0
19 66 -22 28.67 -100 1 0 0 0
12 65.53 -24.66 38.62 0 1.35 0 0 0
19 80 -24 28.29 -60 1 0 0 0
12 81.35 -26.34 38.24 0 1.35 0 0 0
41 80 -21 26 0 1.2 0 0 0
41 83.6 -22.4 26.77 20 1.2 0 0 0
41 81.6 -25 28.39 50 1.2 0 0 0
42 116 -24 25.13 15 1.15 0 0 0
42 119.6 -23 24.97 40 1.035 0 0 0
41 113 -25 25.22 0 1.2 0 0 0
25 -140 -14 29.53 30 1.1 0 0 0
25 -122 -84 8.82 75 1.1 0 0 0
41 -76 -13 30.4 0 1.2 0 0 0
42 -72 -12 30.28 30 1.15 0 0 0
38 -82 -14 30.22 0 1 0 0 0
20 -6 -31 45.23 -10 1 0 0 0
41 44 -24 42.27 0 1.2 0 0 0
42 47 -20 46.11 10 1.15 0 0 0
31 177.65 4.3 3.4 75.2 0.42 0 0 0
31 187.05 30.72 3.4 87.1 0.463 0 0 0
32 178.44 56.23 3.4 105.9 0.42 0 0 0
33 174.66 90.18 3.4 115.5 0.42 0 0 0
30 150 106.29 3.4 131.2 0.462 0 0 0
31 119.13 133.67 3.4 157.7 0.462 0 0 0
31 91.52 140.12 3.4 148.2 0.536 0 0 0
30 51.39 148.63 3.4 173 0.42 0 0 0
31 12.26 150.3 3.4 170 0.42 0 0 0
30 -11.3 147.02 3.4 181.6 0.42 0 0 0
30 -47.44 148.28 3.4 205.6 0.42 0 0 0
30 -85.25 144.97 3.4 196.9 0.42 0 0 0
31 -112.43 123.67 3.4 221.9 0.714 0 0 0
31 -138.46 106.07 3.4 217.4 0.42 0 0 0
31 -156.97 75.83 3.4 227.9 0.42 0 0 0
31 -168.79 62.76 3.4 249.3 0.42 0 0 0
30 -185.69 36.4 3.4 249.4 0.42 0 0 0
30 -187.85 13.01 3.4 267 0.42 0 0 0
30 -82.51 -127.49 3.4 326.5 0.42 0 0 0
31 -57.3 -128.98 3.4 336.6 0.42 0 0 0
30 -13.76 -129.78 3.4 347.7 0.42 0 0 0
31 14.55 -131.96 3.4 377.9 0.42 0 0 0
31 58.2 -129.93 3.4 372.6 0.42 0 0 0
30 87.51 -119.46 3.4 375.4 0.42 0 0 0
30 112.21 -106.41 3.4 403.4 0.42 0 0 0
31 144.76 -91.43 3.4 413.2 0.42 0 0 0
30 163.09 -65.1 3.4 423 0.42 0 0 0
30 176.12 -47.85 3.4 435.3 0.42 0 0 0
31 181.35 -13.59 3.4 437.1 0.42 0 0 0
35 123.93 25 11 185.1 1.107 0 0 0
36 0.05 121 7.32 185.6 1.154 0 0 0
34 -25 67.98 18.91 -94.4 0.954 0 0 0
34 108.97 52.23 12.01 103.9 1.145 0 0 0
35 8 53 32.57 177.1 1.069 0 0 0
36 64.91 -3.58 24.02 117.4 1.041 0 0 0
34 100.95 72.31 19.18 110.3 0.933 0 0 0
36 -40.27 48.96 18.51 196 1.067 0 0 0
34 -124.01 41 8.74 177.5 1.265 0 0 0
35 100.9 96.43 19.91 115.3 1.172 0 0 0
34 137 -28 7.75 87.5 1.049 0 0 0
35 -79.92 45 19.05 182.5 0.877 0 0 0
36 64.82 27.42 17.36 54 1.104 0 0 0
35 168.96 88.29 -0.67 106.2 1.036 0 0 0
34 40.25 112.97 14.07 161.3 1.166 0 0 0
35 -120.99 72.13 5.36 258.3 1.151 0 0 0
35 -20.99 95.87 19.05 -74.3 1.191 0 0 0
34 -104.65 112.76 3.39 217 1.006 0 0 0
35 83.83 16.99 13.07 196.2 0.928 0 0 0
35 48.5 52.87 33.08 151.8 1.056 0 0 0
34 -140.79 -3.38 12.45 240.7 1.072 0 0 0
36 100.34 31.06 11.49 13.9 1.043 0 0 0
35 -48.91 28.41 25.27 253.8 1.002 0 0 0
36 72.11 112.99 12.54 178.4 0.982 0 0 0
34 119.93 -53 4.44 -3 1.239 0 0 0
36 -40.94 7.65 20.73 -65.5 1.14 0 0 0
35 -59.84 112.99 5.31 175.1 1.175 0 0 0
35 156.19 15.02 4.85 9.9 0.6 0 0 0
34 -144.99 20.17 9.99 262.9 1.21 0 0 0
35 172.99 44.12 -0.41 91.7 1.036 0 0 0
34 141 -0.03 6.9 79.7 1.133 0 0 0
35 -120.97 96.23 5 259.8 1.172 0 0 0
5 -10.98 139.78 5.52 355.1 0.574 0 0 0
4 -146.6 -97.17 -1.9 41.5 0.928 0 0 0
5 104.51 107.96 13.49 35.1 0.676 0 0 0
4 -82.32 -46.18 7.4 117.7 0.839 0 0 0
6 157.18 52.8 10.77 78.5 0.969 0 0 0
3 8.11 67.94 33.07 171.7 1.028 0 0 0
4 35.3 101.68 32.4 353 1.117 0 0 0
5 -22.13 -99.15 5.27 249.4 0.801 0 0 0
6 59.79 144.92 1.6 184.1 1.37 0 0 0
4 133.39 -105.11 -9.33 315.6 1.596 0 0 0
5 -77.04 49.78 19.02 223.2 1.07 0 0 0
5 -171.14 26.51 4.82 111.5 1.161 0 0 0
5 -168.68 -6.55 8.67 223 0.758 0 0 0
3 -97.69 131.73 3.87 125.6 0.595 0 0 0
5 -95.59 146.5 -9.92 16.4 1.048 0 0 0
5 167.05 -74.07 -9.77 356.2 0.881 0 0 0
4 22.69 -103.72 5.12 112.6 1.072 0 0 0
5 -206.96 -65.42 -3.36 344.6 1.296 0 0 0
3 58.63 84.85 33.23 22.3 0.849 0 0 0
5 111.86 -85.25 4.83 2.5 1.021 0 0 0
3 -83.14 -39.38 11.1 159.6 0.951 0 0 0
3 45.94 152.83 -5.24 69 0.815 0 0 0
3 -120.15 -97.91 3.71 80.4 0.415 0 0 0
3 -8.79 57.28 33.04 34.1 0.659 0 0 0
6 -101.88 -95.34 5.53 257.9 0.759 0 0 0
5 -185.92 -10.55 8.01 30.2 0.659 0 0 0
5 -105.54 69.45 19.3 324.6 0.833 0 0 0
5 111.31 73.17 16.83 110.1 0.463 0 0 0
6 -60.65 -99.99 5.52 258.1 0.357 0 0 0
3 108.45 -57.83 4.86 216.8 0.705 0 0 0
4 145.86 99.22 8.46 252.5 1.144 0 0 0
5 -160.51 21.62 5.78 195.2 0.444 0 0 0
5 -39.72 -113.93 5.25 349.9 0.59 0 0 0
3 -54.53 128.66 4.76 98.6 1.093 0 0 0
4 84.3 -52.08 6.51 262.9 1.162 0 0 0
4 89.14 -81.63 4.57 39.6 1.086 0 0 0
4 -193.43 -5.41 7.33 303.1 0.888 0 0 0
4 -99.97 121.2 4.9 57.4 0.378 0 0 0
5 -45.25 122.49 4.82 140.4 0.843 0 0 0
6 132.45 10.57 23.84 220.3 0.984 0 0 0
3 177.16 94.77 -2.14 157.2 1.5 0 0 0
5 164.95 -71.28 -6.92 78.8 1.514 0 0 0
5 -53.55 -125.61 1.4 10.4 1.373 0 0 0
5 -85.39 96 19.75 290.1 0.52 0 0 0
5 30.09 -110.89 5.16 203.4 1.123 0 0 0
3 -71.88 36.34 28.7 44 0.683 0 0 0
5 -195.52 -95.49 -3.95 208.9 0.946 0 0 0
4 38.93 113.04 30.39 28.5 0.431 0 0 0
3 -34.93 -124.79 5.31 140.4 0.406 0 0 0
3 113.13 -59.79 4.42 103.4 0.981 0 0 0
5 -12.29 -126.01 1.84 296.8 1.149 0 0 0
6 -95.75 24.87 29.74 216.5 0.808 0 0 0
5 69.73 34.59 32.79 198.2 0.787 0 0 0
5 -70.16 55.31 18.96 163 0.421 0 0 0
3 -123.31 31.79 28.85 106.9 0.919 0 0 0
3 -188.33 41.09 -2.72 161.2 0.782 0 0 0
3 -20.75 -139.44 -7.69 219.6 1.647 0 0 0
4 -119.45 40.65 15.5 170.8 0.65 0 0 0
4 81.05 -64.05 5.62 117.6 0.428 0 0 0
3 -81.16 -118.53 4.62 186.1 0.857 0 0 0
4 80.99 49.39 33.23 338.7 0.486 0 0 0
5 -175.97 67.2 -9.36 141.7 1.136 0 0 0
6 -161.77 29.97 5.95 287.5 0.355 0 0 0
6 -54.28 21.95 29.46 15.7 0.798 0 0 0
3 123.59 83.6 10.97 233.3 0.71 0 0 0
4 -40.1 -112.62 4.89 110.3 0.886 0 0 0
5 190.04 2.88 -8.71 330.2 0.953 0 0 0
5 157.49 66.72 11.21 244.9 1.114 0 0 0
5 -30.93 -102.19 4.61 348.4 0.972 0 0 0
6 -76.97 130.56 5.22 358.5 0.536 0 0 0
6 131.11 -12.88 24.03 108 0.997 0 0 0
3 160.99 -63.75 1.61 57.7 1.029 0 0 0
3 19.69 -95.61 5.25 74.5 0.986 0 0 0
5 -99.37 36.47 28.59 266.8 1.037 0 0 0
3 78.14 23.87 14.85 310.9 0.641 0 0 0
4 -39.05 58.07 19.02 36.1 0.408 0 0 0
5 -62.55 84.64 19.54 44.3 0.64 0 0 0
3 85.43 132.34 4.76 175.7 1.041 0 0 0
5 -67.08 33.31 28.97 150 0.421 0 0 0
4 142.37 92.04 11.52 264.9 0.505 0 0 0
3 -62.18 25.85 28.98 327.3 1.14 0 0 0
5 165.32 82.48 11.28 195.9 0.933 0 0 0
5 35.38 -86.85 4.85 174.8 0.828 0 0 0
5 77.09 -3.38 23.96 32.1 1.033 0 0 0
3 115.8 -58.86 4.9 116.6 0.419 0 0 0
6 -127.52 96.15 5.52 88 0.668 0 0 0
3 150.38 56.85 10.65 270.5 0.927 0 0 0
3 -62.6 86.86 19.15 5.5 1.068 0 0 0
3 172.16 -10.63 4.61 21.1 1.059 0 0 0
6 139.7 -75.3 5.11 109 0.743 0 0 0
3 -41.08 44.41 27.37 248.7 1.196 0 0 0
5 2.45 53.52 37.31 137.7 1.074 0 0 0
4 -100.68 -101.51 5.27 127.7 0.677 0 0 0
47 176 34 0 130 0.62 0 0 0
47 -96 112 0 70 0.7 0 0 0
47 -206 40 0 200 0.4 0 0 0
47 150 -108 0 60 0.36 0 0 0
47 62 112 0 250 1 0 0 0
46 -174.09 -38.3 8.8 20 1 0 0 40
42 -175.63 -44.55 9.35 -54.9 1 0 0 12
44 -175.63 -44.55 11.77 -66.9 1.15 0 0 12
41 -171.99 -45.62 9.54 30 1 0 0 12
43 -176.23 -41.9 9.2 -100.9 1 0 0 12
41 -181.41 -23.27 9 100 1 0 0 12
42 -178.76 -20.24 9.2 -90.9 1 0 0 12
13 -179.48 -31.92 8.5 -46.9 1 0 0 12
1 -162.03 -36.46 9.04 -76.9 1 0 0 12
28 -165.92 -28.28 9.54 -58.9 1 0 0 12
9 -174.03 -21.67 9.41 -40.9 1 0 0 12
25 -161.76 -15.84 9.11 -52.9 1 0 0 12
52 -160.25 -46.21 9.31 -94.9 1 0 0 12
7 -161.7 -44.48 12.39 -94.9 1 0 0 12
26 -161.99 -46.66 12.39 -74.9 1 0 0 -1
26 -161.77 -47.59 12.39 -109.9 1 0 0 -1
43 -161.95 -49.68 12.39 -94.9 0.7 0 0 12
41 -160.71 -39.95 9.21 0 1 0 0 12
19 -170.73 -25.08 9.58 -30 1 0 0 12
12 -168.39 -26.43 17.28 -70.9 1 0 0 12
14 -108.56 10.19 31.7 18 1 0 0 14
20 -103.62 6.64 31.7 28 1 0 0 12
8 -97.23 8.55 31.7 10 1 0 0 12
13 -96.5 4.82 31.7 5 1 0 0 12
15 -88.48 12.41 31.7 5 1 0 0 12
42 -86 6.29 31.7 -6 1 0 0 12
44 -86 6.29 34.12 16 1 0 0 -1
41 -110.87 5.02 31.7 8 1 0 0 12
43 -109.43 1.99 31.7 -12 1 0 0 12
42 -112.32 0.98 31.7 20 1 0 0 12
26 -95.03 9.47 34.6 -2 1 0 0 -1
12 -98.9 7.51 38.7 8 1.1 0 0 12
53 0 0 0 0 1 0 0 0
54 0 0 0 0 1 0 0 0
55 0 0 0 0 1 0 0 0
56 0 0 0 0 1 0 0 0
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

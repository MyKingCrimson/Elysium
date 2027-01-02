-- Elysium, the underground sea: Rope Harbour. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "RopeHarbour", "Rope Harbour", Vector3.new(-12400, -3000, -2400), 0
local SKIN = { rock = "basalt", shore = "basalt_foot" }
local PIECES = { "BellFrame", "Bollard", "Boulder1", "Boulder2", "Boulder3", "Boulder4", "BrassScales", "CargoFloor", "ChartRoomOne", "ChartTable", "ClimberBasket", "Deck", "FishRack", "Flight", "FlightLeft", "HangingLamp", "HouseCrookedOne", "HouseHullDark", "HouseHullOne", "HouseHungOne", "HouseLoftDark", "HouseLoftOne", "HouseNarrowDark", "HouseNarrowOne", "HouseSailDark", "HouseSailOne", "HouseStoreDark", "HouseStoreOne", "HouseTallOne", "HullBench", "IronStove", "KeeperCot", "Ladder", "LampPost", "Lectern", "NetFrame", "OverdueBoard", "PierBay", "Plankway", "QuayBay", "Rail", "RopeCoil", "RopeFall", "RopeNet", "RopeSpan", "RowBoat", "SeaBarrel", "SeaCrate", "SeaSack", "ShoreFire", "ShrineShelves", "SlipCart", "SlipTrack", "WarmRoom", "Washing", "WinchStage", "WinchWheel", "WreckStall", "rope-harbour.BasaltA", "rope-harbour.BasaltB", "rope-harbour.BasaltBack", "rope-harbour.BasaltC", "rope-harbour.BasaltD", "rope-harbour.Floor1", "rope-harbour.Floor2", "rope-harbour.Floor3", "rope-harbour.Floor4", "rope-harbour.Floor5", "rope-harbour.NeedleRoof", "rope-harbour.SlipRock" }
local LAY = [[
14 -152 14.05 8.02 0 1 0 0 0
15 128 55.99 36.02 0 1 0 0 0
14 -62 98.06 64.02 0 1 0 0 0
15 152 122.05 92.02 0 1 0 0 0
28 -20 25.42 8 -1.8 1 0 0 0
16 -11 16.02 16.6 0 1.2 0 0 -1
25 40 26.27 8 -2.3 1 0 0 0
16 47.2 18.37 16.6 0 1.2 0 0 12
22 -183.5 2.86 8 14.4 1 0 0 0
16 -176.66 -5.54 16.6 0 1.2 0 0 -1
24 -165.11 7.28 8 13.7 1 0 0 0
16 -160.43 -1.62 16.6 0 1.2 0 0 -1
18 -83.09 21.95 8 8.5 1 0 0 0
16 -74.45 13.05 16.6 0 1.2 0 0 -1
28 -54.97 23.93 8 4.6 1 0 0 0
16 -45.97 14.53 16.6 0 1.2 0 0 -1
23 0.89 26.1 8 0.2 1 0 0 0
16 5.57 17.2 16.6 0 1.2 0 0 12
24 15.48 26 8 0.4 1 0 0 0
16 20.16 17.1 16.6 0 1.2 0 0 -1
26 73.8 23.9 8 -5.9 1 0 0 0
16 81 16 16.6 0 1.2 0 0 -1
21 110.38 18.84 8 -6.5 1 0 0 0
16 117.22 10.44 16.6 0 1.2 0 0 12
24 142.23 12.55 8 -10.1 1 0 0 0
16 146.91 3.65 16.6 0 1.2 0 0 -1
18 163.14 7.77 8 -13.6 1 0 0 0
16 171.78 -1.13 16.6 0 1.2 0 0 -1
9 0 62.6 36 0 1 0 0 0
28 -182.5 40.15 36 17.7 1 0 0 0
16 -173.5 30.75 44.6 0 1.2 0 0 12
23 -156.94 47.27 36 12.8 1 0 0 0
16 -152.26 38.37 44.6 0 1.2 0 0 -1
26 -136.73 52.67 36 13.2 1 0 0 0
16 -129.53 44.77 44.6 0 1.2 0 0 12
17 -87.76 59.91 36 7.9 1 0 0 0
16 -80.92 51.51 44.6 0 1.2 0 0 -1
19 -62.85 61.85 36 2 1 0 0 0
16 -54.21 52.95 44.6 0 1.2 0 0 -1
24 -39.73 63.28 36 2.3 1 0 0 0
16 -35.05 54.38 44.6 0 1.2 0 0 -1
23 -21.61 63.89 36 -0.1 1 0 0 0
16 -16.93 54.99 44.6 0 1.2 0 0 -1
19 27.22 63.74 36 -0.1 1 0 0 0
16 35.86 54.84 44.6 0 1.2 0 0 -1
27 56.68 61.81 36 -1.8 1 0 0 0
16 65.68 52.41 44.6 0 1.2 0 0 -1
24 138.78 51.26 36 -10 1 0 0 0
16 143.46 42.36 44.6 0 1.2 0 0 -1
26 157.44 48.15 36 -15.3 1 0 0 0
16 164.64 40.25 44.6 0 1.2 0 0 12
23 175.54 42.57 36 -15.7 1 0 0 0
16 180.22 33.67 44.6 0 1.2 0 0 -1
54 28 98.22 64 -1.7 1 0 0 0
25 -115 92.61 64 8.5 1 0 0 0
16 -107.8 84.71 72.6 0 1.2 0 0 12
22 -90.6 95.57 64 4.2 1 0 0 0
16 -83.76 87.17 72.6 0 1.2 0 0 -1
24 0.83 100.1 64 -0.7 1 0 0 0
16 5.51 91.2 72.6 0 1.2 0 0 -1
18 57.46 98.25 64 -2 1 0 0 0
16 66.1 89.35 72.6 0 1.2 0 0 -1
28 100.48 93.29 64 -5.7 1 0 0 0
16 109.48 83.89 72.6 0 1.2 0 0 -1
23 121.1 90.59 64 -9 1 0 0 0
16 125.78 81.69 72.6 0 1.2 0 0 12
26 139.56 88.1 64 -10.7 1 0 0 0
16 146.76 80.2 72.6 0 1.2 0 0 -1
22 160.59 82.9 64 -11.9 1 0 0 0
16 167.43 74.5 72.6 0 1.2 0 0 -1
27 30 133.16 92 -0.7 1 0 0 0
16 39 123.76 100.6 0 1.2 0 0 -1
19 -53 132.56 92 4.2 1 0 0 0
16 -44.36 123.66 100.6 0 1.2 0 0 -1
23 -2.36 134.1 92 -1.6 1 0 0 0
16 2.32 125.2 100.6 0 1.2 0 0 -1
26 55.11 133.42 92 -6.5 1 0 0 0
16 62.31 125.52 100.6 0 1.2 0 0 -1
22 77.38 131.05 92 -3.4 1 0 0 0
16 84.22 122.65 100.6 0 1.2 0 0 -1
23 163.37 115.72 92 -15.9 1 0 0 0
16 168.05 106.82 100.6 0 1.2 0 0 -1
19 27 171.75 120 -3.1 1 0 0 0
16 35.64 162.85 128.6 0 1.2 0 0 -1
27 125.02 161.4 120 -13.2 1 0 0 0
16 134.02 152 128.6 0 1.2 0 0 -1
24 146.86 157.56 120 -12.2 1 0 0 0
16 151.54 148.66 128.6 0 1.2 0 0 -1
24 175.18 150.66 120 -17.5 1 0 0 0
16 179.86 141.76 128.6 0 1.2 0 0 12
31 39 103.82 64.28 0 1 0 0 14
32 18 104.82 64.28 0 1 0 0 0
32 18 92.42 64.28 180 1 0 0 0
30 35 99.62 64.28 160 1 0 0 0
30 32.4 104.02 64.28 30 1 0 0 0
49 25 105.22 64.28 20 1 0 0 0
47 41.4 92.22 64.28 0 1 0 0 0
16 30 98.22 74.4 0 1.3 0 0 16
10 4.6 65.2 36.28 0 1 0 0 0
35 -7.6 67.2 36.28 25 1 0 0 0
30 4.6 61 36.28 0 1 0 0 0
48 -9 57.2 36.28 10 1 0 0 0
7 4.6 65.2 39.18 0 1 0 0 0
16 -1 62.6 46.4 0 1.3 0 0 16
29 134 150.11 120 -15 1 0 0 0
20 -166 50.77 65 16.6 1 0 0 0
39 -139 53.77 64.2 15.6 1 0 0 0
45 -60 28.97 62 6 1 0 0 0
45 20 67.82 91 -8 1 0 0 0
45 95 25.42 61 4 1 0 0 0
45 120 59.68 91 -5 1 0 0 0
45 -20 103.82 118 8 1 0 0 0
45 70 102.15 119 3 1 0 0 0
45 -120 18.68 66 -14 1 0 0 0
45 -150 -35.23 42 24 1 0 0 0
45 40 -16.83 39 -20 1 0 0 0
45 150 -29.23 38 12 1 0 0 0
43 -112 63.99 64.2 317.6 1 0 0 0
43 -40 106.17 92.2 304.5 1 0 0 0
43 52 140.52 120.2 242.5 1 0 0 0
43 172 120.41 120.2 250.2 1 0 0 0
43 -184 8.12 36.2 335.3 1 0 0 0
43 8 143.98 120.2 243.5 1 0 0 0
43 112 97.99 92.2 216.5 1 0 0 0
43 -90 -22.95 8.2 53.4 1 0 0 0
43 196 -45.44 8.2 82.6 1 0 0 0
43 -10 -21.04 8.2 78.9 1 0 0 0
44 -80 61.78 62.8 6 1 0 0 0
44 40 100.77 90.8 -2.6 1 0 0 0
44 130 16.48 34.8 -10.7 1 0 0 0
44 -10 27.56 34.8 0.5 1 0 0 0
44 86 61.12 62.8 -6.5 1 0 0 0
42 -90 38.18 36.1 6.9 1.59 0 0 0
42 -30 80.7 64.1 1.9 1.936 0 0 0
42 60 42.84 36.1 -4.3 1.533 0 0 0
42 100 111.55 92.1 -7.8 1.816 0 0 0
42 150 138.46 120.1 -12.6 1.996 0 0 0
42 -160 -14.31 8.1 13.6 1.612 0 0 0
42 20 5.74 8.1 -1.1 1.711 0 0 0
42 160 -12.16 8.1 -13.6 1.57 0 0 0
12 -191 9.48 36.08 16.6 1 0 0 0
41 -191 9.48 36.08 16.6 1 0 0 0
12 -168.31 15.77 36.08 14.4 1 0 0 0
41 -168.31 15.77 36.08 14.4 1 0 0 0
12 -145.62 21.13 36.08 12.2 1 0 0 0
41 -145.62 21.13 36.08 12.2 1 0 0 0
12 -122.94 25.57 36.08 10 1 0 0 0
41 -122.94 25.57 36.08 10 1 0 0 0
12 -100.25 29.12 36.08 7.8 1 0 0 0
12 -77.56 31.83 36.08 5.8 1 0 0 0
41 -77.56 31.83 36.08 5.8 1 0 0 0
12 -54.88 33.73 36.08 3.8 1 0 0 0
41 -54.88 33.73 36.08 3.8 1 0 0 0
12 -32.19 34.88 36.08 2 1 0 0 0
41 -32.19 34.88 36.08 2 1 0 0 0
12 -9.5 35.36 36.08 0.5 1 0 0 0
41 -9.5 35.36 36.08 0.5 1 0 0 0
12 13.19 35.33 36.08 -0.7 1 0 0 0
41 13.19 35.33 36.08 -0.7 1 0 0 0
12 35.88 34.75 36.08 -2.3 1 0 0 0
41 35.88 34.75 36.08 -2.3 1 0 0 0
12 58.56 33.48 36.08 -4.1 1 0 0 0
41 58.56 33.48 36.08 -4.1 1 0 0 0
12 81.25 31.45 36.08 -6.1 1 0 0 0
41 81.25 31.45 36.08 -6.1 1 0 0 0
12 103.94 28.6 36.08 -8.2 1 0 0 0
41 103.94 28.6 36.08 -8.2 1 0 0 0
12 126.62 24.91 36.08 -10.3 1 0 0 0
41 126.62 24.91 36.08 -10.3 1 0 0 0
12 149.31 20.32 36.08 -12.5 1 0 0 0
41 149.31 20.32 36.08 -12.5 1 0 0 0
12 172 14.81 36.08 -14.8 1 0 0 0
41 172 14.81 36.08 -14.8 1 0 0 0
12 -121 63.9 64.08 9.8 1 0 0 0
41 -121 63.9 64.08 9.8 1 0 0 0
12 -98.46 67.37 64.08 7.7 1 0 0 0
41 -98.46 67.37 64.08 7.7 1 0 0 0
12 -75.92 69.99 64.08 5.6 1 0 0 0
41 -75.92 69.99 64.08 5.6 1 0 0 0
12 -53.38 71.83 64.08 3.7 1 0 0 0
41 -53.38 71.83 64.08 3.7 1 0 0 0
12 -30.85 72.93 64.08 1.9 1 0 0 0
41 -30.85 72.93 64.08 1.9 1 0 0 0
12 -8.31 73.37 64.08 0.4 1 0 0 0
41 -8.31 73.37 64.08 0.4 1 0 0 0
12 14.23 73.31 64.08 -0.8 1 0 0 0
41 14.23 73.31 64.08 -0.8 1 0 0 0
12 36.77 72.71 64.08 -2.4 1 0 0 0
41 36.77 72.71 64.08 -2.4 1 0 0 0
12 59.31 71.42 64.08 -4.2 1 0 0 0
41 59.31 71.42 64.08 -4.2 1 0 0 0
12 81.85 69.38 64.08 -6.2 1 0 0 0
12 104.38 66.54 64.08 -8.2 1 0 0 0
41 104.38 66.54 64.08 -8.2 1 0 0 0
12 126.92 62.85 64.08 -10.4 1 0 0 0
41 126.92 62.85 64.08 -10.4 1 0 0 0
12 149.46 58.29 64.08 -12.5 1 0 0 0
41 149.46 58.29 64.08 -12.5 1 0 0 0
12 172 52.81 64.08 -14.8 1 0 0 0
41 172 52.81 64.08 -14.8 1 0 0 0
12 -61 107.3 92.08 4.3 1 0 0 0
41 -61 107.3 92.08 4.3 1 0 0 0
12 -37.7 108.67 92.08 2.4 1 0 0 0
41 -37.7 108.67 92.08 2.4 1 0 0 0
12 -14.4 109.31 92.08 0.8 1 0 0 0
12 8.9 109.37 92.08 -0.4 1 0 0 0
41 8.9 109.37 92.08 -0.4 1 0 0 0
12 32.2 108.88 92.08 -2 1 0 0 0
41 32.2 108.88 92.08 -2 1 0 0 0
12 55.5 107.69 92.08 -3.9 1 0 0 0
41 55.5 107.69 92.08 -3.9 1 0 0 0
12 78.8 105.7 92.08 -5.9 1 0 0 0
41 78.8 105.7 92.08 -5.9 1 0 0 0
12 102.1 102.86 92.08 -8 1 0 0 0
41 102.1 102.86 92.08 -8 1 0 0 0
12 125.4 99.13 92.08 -10.2 1 0 0 0
41 125.4 99.13 92.08 -10.2 1 0 0 0
12 148.7 94.45 92.08 -12.5 1 0 0 0
41 148.7 94.45 92.08 -12.5 1 0 0 0
12 172 88.81 92.08 -14.8 1 0 0 0
41 172 88.81 92.08 -14.8 1 0 0 0
12 19 143.24 120.08 -1.1 1 0 0 0
41 19 143.24 120.08 -1.1 1 0 0 0
12 41.88 142.48 120.08 -2.8 1 0 0 0
41 41.88 142.48 120.08 -2.8 1 0 0 0
12 64.75 141 120.08 -4.7 1 0 0 0
41 64.75 141 120.08 -4.7 1 0 0 0
12 87.62 138.73 120.08 -6.7 1 0 0 0
12 110.5 135.62 120.08 -8.8 1 0 0 0
12 133.38 131.63 120.08 -11 1 0 0 0
41 133.38 131.63 120.08 -11 1 0 0 0
12 156.25 126.73 120.08 -13.2 1 0 0 0
41 156.25 126.73 120.08 -13.2 1 0 0 0
12 179.12 120.89 120.08 -15.5 1 0 0 0
41 179.12 120.89 120.08 -15.5 1 0 0 0
12 202 114.08 120.08 -17.7 1 0 0 0
41 202 114.08 120.08 -17.7 1 0 0 0
40 -190 -34.23 8.12 16.5 1 0 0 0
40 -166 -27.64 8.12 14.2 1 0 0 0
40 -142 -22.1 8.12 11.8 1 0 0 0
40 -118 -17.59 8.12 9.5 1 0 0 0
40 -94 -14.05 8.12 7.3 1 0 0 0
40 -70 -11.45 8.12 5.1 1 0 0 0
40 -46 -9.73 8.12 3.1 1 0 0 0
40 -22 -8.82 8.12 1.3 1 0 0 0
40 2 -8.6 8.12 -0.1 1 0 0 0
40 26 -8.92 8.12 -1.6 1 0 0 0
40 50 -9.96 8.12 -3.4 1 0 0 0
40 74 -11.82 8.12 -5.5 1 0 0 0
40 98 -14.57 8.12 -7.6 1 0 0 0
40 122 -18.27 8.12 -9.9 1 0 0 0
40 146 -22.96 8.12 -12.2 1 0 0 0
40 170 -28.66 8.12 -14.6 1 0 0 0
40 194 -35.43 8.12 -16.9 1 0 0 0
40 218 -43.28 8.12 -19.3 1 0 0 0
38 -100 -32.24 3.8 270 1 0 0 0
38 -100 -48.24 3.8 270 1 0 0 0
38 -100 -64.24 3.8 270 1 0 0 0
38 -100 -80.24 3.8 270 1 0 0 0
38 -100 -96.24 3.8 270 1 0 0 0
38 -100 -112.24 3.8 270 1 0 0 0
34 -95 -42.24 7.2 0 1 0 0 0
16 -92.3 -42.24 17.05 0 1.3 0 0 12
34 -105 -90.24 7.2 180 1 0 0 0
16 -107.7 -90.24 17.05 0 1.3 0 0 12
34 -95 -116.24 7.2 0 1 0 0 0
16 -92.3 -116.24 17.05 0 1.3 0 0 12
2 -104.8 -54.24 7.3 0 1 0 0 0
2 -95.2 -72.24 7.3 0 1 0 0 0
2 -95.2 -108.24 7.3 0 1 0 0 0
2 -104.8 -118.24 7.3 0 1 0 0 0
42 -96.8 -100.24 7.45 0 1 0 0 0
48 -96.6 -64.24 7.45 30 1.1 0 0 0
47 -96.4 -67.84 7.45 0 1.2 0 0 0
33 -105.9 -78.24 -15.4 90 0.94 0 0 0
38 24 -26.27 3.8 270 1 0 0 0
38 24 -42.27 3.8 270 1 0 0 0
38 24 -58.27 3.8 270 1 0 0 0
38 24 -74.27 3.8 270 1 0 0 0
38 24 -90.27 3.8 270 1 0 0 0
38 24 -106.27 3.8 270 1 0 0 0
38 24 -122.27 3.8 270 1 0 0 0
34 29 -36.27 7.2 0 1 0 0 0
16 31.7 -36.27 17.05 0 1.3 0 0 12
34 19 -84.27 7.2 180 1 0 0 0
16 16.3 -84.27 17.05 0 1.3 0 0 12
34 29 -126.27 7.2 0 1 0 0 0
16 31.7 -126.27 17.05 0 1.3 0 0 12
2 19.2 -48.27 7.3 0 1 0 0 0
2 28.8 -66.27 7.3 0 1 0 0 0
2 28.8 -102.27 7.3 0 1 0 0 0
2 19.2 -128.27 7.3 0 1 0 0 0
42 27.2 -94.27 7.45 0 1 0 0 0
48 27.4 -58.27 7.45 30 1.1 0 0 0
47 27.6 -61.87 7.45 0 1.2 0 0 0
33 18.1 -72.27 -15.4 90 0.94 0 0 0
38 150 -41.23 3.8 270 1 0 0 0
38 150 -57.23 3.8 270 1 0 0 0
38 150 -73.23 3.8 270 1 0 0 0
38 150 -89.23 3.8 270 1 0 0 0
38 150 -105.23 3.8 270 1 0 0 0
38 150 -121.23 3.8 270 1 0 0 0
34 155 -51.23 7.2 0 1 0 0 0
16 157.7 -51.23 17.05 0 1.3 0 0 12
34 145 -99.23 7.2 180 1 0 0 0
16 142.3 -99.23 17.05 0 1.3 0 0 12
34 155 -125.23 7.2 0 1 0 0 0
16 157.7 -125.23 17.05 0 1.3 0 0 12
2 145.2 -63.23 7.3 0 1 0 0 0
2 154.8 -81.23 7.3 0 1 0 0 0
2 154.8 -117.23 7.3 0 1 0 0 0
2 145.2 -127.23 7.3 0 1 0 0 0
42 153.2 -109.23 7.45 0 1 0 0 0
48 153.4 -73.23 7.45 30 1.1 0 0 0
47 153.6 -76.83 7.45 0 1.2 0 0 0
33 144.1 -87.23 -15.4 90 0.94 0 0 0
34 -170 -35.06 8 104.6 1 0 0 0
16 -170 -32.36 17.85 0 1.3 0 0 12
34 -60 -17.03 8 94.3 1 0 0 0
16 -60 -14.33 17.85 0 1.3 0 0 12
34 -10 -15.04 8 90.5 1 0 0 0
16 -10 -12.34 17.85 0 1.3 0 0 12
34 70 -17.85 8 84.9 1 0 0 0
16 70 -15.15 17.85 0 1.3 0 0 12
34 110 -22.7 8 81.2 1 0 0 0
16 110 -20 17.85 0 1.3 0 0 -1
34 190 -40.63 8 73.5 1 0 0 0
16 190 -37.93 17.85 0 1.3 0 0 12
34 236 -56.29 8 68.9 1 0 0 0
16 236 -53.59 17.85 0 1.3 0 0 12
34 -185 5.83 36 106 1 0 0 0
16 -185 8.53 45.85 0 1.3 0 0 -1
34 -123 20.15 36 100 1 0 0 0
16 -123 22.85 45.85 0 1.3 0 0 -1
34 -61 27.9 36 94.3 1 0 0 0
16 -61 30.6 45.85 0 1.3 0 0 12
34 1 30 36 90 1 0 0 0
16 1 32.7 45.85 0 1.3 0 0 12
34 63 27.74 36 85.5 1 0 0 0
16 63 30.44 45.85 0 1.3 0 0 12
34 125 19.8 36 79.8 1 0 0 0
16 125 22.5 45.85 0 1.3 0 0 -1
34 -115 59.51 64 99.2 1 0 0 0
16 -115 62.21 73.85 0 1.3 0 0 12
34 -53 66.46 64 93.7 1 0 0 0
16 -53 69.16 73.85 0 1.3 0 0 -1
34 9 67.97 64 89.6 1 0 0 0
16 9 70.67 73.85 0 1.3 0 0 -1
34 71 65.06 64 84.8 1 0 0 0
16 71 67.76 73.85 0 1.3 0 0 -1
34 133 56.31 64 79.1 1 0 0 0
16 133 59.01 73.85 0 1.3 0 0 12
34 -55 102.32 92 93.8 1 0 0 0
16 -55 105.02 101.85 0 1.3 0 0 12
34 7 103.98 92 89.7 1 0 0 0
16 7 106.68 101.85 0 1.3 0 0 -1
34 69 101.24 92 85 1 0 0 0
16 69 103.94 101.85 0 1.3 0 0 -1
34 131 92.69 92 79.2 1 0 0 0
16 131 95.39 101.85 0 1.3 0 0 -1
34 25 137.7 120 88.5 1 0 0 0
16 25 140.4 129.85 0 1.3 0 0 -1
34 87 133.4 120 83.4 1 0 0 0
16 87 136.1 129.85 0 1.3 0 0 -1
34 149 122.99 120 77.5 1 0 0 0
16 149 125.69 129.85 0 1.3 0 0 12
37 6 8.99 8.05 -0.3 1.2 0 0 0
1 52 -13.48 8.2 16.4 1.1 0 0 0
58 84 5.75 8.05 -6.4 1 0 0 0
58 -58 8.12 8.05 12.1 1 0 0 0
13 98 2.03 8.05 -7.6 1.2 0 0 0
13 108 1.6 8.05 3.4 1.2 0 0 0
36 134 -2.89 8.05 69 1.2 0 0 0
36 -124 -3.02 8.05 20.1 1.2 0 0 0
50 66 0.5 8.05 -4.8 1 0 0 40
30 60 2.97 8.05 75.7 1 0 0 0
30 71 3.06 8.05 -75.2 1 0 0 0
48 -72 -13.03 8.2 19.3 1.2 0 0 0
48 -68.6 -11.72 8.2 45 1 0 0 0
47 -75 -14.92 8.2 5.6 1.2 0 0 0
47 -40 11.17 8.05 2.6 1.2 0 0 0
49 -43 10.02 8.05 32.9 1.1 0 0 0
48 168 -11.55 8.05 5.6 1.2 0 0 0
47 172 -11.59 8.05 -14.8 1.2 0 0 0
47 174 -15.12 8.05 -14.9 1.2 0 0 0
49 178 -14.2 8.05 54.7 1.1 0 0 0
2 -140 -27.09 8.2 11.6 1 0 0 0
2 -30 -14.44 8.2 1.9 1 0 0 0
2 200 -42.69 8.2 -17.5 1 0 0 0
36 -96 43.29 36.05 17.5 1.15 0 0 0
47 150 34.77 36.05 -12.6 1.15 0 0 0
48 154 33.86 36.05 17 1.15 0 0 0
13 -20 86.82 64.05 1.1 1.15 0 0 0
48 100 80.76 64.05 4.2 1.15 0 0 0
49 104 79.19 64.05 41.8 1.15 0 0 0
47 -60 120.97 92.05 4.3 1.15 0 0 0
48 -56 121.26 92.05 23.9 1.15 0 0 0
30 90 118.05 92.05 -6.9 1.15 0 0 0
30 40 156.17 120.05 -2.6 1.15 0 0 0
30 130 145.88 120.05 -0.7 1.15 0 0 0
55 -60 34.97 49 4.3 1 0 0 0
55 60 34.97 49 -4.3 1 0 0 0
55 90 70.05 77 -6.9 1 0 0 0
55 -105 68.05 77 8.3 1 0 0 0
55 60 108.97 105 -4.3 1 0 0 0
55 -30 110.56 105 1.9 1 0 0 0
56 -248 -82 20 0 1 0 0 0
38 -196 -48 4.6 90 1 0 0 0
38 -196 -64 4.6 90 1 0 0 0
57 -263 -68.5 20 0 1 0 0 0
8 -246 -88 62 0 1 0 0 0
48 -256 -84 62.5 10 1.6 0 0 0
48 -251 -82 62.5 40 1.3 0 0 0
47 -242 -82 62.5 0 1.4 0 0 0
47 -238 -83 62.5 0 1.4 0 0 0
49 -246 -92 62.5 0 1.4 0 0 0
7 -236 -70 20.05 0 2.2 0 0 0
48 -236 -65 20.05 10 1.5 0 0 0
48 -229 -90 20.05 50 1.3 0 0 0
47 -230 -98 20.05 0 1.3 0 0 0
42 -270 -94 20.05 0 2 0 0 0
42 -242 -66 20.05 0 1.6 0 0 0
34 -273 -102 20 45 1 0 0 0
16 -271.09 -100.09 29.85 0 1.3 0 0 12
34 -223 -102 20 135 1 0 0 0
16 -224.91 -100.09 29.85 0 1.3 0 0 12
34 -221 -78 20 180 1 0 0 0
16 -223.7 -78 29.85 0 1.3 0 0 12
16 -264 -101 69 0 1.6 0 0 12
16 -228 -101 69 0 1.6 0 0 12
51 83 180.36 120 -6.3 1.12 0 0 0
53 206 117.38 120.2 0 1 0 0 0
52 206 -11.62 23.88 0 1 0 0 0
34 196 128.56 120 60 1 0 0 0
16 197.35 130.9 129.85 0 1.3 0 0 12
11 176 81.34 94 -15.1 1.1 0 0 0
34 173 82.75 84 -14.9 1 0 0 0
46 280 -78.53 0.5 80 1.1 0 0 0
16 281 -71.53 7.4 0 1.1 0 0 12
46 60 -36.03 0.4 8 1 0 0 0
46 -40 -40.83 0.4 190 1 0 0 0
46 112 -44.01 0.4 172 1 0 0 0
5 317.37 -98.7 -3.49 129.8 0.846 0 0 0
4 338.34 -106.53 -3.84 135.1 0.758 0 0 0
4 337.13 -97.12 -3.02 77.6 1.211 0 0 0
3 -370.85 -126.05 -1.92 186.2 0.942 0 0 0
3 316.53 -87.01 -2.77 97.8 0.988 0 0 0
4 -350.56 -113.65 -0.25 242.7 0.643 0 0 0
4 -401.21 -153.7 -3.11 279.4 1.202 0 0 0
4 -373.12 -125.98 -1.24 133.2 1.462 0 0 0
5 -381.79 -127.04 -1.19 53.5 1.338 0 0 0
6 -443.96 -175.01 -3.52 272.8 0.861 0 0 0
3 -392.16 -147.41 -2.75 171.1 0.929 0 0 0
6 424.25 -160.67 -1.49 4 0.85 0 0 0
6 359.27 -120.61 -0.31 79.5 1.171 0 0 0
5 405.42 -153.29 -2.9 315.5 0.94 0 0 0
6 -382.96 -128.57 -0.82 110.7 0.886 0 0 0
6 -407.02 -152.58 -2.7 93.6 1.405 0 0 0
6 330.43 -103.74 -1.24 204.9 0.676 0 0 0
4 362.57 -119.16 -1.16 0 1.129 0 0 0
3 414.57 -150.55 -3.5 129.3 0.86 0 0 0
3 351.46 -114.52 -2.63 141.2 0.94 0 0 0
5 -361.28 -121.36 -2.94 207 1.327 0 0 0
4 360.09 -114.86 -0.96 246.9 1.439 0 0 0
5 -417.18 -151.28 -3.76 260.3 0.727 0 0 0
5 -376.71 -123.41 -1.53 198.2 0.674 0 0 0
6 331.77 -93.37 -3.27 213.4 1.407 0 0 0
3 -340.79 -109.34 -0.38 350.3 0.851 0 0 0
59 0 0 0 0 1 0 0 0
60 0 0 0 0 1 0 0 0
61 0 0 0 0 1 0 0 0
62 0 0 0 0 1 0 0 0
63 0 0 0 0 1 0 0 0
64 0 0 0 0 1 0 0 0
65 0 0 0 0 1 0 0 0
66 0 0 0 0 1 0 0 0
67 0 0 0 0 1 0 0 0
68 0 0 0 0 1 0 0 0
69 0 0 0 0 1 0 0 0
70 0 0 0 0 1 0 0 0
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
for _, f in { { 66, -50, 15, 40 } } do -- fires that belong to no lamp: x, y, z, range, green?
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

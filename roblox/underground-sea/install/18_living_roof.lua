-- 18_living_roof.lua: the roof of hanging rock that is lit by what lives on it, and moves (tools/roof.py builds this). Edit mode; safe to run again.
-- First import Below_Vault1.fbx (one file, 119 shapes, no pictures; as separate parts, anywhere in Workspace). This script checks every shape and files it.
-- It may run before or after 14 to 16 and the sea's installer: Below, BelowServer and BelowClient are changed only at their marked lines.
-- Undo: _G.BelowUndo = true, then run again.
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end

local Starter = game:GetService("StarterPlayer").StarterPlayerScripts
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local NEW = {
	BelowVault = [==[--!strict
--!native
-- Purpose: the living roof in numbers: where its great fields of rock hang, how the lights on them breathe, and what swims past under them. The same for everybody, by the server's clock.
-- Dependencies: none (config and data come in: Below.Roof, BelowVaultData). Draws nothing, so the picture tools run it too.
-- Public: new(cfg, data); fields(x, z) -> { id, kind, x, z, yaw, d }; spot(f, p) -> x, up, z; breath(x, z, seed, now), flare(seed, now), dim(x, z, now); body(x, z, now) -> pieces; draw(d) -> how far off it is drawn.
local floor, sin, cos, sqrt, max, min, exp = math.floor, math.sin, math.cos, math.sqrt, math.max, math.min, math.exp
local TAU = 2 * math.pi

local Vault = {}
Vault.__index = Vault
export type Field = { id: number, kind: number, x: number, z: number, yaw: number, d: number }
export type Piece = { name: string, x: number, y: number, z: number, yaw: number, roll: number, long: number, wide: number, tall: number }

local function hash(a: number, b: number, salt: number): number
	local v = sin(a * 127.1 + b * 311.7 + salt * 74.7) * 43758.5453
	return v - floor(v)
end
local function soft(a: number, b: number, v: number): number
	local t = min(max((v - a) / (b - a), 0), 1)
	return t * t * (3 - 2 * t)
end

function Vault.new(cfg: any, data: any)
	return setmetatable({ cfg = cfg, data = data }, Vault)
end

-- the fields round a place, nearest first: a crooked net over the whole sea, so a few are always low over the horizon, with black between them
function Vault.fields(self: any, x: number, z: number): { Field }
	local S = self.cfg.Fields
	local out: { Field } = {}
	local n = math.ceil(S.Reach / S.Cell) + 1
	local cj = floor(z / (S.Cell * 0.87))
	for j = cj - n, cj + n do
		local ci = floor(x / S.Cell)
		for i = ci - n, ci + n do
			local fx = (i + (if j % 2 == 0 then 0.25 else 0.75) + (hash(i, j, 1) - 0.5) * S.Stray) * S.Cell
			local fz = (j + 0.5 + (hash(i, j, 2) - 0.5) * S.Stray) * S.Cell * 0.87
			local d = sqrt((fx - x) ^ 2 + (fz - z) ^ 2)
			if d < S.Reach then
				table.insert(out, { id = i * 4096 + j, kind = 1 + floor(hash(i, j, 3) * #self.data) % #self.data, x = fx, z = fz, yaw = hash(i, j, 4) * TAU, d = d })
			end
		end
	end
	table.sort(out, function(a, b) return a.d < b.d end)
	return out
end

-- a place of the field's own (x, up, z from its middle) in the world
function Vault.spot(self: any, f: Field, p: { number }): (number, number, number)
	local c, s = cos(f.yaw), sin(f.yaw)
	return f.x + p[1] * c + p[3] * s, self.cfg.Height + p[2], f.z - p[1] * s + p[3] * c
end

-- true places hang in the mist; what is far is drawn nearer, in its true direction and as big as it looks
function Vault.draw(self: any, d: number): number
	local N = self.cfg.Near
	return if d < N then d else N + (d - N) * self.cfg.Press
end

-- every colony breathes, slowly; two broad currents of light go over the whole roof
function Vault.breath(self: any, x: number, z: number, seed: number, now: number): number
	local W = self.cfg.Waves
	local t = now % 86400
	local long = 4 + 4 * hash(seed, 7, 11)
	local own = 0.5 + 0.5 * sin(TAU * (t / long + hash(seed, 3, 12)))
	local one = sin(TAU * ((x * 0.83 + z * 0.56) / W.Long - t * W.Speed / W.Long) + 1.4 * sin(z / 2300 + x / 4100))
	local two = sin(TAU * ((x * -0.41 + z * 0.91) / (W.Long * 1.7) - t * W.Speed * 0.7 / (W.Long * 1.7)) + 1.1 * sin(x / 1900))
	return W.Rest + W.Own * own + W.Strong * min(max(0, one) ^ 2 + 0.7 * max(0, two) ^ 2, 1)
end

-- once in a long while a handful of lights rises, holds and sinks again, all in one breath: few at a time
function Vault.flare(self: any, seed: number, now: number): number
	local F = self.cfg.Flare
	local age = (now % 86400 + hash(seed, 5, 13) * F.Every) % F.Every
	return if age < F.Lasts then sin(math.pi * age / F.Lasts) ^ 2 else 0
end

-- something huge swims past under the fields, every few minutes in each region; everybody sees the same one. Its head, its way, how far it has come out of the dark
local function swim(self: any, x: number, z: number, t: number): (number?, number, number, number, number)
	local P = self.cfg.Body
	local ri, rj = floor(x / P.Region), floor(z / P.Region)
	local call = self.call -- { t, x, z }: the F2 menu calls it past this place
	if call and t >= call.t and (t - call.t) * P.Speed < P.Region * 0.56 then
		local s = (t - call.t) * P.Speed - P.Region * 0.28
		local out = soft(-0.28, -0.2, s / P.Region) * (1 - soft(0.2, 0.28, s / P.Region))
		return call.x + s, call.z - 1500, 1, 0, out
	end
	local clock = t + hash(ri, rj, 41) * P.Every
	local turn = floor(clock / P.Every)
	local age = clock - turn * P.Every
	local way = P.Region * 0.8
	if age * P.Speed > way then return nil, 0, 0, 0, 0 end
	local a = hash(ri * 7 + turn % 9973, rj, 42) * TAU
	local dx, dz = cos(a), sin(a)
	local s = age * P.Speed - way / 2
	local side = (hash(ri * 7 + turn % 9973, rj, 43) - 0.5) * P.Region * 0.2
	local out = soft(-0.5, -0.36, s / way) * (1 - soft(0.4, 0.5, s / way))
	return (ri + 0.5) * P.Region + dx * s - dz * side, (rj + 0.5) * P.Region + dz * s + dx * side, dx, dz, out
end
Vault.swim = swim

local function girth(s: number): number
	return min(1, 0.45 + s * 4) * max(1 - s, 0.02) ^ 0.62
end
local function bend(P: any, s: number, t: number): number
	return P.Long * 0.085 * sin(s * 6.2 - t * 0.42) * (0.25 + s)
end

function Vault.body(self: any, x: number, z: number, now: number): { Piece }?
	local P = self.cfg.Body
	local t = now % 86400
	local hx, hz, dx, dz, whole = swim(self, x, z, t)
	if not hx then return nil end
	local out: { Piece } = {}
	local y = self.cfg.Height - P.Below + (1 - whole) * 900 -- it comes down out of the roof and goes back up into the dark
	local function at(s: number): (number, number)
		local b = bend(P, s, t)
		return hx - dx * s * P.Long - dz * b, hz - dz * s * P.Long + dx * b
	end
	local n = P.Pieces
	for i = 1, n do
		local a, b = (i - 1) / n, i / n
		local ax, az = at(a)
		local bx, bz = at(b)
		local w = P.Wide * girth((a + b) / 2)
		local long = sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
		table.insert(out, {
			name = if i == 1 then "BHead" elseif i == n then "BTail" elseif i % 2 == 0 then "BMidA" else "BMidB",
			x = (ax + bx) / 2, y = y + P.Long * 0.034 * sin(a * 6.5 - t * 0.42 + 1) * (0.35 + a), z = (az + bz) / 2, yaw = math.atan2(-(az - bz), ax - bx), roll = 0.06 * sin(t * 0.4 - a * 4),
			long = long * 1.5, wide = w * (if i == n then 1.15 else 1), tall = w,
		})
		if i == 4 or i == 12 then
			for _, side in { -1, 1 } do
				local beat = 0.28 * sin(t * 0.5 - a * 3)
				local yaw = math.atan2(-(az - bz), ax - bx) + side * 1.95
				local long2 = w * (if i == 4 then 2.6 else 1.3)
				table.insert(out, { name = "BFin", x = (ax + bx) / 2 + cos(yaw) * long2 * 0.42, y = y + long2 * 0.3 * sin(beat), z = (az + bz) / 2 - sin(yaw) * long2 * 0.42, yaw = yaw + math.pi, roll = beat, long = long2, wide = long2 * 0.8, tall = long2 })
			end
		end
	end
	return out
end

-- colonies brighten as its head comes near and sink behind it, then find their breath again
function Vault.dim(self: any, x: number, z: number, now: number): number
	local P = self.cfg.Body
	local hx, hz, dx, dz, whole = swim(self, x, z, now % 86400)
	if not hx or whole < 0.01 then return 1 end
	local along, aside = (x - hx) * dx + (z - hz) * dz, math.abs(-(x - hx) * dz + (z - hz) * dx)
	local near = exp(-(aside / (P.Wide * 3.2)) ^ 2) * whole
	local before = exp(-((along - 300) / 800) ^ 2)
	local behind = soft(200, -900, along) * (1 - soft(-P.Long * 1.1, -P.Long * 1.1 - 3200, along))
	return 1 + near * (0.55 * before - 0.55 * behind)
end

return Vault
]==],
	BelowVaultData = [==[--!strict
-- Purpose: what the game must know of the three great fields of the roof and their lights. Numbers only, made by src-jan1/vault.py, don't edit.
-- Dependencies: none. Public: a list of { pockets = { x, up, z, size }, curtains = { x, up, z of the line they hang on }, groups = { x, up, z of a quarter: lights G1 to G3 belong to the first, and so on }, bright = { x, up, z, size, group } }, studs from the field's middle on the roof.
return {
	{ name = "A",
		pockets = { { 217, -760, -20, 0.78 }, { 1803, -362, 934, 0.57 }, { -840, -222, -906, 1.45 }, { 549, -148, -461, 0.9 }, { 1944, -84, -466, 1.09 }, { 989, -147, 1219, 1.67 }, { -2107, -83, 1480, 0.68 }, { 1541, -193, 413, 0.57 }, { -1611, -81, 311, 0.83 }, { -896, -191, -121, 1.24 }, { 2107, -89, 104, 0.6 }, { 883, -481, 466, 0.48 }, { 1283, -77, -793, 1 }, { -227, -286, -739, 0.71 }, { -1465, -170, -700, 0.98 } },
		curtains = { { 892, -686, 181 }, { 1259, -570, 813 }, { -243, -766, 53 }, { 844, -571, 138 }, { 1388, -526, 722 }, { 519, -352, 752 }, { 250, -581, -336 }, { -291, -608, -156 }, { 792, -336, -40 } },
		groups = { { -1122, -315, 524 }, { -909, -210, -613 }, { 1155, -214, 1004 }, { 1429, -99, -483 } },
		bright = { { 193, -810, -113, 30, 3 }, { 1839, -272, 1070, 30, 8 }, { 1928, -334, 775, 30, 9 }, { -744, -237, -763, 30, 5 }, { -961, -42, -1089, 30, 5 }, { -1120, -201, -1050, 30, 4 }, { -587, -130, -976, 30, 4 }, { -604, -284, -829, 30, 5 }, { -826, -376, -669, 30, 5 }, { -832, -442, -560, 30, 5 }, { 623, -76, -426, 30, 11 }, { 548, -139, -413, 30, 10 }, { 1749, -65, -543, 30, 11 }, { 2209, -72, -246, 30, 12 }, { 2015, -82, -447, 30, 11 }, { 1910, -126, -326, 30, 11 }, { 2053, -68, -927, 30, 11 }, { 1939, -36, -557, 30, 10 }, { 1033, -98, 1524, 30, 9 }, { 832, -88, 1460, 30, 9 }, { 1091, -391, 1079, 30, 7 }, { 1156, -197, 1178, 30, 8 }, { 362, -105, 972, 30, 9 }, { 969, -105, 1188, 30, 8 }, { 920, -33, 1335, 30, 8 }, { -2266, -91, 1551, 30, 1 }, { -2220, -111, 1510, 30, 3 }, { -1348, -78, 139, 30, 2 }, { -2036, -40, 383, 30, 1 }, { -1931, -59, -238, 30, 2 }, { -1056, -128, -151, 30, 5 }, { -1085, -62, -81, 30, 5 }, { -1110, -38, -21, 30, 6 }, { -900, -137, -56, 30, 4 }, { -786, -200, -108, 30, 4 }, { 975, -430, 485, 30, 9 }, { 1027, -44, -1021, 30, 11 }, { 1174, -98, -454, 30, 11 }, { 1313, -104, -627, 30, 12 }, { -39, -95, -889, 30, 4 }, { -1370, -158, -922, 30, 5 }, { -1691, -72, -942, 30, 4 }, { -1393, -121, -1313, 30, 6 }, { -1219, -208, -555, 30, 6 } },
	},
	{ name = "B",
		pockets = { { 1172, -250, -514, 0.51 }, { -613, -634, 805, 1.42 }, { 815, -80, -1204, 1.18 }, { -1075, -388, 34, 0.96 }, { -1191, -174, 969, 1.08 }, { 675, -369, 516, 1.61 }, { 76, -269, 413, 0.88 }, { -1564, -189, 436, 1.02 }, { -1848, -94, 1226, 1.21 }, { -2127, -99, 221, 0.69 }, { -1640, -156, -434, 0.91 }, { -119, -439, 968, 1.05 }, { 1570, -167, -1003, 0.53 }, { 954, -97, 1486, 0.55 }, { -679, -86, -977, 0.57 } },
		curtains = { { 1849, -267, -940 }, { 896, -299, -345 }, { 514, -540, 609 }, { -805, -330, 792 }, { 911, -445, 74 }, { -26, -455, 914 }, { -75, -299, 1095 }, { -586, -682, 941 }, { -1269, -469, 168 } },
		groups = { { -1554, -148, 910 }, { -1403, -211, -226 }, { 116, -448, 778 }, { 748, -168, -624 } },
		bright = { { 1216, -196, -408, 30, 11 }, { 1213, -268, -303, 30, 12 }, { 1197, -187, -421, 30, 12 }, { -455, -456, 668, 30, 8 }, { -578, -470, 1092, 30, 9 }, { -764, -623, 695, 30, 7 }, { -591, -690, 967, 30, 8 }, { -591, -882, 857, 30, 7 }, { 838, -100, -1191, 30, 10 }, { 835, -57, -1078, 30, 10 }, { 629, -79, -1397, 30, 11 }, { 889, -110, -1203, 30, 10 }, { -890, -266, -107, 30, 5 }, { -1016, -487, 114, 30, 5 }, { -1176, -229, 1082, 30, 2 }, { -1216, -311, 986, 30, 3 }, { -1306, -304, 1131, 30, 3 }, { -1181, -183, 1187, 30, 2 }, { 780, -328, 794, 30, 8 }, { 889, -129, 541, 30, 7 }, { 362, -447, 523, 30, 7 }, { 872, -204, 631, 30, 7 }, { 678, -534, 716, 30, 9 }, { 548, -408, 516, 30, 8 }, { 929, -112, 615, 30, 9 }, { 663, -302, 493, 30, 9 }, { 694, -351, 357, 30, 9 }, { 901, -138, 584, 30, 8 }, { 905, -220, 395, 30, 8 }, { 166, -366, 498, 30, 11 }, { 336, -145, 45, 30, 12 }, { -2206, -84, 1123, 30, 1 }, { -2134, -67, 419, 30, 6 }, { -2199, -58, 228, 30, 6 }, { -2201, -106, -26, 30, 6 }, { -2027, -293, 32, 30, 6 }, { -2103, -132, 102, 30, 4 }, { -1691, -93, -538, 30, 6 }, { -1562, -109, -167, 30, 6 }, { -1637, -101, -562, 30, 4 }, { -45, -355, 1047, 30, 7 }, { -148, -385, 1103, 30, 8 }, { 1638, -383, -837, 30, 12 }, { 1097, -100, 1504, 30, 8 }, { 1126, -100, 1327, 30, 7 }, { 1192, -80, 1566, 30, 9 }, { -531, -54, -1053, 30, 5 } },
	},
	{ name = "C",
		pockets = { { -2037, -156, -241, 0.54 }, { 1239, -147, -443, 1.17 }, { -1180, -296, 586, 1.81 }, { -1367, -428, -107, 0.54 }, { -207, -91, -1268, 1.11 }, { -289, -157, -110, 0.69 }, { -282, -248, 448, 1.22 }, { 953, -282, 275, 1.22 }, { -1771, -85, 1398, 0.93 }, { 1911, -116, -1248, 0.77 }, { -113, -254, 914, 1.24 }, { 1521, -140, -1095, 0.66 }, { -478, -94, -750, 0.5 }, { 441, -158, -445, 0.8 }, { 471, -203, 1401, 0.96 } },
		curtains = { { -1147, -659, 30 }, { 10, -652, 811 }, { 1298, -391, -729 }, { -716, -363, 907 }, { 126, -339, -303 }, { 669, -298, 1379 }, { 518, -333, 315 }, { -1499, -350, -605 }, { -1087, -714, -112 } },
		groups = { { -1036, -242, 702 }, { -977, -206, -270 }, { 636, -225, 485 }, { 699, -120, -1045 } },
		bright = { { -2013, -81, -316, 30, 4 }, { -2003, -331, -191, 30, 6 }, { 1431, -130, -84, 30, 7 }, { 1399, -83, -587, 30, 7 }, { 846, -117, -544, 30, 9 }, { 1375, -123, -427, 30, 7 }, { -1150, -482, 766, 30, 3 }, { -1437, -123, 648, 30, 1 }, { -831, -438, 397, 30, 1 }, { -1055, -653, 511, 30, 1 }, { -166, -76, -1271, 30, 11 }, { -111, -137, -1449, 30, 12 }, { 231, -82, -1315, 30, 12 }, { 131, -120, -984, 30, 11 }, { -230, -122, -260, 30, 6 }, { -499, -112, -52, 30, 6 }, { -634, -492, 906, 30, 2 }, { -191, -90, 160, 30, 2 }, { -281, -419, 631, 30, 1 }, { -389, -485, 514, 30, 3 }, { -148, -81, 248, 30, 3 }, { 779, -483, 285, 30, 7 }, { 831, -425, 240, 30, 8 }, { 971, -256, 227, 30, 9 }, { -1931, -64, 1296, 30, 1 }, { -1788, -105, 1493, 30, 2 }, { -1688, -72, 1383, 30, 3 }, { -1910, -82, 1523, 30, 2 }, { -1465, -129, 1360, 30, 2 }, { 1791, -106, -1525, 30, 11 }, { 1880, -105, -1017, 30, 10 }, { 104, -334, 905, 30, 9 }, { 167, -321, 711, 30, 9 }, { -395, -302, 891, 30, 9 }, { -608, -417, 933, 30, 7 }, { -397, -156, 1025, 30, 7 }, { -209, -339, 963, 30, 8 }, { 1193, -109, -1202, 30, 10 }, { 1625, -132, -957, 30, 11 }, { -559, -112, -800, 30, 6 }, { -619, -92, -614, 30, 6 }, { 101, -170, -474, 30, 11 }, { 443, -102, -487, 30, 12 }, { 568, -467, 1422, 30, 8 }, { 195, -105, 1414, 30, 9 }, { 352, -288, 1448, 30, 7 }, { 184, -205, 1520, 30, 9 } },
	},
}
]==],
	BelowCliffGlow = [==[--!strict
-- Purpose: where true lights hang in front of the colonies on Rope Harbour's cliff, strongest first. Numbers only, made by src-jan1/cliffglow.py, don't edit.
-- Dependencies: none. Public: { origin = { x, y, z }, lights = { x, up, z from it, strength 0 to 1 } }.
return { origin = { -12400, -3000, -2400 }, lights = { { 274, 337, 80, 1.00 }, { -431, 246, 162, 1.00 }, { 132, 231, -164, 1.00 }, { 376, 262, 131, 1.00 }, { -413, 366, 225, 1.00 }, { 334, 384, 183, 1.00 }, { 119, 369, -109, 1.00 }, { 413, 314, 172, 1.00 }, { -60, 366, -112, 1.00 }, { -30, 255, -135, 1.00 }, { -170, 275, -42, 1.00 }, { -330, 367, 111, 1.00 }, { -379, 275, 136, 1.00 }, { -367, 379, 199, 1.00 }, { 321, 297, 96, 0.90 }, { 219, 377, -66, 0.83 }, { 433, 255, 179, 0.58 }, { 454, 308, 211, 0.58 }, { 42, 226, -170, 0.55 }, { -101, 298, -86, 0.50 }, { 212, 370, -129, 0.33 }, { 36, 335, -138, 0.30 }, { -112, 144, -92, 0.28 }, { -199, 403, -33, 0.27 } } }
]==],
}
local ROOF = [==[--!strict
--!native
-- Purpose: the roof of the sea under the continent: great masses of hanging rock lit by what lives in their folds, threads, sparks, a dark body that swims past,
--   and the colonies on Rope Harbour's cliff. Normal parts only. What is far is drawn nearer, in its true direction and size, or the fog would swallow it.
-- Dependencies: ReplicatedStorage.Below (.Roof), BelowVault (where, how bright), BelowVaultData, BelowCliffGlow, the meshes in BelowVaultMeshes, Quality of the player.
-- Public: show(at) four times a second, frame() every frame, hide(); lights() -> the list round the camera { x, y, z, size, colour, soft }, biggest first, the same table until
--   the camera has moved on; glow(i, now) -> 0..1 of light i; near() -> 0..1, how bright it is overhead.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Below = require(RS:WaitForChild("Below")) :: any
local Data = require(RS:WaitForChild("BelowVaultData")) :: any
local Cliff = require(RS:WaitForChild("BelowCliffGlow")) :: any
local ROOF = Below.Roof
local vault = (require(RS:WaitForChild("BelowVault")) :: any).new(ROOF, Data)

local BelowRoof = {}
type Piece = { part: BasePart, size: Vector3, off: Vector3, turn: CFrame, kind: string, n: number, pivot: Vector3?, bright: number }
type Hung = { field: any, pieces: { Piece }, k: number, want: number, fade: number }
local folder: Folder? = nil
local hung: { [number]: Hung } = {} -- by the field's id
local order: { Hung } = {}
local spare: { [number]: { { Piece } } } = {} -- a field's pieces wait here for the next field of its kind
local body: { [string]: { BasePart } } = {}
local cliffParts: { BasePart } = {}
local cliffLights: { PointLight } = {}
local lights: { any } = {}
local seenAt: Vector3? = nil
local lastEye: Vector3? = nil
local islandsAt, turnAt, turn, lit = -math.huge, 0, 0, 0.5
local islands: { { x: number, z: number, top: number, wide: number } } = {}

local function level(): number
	local q = Players.LocalPlayer:GetAttribute("Quality")
	return (if type(q) == "number" then math.clamp(math.floor(q), 0, 3) else 3) + 1
end

local function copy(name: string): BasePart?
	local meshes = RS:FindFirstChild("BelowVaultMeshes")
	local source = meshes and meshes:FindFirstChild(name) :: BasePart?
	if not source then return nil end
	local p = source:Clone() -- its attributes: Full (its true size), Offset (from the middle of its field), Turn (how the importer turned it)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Parent = folder
	return p
end

local function pieces(kind: number): { Piece }
	local old = spare[kind] and table.remove(spare[kind])
	if old then
		for _, q in old do q.part.Parent = folder end
		return old
	end
	local out: { Piece } = {}
	local name = "Vault" .. Data[kind].name .. "_"
	local function add(letter: string, count: number)
		for n = 1, count do
			local p = copy(("%s%s%02d"):format(name, letter, n))
			if p then
				local at = if letter == "C" then Data[kind].curtains[n] else nil
				table.insert(out, { part = p, size = p:GetAttribute("Full") :: Vector3, off = p:GetAttribute("Offset") :: Vector3, turn = p:GetAttribute("Turn") :: CFrame, kind = letter, n = n, pivot = at and Vector3.new(at[1], at[2], at[3]), bright = -1 })
			end
		end
	end
	add("P", #Data[kind].pockets)
	add("G", 12)
	add("C", math.min(#Data[kind].curtains, ROOF.Curtain[level()]))
	return out
end

-- how near a field may be drawn: never in front of an island that stands before it
local function look(eye: Vector3)
	if os.clock() > islandsAt then
		islandsAt = os.clock() + 3
		table.clear(islands)
		local home = workspace:FindFirstChild("Below")
		for _, m in (if home then home:GetChildren() else {}) do
			if m:IsA("Model") then
				local cf, size = m:GetBoundingBox()
				if size.X < 4000 and size.Z < 4000 then
					table.insert(islands, { x = cf.X, z = cf.Z, top = cf.Y + size.Y / 2, wide = math.max(size.X, size.Z) / 2 })
				end
			end
		end
	end
	for _, h in order do
		local f = h.field
		local dx, dz = f.x - eye.X, f.z - eye.Z
		local d = math.sqrt(dx * dx + dz * dz + (ROOF.Height - eye.Y) ^ 2)
		local k = vault:draw(d) / d
		for _, i in islands do
			local ix, iz = i.x - eye.X, i.z - eye.Z
			local r = math.sqrt(ix * ix + iz * iz)
			if r > i.wide and r + i.wide < ROOF.Mass and (i.top - eye.Y) / r > (ROOF.Height - ROOF.Deep - eye.Y) / (d + ROOF.Mass) then
				local cos = (dx * ix + dz * iz) / math.max(r * math.sqrt(dx * dx + dz * dz), 1)
				if cos > 0 and math.acos(math.min(cos, 1)) < math.asin(i.wide / r) + math.atan(ROOF.Mass / d) then
					k = math.max(k, (r + i.wide) * ROOF.Islands / math.max(d - ROOF.Mass, 400))
				end
			end
		end
		h.want = math.min(k, ROOF.Closest)
	end
end

local function setSize(h: Hung)
	h.k = h.want
	for _, q in h.pieces do q.part.Size = q.size * h.k end
end

local function list()
	local out = {}
	for _, h in order do
		local f, d = h.field, Data[h.field.kind]
		for _, p in d.bright do
			local x, y, z = vault:spot(f, p)
			table.insert(out, { x = x, y = y, z = z, size = p[4], colour = ROOF.Colour, soft = false, field = f, group = p[5] })
		end
		for n, p in d.pockets do
			local x, y, z = vault:spot(f, p)
			table.insert(out, { x = x, y = y, z = z, size = 420 * p[4], colour = ROOF.Colour, soft = true, field = f, pocket = n })
		end
	end
	table.sort(out, function(a, b) return a.size > b.size end)
	lights = out
end

-- colonies, and the small hearts of light on them (three rhythms in each quarter of a field)
local function pocketGlow(f: any, n: number, now: number): (number, number, number)
	local x, _, z = vault:spot(f, Data[f.kind].pockets[n])
	return vault:breath(x, z, f.id + n * 17, now) * vault:dim(x, z, now), x, z
end
local function heartGlow(f: any, n: number, now: number): number
	local x, _, z = vault:spot(f, Data[f.kind].groups[(n - 1) // 3 + 1])
	return (vault:breath(x, z, f.id + n * 31, now) * 0.8 + 0.35 * vault:flare(f.id + n * 53, now)) * vault:dim(x, z, now)
end

function BelowRoof.lights(): { any } return lights end
function BelowRoof.glow(i: number, now: number): number
	local l = lights[i]
	if not l then return 0 end
	return math.clamp(if l.soft then (pocketGlow(l.field, l.pocket, now)) else heartGlow(l.field, l.group, now), 0, 1)
end
function BelowRoof.near(): number return lit end

local function gather(at: Vector3)
	if seenAt and (at - seenAt).Magnitude < 150 then return end
	seenAt = at
	local all = vault:fields(at.X, at.Z)
	local most = ROOF.Fields.Most[level()]
	local edge = if all[most + 1] then math.min(all[most + 1].d, ROOF.Fields.Reach) else ROOF.Fields.Reach
	local keep: { [number]: boolean } = {}
	local changed = false
	table.clear(order)
	for n = 1, math.min(most, #all) do
		local f = all[n]
		keep[f.id] = true
		local h = hung[f.id]
		if not h then
			h = { field = f, pieces = pieces(f.kind), k = 0, want = 0.2, fade = 0 }
			hung[f.id] = h
			changed = true
		end
		h.fade = math.clamp((edge - f.d) / (edge * 0.12), 0, 1) -- the last one comes up out of the dark, it never pops
		table.insert(order, h)
	end
	for id, h in hung do
		if not keep[id] then
			local shelf = spare[h.field.kind] or {}
			spare[h.field.kind] = shelf
			for _, q in h.pieces do q.part.Parent, q.bright = nil, -1 end
			table.insert(shelf, h.pieces)
			hung[id] = nil
			changed = true
		end
	end
	if changed then list() end
end

-- the cliff: its lights hang in the cracks, a few true lights throw their shine on the stone
local function cliff(at: Vector3, now: number)
	local O, C = Cliff.origin, ROOF.Cliff
	local near = (Vector3.new(O[1], at.Y, O[3]) - at).Magnitude < C.Far
	if near and #cliffParts == 0 then
		for n = 1, 6 do
			local p = copy("Vault_Cliff" .. n)
			if p then
				p.Size = p:GetAttribute("Full") :: Vector3
				p.CFrame = CFrame.new(Vector3.new(O[1], O[2], O[3]) + p:GetAttribute("Offset") :: Vector3) * (p:GetAttribute("Turn") :: CFrame)
				table.insert(cliffParts, p)
			end
		end
		for n = 1, math.min(#Cliff.lights, C.Lights[level()]) do
			local l = Cliff.lights[n]
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = "CliffLight", true, false, false, false, false, 1, Vector3.one
			p.Position = Vector3.new(O[1] + l[1], O[2] + l[2], O[3] + l[3])
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Shadows, light.Parent = ROOF.Colour, C.Range, false, p
			p.Parent = folder
			table.insert(cliffLights, light)
		end
	elseif not near and #cliffParts > 0 then
		for _, p in cliffParts do p:Destroy() end
		for _, l in cliffLights do (l.Parent :: Part):Destroy() end
		table.clear(cliffParts)
		table.clear(cliffLights)
	end
	for n, p in cliffParts do
		local b = math.clamp(vault:breath(O[1], O[3], n * 7, now) * 0.95, 0, 1)
		p.Color = Color3.new(b, b, b)
	end
	for n, l in cliffLights do l.Brightness = C.Bright * Cliff.lights[n][4] * vault:breath(O[1], O[3], (n % 6 + 1) * 7, now) end
end

-- now and then a few sparks come loose and go out on the water
local shower: ParticleEmitter? = nil
local showerTurn = -1
local function chance(a: number, b: number, salt: number): number
	return Random.new((a * 73856093 + b * 19349663 + salt * 83492791) % 2147483647):NextNumber()
end
local function sparks(eye: Vector3, now: number)
	local S = ROOF.Shower
	local f = folder
	if not f or level() == 1 then return end
	local age = now % S.Every
	local e = shower
	if age > S.Lasts then
		if e then e.Enabled = false end
		return
	end
	local n = math.floor(now / S.Every)
	if n == showerTurn then return end
	showerTurn = n
	if not e then
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = "Sparks", true, false, false, false, false, 1, Vector3.new(46, 1, 46)
		p.Parent = f
		local new = Instance.new("ParticleEmitter")
		new.Texture, new.LightEmission, new.LightInfluence, new.Brightness = Below.Air.Glint, 1, 0, 3
		new.Color = ColorSequence.new(ROOF.Colour)
		new.EmissionDirection, new.Speed, new.SpreadAngle = Enum.NormalId.Bottom, NumberRange.new(34, 46), Vector2.new(6, 6)
		new.Lifetime, new.Rate, new.Drag = NumberRange.new(S.High / 46, S.High / 40), 9, 0
		new.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.4), NumberSequenceKeypoint.new(0.85, 1.6), NumberSequenceKeypoint.new(1, 0) })
		new.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, 0.1), NumberSequenceKeypoint.new(0.9, 0.2), NumberSequenceKeypoint.new(1, 1) })
		new.Parent = p
		shower, e = new, new
	end
	local a = chance(n, 3, 71) * 2 * math.pi
	local r = S.Near + (S.Far - S.Near) * chance(n, 5, 72)
	local part = (e :: ParticleEmitter).Parent :: Part
	part.CFrame = CFrame.new(eye.X + math.cos(a) * r, Below.Sea + S.High, eye.Z + math.sin(a) * r);
	(e :: ParticleEmitter).Enabled = true
end

-- the one that swims past: fixed pieces, bent along its way
local bodyK = 0.3
local function swim(eye: Vector3, now: number, parts: { BasePart }, places: { CFrame })
	local list = vault:body(eye.X, eye.Z, now)
	local used: { [string]: number } = {}
	if list then
		local m = list[#list // 2]
		local d = (Vector3.new(m.x, m.y, m.z) - eye).Magnitude
		local k = math.min(vault:draw(d) * ROOF.Body.Front / d, 1)
		if math.abs(bodyK / k - 1) > 0.04 then bodyK = k end
		for _, q in list do
			local n = (used[q.name] or 0) + 1
			used[q.name] = n
			local pool = body[q.name] or {}
			body[q.name] = pool
			local p = pool[n]
			if not p then
				p = copy("Vault_" .. q.name) :: BasePart
				if not p then continue end
				pool[n] = p
			end
			if not p.Parent then p.Parent = folder end
			local size = (p:GetAttribute("Full") :: Vector3) * Vector3.new(q.long, q.tall, q.wide) * bodyK
			if (size - p.Size).Magnitude > size.Magnitude * 0.03 then p.Size = size end
			table.insert(parts, p)
			table.insert(places, CFrame.new(eye + (Vector3.new(q.x, q.y, q.z) - eye) * bodyK) * CFrame.Angles(0, q.yaw, 0) * CFrame.Angles(q.roll, 0, 0) * CFrame.new((p:GetAttribute("Offset") :: Vector3) * Vector3.new(q.long, q.tall, q.wide) * bodyK) * (p:GetAttribute("Turn") :: CFrame))
		end
	end
	for name, pool in body do
		for n = (used[name] or 0) + 1, #pool do pool[n].Parent = nil end
	end
end

function BelowRoof.frame()
	local camera = workspace.CurrentCamera
	if not camera or not folder or #order == 0 then return end
	local eye = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	local t = now % 86400
	local parts: { BasePart }, places: { CFrame } = {}, {}
	local still = lastEye ~= nil and (eye - lastEye).Magnitude < 0.02
	lastEye = eye
	for _, h in order do
		local f = h.field
		local moved = not still
		if h.k == 0 or math.abs(h.want / h.k - 1) > 0.04 then setSize(h) moved = true end
		local k = h.k
		local home = CFrame.new(eye + (Vector3.new(f.x, ROOF.Height, f.z) - eye) * k) * CFrame.Angles(0, f.yaw, 0)
		for _, q in h.pieces do
			local pivot = q.pivot
			if pivot then -- threads sway on the line they hang on
				table.insert(parts, q.part)
				table.insert(places, home * CFrame.new(pivot * k) * CFrame.Angles(ROOF.Sway * math.sin(t * 0.5 + q.n * 1.9 + f.id), 0, ROOF.Sway * 0.8 * math.sin(t * 0.37 + q.n * 2.7)) * CFrame.new((q.off - pivot) * k) * q.turn)
			elseif moved then
				table.insert(parts, q.part)
				table.insert(places, home * CFrame.new(q.off * k) * q.turn)
			end
		end
	end
	local called, at = workspace:GetAttribute("BelowSwim"), workspace:GetAttribute("BelowSwimAt")
	vault.call = if called and at then { t = (called :: number) % 86400, x = (at :: Vector3).X, z = (at :: Vector3).Z } else nil
	swim(eye, now, parts, places)
	workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)

	if os.clock() > turnAt then -- one field at a time: how bright its colonies are now
		turnAt = os.clock() + ROOF.Clock[level()] / 3
		turn = turn % #order + 1
		local h = order[turn]
		local f = h.field
		local sum, over = 0, 0
		for _, q in h.pieces do
			local b: number
			if q.kind == "G" then
				b = heartGlow(f, q.n, now)
			else
				local x, z: number
				if q.kind == "P" then
					b, x, z = pocketGlow(f, q.n, now)
					if (x - eye.X) ^ 2 + (z - eye.Z) ^ 2 < 4e6 then sum += b over += 1 end
				else
					local cx, _, cz = vault:spot(f, Data[f.kind].curtains[q.n])
					b = vault:breath(cx, cz, f.id + q.n * 17, now) * vault:dim(cx, cz, now) * 1.1
				end
			end
			b = math.clamp(b, 0, 1) * h.fade
			if math.abs(b - q.bright) > 0.008 then
				q.bright = b
				q.part.Color = Color3.new(b, b, b)
			end
		end
		if over > 0 then lit += (math.clamp(sum / over, 0, 1) - lit) * 0.2 end
	end
	local home = folder:FindFirstChild("Fill") :: Part?
	if home then
		(home:FindFirstChild("RoofLight") :: PointLight).Brightness = ROOF.Fill * (0.5 + lit)
		home.CFrame = CFrame.new(camera.Focus.Position + Vector3.new(0, 24, 0))
	end
end

function BelowRoof.show(at: Vector3)
	if not folder then
		local f = Instance.new("Folder")
		f.Name, f.Parent = "BelowRoof", workspace
		folder = f
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = "Fill", true, false, false, false, false, 1, Vector3.one
		local light = Instance.new("PointLight")
		light.Name, light.Color, light.Range, light.Shadows, light.Parent = "RoofLight", ROOF.Colour, ROOF.FillFar, false, p
		p.Parent = f
	end
	local now = workspace:GetServerTimeNow()
	gather(at)
	look(at)
	cliff(at, now)
	sparks(at, now)
end

function BelowRoof.hide()
	if folder then folder:Destroy() end
	for _, shelf in spare do for _, set in shelf do for _, q in set do q.part:Destroy() end end end
	for _, pool in body do for _, p in pool do p:Destroy() end end
	folder, seenAt, lastEye, shower, showerTurn = nil, nil, nil, nil, -1
	table.clear(hung) table.clear(order) table.clear(spare) table.clear(body)
	table.clear(cliffParts) table.clear(cliffLights)
	lights = {}
end

return BelowRoof
]==]
local BLOCK = [==[	Roof = { -- BelowVault (numbers) and BelowRoof (parts): hanging rock lit by what lives on it
		Height = -1560, -- the roof; the masses hang up to 900 under it
		Mass = 2600, Deep = 900, -- half the width of a field, and how far it hangs down
		Closest = 0.64, -- never drawn larger than this share of its true size: a part may not be longer than 2048 studs
		Near = 700, Press = 0.08, -- what is farther than Near is drawn nearer, in its true direction and size: every further stud counts for so much
		Fields = { Cell = 5300, Stray = 0.26, Reach = 9600, Most = { 4, 6, 8, 9 } }, -- Most by quality level
		Waves = { Long = 5200, Speed = 210, Rest = 0.78, Own = 0.12, Strong = 0.3 },
		Flare = { Every = 80, Lasts = 7 }, -- a handful of lights that rises now and then; twelve handfuls a field
		Body = { Region = 12000, Every = 170, Speed = 130, Long = 4200, Wide = 560, Below = 800, Pieces = 20, Front = 0.6 },
		Curtain = { 0, 5, 7, 9 }, Sway = 0.045, -- curtains of threads a field, by quality level; how far they swing (radians)
		Clock = { 0.25, 0.15, 0.1, 0.07 }, -- seconds between two looks at the brightness, by quality level
		Islands = 1.15, -- the roof stays this much farther than an island that stands in front of it
		Colour = Color3.fromRGB(120, 205, 205), Fill = 0.3, FillFar = 60, -- the faint light it throws on faces and decks
		Shower = { Every = 41, Lasts = 6, Near = 220, Far = 620, High = 520 }, -- sparks that come loose and go out on the water
		Cliff = { Lights = { 5, 9, 14, 18 }, Far = 1500, Bright = 2.2, Range = 60 }, -- lights in the cracks of Rope Harbour's cliff, by quality level
	},]==]
local CLIENT = { -- old text, new text
	{ [==[if Air then
	game:GetService("RunService").PreRender:Connect(function() if under then Air.frame() end end)
end]==], [==[game:GetService("RunService").PreRender:Connect(function()
	if not under then return end
	if Air then Air.frame() end
	if Roof and LOOK == Below.Look then Roof.frame() end
end)]==] },
	{ [==[	if under and Air and camera then Air.show(core) end]==], [==[	if under and Roof and not core then Lighting.Ambient = LOOK.Ambient:Lerp(Color3.new(0, 0, 0), 0.1 - 0.13 * Roof.near() ) end -- the dark breathes with the lights overhead
	if under and Air and camera then Air.show(core) end]==] },
}
local CALLS = { [==[		{ op = "back", title = "The One Who Breathes", text = "BACK UP OR DOWN, TAKES A MINUTE", button = "Move" },]==], [==[		{ op = "back", title = "The One Who Breathes", text = "BACK UP OR DOWN, TAKES A MINUTE", button = "Move" },
		{ op = "swim", title = "The shape under the roof", text = "SWIMS PAST HERE, NORTH OF YOU, FIFTY SECONDS", button = "Call" }, -- [LivingRoof]]==] } -- the row of the F2 menu
local SERVER = { [==[	elseif op == "up" then]==], [==[	elseif op == "swim" then -- [LivingRoof] every client draws it from these two
		workspace:SetAttribute("BelowSwimAt", root.Position)
		workspace:SetAttribute("BelowSwim", workspace:GetServerTimeNow())
		return { ok = true, msg = "Look north, up at the roof" }
	elseif op == "up" then]==] }
local SHAPES = { -- name, how much of its true size the file holds, where its middle lies, its true size
	{ "VaultA_P01", 0.25, 133.16135, -490.45868, 368.66983, 1338.78671, 950.46068, 1645.93533 },
	{ "VaultA_P02", 0.25, 1831.39254, -359.37985, 1130.79381, 1207.02687, 710.64523, 1229.96658 },
	{ "VaultA_P03", 0.25, -936.0991, -334.34133, -1101.7227, 1269.03914, 655.65179, 1306.92274 },
	{ "VaultA_P04", 0.25, 617.34041, -369.94926, -882.94924, 1035.75671, 722.07413, 1672.97909 },
	{ "VaultA_P05", 0.25, 1957.15223, -134.64015, -900.43105, 943.97319, 254.43189, 1582.90965 },
	{ "VaultA_P06", 0.25, 486.00193, -355.96075, 1339.51083, 2310.87783, 703.59406, 844.55891 },
	{ "VaultA_P07", 0.25, -1542.66709, -56.3667, 1189.39175, 1762.02653, 103.23515, 1146.35622 },
	{ "VaultA_P08", 0.25, 1564.08292, -366.99125, 318.18277, 804.50971, 706.22722, 1073.62429 },
	{ "VaultA_P09", 0.25, -1464.04285, -74.39089, 586.65565, 1935.74152, 137.29559, 1948.30152 },
	{ "VaultA_P10", 0.25, -880.03664, -407.91942, 165.13681, 1030.79456, 802.0258, 1509.53475 },
	{ "VaultA_P11", 0.25, 2031.60181, -305.46502, 234.45135, 808.23768, 598.49758, 907.87549 },
	{ "VaultA_P12", 0.25, 648.50856, -453.91335, 402.16762, 1238.05853, 842.4459, 1112.2175 },
	{ "VaultA_P13", 0.25, 1381.94489, -127.64968, -949.73305, 1630.97896, 246.87142, 1603.87031 },
	{ "VaultA_P14", 0.25, -49.43983, -421.60475, -948.32135, 1102.7209, 832.77256, 1598.67021 },
	{ "VaultA_P15", 0.25, -1716.2083, -311.97693, -986.33231, 1443.03188, 612.92263, 1543.68013 },
	{ "VaultA_G01", 0.25, -871.32017, -483.97228, 640.74749, 2818.99905, 905.98583, 1872.19923 },
	{ "VaultA_G02", 0.25, -907.55932, -476.33457, 610.40089, 2634.28045, 896.83672, 1910.69823 },
	{ "VaultA_G03", 0.25, -886.23513, -429.13527, 677.4778, 2738.36842, 797.9535, 1796.49058 },
	{ "VaultA_G04", 0.25, -990.72512, -323.2881, -645.53241, 2029.48528, 573.76214, 1780.19664 },
	{ "VaultA_G05", 0.25, -887.37342, -285.70296, -536.45298, 1975.45944, 509.66337, 1902.22555 },
	{ "VaultA_G06", 0.25, -862.57183, -325.42311, -653.31228, 1853.3307, 584.05809, 1811.31029 },
	{ "VaultA_G07", 0.25, 915.12372, -316.42974, 949.51909, 2172.40102, 564.35108, 1325.98417 },
	{ "VaultA_G08", 0.25, 993.18779, -349.71256, 907.11057, 2011.25702, 639.36715, 1386.09475 },
	{ "VaultA_G09", 0.25, 1036.6499, -314.44256, 918.5128, 2016.58905, 572.44309, 1319.28381 },
	{ "VaultA_G10", 0.25, 1214.27456, -246.02874, -476.29638, 2096.78298, 431.89606, 1672.09343 },
	{ "VaultA_G11", 0.25, 1221.92555, -243.36473, -534.55075, 2113.59677, 424.20326, 1756.39882 },
	{ "VaultA_G12", 0.25, 1195.69556, -265.92971, -375.8583, 2160.73671, 477.82173, 1765.229 },
	{ "VaultA_C01", 0.25, 890.26814, -809.69145, 174.59836, 311.38745, 535.45549, 148.75014 },
	{ "VaultA_C02", 0.25, 1214.65264, -599.59849, 781.58703, 329.47494, 698.17838, 586.33539 },
	{ "VaultA_C03", 0.25, -245.72381, -889.819, 62.24831, 122.60418, 742.02432, 442.98271 },
	{ "VaultA_C04", 0.25, 885.84774, -597.06007, 176.36291, 423.80143, 519.86123, 266.64135 },
	{ "VaultA_C05", 0.25, 1455.71756, -483.75088, 685.73402, 265.22421, 781.51462, 643.60622 },
	{ "VaultA_C06", 0.25, 510.95597, -558.77711, 727.21013, 337.31737, 944.44841, 401.06458 },
	{ "VaultA_C07", 0.25, 200.81196, -606.61789, -282.86677, 351.93831, 810.60384, 466.01871 },
	{ "VaultA_C08", 0.25, -326.2807, -740.67608, -184.39579, 260.4719, 906.46, 568.2468 },
	{ "VaultA_C09", 0.25, 792.41693, -469.05406, -33.31923, 407.8606, 391.44297, 195.9544 },
	{ "VaultB_P01", 0.25, 1327.47683, -261.17939, -133.51426, 2187.57556, 514.37894, 1644.1019 },
	{ "VaultB_P02", 0.25, -648.62098, -484.49756, 998.28213, 705.11369, 956.94419, 1491.17394 },
	{ "VaultB_P03", 0.25, 715.20412, -62.49292, -1205.39762, 1561.92377, 117.1985, 1111.64257 },
	{ "VaultB_P04", 0.25, -908.49999, -399.02177, -34.18921, 1224.30474, 739.37799, 1043.87847 },
	{ "VaultB_P05", 0.25, -1199.03444, -242.97035, 1101.54105, 1062.20832, 475.5191, 1296.98846 },
	{ "VaultB_P06", 0.25, 1082.93624, -429.90645, 473.20942, 1699.93234, 830.12569, 1386.99448 },
	{ "VaultB_P07", 0.25, 1.0163, -285.24639, 100.8888, 1004.03279, 544.63882, 1377.29175 },
	{ "VaultB_P08", 0.25, -1581.9324, -331.35558, 441.027, 904.0988, 638.60994, 1049.70676 },
	{ "VaultB_P09", 0.25, -1710.65351, -66.64953, 1349.60357, 1420.48877, 120.32717, 797.42768 },
	{ "VaultB_P10", 0.25, -2098.73421, -225.11996, 318.77125, 675.57279, 436.63587, 1480.17464 },
	{ "VaultB_P11", 0.25, -1784.01928, -270.27434, -896.91771, 1305.60123, 528.86312, 1700.33106 },
	{ "VaultB_P12", 0.25, -35.45951, -424.75571, 1165.71098, 1075.8798, 841.10107, 1158.70893 },
	{ "VaultB_P13", 0.25, 1766.07729, -226.10357, -935.52226, 1336.68187, 441.57631, 1640.66982 },
	{ "VaultB_P14", 0.25, 1298.51212, -105.5474, 1184.60352, 2263.01581, 201.66414, 1134.92657 },
	{ "VaultB_P15", 0.25, -698.3329, -65.6178, -1021.96286, 1869.33163, 117.5677, 1475.67249 },
	{ "VaultB_G01", 0.25, -1569.77832, -249.74044, 858.64, 1299.35209, 443.37282, 1444.78449 },
	{ "VaultB_G02", 0.25, -1519.63695, -320.46311, 819.98514, 1385.57254, 584.87054, 1440.8292 },
	{ "VaultB_G03", 0.25, -1524.75548, -324.94873, 759.22021, 1380.48874, 579.70308, 1587.18462 },
	{ "VaultB_G04", 0.25, -1359.26335, -375.09062, -404.2739, 1771.66596, 670.91989, 1693.29272 },
	{ "VaultB_G05", 0.25, -1346.57034, -350.95727, -386.10472, 1840.88335, 632.87496, 1881.71229 },
	{ "VaultB_G06", 0.25, -1389.04439, -368.68009, -323.11979, 1766.79961, 672.64691, 1525.17629 },
	{ "VaultB_G07", 0.25, 197.54649, -478.71634, 764.20086, 2148.76621, 891.4486, 1640.3485 },
	{ "VaultB_G08", 0.25, 165.1066, -490.53736, 739.92344, 1897.88462, 895.32838, 1661.67043 },
	{ "VaultB_G09", 0.25, 165.97691, -482.00009, 759.00862, 2082.85167, 876.11395, 1644.98257 },
	{ "VaultB_G10", 0.25, 812.2929, -258.12292, -415.3099, 2233.4604, 444.15463, 2228.13668 },
	{ "VaultB_G11", 0.25, 793.01465, -255.55194, -377.49007, 1821.84729, 436.32637, 2179.46607 },
	{ "VaultB_G12", 0.25, 730.00082, -245.47468, -408.81831, 1896.9049, 407.83868, 2246.90046 },
	{ "VaultB_C01", 0.25, 1818.65727, -359.71233, -906.91854, 309.6192, 430.97715, 220.94737 },
	{ "VaultB_C02", 0.25, 878.23592, -353.16334, -349.17415, 163.50581, 518.53809, 552.49553 },
	{ "VaultB_C03", 0.25, 539.09408, -746.45772, 578.01496, 372.2171, 637.78271, 230.55358 },
	{ "VaultB_C04", 0.25, -742.06686, -530.06408, 840.94215, 322.0043, 936.76691, 523.58171 },
	{ "VaultB_C05", 0.25, 935.421, -633.63969, 86.07685, 305.93124, 1062.28816, 682.48802 },
	{ "VaultB_C06", 0.25, -43.87004, -563.72504, 936.68228, 292.96975, 1016.69843, 447.45455 },
	{ "VaultB_C07", 0.25, -124.52654, -419.31111, 1143.29072, 302.15519, 694.97024, 432.4125 },
	{ "VaultB_C08", 0.25, -613.44575, -707.90754, 951.20758, 178.57379, 788.17509, 323.98034 },
	{ "VaultB_C09", 0.25, -1271.0446, -494.07721, 174.9113, 383.57527, 865.33925, 444.02827 },
	{ "VaultC_P01", 0.25, -1963.56504, -343.69912, -528.94761, 939.55611, 678.31329, 2438.51255 },
	{ "VaultC_P02", 0.25, 1609.95968, -335.00519, -433.63235, 1649.67141, 657.62137, 1173.33294 },
	{ "VaultC_P03", 0.25, -1463.78445, -421.03339, 817.63075, 1537.37946, 809.50516, 1273.71096 },
	{ "VaultC_P04", 0.25, -1312.57086, -469.83733, -468.29709, 1034.83309, 895.03522, 1513.14585 },
	{ "VaultC_P05", 0.25, -485.45338, -70.18757, -1339.99519, 2364.35952, 132.30818, 840.53457 },
	{ "VaultC_P06", 0.25, -282.88672, -422.25764, -167.49129, 1106.11821, 724.55556, 710.45021 },
	{ "VaultC_P07", 0.25, -189.26399, -487.89474, 501.59033, 1251.37336, 884.09199, 839.29599 },
	{ "VaultC_P08", 0.25, 1412.21071, -329.70679, 808.65201, 2033.16664, 647.16531, 1855.69358 },
	{ "VaultC_P09", 0.25, -1617.18964, -62.21643, 1223.53371, 1632.17887, 115.02611, 1081.48554 },
	{ "VaultC_P10", 0.25, 1983.34151, -139.24795, -965.34637, 906.59733, 265.97424, 1575.21256 },
	{ "VaultC_P11", 0.25, -114.20621, -552.76673, 1086.21934, 1495.11894, 1094.53372, 1342.72102 },
	{ "VaultC_P12", 0.25, 1447.52802, -335.62537, -1054.67448, 1571.45592, 656.38102, 1405.83845 },
	{ "VaultC_P13", 0.25, -732.09002, -195.73987, -869.92124, 1602.89829, 365.12825, 1043.19836 },
	{ "VaultC_P14", 0.25, 399.46273, -234.27938, -620.87315, 934.51505, 443.33934, 1610.48557 },
	{ "VaultC_P15", 0.25, 732.1652, -277.53124, 1271.4653, 2537.21721, 547.36521, 972.22911 },
	{ "VaultC_G01", 0.25, -897.64446, -343.00451, 865.43159, 2440.8882, 634.2907, 1395.48125 },
	{ "VaultC_G02", 0.25, -976.52905, -410.67843, 863.29565, 2094.63814, 727.17061, 1446.23965 },
	{ "VaultC_G03", 0.25, -864.69885, -341.26982, 836.92735, 2487.943, 613.29953, 1414.61974 },
	{ "VaultC_G04", 0.25, -1118.60018, -346.58234, -450.82598, 2177.27149, 560.73947, 1146.30429 },
	{ "VaultC_G05", 0.25, -1059.78327, -367.703, -383.38814, 2202.55033, 587.00483, 1030.34094 },
	{ "VaultC_G06", 0.25, -1103.54508, -322.91582, -422.85548, 2048.75539, 507.37962, 1087.96171 },
	{ "VaultC_G07", 0.25, 602.55655, -563.13509, 432.44258, 2454.25862, 1059.9111, 2299.62252 },
	{ "VaultC_G08", 0.25, 587.52973, -382.49621, 305.40574, 2491.69889, 707.4117, 2531.64938 },
	{ "VaultC_G09", 0.25, 520.87231, -352.32085, 401.25914, 2247.02894, 637.69565, 2296.86321 },
	{ "VaultC_G10", 0.25, 666.01753, -171.76411, -932.3822, 3074.88709, 277.45837, 1292.26621 },
	{ "VaultC_G11", 0.25, 565.26584, -237.93706, -892.55032, 2924.8429, 408.92056, 1292.62049 },
	{ "VaultC_G12", 0.25, 706.25222, -179.78955, -946.92248, 2905.07006, 292.02832, 1264.65063 },
	{ "VaultC_C01", 0.25, -1233.5034, -725.61014, 96.32404, 383.99333, 884.77685, 455.2518 },
	{ "VaultC_C02", 0.25, 4.12134, -664.9971, 821.55468, 128.9627, 1215.01289, 358.39328 },
	{ "VaultC_C03", 0.25, 1295.53074, -510.26438, -723.16555, 568.60186, 840.69098, 189.64974 },
	{ "VaultC_C04", 0.25, -694.44632, -497.61934, 943.64046, 415.81679, 866.32006, 224.80037 },
	{ "VaultC_C05", 0.25, 124.78894, -447.74952, -301.94666, 122.64573, 677.06619, 398.42272 },
	{ "VaultC_C06", 0.25, 669.17011, -366.79141, 1405.90727, 538.32006, 618.95762, 281.81123 },
	{ "VaultC_C07", 0.25, 497.76604, -426.38445, 297.87938, 363.87007, 652.70145, 142.03181 },
	{ "VaultC_C08", 0.25, -1532.24554, -438.44627, -556.69797, 507.04229, 704.8623, 246.03008 },
	{ "VaultC_C09", 0.25, -1083.72024, -795.38964, -116.92221, 236.67833, 745.46319, 529.02149 },
	{ "Vault_BHead", 100, 0, 0, -0.0093, 1, 0.61058, 1.0186 },
	{ "Vault_BMidA", 100, 0, 0.0681, -0, 1.12, 0.86477, 1.03322 },
	{ "Vault_BMidB", 100, 0, 0.06064, 0.00295, 1.12, 0.87971, 1.04386 },
	{ "Vault_BTail", 100, 0, -0, -0, 1, 0.4924, 1 },
	{ "Vault_BFin", 100, 0, -0, -0, 1, 0.04924, 0.2804 },
	{ "Vault_Cliff1", 0.25, 3.70186, 267.85527, 15.00078, 940.4559, 318.53651, 420.76177 },
	{ "Vault_Cliff2", 0.25, 93.43683, 270.46048, 17.81437, 754.40631, 314.87089, 424.68851 },
	{ "Vault_Cliff3", 0.25, 14.2048, 268.3689, 30.71507, 921.12529, 322.3222, 445.50798 },
	{ "Vault_Cliff4", 0.25, -0.77392, 309.67815, 55.74055, 897.40706, 231.65697, 401.21248 },
	{ "Vault_Cliff5", 0.25, -5.61389, 286.463, 41.41985, 909.65539, 284.42506, 418.71398 },
	{ "Vault_Cliff6", 0.25, -5.52436, 275.99608, 23.77513, 903.3092, 307.48843, 364.39945 },
}
local lib = assert(ServerStorage:FindFirstChild("BelowLibrary"), "no BelowLibrary")
local data = assert(RS:FindFirstChild("Below"), "no Below")
local roof = assert(RS:FindFirstChild("BelowRoof"), "no BelowRoof")
local client = assert(Starter:FindFirstChild("BelowClient"), "no BelowClient")
local server = assert(game:GetService("ServerScriptService"):FindFirstChild("BelowServer", true), "no BelowServer")
local function trim(s) return (string.gsub(string.gsub(s, "^\n", ""), "\n$", "")) end
local function swap(src, old, new, what)
	old, new = trim(old), trim(new)
	local is, was = string.find(src, new, 1, true), string.find(src, old, 1, true)
	if is and (not was or #new > #old) then return src end -- done already (the longer text may hold the shorter one)
	local a = assert(string.find(src, old, 1, true), "line not found: " .. what)
	assert(not string.find(src, old, a + 1, true), "line found twice: " .. what)
	return src:sub(1, a - 1) .. new .. src:sub(a + #old)
end
local function block(src, new) -- the part Roof = { ... } of Below
	local a = assert(string.find(src, "\n\tRoof = {", 1, true), "no Roof in Below")
	local _, b = string.find(src, "\n\t},", a, true)
	return src:sub(1, a) .. trim(new) .. src:sub(assert(b) + 1), src:sub(a + 1, b)
end
local kept = lib:FindFirstChild("RoofKept")
local d, c, v = data.Source:gsub("\r\n", "\n"), (client.Source:gsub("\r\n", "\n")), (server.Source:gsub("\r\n", "\n"))
if undo then
	if not kept then log("nothing to take back") return done("LivingRoof") end
	data.Source = swap(block(d, kept.Block.Value), CALLS[2], CALLS[1], "F2 row")
	server.Source = swap(v, SERVER[2], SERVER[1], "server")
	for i, p in CLIENT do c = swap(c, p[2], p[1], "client " .. i) end
	client.Source, roof.Source = c, kept.Roof.Value
	for name in NEW do local s = RS:FindFirstChild(name) if s then s.Parent = nil end end
	kept.Parent = nil
	local shelf = RS:FindFirstChild("BelowVaultMeshes")
	if shelf then shelf.Parent = lib end -- kept: the shapes need no second upload
	log("the old roof is back")
	return done("LivingRoof")
end
-- the shapes: measured against the table, turned back the way they were drawn, and filed where the client can copy them
local shelf = RS:FindFirstChild("BelowVaultMeshes") or lib:FindFirstChild("BelowVaultMeshes") or Instance.new("Folder")
shelf.Name = "BelowVaultMeshes"
local seen = {}
for _, p in workspace:GetDescendants() do
	if p:IsA("MeshPart") and (string.find(p.Name, "^Vault") or string.find(p.Name, "^Mark%a__Below_Vault1")) then seen[(string.gsub(p.Name, "%.%d%d%d$", ""))] = p end
end
local O, X, Y = seen.MarkO__Below_Vault1, seen.MarkX__Below_Vault1, seen.MarkY__Below_Vault1
local wrong, missing, filed, took = {}, {}, 0, {}
if O and X and Y then
	local s = (X.Position - O.Position).Magnitude / 40
	local ex, ez = (X.Position - O.Position).Unit, -(Y.Position - O.Position).Unit
	local T = CFrame.fromMatrix(O.Position, ex, ez:Cross(ex), ez)
	log(("the file came in at %.4f times its size"):format(s))
	for _, m in SHAPES do
		local name, part, cx, cy, cz, sx, sy, sz = table.unpack(m)
		local p = seen[name]
		if p then
			local rel = T:ToObjectSpace(p.CFrame)
			local at, size = rel.Position / s / part, p.Size / s / part
			local full, most = Vector3.new(sx, sy, sz), math.max(sx, sy, sz)
			local far, off = (at - Vector3.new(cx, cy, cz)).Magnitude, (size - full).Magnitude
			local r = rel.RightVector
			if far > most * 0.01 or off > most * 0.01 then
				table.insert(wrong, ("%s: place off %.3f, size off %.3f of %.1f"):format(name, far, off, most))
			elseif math.abs(rel.UpVector.Y) < 0.999 or math.abs(r.X) < 0.999 then
				table.insert(wrong, name .. ": turned on its side")
			else
				local q = p:Clone()
				q.Name, q.Anchored, q.CanCollide, q.CanTouch, q.CanQuery, q.CastShadow = name, true, false, false, false, false
				q.Material, q.Color, q.TextureID = Enum.Material.Neon, Color3.new(1, 1, 1), ""
				for _, x in q:GetChildren() do x:Destroy() end
				-- always drawn whole: the engine's own coarser version would eat the small lights
				q:ApplyMesh(game:GetService("AssetService"):CreateMeshPartAsync(q.MeshContent, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise }))
				q.Size, q.DoubleSided = p.Size / s, true
				q.CFrame = CFrame.identity
				q:SetAttribute("Full", full)
				q:SetAttribute("Offset", Vector3.new(cx, cy, cz))
				q:SetAttribute("Turn", CFrame.fromMatrix(Vector3.zero, Vector3.new(math.round(r.X), 0, 0), Vector3.new(0, math.round(rel.UpVector.Y), 0), Vector3.new(0, 0, math.round(r.X) * math.round(rel.UpVector.Y))))
				local was = shelf:FindFirstChild(name)
				if was then was:Destroy() end
				q.Parent = shelf
				table.insert(took, p)
				filed += 1
			end
		end
	end
end
for _, m in SHAPES do if not shelf:FindFirstChild(m[1]) then table.insert(missing, m[1]) end end
log(("shapes filed now %d, wrong %d, missing %d"):format(filed, #wrong, #missing))
for i, w in wrong do if i <= 20 then log("WRONG " .. w) end end
if #missing > 0 then
	log("nothing else changed; import Below_Vault1.fbx and run this again. Missing: " .. table.concat(missing, ", ", 1, math.min(#missing, 12)))
	return done("LivingRoof")
end
if #took > 0 then -- the imported copies go; an emptied shell goes with them
	local tops = {}
	for _, p in { O, X, Y } do table.insert(took, p) end
	for _, p in took do
		local top = p
		while top.Parent and top.Parent ~= workspace do top = top.Parent end
		tops[top] = true
		p.Parent = nil
	end
	for top in tops do
		local left = top:IsA("BasePart")
		for _, x in top:GetDescendants() do if x:IsA("BasePart") then left = true end end
		if not left then top.Parent = nil end
	end
end
shelf.Parent = RS
-- all changes are made in the air first: if a line is missing, nothing is touched
local newData, oldBlock = block(d, BLOCK)
newData = swap(newData, CALLS[1], CALLS[2], "F2 row")
v = swap(v, SERVER[1], SERVER[2], "server")
for i, p in CLIENT do c = swap(c, p[1], p[2], "client " .. i) end
for name, src in { Below = newData, BelowClient = c, BelowServer = v, BelowRoof = ROOF, BelowVault = NEW.BelowVault, BelowVaultData = NEW.BelowVaultData, BelowCliffGlow = NEW.BelowCliffGlow } do
	local f, e = loadstring(src, name)
	assert(f, e)
end
if not kept then
	kept = Instance.new("Folder")
	kept.Name = "RoofKept"
	for name, text in { Block = oldBlock, Roof = roof.Source } do
		local v = Instance.new("StringValue")
		v.Name, v.Value, v.Parent = name, text, kept
	end
	kept.Parent = lib
end
for name, src in NEW do
	local s = RS:FindFirstChild(name) or Instance.new("ModuleScript")
	s.Name, s.Source, s.Parent = name, trim(src) .. "\n", RS
end
data.Source, client.Source, server.Source, roof.Source = newData, c, v, trim(ROOF) .. "\n"
log("living roof laid: 7 scripts")
return done("LivingRoof")

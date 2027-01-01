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
	return 1 + near * (0.5 * before - 0.42 * behind)
end

return Vault
]==],
	BelowVaultData = [==[--!strict
-- Purpose: what the game must know of the three great fields of the roof and their lights. Numbers only, made by src-jan1/vault.py, don't edit.
-- Dependencies: none. Public: a list of { pockets = { x, up, z, size, quarter }, curtains = { x, up, z of the line they hang on, quarter }, groups = { x, up, z of a quarter: lights G1 and G2 belong to the first, and so on }, bright = { x, up, z, size, group } }, studs from the field's middle on the roof.
return {
	{ name = "A",
		pockets = { { 310, -460, 341, 1.13, 4 }, { 1520, -379, -40, 1.18, 4 }, { -516, -392, -101, 0.83, 1 }, { 1904, -543, 903, 0.6, 3 }, { 898, -653, 289, 0.85, 4 }, { -1963, -72, -1044, 1.17, 2 }, { -1434, -287, -1066, 0.96, 2 }, { -883, -400, -769, 0.77, 2 }, { 831, -190, 850, 1.25, 3 }, { -205, -205, -905, 0.76, 2 }, { 1235, -166, 1204, 0.72, 3 }, { 1435, -412, 492, 1.05, 3 }, { -1845, -314, -519, 0.9, 1 }, { 224, -676, -298, 0.72, 1 }, { 1787, -76, -1068, 1.06, 4 } },
		curtains = { { 957, -550, 512, 4 }, { 1289, -384, 1048, 3 }, { -310, -693, -182, 1 }, { 912, -704, 271, 4 }, { 1384, -386, -183, 4 }, { 553, -481, 277, 4 }, { 280, -702, -106, 1 }, { -325, -507, 147, 1 }, { 866, -725, 189, 4 } },
		groups = { { -824, -440, -316 }, { -1287, -216, -972 }, { 1223, -299, 809 }, { 1140, -375, -132 } },
		bright = { { 373, -437, 531, 30, 7 }, { 431, -387, 720, 30, 8 }, { 246, -615, 457, 30, 7 }, { 371, -429, 528, 30, 7 }, { 125, -825, 179, 30, 8 }, { -98, -541, 322, 30, 8 }, { 1591, -610, -34, 30, 7 }, { -446, -344, -147, 30, 1 }, { -362, -444, -127, 30, 1 }, { -642, -432, -201, 30, 1 }, { -444, -485, -53, 30, 2 }, { -185, -425, -342, 30, 1 }, { 1841, -598, 857, 30, 5 }, { 1954, -129, 677, 30, 6 }, { 792, -462, 402, 30, 8 }, { 1143, -761, 327, 30, 7 }, { -1938, -47, -898, 30, 4 }, { -2080, -39, -1096, 30, 3 }, { -1807, -78, -989, 30, 4 }, { -1530, -101, -912, 30, 4 }, { -1437, -246, -1283, 30, 4 }, { -1697, -250, -995, 30, 3 }, { -1344, -251, -1227, 30, 3 }, { -1679, -406, -1055, 30, 4 }, { 790, -41, 881, 30, 5 }, { 734, -60, 825, 30, 6 }, { 986, -281, 700, 30, 6 }, { 1010, -497, 988, 30, 5 }, { -194, -99, -1023, 30, 3 }, { -378, -304, -860, 30, 4 }, { -136, -93, -1185, 30, 3 }, { 1268, -154, 1220, 30, 6 }, { 1505, -192, 350, 30, 5 }, { 1322, -612, 422, 30, 5 }, { 1574, -120, 638, 30, 5 }, { -1864, -320, -342, 30, 1 }, { 183, -646, -418, 30, 2 }, { 514, -318, -364, 30, 1 }, { 94, -658, -429, 30, 2 }, { 478, -533, -3, 30, 2 }, { 1830, -111, -1329, 30, 7 }, { 2285, -94, -537, 30, 8 }, { 1963, -46, -1228, 30, 7 }, { 1946, -68, -931, 30, 8 } },
	},
	{ name = "B",
		pockets = { { 1033, -162, 340, 0.55, 4 }, { -638, -295, 481, 0.55, 3 }, { 843, -275, -369, 1.24, 4 }, { 685, -227, 1030, 1.01, 3 }, { -1035, -444, 33, 0.84, 2 }, { -793, -252, 1059, 1.47, 1 }, { 498, -534, 472, 0.86, 3 }, { -1413, -124, 1299, 0.59, 1 }, { -1499, -257, 535, 0.73, 2 }, { 6, -502, 892, 0.85, 3 }, { 1527, -299, -742, 0.88, 4 }, { 1435, -158, -163, 0.99, 4 }, { -2004, -406, -62, 0.67, 2 }, { -1579, -348, -373, 0.71, 2 }, { -2058, -78, 675, 1.16, 1 } },
		curtains = { { 1878, -206, -777, 4 }, { 966, -415, -383, 4 }, { 550, -490, 402, 3 }, { -874, -286, -47, 2 }, { 978, -332, 280, 4 }, { 88, -438, 708, 3 }, { 1472, -173, -315, 4 }, { -557, -660, 1003, 1 }, { 1105, -396, -481, 4 } },
		groups = { { -1329, -172, 952 }, { -1488, -367, 39 }, { 280, -389, 772 }, { 1184, -236, -319 } },
		bright = { { 1020, -357, 284, 30, 8 }, { -354, -346, 717, 30, 6 }, { -696, -250, 436, 30, 6 }, { -584, -279, 443, 30, 6 }, { -749, -118, 380, 30, 6 }, { 777, -424, -403, 30, 8 }, { 868, -127, -109, 30, 8 }, { 715, -239, -311, 30, 7 }, { 1030, -146, -767, 30, 8 }, { 1087, -288, -623, 30, 8 }, { 517, -111, 1193, 30, 6 }, { 660, -188, 1086, 30, 6 }, { -1295, -520, -75, 30, 3 }, { -1002, -444, 81, 30, 4 }, { -570, -80, 1233, 30, 2 }, { -514, -85, 1237, 30, 2 }, { -764, -80, 1155, 30, 2 }, { -1036, -84, 739, 30, 2 }, { -783, -578, 933, 30, 1 }, { -651, -429, 1081, 30, 2 }, { -1007, -75, 752, 30, 2 }, { 642, -731, 685, 30, 6 }, { 527, -565, 170, 30, 5 }, { -1514, -103, 1523, 30, 2 }, { -1529, -89, 1167, 30, 1 }, { -1336, -293, 486, 30, 4 }, { -1356, -354, 557, 30, 4 }, { -1251, -477, 691, 30, 3 }, { -1294, -290, 462, 30, 4 }, { 1649, -316, -701, 30, 8 }, { 1344, -186, 1, 30, 8 }, { 1245, -274, -323, 30, 8 }, { 1466, -68, 181, 30, 8 }, { -1827, -369, -91, 30, 4 }, { -1671, -456, -489, 30, 4 }, { -1629, -231, -263, 30, 3 }, { -1919, -54, 687, 30, 2 }, { -1957, -38, 646, 30, 1 }, { -2032, -112, 431, 30, 2 }, { -2139, -85, 382, 30, 2 }, { -2104, -57, 455, 30, 2 } },
	},
	{ name = "C",
		pockets = { { -1917, -363, -159, 0.74, 2 }, { 1016, -432, 325, 0.48, 3 }, { -1304, -492, -530, 1.15, 2 }, { -469, -784, 358, 0.86, 1 }, { -784, -392, -161, 1.07, 2 }, { 1761, -187, -57, 0.8, 4 }, { 1421, -380, -976, 1.29, 4 }, { -261, -526, 814, 1.12, 1 }, { -1013, -736, 668, 0.48, 1 }, { 1100, -193, -562, 0.79, 4 }, { -1383, -396, -17, 1.42, 2 }, { -163, -211, -211, 1.16, 4 }, { 293, -258, 1468, 0.75, 3 }, { 522, -269, 147, 0.83, 3 }, { 1361, -79, 1175, 0.86, 3 } },
		curtains = { { -1148, -609, 231, 2 }, { 212, -310, -436, 4 }, { 1346, -642, -830, 4 }, { -857, -611, -102, 2 }, { -1329, -435, -566, 2 }, { -1034, -654, 641, 1 }, { 1159, -512, -1007, 4 }, { 629, -416, 1408, 3 }, { 431, -337, 86, 3 } },
		groups = { { -439, -645, 635 }, { -1291, -416, -207 }, { 791, -227, 834 }, { 944, -264, -515 } },
		bright = { { -2025, -365, -44, 30, 4 }, { -1722, -195, -71, 30, 4 }, { -1919, -411, -23, 30, 3 }, { -1866, -417, -226, 30, 4 }, { 972, -450, 197, 30, 5 }, { -1306, -505, -375, 30, 4 }, { -992, -480, -509, 30, 3 }, { -1345, -527, -690, 30, 3 }, { -1052, -405, -569, 30, 4 }, { -1507, -549, -622, 30, 4 }, { -497, -819, 254, 30, 1 }, { -726, -660, 506, 30, 1 }, { -330, -768, 313, 30, 2 }, { -674, -154, -163, 30, 4 }, { -723, -213, -320, 30, 4 }, { -752, -217, -207, 30, 4 }, { -916, -593, -359, 30, 3 }, { 1774, -185, -261, 30, 7 }, { 1640, -79, -1281, 30, 7 }, { 1511, -261, -989, 30, 7 }, { -593, -716, 831, 30, 1 }, { -107, -336, 612, 30, 1 }, { -1007, -711, 787, 30, 1 }, { 995, -28, -494, 30, 7 }, { 1398, -134, -607, 30, 8 }, { -1494, -398, -143, 30, 4 }, { -1181, -696, -162, 30, 3 }, { -1485, -295, 87, 30, 3 }, { -1297, -470, 204, 30, 3 }, { -1530, -304, -94, 30, 3 }, { -1432, -320, -243, 30, 4 }, { -430, -196, -18, 30, 8 }, { -413, -304, 12, 30, 7 }, { -265, -146, 25, 30, 8 }, { -297, -102, -247, 30, 8 }, { 172, -130, 1458, 30, 6 }, { 194, -102, 1393, 30, 5 }, { 706, -312, 1495, 30, 5 }, { 601, -350, -182, 30, 6 }, { 703, -167, -41, 30, 6 }, { 1591, -66, 1089, 30, 5 }, { 1028, -61, 1325, 30, 5 }, { 1438, -83, 1288, 30, 6 }, { 1274, -96, 1012, 30, 6 } },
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
type Hung = { field: any, pieces: { Piece }, full: boolean, turnTo: boolean, mix: number, k: number, want: number, fade: number } -- mix: 0 = the quarters breathe as one (as the far shapes do), 1 = every colony for itself
local folder: Folder? = nil
local hung: { [number]: Hung } = {} -- by the field's id
local order: { Hung } = {}
local spare: { [string]: { { Piece } } } = {} -- a field's pieces wait here for the next field of its kind
local body: { [string]: { BasePart } } = {}
local cliffParts: { BasePart } = {}
local cliffLights: { PointLight } = {}
local lights: { any } = {}
local seenAt: Vector3? = nil
local lastEye: Vector3? = nil
local lastNow = 0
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

local function shelf(kind: number, full: boolean): { { Piece } }
	local name = kind .. (if full then "full" else "far")
	spare[name] = spare[name] or {}
	return spare[name]
end
local function putAway(h: Hung)
	for _, q in h.pieces do q.part.Parent, q.bright = nil, -1 end
	table.insert(shelf(h.field.kind, h.full), h.pieces)
end

local function pieces(kind: number, full: boolean): { Piece }
	local old = table.remove(shelf(kind, full))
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
	if not full then
		add("F", 4)
		return out
	end
	add("P", #Data[kind].pockets)
	add("G", 8)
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

-- colonies, and the small hearts of light on them (two rhythms in each quarter of a field)
local function quarterGlow(f: any, n: number, now: number): (number, number, number)
	local x, _, z = vault:spot(f, Data[f.kind].groups[n])
	return vault:breath(x, z, f.id + n * 17, now) * vault:dim(x, z, now), x, z
end
local function pocketGlow(f: any, n: number, now: number): (number, number, number)
	local x, _, z = vault:spot(f, Data[f.kind].pockets[n])
	return vault:breath(x, z, f.id + n * 17, now) * vault:dim(x, z, now), x, z
end
local function heartGlow(f: any, n: number, now: number): number
	local x, _, z = vault:spot(f, Data[f.kind].groups[(n - 1) // 2 + 1])
	return (vault:breath(x, z, f.id + n * 31, now) * 0.8 + 0.35 * vault:flare(f.id + n * 53, now)) * vault:dim(x, z, now)
end

function BelowRoof.lights(): { any } return lights end
function BelowRoof.glow(i: number, now: number): number
	local l = lights[i]
	if not l then return 0 end
	local h = hung[l.field.id]
	local quarter = if l.soft then Data[l.field.kind].pockets[l.pocket][5] else (l.group - 1) // 2 + 1
	local all, own = (quarterGlow(l.field, quarter, now)), 0
	if h and h.mix > 0 then own = if l.soft then (pocketGlow(l.field, l.pocket, now)) else heartGlow(l.field, l.group, now) end
	return math.clamp(all + (own - all) * (if h then h.mix else 0), 0, 1)
end
function BelowRoof.near(): number return lit end

local function gather(at: Vector3)
	if seenAt and (at - seenAt).Magnitude < 150 then return end
	seenAt = at
	local all = vault:fields(at.X, at.Z)
	local most = ROOF.Fields.Most[level()]
	local edge = if all[most + 1] then math.min(all[most + 1].d, ROOF.Fields.Reach) else ROOF.Fields.Reach
	local keep: { [number]: boolean } = {}
	local near: { { h: Hung, d: number } } = {}
	local changed = false
	table.clear(order)
	for n = 1, math.min(most, #all) do
		local f = all[n]
		keep[f.id] = true
		local h = hung[f.id]
		if not h then
			local full = lastEye == nil and n <= ROOF.Fields.Full[level()]
			h = { field = f, pieces = pieces(f.kind, full), full = full, turnTo = full, mix = if full then 1 else 0, k = 0, want = 0.2, fade = 0 }
			hung[f.id] = h
			changed = true
		end
		near[n] = { h = h, d = f.d - (if h.turnTo then 500 else 0) } -- one that is whole stays so a little longer, or two would swap back and forth
		h.fade = math.clamp((edge - f.d) / (edge * 0.12), 0, 1) -- the last one comes up out of the dark, it never pops
		table.insert(order, h)
	end
	for id, h in hung do
		if not keep[id] then
			putAway(h)
			hung[id] = nil
			changed = true
		end
	end
	table.sort(near, function(a, b) return a.d < b.d end)
	for n, v in near do v.h.turnTo = n <= ROOF.Fields.Full[level()] end
	if changed then list() end
end

-- how bright its pieces are now; also how much light hangs right overhead
local function colour(h: Hung, eye: Vector3, now: number): (number, number)
	local f = h.field
	local sum, over = 0, 0
	for _, q in h.pieces do
		local b: number
		if q.kind == "F" then
			b = (quarterGlow(f, q.n, now))
		elseif q.kind == "G" then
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
		if q.kind ~= "F" and h.mix < 1 then
			local D = Data[f.kind]
			local all = (quarterGlow(f, if q.kind == "G" then (q.n - 1) // 2 + 1 elseif q.kind == "P" then D.pockets[q.n][5] else D.curtains[q.n][4], now))
			b = all + (b - all) * h.mix
		end
		b = math.clamp(b, 0, 1) * h.fade
		if math.abs(b - q.bright) > 0.008 then
			q.bright = b
			q.part.Color = Color3.new(b, b, b)
		end
	end
	return sum, over
end

-- from far shapes to whole ones and back: only while the quarters breathe as one do the two look the same, so that comes first
local function change(h: Hung, step: number)
	if h.full ~= h.turnTo and h.mix <= 0 then
		putAway(h)
		h.full = h.turnTo
		h.pieces, h.k = pieces(h.field.kind, h.full), 0
		colour(h, workspace.CurrentCamera.CFrame.Position, workspace:GetServerTimeNow())
	end
	h.mix = math.clamp(h.mix + (if h.full and h.turnTo then step else -step), 0, 1)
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
	local since = math.min(now - lastNow, 0.1)
	lastNow = now
	for _, h in order do
		change(h, since / ROOF.Fields.Turn)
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
		local sum, over = colour(h, eye, now)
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
	for _, sets in spare do for _, set in sets do for _, q in set do q.part:Destroy() end end end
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
		Closest = 0.57, -- never drawn larger than this share of its true size: a part may not be longer than 2048 studs
		Near = 700, Press = 0.08, -- what is farther than Near is drawn nearer, in its true direction and size: every further stud counts for so much
		Fields = { Cell = 3700, Stray = 0.18, Reach = 9600, Most = { 7, 9, 11, 12 }, Full = { 1, 1, 2, 3 }, Turn = 3 }, -- by quality level: Most are hung, the nearest Full of them in all their shapes, the others in four light ones; Turn: seconds the change takes
		Waves = { Long = 5200, Speed = 210, Rest = 0.78, Own = 0.12, Strong = 0.3 },
		Flare = { Every = 80, Lasts = 7 }, -- a handful of lights that rises now and then; eight handfuls a field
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
	{ "VaultA_P01", 0.25, -233.31348, -510.27753, 871.57572, 1737.43723, 1010.2722, 1781.98828 },
	{ "VaultA_P02", 0.25, 1731.02093, -414.21024, -184.30997, 1402.53453, 815.98801, 1076.73384 },
	{ "VaultA_P03", 0.25, -879.16875, -509.95497, 562.71086, 1632.58401, 1010.41169, 2368.89954 },
	{ "VaultA_P04", 0.25, 1981.93195, -341.23048, 963.2862, 907.57741, 674.34649, 1564.7896 },
	{ "VaultA_P05", 0.25, 915.82962, -492.86897, 56.80721, 703.24182, 851.21491, 1023.53098 },
	{ "VaultA_P06", 0.25, -2082.35495, -130.28082, -1170.19175, 710.73858, 247.68577, 1175.96125 },
	{ "VaultA_P07", 0.25, -1297.26367, -298.22313, -1153.05007, 1073.64063, 585.41504, 1204.26802 },
	{ "VaultA_P08", 0.25, -898.60925, -428.7677, -968.7445, 872.26031, 839.2075, 1508.64671 },
	{ "VaultA_P09", 0.25, 385.45634, -475.93017, 1155.28174, 1698.21881, 942.45997, 1213.01709 },
	{ "VaultA_P10", 0.25, 117.45233, -311.18951, -1100.96944, 1436.84271, 611.94208, 1303.72954 },
	{ "VaultA_P11", 0.25, 1146.79975, -421.21181, 1289.20618, 1634.15079, 834.09617, 940.79091 },
	{ "VaultA_P12", 0.25, 1498.43405, -431.03071, 516.43558, 801.79567, 792.39442, 804.86619 },
	{ "VaultA_P13", 0.25, -1846.52908, -274.37161, 418.14206, 1170.76907, 537.66571, 2618.02462 },
	{ "VaultA_P14", 0.25, 464.27469, -496.74553, -569.69113, 1201.39248, 976.86286, 1244.38588 },
	{ "VaultA_P15", 0.25, 1611.56251, -65.1296, -1100.2523, 1632.20643, 121.83127, 1302.83182 },
	{ "VaultA_G01", 0.25, -760.89472, -471.09092, -212.83129, 2548.30174, 838.93537, 1086.26514 },
	{ "VaultA_G02", 0.25, -818.25778, -519.77906, -304.89418, 2673.37164, 870.35004, 981.37622 },
	{ "VaultA_G03", 0.25, -1057.06584, -366.52144, -1028.65166, 2448.85352, 680.03614, 1006.36229 },
	{ "VaultA_G04", 0.25, -1056.22888, -309.0771, -990.878, 2372.17391, 562.5138, 890.98176 },
	{ "VaultA_G05", 0.25, 1241.73811, -388.92828, 788.78329, 1543.89412, 707.00351, 1211.38015 },
	{ "VaultA_G06", 0.25, 1114.2382, -401.08689, 845.96349, 1786.57009, 731.62532, 1239.12024 },
	{ "VaultA_G07", 0.25, 1099.03577, -465.61126, -425.04945, 2285.82228, 876.61689, 2239.67378 },
	{ "VaultA_G08", 0.25, 1057.4779, -436.84291, -397.27314, 2481.34325, 817.81389, 2255.75668 },
	{ "VaultA_F01", 0.25, -665.64305, -601.52617, 285.25127, 3533.35364, 1194.73076, 2885.81287 },
	{ "VaultA_F02", 0.25, -799.36249, -424.58344, -1022.07336, 3267.97438, 843.16434, 1475.73502 },
	{ "VaultA_F03", 0.25, 998.72134, -492.20522, 952.95436, 2868.29749, 977.90156, 1677.90375 },
	{ "VaultA_F04", 0.25, 665.87419, -551.83123, 16.66176, 3534.4869, 1096.94141, 3556.62047 },
	{ "VaultA_C01", 0.25, 955.17338, -684.21856, 505.59691, 310.88745, 597.82482, 148.35023 },
	{ "VaultA_C02", 0.25, 1245.12748, -516.72373, 1016.65218, 329.61968, 916.86453, 585.7796 },
	{ "VaultA_C03", 0.25, -311.68351, -844.48017, -172.36673, 122.6723, 696.82275, 442.2381 },
	{ "VaultA_C04", 0.25, 953.47219, -722.72723, 309.27556, 424.5174, 670.33779, 264.6079 },
	{ "VaultA_C05", 0.25, 1451.75036, -510.95276, -219.46336, 265.5127, 876.22185, 641.80094 },
	{ "VaultA_C06", 0.25, 544.22275, -524.14484, 252.39433, 337.48311, 530.9237, 401.11127 },
	{ "VaultA_C07", 0.25, 230.7626, -658.42658, -52.51837, 351.84635, 890.94945, 465.91594 },
	{ "VaultA_C08", 0.25, -359.43884, -620.03971, 118.45653, 259.29237, 1090.01562, 567.51114 },
	{ "VaultA_C09", 0.25, 865.20033, -729.74496, 196.51845, 407.16697, 729.11393, 195.43861 },
	{ "VaultB_P01", 0.25, 1553.64127, -474.42097, 739.31144, 1717.16937, 936.4711, 1649.79231 },
	{ "VaultB_P02", 0.25, -532.9044, -524.79846, 268.16596, 1071.12948, 1023.44314, 1110.63734 },
	{ "VaultB_P03", 0.25, 414.99713, -348.23398, -854.57811, 1569.76491, 686.932, 1813.28158 },
	{ "VaultB_P04", 0.25, 1330.08823, -371.29951, 1217.89124, 2199.8636, 733.16836, 1068.35112 },
	{ "VaultB_P05", 0.25, -799.42146, -451.76905, -552.69564, 1405.09558, 860.6322, 1949.47681 },
	{ "VaultB_P06", 0.25, -734.21716, -520.3626, 1200.68618, 1014.09976, 1032.31486, 1098.6982 },
	{ "VaultB_P07", 0.25, 416.13164, -474.2102, 343.07654, 905.10507, 796.48445, 988.07036 },
	{ "VaultB_P08", 0.25, -1608.87748, -266.40875, 1383.28975, 1624.04082, 522.39589, 730.05533 },
	{ "VaultB_P09", 0.25, -1479.33235, -375.74481, 552.02236, 835.29754, 695.30012, 1011.31548 },
	{ "VaultB_P10", 0.25, 18.17193, -457.81497, 1068.50134, 768.42726, 904.02574, 1367.06755 },
	{ "VaultB_P11", 0.25, 1481.81654, -323.97286, -1048.27138, 1905.20338, 640.15837, 1419.3504 },
	{ "VaultB_P12", 0.25, 1704.35132, -324.02098, 199.67668, 1449.92417, 640.06213, 1444.7597 },
	{ "VaultB_P13", 0.25, -1982.49514, -300.88501, -249.10899, 908.64951, 587.83915, 1206.17165 },
	{ "VaultB_P14", 0.25, -1398.08556, -340.9058, -853.47326, 2069.36825, 670.12603, 1812.6517 },
	{ "VaultB_P15", 0.25, -2130.98025, -65.45137, 875.35187, 607.81709, 117.29869, 1314.92469 },
	{ "VaultB_G01", 0.25, -1300.38766, -439.21397, 961.43858, 1845.22558, 825.79482, 1213.60036 },
	{ "VaultB_G02", 0.25, -1292.87597, -379.62576, 959.82183, 1976.96446, 711.52049, 1234.36223 },
	{ "VaultB_G03", 0.25, -1480.90479, -416.58798, 225.80597, 1381.03851, 685.58322, 1444.46186 },
	{ "VaultB_G04", 0.25, -1441.40762, -400.96496, 169.81389, 1463.16082, 679.48923, 1525.22369 },
	{ "VaultB_G05", 0.25, 25.60721, -411.07946, 767.40626, 1874.62368, 700.12272, 1188.50271 },
	{ "VaultB_G06", 0.25, 109.23946, -420.20652, 770.22203, 1870.29301, 670.70431, 1392.13307 },
	{ "VaultB_G07", 0.25, 1153.15146, -319.62871, -276.28243, 1754.43365, 579.34594, 1503.88257 },
	{ "VaultB_G08", 0.25, 1090.68228, -346.61711, -215.72427, 1846.48171, 644.51883, 1635.34045 },
	{ "VaultB_F01", 0.25, -1330.02958, -548.13547, 955.6616, 2205.72459, 1090.14937, 1546.45261 },
	{ "VaultB_F02", 0.25, -1264.68707, -434.75612, -352.55922, 2336.52036, 864.38563, 2818.64526 },
	{ "VaultB_F03", 0.25, 698.11836, -514.60983, 720.52275, 3467.3013, 1021.71728, 2015.35092 },
	{ "VaultB_F04", 0.25, 1031.48569, -569.96487, -109.92214, 2802.74203, 1134.90698, 3304.78906 },
	{ "VaultB_C01", 0.25, 1848.29834, -337.04762, -743.31594, 309.05419, 517.3356, 220.91729 },
	{ "VaultB_C02", 0.25, 949.31369, -456.21722, -386.96249, 163.03833, 705.3191, 552.42398 },
	{ "VaultB_C03", 0.25, 574.85073, -610.57125, 370.8301, 371.73783, 750.11234, 230.62174 },
	{ "VaultB_C04", 0.25, -811.46711, -425.24533, 2.21268, 321.99547, 730.14063, 523.86428 },
	{ "VaultB_C05", 0.25, 1003.53828, -595.16964, 292.29576, 305.79287, 1072.49744, 682.37391 },
	{ "VaultB_C06", 0.25, 84.62647, -508.97869, 719.14508, 318.12415, 701.66694, 481.21776 },
	{ "VaultB_C07", 0.25, 1442.29376, -286.83964, -283.22446, 265.3237, 437.78918, 275.53494 },
	{ "VaultB_C08", 0.25, -582.32452, -629.67596, 1012.78063, 180.21824, 915.06838, 327.39115 },
	{ "VaultB_C09", 0.25, 1101.37108, -500.08016, -482.76273, 143.23183, 744.17374, 472.5995 },
	{ "VaultC_P01", 0.25, -2030.48659, -409.27361, -103.01775, 805.713, 809.03614, 2646.38049 },
	{ "VaultC_P02", 0.25, 1098.15221, -388.78105, 417.53361, 1137.78459, 759.32205, 1072.25673 },
	{ "VaultC_P03", 0.25, -1345.76151, -368.01328, -1014.06066, 2160.35434, 726.94161, 1492.40364 },
	{ "VaultC_P04", 0.25, -399.34734, -542.97497, 336.93865, 939.40142, 932.90737, 706.66761 },
	{ "VaultC_P05", 0.25, -824.28169, -531.49237, -267.59351, 660.55504, 960.04796, 1044.55882 },
	{ "VaultC_P06", 0.25, 1883.43671, -273.04208, 38.49839, 1106.40695, 533.69515, 1772.20959 },
	{ "VaultC_P07", 0.25, 1247.72579, -400.86766, -1138.12091, 2357.65003, 793.66837, 1238.9456 },
	{ "VaultC_P08", 0.25, -187.3423, -564.23789, 1061.9686, 1313.32649, 1116.22377, 1290.83088 },
	{ "VaultC_P09", 0.25, -1529.17706, -456.15193, 989.81287, 1797.06367, 902.89713, 1548.92721 },
	{ "VaultC_P10", 0.25, 915.88508, -408.27096, -802.79569, 1498.94872, 776.99187, 1441.79246 },
	{ "VaultC_P11", 0.25, -1366.12262, -513.56647, 98.4382, 670.06275, 982.26366, 974.26152 },
	{ "VaultC_P12", 0.25, -98.63988, -298.31015, -781.60367, 1003.39933, 584.95494, 1939.47799 },
	{ "VaultC_P13", 0.25, 136.11648, -338.95293, 1287.30185, 1592.0916, 666.90614, 940.55685 },
	{ "VaultC_P14", 0.25, 498.32219, -389.25451, 115.66502, 936.60105, 734.65951, 1406.53991 },
	{ "VaultC_P15", 0.25, 1560.24632, -96.60941, 1183.50619, 1736.41129, 185.52154, 1135.14331 },
	{ "VaultC_G01", 0.25, -486.22736, -546.92411, 569.28035, 1260.42732, 901.43431, 937.7835 },
	{ "VaultC_G02", 0.25, -480.45316, -591.09899, 586.03043, 1238.38858, 1040.73965, 978.31653 },
	{ "VaultC_G03", 0.25, -1325.24857, -477.3851, -169.07992, 1633.61302, 891.71117, 1195.51052 },
	{ "VaultC_G04", 0.25, -1382.29892, -474.60231, -165.66471, 1658.1673, 849.47835, 1230.47215 },
	{ "VaultC_G05", 0.25, 950.58546, -355.57065, 648.44553, 1542.04766, 645.88688, 1897.6523 },
	{ "VaultC_G06", 0.25, 802.74074, -321.33343, 687.66763, 1808.88652, 586.53613, 1776.23201 },
	{ "VaultC_G07", 0.25, 762.57872, -388.64531, -490.07273, 2555.81654, 718.52992, 1743.74417 },
	{ "VaultC_G08", 0.25, 773.82781, -395.21602, -552.37562, 2451.11974, 733.24137, 1754.77853 },
	{ "VaultC_F01", 0.25, -965.70216, -607.75867, 887.04063, 2932.15043, 1207.36893, 1808.6569 },
	{ "VaultC_F02", 0.25, -1334.26273, -558.35202, -287.74576, 2198.16072, 1109.93779, 2947.76723 },
	{ "VaultC_F03", 0.25, 863.54539, -385.82849, 554.56147, 3131.48538, 766.58121, 2348.5844 },
	{ "VaultC_F04", 0.25, 931.16399, -564.60229, -419.92327, 3004.36731, 1124.68279, 2684.76574 },
	{ "VaultC_C01", 0.25, -1233.91187, -728.72866, 296.84845, 383.37828, 757.1845, 454.32746 },
	{ "VaultC_C02", 0.25, 211.37821, -436.54791, -440.81301, 140.88256, 750.39079, 371.36833 },
	{ "VaultC_C03", 0.25, 1353.30856, -653.23899, -852.37205, 341.88718, 855.34974, 305.69647 },
	{ "VaultC_C04", 0.25, -845.06009, -653.38228, -84.77389, 143.10485, 730.70952, 309.83749 },
	{ "VaultC_C05", 0.25, -1316.59558, -493.73409, -576.61449, 184.43767, 832.32026, 451.94836 },
	{ "VaultC_C06", 0.25, -1030.37072, -755.89456, 646.90188, 594.73919, 899.09715, 326.61883 },
	{ "VaultC_C07", 0.25, 1160.62502, -595.7451, -1007.44348, 162.45884, 1050.39717, 314.22299 },
	{ "VaultC_C08", 0.25, 593.77736, -423.08221, 1359.19938, 338.45546, 680.07378, 378.30697 },
	{ "VaultC_C09", 0.25, 428.02373, -471.24793, 95.099, 317.31076, 561.44157, 159.73637 },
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

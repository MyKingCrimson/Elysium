-- 19_one_vault.lua: the living roof after the first look in the game (tools/ceiling.py builds this). Edit mode; nothing is uploaded; safe to run again.
-- 1 one vault: the far air is no longer black, a breath of light brings the folds out of the rock; 2 colonies cut by other rock fade; 3 pinpoints, each with its own breath;
-- 4 the Hearth Spur: one great colony in the opening, fire and lamps in the cave half as strong, greyer rock with a larger pattern, the shelf no longer stands in the view.
-- Needs 18_living_roof.lua in the file. Undo: _G.BelowUndo = true, then run again.
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end

local undo = _G.BelowUndo == true
local force = _G.BelowForce == true -- only when somebody has read the changed script and wants it replaced
_G.BelowUndo, _G.BelowForce = nil, nil
local function trim(s) return (string.gsub(s, "%s+$", "")) end
local lib, home = ServerStorage:FindFirstChild("BelowLibrary"), workspace:FindFirstChild("Below")
assert(lib and home and home:FindFirstChild("Below_HearthSpur"), "the underground sea is not in this file")
local OLD = { BelowVault = [==[
--!strict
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
]==], BelowVaultData = [==[
--!strict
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
]==], BelowRoof = [==[
--!strict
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
]==] }
local NEW = { BelowVault = [==[
--!strict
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
	local First = self.cfg.First -- one field has its own place, so a great colony hangs in the opening for whoever comes down the stair
	if First then
		local d = sqrt((First.X - x) ^ 2 + (First.Z - z) ^ 2)
		if d < S.Reach then table.insert(out, { id = 7, kind = First.Kind, x = First.X, z = First.Z, yaw = First.Yaw, d = d }) end
	end
	local n = math.ceil(S.Reach / S.Cell) + 1
	local cj = floor(z / (S.Cell * 0.87))
	for j = cj - n, cj + n do
		local ci = floor(x / S.Cell)
		for i = ci - n, ci + n do
			local fx = (i + (if j % 2 == 0 then 0.25 else 0.75) + (hash(i, j, 1) - 0.5) * S.Stray) * S.Cell
			local fz = (j + 0.5 + (hash(i, j, 2) - 0.5) * S.Stray) * S.Cell * 0.87
			local d = sqrt((fx - x) ^ 2 + (fz - z) ^ 2)
			if d < S.Reach and not (First and (fx - First.X) ^ 2 + (fz - First.Z) ^ 2 < First.Room * First.Room) then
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

-- the small hearts of light: most of the time low, each group rises and sinks in its own four to eight seconds, and a wave that comes by lifts them all
function Vault.heart(self: any, x: number, z: number, seed: number, now: number): number
	local H = self.cfg.Hearts
	local t = now % 86400
	local long = 4 + 4 * hash(seed, 7, 11)
	local own = 0.5 + 0.5 * sin(TAU * (t / long + hash(seed, 3, 12)))
	local W = self.cfg.Waves
	local wave = max(0, sin(TAU * ((x * 0.83 + z * 0.56) / W.Long - t * W.Speed / W.Long) + 1.4 * sin(z / 2300 + x / 4100))) ^ 3
	return min(H.Rest + H.Own * own * own + H.Wave * wave + 0.35 * Vault.flare(self, seed + 22, now), 1)
end

-- how much of a colony is seen from a place: the share of its marks that no other field's rock stands before. Rock is asked from a coarse relief (data.relief: how deep it hangs, a letter a cell)
function Vault.seen(self: any, f: Field, marks: { number }, others: { any }, ex: number, ey: number, ez: number): number
	local whole, many = 0, 0
	local roof = self.cfg.Height
	for m = 1, #marks, 3 do
		local px, py, pz = self:spot(f, { marks[m], marks[m + 1], marks[m + 2] })
		local dx, dy, dz = px - ex, py - ey, pz - ez
		many += 1
		if dy < 30 then continue end
		local flat = sqrt(dx * dx + dz * dz)
		local from, step = max((roof - self.cfg.Deep * 1.05 - ey) / dy, 0), max(110 / max(flat, 1), 0.02)
		local free = true
		for _, h in others do
			local o: Field = h.field or h
			if o.id == f.id then continue end
			local R = self.data[o.kind].relief
			-- does the way to it pass under this field at all
			local ox, oz = o.x - ex, o.z - ez
			local near = min(max((ox * dx + oz * dz) / max(flat * flat, 1), from), 1)
			if (ox - dx * near) ^ 2 + (oz - dz * near) ^ 2 > self.cfg.Mass * self.cfg.Mass * 1.4 then continue end
			local c, s = cos(o.yaw), sin(o.yaw)
			local u = from
			while u < 0.97 do
				local wx, wz = dx * u - ox, dz * u - oz
				local lx, lz = wx * c - wz * s, wx * s + wz * c
				local i, j = floor(lx / R.cell + R.wide / 2), floor(lz / R.cell + R.deep / 2)
				if i >= 0 and j >= 0 and i < R.wide and j < R.deep then
					local b = string.byte(R.rows, j * R.wide + i + 1) - 48
					if b > 0 and ey + dy * u > roof - b * 25 + 15 then free = false break end
				end
				u += step
			end
			if not free then break end
		end
		if free then whole += 1 end
	end
	return if many > 0 then whole / many else 1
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
]==], BelowVaultData = [==[
--!strict
-- Purpose: what the game must know of the three great fields of the roof and their lights. Numbers only, made by src-jan1/vault.py, don't edit.
-- Dependencies: none. Public: a list of { pockets = { x, up, z, size, quarter }, curtains = { x, up, z of the line they hang on, quarter }, groups = { x, up, z of a quarter: lights G1 and G2 belong to the first, and so on }, bright = { x, up, z, size, group } }, studs from the field's middle on the roof.
-- relief, marks, boxes: src-jan1/vaultmore.py.
return {
	{ name = "A",
		relief = { cell = 84, wide = 62, deep = 44, rows = "00000000000000000000000000000000000000000000000000000000000000000011111111111011111001111111111111111111111000111111111100000001234321122111123311111232223211121112223211111133123121100000124444211333211344222223344443331322334432122323442343432100001344443112443112443223332322434423334444322334334434444331000113454432123331124431233211124344334444433334444444443444310000123433333577621343211231111344433444433333222344454323432100001134211248<>=843321111221123442123444233333212345432232111000011343214:BFGC<76511111333334331112344333233333445433311110000001222224;ADA=;;;73233445444333211111234322222344543211111100000013211248:68>A=<9765476475444211111244321221114432122111100000013212223438@@>?@>;:9;;:;964433211134321233111243333333210000001233357856<@>>CED<:ACCA??=85333211432112343112444443342100000111347;?>;6;=;=DGF@?CFGFDC@<:74321331111124421244443334310000111138<@BC=799:@FGFEBDHHGFEB><=742133221123444443343234431000011115=@CEB;5669AKKGGHJJJHFC>==B>75543212333334431143135431000011226@DEE>:3138ANQLKLNMLJD@<;CHE=;;41111333334333233234431000011328>?A@941134:JQPLMOOONIA=@JLIGG>9543333334422444444332100001333585673111323>INJJNPRSKDELNONMME=:754333444224444442111000013344222211013217?DC??DDFHKNPSQOOMJC;7684335875344444443110000123433222100132357;;458<AGQTUTSRPPLE;:;=9657>B<89;7334432100001124332321101332245534;BFNUVVVUTSOF@;>AEE>;8ENHBBD<113332100001234322333101332234336;BJSXXWWUSOIE>?BGLMJB8COOME;41134421000012343134442113333331147?HQVXXVQIFA=<@HLPQPGAAHPL=511134431000011333244342123222211138?EKOTSRLA=98<CIORRRNJ@AFH<211233331000012343244443334322211137::?EHDFCAAA==?FLPRQOIB==>5221234431000012442344434444444332236547>>;7>FIIFCAAEHMNMIGC:5433224433100001244234433333444323333554356329CIFFFDHHFFFJLJH@8444223233100001133133234334444313334454334215<?AEKQSSJACJNNJ@74343333431000011231231331233333221124344432135<@KRTUNA<DMONH>543444334310000123322313312333332211333344311346>@DF?>68CMPOKA858:754222100001234333233133433343234323333233335587444:DOQPJA8:BDEC:323100001122233223334212444455323223433234444226=FPQPI@7;CHJHC633100001111123213442113444455424213443234344446:DLMGF>69BFHF>522100001111113111332234444444334213454343234447;@A@==8449>?<74321000001111232123333223444433331134444321134468<;;85444465544431000000011223333343222444444431134443211144324766644444433444210000001111234443433223334443211323444312443234443444544334441100001112111234444442233433211123112334334444233333234443344310000012343112333334431233332112232111344443344344311344433443100000134331111133344312433322222333233333433333443133344343331100001121111100122322123332111123333333333321223222211321211221000001100000001111111111111111111111111111101111111111111101110000000000000000000000000000000000000000000000000000000000000000" },
		marks = { { 364, -402, 555, 167, -883, 75, -176, -135, 480, 498, -503, 23, -136, -612, 322, 561, -753, 551, 1, -77, 819, 200, -431, 227 }, { 1542, -282, -86, 1505, -828, 88, 1677, -42, -548, 2001, -79, -118, 1246, -114, -259, 1333, -512, 123, 1682, -586, -67, 1672, -144, 182 }, { -641, -442, -210, -1230, -65, 218, -67, -958, -50, -402, -107, 419, -166, -342, -433, -800, -87, 48, -364, -658, 119, -463, -834, -350 }, { 1855, -666, 927, 2064, -95, 553, 1934, -240, 1090, 1992, -339, 778, 1716, -420, 953, 1996, -462, 992, 1917, -151, 697, 1944, -528, 811 }, { 831, -747, 111, 997, -420, 555, 1209, -463, 113, 629, -382, 301, 1121, -753, 399, 768, -697, 485, 725, -435, 19, 1032, -591, 17 }, { -1829, -60, -922, -2220, -118, -1432, -1862, -88, -1398, -2127, -90, -1080, -2060, -90, -848, -2050, -73, -1282, -2280, -50, -1243, -2066, -124, -1486 }, { -1679, -418, -1056, -1174, -44, -1409, -1117, -330, -945, -1448, -193, -638, -1372, -291, -1224, -1700, -79, -952, -1664, -149, -1253, -1406, -146, -939 }, { -1065, -550, -623, -566, -180, -958, -1107, -313, -997, -657, -490, -698, -1238, -284, -682, -796, -274, -818, -957, -475, -847, -921, -150, -984 }, { 745, -67, 880, 1065, -547, 719, 959, -356, 1028, 515, -334, 761, 947, -238, 656, 828, -119, 1128, 758, -344, 759, 602, -103, 1034 }, { -238, -282, -866, -157, -43, -1438, 162, -130, -741, -471, -92, -1134, -65, -361, -549, -30, -93, -1118, -489, -275, -925, -48, -132, -866 }, { 1269, -166, 1221, 821, -99, 1459, 1330, -533, 998, 1432, -38, 1492, 1579, -107, 1124, 1035, -312, 1105, 1133, -99, 1458, 975, -90, 1231 }, { 1497, -200, 349, 1343, -805, 819, 1233, -644, 300, 1466, -389, 827, 1607, -114, 654, 1407, -613, 570, 1470, -479, 259, 1459, -357, 566 }, { -1863, -331, -348, -1698, -74, -887, -1927, -73, 152, -2194, -48, -490, -1634, -437, -689, -1733, -49, -151, -2134, -101, -148, -1930, -228, -671 }, { 177, -655, -414, 540, -442, -78, -45, -960, -31, 356, -831, -77, -72, -434, -359, 497, -315, -373, 207, -370, -549, -33, -763, -254 }, { 1528, -110, -1232, 2292, -95, -518, 1697, -49, -617, 2042, -85, -1248, 1243, -91, -882, 2235, -96, -887, 1831, -41, -956, 1196, -64, -1223 } },
		boxes = { { -666, -602, 285, 3533, 1195, 2886 }, { -799, -425, -1022, 3268, 843, 1476 }, { 999, -492, 953, 2868, 978, 1678 }, { 666, -552, 17, 3534, 1097, 3557 } },
		pockets = { { 310, -460, 341, 1.13, 4 }, { 1520, -379, -40, 1.18, 4 }, { -516, -392, -101, 0.83, 1 }, { 1904, -543, 903, 0.6, 3 }, { 898, -653, 289, 0.85, 4 }, { -1963, -72, -1044, 1.17, 2 }, { -1434, -287, -1066, 0.96, 2 }, { -883, -400, -769, 0.77, 2 }, { 831, -190, 850, 1.25, 3 }, { -205, -205, -905, 0.76, 2 }, { 1235, -166, 1204, 0.72, 3 }, { 1435, -412, 492, 1.05, 3 }, { -1845, -314, -519, 0.9, 1 }, { 224, -676, -298, 0.72, 1 }, { 1787, -76, -1068, 1.06, 4 } },
		curtains = { { 957, -550, 512, 4 }, { 1289, -384, 1048, 3 }, { -310, -693, -182, 1 }, { 912, -704, 271, 4 }, { 1384, -386, -183, 4 }, { 553, -481, 277, 4 }, { 280, -702, -106, 1 }, { -325, -507, 147, 1 }, { 866, -725, 189, 4 } },
		groups = { { -824, -440, -316 }, { -1287, -216, -972 }, { 1223, -299, 809 }, { 1140, -375, -132 } },
		bright = { { 373, -437, 531, 30, 7 }, { 431, -387, 720, 30, 8 }, { 246, -615, 457, 30, 7 }, { 371, -429, 528, 30, 7 }, { 125, -825, 179, 30, 8 }, { -98, -541, 322, 30, 8 }, { 1591, -610, -34, 30, 7 }, { -446, -344, -147, 30, 1 }, { -362, -444, -127, 30, 1 }, { -642, -432, -201, 30, 1 }, { -444, -485, -53, 30, 2 }, { -185, -425, -342, 30, 1 }, { 1841, -598, 857, 30, 5 }, { 1954, -129, 677, 30, 6 }, { 792, -462, 402, 30, 8 }, { 1143, -761, 327, 30, 7 }, { -1938, -47, -898, 30, 4 }, { -2080, -39, -1096, 30, 3 }, { -1807, -78, -989, 30, 4 }, { -1530, -101, -912, 30, 4 }, { -1437, -246, -1283, 30, 4 }, { -1697, -250, -995, 30, 3 }, { -1344, -251, -1227, 30, 3 }, { -1679, -406, -1055, 30, 4 }, { 790, -41, 881, 30, 5 }, { 734, -60, 825, 30, 6 }, { 986, -281, 700, 30, 6 }, { 1010, -497, 988, 30, 5 }, { -194, -99, -1023, 30, 3 }, { -378, -304, -860, 30, 4 }, { -136, -93, -1185, 30, 3 }, { 1268, -154, 1220, 30, 6 }, { 1505, -192, 350, 30, 5 }, { 1322, -612, 422, 30, 5 }, { 1574, -120, 638, 30, 5 }, { -1864, -320, -342, 30, 1 }, { 183, -646, -418, 30, 2 }, { 514, -318, -364, 30, 1 }, { 94, -658, -429, 30, 2 }, { 478, -533, -3, 30, 2 }, { 1830, -111, -1329, 30, 7 }, { 2285, -94, -537, 30, 8 }, { 1963, -46, -1228, 30, 7 }, { 1946, -68, -931, 30, 8 } },
	},
	{ name = "B",
		relief = { cell = 84, wide = 62, deep = 44, rows = "000000000000000000000000000000000000000000000000000000000000000000111011111111111111111111111111111110111011111111111111110000012211132233332233311232111233333212211211112333332233321100000123333333223444444334332112333344343333111134444444443210000011134442221123334544432231123333333333331112244444444432110000112343421111122344444433323333222333344322233433344444433100001244434431111233333444334333332113444444444444444333334321000013443334433233223224432243124321134433344333454432123342110000133333334432331133344323432243312343333343212444311344431100001123334444334311233443234333332223333213421113457559644321000001123443333443211112343343342111121123233111157=@?B=9443210000012334433333442111113433422421111111232443214:;BEFC>7433210000113233234444443222234433443432344333333446978?A=<<997543110000133221124443444333334444444444444444434558@C=:AC:5555433210000133331134444444444333445544444333444467946?FB99A=86444433100001333311434544334444344444444433321235:>>:8:BD>89:D>424443100011333212:A@?;6333444434344434433211117=BEA@::@@99CH<323442100011332125<CIHD>533333333234434333331117<BFGFA::::AF@53333321000012113;>?>=?<94443233342244443344433348?FHIF<77698433111121000011128@EF>853456956544432455444444443247=DGE>844431332111110000112:@DFB83237=ACB?:645444444444344434546<?@@:53321343211110000122;CCA<2113:FKMHB:74444443444434334:?@976:<:52221344321100000134:><811248ALSQH>954443443444476699DJLG=54773122123433210000013444443236AHMQPHA<844323333446<=?CCHQTSL<5342222223343311000011234344349@JLNMIE>:4443321149;>CGHFHNRTO@512333432124332100001223443446;AHKJHFD>8443311127<@CFIJHFDHIC=511334433224332100001333444447;>ED@C>?:5575111149>BEHIIFD>;8863124333344333321000013323443259<=;887546:<8221169=AFHJGDA=8545212421133311111100001344444335<>>>97436=CC?73225;@BEGHIFD@;64421243212332111110000113442234:=DDC?8459BPSFA6445<BGHIKMLIE>843333443112332122100000123312438?GHDA9339FUXQI>=@BADGILNOOMD?;74444443211124442100001234222427=HHEA9339EUXUNGGJKJIIGGKMMIC><96444444211234443100001123334435:@HF?945;DSURPLLNPRMI@BHIID@>9764444333112332231000001114444335<FE=6445?HMOOMLLIGF@=?CC@><:7434444333113432121000001234544435;BC=53548ADILJJHE?5359;;<99963234442242243433210000013455433336:>:424438=ADFDA=7323455654211124442243421343310000012445421234578423324449><644322344431112234431244311343210000012333311231154433424223754444344333322233344213443113431100000113211112411234444444344333333432344444444443344432244310000001221111114211344344444431133223323433344433333333312443110000122111233343123333444444311321232134323444334321111124442100001221112322212332111333212112112321132123233321110010133221000011111111111111111011111111111111101111111111110000001111110000000000000000000000000000000000000000000000000000000000000000" },
		marks = { { 951, -110, 457, 799, -482, -20, 1501, -83, 249, 1061, -139, 37, 1299, -92, 654, 999, -464, 295, 1201, -34, 282, 762, -281, 391 }, { -587, -289, 450, -332, -366, 742, -670, -645, 548, -905, -120, 456, -664, -108, 215, -820, -352, 573, -429, -149, 584, -861, -324, 321 }, { 722, -248, -317, 862, -78, -1053, 225, -128, -758, 1163, -548, -651, 770, -674, 8, 302, -112, -151, 1036, -106, -626, 598, -113, -655 }, { 628, -158, 1095, 534, -643, 893, 1135, -77, 1189, 944, -301, 820, 601, -95, 1474, 377, -346, 1023, 702, -420, 901, 906, -127, 1054 }, { -997, -457, 81, -1002, -92, -386, -1497, -194, 44, -666, -114, -82, -1333, -735, 149, -1301, -450, -91, -1150, -557, 356, -1098, -757, -31 }, { -774, -588, 927, -437, -111, 1560, -1079, -60, 1248, -980, -69, 716, -426, -405, 1195, -387, -711, 851, -693, -121, 1263, -1196, -296, 989 }, { 638, -741, 685, 230, -363, 164, 768, -235, 465, 652, -668, 203, 212, -580, 588, 555, -493, 476, 366, -708, 785, 428, -529, 142 }, { -1527, -91, 1164, -1158, -104, 1535, -1585, -109, 1578, -1195, -286, 1089, -1831, -98, 1159, -1101, -79, 1258, -1324, -145, 1263, -1463, -269, 1069 }, { -1255, -486, 692, -1827, -92, 489, -1593, -101, 943, -1468, -446, 246, -1200, -155, 486, -1610, -127, 206, -1562, -307, 569, -1502, -387, 881 }, { 264, -396, 925, -345, -652, 1093, -107, -187, 478, -61, -124, 1194, -114, -521, 751, 200, -670, 700, -126, -424, 1089, -107, -773, 924 }, { 1831, -163, -750, 1154, -550, -657, 1927, -87, -1323, 1433, -115, -1121, 1739, -622, -525, 1463, -242, -512, 1579, -489, -912, 1057, -231, -757 }, { 1333, -283, -381, 1892, -83, 108, 1364, -86, 117, 1867, -80, -406, 1742, -577, -417, 987, -285, -82, 1577, -99, -181, 1163, -503, -254 }, { -1985, -475, -16, -2028, -109, 250, -2168, -192, -75, -1934, -335, -293, -1801, -595, -224, -1963, -195, 57, -1804, -374, -88, -2076, -339, -145 }, { -1634, -237, -280, -864, -96, -1286, -2061, -98, -1258, -1464, -99, -925, -1168, -95, -483, -2127, -61, -788, -1566, -686, -385, -1261, -81, -1456 }, { -1956, -57, 650, -2031, -135, 1154, -2211, -102, 359, -2218, -95, 626, -2047, -97, 893, -2015, -119, 430, -2088, -108, 734, -1912, -79, 819 } },
		boxes = { { -1330, -548, 956, 2206, 1090, 1546 }, { -1265, -435, -353, 2337, 864, 2819 }, { 698, -515, 721, 3467, 1022, 2015 }, { 1031, -570, -110, 2803, 1135, 3305 } },
		pockets = { { 1033, -162, 340, 0.55, 4 }, { -638, -295, 481, 0.55, 3 }, { 843, -275, -369, 1.24, 4 }, { 685, -227, 1030, 1.01, 3 }, { -1035, -444, 33, 0.84, 2 }, { -793, -252, 1059, 1.47, 1 }, { 498, -534, 472, 0.86, 3 }, { -1413, -124, 1299, 0.59, 1 }, { -1499, -257, 535, 0.73, 2 }, { 6, -502, 892, 0.85, 3 }, { 1527, -299, -742, 0.88, 4 }, { 1435, -158, -163, 0.99, 4 }, { -2004, -406, -62, 0.67, 2 }, { -1579, -348, -373, 0.71, 2 }, { -2058, -78, 675, 1.16, 1 } },
		curtains = { { 1878, -206, -777, 4 }, { 966, -415, -383, 4 }, { 550, -490, 402, 3 }, { -874, -286, -47, 2 }, { 978, -332, 280, 4 }, { 88, -438, 708, 3 }, { 1472, -173, -315, 4 }, { -557, -660, 1003, 1 }, { 1105, -396, -481, 4 } },
		groups = { { -1329, -172, 952 }, { -1488, -367, 39 }, { 280, -389, 772 }, { 1184, -236, -319 } },
		bright = { { 1020, -357, 284, 30, 8 }, { -354, -346, 717, 30, 6 }, { -696, -250, 436, 30, 6 }, { -584, -279, 443, 30, 6 }, { -749, -118, 380, 30, 6 }, { 777, -424, -403, 30, 8 }, { 868, -127, -109, 30, 8 }, { 715, -239, -311, 30, 7 }, { 1030, -146, -767, 30, 8 }, { 1087, -288, -623, 30, 8 }, { 517, -111, 1193, 30, 6 }, { 660, -188, 1086, 30, 6 }, { -1295, -520, -75, 30, 3 }, { -1002, -444, 81, 30, 4 }, { -570, -80, 1233, 30, 2 }, { -514, -85, 1237, 30, 2 }, { -764, -80, 1155, 30, 2 }, { -1036, -84, 739, 30, 2 }, { -783, -578, 933, 30, 1 }, { -651, -429, 1081, 30, 2 }, { -1007, -75, 752, 30, 2 }, { 642, -731, 685, 30, 6 }, { 527, -565, 170, 30, 5 }, { -1514, -103, 1523, 30, 2 }, { -1529, -89, 1167, 30, 1 }, { -1336, -293, 486, 30, 4 }, { -1356, -354, 557, 30, 4 }, { -1251, -477, 691, 30, 3 }, { -1294, -290, 462, 30, 4 }, { 1649, -316, -701, 30, 8 }, { 1344, -186, 1, 30, 8 }, { 1245, -274, -323, 30, 8 }, { 1466, -68, 181, 30, 8 }, { -1827, -369, -91, 30, 4 }, { -1671, -456, -489, 30, 4 }, { -1629, -231, -263, 30, 3 }, { -1919, -54, 687, 30, 2 }, { -1957, -38, 646, 30, 1 }, { -2032, -112, 431, 30, 2 }, { -2139, -85, 382, 30, 2 }, { -2104, -57, 455, 30, 2 } },
	},
	{ name = "C",
		relief = { cell = 84, wide = 62, deep = 44, rows = "00000000000000000000000000000000000000000000000000000000000000001111111110011111111111111111111111111111111111111011110011000011123212111132333332222233222233211322333222212211111111110000111134431123323433334444433444444333334443223334223333322100001112344311333234334444444334544444431134431123432242123321000011233444333344444444444444445444444433344321133211431233210000133333333432344444444434432344333434432222332332238;844431000013343333333123444444443331124321232332111124443337??944311000012343322233223444333444331124331232111123:99:5445:><53321000001124332112433444322234433324433333322139=?ADA?8547854443110000112344321242344311112334433443432344336>DHKKKHB:64433334210000123344443344333211112334444433421344459?EJNONME=8542112321000011344335555:693211123444334433311233339>@CKNNJF@954321132100001134434558<@D@;72212443212343321123223598;ACFF@:75432123310000124444445;AGIGD>95444321124433322333335558=A<664334433343100001334455769?EKMLG@;955432234335444443444433<C>53323444444311000133345;>=::@EHKJFC=854444554789;77422233217<>44433444444210000133346BHIEA:;DKKJHC=64454679;>CCB=8555421223733544434443210000133449=DONJA9@FJJHE>8444448=@CFGFDA?;73113224247953244431100001334<?@BCJG@<>FGJGD=644445:=@DFGGGE@=6222333327>?<9544332100001236=FFA=:==ADINONE?:65468:>ACGGGHFB<8534553258DED?954433100001114<@>:768<BJNTXSKF=756757<==CEEEDB;789AB:213:@AA;7544331000011134444456<DKPTWUNID=9<<67889>@AB@>:6?JMH=312598775333321000011133234346;?GNTUTPKG@GPK>5555;<<?<:9=HLGB733334433111221100001223213323569AGNOPOJD@NSRD43359879878?EC?:7442234421112211000012233343334579=DEHEC?>MTUM434454469?@@DCC@;542234433221221000013211233322467<BAAC=<9FSUK4444449>FKLKLLID?53334333442133100001322112332136<BFJIKIF=?OQ=554434;DJLMMLGE>:3343332213213310000133333334436:=BJNPPOKIAB<6555433:CBDD?=>:44444322211232321000013443211244568>JNRTSPMG?9<?@C:624;<:832111344332211122331100001333322124457:?EMRTSSPKFBKQVPNB312353111113333331111111111000011122332345557<CJLNNMMKECLTXXTF4111332211344333212322101110000111123344444346:A>BECECB=HOQKI=31111223334434431134232112100001232124434333457537;7;>=:6@@A941111111123443443212311333310000123331233433344433443465531333311001112334444433123113333100001112312334433344444334444212323110112343334444321242134321000000113122134444444443334442132222111234331244443322432344210000001133321344444444431233333433421113564322344433324324542100000011344323444444332212323344223346=;??75443334443333344431000001124444344334444211133333441157;AEJF<6444322442111344443100001133333444322344421113333443115;?FGCA52244312332111333332100001211112222111233321111333222111357762101332111111112221111000011100111111001111111011111111111111111111111111100111111000000000000000000000100000000000000000000000000000000000000000000" },
		marks = { { -1922, -419, -42, -2198, -93, -520, -1663, -304, -453, -2094, -95, 288, -2160, -96, -82, -1733, -108, 19, -1866, -547, -355, -1933, -235, -297 }, { 1075, -417, 316, 1033, -144, -115, 1435, -86, 356, 992, -592, -14, 887, -560, 494, 834, -507, 219, 1228, -92, 519, 1128, -271, 87 }, { -1062, -413, -560, -1728, -139, -754, -962, -88, -1085, -1592, -523, -390, -1299, -87, -853, -1197, -721, -334, -1397, -198, -349, -1360, -609, -665 }, { -509, -834, 254, -552, -420, 507, -704, -719, 544, -372, -609, 104, -398, -687, 493, -656, -418, 249, -376, -987, 384, -326, -746, 301 }, { -828, -400, -211, -963, -870, -87, -520, -121, -49, -733, -132, -519, -753, -629, 116, -1139, -581, -223, -692, -167, -254, -688, -385, 18 }, { 1801, -96, -291, 1892, -118, 377, 1594, -518, -88, 1495, -102, 118, 2035, -105, 13, 1745, -252, 13, 1616, -299, -264, 1431, -147, -143 }, { 1640, -82, -1276, 1156, -789, -856, 1466, -188, -646, 911, -253, -1052, 2062, -97, -1086, 1345, -415, -1048, 1800, -387, -1120, 1225, -116, -1243 }, { -267, -828, 714, -597, -129, 1070, 33, -166, 587, -206, -364, 958, 107, -565, 743, -589, -545, 891, -332, -201, 620, -59, -1087, 835 }, { -1006, -723, 786, -1764, -98, 1489, -1633, -81, 522, -701, -89, 1123, -1327, -94, 1057, -830, -378, 316, -1267, -388, 521, -999, -799, 215 }, { 1397, -144, -611, 666, -93, -824, 865, -55, -187, 1055, -501, -781, 996, -95, -571, 1259, -102, -243, 1186, -377, -486, 695, -135, -395 }, { -1530, -311, -114, -1108, -916, 149, -1594, -45, 421, -1211, -450, 252, -1208, -611, -181, -1434, -186, 189, -1561, -601, -177, -1336, -624, 74 }, { -266, -160, 24, 190, -104, -563, 82, -553, -184, -272, -150, -438, 59, -256, 44, 9, -339, -398, -509, -127, -241, -80, -95, -654 }, { 192, -106, 1397, 596, -577, 1530, 559, -266, 1350, -111, -80, 1557, 300, -413, 1577, 741, -392, 1414, 391, -598, 1558, 191, -243, 1554 }, { 506, -308, 116, 425, -394, 596, 63, -175, 165, 797, -125, -154, 620, -683, 347, 504, -422, -296, 805, -431, 45, 393, -548, -28 }, { 1586, -70, 1089, 771, -107, 1221, 1247, -41, 1494, 1140, -111, 958, 1700, -46, 1503, 1467, -95, 778, 1319, -130, 1211, 1049, -69, 1293 } },
		boxes = { { -966, -608, 887, 2932, 1207, 1809 }, { -1334, -558, -288, 2198, 1110, 2948 }, { 864, -386, 555, 3131, 767, 2349 }, { 932, -565, -420, 3002, 1125, 2685 } },
		pockets = { { -1917, -363, -159, 0.74, 2 }, { 1016, -432, 325, 0.48, 3 }, { -1304, -492, -530, 1.15, 2 }, { -469, -784, 358, 0.86, 1 }, { -784, -392, -161, 1.07, 2 }, { 1761, -187, -57, 0.8, 4 }, { 1421, -380, -976, 1.29, 4 }, { -261, -526, 814, 1.12, 1 }, { -1013, -736, 668, 0.48, 1 }, { 1100, -193, -562, 0.79, 4 }, { -1383, -396, -17, 1.42, 2 }, { -163, -211, -211, 1.16, 4 }, { 293, -258, 1468, 0.75, 3 }, { 522, -269, 147, 0.83, 3 }, { 1361, -79, 1175, 0.86, 3 } },
		curtains = { { -1148, -609, 231, 2 }, { 212, -310, -436, 4 }, { 1346, -642, -830, 4 }, { -857, -611, -102, 2 }, { -1329, -435, -566, 2 }, { -1034, -654, 641, 1 }, { 1159, -512, -1007, 4 }, { 629, -416, 1408, 3 }, { 431, -337, 86, 3 } },
		groups = { { -439, -645, 635 }, { -1291, -416, -207 }, { 791, -227, 834 }, { 944, -264, -515 } },
		bright = { { -2025, -365, -44, 30, 4 }, { -1722, -195, -71, 30, 4 }, { -1919, -411, -23, 30, 3 }, { -1866, -417, -226, 30, 4 }, { 972, -450, 197, 30, 5 }, { -1306, -505, -375, 30, 4 }, { -992, -480, -509, 30, 3 }, { -1345, -527, -690, 30, 3 }, { -1052, -405, -569, 30, 4 }, { -1507, -549, -622, 30, 4 }, { -497, -819, 254, 30, 1 }, { -726, -660, 506, 30, 1 }, { -330, -768, 313, 30, 2 }, { -674, -154, -163, 30, 4 }, { -723, -213, -320, 30, 4 }, { -752, -217, -207, 30, 4 }, { -916, -593, -359, 30, 3 }, { 1774, -185, -261, 30, 7 }, { 1640, -79, -1281, 30, 7 }, { 1511, -261, -989, 30, 7 }, { -593, -716, 831, 30, 1 }, { -107, -336, 612, 30, 1 }, { -1007, -711, 787, 30, 1 }, { 995, -28, -494, 30, 7 }, { 1398, -134, -607, 30, 8 }, { -1494, -398, -143, 30, 4 }, { -1181, -696, -162, 30, 3 }, { -1485, -295, 87, 30, 3 }, { -1297, -470, 204, 30, 3 }, { -1530, -304, -94, 30, 3 }, { -1432, -320, -243, 30, 4 }, { -430, -196, -18, 30, 8 }, { -413, -304, 12, 30, 7 }, { -265, -146, 25, 30, 8 }, { -297, -102, -247, 30, 8 }, { 172, -130, 1458, 30, 6 }, { 194, -102, 1393, 30, 5 }, { 706, -312, 1495, 30, 5 }, { 601, -350, -182, 30, 6 }, { 703, -167, -41, 30, 6 }, { 1591, -66, 1089, 30, 5 }, { 1028, -61, 1325, 30, 5 }, { 1438, -83, 1288, 30, 6 }, { 1274, -96, 1012, 30, 6 } },
	},
}
]==], BelowRoof = [==[
--!strict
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
type Piece = { part: BasePart, size: Vector3, off: Vector3, turn: CFrame, kind: string, n: number, pivot: Vector3?, bright: number, quarter: number, at: Vector3, rest: CFrame }
-- a quarter of a field: what hangs in it is drawn nearer all together, so its lights stay on its rock, and a near one always stands before a far one
type Haze = { beam: Beam, a: Attachment, b: Attachment }
type Quarter = { at: Vector3, reach: number, longest: number, k: number, want: number, seen: number, specks: BasePart?, size: Vector3, haze: Haze? }
type Hung = { field: any, pieces: { Piece }, quarters: { Quarter }, seen: { number }, seenFrom: Vector3?, still: boolean?, yaw: CFrame, full: boolean, turnTo: boolean, mix: number, fade: number } -- mix: 0 = the quarters breathe as one (as the far shapes do), 1 = every colony for itself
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
				table.insert(out, { part = p, size = p:GetAttribute("Full") :: Vector3, off = p:GetAttribute("Offset") :: Vector3, turn = p:GetAttribute("Turn") :: CFrame, kind = letter, n = n, pivot = at and Vector3.new(at[1], at[2], at[3]), bright = -1, at = Vector3.zero, rest = CFrame.identity,
					quarter = if letter == "F" then n elseif letter == "G" then (n - 1) // 2 + 1 elseif letter == "P" then Data[kind].pockets[n][5] else Data[kind].curtains[n][4] })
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
		for _, q in h.quarters do
			local dx, dz = q.at.X - eye.X, q.at.Z - eye.Z
			local d = (q.at - eye).Magnitude
			local k = vault:draw(d) / d * (if h.field.id == 7 then ROOF.First.Draw else 1)
			for _, i in islands do
				local ix, iz = i.x - eye.X, i.z - eye.Z
				local r = math.sqrt(ix * ix + iz * iz)
				if r > i.wide and r + i.wide < ROOF.Mass and (i.top - eye.Y) / r > (ROOF.Height - ROOF.Deep - eye.Y) / (d + q.reach) then
					local cos = (dx * ix + dz * iz) / math.max(r * math.sqrt(dx * dx + dz * dz), 1)
					if cos > 0 and math.acos(math.min(cos, 1)) < math.asin(i.wide / r) + math.atan(q.reach / d) then
						k = math.max(k, (r + i.wide) * ROOF.Islands / math.max(d - q.reach, 400))
					end
				end
			end
			q.want = math.min(k, 2040 / q.longest) -- a part may not be longer than 2048 studs
		end
		if h.full then -- near by a field keeps together, or its folds would come apart between two quarters
			local all = math.min(h.quarters[1].want, h.quarters[2].want, h.quarters[3].want, h.quarters[4].want)
			for _, q in h.quarters do q.want = all end
		end
	end
end

local function setSize(h: Hung, n: number)
	local quarter = h.quarters[n]
	local k = quarter.want
	quarter.k = k
	for _, q in h.pieces do
		if q.quarter == n then q.part.Size = q.size * k end
	end
	local p = quarter.specks
	if p then
		p.Size = quarter.size * k * ROOF.Specks.Box
		local far = (quarter.at - (lastEye or quarter.at)).Magnitude * k
		local e = p:FindFirstChild("Specks") :: ParticleEmitter
		local size = math.clamp(far / ROOF.Specks.Fine, 1, 9) -- as fine as a pinpoint from wherever it is seen
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size, size * 0.5), NumberSequenceKeypoint.new(1, size, size * 0.5) })
	end
end

-- a field hangs where it hangs: every piece learns its true place once
local function settle(h: Hung)
	local f = h.field
	local home = CFrame.new(f.x, ROOF.Height, f.z) * h.yaw
	for _, q in h.pieces do
		q.at, q.rest = home * q.off, h.yaw * q.turn
		q.part.Color = Color3.new(0, 0, 0)
	end
	for _, q in h.quarters do q.k, q.longest = 0, 1 end
	for _, p in h.pieces do
		local q = h.quarters[p.quarter]
		q.longest = math.max(q.longest, p.size.X, p.size.Y, p.size.Z)
	end
end

local function quartersOf(f: any, yaw: CFrame): { Quarter }
	local out: { Quarter } = {}
	local home = CFrame.new(f.x, ROOF.Height, f.z) * yaw
	for n, g in Data[f.kind].boxes do -- { x, up, z of its middle, and how far it goes each way }
		out[n] = { at = home * Vector3.new(g[1], g[2], g[3]), size = Vector3.new(g[4], g[5], g[6]), reach = math.sqrt(g[4] * g[4] + g[6] * g[6]) / 2, longest = 1, k = 0, want = 0.2, seen = 1 }
	end
	return out
end

-- a breath of light in the air under each quarter: it is added to the rock behind it, so the folds come out of the black. Soft to all sides, no light source
local hazeSpare: { Haze } = {}
local hazeStrong = -1
local function haze(h: Hung)
	if ROOF.Haze.On[level()] == 0 then return end
	for _, q in h.quarters do
		local z = table.remove(hazeSpare)
		if not z then
			local home = (folder :: Folder):FindFirstChild("Fill") :: BasePart
			local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
			a.Parent, b.Parent = home, home
			beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments, beam.CurveSize0, beam.CurveSize1 = a, b, true, 2, 0, 0
			beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Below.Air.Puff, Enum.TextureMode.Stretch, 1, 0
			beam.LightEmission, beam.LightInfluence, beam.Color, beam.Transparency = 1, 0, ColorSequence.new(ROOF.Haze.Colour), NumberSequence.new(ROOF.Haze.Clear)
			beam.Brightness = math.max(hazeStrong, 0)
			beam.Name, beam.Parent = "RoofHaze", home
			z = { beam = beam, a = a, b = b }
		end
		local new = z :: Haze
		new.beam.Enabled = true
		q.haze = new
	end
end
local function putHaze(eye: Vector3)
	for _, h in order do
		for _, q in h.quarters do
			local z = q.haze
			if not z then continue end
			local way = q.at + Vector3.new(0, 120, 0) - eye
			local across = way:Cross(Vector3.yAxis).Unit
			local wide = q.reach * q.k * ROOF.Haze.Wide
			local at = eye + way * q.k * 0.85 -- just before the rock, never before an island
			z.a.WorldPosition, z.b.WorldPosition = at - across * wide, at + across * wide
			z.beam.Width0, z.beam.Width1 = wide * 2, wide * 2
		end
	end
	local strong = ROOF.Haze.Bright * ((workspace:GetAttribute("BelowHaze") or 1) :: number) -- the attribute is for trying it out by eye
	if strong ~= hazeStrong then
		hazeStrong = strong
		for _, h in hung do for _, q in h.quarters do if q.haze then q.haze.beam.Brightness = strong * (if h.full then ROOF.Haze.Near else 1) end end end
		for _, z in hazeSpare do z.beam.Brightness = strong end
	end
end

-- pinpoints over the rock, every one with a life of its own: they rise, hold and go out in four to eight seconds
local specksSpare: { BasePart } = {}
local function specks(h: Hung)
	local many = ROOF.Specks.Many[level()]
	for n, q in h.quarters do
		if many == 0 then continue end
		local p = table.remove(specksSpare)
		if not p then
			local new = Instance.new("Part")
			new.Name, new.Anchored, new.CanCollide, new.CanQuery, new.CanTouch, new.CastShadow, new.Transparency = "Specks", true, false, false, false, false, 1
			local e = Instance.new("ParticleEmitter")
			e.Name, e.Texture, e.LightEmission, e.LightInfluence, e.Brightness = "Specks", Below.Air.Glint, 1, 0, ROOF.Specks.Bright
			e.Shape, e.ShapeStyle, e.LockedToPart = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume, true
			e.Speed, e.Lifetime, e.Rotation = NumberRange.new(0), NumberRange.new(4, 8), NumberRange.new(0, 360)
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.35, 0.3), NumberSequenceKeypoint.new(0.55, 0.15, 0.15), NumberSequenceKeypoint.new(1, 1) })
			e.Parent = new
			p = new
		end
		local part = p :: BasePart
		local e = part:FindFirstChild("Specks") :: ParticleEmitter
		e.Color, e.Rate = ColorSequence.new(ROOF.Tints[(h.field.id + n) % #ROOF.Tints + 1]), many / 6
		part.Parent = folder
		q.specks = part
		e:Emit(many // 2)
	end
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
	return vault:heart(x, z, f.id + n * 31, now) * vault:dim(x, z, now)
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
			local yaw = CFrame.Angles(0, f.yaw, 0)
			h = { field = f, pieces = pieces(f.kind, full), quarters = quartersOf(f, yaw), seen = table.create(#Data[f.kind].pockets, 1), yaw = yaw, full = full, turnTo = full, mix = if full then 1 else 0, fade = 0 }
			hung[f.id] = h
			hazeStrong = -1
			settle(h)
			specks(h)
			haze(h)
			changed = true
		end
		near[n] = { h = h, d = f.d - (if h.turnTo then 500 else 0) - (if f.id == 7 and (at - ROOF.First.From).Magnitude < ROOF.First.Near then 1e5 else 0) } -- one that is whole stays so a little longer, or two would swap back and forth
		h.fade = math.clamp((edge - f.d) / (edge * 0.12), 0, 1) -- the last one comes up out of the dark, it never pops
		table.insert(order, h)
	end
	for id, h in hung do
		if not keep[id] then
			putAway(h)
			for _, q in h.quarters do
				if q.haze then
					q.haze.beam.Enabled = false
					table.insert(hazeSpare, q.haze)
				end
				if q.specks then
					q.specks.Parent = nil
					table.insert(specksSpare, q.specks)
				end
			end
			hung[id] = nil
			changed = true
		end
	end
	table.sort(near, function(a, b) return a.d < b.d end)
	for n, v in near do v.h.turnTo = n <= ROOF.Fields.Full[level()] end
	if changed then list() end
end

-- how bright its pieces are now; also how much light hangs right overhead
-- a colony that another field's rock cuts in two keeps only a faint shine: what is bright is always whole
local function sight(h: Hung, eye: Vector3)
	local from = h.seenFrom
	local first = from == nil
	if from and (eye - from).Magnitude < 25 and h.still then return end
	h.seenFrom = eye
	local moving = false
	local D = Data[h.field.kind]
	local whole, all = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
	for n, p in D.pockets do
		local near = order
		local v = vault:seen(h.field, D.marks[n], near, eye.X, eye.Y, eye.Z)
		local t = math.clamp((v - 0.4) / 0.45, 0, 1)
		local want = ROOF.Cut + (1 - ROOF.Cut) * t
		local is = h.seen[n]
		local new = if first then want else is + math.clamp(want - is, -0.12, 0.12)
		if math.abs(want - new) > 0.01 then moving = true end
		h.seen[n] = new
		whole[p[5]] += new * p[4]
		all[p[5]] += p[4]
	end
	for n, q in h.quarters do q.seen = whole[n] / math.max(all[n], 0.01) end
	h.still = not moving
end

local function colour(h: Hung, eye: Vector3, now: number): (number, number)
	local f = h.field
	local sum, over = 0, 0
	sight(h, eye)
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
		if f.id == 7 then b = math.max(b, 0.45 + b * 0.55) end -- the one in the opening never sinks far
		b = math.clamp(b, 0, 1) * h.fade * (if q.kind == "P" then h.seen[q.n] else h.quarters[q.quarter].seen)
		if math.abs(b - q.bright) > 0.008 then
			q.bright = b
			local s = ROOF.Shades[(f.id + (if q.kind == "P" then q.n else q.quarter * 5)) % #ROOF.Shades + 1]
			q.part.Color = Color3.new(b * s[1], b * s[2], b * s[3])
		end
	end
	return sum, over
end

-- from far shapes to whole ones and back: only while the quarters breathe as one do the two look the same, so that comes first
local function change(h: Hung, step: number)
	if h.full ~= h.turnTo and h.mix <= 0 then
		putAway(h)
		h.full = h.turnTo
		hazeStrong = -1 -- near by it takes more of it
		h.pieces = pieces(h.field.kind, h.full)
		settle(h)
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
		local fid = h.field.id
		local moved = not still
		for n, q in h.quarters do
			if q.k == 0 or math.abs(q.want / q.k - 1) > 0.04 then
				setSize(h, n)
				moved = true
			end
		end
		for _, q in h.quarters do
			if q.specks and moved then
				table.insert(parts, q.specks)
				table.insert(places, CFrame.new(eye + (q.at - eye) * q.k) * h.yaw)
			end
		end
		for _, q in h.pieces do
			local k = h.quarters[q.quarter].k
			local pivot = q.pivot
			if pivot then -- threads sway on the line they hang on
				table.insert(parts, q.part)
				table.insert(places, CFrame.new(eye + (q.at - eye) * k) * h.yaw * CFrame.new((pivot - q.off) * k) * CFrame.Angles(ROOF.Sway * math.sin(t * 0.5 + q.n * 1.9 + fid), 0, ROOF.Sway * 0.8 * math.sin(t * 0.37 + q.n * 2.7)) * CFrame.new((q.off - pivot) * k) * q.turn)
			elseif moved then
				table.insert(parts, q.part)
				table.insert(places, CFrame.new(eye + (q.at - eye) * k) * q.rest)
			end
		end
	end
	if not still or hazeStrong < 0 then putHaze(eye) end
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
	for _, p in specksSpare do p:Destroy() end
	table.clear(specksSpare)
	table.clear(hazeSpare) -- they went with the folder
	hazeStrong = -1
	table.clear(hung) table.clear(order) table.clear(spare) table.clear(body)
	table.clear(cliffParts) table.clear(cliffLights)
	lights = {}
end

return BelowRoof
]==] }
local BLOCKS = { { [==[
	Roof = { -- BelowVault (numbers) and BelowRoof (parts): hanging rock lit by what lives on it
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
	},
]==], [==[
	Roof = { -- BelowVault (numbers) and BelowRoof (parts): hanging rock lit by what lives on it
		Height = -1560, -- the roof; the masses hang up to 900 under it
		Mass = 2600, Deep = 900, -- half the width of a field, and how far it hangs down
		Near = 1050, Press = 0.1, -- what is farther than Near is drawn nearer, in its true direction and size: every further stud counts for so much
		Fields = { Cell = 3700, Stray = 0.18, Reach = 9600, Most = { 7, 9, 11, 12 }, Full = { 1, 1, 2, 3 }, Turn = 3 }, -- by quality level: Most are hung, the nearest Full of them in all their shapes, the others in four light ones; Turn: seconds the change takes
		First = { X = -5598, Z = 10024, Yaw = 1.039, Kind = 3, Room = 2600, From = Vector3.new(-6025, -2975, 4000), Near = 420, Draw = 0.7 }, -- this field has its own place: seen From the stair of the Hearth Spur one of its colonies fills the opening
		Waves = { Long = 5200, Speed = 210, Rest = 0.84, Own = 0.1, Strong = 0.25 },
		Hearts = { Rest = 0.55, Own = 0.4, Wave = 0.3 }, -- the small bright hearts on the colonies: low, until their own breath or a wave lifts them
		Specks = { Many = { 6, 16, 32, 48 }, Fine = 380, Bright = 1.2, Box = Vector3.new(0.9, 0.5, 0.9) }, -- pinpoints on the rock, a quarter of a field, by quality level; each lives four to eight seconds
		Haze = { On = { 1, 1, 1, 1 }, Colour = Color3.fromRGB(64, 150, 160), Clear = 0.95, Bright = 2.4, Near = 1.9, Wide = 1.1 }, -- the breath of light in the air under the rock that brings its folds out of the black, by quality level
		Cut = 0.5, -- what is left of a colony that other rock cuts in two
		Shades = { { 1, 1, 1 }, { 0.92, 1, 0.95 }, { 0.9, 0.95, 1 }, { 0.97, 1, 0.97 }, { 0.88, 0.97, 1 } }, -- of the light a colony has, so that no two neighbours are alike
		Tints = { Color3.fromRGB(150, 255, 225), Color3.fromRGB(140, 205, 255), Color3.fromRGB(215, 250, 255), Color3.fromRGB(120, 235, 245) }, -- of the pinpoints
		Flare = { Every = 80, Lasts = 7 }, -- a handful of lights that rises now and then; eight handfuls a field
		Body = { Region = 12000, Every = 170, Speed = 130, Long = 4200, Wide = 560, Below = 800, Pieces = 20, Front = 0.6 },
		Curtain = { 0, 5, 7, 9 }, Sway = 0.045, -- curtains of threads a field, by quality level; how far they swing (radians)
		Clock = { 0.25, 0.15, 0.1, 0.07 }, -- seconds between two looks at the brightness, by quality level
		Islands = 1.15, -- the roof stays this much farther than an island that stands in front of it
		Colour = Color3.fromRGB(120, 205, 205), Fill = 0.3, FillFar = 60, -- the faint light it throws on faces and decks
		Shower = { Every = 41, Lasts = 6, Near = 220, Far = 620, High = 520 }, -- sparks that come loose and go out on the water
		Cliff = { Lights = { 5, 9, 14, 18 }, Far = 1500, Bright = 2.2, Range = 60 }, -- lights in the cracks of Rope Harbour's cliff, by quality level
	},
]==] }, { [==[
		Mist = Color3.fromRGB(9, 15, 19), FogEnd = 3000, Curtain = 3100, Lid = -1500, Floor = -3000, -- Curtain: how far off the mist closes the view
]==], [==[
		Mist = Color3.fromRGB(13, 26, 31), FogEnd = 3000, Curtain = 3100, Lid = -1500, Floor = -3000, -- Curtain: how far off the mist closes the view
]==] } }
for _, b in BLOCKS do b[1], b[2] = trim(b[1]), trim(b[2]) end
local function swap(s: string, a: string, b: string): (string, boolean)
	local i, j = string.find(s, a, 1, true)
	if not i then return s, false end
	return string.sub(s, 1, i - 1) .. b .. string.sub(s, j + 1), true
end

-- what this script changes on things in the world is remembered on them, so it can be taken back and run again
local spur = home.Below_HearthSpur
local function before(d: Instance, key: string, now: any)
	if d:GetAttribute("Vault_" .. key) == nil then d:SetAttribute("Vault_" .. key, now) end
	return d:GetAttribute("Vault_" .. key)
end
local MS = game:GetService("MaterialService")
local kept = lib:FindFirstChild("VaultKept")

if undo then
	local data = RS.Below.Source
	for _, b in BLOCKS do data = swap(data, b[2], b[1]) end
	RS.Below.Source = data
	for name, src in OLD do RS[name].Source = trim(src) .. "\n" end
	for _, d in spur:GetDescendants() do
		local bright, place = d:GetAttribute("Vault_Brightness"), d:GetAttribute("Vault_CFrame")
		if bright then d.Brightness = bright d:SetAttribute("Vault_Brightness", nil) end
		if place then d.CFrame = place d:SetAttribute("Vault_CFrame", nil) end
		if d:GetAttribute("Vault_Color") then
			d.Material, d.MaterialVariant, d.Color = Enum.Material[d:GetAttribute("Vault_Material")], d:GetAttribute("Vault_Variant"), d:GetAttribute("Vault_Color")
			for _, k in { "Color", "Material", "Variant" } do d:SetAttribute("Vault_" .. k, nil) end
			local a = kept and kept:FindFirstChild(d:GetAttribute("Vault_Skin") or "")
			if a then
				local c = a:Clone()
				c.Name = "SurfaceAppearance"
				c.Parent = d
			end
			d:SetAttribute("Vault_Skin", nil)
		end
		if d:GetAttribute("Vault_Tint") then d.Color = d:GetAttribute("Vault_Tint") d:SetAttribute("Vault_Tint", nil) end
	end
	local v = MS:FindFirstChild("BelowBeds")
	if v then v.Parent = nil end
	if kept then kept.Parent = nil end
	log("taken back: the roof and the Hearth Spur are as 18 left them")
	return done("OneVault")
end

-- first look, then touch: whoever changed one of these scripts since 18 is not overwritten
local data = RS.Below.Source
local already, other = 0, {}
for name, src in NEW do
	local s = RS:FindFirstChild(name)
	assert(s, name .. " is missing: run 18_living_roof.lua first")
	local now = trim(s.Source)
	if now == trim(src) then already += 1
	elseif now ~= trim(OLD[name]) then table.insert(other, name) end
end
local fits = 0
for _, b in BLOCKS do
	local n, ok = swap(data, b[1], b[2])
	if ok then data = n fits += 1
	elseif string.find(data, b[2], 1, true) then fits += 1
	else table.insert(other, "Below (" .. string.sub(trim(b[1]), 1, 30) .. ")") end
end
if #other > 0 and not (force and fits == #BLOCKS) then
	log("NOTHING CHANGED. Somebody has changed these since 18: " .. table.concat(other, ", ") .. ". Send this line to the underground sea; don't force it.")
	return done("OneVault")
end
for name, src in NEW do assert(loadstring(src, name)) end
assert(loadstring(data, "Below"))
for name, src in NEW do RS[name].Source = trim(src) .. "\n" end
RS.Below.Source = data
log(("roof: 3 scripts and %d lines of Below written (%d were there already)"):format(fits, already))

-- the cave: fire and lamps half as strong
local lights = 0
for _, l in spur:GetDescendants() do
	if l:IsA("PointLight") then
		local p = l:FindFirstAncestorWhichIsA("BasePart")
		local at = p and p.Position
		if at and math.abs(at.X + 5990) < 110 and at.Z > 3840 and at.Z < 4130 and at.Y < -2880 then
			l.Brightness = before(l, "Brightness", l.Brightness) * 0.5
			lights += 1
		end
	end
end
log(lights .. " lights in the cave at half their strength")

-- its rock: grey beds laid by the world's measure, far larger than the boards it had
local beds = lib.Surfaces:FindFirstChild("rock_beds")
local from = beds and beds:FindFirstChildOfClass("SurfaceAppearance")
local band = lib.Surfaces:FindFirstChild("band")
local was = band and band:FindFirstChildOfClass("SurfaceAppearance")
if from and was then
	local v = MS:FindFirstChild("BelowBeds") or Instance.new("MaterialVariant")
	v.Name, v.BaseMaterial, v.StudsPerTile, v.MaterialPattern = "BelowBeds", Enum.Material.Slate, 120, Enum.MaterialPattern.Organic
	v.ColorMap, v.NormalMap = from.ColorMap, from.NormalMap
	v.Parent = MS
	if not kept then
		kept = Instance.new("Folder")
		kept.Name, kept.Parent = "VaultKept", lib
	end
	local rocks, feet = 0, 0
	for _, p in spur:GetDescendants() do
		if not p:IsA("MeshPart") then continue end
		local a = p:FindFirstChildOfClass("SurfaceAppearance")
		if string.find(p.Name, "__rock$") and a then
			rocks += 1
			if not p:GetAttribute("Vault_Color") then
				p:SetAttribute("Vault_Color", p.Color)
				p:SetAttribute("Vault_Material", p.Material.Name)
				p:SetAttribute("Vault_Variant", p.MaterialVariant)
				local key = "Skin" .. #kept:GetChildren() + 1
				for _, k in kept:GetChildren() do if k.ColorMap == a.ColorMap and k.Color == a.Color then key = k.Name end end
				if not kept:FindFirstChild(key) then
					local c = a:Clone()
					c.Name, c.Parent = key, kept
				end
				p:SetAttribute("Vault_Skin", key)
			end
			a.Parent = nil
			p.TextureID, p.Material, p.MaterialVariant, p.Color = "", Enum.Material.Slate, "BelowBeds", Color3.fromRGB(206, 200, 192)
		elseif string.find(p.Name, "__shore$") and a then
			before(a, "Tint", a.Color)
			a.Color = Color3.fromRGB(168, 176, 182)
			feet += 1
		end
	end
	log(("grey beds on %d rocks, %d feet greyer; %g studs a tile, asked 120"):format(rocks, feet, v.StudsPerTile))
else
	log("the picture rock_beds or band is missing: the rock stays as it is")
end

-- the shelf stood in the middle of the first view: against the western wall with it
local moved = 0
for _, p in spur:GetDescendants() do
	if p:IsA("BasePart") and string.find(p.Name, "^OldShelf") then
		p.CFrame = (before(p, "CFrame", p.CFrame) :: CFrame) + Vector3.new(-20, 0, 0)
		moved += 1
	end
end
log(moved .. " parts of the shelf out of the view")
log("one vault laid")
return done("OneVault")

-- 13_lamp_thieves.lua: the stalk and the snuffer. Built by tools/thieves.py. Edit mode, after 12 and after the 27 models are imported; safe to run again.
-- 1 files the imported meshes in ReplicatedStorage.LampThiefMeshes 2 scripts 3 three anchored patches (CreatureStrikes.add, BelowServer, F2 rows in Below).
-- Undo: _G.ThiefUndo = true, then run again.
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end
local AssetPicture = (_G.ThiefPictures or {}) -- StalkCup3Lit_Color = "rbxassetid://...": the one picture that comes with no mesh
local MESHES = {
	StalkBody = { kind = "Stalk", piece = "Body", detail = "Near", size = { 9.68, 13.31, 43.39 } },
	StalkBodyMid = { kind = "Stalk", piece = "Body", detail = "Mid", size = { 9.68, 13.31, 43.42 } },
	StalkBodyFar = { kind = "Stalk", piece = "Body", detail = "Far", size = { 9.68, 13.31, 43.42 } },
	StalkCup3 = { kind = "Stalk", piece = "Cup3", detail = "Near", size = { 2.18, 2.7, 4.27 } },
	StalkCup3Mid = { kind = "Stalk", piece = "Cup3", detail = "Mid", size = { 2.17, 2.72, 4.27 } },
	StalkCup3Far = { kind = "Stalk", piece = "Cup3", detail = "Far", size = { 2.17, 2.77, 4.12 } },
	StalkCup4 = { kind = "Stalk", piece = "Cup4", detail = "Near", size = { 2.18, 2.7, 3.94 } },
	StalkCup4Mid = { kind = "Stalk", piece = "Cup4", detail = "Mid", size = { 2.17, 2.72, 3.94 } },
	StalkCup4Far = { kind = "Stalk", piece = "Cup4", detail = "Far", size = { 2.07, 2.76, 3.99 } },
	SnufferBack = { kind = "Snuffer", piece = "Back", detail = "Near", size = { 1.45, 3.67, 38.0 } },
	SnufferBackMid = { kind = "Snuffer", piece = "Back", detail = "Mid", size = { 1.46, 3.67, 38.0 } },
	SnufferBackFar = { kind = "Snuffer", piece = "Back", detail = "Far", size = { 1.47, 3.67, 38.0 } },
	SnufferFront = { kind = "Snuffer", piece = "Front", detail = "Near", size = { 3.12, 4.24, 34.8 } },
	SnufferFrontMid = { kind = "Snuffer", piece = "Front", detail = "Mid", size = { 3.12, 4.24, 34.8 } },
	SnufferFrontFar = { kind = "Snuffer", piece = "Front", detail = "Far", size = { 3.09, 4.26, 34.8 } },
	SnufferFins = { kind = "Snuffer", piece = "Fins", detail = "Near", size = { 0.2, 5.19, 71.73 } },
	SnufferFinsMid = { kind = "Snuffer", piece = "Fins", detail = "Mid", size = { 0.33, 5.18, 71.69 } },
	SnufferFinsFar = { kind = "Snuffer", piece = "Fins", detail = "Far", size = { 0.26, 5.18, 71.73 } },
	SnufferBell = { kind = "Snuffer", piece = "Bell", detail = "Near", size = { 6.56, 6.56, 9.45 } },
	SnufferBellMid = { kind = "Snuffer", piece = "Bell", detail = "Mid", size = { 6.56, 6.56, 9.44 } },
	SnufferBellFar = { kind = "Snuffer", piece = "Bell", detail = "Far", size = { 6.6, 6.6, 9.49 } },
	SnufferHoles = { kind = "Snuffer", piece = "Holes", detail = "Near", size = { 1.89, 2.2, 14.3 } },
	SnufferHolesMid = { kind = "Snuffer", piece = "Holes", detail = "Mid", size = { 1.9, 2.2, 14.31 } },
	SnufferHolesFar = { kind = "Snuffer", piece = "Holes", detail = "Far", size = { 1.94, 2.2, 14.32 } },
	SnufferHolesLit = { kind = "Snuffer", piece = "HolesLit", detail = "Near", size = { 1.87, 2.56, 15.3 } },
	SnufferHolesLitMid = { kind = "Snuffer", piece = "HolesLit", detail = "Mid", size = { 1.87, 2.56, 15.3 } },
	SnufferHolesLitFar = { kind = "Snuffer", piece = "HolesLit", detail = "Far", size = { 1.87, 2.56, 15.3 } },
}
local SCRIPTS = {
	{ "", "LivePose", "ModuleScript", [=====[--!strict
--!native
-- Purpose: what every animal that moves live shares: frames, springs, slow wander, and the seven numbers a bone that the client lays on the skeleton.
-- Dependencies: none. No instances.
-- Public: smooth, mix, wander, bend, around, carry, at, way, spring, numbers(rig, frames, out). Axes: x ahead, y left, z out of the back; numbers() gives the game's.
local V, dot, cross, norm = vector.create, vector.dot, vector.cross, vector.normalize
local sin, cos, clamp, sqrt = math.sin, math.cos, math.clamp, math.sqrt
export type Frame = { p: vector, x: vector, y: vector, z: vector }

local function smooth(a: number, b: number, t: number): number
	t = clamp((t - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function mix(a: any, b: any, k: number): any
	return a * (1 - k) + b * k
end
-- a slow, never repeating wander between about -1 and 1
local function wander(t: number, seed: number): number
	return 0.5 * sin(t * 0.83 + seed * 1.7) + 0.3 * sin(t * 1.93 + seed * 3.1) + 0.2 * sin(t * 3.71 + seed * 0.7)
end
-- turn a frame: side (about its z), then up (about its y)
local function bend(f: Frame, up: number, side: number): (vector, vector, vector)
	local cs, ss, cu, su = cos(side), sin(side), cos(up), sin(up)
	local x, y = f.x * cs + f.y * ss, f.y * cs - f.x * ss
	return x * cu + f.z * su, y, f.z * cu - x * su
end
local function around(v: vector, axis: vector, a: number): vector
	local c = cos(a)
	return v * c + cross(axis, v) * sin(a) + axis * (dot(axis, v) * (1 - c))
end
-- the turn that carries (ax0, ref0) to (ax, ref), written as the images of the three rest axes
local function carry(p: vector, ax0: vector, ref0: vector, ax: vector, ref: vector): Frame
	local z0 = norm(ref0 - ax0 * dot(ref0, ax0))
	local z1 = norm(ref - ax * dot(ref, ax))
	local y0, y1 = cross(z0, ax0), cross(z1, ax)
	local function image(e: vector): vector
		return ax * dot(ax0, e) + y1 * dot(y0, e) + z1 * dot(z0, e)
	end
	return { p = p, x = image(V(1, 0, 0)), y = image(V(0, 1, 0)), z = image(V(0, 0, 1)) }
end
local function at(f: Frame, o: vector): vector
	return f.p + f.x * o.x + f.y * o.y + f.z * o.z
end
local function way(f: Frame, o: vector): vector
	return f.x * o.x + f.y * o.y + f.z * o.z
end

local function spring(x: any, v: any, want: any, w: any, z: any, dt: number): (any, any)
	v += ((want - x) * w * w - 2 * z * w * v) * dt
	return x + v * dt, v
end

-- seven numbers a bone in the order of rig.names, as LeviathanMotion.pose gives them: the turn against rest in its parent (x, y, z, w), then the travel; the game's axes (right, up, back)
local function numbers(rig: any, F: { [string]: Frame }, out: { number })
	for n, name in rig.names do
		local f: Frame = F[name]
		local parent = rig.parent[n]
		local px, py, pz, o
		if parent == 0 then
			px, py, pz, o = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1), f.p - rig.at[name]
		else
			local pf: Frame = F[rig.names[parent]]
			px, py, pz = pf.x, pf.y, pf.z
			local d = f.p - pf.p
			o = V(dot(d, px), dot(d, py), dot(d, pz)) - (rig.at[name] - rig.at[rig.names[parent]])
		end
		-- turn in the parent, columns = images of ahead, left, up; then into right, up, back
		local function e(u: vector, v: vector): number return dot(u, v) end
		local m00, m10, m20 = e(py, f.y), -e(pz, f.y), e(px, f.y)
		local m01, m11, m21 = -e(py, f.z), e(pz, f.z), -e(px, f.z)
		local m02, m12, m22 = e(py, f.x), -e(pz, f.x), e(px, f.x)
		local x, y, z, w
		local tr = m00 + m11 + m22
		if tr > 0 then
			local s = sqrt(tr + 1) * 2
			w, x, y, z = 0.25 * s, (m21 - m12) / s, (m02 - m20) / s, (m10 - m01) / s
		elseif m00 > m11 and m00 > m22 then
			local s = sqrt(1 + m00 - m11 - m22) * 2
			w, x, y, z = (m21 - m12) / s, 0.25 * s, (m01 + m10) / s, (m02 + m20) / s
		elseif m11 > m22 then
			local s = sqrt(1 + m11 - m00 - m22) * 2
			w, x, y, z = (m02 - m20) / s, (m01 + m10) / s, 0.25 * s, (m12 + m21) / s
		else
			local s = sqrt(1 + m22 - m00 - m11) * 2
			w, x, y, z = (m10 - m01) / s, (m02 + m20) / s, (m12 + m21) / s, 0.25 * s
		end
		local q = (n - 1) * 7
		out[q + 1], out[q + 2], out[q + 3], out[q + 4] = x, y, z, w
		out[q + 5], out[q + 6], out[q + 7] = -o.y, o.z, -o.x
	end
end

return { smooth = smooth, mix = mix, wander = wander, bend = bend, around = around, carry = carry, at = at, way = way, spring = spring, numbers = numbers }
]=====] },
	{ "", "StalkRig", "ModuleScript", [=====[--!strict
-- Purpose: the stalk at rest: its joints, who hangs on whom, and the ends that are no joints. Written by rig.py, do not edit.
local V = vector.create
return {
	names = { "P7", "P6", "P5", "P4", "P3", "P2", "Head", "MouthL", "MouthR", "FeelL1", "FeelL2", "FeelL3", "FeelL4", "FeelL5", "BrushL1", "BrushL2", "BrushL3", "SmallL1", "SmallL2", "SmallL3", "ArmL1", "ArmL2", "PalmL", "FingerL", "LegL1a", "LegL1b", "LegL1c", "LegL1d", "LegL2a", "LegL2b", "LegL2c", "LegL2d", "LegL3a", "LegL3b", "LegL3c", "LegL3d", "FeelR1", "FeelR2", "FeelR3", "FeelR4", "FeelR5", "BrushR1", "BrushR2", "BrushR3", "SmallR1", "SmallR2", "SmallR3", "ArmR1", "ArmR2", "PalmR", "FingerR", "LegR1a", "LegR1b", "LegR1c", "LegR1d", "LegR2a", "LegR2b", "LegR2c", "LegR2d", "LegR3a", "LegR3b", "LegR3c", "LegR3d", "Cup3L", "Cup3R", "Lamp3", "Cup4L", "Cup4R", "Lamp4", "Grip" },
	parent = { 0, 1, 2, 3, 4, 5, 6, 7, 7, 7, 10, 11, 12, 13, 7, 15, 16, 7, 18, 19, 6, 21, 22, 23, 1, 25, 26, 27, 2, 29, 30, 31, 3, 33, 34, 35, 7, 37, 38, 39, 40, 7, 42, 43, 7, 45, 46, 6, 48, 49, 50, 1, 52, 53, 54, 2, 56, 57, 58, 3, 60, 61, 62, 5, 5, 5, 4, 4, 4, 6 },
	at = {
		P7 = V(0.0000, 0.0000, 0.0000),
		P6 = V(1.8000, 0.0000, 0.0000),
		P5 = V(4.5000, 0.0000, 0.0000),
		P4 = V(9.8000, 0.0000, 0.0000),
		P3 = V(15.6000, 0.0000, 0.0000),
		P2 = V(21.7000, 0.0000, 0.0000),
		Head = V(27.2000, 0.0000, 0.0000),
		MouthL = V(29.1000, 0.3400, -0.6200),
		MouthR = V(29.1000, -0.3400, -0.6200),
		FeelL1 = V(29.3500, 0.3400, 0.4200),
		FeelL2 = V(31.2855, 0.9981, 1.2329),
		FeelL3 = V(33.9248, 1.8954, 2.3414),
		FeelL4 = V(36.3882, 2.7330, 3.3760),
		FeelL5 = V(39.4673, 3.7799, 4.6693),
		BrushL1 = V(29.5500, 0.3600, -0.1800),
		BrushL2 = V(31.2804, 0.8791, -0.7683),
		BrushL3 = V(33.4662, 1.5349, -1.5115),
		SmallL1 = V(27.7500, 0.5200, -0.6200),
		SmallL2 = V(28.1000, 0.8200, -1.7700),
		SmallL3 = V(29.3000, 0.6200, -2.1700),
		ArmL1 = V(25.2500, 0.5500, -0.4500),
		ArmL2 = V(25.5000, 1.7000, -2.0000),
		PalmL = V(27.5000, 2.0500, -3.3500),
		FingerL = V(32.1000, 2.0000, -3.6000),
		LegL1a = V(0.7500, 0.4000, -0.3200),
		LegL1b = V(0.4875, 1.7500, -1.0200),
		LegL1c = V(-0.2125, 2.7000, -2.9200),
		LegL1d = V(-0.6750, 2.1500, -5.9200),
		LegL2a = V(3.1500, 0.4000, -0.3200),
		LegL2b = V(3.1150, 1.7500, -1.0200),
		LegL2c = V(3.1950, 2.7000, -2.9200),
		LegL2d = V(3.2200, 2.1500, -5.9200),
		LegL3a = V(8.0000, 0.4000, -0.3200),
		LegL3b = V(8.2205, 1.5340, -0.9080),
		LegL3c = V(9.1445, 2.3320, -2.5040),
		LegL3d = V(9.7010, 1.8700, -5.0240),
		FeelR1 = V(29.3500, -0.3400, 0.4200),
		FeelR2 = V(31.2855, -0.9981, 1.2329),
		FeelR3 = V(33.9248, -1.8954, 2.3414),
		FeelR4 = V(36.3882, -2.7330, 3.3760),
		FeelR5 = V(39.4673, -3.7799, 4.6693),
		BrushR1 = V(29.5500, -0.3600, -0.1800),
		BrushR2 = V(31.2804, -0.8791, -0.7683),
		BrushR3 = V(33.4662, -1.5349, -1.5115),
		SmallR1 = V(27.7500, -0.5200, -0.6200),
		SmallR2 = V(28.1000, -0.8200, -1.7700),
		SmallR3 = V(29.3000, -0.6200, -2.1700),
		ArmR1 = V(25.2500, -0.5500, -0.4500),
		ArmR2 = V(25.5000, -1.7000, -2.0000),
		PalmR = V(27.5000, -2.0500, -3.3500),
		FingerR = V(32.1000, -2.0000, -3.6000),
		LegR1a = V(0.7500, -0.4000, -0.3200),
		LegR1b = V(0.4875, -1.7500, -1.0200),
		LegR1c = V(-0.2125, -2.7000, -2.9200),
		LegR1d = V(-0.6750, -2.1500, -5.9200),
		LegR2a = V(3.1500, -0.4000, -0.3200),
		LegR2b = V(3.1150, -1.7500, -1.0200),
		LegR2c = V(3.1950, -2.7000, -2.9200),
		LegR2d = V(3.2200, -2.1500, -5.9200),
		LegR3a = V(8.0000, -0.4000, -0.3200),
		LegR3b = V(8.2205, -1.5340, -0.9080),
		LegR3c = V(9.1445, -2.3320, -2.5040),
		LegR3d = V(9.7010, -1.8700, -5.0240),
		Cup3L = V(18.6500, 0.2200, -0.2745),
		Cup3R = V(18.6500, -0.2200, -0.2745),
		Lamp3 = V(18.6500, 0.0000, -1.6765),
		Cup4L = V(12.7000, 0.2200, -0.2580),
		Cup4R = V(12.7000, -0.2200, -0.2580),
		Lamp4 = V(12.7000, 0.0000, -1.6600),
		Grip = V(28.7000, 0.0000, -3.4000),
	},
	tip = { FeelL = V(42.5465, 4.8268, 5.9625), BrushL = V(35.1966, 2.0540, -2.0999), FeelR = V(42.5465, -4.8268, 5.9625), BrushR = V(35.1966, -2.0540, -2.0999) },
	hook = { L1 = V(0.3746, -0.6556, -0.6556), L2 = V(0.3746, -0.6556, -0.6556), L3 = V(0.3746, -0.6556, -0.6556), R1 = V(0.3746, 0.6556, -0.6556), R2 = V(0.3746, 0.6556, -0.6556), R3 = V(0.3746, 0.6556, -0.6556) },
	palm = {
		L = { along = V(0.9985, -0.0109, -0.0543), teeth = V(-0.0553, -0.1446, -0.9879) },
		R = { along = V(0.9985, 0.0109, -0.0543), teeth = V(-0.0553, 0.1446, -0.9879) },
	},
}
]=====] },
	{ "", "StalkMotion", "ModuleScript", [=====[--!strict
--!native
-- Purpose: how the stalk moves. Nothing is played back: every joint is a weight on a spring that is asked for a pose, so it lags, overshoots and settles, and answers the ship it stands on.
-- Dependencies: LivePose, StalkRig (joints at rest). No instances: the client lays the result on bones, the server runs the same code for the blow. Same seed and same steps give the same movement.
-- Public: new(rig, seed) -> stalk; :order(name, args); :step(dt, world); :pose(out); .events (name -> true in the step it happened); .lamp, .held, .frames.
--
-- world = { path = function(s) -> (point, along, out), lamp = vector?, foe = vector? }: a point on the timber s studs along it, the way it climbs, and the side it sits on.
-- Axes in here: x ahead, y to its left, z out of its back, studs. pose() gives the game's axes.
local V, dot, cross, norm, len = vector.create, vector.dot, vector.cross, vector.normalize, vector.magnitude
local sin, cos, exp, clamp, max, min, sqrt = math.sin, math.cos, math.exp, math.clamp, math.max, math.min, math.sqrt
local Live = require(script.Parent.LivePose)
type Frame = Live.Frame

local CFG = {
	StandOff = 4.1, -- from the middle of the timber to its own middle
	Timber = 0.75, -- half the thickness of what it holds
	Stride = 11, Cycle = 2.2, -- climbing: studs and seconds a loop
	Step = 1 / 90, -- the longest step of the springs
	Stiff = { 9, 9, 10, 11, 12, 14 }, Damp = 0.42, -- springs of the back, hind to front: turns a second (radians), and how soon they rest (1 = no swing)
	Head = 24, HeadDamp = 0.72,
	Bend = { -1.15, 0.85 }, Side = 0.5, -- how far one joint gives
	Sway = 0.016, -- how much a push of the ship bends it
	Feeler = 300, FeelerDrag = 11, -- pull towards their place, and drag
}
local RING = { "P7", "P6", "P5", "P4", "P3", "P2" }
local LEGS = { { ring = 1, at = -1.2 }, { ring = 2, at = 1.0 }, { ring = 3, at = 5.4 } } -- pairs, and where their hooks sit on the timber, from its hind end

local smooth, mix, wander, bend, around, carry, at, way, spring = Live.smooth, Live.mix, Live.wander, Live.bend, Live.around, Live.carry, Live.at, Live.way, Live.spring

local Stalk = {}
Stalk.__index = Stalk
Stalk.CFG = CFG

function Stalk.new(rig: any, seed: number): any
	local self = setmetatable({
		rig = rig, seed = seed, t = 0, mode = "still", since = 0, hand = seed % 2 < 1 and 1 or -1, args = {}, events = {}, s = 0,
		up = {}, side = {}, vup = {}, vside = {}, tup = {}, tside = {}, frames = {}, foot = {}, feelers = {}, arm = {}, cup = {}, held = nil, lamp = nil, stored = 0,
		fast = 1, lift = 0, fall = nil, spread = 0.2, glance = V(0, 0, 0), glanceAt = 0,
	}, Stalk) :: any
	for i = 1, 7 do
		self.up[i], self.side[i], self.vup[i], self.vside[i], self.tup[i], self.tside[i] = 0, 0, 0, 0, 0, 0
	end
	for _, s in { "L", "R" } do
		self.arm[s] = { reach = 0, open = 0.12, vopen = 0 }
	end
	for _, c in { "Cup3", "Cup4" } do
		self.cup[c] = { a = 0, v = 0, want = 0 }
	end
	return self
end

function Stalk.order(self: any, name: string, args: any)
	self.mode, self.since, self.args = name, self.t, args or {}
	if name == "climb" then
		self.from = self.s
	elseif name == "drop" then
		self.fall = { p = V(0, 0, 0), v = V(0, 0, 0), turn = 0 }
	end
end

-- which way each joint wants to bend, hind to front, when nothing pulls at the head
local STAND = { 0, 0, 0, 0, 0, 0 } -- dead straight; the two hindmost joints set it upright, see ORDERS.still
local ARCH = { 0.32, 0.12, -0.10, -0.46, -0.62, -0.62 }
local PAST = { 0.30, 0.50, 0.15, -0.35, -0.45, -0.20 } -- sideways, to go past the timber instead of through it
local REAR = { 0.05, 0.16, 0.26, 0.26, 0.12, -0.42 }
local CURL = { -0.35, -0.55, -0.75, -0.85, -0.85, -0.7 }

-- pose of the back out of a list of bends, for finding a pose; writes into self.probe
local function lay(self: any, base: Frame, up: { number }, side: { number }, out: { Frame })
	local rest = self.rig.at
	local f = base
	for i, name in RING do
		local x, y, z = bend(f, up[i], side[i])
		local p = i == 1 and base.p or at(f, rest[name] - rest[RING[i - 1]])
		f = { p = p, x = x, y = y, z = z }
		out[i] = f
	end
	out[7] = { p = at(f, rest.Head - rest.P2), x = f.x, y = f.y, z = f.z }
end

-- bends the wanted pose until the root of the head lies at `goal`
local function reach(self: any, base: Frame, goal: vector, rounds: number)
	local up, side, probe = self.tup, self.tside, self.probe or {}
	self.probe = probe
	for _ = 1, rounds do
		for i = 6, 1, -1 do
			lay(self, base, up, side, probe)
			local f, tip = probe[i], probe[7].p
			local a, b = tip - f.p, goal - f.p
			local ax, az, ay = dot(a, f.x), dot(a, f.z), dot(a, f.y)
			local bx, bz, by = dot(b, f.x), dot(b, f.z), dot(b, f.y)
			local du = math.atan2(bz, bx) - math.atan2(az, ax)
			local ds = math.atan2(by, bx) - math.atan2(ay, ax)
			du = (du + math.pi) % (2 * math.pi) - math.pi
			ds = (ds + math.pi) % (2 * math.pi) - math.pi
			up[i] = clamp(up[i] + clamp(du * 0.45, -0.2, 0.2), CFG.Bend[1], CFG.Bend[2])
			side[i] = clamp(side[i] + clamp(ds * 0.3, -0.1, 0.1), -CFG.Side, CFG.Side)
		end
	end
end

-- what each stretch asks for. Returns the bends to start from, where the head goes (or nil), what it looks at, the arms, the plates
local ORDERS: { [string]: (any, number, any, Frame) -> any } = {}

function ORDERS.still(self, t, world, base)
	-- a spar among spars: it only gives with the ship. Now and then the head turns, stops, and turns back
	local k = wander(self.t * 0.5, self.seed)
	-- upright beside the timber, whatever the timber does where it holds
	local _, up, out = world.path(self.s + 9)
	local lean = norm(up + out * 0.10)
	local b = clamp(math.atan2(dot(lean, base.z), dot(lean, base.x)), -0.9, 0.9)
	STAND[1], STAND[2] = b * 0.6, b * 0.4
	return { tuck = 1, bends = STAND, wake = 0.02 * k, spread = 0.02, look = self.glance, arms = 0, calm = 1 }
end

function ORDERS.climb(self, t, world, base)
	-- it goes like a looper: the claws reach up and hold, the hind end lets go, is pulled up behind them in a bow, and holds again
	local c = CFG.Cycle
	local n = math.floor(t / c)
	local u = t / c - n
	local left = (self.args.to or 0) - self.from
	local many = max(1, math.ceil(math.abs(left) / CFG.Stride - 0.05))
	local stride = left / many
	if n >= many then
		self.s = self.args.to
		self:order("still")
		self.events.there = true
		return ORDERS.still(self, 0, world, base)
	end
	local up = stride > 0
	local hind = up and smooth(0.44, 0.80, u) or smooth(0.02, 0.36, u)
	local front = up and smooth(0.06, 0.32, u) or smooth(0.50, 0.80, u)
	self.s = self.from + stride * (n + hind)
	self.lift = sin(math.pi * clamp((hind - 0.02) / 0.96, 0, 1)) ^ 0.7
	local hold = min(self.from + stride * (n + front) + 12.8, world.last or math.huge)
	local p, a, o = world.path(hold)
	local off = CFG.StandOff + 1.4 * sin(math.pi * front)
	local ahead = world.path(hold + 6)
	if up and front > 0.98 and hind < 0.03 and not self.gripped then
		self.events.grip, self.gripped = true, true
	elseif hind > 0.5 then
		self.gripped = false
	end
	local q = world.path(hold - 2.2)
	return { bends = { 0.45, 0.55, 0.15, -0.6, -0.75, -0.3 }, goal = p + o * (off + 1.3) + a * 0.6, look = ahead + o * 3.6, spread = 0.45, arms = 1, calm = 0.2, soft = 0.75,
		wrists = { point = q + a * 2.6 + o * 0.3, down = norm(a * -0.25 - o), wide = 1.25 + 0.9 * sin(math.pi * front), open = 0.35 + 0.9 * sin(math.pi * front) } }
end

function ORDERS.steal(self, t, world, base)
	local lamp: vector = self.home or world.lamp
	self.home = lamp
	local a = V(0, 0, 1) -- a lamp hangs straight down, whatever the timber does
	local o = norm(base.z - a * dot(base.z, a))
	local over = lamp + a * 6.3 + o * 2.0 + base.y * self.hand * 2.0 -- over the lamp, a little to its own side
	local stand = at(base, V(21.2, 0, 1.5))
	-- leans over, stops, listens, comes the rest of the way
	local go = 0.55 * smooth(0.1, 1.2, t) + 0.45 * smooth(1.75, 2.7, t)
	local bow = sin(math.pi * go) -- not in a straight line: over the top
	local goal = mix(stand, over, go) + a * 2.6 * bow
	local taste = smooth(2.7, 2.9, t) * (1 - smooth(3.9, 4.0, t))
	goal -= a * (0.9 * taste * (max(0, sin((t - 2.8) * 5.6)) ^ 2))
	local take = 4.05
	local plan: any = { bends = ARCH, goal = goal, look = lamp, spread = 0.3 + 0.5 * taste, arms = smooth(2.2, 3.3, t), calm = 0.35, brush = taste, past = 0.34 * go }
	plan.wrists = { point = lamp + a * 0.2, down = norm(a * -1 + o * 0.15), wide = 2.9, open = 1.25 }
	if t >= take then -- shuts, both at once
		plan.snap = t < take + 0.5
		plan.arms = 1
		plan.wrists.wide, plan.wrists.open = 1.05, 0.30
		if not self.held and t > take + 0.11 then
			self.held, self.events.taken = "claws", true
			for i = 3, 6 do self.vup[i] += 0.9 end -- the blow runs back through it
		end
		-- two pulls, the second one frees it
		local pull = 0.9 * smooth(4.45, 4.60, t) * (1 - smooth(4.64, 4.8, t)) + 1.9 * smooth(4.95, 5.1, t)
		plan.goal = over + a * pull + o * 0.3 * pull
		plan.wrists.point = lamp + a * (0.35 * smooth(4.45, 4.60, t) * (1 - smooth(4.64, 4.8, t)))
		if t > 5.05 and not self.off then
			self.off, self.events.off = true, true
			for i = 4, 6 do self.vup[i] += 1.5 end
		end
	end
	if self.off then -- lifts it clear, stands up with it and folds it under its breast
		local k, tuck = smooth(5.05, 6.5, t), smooth(5.7, 6.8, t)
		plan.goal = mix(over + a * 1.9, stand + o * 1.2 - a * 1.0, k) + (a * 3.0 + base.y * self.hand * 1.6) * sin(math.pi * k)
		plan.look = self.lamp
		plan.bends, plan.past = ARCH, 0.34 * (1 - smooth(6.3, 7.1, t))
		local ring = self.frames.P3 or base
		local breast = at(ring, self.rig.at.Lamp3 - self.rig.at.P3)
		local front = at(self.frames.P2 or base, V(5.6, 0, -4.6))
		plan.wrists = { point = mix(front, breast + ring.x * 0.9 - ring.z * 0.3, tuck), down = norm(mix(way(self.frames.P2 or base, V(0.5, 0, -1)), ring.x * -1 - ring.z * 0.25, tuck)), wide = 1.05, open = 0.30 }
		self.cup.Cup3.want = smooth(5.6, 6.2, t) * (1 - smooth(6.95, 7.1, t))
		if t > 7.0 and self.held == "claws" then
			self.held, self.events.stowed, self.stored = "breast", true, self.stored + 1
		end
		if t > 7.0 then
			plan.wrists.wide, plan.wrists.open = 2.3, 0.7
			plan.arms = 1 - smooth(7.15, 8.0, t)
			plan.look = at(self.frames.P2 or base, V(12, 0, -1))
		end
		if t > 8.4 then
			self.home, self.off = nil, false
			self:order("still")
			self.events.done = true
		end
	end
	return plan
end

function ORDERS.strike(self, t, world, base)
	-- 0.9 s of warning: draws back, both claws up and wide. Then the whole back throws the head forward
	local foe: vector = self.aim or world.foe
	if t < 0.62 then foe = world.foe end -- follows you until just before the blow
	self.aim = foe
	local stand = at(base, V(19.0, 0, 4.5))
	local d = norm(foe - stand)
	local draw, throw, home = smooth(0, 0.55, t), smooth(0.90, 1.08, t), smooth(1.35, 2.1, t)
	local plan: any = { bends = REAR, look = foe, spread = 1.0 - 1.3 * draw, arms = 1, calm = 0, snap = t > 0.9 and t < 1.35 }
	local ready = stand - d * 1.8 + base.x * 0.8
	local out = foe - d * 6.4 + base.x * 2.6
	plan.goal = mix(mix(at(base, V(21.2, 0, 1.5)), ready, draw), out, throw * (1 - home))
	plan.arms = draw * (1 - home)
	local p2 = self.frames.P2 or base
	local raised = at(p2, V(6.2, 0, 1.6))
	plan.wrists = { point = mix(raised, foe, throw), down = norm(mix(way(p2, V(1, 0, 0.9)), d, throw)), wide = mix(3.4, 0.9, throw), open = 1.75 - 1.65 * smooth(1.04, 1.1, t) }
	if t > 0.90 and not self.thrown then
		self.thrown = true
		self.events.throw = true
	end
	if t > 2.3 then
		self.thrown, self.aim = false, nil
		self:order("still")
	end
	return plan
end

function ORDERS.hurt(self, t, world, base)
	-- struck: it is thrown back, claws up before its face; the plates spring open and it loses the lamp
	if not self.reeled then
		self.reeled = true
		for i = 2, 6 do self.vup[i] += 2.2 end
		self.vside[5] += 2.5 * self.hand
		if self.stored > 0 or self.held then
			self.stored, self.held, self.home, self.off = max(0, self.stored - 1), nil, nil, false
			self.events.lost = true
		end
	end
	self.cup.Cup3.want = 1 - smooth(0.9, 1.3, t)
	if t > 1.5 then
		self.reeled = false
		self:order("still")
	end
	return { bends = REAR, look = world.foe or at(base, V(20, 0, 6)), spread = 1.2 - smooth(0.4, 1.4, t), arms = 0, calm = 0 }
end

function ORDERS.drop(self, t, world, base)
	-- lets go, folds up and falls like a dropped stick; the water does the rest
	return { bends = CURL, look = at(base, V(10, 0, -12)), spread = -0.2, arms = 0, calm = 0, loose = true }
end

function Stalk.step(self: any, dt: number, world: any)
	self.events = {}
	local n = max(1, math.ceil(dt / CFG.Step - 1e-6))
	for _ = 1, n do self:tick(dt / n, world) end
end

function Stalk.tick(self: any, dt: number, world: any)
	local rig = self.rig
	local rest = rig.at
	self.t += dt
	local t = self.t - self.since
	-- 1. the timber under it, and how hard it was pushed
	local q, a, o = world.path(self.s)
	local y = norm(cross(o, a))
	o = cross(a, y)
	local base: Frame = { p = q + o * CFG.StandOff, x = a, y = y, z = o }
	if self.fall then
		local f = self.fall
		f.v += V(0, 0, -60) * dt
		f.p += f.v * dt
		f.turn += 1.9 * dt
		local c, s = cos(f.turn), sin(f.turn)
		base = { p = base.p + f.p + o * min(f.turn * 3, 6), x = a * c + o * s, y = y, z = o * c - a * s }
	end
	local speed = self.basePlace and (base.p - self.basePlace) / dt or V(0, 0, 0)
	local push = self.baseSpeed and (speed - self.baseSpeed) / dt or V(0, 0, 0)
	self.basePlace, self.baseSpeed = base.p, speed
	if len(push) > 60 then push = norm(push) * 60 end
	self.push = mix(self.push or V(0, 0, 0), push, min(1, dt * 14))
	push = self.push
	if self.mode ~= "climb" then self.lift *= exp(-dt * 12) end
	-- 2. where it looks when it has nothing to do: a jerk, a long stare, another jerk
	if self.t > self.glanceAt then
		local r = self.seed * 13.7 + self.glanceAt * 7.3
		self.glanceAt = self.t + 1.6 + 2.6 * (0.5 + 0.5 * sin(r * 3.3))
		self.glance = V(60, 13 * sin(r), 5 * sin(r * 1.7) - 6)
	end
	-- 3. what is asked for
	local plan = ORDERS[self.mode](self, t, world, base)
	local look = plan.look
	if self.mode == "still" then look = at(base, self.glance) end
	if not self.born then self.tup = table.clone(plan.bends) end
	for i = 1, 6 do -- the wish itself always drifts back to its natural bend, then is pulled to the goal
		self.tup[i] += (plan.bends[i] - self.tup[i]) * min(1, dt * (plan.goal and 2.5 or 5))
		self.tside[i] += (PAST[i] * (plan.past or 0) * self.hand - self.tside[i]) * min(1, dt * 3)
	end
	if plan.goal then reach(self, base, plan.goal, self.born and 2 or 40) end
	if not self.born then -- it was already there, it does not spring into its pose
		self.born = true
		for i = 1, 6 do self.up[i], self.side[i] = self.tup[i], self.tside[i] end
	end
	-- 4. the back: springs, hind to front, each a little later than the one behind it
	local quick = plan.snap and 1.9 or plan.soft and 1.25 or 1
	for i = 1, 6 do
		local w = CFG.Stiff[i] * quick
		local breath = 0.006 * sin(self.t * 1.7 - i * 0.7 + self.seed) + (plan.calm or 0) * 0.012 * wander(self.t * 0.9 - i * 0.25, self.seed + i)
		local f = self.frames[RING[i]] or base
		local lever = CFG.Sway * (7 - i) / 3
		self.vup[i] -= dot(push, f.z) * lever * dt * w
		self.vside[i] -= dot(push, f.y) * lever * dt * w
		self.up[i], self.vup[i] = spring(self.up[i], self.vup[i], self.tup[i] + breath, w, CFG.Damp + (plan.snap and 0.2 or 0), dt)
		self.side[i], self.vside[i] = spring(self.side[i], self.vside[i], self.tside[i] + breath * 0.7, w, CFG.Damp + 0.1, dt)
	end
	local F = self.frames
	local list = {}
	lay(self, base, self.up, self.side, list)
	for i, name in RING do F[name] = list[i] end
	-- 5. the head keeps its eyes on one thing while the body moves under it
	local neck = list[7]
	local d = norm(look - neck.p)
	local hu, hs = math.atan2(dot(d, neck.z), max(0.15, dot(d, neck.x))), math.atan2(dot(d, neck.y), max(0.15, sqrt(dot(d, neck.x) ^ 2 + dot(d, neck.z) ^ 2)))
	self.up[7], self.vup[7] = spring(self.up[7], self.vup[7], clamp(hu + 0.25, -1.25, 1.15), CFG.Head, CFG.HeadDamp, dt)
	self.side[7], self.vside[7] = spring(self.side[7], self.vside[7], clamp(hs, -0.8, 0.8), CFG.Head, CFG.HeadDamp, dt)
	local hx, hy, hz = bend(neck, self.up[7], self.side[7])
	local head: Frame = { p = neck.p, x = hx, y = hy, z = hz }
	F.Head = head
	self.tuck = (self.tuck or 1) + ((plan.tuck or 0) - (self.tuck or 1)) * min(1, dt * 5)
	-- 6. arms: laid flat along the belly while it plays a spar, folded under the breast like a mantis, or with the hands at a place in the world
	local p2: Frame = F.P2
	for _, s in { "L", "R" } do
		local sg = s == "L" and 1 or -1
		local arm = self.arm[s]
		local a0, e0, w0 = rest[`Arm{s}1`], rest[`Arm{s}2`], rest[`Palm{s}`]
		local d0, l0 = rig.palm[s].along, rig.palm[s].teeth
		local tremble = 0.05 * wander(self.t * 2.3, self.seed + 20 + sg)
		local fw, fd, fl = at(p2, w0 - rest.P2 + V(0, 0, tremble)), way(p2, d0), way(p2, l0) -- folded
		local tuck = self.tuck
		if tuck > 0.01 then
			fw = mix(fw, at(p2, V(5.0, sg * 0.66, -0.50)), tuck)
			fd = norm(mix(fd, way(p2, V(-0.995, 0, -0.06)), tuck) - p2.z * (0.5 * tuck * (1 - tuck)))
			fl = norm(mix(fl, way(p2, V(0, -sg, 0)), tuck) + p2.z * 0.02)
		end
		local ww, wd, wl, open = fw, fd, fl, (1 - tuck) * 0.12 + 0.05 * wander(self.t * 1.1, self.seed + 30 + sg)
		local k = plan.arms or 0
		if plan.wrists and k > 0 then
			local w = plan.wrists
			local side = norm(p2.y - w.down * dot(p2.y, w.down)) * sg
			local ow, od, ol = w.point + side * (w.wide + 0.55) - w.down * 2.35, norm(w.down - side * 0.12), -side
			ww, wd, wl, open = mix(fw, ow, k), norm(mix(fd, od, k)), norm(mix(fl, ol, k) + p2.z * 0.02), mix(open, w.open, k)
		end
		local pull = plan.snap and 45 or 15
		if not arm.w then arm.w, arm.v, arm.d, arm.l = ww, V(0, 0, 0), wd, wl end
		-- the hand is a weight too: it flies past, comes back
		arm.v += ((ww - arm.w) * pull * pull - (arm.v - speed) * 2 * 0.8 * pull) * dt
		arm.w += arm.v * dt
		local turn = min(1, dt * pull)
		arm.d = norm(arm.d + (wd - arm.d) * turn)
		arm.l = norm(arm.l + (wl - arm.l) * turn)
		arm.open, arm.vopen = spring(arm.open, arm.vopen, open, plan.snap and 70 or 16, 0.75, dt)
		local sh = at(p2, a0 - rest.P2)
		local L1, L2 = len(e0 - a0), len(w0 - e0)
		local r = arm.w - sh
		local l = clamp(len(r), math.abs(L1 - L2) + 0.1, L1 + L2 - 0.03)
		local ru = norm(r)
		arm.miss = len(r) - l
		local pole = p2.y * sg * 1.0 - p2.z * 0.35 - p2.x * 0.25
		pole = mix(pole, -p2.x + p2.y * sg * 0.25, tuck)
		pole = norm(pole - ru * dot(pole, ru))
		local along = (L1 * L1 - L2 * L2 + l * l) / (2 * l)
		local el = sh + ru * along + pole * sqrt(max(0, L1 * L1 - along * along))
		local wr = sh + ru * l
		F[`Arm{s}1`] = carry(sh, norm(e0 - a0), V(0, 0, 1), norm(el - sh), p2.z)
		F[`Arm{s}2`] = carry(el, norm(w0 - e0), V(0, 0, 1), norm(wr - el), p2.z)
		local palm = carry(wr, d0, l0, arm.d, arm.l)
		F[`Palm{s}`] = palm
		local hinge = way(palm, norm(cross(d0, l0)))
		local fa = -arm.open -- opens away from the palm
		F[`Finger{s}`] = { p = at(palm, rest[`Finger{s}`] - w0), x = around(palm.x, hinge, fa), y = around(palm.y, hinge, fa), z = around(palm.z, hinge, fa) }
		-- the small hands by the mouth: never still while it tastes
		local busy = plan.brush or 0
		local f = head
		for i = 1, 3 do
			local name = `Small{s}{i}`
			local b = 0.10 * wander(self.t * 1.3 + i, self.seed + 40 + sg * i) + busy * 0.35 * sin(self.t * 13 + i * 1.1 + sg)
			local x, yy, z = bend(f, b * (i == 3 and 1.6 or 1), 0.3 * b * sg)
			f = { p = at(f, rest[name] - (i == 1 and rest.Head or rest[`Small{s}{i - 1}`])), x = x, y = yy, z = z }
			F[name] = f
		end
		local m = 0.12 * max(0, wander(self.t * 2.1, self.seed + 50 + sg)) + busy * 0.4 * (0.5 + 0.5 * sin(self.t * 11 + sg))
		local mx, my, mz = bend(head, -m * 0.4, m * sg)
		F[`Mouth{s}`] = { p = at(head, rest[`Mouth{s}`] - rest.Head), x = mx, y = my, z = mz }
	end
	-- 7. legs: the hooks stay where they hold; the knees take up what the body does
	for k, leg in LEGS do
		local ring: Frame = F[RING[leg.ring]]
		for _, s in { "L", "R" } do
			local sg = s == "L" and 1 or -1
			local A, B, C, D = rest[`Leg{s}{k}a`], rest[`Leg{s}{k}b`], rest[`Leg{s}{k}c`], rest[`Leg{s}{k}d`]
			local fp, fa, fo = world.path(self.s + leg.at)
			local fy = norm(cross(fo, fa))
			local hip = at(ring, A - rest[RING[leg.ring]])
			local tap = self.lift * (0.8 + 0.2 * k)
			local hook = fp + fy * sg * (CFG.Timber + 0.30 + 0.9 * tap) + fo * (0.35 + 1.5 * tap)
			local bite = norm(-fo * (1 - 0.5 * tap) - fy * sg * 0.75 + fa * 0.1)
			if plan.loose then
				hook = at(ring, D - rest[RING[leg.ring]] + V(0, -sg * 0.6, 1.6))
				bite = way(ring, V(0.3, -0.6 * sg, 0.7))
			end
			-- three pieces from hip to hook, knees out
			local l1, l2, l3 = len(B - A), len(C - B), len(D - C)
			local far = hook - hip
			local lf = len(far)
			local most = l1 + l2 + l3 - 0.05
			-- a leg that can no longer reach lets go and hangs ready, and takes hold again when it can
			local id = s .. k
			local g = self.foot[id] or 1
			if lf > most * 0.97 then self.free = self.free or {}; self.free[id] = true elseif lf < most * 0.88 and self.free then self.free[id] = nil end
			g += ((self.free and self.free[id] and 0 or 1) - g) * min(1, dt * 14)
			self.foot[id] = g
			if g < 0.999 then
				local hang = at(ring, D - rest[RING[leg.ring]] + V(0.8, sg * 0.5, 0.9))
				hook, bite = mix(hang, hook, g), norm(mix(way(ring, V(0.5, -0.5 * sg, -0.6)), bite, g))
				far = hook - hip
				lf = len(far)
			end
			if lf > most then hook = hip + norm(far) * most end
			local j1 = hip + ring.y * sg * l1 * 0.85 - ring.z * l1 * 0.45
			local j2 = mix(j1, hook, 0.42) + ring.y * sg * 1.2
			for _ = 1, 5 do
				j2 = hook + norm(j2 - hook) * l3
				j1 = j2 + norm(j1 - j2) * l2
				j1 = hip + norm(j1 - hip) * l1
				j2 = j1 + norm(j2 - j1) * l2
			end
			j2 = hook + norm(j2 - hook) * l3
			local X = V(1, 0, 0)
			F[`Leg{s}{k}a`] = carry(hip, norm(B - A), X, norm(j1 - hip), ring.x)
			F[`Leg{s}{k}b`] = carry(j1, norm(C - B), X, norm(j2 - j1), ring.x)
			F[`Leg{s}{k}c`] = carry(j2, norm(D - C), X, norm(hook - j2), ring.x)
			F[`Leg{s}{k}d`] = carry(hook, rig.hook[`{s}{k}`] :: vector, X, bite, ring.x + ring.z * 0.2)
		end
	end
	-- 8. feelers: loose rods, pulled towards their place, dragged by the air
	self.spread += ((plan.spread or 0.2) - self.spread) * min(1, dt * 6)
	for _, s in { "L", "R" } do
		local sg = s == "L" and 1 or -1
		for _, set in { { "Feel", 5 }, { "Brush", 3 } } do
			local kind, many = set[1] :: string, set[2] :: number
			local key = kind .. s
			local nodes = self.feelers[key]
			local root = at(head, rest[`{key}1`] - rest.Head)
			local quiet = plan.calm == 1 and 0.35 or 1
			local sweep = quiet * (0.16 * wander(self.t * 1.9, self.seed + 60 + sg * 3) + 0.10 * sin(self.t * 5.3 + sg * 1.4))
			local up = kind == "Feel" and 0.10 + sweep or (plan.brush or 0) * (0.35 * sin(self.t * 9 + sg)) - 0.15 * (plan.brush or 0) + 0.5 * sweep
			local wide = sg * (kind == "Feel" and self.spread * 0.6 - 0.12 or 0.1 * self.spread)
			local g: Frame = { p = root, x = head.x, y = head.y, z = head.z }
			local fresh = nodes == nil
			if fresh then nodes = {}; self.feelers[key] = nodes end
			local prev, pf = root, g
			for i = 1, many do
				local o0 = (i < many and rest[`{key}{i + 1}`] or rig.tip[key]) - rest[`{key}{i}`]
				local gx, gy, gz = bend(pf, up * (i == 1 and 1 or 0.55), wide * (i == 1 and 1 or 0.35))
				local want = prev + gx * o0.x + gy * o0.y + gz * o0.z
				local nd = nodes[i]
				if not nd then nd = { p = want, v = V(0, 0, 0) }; nodes[i] = nd end
				local stiff = CFG.Feeler * (1.9 - 0.25 * i) * (kind == "Brush" and 3 or 1)
				nd.v += ((want - nd.p) * stiff - nd.v * CFG.FeelerDrag) * dt + speed * (CFG.FeelerDrag * dt * 0.9)
				local p = nd.p + nd.v * dt
				local L = len(o0)
				local wd0, pd = norm(want - prev), norm(p - prev) -- a rod, not a string: it gives a little at every joint and no more
				local c = dot(wd0, pd)
				if c < 0.955 then
					local across = pd - wd0 * c
					if len(across) > 1e-4 then p = prev + (wd0 * 0.955 + norm(across) * 0.2966) * L; nd.v *= 0.8 end
				end
				p = prev + norm(p - prev) * L
				nd.v = (p - nd.p) / dt
				nd.p = p
				local f = carry(prev, norm(o0), V(0, 0, 1), norm(p - prev), gz)
				F[`{key}{i}`] = f
				prev, pf = p, f
			end
		end
	end
	-- 9. breast plates
	for name, c in self.cup do
		local breath = 0.035 + 0.03 * sin(self.t * 1.7 + self.seed)
		c.a, c.v = spring(c.a, c.v, c.want * 1.15 + breath, 13, 0.4, dt)
		if c.a < 0 then c.a, c.v = 0, -c.v * 0.25 end -- they clap shut
		local ring: Frame = F["P" .. string.sub(name, 4)]
		for _, s in { "L", "R" } do
			local b = c.a * (s == "L" and 1 or -1)
			local key = name .. s
			F[key] = { p = at(ring, rest[key] - rest["P" .. string.sub(name, 4)]), x = ring.x, y = around(ring.y, ring.x, b), z = around(ring.z, ring.x, b) }
		end
		F["Lamp" .. string.sub(name, 4)] = { p = at(ring, rest["Lamp" .. string.sub(name, 4)] - rest["P" .. string.sub(name, 4)]), x = ring.x, y = ring.y, z = ring.z }
	end
	-- 10. the lamp it carries: hangs between the claws, then lies in its breast
	local l, r = F.PalmL, F.PalmR
	local grip = (at(l, rig.palm.L.along * 2.35 + rig.palm.L.teeth * 0.7) + at(r, rig.palm.R.along * 2.35 + rig.palm.R.teeth * 0.7)) * 0.5
	F.Grip = { p = grip, x = p2.x, y = p2.y, z = p2.z }
	if self.held == "claws" then
		if not self.off then
			self.lamp = self.home + (grip - self.home) * 0.25 -- still on its hook, it only jerks
		else
			self.lamp = self.lamp + (grip - self.lamp) * min(1, dt * 22)
		end
	elseif self.held == "breast" then
		self.lamp = F.Lamp3.p
	else
		self.lamp = self.home or world.lamp
	end
end

-- the blow: a rod in each claw, one stud thick or so, there only while the claws fly and shut. The server asks each fighter in reach once a step
CFG.Blow = { From = 0.92, To = 1.24, Thick = 0.95, Long = 5.0, Damage = 18, Pause = 2.3 }
function Stalk.blow(self: any): { { a: vector, b: vector, r: number } }?
	local t = self.t - self.since
	local B = CFG.Blow
	if self.mode ~= "strike" or t < B.From or t > B.To then return nil end
	local rods: { { a: vector, b: vector, r: number } } = {}
	for _, s in { "L", "R" } do
		local f: Frame = self.frames["Palm" .. s]
		local d = self.rig.palm[s]
		local side = way(f, d.teeth) * 0.45
		table.insert(rods, { a = f.p + side, b = f.p + way(f, d.along) * B.Long + side, r = B.Thick })
	end
	return rods
end
-- does the blow touch somebody who stands from `foot` to `head`, `r` thick
function Stalk.touches(self: any, foot: vector, head: vector, r: number): boolean
	for _, rod in self:blow() or {} do
		for i = 0, 6 do -- points along the claw against the nearest point of the body
			local p = rod.a + (rod.b - rod.a) * (i / 6)
			local h = head - foot
			local q = foot + h * clamp(dot(p - foot, h) / dot(h, h), 0, 1)
			if len(p - q) < rod.r + r then return true end
		end
	end
	return false
end

function Stalk.pose(self: any, out: { number })
	Live.numbers(self.rig, self.frames, out)
end

return Stalk
]=====] },
	{ "", "SnufferRig", "ModuleScript", [=====[--!strict
-- Purpose: the snuffer at rest: its joints and who hangs on whom. Written by rig.py, do not edit.
local V = vector.create
return {
	names = { "S0", "S1", "S2", "S3", "S4", "S5", "S6", "S7", "S8", "S9", "S10", "S11", "S12", "S13", "S14", "S15", "S16", "S17", "S18", "S19", "S20", "S21", "S22", "S23", "S24", "S25", "S26", "S27", "S28", "S29", "S30", "S31", "S32", "S33", "S34", "S35", "S36", "S37", "S38", "S39", "S40", "S41", "GulL0", "LitL0", "GulR0", "LitR0", "GulL1", "LitL1", "GulR1", "LitR1", "GulL2", "LitL2", "GulR2", "LitR2", "GulL3", "LitL3", "GulR3", "LitR3", "GulL4", "LitL4", "GulR4", "LitR4", "GulL5", "LitL5", "GulR5", "LitR5", "GulL6", "LitL6", "GulR6", "LitR6", "FinT0", "FinT1", "FinT2", "FinT3", "FinT4", "FinT5", "FinT6", "FinT7", "FinT8", "FinT9", "Lobe0a", "Lobe0b", "Lobe1a", "Lobe1b", "Lobe2a", "Lobe2b", "Lobe3a", "Lobe3b", "Lobe4a", "Lobe4b", "Lobe5a", "Lobe5b", "Lobe6a", "Lobe6b", "Lobe7a", "Lobe7b", "Tongue1", "Tongue2", "EyeL", "EyeR", "Lamp" },
	parent = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 38, 43, 38, 45, 36, 47, 36, 49, 35, 51, 35, 53, 34, 55, 34, 57, 33, 59, 33, 61, 31, 63, 31, 65, 30, 67, 30, 69, 3, 7, 11, 15, 19, 23, 27, 31, 35, 39, 42, 81, 42, 83, 42, 85, 42, 87, 42, 89, 42, 91, 42, 93, 42, 95, 42, 97, 42, 42, 0 },
	holes = { 64.40, 62.20, 60.00, 57.80, 55.60, 53.40, 51.20 },
	at = {
		S0 = V(0.0000, 0.0000, 0.0000),
		S1 = V(1.7333, 0.0000, 0.0000),
		S2 = V(3.4667, 0.0000, 0.0000),
		S3 = V(5.2000, 0.0000, 0.0000),
		S4 = V(6.9333, 0.0000, 0.0000),
		S5 = V(8.6667, 0.0000, 0.0000),
		S6 = V(10.4000, 0.0000, 0.0000),
		S7 = V(12.1333, 0.0000, 0.0000),
		S8 = V(13.8667, 0.0000, 0.0000),
		S9 = V(15.6000, 0.0000, 0.0000),
		S10 = V(17.3333, 0.0000, 0.0000),
		S11 = V(19.0667, 0.0000, 0.0000),
		S12 = V(20.8000, 0.0000, 0.0000),
		S13 = V(22.5333, 0.0000, 0.0000),
		S14 = V(24.2667, 0.0000, 0.0000),
		S15 = V(26.0000, 0.0000, 0.0000),
		S16 = V(27.7333, 0.0000, 0.0000),
		S17 = V(29.4667, 0.0000, 0.0000),
		S18 = V(31.2000, 0.0000, 0.0000),
		S19 = V(32.9333, 0.0000, 0.0000),
		S20 = V(34.6667, 0.0000, 0.0000),
		S21 = V(36.4000, 0.0000, 0.0000),
		S22 = V(38.1333, 0.0000, 0.0000),
		S23 = V(39.8667, 0.0000, 0.0000),
		S24 = V(41.6000, 0.0000, 0.0000),
		S25 = V(43.3333, 0.0000, 0.0000),
		S26 = V(45.0667, 0.0000, 0.0000),
		S27 = V(46.8000, 0.0000, 0.0000),
		S28 = V(48.5333, 0.0000, 0.0000),
		S29 = V(50.2667, 0.0000, 0.0000),
		S30 = V(52.0000, 0.0000, 0.0000),
		S31 = V(53.7333, 0.0000, 0.0000),
		S32 = V(55.4667, 0.0000, 0.0000),
		S33 = V(57.2000, 0.0000, 0.0000),
		S34 = V(58.9333, 0.0000, 0.0000),
		S35 = V(60.6667, 0.0000, 0.0000),
		S36 = V(62.4000, 0.0000, 0.0000),
		S37 = V(64.1333, 0.0000, 0.0000),
		S38 = V(65.8667, 0.0000, 0.0000),
		S39 = V(67.6000, 0.0000, 0.0000),
		S40 = V(69.3333, 0.0000, 0.0000),
		S41 = V(71.0667, 0.0000, 0.0000),
		GulL0 = V(64.4000, 0.5000, 0.0000),
		LitL0 = V(64.4000, 0.5000, 0.0000),
		GulR0 = V(64.4000, -0.5000, 0.0000),
		LitR0 = V(64.4000, -0.5000, 0.0000),
		GulL1 = V(62.2000, 0.5000, 0.0000),
		LitL1 = V(62.2000, 0.5000, 0.0000),
		GulR1 = V(62.2000, -0.5000, 0.0000),
		LitR1 = V(62.2000, -0.5000, 0.0000),
		GulL2 = V(60.0000, 0.5000, 0.0000),
		LitL2 = V(60.0000, 0.5000, 0.0000),
		GulR2 = V(60.0000, -0.5000, 0.0000),
		LitR2 = V(60.0000, -0.5000, 0.0000),
		GulL3 = V(57.8000, 0.5000, 0.0000),
		LitL3 = V(57.8000, 0.5000, 0.0000),
		GulR3 = V(57.8000, -0.5000, 0.0000),
		LitR3 = V(57.8000, -0.5000, 0.0000),
		GulL4 = V(55.6000, 0.5000, 0.0000),
		LitL4 = V(55.6000, 0.5000, 0.0000),
		GulR4 = V(55.6000, -0.5000, 0.0000),
		LitR4 = V(55.6000, -0.5000, 0.0000),
		GulL5 = V(53.4000, 0.5000, 0.0000),
		LitL5 = V(53.4000, 0.5000, 0.0000),
		GulR5 = V(53.4000, -0.5000, 0.0000),
		LitR5 = V(53.4000, -0.5000, 0.0000),
		GulL6 = V(51.2000, 0.5000, 0.0000),
		LitL6 = V(51.2000, 0.5000, 0.0000),
		GulR6 = V(51.2000, -0.5000, 0.0000),
		LitR6 = V(51.2000, -0.5000, 0.0000),
		FinT0 = V(5.0000, 0.0000, 1.5752),
		FinT1 = V(11.8000, 0.0000, 2.1232),
		FinT2 = V(18.6000, 0.0000, 2.3388),
		FinT3 = V(25.4000, 0.0000, 2.4921),
		FinT4 = V(32.2000, 0.0000, 2.5778),
		FinT5 = V(39.0000, 0.0000, 2.6280),
		FinT6 = V(45.8000, 0.0000, 2.5603),
		FinT7 = V(52.6000, 0.0000, 2.5245),
		FinT8 = V(59.4000, 0.0000, 2.5432),
		FinT9 = V(66.2000, 0.0000, 3.2583),
		Lobe0a = V(73.2000, 0.0000, 1.3000),
		Lobe0b = V(77.0000, 0.0000, 2.0800),
		Lobe1a = V(73.2000, 0.9192, 0.9192),
		Lobe1b = V(77.0000, 1.4708, 1.4708),
		Lobe2a = V(73.2000, 1.3000, 0.0000),
		Lobe2b = V(77.0000, 2.0800, 0.0000),
		Lobe3a = V(73.2000, 0.9192, -0.9192),
		Lobe3b = V(77.0000, 1.4708, -1.4708),
		Lobe4a = V(73.2000, 0.0000, -1.3000),
		Lobe4b = V(77.0000, 0.0000, -2.0800),
		Lobe5a = V(73.2000, -0.9192, -0.9192),
		Lobe5b = V(77.0000, -1.4708, -1.4708),
		Lobe6a = V(73.2000, -1.3000, 0.0000),
		Lobe6b = V(77.0000, -2.0800, 0.0000),
		Lobe7a = V(73.2000, -0.9192, 0.9192),
		Lobe7b = V(77.0000, -1.4708, 1.4708),
		Tongue1 = V(72.2000, 0.0000, 0.0000),
		Tongue2 = V(73.8000, 0.0000, 0.0000),
		EyeL = V(69.8000, 1.0200, 0.4200),
		EyeR = V(69.8000, -1.0200, 0.4200),
		Lamp = V(76.3000, 0.0000, 0.0000),
	},
}
]=====] },
	{ "", "SnufferMotion", "ModuleScript", [=====[--!strict
--!native
-- Purpose: how the snuffer moves. Nothing is played back. A flat ribbon of a fish: it lies with its side on the timber, wound twice round it; the free neck is a row of weights on springs and turns so that its back is on the outside of the bow. Bell, fin and gullet come after on their own clocks.
-- Dependencies: LivePose, SnufferRig (joints at rest). No instances: the client lays the result on bones, the server runs the same code for the blow.
-- Public: wind(stem, options) -> road; new(rig, road, seed) -> snuffer; :order(name, args); :step(dt, world); :pose(out); :blow(); :touches(foot, head, r); .events, .lamp, .lit (lamps it has swallowed), .glow (1 to 7: how much of each pair of slits shows).
--
-- world = { ship = Frame (the ship's own zero and axes, moving), lamp = vector?, foe = vector? }, studs. The road is laid once in the ship's own axes.
local V, dot, cross, norm, len = vector.create, vector.dot, vector.cross, vector.normalize, vector.magnitude
local sin, cos, clamp, max, min, pi = math.sin, math.cos, math.clamp, math.max, math.min, math.pi
local Live = require(script.Parent.LivePose)
type Frame = Live.Frame
local smooth, mix, wander, around, at, way, spring = Live.smooth, Live.mix, Live.wander, Live.around, Live.at, Live.way, Live.spring

local CFG = {
	Joints = 42, Gap = 72.8 / 42, Neck = 17, -- the last 17 joints are free, the rest lies on the road
	Thick = 0.95, -- half its breadth, where it presses on the timber
	Push = 6.6, Beat = 1.9, -- climbing: studs and seconds a push
	Step = 1 / 90,
	Stiff = { 12, 11.5, 10.8, 10, 9.2, 8.5, 7.9, 7.4, 7.0, 6.7, 6.5, 6.4, 6.3, 6.2, 6.1, 6.0, 6.0 }, Damp = 0.5, -- the neck, from the timber outwards
	Haste = 2.6, -- radians a second a joint of the neck turns at most when it does not strike
	Bell = 11, BellDamp = 0.46, Lobes = 8,
	Fin = 7, FinDamp = 0.32,
	Blow = { From = 1.12, To = 1.6, Thick = 4.0, Damage = 34, Pause = 3.0, Correct = 14, Most = 16 },
}
local LONG = CFG.Joints * CFG.Gap
local NECK = CFG.Neck * CFG.Gap
local FIRST = CFG.Joints - CFG.Neck -- the joint the neck grows from

local Snuffer = {}
Snuffer.__index = Snuffer
Snuffer.CFG = CFG

-- lays the road: out of the water, round the timber, up to where the neck lets go
function Snuffer.wind(stem: { vector }, o: any): any
	local run = { 0 }
	for i = 2, #stem do run[i] = run[i - 1] + len(stem[i] - stem[i - 1]) end
	local function timber(s: number): (vector, vector, vector)
		local i = 1
		while i < #stem - 1 and run[i + 1] < s do i += 1 end
		local k = (s - run[i]) / (run[i + 1] - run[i])
		local a = norm(stem[i + 1] - stem[i])
		local b = i + 2 <= #stem and norm(stem[i + 2] - stem[i + 1]) or a
		a = norm(mix(a, b, clamp(k, 0, 1)))
		return stem[i] + (stem[i + 1] - stem[i]) * k, a, norm(cross(V(0, 1, 0), a))
	end
	local pts, sides = {}, {}
	local r = (o.Radius or 0.85) + CFG.Thick
	local n = 90
	for i = 0, n do
		local u = i / n
		local p, a, out = timber(o.From + (o.To - o.From) * u)
		-- up the free side first; it only winds round above the rail, where no planks are in the way
		local w = o.Start + 0.5 * min(u / o.Rail, 1) + (o.Turns * 2 * pi) * max(0, (u - o.Rail) / (1 - o.Rail)) ^ 1.15
		local d = out * cos(w) + cross(a, out) * sin(w)
		-- below, the coil opens and runs away from the ship into the water
		local wide = r + (o.Open or 14) * (1 - smooth(0, o.Rail, u)) ^ 1.5
		local q = p + d * wide
		local dry = smooth(0.08, 0.46, u) -- it comes up out of the sea, not through the air
		pts[i + 1] = V(q.x, q.y, min(q.z, (o.Deep or -8) + (q.z - (o.Deep or -8)) * dry))
		sides[i + 1] = -d
	end
	-- the part in the water, long enough for the whole animal
	local t = norm(pts[1] - pts[3])
	local away = {}
	local p, d = pts[1], t
	for i = 1, 60 do
		d = norm(d + norm(V(o.Away.x, o.Away.y, o.Away.z)) * 0.07)
		p += d * 1.6
		table.insert(away, 1, p)
	end
	local road: any = { p = {}, side = {}, len = {} }
	for _, q in away do table.insert(road.p, q); table.insert(road.side, sides[1]) end
	for i, q in pts do table.insert(road.p, q); table.insert(road.side, sides[i]) end
	road.len[1] = 0
	for i = 2, #road.p do road.len[i] = road.len[i - 1] + len(road.p[i] - road.p[i - 1]) end
	road.top = road.len[#road.p]
	road.side1 = road.p[#road.p].y >= road.p[#road.p - 1].y and 1 or -1 -- the side of the ship it winds towards
	road.along = {}
	for i = 1, #away do road.along[i] = select(2, timber(o.From)) end
	for i = 0, n do table.insert(road.along, (select(2, timber(o.From + (o.To - o.From) * i / n)))) end
	road.stem = {}
	for i = 1, #stem, 2 do table.insert(road.stem, stem[i]) end
	table.insert(road.stem, stem[#stem])
	road.stop = road.top + NECK -- how far the head goes
	return road
end

-- keeps a point of the neck off the timber: where to, if it is nearer than `r`
local function clear(stem: { vector }, p: vector, r: number, other: vector): vector
	local best, from = 1e9, p
	for i = 1, #stem - 1 do
		local a = stem[i]
		local ab = stem[i + 1] - a
		local q = a + ab * clamp(dot(p - a, ab) / dot(ab, ab), 0, 1)
		local d = len(p - q)
		if d < best then best, from = d, q end
	end
	if best >= r then return p end
	return from + norm((p - from) + other * 0.4) * r
end

local function on(road: any, s: number): (vector, vector, vector)
	local L = road.len
	local a, b = 1, #L
	if s >= L[b] then
		return road.p[b] + norm(road.p[b] - road.p[b - 1]) * (s - L[b]), road.side[b], road.along[b]
	end
	s = max(s, 0)
	while b - a > 1 do
		local m = (a + b) // 2
		if L[m] <= s then a = m else b = m end
	end
	local k = (s - L[a]) / (L[b] - L[a])
	return mix(road.p[a], road.p[b], k), norm(mix(road.side[a], road.side[b], k)), road.along[a]
end

function Snuffer.new(rig: any, road: any, seed: number): any
	local self = setmetatable({
		rig = rig, road = road, seed = seed, t = 0, mode = "still", since = 0, args = {}, events = {}, q = 0, frames = {}, neck = {}, bell = {}, fin = {}, glow = {}, lit = 0, tongue = 0, vtongue = 0, held = nil,
	}, Snuffer) :: any
	for k = 0, CFG.Lobes - 1 do self.bell[k] = { a = -0.05, v = 0, b = -0.06, w = 0 } end
	return self
end

function Snuffer.order(self: any, name: string, args: any)
	self.mode, self.since, self.args, self.from = name, self.t, args or {}, self.q
	self.aim, self.thrown, self.reeled = nil, false, false
end

-- a bow of a given length from p along a to g, arriving along d
local function bow(p: vector, a: vector, g: vector, d: vector, L: number): (vector, vector, vector, vector)
	local far = g - p
	if len(far) > L * 0.965 then g = p + norm(far) * L * 0.965 end
	local lo, hi = 0.02 * L, 2.6 * L
	local function long(h: number): number
		local s, last = 0, p
		for i = 1, 14 do
			local u = i / 14
			local v = 1 - u
			local q = p * v ^ 3 + (p + a * h) * (3 * v * v * u) + (g - d * h) * (3 * v * u * u) + g * u ^ 3
			s += len(q - last)
			last = q
		end
		return s
	end
	for _ = 1, 9 do
		local h = (lo + hi) / 2
		if long(h) < L then lo = h else hi = h end
	end
	return p, p + a * lo, g - d * lo, g
end

local ORDERS: { [string]: (any, number, any, Frame, Frame) -> any } = {}

-- as long as the neck's foot is in the sea, all of it is: the head comes up the timber first, not out of the open water
local function lower(goal: vector, base: Frame, s: Frame): vector
	local low = dot(base.p - s.p, s.z)
	local under = 1 - smooth(-13, -5, low)
	return under > 0 and goal - s.z * under * max(0, dot(goal - s.p, s.z) - min(-5, low + 6)) or goal
end

-- how it carries its neck when it wants nothing: up, over, the bell hanging and turning about
local function carry(self: any, base: Frame, s: Frame, quiet: number): (vector, vector)
	local w, v = wander(self.t * 0.55, self.seed), wander(self.t * 0.43, self.seed + 9)
	local goal = base.p + norm(self.along + s.z * 0.3) * (17 + 1.6 * v) + base.x * 5 + self.outward * 7 + s.y * 5.5 * w * quiet
	return lower(goal, base, s), norm(self.outward * 0.8 - s.z * (0.45 + 0.3 * v) + s.y * 0.7 * w * quiet)
end

function ORDERS.still(self: any, t: number, world: any, base: Frame, s: Frame): any
	local g, d = carry(self, base, world.ship, 1)
	return { goal = g, dir = d, open = -0.05 + 0.03 * sin(self.t * 1.1), ripple = 0.03, look = world.lamp }
end

function ORDERS.climb(self, t, world, base, s)
	-- in pushes: it gathers, shoves half a fathom up, and rests on the timber
	local B = CFG.Beat
	local n = t // B
	local u = t / B - n
	local to = self.args.to or self.road.top + NECK
	local left = to - self.from
	local many = max(1, math.ceil(math.abs(left) / CFG.Push - 0.05))
	local per = left / many
	self.q = self.from + per * min(many, n + smooth(0.12, 0.86, u))
	self.shove = sin(pi * smooth(0.12, 0.86, u))
	if n >= many then
		self.q, self.shove = to, 0
		self:order("still")
		self.events.there = true
	end
	local g, d = carry(self, base, world.ship, 0.8)
	-- the coil turns round the timber under it, the neck does not: it hangs clear on the side away from the ship and sways
	local S: Frame = world.ship
	local w = wander(self.t * 0.5, self.seed)
	local g = lower(base.p + S.x * 13 + S.z * (13 + 2 * sin(pi * u)) + S.y * 3.5 * w, base, S)
	return { goal = g, dir = norm(S.x * 0.8 - S.z * 0.4 + S.y * 0.4 * w), from = norm(base.x * 0.5 + S.x * 0.5 + S.z * 0.35), open = -0.07, ripple = 0.02, look = world.lamp }
end

function ORDERS.take(self, t, world, base, s)
	local lamp: vector = self.home or world.lamp
	self.home = lamp
	local g0, d0 = carry(self, base, world.ship, 0.3)
	-- the lamp hangs from the hook's tip, so it comes from above, a little from the ship's side of the hook
	local d = norm(world.ship.z * -0.93 - self.outward * -0.36)
	-- finds it, hangs over it, waits, and comes down slowly; light under the rim, then none
	local find, down = smooth(0.0, 2.3, t), smooth(3.0, 4.4, t)
	local over = lamp - d * (10.6 - 6.0 * down) + world.ship.y * 0.5 * wander(self.t * 0.8, self.seed) * (1 - down)
	over += self.miss or V(0, 0, 0)
	local plan: any = { goal = mix(g0, over, find), dir = norm(mix(d0, d, find)), open = mix(-0.05, 0.06, smooth(1.4, 2.6, t)), ripple = 0.03, tongue = 1.0 * down, look = lamp, part = down, steady = smooth(2.0, 2.8, t) }
	if t > 4.6 then -- shuts, lobe after lobe
		plan.open, plan.ripple, plan.wave = -0.13, 0, true
		if t > 5.0 and self.held == nil then
			self.held, self.gone = "bell", 0
			self.events.dark = true
		end
	end
	if self.held then
		plan.tongue = 0
		-- two wrenches backward, then the lump goes down its neck past every hole
		plan.part = 1 - smooth(6.3, 6.9, t)
		local pull = 1.2 * smooth(5.35, 5.5, t) * (1 - smooth(5.6, 5.95, t)) + 3.0 * smooth(6.2, 6.4, t)
		local home = smooth(8.6, 10.6, t)
		plan.goal = mix(over - d * pull, g0 + world.ship.z * 4 * sin(pi * home), home)
		plan.dir = norm(mix(d, d0, home))
		plan.snap = (t > 5.3 and t < 5.7) or (t > 6.15 and t < 6.55)
		if t > 6.4 and self.held == "bell" then
			self.held = "neck"
			self.events.off = true
		end
		self.gone = max(self.gone, smooth(6.8, 9.2, t))
		if t > 11.0 then
			self.held, self.home, self.gone = nil, nil, nil
			self.events.done = true
			self:order("still")
		end
	end
	return plan
end

function ORDERS.strike(self, t, world, base, s)
	-- 1.1 s of warning: the neck draws back into an S, the bell gapes and shivers. Then all of the neck goes at once
	local foe: vector = self.aim or world.foe
	if t < 0.78 then foe = world.foe end
	self.aim = foe
	local g0, d0 = carry(self, base, world.ship, 0.2)
	local d = norm(foe - (base.p + world.ship.z * 14))
	local draw, throw, home = smooth(0, 0.7, t), smooth(1.08, 1.28, t), smooth(1.7, 2.8, t)
	-- it rears away from its prey first, the mouth turned on it
	local flat = d - world.ship.z * dot(d, world.ship.z)
	local ready = base.p + world.ship.z * 20 + (len(flat) > 0.05 and norm(flat) * -5 or V(0, 0, 0))
	-- the neck is long and the prey may be near: what the throw falls short, it corrects while it flies
	local head: Frame? = self.frames.S41
	if throw > 0.3 and home == 0 and head then
		local e = foe - (head.p + head.x * (CFG.Gap + 4.2))
		local m = (self.short or V(0, 0, 0)) + e * min(1, self.dt * CFG.Blow.Correct)
		self.short = len(m) > CFG.Blow.Most and norm(m) * CFG.Blow.Most or m
	elseif throw == 0 then
		self.short = nil
	end
	local far = foe - d * 3.6 + (self.short or V(0, 0, 0))
	local plan: any = { goal = mix(mix(g0, ready, draw), far, throw * (1 - home)), dir = norm(mix(d0, d, max(draw, throw) * (1 - home))), look = foe }
	plan.open = mix(-0.05, 0.60, smooth(0.1, 0.7, t)) - 0.75 * smooth(1.24, 1.32, t) + 0.20 * home
	plan.ripple = 0.07 * draw * (1 - throw)
	plan.fast = 5
	plan.rise = t > 1.04 -- what it does not need of its neck goes up in a bow, not sideways into the timber
	plan.snap = t > 1.06 and t < 1.7
	if t > 1.1 and not self.thrown then
		self.thrown = true
		self.events.throw = true
	end
	if t > 2.9 then self:order("still") end
	return plan
end

function ORDERS.hurt(self, t, world, base, s)
	-- it flinches from the wound, bell shut, and coughs up the last lamp
	local g0 = carry(self, base, world.ship, 0.2)
	if not self.reeled then
		self.reeled = true
		self.events.hurt = true
		if self.lit > 0 or self.held then
			self.lit, self.held, self.home, self.gone = max(0, self.lit - 1), nil, nil, nil
			self.events.lost = true
		end
	end
	local k = smooth(0, 0.12, t) * (1 - smooth(0.7, 1.6, t))
	if t > 1.7 then self:order("still") end
	return { goal = g0 + world.ship.z * 4 * k + self.outward * 5 * k, dir = norm(world.ship.z * k + self.outward), open = -0.2 + 0.6 * smooth(0.25, 0.4, t) * (1 - smooth(0.7, 0.9, t)), ripple = 0.1, snap = t < 0.5 }
end

function ORDERS.drop(self, t, world, base, s)
	-- dead: the neck goes down first, then the coil lets go and the sea takes it tail first
	local g0, d0 = carry(self, base, world.ship, 0)
	if not self.reeled then
		self.reeled = true
		self.events.hurt = true
		self.lit, self.held, self.home, self.gone = 0, nil, nil, nil
	end
	local to = self.args.to or 0
	local u = clamp((t - 0.7) / 3.6, 0, 1)
	self.q, self.shove = self.from + (to - self.from) * u * u, 0
	local limp = smooth(0.1, 1.3, t)
	local down = base.p + self.outward * 16 - world.ship.z * 15
	if t > 4.6 then self:order("still") end
	return { goal = mix(g0, down, limp), dir = norm(mix(d0, self.outward * 0.3 - world.ship.z, limp)), open = 0.25 * limp, ripple = 0 }
end

function Snuffer.step(self: any, dt: number, world: any)
	self.events = {}
	local n = max(1, math.ceil(dt / CFG.Step - 1e-6))
	for _ = 1, n do self:tick(dt / n, world) end
end

function Snuffer.tick(self: any, dt: number, world: any)
	local rig, F = self.rig, self.frames
	local rest = rig.at
	local S: Frame = world.ship
	self.t += dt
	self.dt = dt
	local t = self.t - self.since
	local G = CFG.Gap
	local function toWorld(p: vector): vector return S.p + S.x * p.x + S.y * p.y + S.z * p.z end
	local function turn(p: vector): vector return S.x * p.x + S.y * p.y + S.z * p.z end
	-- 1. the body on the road, tail to neck
	local pts: { [number]: vector }, sides: { [number]: vector } = {}, {}
	local shove = self.shove or 0
	for i = 0, FIRST do
		local u = self.q - (LONG - i * G)
		-- the push runs through it: where it passes, the coil swells away from the timber and shortens
		u += 0.9 * shove * sin(i * 0.6 - self.t * 3.3) * 0.5
		local p, side, along = on(self.road, u)
		local free = 1 - smooth(-22, -6, u - self.road.top) -- how much of it hangs in the water
		local wag = free * (0.35 + 2.6 * (1 - i / FIRST)) * sin(self.t * 1.35 + i * 0.35 + self.seed)
		p += side * (wag - 0.10 * sin(self.t * 1.25 - i * 0.33) * (1 - free) - 0.16 * shove * (1 - free))
		pts[i], sides[i] = toWorld(p), turn(side)
		self.along = turn(along)
	end
	local a = norm(pts[FIRST] - pts[FIRST - 1])
	local sd = norm(sides[FIRST] - a * dot(sides[FIRST], a))
	-- +y is its left: which of its sides lies on the timber follows from the way it winds; here the right side
	local y = -sd
	local base: Frame = { p = pts[FIRST], x = a, y = y, z = cross(a, y) }
	local speed = self.basePlace and (base.p - self.basePlace) / dt or V(0, 0, 0)
	self.basePlace = base.p
	local out = -sides[FIRST]
	out = norm(out - S.z * dot(out, S.z))
	self.outward = self.outward and norm(mix(self.outward, out, min(1, dt * 8))) or out
	self.side = self.road.side1
	-- 2. what is asked for, and the bow the neck should lie in
	local plan: any = (ORDERS :: any)[self.mode](self, t, world, base, S)
	local b0, b1, b2, b3 = bow(base.p, plan.rise and norm(base.x * 0.4 + S.z) or plan.from or base.x, plan.goal, plan.dir, NECK)
	local neck = self.neck
	local aside = self.mode == "climb" and V(1, 0, 0) or V(0, self.side, 0)
	local prev, before = base.p, base.x
	pts[FIRST] = base.p
	for k = 1, CFG.Neck do
		local u = k / CFG.Neck
		local v = 1 - u
		local want = b0 * v ^ 3 + b1 * (3 * v * v * u) + b2 * (3 * v * u * u) + b3 * u ^ 3
		want += S.z * 0.10 * sin(self.t * 1.25 - k * 0.33) + S.y * 0.22 * u * wander(self.t * 0.9 - k * 0.13, self.seed + 3)
		local function off(q: vector): vector
			local l = q - S.p
			return toWorld(clear(self.road.stem, V(dot(l, S.x), dot(l, S.y), dot(l, S.z)), k <= 2 and 1.6 or (self.mode == "take" and k >= CFG.Neck - 2) and 0.9 or 2.0, aside))
		end
		want = off(want)
		local n = neck[k]
		if not n then n = { p = want, v = V(0, 0, 0) }; neck[k] = n end
		local w = CFG.Stiff[k] * (plan.snap and (plan.fast or 1.8) or 1 + 0.6 * (plan.steady or 0))
		local damp = plan.snap and 0.75 or mix(CFG.Damp, 0.95, plan.steady or 0) -- over the lamp it holds itself still
		-- weights: they come late, go past, swing back; the ship moves and they stay behind a little
		n.v += ((want - n.p) * (w * w) - (n.v - speed * 0.6) * (2 * damp * w)) * dt
		local p = n.p + n.v * dt
		p = off(p)
		local d = norm(p - prev)
		local c = dot(before, d)
		local low, high = 0.89, 0.456
		if k >= CFG.Neck - 1 then low, high = 0.99, 0.141 end -- the skull does not bend
		if c < low then -- a neck, not a rope: one joint gives a fifth of a right angle or so
			local across = d - before * c
			if len(across) > 1e-4 then d = before * low + norm(across) * high end
		end
		if n.d and not plan.snap then -- where the coil turns under it, the way round the timber can change sides at once: the flesh cannot
			local a = math.acos(clamp(dot(n.d, d), -1, 1))
			local most = CFG.Haste * dt
			if a > most then
				local ax = cross(n.d, d)
				d = around(n.d, len(ax) > 1e-4 and norm(ax) or norm(cross(n.d, S.y) + V(1e-4, 0, 0)), most)
			end
		end
		n.d = d
		p = prev + d * G
		before = d
		n.v = mix(n.v, (p - n.p) / dt, 0.5)
		n.p = p
		pts[FIRST + k] = p
		prev = p
	end
	-- 3. frames along it; the back turns slowly from the coil's to the head's
	-- a flat animal bends easily to its side; at the timber its side lies against the wood, and through the neck it turns until its back is outside the bow
	local plane = cross(base.x, plan.goal - base.p)
	if len(plane) > 3 then
		plane = norm(plane)
		self.plane = self.plane and norm(mix(self.plane, plane, min(1, dt * 2.5)) + V(1e-4, 0, 0)) or plane
	end
	local rows: { Frame } = {}
	local lastY: vector? = nil
	for i = 0, CFG.Joints - 1 do
		local x = norm(pts[i + 1] - pts[i])
		if i > 0 then x = norm(x + norm(pts[i] - pts[i - 1]) * 0.5) end
		local yy
		if i <= FIRST then
			local si = sides[i]
			yy = -norm(si - x * dot(si, x))
		else
			local q = lastY :: vector
			yy = norm(q - x * dot(q, x))
			local w = self.plane
			if w then
				w -= x * dot(w, x)
				if len(w) > 0.2 then
					local a = math.atan2(dot(cross(yy, w), x), dot(yy, w))
					yy = around(yy, x, clamp(a, -0.21, 0.21)) -- never more than 12 degrees a joint
				end
			end
		end
		lastY = yy
		local f = { p = pts[i], x = x, y = yy, z = cross(x, yy) }
		rows[i] = f
		F["S" .. i] = f
	end
	local head = rows[CFG.Joints - 1]
	local tip = pts[CFG.Joints]
	-- it feels the warmth of the flame and corrects itself while it comes on
	if self.mode == "take" and not self.held and self.home and t > 2.2 then
		local e = self.home - tip
		e -= head.x * mix(dot(e, head.x), 4.2, smooth(3.4, 4.2, t))
		local m = (self.miss or V(0, 0, 0)) + e * min(1, dt * 1.3)
		self.miss = len(m) > 5 and norm(m) * 5 or m
	elseif self.mode ~= "take" then
		self.miss = nil
	end
	do
		local st = self.road.stem
		local to = toWorld(st[max(1, #st - 5)]) - (tip + head.x * 3)
		to -= head.x * dot(to, head.x)
		self.hook = len(to) > 0.3 and norm(to) or nil
	end
	-- 4. the bell: every lobe on a spring, each a little after its neighbour
	local quick = (plan.snap or plan.fast) and 2.2 or 1
	local mean = 0
	for k = 0, CFG.Lobes - 1 do
		local l = self.bell[k]
		local ang = 2 * pi * k / CFG.Lobes
		local want = plan.open + 0.045 * sin(self.t * 1.7 + k * 0.8) + (plan.ripple or 0) * sin(self.t * (plan.fast and 19 or 7.5) - k * 1.6)
		if plan.wave then want += 0.26 * (1 - smooth(4.6 + k * 0.05, 4.8 + k * 0.05, t)) end
		if plan.part and plan.part > 0 and self.hook then
			want += 0.42 * plan.part * smooth(0.1, 0.95, dot(head.y * sin(ang) + head.z * cos(ang), self.hook)) -- the rim climbs over the timber it hangs from
		end
		-- the bell hangs: its lower lobes sag, and it opens like a skirt when it is thrown about
		l.a, l.v = spring(l.a, l.v, want, CFG.Bell * quick, CFG.BellDamp, dt)
		l.b, l.w = spring(l.b, l.w, want * 1.25 + (want - l.a) * 1.5, CFG.Bell * 0.8 * quick, CFG.BellDamp * 0.9, dt)
		local r = head.y * sin(ang) + head.z * cos(ang)
		local ra, rb = rest[`Lobe{k}a`], rest[`Lobe{k}b`]
		local axis = cross(head.x, r)
		local f: Frame = { p = at(head, ra - rest.S41), x = around(head.x, axis, l.a), y = around(head.y, axis, l.a), z = around(head.z, axis, l.a) }
		F[`Lobe{k}a`] = f
		F[`Lobe{k}b`] = { p = at(f, rb - ra), x = around(f.x, axis, l.b), y = around(f.y, axis, l.b), z = around(f.z, axis, l.b) }
		mean += l.a / CFG.Lobes
	end
	self.gape = mean
	self.tongue, self.vtongue = spring(self.tongue, self.vtongue, (plan.tongue or 0) * (1 + 0.25 * sin(self.t * 9)), 9, 0.5, dt)
	for i = 1, 2 do
		local r = rest["Tongue" .. i]
		F["Tongue" .. i] = { p = at(head, r - rest.S41 + V(self.tongue * 0.5 * i, 0, 0)), x = head.x, y = head.y, z = head.z }
	end
	-- 5. eyes: small clouded balls that turn to the light
	for _, s in { "L", "R" } do
		local r = rest["Eye" .. s]
		local p = at(head, r - rest.S41)
		local f: Frame = { p = p, x = head.x, y = head.y, z = head.z }
		if plan.look then
			local o = way(head, norm(V(0.12, s == "L" and 1 or -1, 0.16)))
			local d = norm(plan.look - p)
			local ax = cross(o, d)
			local l = len(ax)
			if l > 1e-3 then
				local q = min(0.40, math.asin(min(1, l)))
				ax /= l
				f.x, f.y, f.z = around(f.x, ax, q), around(f.y, ax, q), around(f.z, ax, q)
			end
		end
		F["Eye" .. s] = f
	end
	-- 6. the lump in its neck: where the lamp passes the sides give way
	local where: any = nil
	if self.held and self.gone then where = LONG + 3.5 - self.gone * (LONG + 3.5 - rig.holes[#rig.holes]) end
	if self.held == "neck" and self.gone > 0.98 and not self.counted then
		self.counted = true
		self.lit += 1
		self.events.lit = true
	elseif not self.held then
		self.counted = false
	end
	for k, x in rig.holes do
		local i = min(CFG.Joints - 1, x // G)
		local f = rows[i]
		local lump = where and 0.62 * math.exp(-((x - where) / 1.7) ^ 2) or 0
		local breath = 0.05 * sin(self.t * 1.25 - k * 0.45)
		-- a pair of slits lights up when a lamp has come down to it; dark, its light lies under the skin
		local shine = (self.lit > 0 or (self.held == "neck" and where and where < x + 1.2)) and 1 or 0
		self.glow[k] = (self.glow[k] or 0) + (shine - (self.glow[k] or 0)) * min(1, dt * 9)
		local sunk = -0.42 * (1 - self.glow[k])
		for _, s in { "L", "R" } do
			local name = `Gul{s}{k - 1}`
			local side = s == "L" and 1 or -1
			F[name] = { p = at(f, rest[name] - rest["S" .. i]) + f.y * (side * (lump + breath)), x = f.x, y = f.y, z = f.z }
			F[`Lit{s}{k - 1}`] = { p = F[name].p + f.y * (side * sunk), x = f.x, y = f.y, z = f.z }
		end
	end
	if where then
		local i = clamp(where // G, 0, CFG.Joints - 1)
		self.lamp = self.held == "bell" and self.home or at(rows[i], V(where - i * G, 0, 0))
	else
		self.lamp = self.home or world.lamp
	end
	-- 7. the fin: cloth that comes after the body, with a slow wave of its own
	for _, s in { "T" } do
		for k = 0, 9 do
			local name = `Fin{s}{k}`
			local r = rest[name]
			local i = min(CFG.Joints - 1, r.x // G)
			local f = rows[i]
			local l = self.fin[name]
			if not l then l = { a = 0, v = 0, p = f.p }; self.fin[name] = l end
			local move = (f.p - l.p) / dt
			l.p = f.p
			local sg = s == "T" and 1 or -1
			local drag = clamp(dot(move, f.y) * 0.075, -0.8, 0.8) * sg
			-- on the timber the side that touches it has no room
			local want = drag + 0.20 * sin(self.t * 1.6 - k * 0.9 + sg) + (i < FIRST and i > FIRST - 17 and 0.75 or 0)
			l.a, l.v = spring(l.a, l.v, want, CFG.Fin, CFG.FinDamp, dt)
			F[name] = { p = at(f, r - rest["S" .. i]), x = f.x, y = around(f.y, f.x, l.a), z = around(f.z, f.x, l.a) }
		end
	end
	F.Lamp = { p = self.lamp or tip, x = S.x, y = S.y, z = S.z }
end

-- the blow: one ball in the mouth of the bell, on its way from where it was to where it is
function Snuffer.blow(self: any): { a: vector, b: vector, r: number }?
	local t = self.t - self.since
	local B = CFG.Blow
	if self.mode ~= "strike" or t < B.From or t > B.To then
		self.mouth = nil
		return nil
	end
	local h: Frame = self.frames.S41
	local now = h.p + h.x * (CFG.Gap + 4.2)
	local was = self.mouth or now
	self.mouth = now
	return { a = was, b = now, r = B.Thick }
end
-- call once a step: does it have somebody who stands from `foot` to `head`, `r` thick
function Snuffer.touches(self: any, foot: vector, head: vector, r: number): boolean
	local ball = self:blow()
	if not ball then return false end
	for i = 0, 4 do
		local p = ball.a + (ball.b - ball.a) * (i / 4)
		local h = head - foot
		local q = foot + h * clamp(dot(p - foot, h) / dot(h, h), 0, 1)
		if len(p - q) < ball.r + r then return true end
	end
	return false
end

function Snuffer.pose(self: any, out: { number })
	Live.numbers(self.rig, self.frames, out)
end

return Snuffer
]=====] },
	{ "", "LampThiefData", "ModuleScript", [=====[--!strict
-- Purpose: every number of the two lamp thieves of the sea under the continent: visits, patience, health, blows, loot, lights, sounds, distances.
-- Dependencies: none. (How they move and where a blow lands is in StalkMotion and SnufferMotion, where they climb in LampThiefRoad.)
-- Public: Kinds[kind], Order, Visits, Lamp, View, Sounds.

export type Kind = {
	name: string, desc: string,
	health: number, damage: number, poise: number, knockback: number, heavy: boolean,
	from: number, to: number, armor: boolean, -- seconds of its strike in which it can wound (the same as CFG.Blow of its movement); armor: light blows do not stop it
	reach: number, -- studs from its middle within which it strikes
	watch: { number }, patience: { number }, near: number, -- seconds it plays a spar first; and at most, when somebody stands within `near` studs of the after end of the deck
	linger: { number }, -- seconds it stays with the lamp in its body: the time to get the lamp back
	temper: number, blows: number, -- chance that it strikes somebody who only stands too near; how often it strikes before it leaves
	pause: number, -- seconds at least between two blows
	loot: { { id: string, least: number, most: number } },
	below: number, -- studs of road it starts under the water
	turns: boolean?, -- needs a post it can wind itself round
}

local Data = {}

Data.Kinds = {
	Stalk = {
		name = "Stalk", desc = "Holds still among the spars until nobody looks. Then the lamp is gone.",
		health = 90, damage = 18, poise = 25, knockback = 14, heavy = false,
		from = 0.92, to = 1.24, armor = false,
		reach = 26,
		watch = { 14, 40 }, patience = { 70, 110 }, near = 9,
		linger = { 22, 34 },
		temper = 0, blows = 2, pause = 2.3,
		loot = { { id = "WhaleOil", least = 1, most = 2 } }, -- the other ship's lamp in its breast still has oil
		below = 47,
	},
	Snuffer = {
		name = "Snuffer", desc = "Winds itself round the stern post. Its mouth is as wide as a lantern, and it goes dark along its whole neck when it is hurt.",
		health = 320, damage = 34, poise = 55, knockback = 34, heavy = true,
		from = 1.12, to = 1.6, armor = true,
		reach = 29,
		watch = { 8, 16 }, patience = { 24, 40 }, near = 8,
		linger = { 30, 45 },
		temper = 0.6, blows = 4, pause = 3.0,
		loot = { { id = "WhaleOil", least = 3, most = 5 }, { id = "WhaleSinew", least = 1, most = 2 } },
		below = 90, turns = true,
	},
} :: { [string]: Kind }
Data.Order = { "Stalk", "Snuffer" }

-- Who gets a visit: a ship in the sea under the continent whose lamp burns, with somebody aboard. Never two thieves on one ship: there is one lamp to take.
Data.Visits = {
	Every = 5, -- seconds between two looks round
	Mean = 420, -- seconds a lit ship sails on average until the next visit
	Quiet = 150, -- seconds after a visit without another
	Snuffer = 0.12, -- share of the visits that is a snuffer's, on ships it can climb
	SnufferQuiet = 1500, -- seconds a ship has peace from snuffers after one
	Most = 6, -- alive on the server at once
	Deep = -1500, -- a ship lower than this is under the continent
}

Data.Lamp = {
	Dark = 150, -- seconds until the crew has rigged a new lamp when the thief got away with hers
}

Data.View = {
	Near = 120, Mid = 260, Far = 700, -- studs from the eye: the lighter pieces take over; beyond Far nothing is drawn
	Hz = { Near = { [0] = 30, [1] = 40, [2] = 240, [3] = 240 }, Mid = 30, Far = 12 }, -- poses a second (Near: by quality level); beyond Far it is not worked out at all
	Slack = 0.1,
	Light = { [0] = 0, [1] = 0.7, [2] = 1, [3] = 1 }, -- share of the lamps' light by quality level; the glowing plates and slits always show
}

-- The stolen lamp inside it. Amber, as every lamp of whale oil.
Data.Glow = {
	Color = { 255, 190, 120 }, Core = { 255, 120, 40 }, Ball = 0.9, -- Ball: the flame while the claws carry it, studs
	Stolen = { Range = 16, Brightness = 1.6 }, -- the lamp just taken
	Ember = { Range = 7, Brightness = 0.5 }, -- the old one in the stalk's lower sac
}

-- Studio's own sounds, played low and slow until the game has its own. Id = "" is silence.
Data.Sounds = {
	Far = 110,
	Stalk = {
		grip = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.35, Speed = 0.45 }, -- hooks on wood: the only warning
		taken = { Id = "rbxasset://sounds/snap.mp3", Volume = 0.5, Speed = 0.6 },
		off = { Id = "rbxasset://sounds/unsheath.wav", Volume = 0.45, Speed = 0.5 },
		stowed = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.5, Speed = 0.3 },
		throw = { Id = "rbxasset://sounds/swordlunge.wav", Volume = 0.6, Speed = 0.7 },
		hurt = { Id = "rbxasset://sounds/snap.mp3", Volume = 0.6, Speed = 0.9 },
		splash = { Id = "rbxasset://sounds/impact_water.mp3", Volume = 0.6, Speed = 0.9 },
	},
	Snuffer = {
		grip = { Id = "rbxasset://sounds/action_swim.mp3", Volume = 0.3, Speed = 0.4 }, -- wet skin round the post
		dark = { Id = "rbxasset://sounds/bass.wav", Volume = 0.45, Speed = 0.5 },
		off = { Id = "rbxasset://sounds/unsheath.wav", Volume = 0.5, Speed = 0.35 },
		warn = { Id = "rbxasset://sounds/bass.wav", Volume = 0.5, Speed = 0.35 }, -- it gapes: the blow comes in a second
		throw = { Id = "rbxasset://sounds/swordlunge.wav", Volume = 0.8, Speed = 0.45 },
		hurt = { Id = "rbxasset://sounds/action_swim.mp3", Volume = 0.6, Speed = 0.55 },
		splash = { Id = "rbxasset://sounds/impact_water.mp3", Volume = 0.9, Speed = 0.6 },
	},
} :: { [string]: any }

return Data
]=====] },
	{ "", "LampThiefRoad", "ModuleScript", [=====[--!strict
-- Purpose: where a lamp thief climbs: the timber of each ship from under the water up to her stern lamp, and the ship's frame. Pure numbers, the same on server and client.
-- Dependencies: LivePose. No instances.
-- Public: Lines[hull], use(ShipConfig) once at the start, of(hull) -> road?, frame(x, y, z, yaw, pitch, roll) -> Frame, path(road, frame) -> world.path, coil(road, SnufferMotion.wind) -> the snuffer's road or nil, lamp(road, frame), at(frame, v), toGame(v) -> x, y, z, fromGame(x, y, z) -> vector, water / into / back (the ship's own water, see there).
--
-- Axes in here, for ships and for the world alike: (z, x, y) of the game, so x runs aft, y to starboard, z up. It is a turn, no mirror.
local V, norm, len, cross = vector.create, vector.normalize, vector.magnitude, vector.cross
local Live = require(script.Parent.LivePose)
type Frame = Live.Frame
export type Line = { deck: number, x: number, lamp: vector, stern: { { number } }, stalk: number, post: { { number } }?, turns: number? }
export type Road = { hull: string, stem: { vector }, run: { number }, out: { vector }, lamp: vector, last: number, foot: number, seat: number, line: Line, coil: any? }

local Road = {}

-- Measured on the ships' meshes (tools: tests/hulls.py). stern: { height over the waterline, how far aft } of the outermost wood at the lamp's side of the ship,
-- the last point is where claws can hold no higher. stalk: how high its hind hooks sit when it takes the lamp.
-- deck: how far aft people can walk (ShipDeck). turns: only ships the snuffer can wind itself round have it; post: the stern and the lamp's own post, seen from the lamp { aft, up }.
Road.Lines = {
	StormCutter = { deck = 36, x = 0, lamp = V(39.2, 0, 13.2), stern = { { -4, 35 }, { 1, 40.3 }, { 8, 42.3 } }, stalk = -5 },
	Lifter = { deck = 36, x = 16.2, lamp = V(35.1, 16.2, 16.7), stern = { { -4, 40 }, { 1, 43 }, { 8, 44.3 } }, stalk = -3 },
	Cog = { deck = 45, x = 3, lamp = V(46.2, 3, 34.8), stern = { { -4, 46 }, { 8, 47 }, { 38, 47 } }, stalk = 11 },
	Longship = { deck = 40, x = 0, lamp = V(51.6, 0, 20.3), stern = {}, stalk = 0, turns = 2 },
	WhiteOak = { deck = 62, x = -8.3, lamp = V(67.6, -8.3, 33), stern = { { -4, 53 }, { 1, 59 }, { 6, 65 }, { 14, 68 }, { 24, 70 } }, stalk = 8 },
	Ironside = { deck = 74, x = -9.6, lamp = V(78.7, -9.6, 35.9), stern = { { -4, 69 }, { 1, 75 }, { 14, 78 }, { 24, 82 } }, stalk = 10 },
	Jaeger = { deck = 82, x = 0, lamp = V(104, 0, 41.1), stern = { { -4, 88 }, { 8, 90 }, { 26, 90 } }, stalk = 18, turns = 1.83,
		post = { { -16, -45 }, { -14, -33 }, { -14, -17 }, { -9.1, -7 }, { -8.2, 0 }, { -6.5, 3.5 }, { -3, 6 }, { 0, 6.4 } } },
	Coaster = { deck = 20, x = 2.6, lamp = V(20, 2.6, 8.9), stern = { { -3, 20 }, { 1, 23 }, { 6.5, 25.5 } }, stalk = -8 },
	BellTender = { deck = 20, x = 7.8, lamp = V(18.9, 7.8, 9.3), stern = { { -3, 22 }, { 1, 24 }, { 6, 23.5 } }, stalk = -7 },
} :: { [string]: Line }

-- The same for the smaller hulls some places still have (plain boxes until the fleet's meshes are in): a flat transom, and a post for the lantern where ShipConfig.LampPosts
-- gives one: { aft, up } seen from the lamp.
local SMALL = {
	Coaster = { deck = 11, x = 0, stern = { { -3, 13 }, { 1, 13 }, { 2.6, 13 } }, stalk = -11 },
	Longship = { deck = 28.6, x = 0, stern = {}, stalk = -9, turns = 2.1 },
	WhiteOak = { deck = 34, x = 0, stern = { { -4, 41 }, { 8, 41 }, { 16, 41 } }, stalk = 1 },
	Jaeger = { deck = 46, x = 0, stern = {}, stalk = 7, turns = 2 },
} :: { [string]: any }

function Road.use(config: any)
	for hull, small in SMALL do
		local l = (config.Lamps[hull] or {}).stern
		if l and len(V(l.z, l.x, l.y) - Road.Lines[hull].lamp) > 6 then
			local post = (config.LampPosts or {})[hull]
			Road.Lines[hull] = { deck = small.deck, x = small.x, lamp = V(l.z, l.x, l.y), stern = small.stern, stalk = small.stalk, post = small.turns and post, turns = post and small.turns or nil }
		end
	end
end

local BELOW = 60 -- studs of road under the water: straight down, nobody sees it there
local HALF = 0.75 -- half the thickness of what the hooks close round

-- the longship's crook, laid out as the animals were made on it (lamp at its own zero)
local CROOK = { { -4.4, -26.6 }, { 2.2, -17.6 }, { 6.2, -9.6 }, { 7.2, -2.6 }, { 5.4, 2.8 }, { 2.0, 4.2 }, { 0, 2.6 } }

local function round(points: { vector }, many: number): { vector } -- a smooth line through the points, evenly spaced
	local fine = {}
	for i = 1, #points - 1 do
		local a, b, c, d = points[math.max(1, i - 1)], points[i], points[i + 1], points[math.min(#points, i + 2)]
		for k = 0, 11 do
			local t = k / 12
			table.insert(fine, b + (c - a) * 0.5 * t + (a * 2 - b * 5 + c * 4 - d) * 0.5 * t * t + (b * 3 - a - c * 3 + d) * 0.5 * t ^ 3)
		end
	end
	table.insert(fine, points[#points])
	local run = { 0 }
	for i = 2, #fine do run[i] = run[i - 1] + len(fine[i] - fine[i - 1]) end
	local out, k = {}, 1
	for i = 0, many do
		local s = run[#run] * i / many
		while k < #fine - 1 and run[k + 1] < s do k += 1 end
		table.insert(out, fine[k] + (fine[k + 1] - fine[k]) * ((s - run[k]) / math.max(1e-6, run[k + 1] - run[k])))
	end
	return out
end

Road.round = round

local LONG = { Back = 4, Coil = 24, Rail = 0.55, Open = 11, Deep = -8, Away = { x = 0.8, y = -1, z = -0.6 } } -- how the snuffer lies: SnufferMotion.wind
local START = { Longship = -6.78 } :: { [string]: number } -- radians round the timber at which it leaves the water; the others: straight aft
-- The snuffer's road round a ship's lamp post, or nil where there is no room for it. wind = SnufferMotion.wind (the server and the client have it loaded anyway).
function Road.coil(road: Road, wind: (stem: { vector }, options: any) -> any): any
	local line = road.line
	if not line.turns then return nil end
	if not road.coil then
		local raw = {}
		for _, q in line.post or CROOK do table.insert(raw, line.lamp + V(q[1], 0, q[2])) end
		if not line.post then table.insert(raw, 1, raw[1] + V(-6.6, 0, -9)) end
		local stem = round(raw, 49)
		local all = 0
		for i = 2, #stem do all += len(stem[i] - stem[i - 1]) end
		local to = all - LONG.Back
		road.coil = wind(stem, { From = to - LONG.Coil, To = to, Turns = line.turns, Start = START[road.hull] or -0.5, Rail = LONG.Rail, Open = LONG.Open, Deep = LONG.Deep, Away = LONG.Away })
	end
	return road.coil
end

local made: { [string]: Road } = {}
function Road.of(hull: string): Road?
	if made[hull] then return made[hull] end
	local line = Road.Lines[hull]
	if not line then return nil end
	local raw = {}
	if #line.stern == 0 then
		for _, q in line.post or CROOK do table.insert(raw, line.lamp + V(q[1], 0, q[2])) end
	else
		for _, q in line.stern do table.insert(raw, V(q[2] - HALF, line.x, q[1])) end
	end
	local stem = round(raw, 40)
	for i = 1, 6 do table.insert(stem, 1, stem[1] + V(0, 0, -BELOW / 6)) end
	local run, out = { 0 }, {}
	for i = 2, #stem do run[i] = run[i - 1] + len(stem[i] - stem[i - 1]) end
	for i = 1, #stem do
		local a = norm(stem[math.min(#stem, i + 1)] - stem[math.max(1, i - 1)])
		out[i] = norm(V(a.z, 0, -a.x)) -- away from the ship
	end
	local foot, seat = 0, 0
	for i = 1, #stem do
		if stem[i].z < 0 then foot = run[i] end
		if stem[i].z < line.stalk then seat = run[i] end
	end
	local road: Road = { hull = hull, stem = stem, run = run, out = out, lamp = line.lamp, last = run[#run], foot = foot, seat = seat, line = line }
	made[hull] = road
	return road
end

function Road.fromGame(x: number, y: number, z: number): vector
	return V(z, x, y)
end
function Road.toGame(v: vector): (number, number, number)
	return v.y, v.z, v.x
end

-- the ship's zero and axes, out of the numbers of ShipService.pose or ShipClient's pose (the same turns as ShipSim.toWorld)
function Road.frame(x: number, y: number, z: number, yaw: number, pitch: number, roll: number): Frame
	local cr, sr, cp, sp, cy, sy = math.cos(roll), math.sin(roll), math.cos(pitch), math.sin(pitch), math.cos(yaw), math.sin(yaw)
	local function turn(px: number, py: number, pz: number): vector
		local x1, y1 = px * cr - py * sr, px * sr + py * cr
		local y2, z2 = y1 * cp - pz * sp, y1 * sp + pz * cp
		return V(-x1 * sy + z2 * cy, x1 * cy + z2 * sy, y2)
	end
	return { p = V(z, x, y), x = turn(0, 0, 1), y = turn(1, 0, 0), z = turn(0, 1, 0) }
end

-- The animals live in the ship's own water: it goes and turns with her, but not with the waves. In the world's axes a sailing ship would run away from their
-- springs, and thousands of studs from zero small numbers are lost. water(x, z, yaw): where that is; into(w, game's x, y, z) and back(w, vector) -> game's x, y, z.
export type Water = { x: number, z: number, c: number, s: number }
function Road.water(x: number, z: number, yaw: number): Water
	return { x = x, z = z, c = math.cos(yaw), s = math.sin(yaw) }
end
function Road.into(w: Water, x: number, y: number, z: number): vector
	local dx, dz = x - w.x, z - w.z
	return V(dx * w.s + dz * w.c, dx * w.c - dz * w.s, y)
end
function Road.back(w: Water, v: vector): (number, number, number)
	return w.x + v.y * w.c + v.x * w.s, v.z, w.z - v.y * w.s + v.x * w.c
end

local function way(f: Frame, v: vector): vector
	return f.x * v.x + f.y * v.y + f.z * v.z
end
function Road.at(f: Frame, v: vector): vector
	return f.p + way(f, v)
end
function Road.lamp(road: Road, f: Frame): vector
	return Road.at(f, road.lamp)
end

-- the timber as the stalk asks for it: a point s studs along, the way it climbs, and the side it sits on
function Road.path(road: Road, f: Frame): (s: number) -> (vector, vector, vector)
	local stem, run, out = road.stem, road.run, road.out
	return function(s: number)
		local a, b = 1, #run
		while b - a > 1 do
			local m = (a + b) // 2
			if run[m] <= s then a = m else b = m end
		end
		local k = (s - run[a]) / (run[b] - run[a])
		local u = math.clamp(k, 0, 1)
		local o = norm(out[a] + (out[b] - out[a]) * u)
		return Road.at(f, stem[a] + (stem[b] - stem[a]) * k), way(f, norm(cross(V(0, 1, 0), o)) * -1), way(f, o)
	end
end

return Road
]=====] },
	{ "", "LampThiefMind", "ModuleScript", [=====[--!strict
-- Purpose: what a lamp thief wants, from the water up the post, to the lamp and back. The server's; it drives the same movement code that the clients show.
-- Dependencies: LampThiefData, LampThiefRoad, StalkMotion, SnufferMotion and their rigs. No instances: it can be tried outside Studio.
-- Public: new(kind, hull, seed) -> mind?; :step(dt, senses) -> events; :struck(dead), :parried(), :hurry(), :strike(foeId); :blowsUntil(frame), :touch(f0, f1, foot, head, r) -> frame?; :bodies() ; .phase, .holds, .sim.
--
-- senses = { ship = Frame, lit = boolean, foe = vector?, foeFar = number, foeId = number?, atLamp = boolean, free = boolean, frames = number? } in the ship's own water (LampThiefRoad.into); free: the combat system lets it
-- begin a blow; frames: how far that blow is, in 1/60 s
-- events: order (name, args) = tell the clients; stole, lost, strike, gone.
local Data = require(script.Parent.LampThiefData) :: any
local Road = require(script.Parent.LampThiefRoad)
local Stalk, StalkRig = require(script.Parent.StalkMotion) :: any, require(script.Parent.StalkRig) :: any
local Snuffer, SnufferRig = require(script.Parent.SnufferMotion) :: any, require(script.Parent.SnufferRig) :: any
local dot, len, clamp = vector.dot, vector.magnitude, math.clamp

local FPS = 60
local SAMPLES = 8 -- looks a frame, also between two steps of the body (HITBOX-RULES)

local Mind = {}
Mind.__index = Mind

local function roll(self: any, span: { number }): number
	return span[1] + (span[2] - span[1]) * self.random()
end

-- the body on its road, the same on server and client
function Mind.body(kind: string, road: any, seed: number): any?
	if kind == "Stalk" then
		return Stalk.new(StalkRig, seed)
	end
	local coil = Road.coil(road, Snuffer.wind)
	return coil and Snuffer.new(SnufferRig, coil, seed) or nil
end
-- how far along it stands, and where that is when it takes the lamp
function Mind.place(kind: string, sim: any, to: number?): number
	local key = kind == "Stalk" and "s" or "q"
	if to then sim[key] = to end
	return sim[key]
end
function Mind.seat(kind: string, road: any, sim: any): number
	return if kind == "Stalk" then road.seat else sim.road.stop
end
function Mind.world(kind: string, road: any, ship: any, into: any): any
	into.ship, into.lamp, into.last = ship, Road.lamp(road, ship), road.last
	into.path = kind == "Stalk" and Road.path(road, ship) or nil
	return into
end

function Mind.new(kind: string, hull: string, seed: number, random: (() -> number)?): any?
	local def, road = Data.Kinds[kind], Road.of(hull)
	local sim = def and road and Mind.body(kind, road, seed)
	if not sim then return nil end
	local self = setmetatable({
		kind = kind, def = def, road = road, hull = hull, seed = seed, sim = sim, world = {}, random = random or math.random,
		phase = "arrive", t = 0, since = 0, wait = 0, most = 0, holds = false, blows = 0, struckAt = -99, angry = false, out = {}, trace = {}, clock = 0,
	}, Mind) :: any
	self.start = if kind == "Stalk" then road.foot - def.below else Mind.seat(kind, road, sim) - def.below
	Mind.place(kind, sim, self.start)
	return self
end

local function order(self: any, name: string, args: any?)
	self.sim:order(name, args)
	table.insert(self.out, { "order", name, args })
end
local function enter(self: any, phase: string)
	self.phase, self.since = phase, self.t
	if phase == "arrive" then
		order(self, "climb", { to = Mind.seat(self.kind, self.road, self.sim) })
	elseif phase == "watch" then
		self.wait, self.most = roll(self, self.def.watch), roll(self, self.def.patience)
	elseif phase == "take" then
		order(self, self.kind == "Stalk" and "steal" or "take")
	elseif phase == "linger" then
		self.wait = roll(self, self.def.linger)
	elseif phase == "leave" then
		order(self, "climb", { to = self.start })
	elseif phase == "fall" then
		order(self, "drop", { to = self.start })
	end
end
local function lose(self: any)
	if self.holds then
		self.holds = false
		table.insert(self.out, { "lost" })
	end
end

-- A blow landed on it: it flinches and lets the lamp go. Dead: it falls.
function Mind.struck(self: any, dead: boolean)
	if self.phase == "fall" then return end
	lose(self)
	self.angry = true
	if dead then
		enter(self, "fall")
	elseif self.sim.mode ~= "strike" and self.sim.mode ~= "hurt" and self.sim.mode ~= "climb" then
		order(self, "hurt")
		if self.phase == "take" or self.phase == "linger" then enter(self, "linger") end
	end
end
-- Its blow was turned away: it reels, and lets the lamp go as well.
function Mind.parried(self: any)
	if self.phase == "fall" then return end
	lose(self)
	self.angry = true
	self.trace = {}
	order(self, "hurt")
end
-- For the admin menu: on to the next thing it would do.
function Mind.hurry(self: any): string
	if self.phase == "watch" or self.phase == "linger" then self.wait, self.most = 0, 0 end
	return self.phase
end
-- The combat system has begun its blow: the body follows that clock (blowsUntil).
function Mind.strike(self: any, foeId: number?)
	self.blows += 1
	self.struckAt, self.clock, self.trace = self.t, 0, {}
	order(self, "strike", { foe = foeId })
end

local function move(self: any, dt: number, senses: any)
	local w = Mind.world(self.kind, self.road, senses.ship, self.world)
	w.foe = senses.foe or w.foe or w.lamp
	self.sim:step(dt, w)
	self.t += dt
end

-- Runs the body on until frame `to` of the blow, and keeps where the striking parts were. CombatServer asks for its frames in order, more than once.
function Mind.blowsUntil(self: any, to: number)
	local senses = self.senses
	if not senses then return end
	while self.sim.mode == "strike" and self.clock < to - 1e-4 do
		local step = math.min(1, to - self.clock)
		move(self, step / FPS, senses)
		self.clock += step
		local shapes = self.sim:blow()
		if shapes and shapes.a then shapes = { { a = shapes.b, b = shapes.b, r = shapes.r } } end -- the snuffer: a ball
		table.insert(self.trace, { frame = self.clock, shapes = shapes })
	end
end

local function between(p1: vector, q1: vector, p2: vector, q2: vector): number -- the least distance of two lines
	local d1, d2, r = q1 - p1, q2 - p2, p1 - p2
	local a, e, f = dot(d1, d1), dot(d2, d2), dot(d2, r)
	local s, t = 0, 0
	if a > 1e-8 then
		local c = dot(d1, r)
		if e > 1e-8 then
			local b = dot(d1, d2)
			local n = a * e - b * b
			s = n > 1e-8 and clamp((b * f - c * e) / n, 0, 1) or 0
			t = (b * s + f) / e
			if t < 0 then t, s = 0, clamp(-c / a, 0, 1) elseif t > 1 then t, s = 1, clamp((b - c) / a, 0, 1) end
		else
			s = clamp(-c / a, 0, 1)
		end
	elseif e > 1e-8 then
		t = clamp(f / e, 0, 1)
	end
	return len(p1 + d1 * s - p2 - d2 * t)
end

-- The first frame between f0 and f1 at which a claw or the mouth meets somebody who stands from `foot` to `head`, `r` thick; also on the way between two steps.
function Mind.touch(self: any, f0: number, f1: number, foot: vector, head: vector, r: number): number?
	local before: any = nil
	for _, now in self.trace do
		if now.frame > f1 + 1e-3 then break end
		if now.shapes and now.frame >= f0 - 1e-3 then
			for i = 1, SAMPLES do
				local k = i / SAMPLES
				for n, rod in now.shapes do
					local was = before and before.shapes and before.shapes[n] or rod
					local a, b = was.a + (rod.a - was.a) * k, was.b + (rod.b - was.b) * k
					if between(a, b, foot, head) <= rod.r + r then return clamp(now.frame, f0, f1) end
				end
			end
		end
		before = now
	end
	return nil
end

-- Its body for blades: { a, b, r } in the world
function Mind.bodies(self: any): { { a: vector, b: vector, r: number } }
	local F = self.sim.frames
	local out = {}
	if self.kind == "Stalk" then
		if not F.Head then return out end
		table.insert(out, { a = F.P7.p, b = F.P5.p, r = 1.1 })
		table.insert(out, { a = F.P5.p, b = F.P3.p, r = 1.3 })
		table.insert(out, { a = F.P3.p, b = F.Head.p + F.Head.x * 2.4, r = 1.3 })
		for _, s in { "L", "R" } do
			local f = F["Palm" .. s]
			table.insert(out, { a = F[`Arm{s}2`].p, b = f.p + Road.at({ p = vector.zero, x = f.x, y = f.y, z = f.z }, StalkRig.palm[s].along * 4), r = 0.8 })
		end
	else
		if not F.S41 then return out end
		for _, i in { 12, 17, 22, 27, 32, 36 } do
			table.insert(out, { a = F["S" .. i].p, b = F["S" .. math.min(41, i + 5)].p, r = 1.5 })
		end
		table.insert(out, { a = F.S41.p, b = F.S41.p + F.S41.x * 6, r = 2.6 })
	end
	return out
end
function Mind.middle(self: any): vector -- where its head grows from: distances are measured from here
	local F = self.sim.frames
	local f = self.kind == "Stalk" and F.P3 or F.S26
	return f and f.p or self.world.lamp
end

function Mind.step(self: any, dt: number, senses: any): { any }
	local sim, def = self.sim, self.def
	if self.t == 0 and self.phase == "arrive" then enter(self, "arrive") end
	self.senses = senses
	if sim.mode ~= "strike" then move(self, dt, senses) else self:blowsUntil(senses.frames or self.clock + dt * FPS) end
	local since = self.t - self.since
	local E = sim.events
	local phase = self.phase
	if E.off and self.kind == "Stalk" or E.dark then
		self.holds = true
		table.insert(self.out, { "stole" })
	end
	if E.lost then lose(self) end
	local resting = sim.mode == "still"
	-- strikes: whoever hurt it, or stands in its way
	local wants = senses.foe and senses.foeFar <= def.reach and self.blows < def.blows and self.t - self.struckAt > def.pause + 1.2
	if wants and resting and senses.free and (phase == "watch" or phase == "linger") then
		if not self.angry and senses.atLamp and since > 5 and (self.dared or 0) < self.t then
			self.dared = self.t + 4
			if self.random() < def.temper then self.angry = true end
		end
		if self.angry then
			table.insert(self.out, { "strike" }) -- the service asks the combat system, then calls :strike()
			local out = self.out
			self.out = {}
			return out
		end
	end
	if phase == "arrive" and resting then
		enter(self, "watch")
	elseif phase == "watch" and resting then
		if not senses.lit then
			if since > 6 then enter(self, "leave") end -- a dark ship has nothing for it
		elseif self.blows >= def.blows or self.angry and not senses.foe and since > 12 then
			enter(self, "leave")
		elseif not self.angry and (since > self.wait and not senses.atLamp or since > self.most) then
			enter(self, "take")
		end
	elseif phase == "take" and resting then
		enter(self, self.holds and "linger" or "watch")
	elseif phase == "linger" and resting then
		if since > self.wait or self.blows >= def.blows or not self.holds and not senses.foe then enter(self, "leave") end
	elseif phase == "leave" and resting and self.t - sim.since > 2.5 or phase == "fall" and since > 4.4 or since > 240 then
		if self.phase ~= "gone" then
			self.phase = "gone"
			table.insert(self.out, { "gone", self.holds })
		end
	end
	local out = self.out
	self.out = {}
	return out
end

return Mind
]=====] },
	{ "ServerScriptService", "LampThiefService", "ModuleScript", [=====[--!strict
-- Purpose: the lamp thieves on the server: who gets a visit, the ship's lamp going dark and coming back, their blows and wounds through CombatServer, what they leave.
-- Dependencies: ReplicatedStorage.LampThieves (Data, Road, Mind and the movement code), Below, ShipService, CompanyService (optional: the lamp in the captain's book), CreatureStrikes.add,
--   CombatServer's hooks CombatNPC and CreatureStruck, hooks GiveItem / SpawnLootBag.
-- Public: LampThiefService.start(), .call(kind, shipId, sure?) -> ok, why; .leave(shipId?) -> number; .count(); .stole (signal: shipId, kind), .gaveBack (signal: shipId, kind); ServerStorage.LampThiefAdmin.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Folder = ReplicatedStorage:WaitForChild("LampThieves")
local Data = require(Folder:WaitForChild("LampThiefData")) :: any
local Road = require(Folder:WaitForChild("LampThiefRoad")) :: any
Road.use(require(ReplicatedStorage:WaitForChild("Ships"):WaitForChild("ShipConfig")))
local Mind = require(Folder:WaitForChild("LampThiefMind")) :: any

local FPS = 60
local IDLE = 1 / 20 -- seconds between two steps of a body that does not strike
local BODY = 1 / 12 -- seconds between two reports of where blades can meet it
local FEET = 3 -- a person's middle over the deck

type Thief = {
	id: number, kind: string, ship: any, mind: any, model: Model, root: BasePart, hum: Humanoid,
	owed: number, bodyAt: number, began: number?, health: number, water: any, foe: Player?, over: boolean, killer: Player?, links: { RBXScriptConnection },
}

local Service = {}
local stole, gaveBack = Instance.new("BindableEvent"), Instance.new("BindableEvent")
Service.stole, Service.gaveBack = stole.Event, gaveBack.Event

local thieves: { [number]: Thief } = {} -- by ship id: never two on one ship
local byModel: { [Model]: Thief } = {}
local dark: { [number]: { untilAt: number, held: boolean } } = {} -- ships whose lamp is gone
local quiet: { [number]: number } = {} -- ship id -> no visit before
local calm: { [number]: number } = {} -- the same for snuffers
local ids = 0
local remote: RemoteEvent
local folder: Folder
local ShipService: any, CompanyService: any
local random = Random.new()

local function combat(action: string, ...: any): any
	local hook = ServerStorage:FindFirstChild("CombatNPC") :: BindableFunction?
	return if hook then hook:Invoke(action, ...) else nil
end
local function say(ship: any, title: string, text: string, warn: boolean?)
	if ShipService.muster.say then ShipService.muster.say(ship, title, text, warn) end
end

---------------------------------------------------------------------- the ship's lamp

local function book(ship: any): any
	return CompanyService and ship.owner and CompanyService.state(ship.owner) or nil
end
local function lit(ship: any): boolean
	return (ship.lit or ship.captain) and not dark[ship.id] and true or false
end
-- While the lamp is gone nobody can light it: the flag for the clients, and the captain's book, which the company reads every second.
local function keepDark(now: number)
	for id, d in dark do
		local ship = ShipService.get(id)
		if not ship then
			dark[id] = nil
		elseif not d.held and now >= d.untilAt then
			dark[id] = nil
			say(ship, "A new lamp is rigged", "The hands have made one of what there was. It can be lit again.")
		else
			ship.lit = nil
			local c = book(ship)
			if c and c.lamp then
				c.lamp = false
				CompanyService.push(ship.owner)
				say(ship, "There is no lamp to light", d.held and "The thief on the stern post still has it." or "The hands are rigging a new one.", true)
			end
		end
	end
end
local function take(t: Thief)
	dark[t.ship.id] = { untilAt = math.huge, held = true }
	t.ship.lit = nil
	local c = book(t.ship)
	if c then
		c.lamp = false
		CompanyService.push(t.ship.owner)
	end
	say(t.ship, "The stern lamp is out", "It did not go out by itself. Something on the post has a light in it.", true)
	remote:FireAllClients("has", t.ship.id, true)
	stole:Fire(t.ship.id, t.kind)
end
local function giveBack(t: Thief)
	local ship = t.ship
	if not dark[ship.id] then return end
	dark[ship.id] = nil
	local c = book(ship)
	if c then
		c.lamp = (c.hold.oil or 0) >= 1
		ship.lit = c.lamp and true or nil
		CompanyService.push(ship.owner)
	else
		ship.lit = true
	end
	say(ship, "It let the lamp go", "Somebody hangs it back on its hook, still burning.")
	gaveBack:Fire(ship.id, t.kind)
end

---------------------------------------------------------------------- what it knows

-- Riders are known in the ship's own space, so no lag of the waves is in it.
local function look(t: Thief): any
	local s = t.ship.state
	t.water = Road.water(s.x, s.z, s.yaw)
	local frame = Road.frame(0, s.y, 0, 0, s.pitch, s.roll)
	local best, far, foe, atLamp = nil :: Player?, math.huge, nil, false
	local from = t.mind.sim.frames.S26 or t.mind.sim.frames.P3
	local middle = from and t.mind:middle() or Road.lamp(t.mind.road, frame)
	for _, player in Players:GetPlayers() do
		local id, at = ShipService.riderAt(player)
		local char = player.Character
		if id == t.ship.id and at and char and char:GetAttribute("CombatState") ~= "downed" then
			local p = Road.at(frame, Road.fromGame(at.X, at.Y + FEET, at.Z))
			local d = vector.magnitude(p - middle)
			if d < far then best, far, foe = player, d, p end
			if at.Z > t.mind.road.line.deck - t.mind.def.near then atLamp = true end
		end
	end
	if t.mind.sim.mode ~= "strike" then t.foe = best elseif t.foe ~= best then -- it keeps to the one it began with
		local id, at = nil, nil
		if t.foe and t.foe.Parent then id, at = ShipService.riderAt(t.foe) end
		if id == t.ship.id and at then foe = Road.at(frame, Road.fromGame(at.X, at.Y + FEET, at.Z)) end
	end
	return { ship = frame, lit = lit(t.ship), foe = foe, foeFar = far, atLamp = atLamp, free = combat("state", t.model) == "idle", frames = t.began and (os.clock() - t.began) * FPS or nil }
end

local function show(t: Thief, name: string, args: any?)
	remote:FireAllClients("order", t.ship.id, name, args and args.to, args and t.foe and t.foe.UserId)
end

---------------------------------------------------------------------- its body for blades, and its blows

local function report(t: Thief)
	local s = t.water
	local x, y, z = Road.back(s, t.mind:middle())
	local at = Vector3.new(x, y, z)
	t.root.CFrame = CFrame.new(at)
	local list, size = {}, 0
	for i, b in t.mind:bodies() do
		local from, to = Vector3.new(Road.back(s, b.a)) - at, Vector3.new(Road.back(s, b.b)) - at
		list[i] = { from = from, to = to, radius = b.r }
		size = math.max(size, from.Magnitude, to.Magnitude)
	end
	-- the hook copies what it is given, so a body that moves is told again; the same call as when it was made
	combat("register", t.model, { creature = t.kind, strikes = t.kind, walkSpeed = 0, bodies = list, size = size, weapon = { Creature = true, Reach = t.mind.def.reach + 6 } })
end

local function boxes(t: Thief) -- F2, Tools, "Hitboxes": only for admins who asked for it
	local trace = t.mind.trace
	local now = trace[#trace]
	if not (now and now.shapes) then return end
	local combatRemote = ReplicatedStorage:FindFirstChild("CombatRemote") :: RemoteEvent?
	for _, player in Players:GetPlayers() do
		if combatRemote and player:GetAttribute("HitboxView") and ShipService.riderAt(player) == t.ship.id then
			for _, rod in now.shapes do
				combatRemote:FireClient(player, "Box", t.model, Vector3.new(Road.back(t.water, rod.a)), Vector3.new(Road.back(t.water, rod.b)), rod.r)
			end
		end
	end
end

-- What CombatServer asks of a creature: the numbers of its blow, and whom it touches. The body is run on to the frame that is asked for.
local function strikesOf(kind: string): any
	local def = Data.Kinds[kind]
	local from, to, ends = def.from * FPS, def.to * FPS, def.to * FPS + 30
	local attack = {
		id = "Strike", kind = def.heavy and "heavy" or "light",
		atk = {
			Damage = def.damage, Poise = def.poise, Cost = 0, Knockback = def.knockback, Lift = 0, Windup = def.from, Active = def.to - def.from, Recovery = 0.5,
			HyperArmor = def.armor, Zone = "mid", Kind = def.heavy and "heavy" or "light", Move = "Strike", Anim = { "Strike" }, Range = def.reach, Cone = 0.35,
		},
		move = { id = "Strike", kind = def.heavy and "heavy" or "light", type = "blunt", armor = def.armor, zone = "mid" },
		clip = { len = ends, startup = from, recovery = 30, marks = { HitStart = from, HitEnd = to, Cancel = ends } },
	}
	return {
		start = function(id: string): any
			return if id == "Strike" then attack else nil
		end,
		touch = function(_id: string, f0: number, f1: number, _root: CFrame, q0: Vector3, q1: Vector3, radius: number, _scale: number?, char: Model): number?
			local t = byModel[char]
			if not t or t.over then return nil end
			t.mind:blowsUntil(f1)
			return t.mind:touch(f0, f1, Road.into(t.water, q0.X, q0.Y, q0.Z), Road.into(t.water, q1.X, q1.Y, q1.Z), radius)
		end,
	}
end

---------------------------------------------------------------------- coming and going

local function leaveLoot(t: Thief)
	local items = {}
	for _, l in t.mind.def.loot do
		local n = random:NextInteger(l.least, l.most)
		if n > 0 then items[l.id] = n end
	end
	if t.ship.owner and ShipService.muster.share then
		ShipService.muster.share(t.ship, items) -- everyone on the roll has a part in it
		return
	end
	local who = t.foe -- a ship without a company: whoever stood nearest. A bag on the deck would stay behind when she sails on.
	local char = who and who.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local give = ServerStorage:FindFirstChild("GiveItem") :: BindableFunction?
	if not (who and root and give) then return end
	local over = {}
	for id, n in items do
		local left = give:Invoke(who, id, n) or 0
		if left > 0 then table.insert(over, { id = id, count = left }) end
	end
	local bag = ServerStorage:FindFirstChild("SpawnLootBag") :: BindableFunction?
	if #over > 0 and bag then bag:Invoke(root.Position, over) end
end

local function remove(t: Thief, withLamp: boolean)
	if thieves[t.ship.id] == t then thieves[t.ship.id] = nil end
	byModel[t.model] = nil
	for _, l in t.links do l:Disconnect() end
	t.model:Destroy()
	remote:FireAllClients("gone", t.ship.id)
	local d = dark[t.ship.id]
	if d and d.held then
		if withLamp then
			d.held, d.untilAt = false, os.clock() + Data.Lamp.Dark
			say(t.ship, "It is gone, and the lamp with it", "The hands look for something that will hold a flame. It will take them a while.", true)
		else
			giveBack(t)
		end
	end
	quiet[t.ship.id] = os.clock() + Data.Visits.Quiet
	if t.kind == "Snuffer" then calm[t.ship.id] = os.clock() + Data.Visits.SnufferQuiet end
end

local function describe(t: Thief): (string, number, string, number, any)
	return "came", t.ship.id, t.kind, t.mind.seed, { hull = t.ship.hull, at = Mind.place(t.kind, t.mind.sim), mode = t.mind.sim.mode, to = t.mind.sim.args.to, has = t.mind.holds }
end

function Service.call(kind: string, shipId: number): (boolean, string?)
	local def, ship = Data.Kinds[kind], ShipService.get(shipId)
	if not def or not ship then return false, "No such ship." end
	if thieves[shipId] then return false, "One is on her already." end
	ids += 1
	local mind = Mind.new(kind, ship.hull, ids % 97 + 1, function() return random:NextNumber() end)
	if not mind then return false, Road.of(ship.hull) and "It finds no post on her that it can wind itself round." or "It cannot climb to her lamp." end
	local model = Instance.new("Model")
	model.Name = def.name
	local root = Instance.new("Part")
	root.Name, root.Size, root.Transparency, root.Anchored = "HumanoidRootPart", Vector3.new(3, 3, 3), 1, true
	root.CanCollide, root.CanTouch, root.CanQuery, root.CastShadow = false, false, false, false
	root.CFrame = CFrame.new(ship.state.x, ship.state.y - 20, ship.state.z)
	root.Parent = model
	model.PrimaryPart = root
	local hum = Instance.new("Humanoid")
	hum.MaxHealth, hum.Health, hum.DisplayName, hum.NameDisplayDistance, hum.HealthDisplayDistance = def.health, def.health, def.name, 0, 30 -- no name over it: it plays a spar
	hum.RequiresNeck, hum.BreakJointsOnDeath, hum.EvaluateStateMachine = false, false, false
	hum.Parent = model
	model:SetAttribute("Kind", kind)
	model.Parent = folder
	local t: Thief = { id = ids, kind = kind, ship = ship, mind = mind, model = model, root = root, hum = hum, owed = 0, bodyAt = 0, began = nil, health = def.health, water = Road.water(ship.state.x, ship.state.z, ship.state.yaw), foe = nil, over = false, killer = nil, links = {} }
	if not combat("register", model, { creature = kind, strikes = kind, walkSpeed = 0, bodies = {}, size = 20, weapon = { Creature = true, Reach = def.reach + 6 } }) then
		model:Destroy()
		return false, "The combat system does not answer."
	end
	hum.MaxHealth, hum.Health = def.health, def.health
	table.insert(t.links, hum.HealthChanged:Connect(function(health)
		if health < t.health and not t.over then
			t.over = health <= 0
			t.began = if t.mind.sim.mode == "strike" then t.began else nil
			mind:struck(t.over)
			if t.over then leaveLoot(t) end
		end
		t.health = health
	end))
	thieves[shipId], byModel[model] = t, t
	remote:FireAllClients(describe(t))
	return true, nil
end

function Service.leave(shipId: number?): number
	local n = 0
	for id, t in table.clone(thieves) do
		if shipId == nil or shipId == id then
			remove(t, false)
			n += 1
		end
	end
	return n
end
function Service.count(): number
	local n = 0
	for _ in thieves do n += 1 end
	return n
end

---------------------------------------------------------------------- the clock

local function step(dt: number)
	if next(thieves) == nil then return end
	local now = os.clock()
	for _, t in thieves do
		local ship = t.ship
		if ShipService.get(ship.id) ~= ship or ship.damage.sinkingAt then
			remove(t, false)
			continue
		end
		t.owed += dt
		local striking = t.mind.sim.mode == "strike"
		if not striking then t.began = nil end
		if not striking and t.owed < IDLE then continue end
		local passed = math.min(t.owed, 0.2)
		t.owed = 0
		local senses = look(t)
		if striking and combat("state", t.model) == "stunned" then t.mind:parried() end -- somebody broke its poise
		local gone, withLamp = false, false
		for _, e in t.mind:step(passed, senses) do
			if e[1] == "order" then
				show(t, e[2], e[3])
			elseif e[1] == "stole" then
				take(t)
			elseif e[1] == "lost" then
				remote:FireAllClients("has", ship.id, false)
				giveBack(t)
			elseif e[1] == "strike" then
				combat("attack", t.model, "Strike")
				if combat("state", t.model) == "windup" then
					t.began = os.clock()
					t.mind:strike(t.foe and t.foe.UserId) -- its order goes out with the next step
				end
			elseif e[1] == "gone" then
				gone, withLamp = true, e[2]
			end
		end
		if striking then boxes(t) end
		if gone then
			remove(t, withLamp)
		elseif now - t.bodyAt > BODY then
			t.bodyAt = now
			report(t)
		end
	end
end

local function lookRound()
	local V = Data.Visits
	local now = os.clock()
	local world = ShipService.world()
	if not world then return end -- the ships have not started yet
	keepDark(now)
	if Service.count() >= V.Most then return end
	for id, ship in world.ships do
		local s = ship.state
		if s.y < V.Deep and not thieves[id] and lit(ship) and not ship.captain and not ship.damage.sinkingAt and Road.of(ship.hull) and now > (quiet[id] or 0) then
			local crewed = false
			for _, player in Players:GetPlayers() do
				if ShipService.riderAt(player) == id then crewed = true break end
			end
			if crewed and random:NextNumber() < V.Every / V.Mean then
				local kind = "Stalk"
				if Road.of(ship.hull).line.turns and now > (calm[id] or 0) and random:NextNumber() < V.Snuffer then kind = "Snuffer" end
				Service.call(kind, id)
				if Service.count() >= V.Most then return end
			end
		end
	end
end

-- F2, tab Below: LampThiefAdmin:Invoke("Stalk" | "Snuffer" | "next" | "strike" | "leave", player) -> { ok, msg }
local function admin(what: string, player: Player): any
	local id = ShipService.riderAt(player)
	if not id then return { ok = false, msg = "Stand on a ship first (F2, Ships: Sail)." } end
	local t = thieves[id]
	if Data.Kinds[what] then
		local ok, why = Service.call(what, id)
		if ok and not lit(ShipService.get(id)) then -- for a try the lamp burns
			local ship = ShipService.get(id)
			local c = book(ship)
			dark[id], ship.lit = nil, true
			if c then c.lamp = true end
		end
		return { ok = ok, msg = ok and Data.Kinds[what].name .. " comes up the stern post" or why }
	elseif not t then
		return { ok = false, msg = "Nothing is on this ship." }
	elseif what == "next" then
		return { ok = true, msg = "It goes on from: " .. t.mind:hurry() }
	elseif what == "strike" then
		t.mind.angry, t.mind.blows = true, 0
		return { ok = true, msg = "Come within " .. t.mind.def.reach .. " studs of it" }
	elseif what == "leave" then
		Service.leave(id)
		return { ok = true, msg = "It is gone, the lamp is back" }
	end
	return { ok = false, msg = "Unknown." }
end

function Service.start()
	ShipService = require(ServerScriptService:WaitForChild("ShipService"))
	local company = ServerScriptService:FindFirstChild("CompanyService")
	CompanyService = company and require(company) or nil
	local strikes = require(ServerScriptService:WaitForChild("CreatureStrikes")) :: any
	for _, kind in Data.Order do strikes.add(kind, strikesOf(kind)) end
	remote = Instance.new("RemoteEvent")
	remote.Name, remote.Parent = "LampThiefRemote", ReplicatedStorage
	folder = Instance.new("Folder")
	folder.Name, folder.Parent = "LampThiefBodies", workspace
	local struck = ServerStorage:WaitForChild("CreatureStruck") :: BindableEvent
	struck.Event:Connect(function(model: Model, _target: Model, _attack: string, result: string)
		local t = byModel[model]
		if t and not t.over and result == "parried" then t.mind:parried() end
	end)
	remote.OnServerEvent:Connect(function(player: Player, what: any) -- a client that came later asks once
		if what ~= "list" or player:GetAttribute("LampThiefListed") then return end
		player:SetAttribute("LampThiefListed", true)
		for _, t in thieves do remote:FireClient(player, describe(t)) end
	end)
	local hook = Instance.new("BindableFunction")
	hook.Name, hook.OnInvoke, hook.Parent = "LampThiefAdmin", admin, ServerStorage
	RunService.Heartbeat:Connect(step)
	task.spawn(function()
		while true do
			task.wait(Data.Visits.Every)
			local ok, why = pcall(lookRound)
			if not ok then warn("LampThiefService: " .. tostring(why)) end
		end
	end)
end

return Service
]=====] },
	{ "ServerScriptService", "LampThiefServer", "Script", [=====[--!strict
-- Purpose: starts the lamp thieves. Dependencies: LampThiefService, ShipService (started by its own script). Public: none.
require(game:GetService("ServerScriptService"):WaitForChild("LampThiefService")).start()
]=====] },
	{ "StarterPlayer.StarterPlayerScripts", "LampThiefClient", "LocalScript", [=====[--!strict
-- Purpose: the lamp thieves on this screen: runs the same movement code as the server on the ship as she is drawn here, lays it on the skinned pieces, the stolen light in their bodies, their sounds. Looks only.
-- Dependencies: ReplicatedStorage.LampThieves (Data, Road, Mind and the movement code), .LampThiefMeshes (filed by the installer), .LampThiefRemote (LampThiefService), .Ships.ShipClient. Without the meshes nothing is drawn.
-- Public: none. Nothing runs while no thief is on any ship.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Folder = ReplicatedStorage:WaitForChild("LampThieves")
local Data = require(Folder:WaitForChild("LampThiefData")) :: any
local Road = require(Folder:WaitForChild("LampThiefRoad")) :: any
Road.use(require(ReplicatedStorage:WaitForChild("Ships"):WaitForChild("ShipConfig")))
local Mind = require(Folder:WaitForChild("LampThiefMind")) :: any
local Live = require(Folder:WaitForChild("LivePose")) :: any
local RIGS = { Stalk = require(Folder:WaitForChild("StalkRig")) :: any, Snuffer = require(Folder:WaitForChild("SnufferRig")) :: any }
local ShipClient = require(ReplicatedStorage:WaitForChild("Ships"):WaitForChild("ShipClient")) :: any
local player = Players.LocalPlayer

local V, dot = vector.create, vector.dot
local VIEW, GLOW = Data.View, Data.Glow
local MIDDLE = { Stalk = "P4", Snuffer = "S26" } -- the joint the pieces are hung on: near the middle of the animal, so the engine never thinks it out of view
local SPLASH = { drop = true }

type Frame = { p: vector, x: vector, y: vector, z: vector }
type Bend = { bone: Bone, n: number, turn: CFrame, back: CFrame }
type Piece = { part: MeshPart, seat: CFrame, bends: { Bend }, detail: string, when: string? }
type Thief = {
	ship: number, kind: string, hull: string, seed: number, sim: any, road: any, world: any, has: boolean, foe: number?, place: number,
	pieces: { Piece }, folder: Folder, shown: string, asleep: boolean, owed: number, out: { number }, rel: Frame?, lamp: Light, ember: Light, lampRel: vector?, emberRel: vector?, wet: boolean?, noise: { [string]: Sound },
}
type Light = { part: Part, light: PointLight }

local thieves: { [number]: Thief } = {}
local link: RBXScriptConnection?

---------------------------------------------------------------------- putting it together

-- The 24 ways an importer can have turned a mesh (as LeviathanBody).
local WAYS: { CFrame } = {}
for a = 0, 3 do
	for b = 0, 3 do table.insert(WAYS, CFrame.Angles(0, a * math.pi / 2, 0) * CFrame.Angles(b * math.pi / 2, 0, 0)) end
	for _, c in { 1, -1 } do
		table.insert(WAYS, CFrame.Angles(0, a * math.pi / 2, 0) * CFrame.Angles(0, 0, c * math.pi / 2))
		table.insert(WAYS, CFrame.Angles(0, a * math.pi / 2, 0) * CFrame.Angles(0, 0, c * math.pi / 2) * CFrame.Angles(0, math.pi / 2, 0))
	end
end

-- Seats a piece by its bones: whichever way it was turned, they must lie where the rig says they rest (ahead, left, up -> right, up, back).
local function seat(part: MeshPart, rig: any): (CFrame?, { Bend })
	local bones: { [string]: { bone: Bone, at: CFrame } } = {}
	local function walk(node: Instance, frame: CFrame)
		for _, b in node:GetChildren() do
			if b:IsA("Bone") then
				local at = frame * b.CFrame
				bones[b.Name] = { bone = b, at = at }
				walk(b, at)
			end
		end
	end
	walk(part, CFrame.new())
	if not bones.Root then return nil, {} end
	local root = bones.Root.at.Position
	local best, off = WAYS[1], math.huge
	for _, way in WAYS do
		local sum = 0
		for name, b in bones do
			local r = rig.at[name]
			if r then sum += (b.at.Position - root - way * Vector3.new(-r.y, r.z, -r.x)).Magnitude end
		end
		if sum < off then best, off = way, sum end
	end
	local bends = {}
	for n, name in rig.names do
		local b = bones[name]
		if b then
			local turn = (best:Inverse() * b.at.Rotation).Rotation
			table.insert(bends, { bone = b.bone, n = n, turn = turn, back = turn:Inverse() })
		end
	end
	return (CFrame.new(root) * best):Inverse(), bends
end

local function lightOf(folder: Folder, name: string, set: any): Light
	local part = Instance.new("Part")
	part.Name, part.Shape, part.Size = name, Enum.PartType.Ball, Vector3.one * GLOW.Ball
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Material, part.Color, part.Transparency = Enum.Material.Neon, Color3.fromRGB(table.unpack(GLOW.Core)), 1
	local light = Instance.new("PointLight")
	light.Shadows, light.Color, light.Range, light.Brightness, light.Enabled = false, Color3.fromRGB(table.unpack(GLOW.Color)), set.Range, set.Brightness, false
	light.Parent = part
	part.Parent = folder
	return { part = part, light = light }
end

local function quality(): number
	return math.clamp((player:GetAttribute("Quality") or 2) :: number, 0, 3)
end

local function sound(t: Thief, slot: string)
	local set = Data.Sounds[t.kind][slot]
	if not set or set.Id == "" or t.shown == "" then return end
	local s = t.noise[slot]
	if not s then
		s = Instance.new("Sound")
		s.Name, s.SoundId, s.Volume, s.PlaybackSpeed = slot, set.Id, set.Volume, set.Speed
		s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 12, Data.Sounds.Far
		s.Parent = t.lamp.part
		t.noise[slot] = s
	end
	s:Play()
end

-- its movement from a standstill: at the beginning, and when it comes into sight again
local function wake(t: Thief)
	t.sim = Mind.body(t.kind, t.road, t.seed)
	Mind.place(t.kind, t.sim, t.place)
	if t.has then
		if t.kind == "Stalk" then t.sim.held, t.sim.off, t.sim.stored = "breast", true, 1 else t.sim.lit = 1 end
	end
	t.owed, t.rel = 0, nil
end

local function show(t: Thief, detail: string)
	if t.asleep and detail ~= "" then wake(t) end
	t.shown, t.asleep = detail, detail == ""
	local lit = t.sim and t.sim.held == "breast"
	for _, p in t.pieces do
		local on = p.detail == detail and (p.when == nil or (p.when == "lit") == (lit or false))
		local parent = on and t.folder or nil
		if p.part.Parent ~= parent then
			p.part.Parent = parent :: any
			t.rel = nil -- a piece that has just come is laid out before it is seen
		end
	end
end

local function drop(id: number)
	local t = thieves[id]
	if not t then return end
	thieves[id] = nil
	for _, p in t.pieces do p.part:Destroy() end
	t.folder:Destroy()
	if next(thieves) == nil and link then
		link:Disconnect()
		link = nil
	end
end

---------------------------------------------------------------------- every picture

local parts: { BasePart }, places: { CFrame }, moves: { CFrame } = {}, {}, {}

local function inFrame(f: Frame, v: vector): vector
	return V(dot(v, f.x), dot(v, f.y), dot(v, f.z))
end
local function relTo(ship: Frame, f: Frame): Frame
	return { p = inFrame(ship, f.p - ship.p), x = inFrame(ship, f.x), y = inFrame(ship, f.y), z = inFrame(ship, f.z) }
end
local function outOf(ship: Frame, r: Frame): Frame
	return { p = Road.at(ship, r.p), x = Live.way(ship, r.x), y = Live.way(ship, r.y), z = Live.way(ship, r.z) }
end
local function game3(w: any, v: vector): Vector3
	return Vector3.new(Road.back(w, v))
end
local function direction(w: any, v: vector): Vector3
	return Vector3.new(v.y * w.c + v.x * w.s, v.z, -v.y * w.s + v.x * w.c)
end

local one = { names = { "" }, parent = { 0 }, at = {} }
local tmp: { number } = {}
-- the numbers of all bones, the topmost ones seen from the frame the pieces hang in
local function numbers(rig: any, F: { [string]: Frame }, model: Frame, out: { number })
	Live.numbers(rig, F, out)
	for n, name in rig.names do
		if rig.parent[n] == 0 then
			one.names[1], one.at[name] = name, rig.at[name]
			Live.numbers(one, { [name] = relTo(model, F[name]) }, tmp)
			table.move(tmp, 1, 7, (n - 1) * 7 + 1, out)
		end
	end
end

local function detailAt(t: Thief, far: number): string
	local s, now = VIEW.Slack, t.shown
	local near, mid, last = VIEW.Near, VIEW.Mid, VIEW.Far
	if now == "Near" then near *= 1 + s elseif now ~= "" then near *= 1 - s end
	if now == "Far" then mid *= 1 - s end
	if now == "" then last *= 1 - s end
	return far < near and "Near" or far < mid and "Mid" or far < last and "Far" or ""
end

local function glow(t: Thief, w: any, ship: Frame)
	local sim, share = t.sim, VIEW.Light[quality()]
	local carried = t.kind == "Stalk" and sim.held == "claws" and sim.off
	local inside = t.kind == "Stalk" and sim.held == "breast" or t.kind == "Snuffer" and (sim.held == "neck" or sim.lit > 0)
	local on = t.shown ~= "" and t.shown ~= "Far"
	local a, b = t.lamp, t.ember
	a.part.Transparency = carried and 0 or 1
	a.light.Enabled = on and share > 0 and (carried or inside) or false
	a.light.Brightness = GLOW.Stolen.Brightness * share
	b.light.Enabled = on and share > 0 and t.kind == "Stalk"
	b.light.Brightness = GLOW.Ember.Brightness * share
	if t.lampRel then
		table.insert(parts, a.part)
		table.insert(places, CFrame.new(game3(w, Road.at(ship, t.lampRel))))
	end
	if t.emberRel then
		table.insert(parts, b.part)
		table.insert(places, CFrame.new(game3(w, Road.at(ship, t.emberRel))))
	end
end

local function draw(t: Thief, dt: number, eye: Vector3)
	local ship = ShipClient.byId(t.ship)
	local pose = ship and ship.predict and ship.predict.pose
	if not pose then
		if not t.asleep then show(t, "") end
		return
	end
	local w = Road.water(pose.x, pose.z, pose.yaw)
	local frame: Frame = Road.frame(0, pose.y, 0, 0, pose.pitch, pose.roll)
	local detail = detailAt(t, (game3(w, Road.lamp(t.road, frame)) - eye).Magnitude)
	show(t, detail)
	if detail == "" then return end
	local sim, rig = t.sim, (RIGS :: any)[t.kind]
	t.owed += dt
	local hz = detail == "Near" and VIEW.Hz.Near[quality()] or VIEW.Hz[detail]
	if t.owed >= 1 / hz or not t.rel then
		local world = Mind.world(t.kind, t.road, frame, t.world)
		local foe = t.foe and Players:GetPlayerByUserId(t.foe)
		local root = foe and foe.Character and foe.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local p = root.Position
			world.foe = Road.into(w, p.X, p.Y, p.Z)
		end
		world.foe = world.foe or world.lamp
		sim:step(math.clamp(t.owed, 1 / 240, 0.25), world)
		t.owed = 0
		for name in sim.events do sound(t, name) end
		local F = sim.frames
		local hold: Frame = F[MIDDLE[t.kind]]
		local model: Frame = { p = hold.p - Live.way(hold, rig.at[MIDDLE[t.kind]]), x = hold.x, y = hold.y, z = hold.z }
		numbers(rig, F, model, t.out)
		t.rel = relTo(frame, model)
		local at = if t.kind == "Snuffer" and sim.lit > 0 and not sim.held then F.GulL3.p else sim.lamp
		t.lampRel = at and inFrame(frame, at - frame.p) or nil
		t.emberRel = F.Lamp4 and inFrame(frame, F.Lamp4.p - frame.p) or nil
		local wet = hold.p.z < pose.y
		if t.wet == false and wet and SPLASH[sim.mode] then sound(t, "splash") end
		t.wet = wet
		local out = t.out
		for n = 1, #rig.names do -- once a bone; most bones are in several pieces
			local q = (n - 1) * 7
			moves[n] = CFrame.new(out[q + 5], out[q + 6], out[q + 7], out[q + 1], out[q + 2], out[q + 3], out[q + 4])
		end
		for _, p in t.pieces do
			if p.part.Parent then
				for _, b in p.bends do
					b.bone.Transform = b.back * moves[b.n] * b.turn
				end
			end
		end
	end
	local m = outOf(frame, t.rel :: Frame)
	local origin = CFrame.fromMatrix(game3(w, m.p), direction(w, -m.y), direction(w, m.z), direction(w, -m.x))
	for _, p in t.pieces do
		if p.part.Parent then
			table.insert(parts, p.part)
			table.insert(places, origin * p.seat)
		end
	end
	glow(t, w, frame)
end

local function every(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then return end
	table.clear(parts)
	table.clear(places)
	for _, t in thieves do draw(t, dt, camera.CFrame.Position) end
	if #parts > 0 then workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged) end
end

---------------------------------------------------------------------- what the server tells

local on: { [string]: (...any) -> () } = {}

function on.came(id: number, kind: string, seed: number, state: any)
	drop(id)
	local road, store = Road.of(state.hull), ReplicatedStorage:FindFirstChild("LampThiefMeshes")
	local set = store and store:FindFirstChild(kind)
	if not road or not set then return end
	local folder = Instance.new("Folder")
	folder.Name = "LampThief" .. id
	local t: Thief = {
		ship = id, kind = kind, hull = state.hull, seed = seed, sim = nil, road = road, world = {}, has = state.has, foe = nil, place = state.at,
		pieces = {}, folder = folder, shown = "", asleep = false, owed = 0, out = {}, rel = nil, lamp = lightOf(folder, "Lamp", GLOW.Stolen), ember = lightOf(folder, "Ember", GLOW.Ember), lampRel = nil, emberRel = nil, wet = nil, noise = {},
	}
	for _, mesh in set:GetChildren() do
		if mesh:IsA("MeshPart") then
			local part = mesh:Clone()
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
			part.CastShadow = mesh:GetAttribute("Detail") == "Near" and mesh.Material ~= Enum.Material.Neon
			local where, bends = seat(part, (RIGS :: any)[kind])
			if where then
				table.insert(t.pieces, { part = part, seat = where, bends = bends, detail = mesh:GetAttribute("Detail"), when = mesh:GetAttribute("When") })
			else
				part:Destroy()
				warn("LampThiefClient: " .. mesh.Name .. " has no bone Root")
			end
		end
	end
	wake(t)
	if state.mode ~= "still" then t.sim:order(state.mode, { to = state.to }) end
	folder.Parent = workspace
	thieves[id] = t
	link = link or RunService.PreRender:Connect(every)
end

function on.order(id: number, name: string, to: number?, foe: number?)
	local t = thieves[id]
	if not t then return end
	t.foe = foe or t.foe
	if to then t.place = to end -- where it will be: enough for whoever does not see the way
	if not t.asleep then
		t.sim:order(name, { to = to })
		if name == "strike" then sound(t, "warn") end
	end
end

function on.has(id: number, has: boolean)
	local t = thieves[id]
	if t then t.has = has end
end

on.gone = drop

local remote = ReplicatedStorage:WaitForChild("LampThiefRemote") :: RemoteEvent
remote.OnClientEvent:Connect(function(what: string, ...)
	local fn = on[what]
	if fn then fn(...) end
end)
remote:FireServer("list")
]=====] },
}
local PATCHES = {
	{ "ServerScriptService.CreatureStrikes", "\nfunction CreatureStrikes.of(", [==[

-- [ElysiumThieves] a creature whose blows are worked out elsewhere: strikes = { start, touch } as `of` gives them (LampThiefService)
function CreatureStrikes.add(kind: string, strikes: any)
	made[kind] = strikes
end

function CreatureStrikes.of(]==] },
	{ "ServerScriptService.BelowServer", "\treturn { ok = false, msg = \"Unknown.\" }\nend\nPlayers.PlayerRemoving", [==[
	local thieves = ServerStorage:FindFirstChild("LampThiefAdmin") -- [ElysiumThieves]
	if thieves and type(op) == "string" and string.sub(op, 1, 6) == "thief:" then return thieves:Invoke(string.sub(op, 7), player) end
	return { ok = false, msg = "Unknown." }
end
Players.PlayerRemoving]==] },
	{ "ReplicatedStorage.Below", "button = \"Move\" },\n", [==[
button = "Move" },
		{ op = "thief:Stalk", title = "Stalk", text = "COMES FOR THE LAMP OF THE SHIP YOU STAND ON", button = "Call" }, -- [ElysiumThieves]
		{ op = "thief:Snuffer", title = "Snuffer", text = "THE SAME, ONLY ON A LONGSHIP OR A JAEGER", button = "Call" },
		{ op = "thief:next", title = "Lamp thief: go on", text = "ENDS ITS WAITING", button = "Next" },
		{ op = "thief:strike", title = "Lamp thief: strike", text = "WHOEVER STANDS IN ITS REACH", button = "Strike" },
		{ op = "thief:leave", title = "Lamp thief: send away", text = "THE LAMP COMES BACK", button = "Away" },
]==] },
	{ "ReplicatedStorage.Ships.ShipConfig", "-- Where new planks go on when the hull is mended at sea", [==[
-- [ElysiumThieves] What her stern lantern hangs from on the plain stand-in hulls, { aft, up } seen from the lantern: the lamp thieves climb and wind round it.
ShipConfig.LampPosts = {
	Jaeger = { { 6, -29 }, { 7, -18 }, { 8, -9 }, { 8, -3 }, { 6, 3 }, { 2.5, 5 }, { 0, 3 } }, WhiteOak = { { 0, -17 }, { 0, -0.9 } },
	Longship = { { 6, -22 }, { 7, -14 }, { 8, -6 }, { 8.5, -1 }, { 7, 3 }, { 3, 5 }, { 0, 3 } }, Coaster = { { 0, -4.6 }, { 0, -0.9 } },
} :: { [string]: { { number } } }

-- Where new planks go on when the hull is mended at sea]==] },
	{ "ReplicatedStorage.Ships.ShipView", "	-- the wheel, and a block where each great bow of the broadside stands\n", [==[
	-- [ElysiumThieves] the post of her stern lantern, and the lantern
	local lamp, post = ShipConfig.Lamps[hullId].stern, ShipConfig.LampPosts[hullId]
	for i = 2, #post do
		local a, b = Vector3.new(lamp.x, lamp.y + post[i - 1][2], lamp.z + post[i - 1][1]), Vector3.new(lamp.x, lamp.y + post[i][2], lamp.z + post[i][1])
		local beam = plain(Vector3.new(0.8, 0.8, (b - a).Magnitude + 0.5), dark, "LampPost")
		beam.Material, beam.CFrame, beam.Parent = Enum.Material.Wood, CFrame.lookAt((a + b) / 2, b, Vector3.xAxis), m
	end
	local iron, hook = Color3.fromHex(ShipConfig.Nails), post[#post][2]
	board("LampHook", iron, lamp.x - 0.1, lamp.x + 0.1, math.min(lamp.y + 0.9, lamp.y + hook), math.max(lamp.y + 0.9, lamp.y + hook), lamp.z - 0.1, lamp.z + 0.1, false)
	board("LampCap", iron, lamp.x - 0.8, lamp.x + 0.8, lamp.y + 0.8, lamp.y + 1.1, lamp.z - 0.8, lamp.z + 0.8, false)
	board("LampFoot", iron, lamp.x - 0.7, lamp.x + 0.7, lamp.y - 1.1, lamp.y - 0.8, lamp.z - 0.7, lamp.z + 0.7, false)
	board("Lamp", Color3.fromHex(ShipConfig.LampCast), lamp.x - 0.55, lamp.x + 0.55, lamp.y - 0.8, lamp.y + 0.8, lamp.z - 0.55, lamp.z + 0.55, false)
	-- the wheel, and a block where each great bow of the broadside stands
]==] },
}
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do node = node and (node == game and game:GetService(part) or node:FindFirstChild(part)) end
	return node
end
local function swap(from, to) -- all or nothing: every anchor is looked for before a letter is changed
	local plan = {}
	for _, p in PATCHES do
		local s = find(p[1])
		assert(s, "missing script " .. p[1])
		local src = s.Source:gsub("\r\n", "\n")
		local at = string.find(src, p[from], 1, true)
		local there = string.find(src, p[to], 1, true)
		if to == 3 and there or to == 2 and not at then
			log("nothing to change: " .. p[1])
		else
			assert(at, "anchor not found in " .. p[1])
			assert(not string.find(src, p[from], at + 1, true), "anchor twice in " .. p[1])
			table.insert(plan, { s, src:sub(1, at - 1) .. p[to] .. src:sub(at + #p[from]) })
		end
	end
	return plan
end
local function carryOut(plan)
	for _, p in plan do p[1].Source = p[2] log("changed " .. p[1].Name) end
end
if _G.ThiefUndo == true then
	_G.ThiefUndo = nil
	carryOut(swap(3, 2))
	for _, path in { "ReplicatedStorage.LampThieves", "ServerScriptService.LampThiefService", "ServerScriptService.LampThiefServer", "StarterPlayer.StarterPlayerScripts.LampThiefClient" } do
		local s = find(path)
		if s then s.Parent = nil log("out: " .. path) end
	end
	return done("Thieves") -- the meshes stay: they are uploaded, and nothing uses them
end
for _, need in { "ShipService", "MusterService", "CombatServer" } do assert(find("ServerScriptService." .. need), "not in this file: " .. need) end
local plan = swap(2, 3)

-- 1. the meshes
local store = RS:FindFirstChild("LampThiefMeshes") or Instance.new("Folder")
store.Name = "LampThiefMeshes"
local fresh = {}
for _, place in { workspace, ServerStorage } do
	for _, d in place:GetDescendants() do
		if d:IsA("MeshPart") and MESHES[d.Name] then
			assert(not fresh[d.Name], "imported twice: " .. d.Name)
			fresh[d.Name] = d
		end
	end
end
local missing = {}
for name, m in MESHES do
	local set = store:FindFirstChild(m.kind)
	if not fresh[name] and not (set and set:FindFirstChild(name)) then table.insert(missing, name) end
end
assert(#missing == 0, "not imported: " .. table.concat(missing, ", "))
assert(AssetPicture.StalkCup3Lit_Color or next(fresh) == nil, "_G.ThiefPictures = { StalkCup3Lit_Color = id } first")
store.Parent = RS
local function sides(v)
	local s = { v.X, v.Y, v.Z }
	table.sort(s)
	return s
end
for name, part in fresh do
	local m = MESHES[name]
	local want, have = sides(Vector3.new(m.size[1], m.size[2], m.size[3])), sides(part.Size)
	assert(math.abs(have[3] / want[3] - 1) < 0.05, string.format("%s has the wrong size: %.2f instead of %.2f", name, have[3], want[3]))
	local set = store:FindFirstChild(m.kind) or Instance.new("Folder")
	set.Name, set.Parent = m.kind, store
	for _, twin in { name, name .. "Lit" } do
		local old = set:FindFirstChild(twin)
		if old then old.Parent = nil end
	end
	-- a picture on the mesh itself: this client changes nothing on it, and some uploaded SurfaceAppearances come out plain white
	for _, look in part:GetChildren() do
		if look:IsA("SurfaceAppearance") then
			if part.TextureID == "" then part.TextureID = look.ColorMap end
			look.Parent = nil
		end
	end
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, m.detail == "Near"
	part.Material, part.Color, part.Reflectance = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1), 0
	part.DoubleSided = m.piece == "Fins" or m.piece == "Bell"
	part:SetAttribute("Piece", m.piece)
	part:SetAttribute("Detail", m.detail)
	if part.TextureID == "" then log("no picture on " .. name) end
	if m.piece == "HolesLit" then
		part.Material, part.Color, part.CastShadow = Enum.Material.Neon, Color3.fromRGB(255, 170, 84), false
	elseif m.piece == "Cup3" then -- the breast plate exists twice: empty, and with a lamp in it
		part:SetAttribute("When", "dark")
		local lit = part:Clone()
		lit.Name, lit.TextureID, lit.CastShadow = name .. "Lit", AssetPicture.StalkCup3Lit_Color, false
		lit:SetAttribute("When", "lit")
		lit.Parent = set
	end
	part.Parent = set
end
local many = 0
for _ in fresh do many += 1 end
log(many .. " meshes filed")

-- 2. the scripts
local home = RS:FindFirstChild("LampThieves") or Instance.new("Folder")
home.Name, home.Parent = "LampThieves", RS
for _, n in SCRIPTS do
	local parent = n[1] == "" and home or find(n[1])
	local s = parent:FindFirstChild(n[2])
	if not s then
		s = Instance.new(n[3])
		s.Name, s.Parent = n[2], parent
	end
	s.Source = n[4]
end
log(#SCRIPTS .. " scripts")

-- 3. the patches
carryOut(plan)
return done("Thieves")

--!strict
-- Purpose: what a blow touches. Invisible shapes on the bones that strike, on only while the blow lands; pure geometry, no instances.
-- Dependencies: LeviathanBoxes (baked from the movements), LeviathanBoxesLive (from LeviathanLiving, used for the kinds in Hitbox.Live), LeviathanConfig.Contact.
-- Public: window(kind, id) -> from, till; solids(kind, blow, e) -> { Capsule }; ship(caps, ship, sea), body(caps, x, y, z) -> touched; water(kind, def, blow, x, y, z) -> share; solid(kind, id).
--
-- A capsule is a line with a thickness: { x1, y1, z1, x2, y2, z2, r }, y above the still sea. `e` = seconds after the told moment (negative: before).
-- Blows of her own body read the baked boxes; the rest are drawn here where the warning ring lies.

local Boxes = require("./LeviathanBoxes") :: any
local LiveBoxes = require("./LeviathanBoxesLive") :: any
local Config = require("./LeviathanConfig")
local C = Config.Contact
local sin, cos, sqrt, min, max, clamp, floor = math.sin, math.cos, math.sqrt, math.min, math.max, math.clamp, math.floor

export type Capsule = { number }
-- x, z = where it lands; ax, az = unit vector from her to that place; yaw = the ship's heading when the blow was told; hx, hz, turn = her own place and heading
export type Blow = { id: string, x: number, z: number, ax: number, az: number, yaw: number, hx: number, hz: number, turn: number }

local Hitbox = {}

-- blows given by the movement every player sees (the same list as in LeviathanMotion)
local OWN: { [string]: { [string]: boolean } } = {
	Kishar = { claw = true }, Lotan = { ram = true }, Shaqum = { sickles = true }, Nuru = { arms = true, lure = true }, Labbu = { stones = true },
}
Hitbox.Own = OWN
Hitbox.Live = {} :: { [string]: boolean } -- kinds whose meshes carry the living skeleton (LeviathanService looks once at the start)

local function boxes(kind: string, id: string): any
	local live = Hitbox.Live[kind] and LiveBoxes[kind]
	return live and live.also and live.also[id] or OWN[kind] and OWN[kind][id] and (live or Boxes[kind]) or nil
end

local function soft(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- two long backs or two rows of feelers that come up beside the hull and lean in over it
local function beside(b: Blow, e: number, half: number, from: number, to: number, r: number, high: number): { Capsule }
	local fx, fz = -sin(b.yaw), -cos(b.yaw)
	local k = soft((e + 0.3) / 0.6)
	local side, y = from + (to - from) * k, -r + (high + r) * k
	local out = {}
	for _, s in { -1, 1 } do
		local cx, cz = b.x - fz * side * s, b.z + fx * side * s
		table.insert(out, { cx - fx * half, y, cz - fz * half, cx + fx * half, y, cz + fz * half, r })
	end
	return out
end

-- a tail, a leg: held up over `foot`, falls along the ground line until it lies across the place
local function fall(b: Blow, e: number, back: number, long: number, r: number): { Capsule }
	local a = (1 - soft((e + 0.35) / 0.35) ^ 1.4) * 1.45
	local fx, fz = b.x - b.ax * back, b.z - b.az * back
	return { { fx, 0, fz, fx + b.ax * long * cos(a), long * sin(a), fz + b.az * long * cos(a), r } }
end

local SHAPES: { [string]: { [string]: (Blow, number) -> { Capsule } } } = {
	Kishar = {
		stamp = function(b, e) -- one foot, straight down
			local y = 260 * (1 - soft((e + 0.35) / 0.35))
			return { { b.x, y - 60, b.z, b.x, y + 420, b.z, 75 } }
		end,
	},
	Lotan = {
		bolt = function(b, e)
			return e >= 0 and { { b.x, -10, b.z, b.x, 600, b.z, 45 } } or {}
		end,
		coil = function(b, e)
			return beside(b, e, 190, 115, 55, 50, 26)
		end,
		tail = function(b, e)
			return fall(b, e, 210, 330, 55)
		end,
	},
	Shaqum = {
		breach = function(b, e) -- his front comes straight up through the ice
			local y = -260 + 620 * soft((e + 0.25) / 0.7)
			return { { b.x, y - 500, b.z, b.x, y, b.z, 120 } }
		end,
		feelers = function(b, e)
			return beside(b, e, 130, 95, 32, 28, 20)
		end,
	},
	Labbu = {
		drink = function(b, e) -- her open mouth: whatever has slid over the rim
			return e >= 0 and { { b.x, -200, b.z, b.x, -40, b.z, 372 } } or {}
		end,
		feeler = function(b, e)
			return fall(b, e, 260, 380, 50)
		end,
	},
}

-- seconds round the told moment in which the blow can touch
function Hitbox.window(kind: string, id: string): (number, number)
	local set = boxes(kind, id)
	if set then
		return set.from, set.till
	end
	return -0.35, id == "coil" and 0.6 or id == "drink" and 0.6 or 0.4
end

-- the solid shapes at `e` seconds, in the world; empty where the blow is only water
function Hitbox.solids(kind: string, b: Blow, e: number): { Capsule }
	local set = boxes(kind, b.id)
	if not set then
		local shape = SHAPES[kind] and SHAPES[kind][b.id]
		return shape and shape(b, e) or {}
	end
	local f = clamp((e - set.from) * Boxes.rate, 0, #set.frames - 1)
	local i = floor(f)
	local k = f - i
	local a, c = set.frames[i + 1], set.frames[min(i + 2, #set.frames)]
	-- the clip looks along -Z; she stands so that it lands on the told place, just as LeviathanMotion lays her
	local px, pz, fx, fz = b.x - b.ax * set.reach, b.z - b.az * set.reach, b.ax, b.az
	if set.along then -- laid along the ship
		px, pz, fx, fz = b.x, b.z, -sin(b.yaw), -cos(b.yaw)
	elseif set.reach == 0 then
		px, pz, fx, fz = b.hx, b.hz, -sin(b.turn), -cos(b.turn)
	end
	local out = {}
	for n, r in set.radius do
		local o = (n - 1) * 6
		local cap = table.create(7, 0)
		for q = 0, 3, 3 do
			local x = a[o + q + 1] + (c[o + q + 1] - a[o + q + 1]) * k
			local y = a[o + q + 2] + (c[o + q + 2] - a[o + q + 2]) * k
			local z = a[o + q + 3] + (c[o + q + 3] - a[o + q + 3]) * k
			cap[q + 1], cap[q + 2], cap[q + 3] = px - fz * x - fx * z, y, pz + fx * x - fz * z
		end
		cap[7] = r * C.Core
		table.insert(out, cap)
	end
	return out
end

-- nearest distance between two lines of finite length
local function apart(ax: number, ay: number, az: number, bx: number, by: number, bz: number, cx: number, cy: number, cz: number, dx: number, dy: number, dz: number): number
	local ux, uy, uz, vx, vy, vz, wx, wy, wz = bx - ax, by - ay, bz - az, dx - cx, dy - cy, dz - cz, ax - cx, ay - cy, az - cz
	local a, b, c, d, e = ux * ux + uy * uy + uz * uz, ux * vx + uy * vy + uz * vz, vx * vx + vy * vy + vz * vz, ux * wx + uy * wy + uz * wz, vx * wx + vy * wy + vz * wz
	local den = a * c - b * b
	local s = den > 1e-6 and clamp((b * e - c * d) / den, 0, 1) or 0
	local t = c > 1e-6 and (b * s + e) / c or 0
	if t < 0 then
		t, s = 0, a > 1e-6 and clamp(-d / a, 0, 1) or 0
	elseif t > 1 then
		t, s = 1, a > 1e-6 and clamp((b - d) / a, 0, 1) or 0
	end
	local x, y, z = wx + ux * s - vx * t, wy + uy * s - vy * t, wz + uz * s - vz * t
	return sqrt(x * x + y * y + z * z)
end

-- a hull is a line along her keel as thick as half her beam. The waves lift her, so `sea` is the height of the water there.
function Hitbox.ship(caps: { Capsule }, ship: any, sea: number): boolean
	local beam = (ship.beam or C.Beam) * 0.5
	local half = max((ship.length or C.Length) * 0.5 - beam, 0)
	local fx, fz = -sin(ship.yaw), -cos(ship.yaw)
	for _, c in caps do
		if apart(c[1], c[2], c[3], c[4], c[5], c[6], ship.x - fx * half, sea + 4, ship.z - fz * half, ship.x + fx * half, sea + 4, ship.z + fz * half) <= c[7] + beam then
			return true
		end
	end
	return false
end

-- somebody in the water: as tall and wide as a person
function Hitbox.body(caps: { Capsule }, x: number, y: number, z: number): boolean
	for _, c in caps do
		if apart(c[1], c[2], c[3], c[4], c[5], c[6], x, y - C.Person.Down, z, x, y + C.Person.Up, z) <= c[7] + C.Person.Radius then
			return true
		end
	end
	return false
end

-- has the blow a solid part at all, or is it only water?
function Hitbox.solid(kind: string, id: string): boolean
	return OWN[kind] ~= nil and OWN[kind][id] == true or SHAPES[kind] ~= nil and SHAPES[kind][id] ~= nil
end

-- Water thrown up by a blow: a flat round, only near the surface. Gives back how much of the blow is left there, nil outside.
function Hitbox.water(kind: string, def: any, b: Blow, x: number, y: number, z: number): number?
	if not (def.wave or def.splash) or def.id == "drink" then
		return nil
	end
	local d = sqrt((x - b.x) ^ 2 + (z - b.z) ^ 2)
	if d > def.reach or y > C.High or y < -C.Under then
		return nil
	end
	return (1 - Config.Hit.Edge * d / def.reach) * (Hitbox.solid(kind, def.id) and C.Water or 1)
end

return Hitbox

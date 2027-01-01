--!strict
-- Purpose: aiming, volleys, bolt flight and what a bolt meets. Pure maths, no instances.
-- Dependencies: ShipConfig, ShipSim.
-- Public: .mounts(hull, battery), .aim(state, battery, yaw, pitch), .volley(state, battery, yaw, pitch, seed, weapon?),
--         .at(shot, t), .preview(...), .hitShip(shot, t0, t1, state), .allowed(state, battery, yaw, pitch).
--
-- Bolts are not parts. A shot is a start, a velocity and a time; the server walks
-- it against the ships' hull boxes, and every client draws the same path by itself.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipSim = require(script.Parent:WaitForChild("ShipSim")) :: any

local sin, cos, rad, clamp, abs, min, max = math.sin, math.cos, math.rad, math.clamp, math.abs, math.min, math.max

export type Shot = {
	x: number, y: number, z: number, vx: number, vy: number, vz: number,
	g: number, born: number, weapon: string, mount: number,
}

local ASTERN = rad(25) -- looking this near to straight astern, a cask goes over the stern and not over a rail

local ShipGunnery = {}

-- where a battery looks, in ship yaw: 0 is the bow, positive to port (like Roblox yaw)
ShipGunnery.Facing = { port = math.pi / 2, starboard = -math.pi / 2, fore = 0, aft = math.pi, swivel = 0, waist = 0 } :: { [string]: number }

-- the mount places of a battery in ship space, bow first
function ShipGunnery.mounts(hullId: string, battery: string): { { x: number, y: number, z: number } }
	local hull = ShipConfig.hull(hullId)
	local b = hull.batteries[battery]
	local list: { { x: number, y: number, z: number } } = {}
	if not b then
		return list
	end
	for i = 1, b.count do
		local k = b.count > 1 and (i - 1) / (b.count - 1) or 0.5
		local z = b.from + (b.to - b.from) * k
		local x = 0
		if battery == "port" then
			x = -hull.beam * 0.5
		elseif battery == "starboard" then
			x = hull.beam * 0.5
		elseif battery == "swivel" and b.count > 1 then
			x = (i % 2 == 0 and 1 or -1) * hull.beam * 0.42
		elseif battery == "fore" and b.count > 1 then
			x = (i == 1 and -1 or 1) * 2.4
		end
		local spot = b.spots and b.spots[i]
		list[i] = { x = x, y = spot and spot[2] or b.y, z = spot and spot[1] or z }
	end
	return list
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- Clamp an aim to what the battery can reach. yaw and pitch are in the ship's own space.
function ShipGunnery.aim(hullId: string, battery: string, yaw: number, pitch: number): (number, number)
	local b = ShipConfig.hull(hullId).batteries[battery]
	local w = ShipConfig.weapon(b.weapon)
	local face = ShipGunnery.Facing[battery]
	local off = clamp(wrap(yaw - face), -rad(w.arc), rad(w.arc))
	return face + off, clamp(pitch, rad(w.pitch.min), rad(w.pitch.max))
end

-- Server side check of a client's aim: inside the arc, with a little room for lag.
function ShipGunnery.allowed(hullId: string, battery: string, yaw: number, pitch: number): boolean
	if yaw ~= yaw or pitch ~= pitch or abs(yaw) > 10 or abs(pitch) > 2 then
		return false
	end
	local y, p = ShipGunnery.aim(hullId, battery, yaw, pitch)
	local slack = rad(ShipConfig.Net.AimTolerance)
	return abs(wrap(yaw - y)) <= slack and abs(pitch - p) <= slack
end

-- one shot from one mount: ship-space aim carried through the ship's pose at that moment, plus the ship's own way
local function shot(s: ShipSim.State, w: ShipConfig.Weapon, id: string, m, yaw: number, pitch: number, born: number, i: number): Shot
	local x, y, z = ShipSim.toWorld(s, m.x, m.y, m.z)
	local dx, dy, dz = -sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)
	-- the crew levels the bows: half of the roll is taken out, so a broadside is timed on the wave but not thrown at the sky
	local half = ShipSim.copy(s)
	half.roll *= 0.5
	half.pitch *= 0.5
	local tx, ty, tz = ShipSim.toWorld(half, dx, dy, dz)
	local fx, fz = ShipSim.forward(s.yaw)
	local v = w.speed
	return {
		x = x, y = y, z = z,
		vx = (tx - s.x) * v + fx * s.u, vy = (ty - s.y) * v, vz = (tz - s.z) * v + fz * s.u,
		g = w.gravity, born = born, weapon = id, mount = i,
	}
end

-- A cask goes over the stern, or over the rail of the quarter one looks to: lit, up over the rail and down, about `falls` seconds in the air.
local function cask(s: ShipSim.State, w: ShipConfig.Weapon, id: string, m, yaw: number, born: number): Shot
	local hull = ShipConfig.hull(s.hull)
	local off = wrap(yaw - ShipGunnery.Facing.aft)
	local x, y, z, ox, oz = m.x, m.y, m.z, 0, w.out or 0
	if abs(off) > ASTERN then
		local side = off > 0 and 1 or -1 -- starboard is +X
		x, y, z, ox, oz = side * (hull.beam * 0.5 + 0.8), hull.deck + (w.rail or 0), m.z * 0.6, side * (w.out or 0), 0
	end
	local wx, wy, wz = ShipSim.toWorld(s, x, y, z)
	local fx, fz = ShipSim.forward(s.yaw)
	local T = w.falls or 1
	local high = wy - (s.y + (hull.sit or ShipConfig.Sim.Sit) * hull.draft) -- over the mean sea beside her
	return {
		x = wx, y = wy, z = wz,
		vx = fx * (s.u - oz) - fz * ox, vy = clamp(w.gravity * T * 0.5 - high / T, -6, 26), vz = fz * (s.u - oz) + fx * ox,
		g = w.gravity, born = born, weapon = id, mount = 1,
	}
end

-- A whole volley, rolling from bow to stern. Same seed, same spread, on every machine.
-- `weapon` loads something else on the same mounts (oil bolts in the rib bows).
function ShipGunnery.volley(s: ShipSim.State, battery: string, yaw: number, pitch: number, seed: number, weapon: string?): { Shot }
	local id = weapon or ShipConfig.hull(s.hull).batteries[battery].weapon
	local w = ShipConfig.weapon(id)
	local yy, pp = ShipGunnery.aim(s.hull, battery, yaw, pitch)
	local list = {}
	for i, m in ShipGunnery.mounts(s.hull, battery) do
		if i > 1 and w.kind == "swivel" then
			break -- one gunner, one rail bow: the foremost
		end
		if w.kind == "drop" then
			list[i] = cask(s, w, id, m, yy, s.t)
			continue
		end
		-- small own generator: math.random differs between machines
		local a = (sin((seed + i) * 127.1) * 43758.5453) % 1
		local c = (sin((seed + i) * 311.7) * 43758.5453) % 1
		local sp = rad(w.spread)
		list[i] = shot(s, w, id, m, yy + (a - 0.5) * sp, pp + (c - 0.5) * sp, s.t + (i - 1) * w.stagger, i)
	end
	return list
end

function ShipGunnery.at(p: Shot, t: number): (number, number, number)
	local k = max(0, t - p.born)
	return p.x + p.vx * k, p.y + p.vy * k - 0.5 * p.g * k * k, p.z + p.vz * k
end

-- The aim (ship space) that carries a bolt from `s` to a moving ship: for NPC gunners. `rise` is the height on her hull.
function ShipGunnery.lay(s: ShipSim.State, target: ShipSim.State, weapon: string, rise: number): (number, number, number)
	local w = ShipConfig.weapon(weapon)
	local fx, fz = ShipSim.forward(target.yaw)
	local mx, mz = ShipSim.forward(s.yaw)
	local dx, dz, gap, time = 0, 0, 1, 0
	for _ = 1, 3 do -- three rounds are enough: the ships are slow against a bolt
		dx = target.x + (fx * target.u - mx * s.u) * time - s.x
		dz = target.z + (fz * target.u - mz * s.u) * time - s.z
		gap = max(1, math.sqrt(dx * dx + dz * dz))
		time = gap / w.speed
	end
	return wrap(math.atan2(-dx, -dz) - s.yaw), math.atan((0.5 * w.gravity * time * time + target.y + rise - s.y - 5.6) / gap), gap
end

-- The aiming arc: where the middle of the volley will come down on the water. Fills `out` with points, returns how many.
function ShipGunnery.preview(s: ShipSim.State, battery: string, yaw: number, pitch: number, height: (number, number, number) -> number, out: { any }, make: (number, number, number) -> any): number
	local b = ShipConfig.hull(s.hull).batteries[battery]
	local w = ShipConfig.weapon(b.weapon)
	local yy, pp = ShipGunnery.aim(s.hull, battery, yaw, pitch)
	local mounts = ShipGunnery.mounts(s.hull, battery)
	local middle = mounts[math.ceil(#mounts / 2)]
	local p = w.kind == "drop" and cask(s, w, b.weapon, middle, yy, s.t) or shot(s, w, b.weapon, middle, yy, pp, s.t, 0)
	local n = 0
	for i = 0, 60 do
		local t = s.t + i * 0.06
		local x, y, z = ShipGunnery.at(p, t)
		n += 1
		out[n] = make(x, y, z)
		if y < height(x, z, t) then
			break
		end
	end
	return n
end

-- First hull box crossed between two moments, in the target's ship space (its pose is taken as still for one short step).
-- Returns section id, the place in ship space, the time share of the step, or nil.
function ShipGunnery.hitShip(p: Shot, t0: number, t1: number, target: ShipSim.State): (string?, number, number, number, number)
	local ax, ay, az = ShipSim.toShip(target, ShipGunnery.at(p, t0))
	local bx, by, bz = ShipSim.toShip(target, ShipGunnery.at(p, t1))
	local best, bestK = nil, 2
	for _, box in ShipConfig.hull(target.hull).sections do
		local lo, hi = 0, 1
		local ok = true
		local a: { number }, d: { number } = { ax, ay, az }, { bx - ax, by - ay, bz - az }
		local mn, mx = { box.min.x, box.min.y, box.min.z }, { box.max.x, box.max.y, box.max.z }
		for axis = 1, 3 do
			if abs(d[axis]) < 1e-6 then
				if a[axis] < mn[axis] or a[axis] > mx[axis] then
					ok = false
					break
				end
			else
				local k0, k1 = (mn[axis] - a[axis]) / d[axis], (mx[axis] - a[axis]) / d[axis]
				if k0 > k1 then
					k0, k1 = k1, k0
				end
				lo, hi = max(lo, k0), min(hi, k1)
				if lo > hi then
					ok = false
					break
				end
			end
		end
		if ok and lo < bestK then
			best, bestK = box.id, lo
		end
	end
	if not best then
		return nil, 0, 0, 0, 0
	end
	local k = bestK
	return best, ax + (bx - ax) * k, ay + (by - ay) * k, az + (bz - az) * k, k
end

return ShipGunnery

--!strict
-- Purpose: how a ship moves: sails, wind, rudder, and a hull that floats on the shared wave function. Pure maths, no instances.
-- Dependencies: ShipConfig; a sea (the wave function's module, or the offline stand-in) and a wind, both passed in.
-- Public: ShipSim.new(hullId, x, z, yaw, t), .step(state, input, sea, wind, dt), .copy, .toWorld, .toShip, .forward, .pack, .unpack.
--
-- The server and the helm run this same file with the same fixed step and the same
-- inputs, so the wheel answers at once and only inputs cross the network. A client
-- never sends where its ship is, so there is no position to lie about.

local ShipConfig = require("./ShipConfig")
local C = ShipConfig.Sim

local sin, cos, exp, clamp, sqrt, abs, max, min = math.sin, math.cos, math.exp, math.clamp, math.sqrt, math.abs, math.max, math.min

export type Sea = {
	-- height of the surface at a world place, its slope there, and the ground below
	height: (x: number, z: number, t: number) -> number,
	ground: (x: number, z: number) -> number,
	current: ((x: number, z: number, t: number) -> (number, number))?,
	keep: ((s: any, length: number, beam: number) -> ())?, -- walled water holds the hull after each step
	-- a whirlpool's grip on this hull (ShipWhirl.over): studs/s, radians/s her head is turned, pushes on heave, pitch and roll, how much of the slope carries her, how much later she answers, how far the wind runs round with the water
	drag: ((x: number, z: number, t: number, fx: number, fz: number, load: number, half: number, u: number) -> (number, number, number, number, number, number, number, number, number))?,
}
export type Wind = { x: number, z: number, strength: number } -- direction it blows TO, strength 0..1.5
export type Input = { sail: number, rudder: number, brace: boolean }
export type Mods = { speed: number?, turn: number?, sails: number?, drag: number?, flood: number?, list: number?, accel: number?, slope: number?, load: number?, held: boolean? }
export type State = {
	hull: string, t: number, x: number, y: number, z: number,
	yaw: number, pitch: number, roll: number,
	u: number, w: number, vy: number, r: number, vp: number, vr: number, -- surge, sway, heave, and the three turn rates
	sail: number, rudder: number, brace: number,
	wet: number, slam: number, dig: number, -- how far the bow is under, 0 to 1
	aground: boolean, mods: Mods,
}

local ShipSim = {}

function ShipSim.new(hullId: string, x: number, z: number, yaw: number, t: number): State
	return {
		hull = hullId, t = t, x = x, y = 0, z = z, yaw = yaw, pitch = 0, roll = 0,
		u = 0, w = 0, vy = 0, r = 0, vp = 0, vr = 0,
		sail = 0, rudder = 0, brace = 0, wet = 1, slam = 0, dig = 0, aground = false, mods = {},
	}
end

function ShipSim.copy(s: State): State
	return table.clone(s)
end

function ShipSim.forward(yaw: number): (number, number)
	return -sin(yaw), -cos(yaw)
end

-- Ship space to world space. Order of turns: yaw, then pitch (bow up positive), then roll (starboard side up positive).
function ShipSim.toWorld(s: State, px: number, py: number, pz: number): (number, number, number)
	local cr, sr = cos(s.roll), sin(s.roll)
	local x1, y1 = px * cr - py * sr, px * sr + py * cr
	local cp, sp = cos(s.pitch), sin(s.pitch)
	local y2, z2 = y1 * cp - pz * sp, y1 * sp + pz * cp
	local cy, sy = cos(s.yaw), sin(s.yaw)
	return s.x + x1 * cy + z2 * sy, s.y + y2, s.z - x1 * sy + z2 * cy
end

function ShipSim.toShip(s: State, wx: number, wy: number, wz: number): (number, number, number)
	local dx, dy, dz = wx - s.x, wy - s.y, wz - s.z
	local cy, sy = cos(s.yaw), sin(s.yaw)
	local x1, z2 = dx * cy - dz * sy, dx * sy + dz * cy
	local cp, sp = cos(s.pitch), sin(s.pitch)
	local y1, z1 = dy * cp + z2 * sp, -dy * sp + z2 * cp
	local cr, sr = cos(s.roll), sin(s.roll)
	return x1 * cr + y1 * sr, -x1 * sr + y1 * cr, z1
end

-- How surely a sea comes over her bow in the next second or so, 0 to 1: what a sailor sees coming and ducks for.
function ShipSim.looms(s: State, sea: any): number
	local hull = ShipConfig.hull(s.hull)
	local L, most = C.Looms, -math.huge
	local half = hull.length * 0.42
	local fx, fz = ShipSim.forward(s.yaw)
	for i = 1, L.Looks do
		local dt = L.Ahead * i / L.Looks
		local far = half + s.u * dt
		-- her bow carries on as it moves now for a moment, then the water under her middle has her
		local own = s.y + s.vy * dt * 0.5 + half * sin(clamp(s.pitch + s.vp * dt, -0.6, 0.6))
		most = max(most, sea.height(s.x + fx * far, s.z + fz * far, s.t + dt) - own - hull.deck)
	end
	return clamp((most + hull.draft * L.From) / (hull.draft * L.Full), 0, 1)
end

local function windShare(offBow: number): number
	local deg = math.deg(offBow)
	local list = ShipConfig.WindShare
	for i = 2, #list do
		local a, b = list[i - 1], list[i]
		if deg <= b[1] then
			local k = (deg - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * k
		end
	end
	return list[#list][2]
end

-- the value a sail stage has when the crew is between two stages
local function stage(sail: number, key: string): number
	local most = ShipConfig.MostSail
	local lo = clamp(math.floor(sail), 0, most)
	local hi = min(lo + 1, most)
	local a, b = (ShipConfig.Sails[lo] :: any)[key], (ShipConfig.Sails[hi] :: any)[key]
	return a + (b - a) * (sail - lo)
end
ShipSim.stage = stage

local function towards(from: number, to: number, most: number): number
	return from + clamp(to - from, -most, most)
end

-- The sea under her whole length, not under one point: the height it carries her at and how it tips her. A long hull bridges what a skiff climbs.
local function bed(sea: Sea, x: number, z: number, dx: number, dz: number, t: number): (number, number)
	local a, b, c = sea.height(x + dx, z + dz, t), sea.height(x, z, t), sea.height(x - dx, z - dz, t)
	return (a + b + c) / 3, a - c
end

-- One fixed step. Changes s in place; makes no tables.
function ShipSim.step(s: State, input: Input, sea: Sea, wind: Wind, dt: number)
	local hull = ShipConfig.Hulls[s.hull]
	local mods = s.mods
	local g = C.Gravity
	s.t += dt
	local t = s.t

	-- crew: sails and rudder take time, that is where the weight comes from
	local wanted = clamp(input.sail, 0, ShipConfig.MostSail)
	s.sail = towards(s.sail, wanted, dt / ShipConfig.SailLag)
	s.rudder += (clamp(input.rudder, -1, 1) - s.rudder) * (1 - exp(-dt / hull.rudderLag))
	s.brace = towards(s.brace, input.brace and 1 or 0, dt / ShipConfig.Combat.BraceFrom)

	-- a whirlpool's hold on her, asked for once and used below
	local gx, gz, twist, heave, tip, heel, carried, heavy, hold = 0, 0, 0, 0, 0, 0, 0, 0, 0
	if sea.drag and not s.aground then
		local ax, az = ShipSim.forward(s.yaw)
		gx, gz, twist, heave, tip, heel, carried, heavy, hold = (sea.drag :: any)(s.x, s.z, t, ax, az, mods.load or 0, hull.length * 0.42, s.u)
	end
	local h0 = sea.height(s.x, s.z, t)
	local sinks = 0 -- studs/s the water under her goes down the wall: she goes with it instead of dropping after it
	if carried > 0 and sea.current then
		local dx, dz = (sea.current :: any)(s.x, s.z, t)
		sinks = (sea.height(s.x + (dx + gx) * 0.2, s.z + (dz + gz) * 0.2, t) - h0) * 5
	end
	local slide = 1 - carried -- on a wall of water that spins, most of the slope only holds her in the turn

	-- the hull on the water: four pairs of points, each pushed up by how deep it sits
	local halfL, halfB = hull.length * 0.42, hull.beam * 0.36
	local n = C.Stations
	local lift, pitchPush, rollPush, wet, bowSlam, bowDeep = 0, 0, 0, 0, 0, 0
	local rest = hull.draft
	local reserve = C.Reserve * min(rest / C.ReserveDraft, 1) -- a skiff is no deeper than a bucket: she has none
	local foot = -rest * (1 - (hull.sit or C.Sit) - C.LoadDeep * (mods.load or 0))
	local lowest = math.huge
	for i = 1, n do
		local along = -1 + 2 * (i - 1) / (n - 1) -- -1 at the bow
		local pz = along * halfL
		for side = -1, 1, 2 do
			local px = side * halfB
			local wx, wy, wz = ShipSim.toWorld(s, px, foot, pz)
			local depth = sea.height(wx, wz, t) - wy
			local push = max(depth / rest, 0)
			push = min(push + reserve * max(push - C.ReserveFrom, 0) ^ 2, C.Most) -- her side widens upwards: the deeper she is pressed, the harder the sea lifts
			if i == 1 then
				bowDeep = max(bowDeep, depth / rest)
			end
			local v = s.vy - s.vp * along * halfL + s.vr * side * halfB
			if push > 0 then
				wet += 1
				if i == 1 and v < sinks and depth < rest * 1.4 then
					bowSlam = max(bowSlam, sinks - v)
				end
			end
			lift += push
			pitchPush -= push * along
			rollPush += push * side
			local floor = sea.ground(wx, wz)
			lowest = min(lowest, wy - floor)
		end
	end
	local prow = hull.prow
	if prow then -- what stands out ahead of her planks goes under last and is lifted like the rest
		local wx, wy, wz = ShipSim.toWorld(s, 0, prow.y, prow.z)
		local push = clamp((sea.height(wx, wz, t) - wy) / rest, 0, C.Most) * C.Prow
		lift += push
		pitchPush -= push * prow.z / halfL
	end
	local points = 2 * n
	wet /= points
	s.wet = wet

	-- The water moves, and she is part of it: it carries her up, over and down the far side, and only what is left over
	-- works on her springs and her damping. Without that a heavy hull lags behind each wave and runs under it.
	local fx, fz = ShipSim.forward(s.yaw)
	local rx, rz = -fz, fx
	local q, reach = C.Glance, halfL * C.Bed
	local ox, oz = (fx * s.u + rx * s.w) * q, (fz * s.u + rz * s.w) * q
	local m0, p0 = bed(sea, s.x - ox, s.z - oz, fx * reach, fz * reach, t - q)
	local m1, p1 = bed(sea, s.x, s.z, fx * reach, fz * reach, t)
	local m2, p2 = bed(sea, s.x + ox, s.z + oz, fx * reach, fz * reach, t + q)
	local rise = (m2 - m0) / (2 * q) + sinks
	local slopeF = p1 / (2 * reach)
	local tips = (p2 - p0) / (2 * q) / (2 * reach) / (1 + slopeF * slopeF) -- radians/s the sea under her turns
	local late = clamp((hull.length - C.LateFrom) / (C.LateFull - C.LateFrom), 0, 1) -- a long hull is slow to tip: her bow hangs over the far side of a crest, then drives into the next
	local small = min(hull.length / C.LateFrom, 1) ^ 2 -- a skiff is quick enough by herself
	local led = small * (1 - late * C.Late) -- how much of the sea's tipping takes her along
	local deep = s.vy < rise and max(lift / points - C.DeepFrom, 0) * C.Deep or 0
	s.vy += (m2 - 2 * m1 + m0) / (q * q) * C.Carry * small * wet * dt
	s.vp += (p2 - 2 * p1 + p0) / (q * q) / (2 * reach) * C.CarryPitch * led * wet * dt
	-- a light boat that flew off a great wave is caught over several steps, never in one
	s.vy += min(g * (lift / points * C.Buoyancy - 1 - (hull.falls or C.AirWeight) * (1 - wet)) - (s.vy - rise) * C.HeaveDamping * (wet * 2 + deep), C.Catch) * dt
	local inertia = 0.34 -- radius of gyration squared over half length squared
	s.vp += (g * pitchPush / points / (halfL * inertia * 2.2) - (s.vp - tips * led * min(wet * 1.4, 1)) * C.PitchDamping * (0.35 + wet) - g * 0.74 / rest * late * C.Level * s.pitch) * dt
	local windLean = 0
	local offBow = math.acos(clamp(-(wind.x * fx + wind.z * fz), -1, 1))
	local set = stage(s.sail, "set") * (mods.sails or 1)
	windLean = (wind.x * rx + wind.z * rz) * C.HeelWind * set * wind.strength * (hull.rowed and 0 or 1)
	local lean = -windLean + clamp(s.u * s.r * C.HeelTurn, -C.HeelMost, C.HeelMost) * -1
	-- roll is softer than pitch: the points give the wave's slope, the lean moves the rest position
	local list = (mods.list or 0) * (g / (rest * 2.4) + 0.77) -- the push that holds a flooded hull at that angle
	s.vr += (g * rollPush / points / (halfB * 2.4) + list + (lean - s.roll * 0.35) * 2.2 - s.vr * C.RollDamping * (0.35 + wet)) * dt

	-- slam: the bow falls into the next wave
	s.slam = max(0, s.slam - dt * 2.5 / hull.length ^ 0.5 * 10) -- a long hull takes longer to shake it off
	s.u -= s.u * s.slam * C.SlamHold * dt -- she stands for a moment,
	if s.vp > 0 then
		s.vp *= exp(-s.slam * C.SlamDip * dt) -- and her bow stays down before it lifts
	else
		s.vp *= exp(-s.slam * late * C.SlamStop * dt) -- a great hull is stopped short by the sea she falls on,
	end
	s.vp += s.slam * late * C.Shudder * math.sin(t * C.Shakes) * dt -- and shudders from end to end
	if bowSlam > C.SlamSpeed then
		local hit = clamp((bowSlam - C.SlamSpeed) / C.SlamSpeed, 0, 1)
		if hit > s.slam + 0.15 then
			s.u *= 1 - C.SlamLoss * hit
			s.slam = hit
		end
	end

	-- the bow goes under at the foot of a wave, shoulders the water and comes up again
	local under = clamp((bowDeep - C.DigFrom) / (C.DigFull - C.DigFrom), 0, 1) * clamp(s.u / (hull.speed * 0.35), 0, 1)
	s.dig += (under - s.dig) * (1 - exp(-dt * (under > s.dig and 9 or 2.2)))
	s.u -= s.u * s.dig * C.DigDrag * dt

	-- way: the wind's push against drag, plus the pull of the wave face
	local power = hull.speed * stage(s.sail, "speed") * (hull.rowed and 1 or (windShare(offBow) * (1 - hold) + hold) * (0.75 + 0.25 * min(wind.strength, 1.5)))
	if hull.rowed then -- she runs on in the pull and sinks back while the blades return; her bow lifts and drops with it
		local beat = math.sin(t / ShipConfig.Oars.Round * 2 * math.pi) * min(s.sail, 1) * (1 - s.brace)
		power *= 1 + ShipConfig.Oars.Surge * beat
		s.vp += ShipConfig.Oars.Nod * beat * wet * dt
	end
	power *= (mods.speed or 1) * (mods.sails or 1)
	power *= 1 - (1 - ShipConfig.Combat.BraceSpeed) * s.brace
	local grip = wet > 0.4 and 1 or C.AirDrag
	local rate = power > s.u and hull.accel * (mods.accel or 1) or hull.drag * (1 + (mods.drag or 0))
	s.u += (power - s.u) * rate * grip * dt
	-- a climb slows her to a crawl but never throws her back
	local pull = slopeF > 0 and clamp(s.u / (hull.speed * 0.4), 0, 1) or 1
	local along = slopeF > 0 and (mods.slope or 1) or C.Surf -- a good keel climbs easier; every hull runs
	s.u -= slopeF * g * C.SlopePull * slide * along * grip * pull * dt * 0.35
	s.u -= abs(s.r) * s.u * 0.22 * dt -- turning scrubs speed

	-- rudder: needs way to bite; heavy to start, heavy to stop
	local bite = clamp(s.u / (hull.speed * 0.22), -0.4, 1)
	local turn = -s.rudder * hull.turn * stage(s.sail, "turn") * max(bite, 0.18) * (mods.turn or 1)
	s.r += (turn - s.r) * (1 - exp(-dt / (hull.turnLag * (1 + heavy))))
	-- a wave on the quarter pushes the head round a little
	local cross = (sea.height(s.x + rx * halfB, s.z + rz * halfB, t) - sea.height(s.x - rx * halfB, s.z - rz * halfB, t)) / (2 * halfB)
	s.r += cross * slide * 0.05 * dt * wet

	-- in a turn the hull keeps some of its old way and slides
	s.w += (s.u * s.r * 0.9 - cross * slide * g * 0.10 - s.w * hull.sway) * dt

	-- sand: the keel drags; on a falling tide the ship is simply left there
	s.aground = false
	if lowest < 0 then
		s.aground = true
		local dig = min(-lowest, 3)
		local keep = exp(-C.GroundGrip * dig * dt)
		s.u *= keep
		s.w *= keep
		s.r *= keep
		s.vy += g * dig * 1.6 * dt
		s.vy *= exp(-6 * dt)
		s.vp *= exp(-3 * dt)
		s.vr *= exp(-3 * dt)
	end

	local cx, cz = 0, 0
	if mods.held then -- at anchor: the sea lifts and rocks her, but carries her nowhere
		local keep = exp(-C.AnchorGrip * dt)
		s.u *= keep
		s.w *= keep
		s.r *= keep
	elseif sea.current then
		cx, cz = (sea.current :: any)(s.x, s.z, t)
		cx *= s.aground and 0 or 1
		cz *= s.aground and 0 or 1
	end
	if sea.drag and not s.aground then
		cx, cz = cx + gx, cz + gz
		s.yaw += twist * dt
		s.vy += heave * dt
		s.vp += tip * dt
		s.vr += heel * max(0, 1 - abs(s.roll) / C.HeelRoom) * dt -- the further over she lies, the less the race can add
	end
	s.x += (fx * s.u + rx * s.w + cx) * dt
	s.z += (fz * s.u + rz * s.w + cz) * dt
	s.y += s.vy * dt
	s.yaw += s.r * dt
	s.pitch = clamp(s.pitch + s.vp * dt, -1, 1)
	s.roll = clamp(s.roll + s.vr * dt, -C.Capsize, C.Capsize)
	if sea.keep then -- walled water (a harbour): no part of her stays in the quay
		(sea.keep :: any)(s, hull.length, hull.beam)
	end
end

-- What the server sends ten times a second: 15 numbers. mods travel only when they change.
function ShipSim.pack(s: State): { number }
	return { s.t, s.x, s.y, s.z, s.yaw, s.pitch, s.roll, s.u, s.w, s.vy, s.r, s.vp, s.vr, s.sail, s.rudder }
end

function ShipSim.unpack(s: State, p: { number })
	s.t, s.x, s.y, s.z, s.yaw, s.pitch, s.roll = p[1], p[2], p[3], p[4], p[5], p[6], p[7]
	s.u, s.w, s.vy, s.r, s.vp, s.vr, s.sail, s.rudder = p[8], p[9], p[10], p[11], p[12], p[13], p[14], p[15]
end

function ShipSim.speed(s: State): number
	return sqrt(s.u * s.u + s.w * s.w)
end

return ShipSim

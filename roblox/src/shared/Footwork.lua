--!strict
-- Purpose: where a moving body puts its feet and how its weight follows: feet that stay on their spot in the world,
--   steps that close a stop or a turn, springs for lean, hips and knees. Pure maths, no instances.
-- Dependencies: AnimConfig (Loco.Feet, Loco.Weight).
-- Public: Footwork.new() -> State; Footwork.weight(s, dt, frame) -> (); Footwork.feet(s, dt, frame, gait) -> ();
--   Footwork.free(s); Footwork.touch(s, impact, moving). Locomotion is the only caller.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig")) :: any
local FC, WC = CFG.Loco.Feet, CFG.Loco.Weight
local TAU = math.pi * 2
local SUBSTEP = 1 / 120 -- springs are stepped at least this finely, so 30 and 144 pictures a second feel alike

local Footwork = {}

export type Foot = {
	side: number, -- 1 right, -1 left
	x: number, z: number, -- where it is shown (world studs)
	up: number, toe: number, -- height over its ground and heel lift (body studs, degrees)
	ox: number, oz: number, ou: number, ot: number, -- what is left of the gap to the stride's own path
	vx: number, vz: number, vu: number, vt: number,
	down: boolean, load: number, -- it carries weight and stays on its spot; the same, eased
	yaw: number, -- the way it points (world, radians)
	ground: number, pitch: number, -- its ground against the body's floor (studs), its slope toward the toes (degrees)
	floor: number, floorTo: number, pitchTo: number, sampled: boolean, -- height of that ground, as the height a body standing on it has
	step: number, -- 0..1 through a step on the spot, -1 none
	sx: number, sz: number, su: number, st: number, sy: number, sw: number, len: number, -- where that step began (sy: the way it pointed), how far it turns by now, its seconds
	due: number, -- seconds it has stood off its place
}
export type State = {
	R: Foot, L: Foot, order: { Foot }, live: boolean, gait: boolean, phase: number,
	leanX: number, leanZ: number, leanVX: number, leanVZ: number, -- world, degrees toward the acceleration
	shiftX: number, shiftZ: number, shiftVX: number, shiftVZ: number, -- world, studs the hips trail the body
	dip: number, dipV: number, push: number, -- studs the knees give
	hip: number, hipV: number, chest: number, chestV: number, -- headings (world, radians)
	lastVX: number, lastVZ: number, lastAX: number, lastAZ: number, lastRootY: number?, stairs: number, primed: boolean, speed0: number, push: number, stood: boolean,
	come: { [number]: { number } }?, -- where the feet were seen in the air, for the landing: right, back (studs from the body), up, heel (degrees)
}
-- One frame of the body in the world, filled by Locomotion and used again every frame.
export type Frame = {
	x: number, y: number, z: number, yaw: number, scale: number,
	point: number, face: number, -- headings of the feet: on the move, and standing at home
	rx: number, rz: number, bx: number, bz: number, -- right and back in the world
	vx: number, vz: number, speed: number, grounded: boolean, dashing: boolean,
	aim: number, -- 0 free .. 1 the hips stay exactly under the aim
	own: number, -- 0..1 how much of the body this layer has
	ground: ((x: number, z: number, y: number) -> (number?, Vector3?))?, -- how much higher a body would stand there
	tilts: boolean?, -- the ground itself moves (a deck): it is looked at anew every frame
	onFoot: ((side: number, x: number, z: number, y: number, kind: string, strength: number) -> ())?,
}
-- The stride's wish for both feet, filled by Locomotion.
export type Gait = {
	phase: number, duty: number, swing: number, -- seconds one swing lasts
	alongX: number, alongZ: number, contact: number, front: number,
	R: { x: number, z: number, up: number, toe: number, u: number, ahead: number, homeX: number, homeZ: number, homeUp: number },
	L: { x: number, z: number, up: number, toe: number, u: number, ahead: number, homeX: number, homeZ: number, homeUp: number },
}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function wrap(a: number): number
	return (a + math.pi) % TAU - math.pi
end

local function newFoot(side: number): Foot
	return { side = side, x = 0, z = 0, up = 0, toe = 0, ox = 0, oz = 0, ou = 0, ot = 0, vx = 0, vz = 0, vu = 0, vt = 0,
		down = false, load = 0, yaw = 0, ground = 0, pitch = 0, floor = 0, floorTo = 0, pitchTo = 0, sampled = false,
		step = -1, sx = 0, sz = 0, su = 0, st = 0, sy = 0, sw = 0, len = 0.2, due = 0 }
end

function Footwork.new(): State
	local r, l = newFoot(1), newFoot(-1)
	return { R = r, L = l, order = { r, l }, live = false, gait = false, phase = 0,
		leanX = 0, leanZ = 0, leanVX = 0, leanVZ = 0, shiftX = 0, shiftZ = 0, shiftVX = 0, shiftVZ = 0,
		dip = 0, dipV = 0, push = 0, hip = 0, hipV = 0, chest = 0, chestV = 0,
		lastVX = 0, lastVZ = 0, lastAX = 0, lastAZ = 0, lastRootY = nil, stairs = 0, stood = false, primed = false, speed0 = 0 }
end

-- The feet belong to someone else for now (a dash, a wall, the air): forget their spots.
function Footwork.free(s: State)
	s.live = false
end

---------------------------------------------------------------------------
-- Weight
---------------------------------------------------------------------------
-- A landing at `impact` studs/s pushes the knees down; on the move part of it rolls into the next stride.
function Footwork.touch(s: State, impact: number, moving: number)
	s.push += math.min(impact, WC.DipMost) * WC.DipKick * (1 - WC.DipMoving * moving)
end

-- a heading that follows another with some give; returns heading, speed
local function follow(at: number, v: number, to: number, w: number, z: number, dt: number): (number, number)
	v += (w * w * wrap(to - at) - 2 * z * w * v) * dt
	return at + v * dt, v
end

function Footwork.weight(s: State, dt: number, f: Frame)
	if not s.primed then
		s.primed = true
		s.hip, s.chest, s.lastVX, s.lastVZ = f.yaw, f.yaw, f.vx, f.vz
	end
	-- speeding up tips the body toward it and leaves the hips behind; braking does the opposite
	local dvx, dvz = f.vx - s.lastVX, f.vz - s.lastVZ
	s.lastVX, s.lastVZ = f.vx, f.vz
	local jolt = math.sqrt(dvx * dvx + dvz * dvz)
	local grip = if f.dashing then 0 elseif f.grounded then 1 else WC.AirGrip
	-- (a dash or a teleport is no push of the legs)
	if jolt > WC.JoltMost then grip *= WC.JoltMost / jolt end
	dvx, dvz = dvx * grip, dvz * grip
	s.leanVX += dvx * WC.LeanKick
	s.leanVZ += dvz * WC.LeanKick
	s.shiftVX -= dvx * WC.ShiftKick
	s.shiftVZ -= dvz * WC.ShiftKick
	local steps = math.clamp(math.ceil(dt / SUBSTEP), 1, 12)
	local h = math.min(dt, 0.1) / steps
	local lw, lz, sw, sz, dw, dz = WC.LeanRate, WC.LeanDamp, WC.ShiftRate, WC.ShiftDamp, WC.DipRate, WC.DipDamp
	local hw = WC.HipRate + (WC.AimRate - WC.HipRate) * f.aim
	local cw = WC.ChestRate + (WC.AimRate - WC.ChestRate) * f.aim
	for _ = 1, steps do
		s.leanVX -= (lw * lw * s.leanX + 2 * lz * lw * s.leanVX) * h
		s.leanVZ -= (lw * lw * s.leanZ + 2 * lz * lw * s.leanVZ) * h
		s.leanX += s.leanVX * h
		s.leanZ += s.leanVZ * h
		s.shiftVX -= (sw * sw * s.shiftX + 2 * sz * sw * s.shiftVX) * h
		s.shiftVZ -= (sw * sw * s.shiftZ + 2 * sz * sw * s.shiftVZ) * h
		s.shiftX += s.shiftVX * h
		s.shiftZ += s.shiftVZ * h
		local part = s.push * (1 - math.exp(-WC.DipSoft * h)) -- the ground takes a few hundredths of a second to push back, not one frame
		s.push -= part
		s.dipV += part
		s.dipV -= (dw * dw * s.dip + 2 * dz * dw * s.dipV) * h
		s.dip += s.dipV * h
		s.hip, s.hipV = follow(s.hip, s.hipV, f.yaw, hw, WC.TurnDamp, h)
		s.chest, s.chestV = follow(s.chest, s.chestV, f.yaw, cw, WC.TurnDamp, h)
	end
	-- the hips never trail further than a body can wind up
	local most = WC.HipMost
	local lag = wrap(s.hip - f.yaw)
	if math.abs(lag) > most then
		s.hip = f.yaw + math.clamp(lag, -most, most)
	end
	local twist = wrap(s.chest - s.hip)
	if math.abs(twist) > WC.TwistMost then
		s.chest = s.hip + math.clamp(twist, -WC.TwistMost, WC.TwistMost)
	end
	-- stairs lift the body at once: the hips take a moment to follow
	local last = s.lastRootY
	if last and f.grounded and s.stood and not f.dashing then -- (coming out of the air is a landing, no step)
		local hop = f.y - last
		-- (what a slope gives per frame passes; a jump in height is a step)
		if math.abs(hop) > f.speed * dt * 0.9 + 0.04 and math.abs(hop) < 2.2 then
			s.stairs = math.clamp(s.stairs - hop, -WC.StairMost, WC.StairMost)
		end
	end
	s.lastRootY, s.stood = f.y, f.grounded
	s.stairs *= math.exp(-WC.StairRate * dt)
end

---------------------------------------------------------------------------
-- Feet
---------------------------------------------------------------------------
-- the ground under a spot, against the floor the body stands on
local function sample(ft: Foot, f: Frame, x: number, z: number)
	ft.sampled = true
	ft.floorTo, ft.pitchTo = f.y, 0
	local ground = f.ground
	if not ground then return end
	local dy, n = ground(x, z, f.y)
	if not dy then return end
	ft.floorTo = f.y + math.clamp(dy, -FC.GroundDown * f.scale, FC.GroundUp * f.scale)
	local pitch = 0
	if n then
		local fx, fz = -math.sin(ft.yaw), -math.cos(ft.yaw)
		pitch = math.deg(math.atan2(-(n.X * fx + n.Z * fz), math.max(n.Y, 0.2)))
	end
	ft.pitchTo = math.clamp(pitch, -FC.PitchMost, FC.PitchMost)
end

-- A step on the spot goes round the body, not through it, and lands in the new direction, however far that is by then.
-- Returns where it ends, the way it points there, and where it is at k (0..1).
local function round(ft: Foot, f: Frame, hx: number, hz: number, k: number): (number, number, number, number, number)
	-- (past half a turn it goes on the same way round)
	local turn = ft.sw + wrap(f.face - ft.sy - ft.sw)
	ft.sw = turn
	local rest = turn - math.clamp(turn, -FC.StepTurn, FC.StepTurn)
	local c, s = math.cos(-rest), math.sin(-rest)
	local dx, dz = hx - f.x, hz - f.z
	local ex, ez = dx * c + dz * s, dz * c - dx * s
	local ax, az = ft.sx - f.x, ft.sz - f.z
	local r0, r1 = math.sqrt(ax * ax + az * az), math.sqrt(ex * ex + ez * ez)
	local straightX, straightZ = ax + (ex - ax) * k, az + (ez - az) * k
	-- (only a turn goes round: a sideways or long step is a straight one)
	local bend = smooth((math.abs(turn) - 0.3) / 0.5) * smooth((r1 * 2.2 - r0) / math.max(r1, 0.1))
	if bend > 0 then
		local a0 = math.atan2(ax, az)
		local way = turn - rest
		local a = a0 + (way + wrap(math.atan2(ex, ez) - a0 - way)) * k
		local r = r0 + (r1 - r0) * k
		straightX += (math.sin(a) * r - straightX) * bend
		straightZ += (math.cos(a) * r - straightZ) * bend
	end
	return f.x + ex, f.z + ez, f.face - rest, f.x + straightX, f.z + straightZ
end

local function decay(o: number, v: number, w: number, dt: number): (number, number)
	-- critically damped, solved exactly: no wobble at any frame rate
	local e = math.exp(-w * dt)
	local k = v + w * o
	return (o + k * dt) * e, (v - k * w * dt) * e
end

local function say(f: Frame, ft: Foot, kind: string, strength: number)
	local onFoot = f.onFoot
	if onFoot then onFoot(ft.side, ft.x, ft.z, ft.floorTo, kind, strength) end
end

-- Moves both feet one frame on. Afterwards foot.x, z, up, toe, ground and pitch are what to show.
function Footwork.feet(s: State, dt: number, f: Frame, g: Gait)
	local sc = f.scale
	local fresh = not s.live
	local wasGait = s.gait
	local slowing = f.speed < FC.StopSpeed and f.speed <= s.speed0 + 1e-3
	local gait = if s.gait and not fresh then not slowing else f.speed > FC.GoSpeed and not slowing
	s.speed0 = f.speed
	s.gait, s.live = gait, true

	local begun = gait and not wasGait and not fresh
	-- the way of the stride in the world, and how it swung round since the last frame
	local ax, az = f.rx * g.alongX + f.bx * g.alongZ, f.rz * g.alongX + f.bz * g.alongZ
	local dax, daz = ax - s.lastAX, az - s.lastAZ
	s.lastAX, s.lastAZ = ax, az
	for i, ft in s.order do
		local w = if ft.side > 0 then g.R else g.L
		-- the wish, in the world
		local gx = f.x + (f.rx * w.x + f.bx * w.z) * sc
		local gz = f.z + (f.rz * w.x + f.bz * w.z) * sc
		local hx = f.x + (f.rx * w.homeX + f.bx * w.homeZ) * sc
		local hz = f.z + (f.rz * w.homeX + f.bz * w.homeZ) * sc
		if fresh then
			ft.ox, ft.oz, ft.ou, ft.ot, ft.vx, ft.vz, ft.vu, ft.vt = 0, 0, 0, 0, 0, 0, 0, 0
			ft.x, ft.z = if gait then gx else hx, if gait then gz else hz
			local a = if s.come then s.come[ft.side] else nil
			if a and not gait then
				ft.x = math.clamp(f.x + f.rx * a[1] + f.bx * a[2], hx - 0.4 * sc, hx + 0.4 * sc)
				ft.z = math.clamp(f.z + f.rz * a[1] + f.bz * a[2], hz - 0.4 * sc, hz + 0.4 * sc)
			elseif a then -- out of the air: the stride begins with the foot where it is seen, not where it ought to be
				ft.ox = math.clamp(f.x + f.rx * a[1] + f.bx * a[2] - gx, -FC.Slack * sc, FC.Slack * sc)
				ft.oz = math.clamp(f.z + f.rz * a[1] + f.bz * a[2] - gz, -FC.Slack * sc, FC.Slack * sc)
				ft.x, ft.z = gx + ft.ox, gz + ft.oz
				ft.ou, ft.ot = math.clamp(a[3], 0, 0.8) - w.up, a[4] - w.toe
			end
			ft.up, ft.toe, ft.step, ft.due, ft.yaw = if a then math.clamp(a[3], 0, 0.8) else 0, if a then a[4] else 0, -1, 0, if gait then f.point else f.face
			ft.down = if gait then w.u < g.duty else true
			sample(ft, f, ft.x, ft.z)
			ft.floor, ft.pitch = ft.floorTo, ft.pitchTo
		end
		if gait then
			ft.step = -1
			if begun then
				-- the stride takes over from wherever the foot stands
				ft.ox, ft.oz, ft.ou, ft.ot = ft.x - gx, ft.z - gz, ft.up - w.up, ft.toe - w.toe
				ft.vx, ft.vz, ft.vu, ft.vt = 0, 0, 0, 0
				ft.down = false
				if w.u < g.duty then ft.down = true end
			end
			local rate = FC.Settle / math.max(g.swing, 0.12)
			if w.u < g.duty then
				if not ft.down then
					-- touchdown: here it is and here it stays
					ft.down = true
					ft.x, ft.z = gx + ft.ox, gz + ft.oz
					if not ft.sampled then sample(ft, f, ft.x, ft.z) end
					say(f, ft, "step", math.clamp(f.speed / 25, 0.25, 1))
				end
				local ox, oz = ft.x - gx, ft.z - gz
				local off = math.sqrt(ox * ox + oz * oz) / sc
				if off > FC.Slack then
					-- the body left this foot behind: it slips along at the end of its reach
					local k = FC.Slack / off
					ox, oz = ox * k, oz * k
					ft.x, ft.z = gx + ox, gz + oz
				end
				ft.ox, ft.oz, ft.vx, ft.vz = ox, oz, 0, 0
			else
				if ft.down then
					ft.down, ft.sampled = false, false
					say(f, ft, "push", math.clamp(f.speed / 25, 0.25, 1))
				end
				-- a foot in the air bends its path to the new way instead of jumping onto it
				if not begun then
					ft.ox -= dax * w.ahead * sc
					ft.oz -= daz * w.ahead * sc
				end
				ft.ox, ft.vx = decay(ft.ox, ft.vx, rate, dt)
				ft.oz, ft.vz = decay(ft.oz, ft.vz, rate, dt)
				ft.x, ft.z = gx + ft.ox, gz + ft.oz
				local v = (w.u - g.duty) / (1 - g.duty)
				if v > 0.5 and not ft.sampled then
					-- look where it will come down: the front of the stride, plus the way still to go
					local left = (1 - v) * g.swing
					local lx = f.x + f.vx * left + (f.rx * (w.homeX + g.alongX * g.front) + f.bx * (w.homeZ + g.alongZ * g.front)) * sc
					local lz = f.z + f.vz * left + (f.rz * (w.homeX + g.alongX * g.front) + f.bz * (w.homeZ + g.alongZ * g.front)) * sc
					sample(ft, f, lx, lz)
				end
			end
			ft.ou, ft.vu = decay(ft.ou, ft.vu, rate, dt)
			ft.ot, ft.vt = decay(ft.ot, ft.vt, rate, dt)
			ft.up, ft.toe = math.max(0, w.up + ft.ou), w.toe + ft.ot
			ft.due = 0
			local turn = wrap(f.point - ft.yaw)
			if not ft.down then ft.yaw += turn * (1 - math.exp(-20 * dt)) end
		else
			local other = s.order[3 - i]
			if wasGait and not fresh then
				-- the stride ended: a foot in the air comes down at home, one on the ground waits its turn
				if ft.down then
					ft.step = -1
				else
					ft.step, ft.len = 0, FC.StepTime * 0.9
					ft.sx, ft.sz, ft.su, ft.st, ft.sy, ft.sw = ft.x, ft.z, ft.up, ft.toe, ft.yaw, 0
				end
				ft.due = 0
			end
			if ft.step >= 0 then
				ft.step = math.min(1, ft.step + dt / ft.len)
				local k = smooth(ft.step)
				local ex, ez, face, px, pz = round(ft, f, hx, hz, k)
				ft.x, ft.z = px, pz
				local dx, dz = ex - ft.sx, ez - ft.sz
				local far = math.min(1, math.sqrt(dx * dx + dz * dz) / sc)
				local arc = math.sin(math.pi * ft.step ^ 0.85)
				ft.up = ft.su * (1 - k) + (FC.StepLift + FC.StepLiftFar * far) * arc
				ft.toe = ft.st * (1 - smooth(ft.step * 1.6)) + (10 + 16 * far) * math.sin(math.pi * math.min(1, ft.step * 1.5))
				ft.yaw = ft.sy + (ft.sw + wrap(face - ft.sy - ft.sw)) * k
				if ft.step > 0.4 and not ft.sampled then sample(ft, f, ex, ez) end
				if ft.step >= 1 then
					ft.step, ft.down, ft.due, ft.up, ft.toe = -1, true, 0, 0, 0
					ft.yaw = face
					say(f, ft, "step", 0.2 + 0.15 * far)
				end
			else
				local settle = 1 - math.exp(-14 * dt)
				ft.up -= ft.up * settle
				ft.toe -= ft.toe * settle
				local dx, dz = hx - ft.x, hz - ft.z
				local off = math.sqrt(dx * dx + dz * dz) / sc
				local swing = wrap(f.face - ft.yaw)
				local turned = math.abs(swing)
				local tidy = off > FC.Tidy or turned > FC.TidyTurn
				ft.due = if tidy then ft.due + dt else 0
				local must = off > FC.Off or turned > FC.OffTurn
				-- (the wider the body turns, the sooner the second foot follows, so the legs never wind round each other)
				local spun = smooth((turned - 0.8) / 0.8)
				local waits = other.step >= 0 and other.step < 0.75 - 0.55 * spun and (off < FC.OffBoth or spun > 0)
				-- (the foot on the outside of a turn goes first, the other lands beside it)
				if turned > FC.OffTurn and swing * ft.side < 0 and other.step < 0 and math.abs(wrap(f.face - other.yaw)) > FC.OffTurn then waits = true end
				if (must or ft.due > FC.TidyAfter) and not waits then
					ft.step, ft.down, ft.sampled = 0, false, false
					ft.len = FC.StepTime * (if off > FC.OffBoth and spun == 0 then 0.7 else 1)
					ft.sx, ft.sz, ft.su, ft.st, ft.sy, ft.sw = ft.x, ft.z, ft.up, ft.toe, ft.yaw, 0
				end
				if w.homeUp > 0 then ft.up = math.max(ft.up, w.homeUp) end
			end
		end
		local k = 1 - math.exp(-(if ft.down then 30 else 16) * dt)
		ft.load += ((if ft.down then 1 else 0) - ft.load) * k
		if f.tilts then sample(ft, f, ft.x, ft.z) end
		if not f.ground then ft.floorTo = f.y ft.floor = f.y end
		ft.floor += (ft.floorTo - ft.floor) * k
		ft.ground = math.clamp((ft.floor - f.y) / sc, -FC.GroundDown - 0.3, FC.GroundUp + 0.3)
		ft.pitch += (ft.pitchTo - ft.pitch) * k
	end
end

-- Where in its cycle a stride starts from standing feet: the foot further back leaves first.
function Footwork.startPhase(s: State, f: Frame, g: Gait): number
	local ax, az = f.rx * g.alongX + f.bx * g.alongZ, f.rz * g.alongX + f.bz * g.alongZ
	local r = (s.R.x - f.x) * ax + (s.R.z - f.z) * az
	local l = (s.L.x - f.x) * ax + (s.L.z - f.z) * az
	-- a foot already in the air goes on in the air
	if s.R.step >= 0 then r = -math.huge elseif s.L.step >= 0 then l = -math.huge end
	-- the leaving foot is a little way into its swing (its u), the other carries
	local u = math.max(g.duty, 0.5) + 0.08
	return ((if r <= l then u else u + 0.5) + 0.25) % 1 * TAU
end

return Footwork

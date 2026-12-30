-- Elysium: Movement installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[MovementInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.Footwork', class = 'ModuleScript', source = [=[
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
	dip: number, dipV: number, -- studs the knees give
	hip: number, hipV: number, chest: number, chestV: number, -- headings (world, radians)
	lastVX: number, lastVZ: number, lastAX: number, lastAZ: number, lastRootY: number?, stairs: number, primed: boolean, speed0: number,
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
		dip = 0, dipV = 0, hip = 0, hipV = 0, chest = 0, chestV = 0,
		lastVX = 0, lastVZ = 0, lastAX = 0, lastAZ = 0, lastRootY = nil, stairs = 0, primed = false, speed0 = 0 }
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
	s.dipV += math.min(impact, WC.DipMost) * WC.DipKick * (1 - WC.DipMoving * moving)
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
	if last and f.grounded and not f.dashing then
		local hop = f.y - last
		-- (what a slope gives per frame passes; a jump in height is a step)
		if math.abs(hop) > f.speed * dt * 0.9 + 0.04 and math.abs(hop) < 2.2 then
			s.stairs = math.clamp(s.stairs - hop, -WC.StairMost, WC.StairMost)
		end
	end
	s.lastRootY = f.y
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
			ft.up, ft.toe, ft.step, ft.due, ft.yaw = 0, 0, -1, 0, if gait then f.point else f.face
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Footfall', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the one place that knows when a foot meets the ground on this client, and the dust it throws up.
-- Dependencies: ObjectPool, QualityService; WorldTouch if the grass is in. Client only, looks only.
-- Public: Footfall.fire(char, side, position, kind, strength); Footfall.On(fn) -> disconnect; Footfall.stats() -> { fired, puffs }.
--   kind: "step" | "push" | "land" | "skid" | "slide"; side: 1 right, -1 left; strength 0..1; position: on the ground.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService"))

local CFG = {
	-- grains per event at full strength, how far they spread, how big; steps below `from` strength raise nothing
	Kinds = {
		step = { grains = 3, from = 0.7, speed = 2, size = 0.7, up = 0.4 },
		push = { grains = 3, from = 0.7, speed = 3.5, size = 0.6, up = 0.5 },
		land = { grains = 14, from = 0.3, speed = 7, size = 1.1, up = 0.25 },
		skid = { grains = 9, from = 0.2, speed = 6, size = 1, up = 0.4 },
		slide = { grains = 4, from = 0, speed = 4, size = 0.9, up = 0.6 },
	},
	-- how much loose stuff lies on a ground (1 = dry earth); what is not named: 0.35
	Loose = {
		Ground = 1, Sand = 1.2, Mud = 0.35, Snow = 1.1, Grass = 0.3, LeafyGrass = 0.3, Rock = 0.5, Slate = 0.4, Basalt = 0.5,
		Sandstone = 0.7, Limestone = 0.6, Pavement = 0.4, Cobblestone = 0.45, Concrete = 0.35, Salt = 1, Glacier = 0.3, Ice = 0.25,
		Wood = 0.15, WoodPlanks = 0.15, Fabric = 0, Glass = 0, Metal = 0, Water = 0, Neon = 0, ForceField = 0,
	},
	Life = 0.55, -- seconds a puff lasts
	-- per quality level: how far from the camera, share of the grains, puffs alive at once
	Quality = {
		[0] = { far = 35, share = 0.35, live = 6 },
		[1] = { far = 55, share = 0.6, live = 12 },
		[2] = { far = 80, share = 1, live = 20 },
		[3] = { far = 110, share = 1, live = 28 },
	},
	SlideTouch = 0.2, -- seconds between two brushes of a slide through the grass
}

local Footfall = {}
type Listener = (char: Model, side: number, position: Vector3, kind: string, strength: number) -> ()
local listeners: { [number]: Listener } = {}
local nextId, live, fired, puffs = 0, 0, 0, 0
local lastTouch: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local pool = ObjectPool.new(function(): Instance
	local a = Instance.new("Attachment")
	a.Name = "FootDust"
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Enabled, e.Rate = false, 0
	e.Lifetime = NumberRange.new(CFG.Life * 0.6, CFG.Life)
	e.Drag, e.Acceleration = 6, Vector3.new(0, 1.2, 0)
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-60, 60)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(0.35, 0.8), NumberSequenceKeypoint.new(1, 1) })
	e.LightInfluence = 1
	e.Parent = a
	return a
end, 28)

local function groundColor(hit: RaycastResult): Color3
	if hit.Instance:IsA("Terrain") then
		local ok, c = pcall(function() return (hit.Instance :: Terrain):GetMaterialColor(hit.Material) end)
		return if ok then c else Color3.new(0.5, 0.45, 0.4)
	end
	return hit.Instance.Color
end

local function dust(char: Model, position: Vector3, kind: string, strength: number)
	local def = CFG.Kinds[kind]
	local q = CFG.Quality[QualityService.GetLevel()]
	if not def or strength < def.from or live >= q.live then return end
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - position).Magnitude > q.far then return end
	params.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(position + Vector3.new(0, 1, 0), Vector3.new(0, -3, 0), params)
	if not hit then return end
	local loose = CFG.Loose[hit.Material.Name] or 0.35
	local grains = math.floor(def.grains * loose * strength * q.share + 0.5)
	if grains < 1 then return end
	local a = pool:take() :: Attachment
	local e = a:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
	-- dust is the ground itself, a little paler
	e.Color = ColorSequence.new(groundColor(hit):Lerp(Color3.new(0.8, 0.77, 0.72), 0.35))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, def.size * 0.35), NumberSequenceKeypoint.new(1, def.size * (0.9 + strength * 0.5)) })
	e.Speed = NumberRange.new(def.speed * 0.4, def.speed * (0.6 + 0.4 * strength))
	e.SpreadAngle = Vector2.new(180 * (1 - def.up), 180 * (1 - def.up))
	a.Parent = workspace.Terrain
	a.WorldPosition = hit.Position + hit.Normal * 0.15
	e:Emit(grains)
	live += 1
	puffs += 1
	task.delay(CFG.Life + 0.1, function()
		live -= 1
		pool:give(a)
	end)
end

-- a slide lays the grass down along its way; everything else on foot bends it by itself
local function brush(char: Model, position: Vector3)
	local now = os.clock()
	if now - (lastTouch[char] or 0) < CFG.SlideTouch then return end
	lastTouch[char] = now
	local module = ReplicatedStorage:FindFirstChild("WorldTouch")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not module or not root then return end
	local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	if v.Magnitude < 1 then return end
	(require(module) :: any).send("Wind", position, { Size = 1.5, Strength = 0.4, Direction = v.Unit, Length = 8 })
end

function Footfall.fire(char: Model, side: number, position: Vector3, kind: string, strength: number)
	fired += 1
	dust(char, position, kind, strength)
	if kind == "slide" then brush(char, position) end
	for _, fn in listeners do
		task.spawn(fn, char, side, position, kind, strength)
	end
end

function Footfall.On(fn: Listener): () -> ()
	nextId += 1
	local id = nextId
	listeners[id] = fn
	return function() listeners[id] = nil end
end

function Footfall.stats(): { fired: number, puffs: number }
	return { fired = fired, puffs = puffs }
end

return Footfall
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.DeckLegs', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a body stands, walks, braces and slides on a deck that moves. Pure maths, no instances; everything in ship space
--   (planks: x to starboard, z aft), so feet stay on their plank however the ship sails.
-- Dependencies: none. CombatClient fills `Deck` from ShipClient.deck; Locomotion poses from `State`; DeckStand.slip asks `slide` for ShipClient.carry.
-- Public: DeckLegs.new() -> State; .step(s, dt, deck) -> State; .ground(s) -> (x, z, y) -> (number, Vector3);
--   .grab(s, right, shoulder, rest, holds, speed, dt) -> (Vector3?, number); .slide(s, slopeX, slopeZ, wantX, wantZ, free, x, z, floor, dt) -> (dx, dz); .CFG

local DeckLegs = {}

DeckLegs.CFG = {
	Gravity = 70, -- studs/s2 a body is judged by: Roblox's own 196 would hardly notice a wave (looks only)
	Feel = 14, -- how closely the push of the deck is followed (per second)
	LeanRate = 7.5, LeanDamp = 0.5, LeanMost = 0.3, -- the body finds its balance: radians/s, 1 = no swing past it, radians at most
	DragRate = 13, DragDamp = 0.5, Drag = 1.1, DragMost = 0.4, -- first the hips are left behind: studs per share of gravity
	Rough = 1.4, RoughOut = 0.55, -- how quickly a rough sea is noticed, and forgotten (per second)
	Wide = 0.27, Sink = 0.1, Short = 0.18, Arms = 0.8, -- in a rough sea: each foot further out, lower hips (studs), shorter strides, arms out
	Heel = 0.1, HeelFull = 0.42, HeelWide = 0.42, HeelSink = 0.42, HeelShort = 0.42, -- from this slope on the legs stand for it, and how: feet apart, hips low, short quick steps
	Uphill = 0.35, -- share of the slope the body leans against while walking up or down it
	Stagger = 0.105, StaggerAgain = 1.5, StaggerTime = 0.62, StaggerFar = 0.72, -- out of balance by this (radians) costs a catching step: seconds until the next, seconds it lasts, studs
	BraceIn = 11, BraceOut = 5, BraceWide = 0.36, BraceSink = 0.6, BraceLean = 13,
	HoldNear = 1.86, HoldRough = 0.3, HoldIn = 9, HoldOut = 7, -- a hand finds a rail or rope this near when the sea is this rough
	HoldLean = 9, HoldHip = 0.16, -- degrees and studs the body goes out to its hold
	HoldMoving = 5, -- studs/s: faster than this nobody holds on, except while bracing or sliding
	-- the rule: too steep to stand (switch: ReplicatedStorage attribute DeckSlide, see DeckStand.slip)
	SlideFrom = math.rad(22), SlideTo = math.rad(12), SlideAfter = 0.4, -- radians of felt slope, and how long it has to last
	SlidePull = 34, SlideMost = 13, SlideSteer = 0.45, SlideGrip = 30, -- studs/s2, studs/s, share of the player's own speed that still steers, how fast it stops
	SlideEdge = 0.1, -- studs from the rail at which it catches you
	TiltMost = 17, TiltSlide = 24, -- degrees the body leans at most, on its feet and sliding
	SlideSink = 0.5, SlideLean = 0.12, SlideSplit = 0.62, SlideIn = 9, SlideOut = 5,
}
local C = DeckLegs.CFG

export type Floor = { x0: number, x1: number, z0: number, z1: number, y: number }
-- Something to hold on to, a line from a to b in ship space: a rail, a shroud, a mast.
export type Hold = { ax: number, ay: number, az: number, bx: number, by: number, bz: number }
export type Deck = {
	x: number, z: number, yaw: number, -- the body on its planks; yaw against the ship's
	upX: number, upZ: number, -- the world's up seen from the ship: how much higher the deck gets per stud to starboard, and aft
	feltX: number, feltZ: number, -- the same as it is felt (without the bank of a whirlpool's wall)
	vx: number, vz: number, -- studs/s over the planks, by the player's own legs
	liftX: number, liftY: number, liftZ: number, -- speed of the plank underfoot in the world, turned to the ship's heading
	brace: boolean, grounded: boolean,
}
export type State = {
	x: number, z: number, upX: number, upZ: number, slidX: number, slidZ: number, -- slid: studs carried off by sliding, no steps were made for them
	lastX: number, lastY: number, lastZ: number, seen: boolean,
	pushX: number, pushY: number, pushZ: number, -- acceleration of the plank in shares of gravity, softened
	leanX: number, leanZ: number, leanVX: number, leanVZ: number, -- ship space, radians the body leans to starboard and aft
	dragX: number, dragZ: number, dragVX: number, dragVZ: number,
	rough: number, brace: number, uphill: number,
	stag: number, stagX: number, stagZ: number, stagPow: number, rest: number,
	steepFor: number, sliding: boolean, caught: number, slide: number, slideVX: number, slideVZ: number, slopeX: number, slopeZ: number,
	holdR: number, holdL: number, spotR: Vector3?, spotL: Vector3?,
	-- what Locomotion reads, in body space (right, back), studs and degrees
	tiltF: number, tiltR: number, hipX: number, hipZ: number, stepX: number, stepZ: number, wide: number, sink: number, short: number,
	arms: number, fling: number, high: number, splitX: number, splitZ: number, crouch: number,
	sideR: number, -- how much higher the deck is per stud to the body's right
}

function DeckLegs.new(): State
	return {
		x = 0, z = 0, upX = 0, upZ = 0, slidX = 0, slidZ = 0, lastX = 0, lastY = 0, lastZ = 0, seen = false,
		pushX = 0, pushY = 0, pushZ = 0, leanX = 0, leanZ = 0, leanVX = 0, leanVZ = 0, dragX = 0, dragZ = 0, dragVX = 0, dragVZ = 0,
		rough = 0, brace = 0, uphill = 0, stag = 0, stagX = 0, stagZ = 0, stagPow = 0, rest = 0,
		steepFor = 0, sliding = false, caught = 0, slide = 0, slideVX = 0, slideVZ = 0, slopeX = 0, slopeZ = 0, holdR = 0, holdL = 0, spotR = nil, spotL = nil,
		tiltF = 0, tiltR = 0, hipX = 0, hipZ = 0, stepX = 0, stepZ = 0, wide = 0, sink = 0, short = 1,
		arms = 0, fling = 0, high = 0, splitX = 0, splitZ = 0, crouch = 0, sideR = 0,
	}
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function toward(at: number, to: number, rate: number, dt: number): number
	return at + (to - at) * (1 - math.exp(-rate * dt))
end
local function short(x: number, z: number, most: number): (number, number)
	local m = math.sqrt(x * x + z * z)
	if m <= most then return x, z end
	return x * most / m, z * most / m
end

function DeckLegs.step(s: State, dt: number, d: Deck): State
	dt = math.clamp(dt, 1e-3, 0.1)
	s.x, s.z, s.upX, s.upZ = d.x, d.z, d.upX, d.upZ
	-- the push of the plank underfoot
	if not s.seen then
		s.seen, s.lastX, s.lastY, s.lastZ = true, d.liftX, d.liftY, d.liftZ
	end
	local function push(at: number, now: number, last: number): number
		return toward(at, math.clamp((now - last) / dt / C.Gravity, -0.6, 0.6), C.Feel, dt)
	end
	s.pushX, s.pushY, s.pushZ = push(s.pushX, d.liftX, s.lastX), push(s.pushY, d.liftY, s.lastY), push(s.pushZ, d.liftZ, s.lastZ)
	s.lastX, s.lastY, s.lastZ = d.liftX, d.liftY, d.liftZ

	-- where a balanced body would lean: into the push, and with the deck where the deck itself stands square to the pull
	local wantX, wantZ = short(s.pushX - (d.upX - d.feltX), s.pushZ - (d.upZ - d.feltZ), C.LeanMost + math.abs(d.upX - d.feltX) + math.abs(d.upZ - d.feltZ))
	local offX, offZ = wantX - s.leanX, wantZ - s.leanZ
	local steps = math.clamp(math.ceil(dt * 120), 1, 12)
	local h = dt / steps
	local lw, dw = C.LeanRate * (1 + 0.8 * s.brace), C.DragRate
	local dragToX, dragToZ = short(-s.pushX * C.Drag, -s.pushZ * C.Drag, C.DragMost)
	for _ = 1, steps do
		s.leanVX += (lw * lw * (wantX - s.leanX) - 2 * C.LeanDamp * lw * s.leanVX) * h
		s.leanVZ += (lw * lw * (wantZ - s.leanZ) - 2 * C.LeanDamp * lw * s.leanVZ) * h
		s.leanX += s.leanVX * h
		s.leanZ += s.leanVZ * h
		s.dragVX += (dw * dw * (dragToX - s.dragX) - 2 * C.DragDamp * dw * s.dragVX) * h
		s.dragVZ += (dw * dw * (dragToZ - s.dragZ) - 2 * C.DragDamp * dw * s.dragVZ) * h
		s.dragX += s.dragVX * h
		s.dragZ += s.dragVZ * h
	end
	local out = math.sqrt(offX * offX + offZ * offZ)
	local steep = math.sqrt(d.feltX * d.feltX + d.feltZ * d.feltZ)
	local wild = math.clamp(math.sqrt(s.pushX * s.pushX + s.pushZ * s.pushZ) * 3 + math.abs(s.pushY) * 1.2 + math.max(0, steep - 0.05) * 2.4, 0, 1)
	s.rough = toward(s.rough, wild, if wild > s.rough then C.Rough * 3 else C.RoughOut, dt)
	s.brace = toward(s.brace, if d.brace then 1 else 0, if d.brace then C.BraceIn else C.BraceOut, dt)
	s.slide = toward(s.slide, if s.sliding then 1 else 0, if s.sliding then C.SlideIn else C.SlideOut, dt)
	s.caught = math.max(0, s.caught - dt / 0.8)

	-- too far out of balance: a foot has to catch it. The body falls the way the deck drops from under it
	s.rest = math.max(0, s.rest - dt)
	if d.grounded and s.rest <= 0 and out > C.Stagger * (1 + 1.6 * s.brace) and not s.sliding and s.holdR + s.holdL < 0.5 then
		s.stagX, s.stagZ = -offX / out, -offZ / out
		s.stagPow = math.clamp(out / C.Stagger - 0.45, 0.5, 1.25)
		s.stag, s.rest = 1, C.StaggerAgain
	end
	s.stag = math.max(0, s.stag - dt / C.StaggerTime)
	local u = 1 - s.stag
	local step = if s.stag > 0 then smooth(u / 0.22) * (1 - smooth((u - 0.5) / 0.5)) * s.stagPow else 0

	-- into body space ---------------------------------------------------------
	local c, sn = math.cos(d.yaw), math.sin(d.yaw)
	local function own(x: number, z: number): (number, number) -- right, back
		return x * c - z * sn, x * sn + z * c
	end
	local leanR, leanB = own(s.leanX, s.leanZ)
	local upR, upB = own(d.feltX, d.feltZ)
	local dragR, dragB = own(s.dragX, s.dragZ)
	local stagR, stagB = own(s.stagX, s.stagZ)
	local pace = math.sqrt(d.vx * d.vx + d.vz * d.vz)
	local moving = smooth((pace - 1) / 5)
	-- walking up a slope the body leans into it, down a slope it holds back
	s.uphill = toward(s.uphill, moving, 6, dt)
	local slide, brace = s.slide, s.brace * (1 - s.slide)
	local lean = C.Uphill * s.uphill + C.SlideLean * slide * 2 + 0.25 * (1 - moving)
	local deg = math.deg
	s.tiltR = deg(leanR + upR * lean) + stagR * step * 9
	s.tiltF = deg(leanB + upB * lean) + stagB * step * 9 - C.BraceLean * brace
	local most = C.TiltMost
	local hold = (s.holdR - s.holdL) * (1 - slide)
	s.tiltR += C.HoldLean * hold
	s.tiltR, s.tiltF = short(s.tiltR, s.tiltF, most + (C.TiltSlide - most) * slide)
	s.hipX = dragR + stagR * step * 0.34 + upR * 0.22
	s.hipZ = dragB + stagB * step * 0.34 + upB * 0.22
	s.hipX += C.HoldHip * hold
	s.stepX, s.stepZ = stagR * step * C.StaggerFar, stagB * step * C.StaggerFar
	s.sideR = select(1, own(d.upX, d.upZ))
	local calm = s.rough * (1 - 0.35 * moving)
	local heel = smooth((steep - C.Heel) / (C.HeelFull - C.Heel))
	s.wide = math.max(C.Wide * calm, C.HeelWide * heel, C.BraceWide * brace) * (1 - slide)
	s.sink = math.max(C.Sink * calm, C.HeelSink * heel, C.BraceSink * brace, C.SlideSink * slide) + 0.16 * step + 0.4 * math.max(0, s.pushY) + 0.3 * smooth(s.caught * 1.6) * smooth((1 - s.caught) * 6)
	s.short = 1 - math.max(C.Short * calm, C.HeelShort * heel)
	s.crouch = brace
	s.arms = math.clamp(math.max(C.Arms * smooth(calm * 1.35), heel) + 0.5 * math.min(1, out / 0.12), 0, 1) * (1 - brace) * (1 - 0.35 * moving)
	s.fling = step * (if stagR >= 0 then 1 else -1)
	s.high = math.clamp(upR * 3.2, -1, 1) -- the arm on the high side goes out and up, the other one hangs low
	-- sliding: one foot leads down the deck, the other trails above it
	local slope = math.max(steep, 0.05)
	s.splitX, s.splitZ = -upR / slope * C.SlideSplit * slide, -upB / slope * C.SlideSplit * slide
	return s
end

-- For Locomotion's feet: how much higher a body would stand on the plank at (x, z), and which way the plank faces.
-- `stand` is the height of a standing root over its floor.
function DeckLegs.ground(s: State, stand: number): (x: number, z: number, y: number) -> (number?, Vector3?)
	return function(x: number, z: number, y: number): (number?, Vector3?)
		local px, pz = x + s.slidX - s.x, z + s.slidZ - s.z
		return px * s.upX + pz * s.upZ + stand - y, Vector3.new(-s.upX, 1, -s.upZ).Unit
	end
end

-- One hand looks for something to hold on to, keeps the spot while the body moves, and lets go when it is out of reach. All in ship space.
-- shoulder: where that arm begins; rest: where the hand would like to be. Returns the spot and how much of the arm belongs to it, 0 to 1.
function DeckLegs.grab(s: State, right: boolean, shoulder: Vector3, rest: Vector3, holds: { Hold }, speed: number, dt: number): (Vector3?, number)
	local at, w = if right then s.spotR else s.spotL, if right then s.holdR else s.holdL
	local wants = s.brace > 0.3 or s.caught > 0.1 or speed < C.HoldMoving and s.rough > (if w > 0.5 then C.HoldRough * 0.4 else C.HoldRough)
	local far = if at then (at - shoulder).Magnitude else 0
	if at and w < 0.05 then at = nil end
	if wants and not at then
		local near = math.huge
		for _, k in holds do
			local a, b = Vector3.new(k.ax, k.ay, k.az), Vector3.new(k.bx, k.by, k.bz)
			local way = b - a
			local spot = a + way * math.clamp((rest - a):Dot(way) / math.max(way:Dot(way), 1e-3), 0, 1)
			local off = (spot - rest).Magnitude
			far = (spot - shoulder).Magnitude
			if far < C.HoldNear and off < near then at, near = spot, off end
		end
		if at then far = (at - shoulder).Magnitude end
	end
	local on = wants and at ~= nil and far < C.HoldNear + 0.12
	w = toward(w, if on then 1 else 0, if on then C.HoldIn else C.HoldOut, dt)
	if right then s.spotR, s.holdR = at, w else s.spotL, s.holdL = at, w end
	return at, w
end

-- The rule: too steep for too long, and whoever has no hold slides down the deck; the rail catches them. Studs in ship space for this frame.
-- slope: as felt (how much higher per stud to starboard, aft). want: the player's own speed over the planks. free: not bracing, not at a post, on the deck.
function DeckLegs.slide(s: State, slopeX: number, slopeZ: number, wantX: number, wantZ: number, free: boolean, x: number, z: number, floor: Floor, dt: number): (number, number)
	local steep = math.sqrt(slopeX * slopeX + slopeZ * slopeZ)
	local held = not free or s.brace > 0.5 or s.holdR + s.holdL > 0.8
	s.steepFor = if steep > math.sin(C.SlideFrom) and not held then s.steepFor + dt else 0
	if s.steepFor > C.SlideAfter then s.sliding = true end
	local atRail = x < floor.x0 + C.SlideEdge + 0.05 and slopeX > 0.05 or x > floor.x1 - C.SlideEdge - 0.05 and slopeX < -0.05
	if s.sliding and (steep < math.sin(C.SlideTo) or held or atRail) then
		if atRail and s.slideVX * s.slideVX + s.slideVZ * s.slideVZ > 9 then s.caught = 1 end
		s.sliding, s.steepFor = false, -C.SlideAfter
		if atRail then s.slideVX, s.slideVZ = 0, 0 end
	end
	if s.sliding then
		s.slideVX -= slopeX / steep * C.SlidePull * steep * dt
		s.slideVZ -= slopeZ / steep * C.SlidePull * steep * dt
		s.slideVX, s.slideVZ = short(s.slideVX, s.slideVZ, C.SlideMost)
	else
		local v = math.sqrt(s.slideVX * s.slideVX + s.slideVZ * s.slideVZ)
		local k = if v > 0 then math.max(0, v - C.SlideGrip * dt) / v else 0
		s.slideVX, s.slideVZ = s.slideVX * k, s.slideVZ * k
	end
	local dx, dz = s.slideVX * dt, s.slideVZ * dt
	if s.sliding then -- the legs have lost most of their say
		dx -= wantX * (1 - C.SlideSteer) * dt
		dz -= wantZ * (1 - C.SlideSteer) * dt
	end
	local nx = math.clamp(x + dx, math.min(x, floor.x0 + C.SlideEdge), math.max(x, floor.x1 - C.SlideEdge))
	local nz = math.clamp(z + dz, math.min(z, floor.z0 + C.SlideEdge), math.max(z, floor.z1 - C.SlideEdge))
	dx, dz = nx - x, nz - z
	s.slidX += dx
	s.slidZ += dz
	return dx, dz
end

return DeckLegs
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.WaterEdge', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a body goes from water to ground and back: hauling out over an edge, the first steps out of the crawl, wading, the flat dive. Pure maths, no instances.
-- Dependencies: none. DiveClient moves the root by it and plants hands and feet with WeaponAnims.armTo / legTo; Locomotion reads `Wade`.
-- Public: WaterEdge.climb(from, lip, yaw, stand, pitch) -> Climb; .step(c, dt, run) -> Shape; .seconds(rise) -> number;
--   .wade(depth, cost?) -> Wade; .flat(t, down) -> (weight, pitch); .FLAT, .stand(t) -> (lying, fade); .CFG

local WaterEdge = {}

WaterEdge.CFG = {
	Low = 2.4, -- an edge no higher than this over the root's own water line is taken in one go, without hanging
	Seconds = 0.8, SecondsLow = 0.62, -- from the first hand to the first step
	Grip = 2.4, GripSeconds = 0.17, -- a higher wall: studs and time between two grips
	Run = 15, -- studs/s the body leaves the edge with when the player goes on forward
	Hands = 0.72, HandIn = 0.28, FootIn = 1.0, FootSide = 0.42, Ankle = 0.42, -- studs: hands apart and behind the edge, the foot behind the edge, beside the middle, its ankle over the ground
	StandSeconds = 0.42, -- from lying in the crawl to running on the ground
	WadeFrom = 0.7, WadeFull = 3.4, WadeSlow = 0.4, -- studs of water over the ground; share of the speed the deepest wading costs (the server applies it: DiveService sets WadeMul; ReplicatedStorage attribute WadeSlow overrides it, 0 = off)
	FlatSpeed = 13, FlatFrom = 0.34, FlatHigh = 9, -- a sprint into the water becomes a flat dive: studs/s, seconds before the water, highest fall
}
local C = WaterEdge.CFG

export type Climb = { lip: Vector3, yaw: number, stand: number, t: number, wall: number, long: number, low: boolean, fromUp: number, fromBack: number, fromSide: number, pitch: number, speed: number }
export type Shape = {
	root: CFrame, speed: number, done: boolean,
	handR: Vector3, handL: Vector3, hands: number, -- world places of the palms, and how much of the arms belongs to them
	footR: Vector3, foot: number, -- the first foot over the edge
	pose: { [string]: { number } },
}
export type Wade = { deep: number, lift: number, slow: number }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- up, back (studs from the edge to the middle of the body), lean (degrees), and the angles of the pose. The body never stands still between two of them.
type Key = { number }
local NAMES = { "up", "back", "lean", "W", "N", "RH", "RK", "LH", "LK", "RA", "LA" }
local KEYS: { Key } = {
	--  u,    up,   back, lean,  W,   N,   RH,   RK,   LH,   LK,  RA,  LA
	{ 0.00, -2.95, 1.45, 14, 6, 26, 12, -18, -6, -26, -30, -30 }, -- the last kick, both hands go up
	{ 0.18, -2.45, 1.15, 4, 10, 30, 4, -30, 10, -40, -30, -30 }, -- hanging
	{ 0.42, -0.35, 1.05, 10, -8, 16, 26, -58, -4, -22, -25, -30 }, -- pulled up to the chest
	{ 0.60, 1.20, 0.74, 34, -16, 30, 84, -104, -14, -14, 5, -35 }, -- arms straight, one knee comes over
	{ 0.78, 1.95, -0.42, 32, -14, 26, 98, -96, -26, -34, 0, -30 }, -- up on that foot
	{ 1.00, 2.70, -2.35, 25, -4, 4, -6, -22, 62, -88, 0, -10 }, -- it pushes off, the other knee swings through
}
local function track(row: number, u: number): number
	local n = #KEYS
	local i = 1
	while i < n - 1 and u > KEYS[i + 1][1] do i += 1 end
	local a, b = KEYS[i], KEYS[i + 1]
	local function slope(k: number): number
		local p, q = KEYS[math.max(1, k - 1)], KEYS[math.min(n, k + 1)]
		return (q[row] - p[row]) / (q[1] - p[1])
	end
	local h = b[1] - a[1]
	local x = math.clamp((u - a[1]) / h, 0, 1)
	local x2, x3 = x * x, x * x * x
	return (2 * x3 - 3 * x2 + 1) * a[row] + (x3 - 2 * x2 + x) * h * slope(i) + (3 * x2 - 2 * x3) * b[row] + (x3 - x2) * h * slope(i + 1)
end

-- from: the middle of the body now. lip: the point of the edge straight ahead. stand: a standing root over its ground. pitch: how far the body still lies forward (radians).
function WaterEdge.climb(from: Vector3, lip: Vector3, yaw: number, stand: number, pitch: number): Climb
	local s, c = math.sin(yaw), math.cos(yaw)
	local dx, dz = from.X - lip.X, from.Z - lip.Z
	local up = from.Y - lip.Y
	local low = -up <= C.Low + 1.1
	local wall = if low then 0 else -up + KEYS[1][2] -- all the way up to hanging: a wall just too high for one go must not be jumped
	local long = (if low then C.SecondsLow else C.Seconds)
	return { lip = lip, yaw = yaw, stand = stand, t = 0, wall = wall / C.Grip * C.GripSeconds, long = long, low = low,
		fromUp = up, fromBack = dx * s + dz * c, fromSide = dx * c - dz * s, pitch = pitch, speed = 0 }
end

function WaterEdge.seconds(c: Climb): number
	return c.wall + c.long
end

-- run: 0..1, how much the player wants to go on forward. In a moving ship's own space pass everything in that space and turn the answer to the world.
function WaterEdge.step(c: Climb, dt: number, run: number): Shape
	c.t += dt
	local first = if c.low then 0.2 else 0
	local w = if c.wall > 0 then math.min(1, c.t / c.wall) else 1
	local u = first + (1 - first) * math.clamp((c.t - c.wall) / c.long, 0, 1)
	local v: { [string]: number } = {}
	for i, name in NAMES do v[name] = track(i + 1, u) end
	-- the end fits the body: its own height, and a stop instead of a stride when nobody wants to run
	local late = smooth((u - 0.6) / 0.4)
	v.up += (c.stand - 3) * late
	local still = (1 - math.clamp(run, 0, 1)) * late
	v.back += 0.95 * still
	v.lean *= 1 - 0.8 * still
	v.LH, v.LK, v.RH, v.RK = v.LH * (1 - 0.8 * still), v.LK * (1 - 0.8 * still), v.RH, v.RK
	-- out of the water: from wherever the swimmer was
	local join = smooth(c.t / (if c.wall > 0 then c.wall else 0.3 * c.long))
	local startUp = KEYS[1][2]
	if c.wall > 0 and w < 1 then
		v.up = c.fromUp + (startUp - c.fromUp) * w
	else
		v.up = v.up + ((if c.wall > 0 then startUp else c.fromUp) - v.up) * (if c.wall > 0 then 0 else 1 - join)
	end
	v.back += (c.fromBack - v.back) * (1 - join)
	local side = c.fromSide * (1 - join)
	local lean = math.rad(v.lean) + (c.pitch - math.rad(v.lean)) * (1 - smooth(c.t / 0.24))
	local s, cs = math.sin(c.yaw), math.cos(c.yaw)
	local function place(x: number, up: number, back: number): Vector3
		return c.lip + Vector3.new(x * cs + back * s, up, -x * s + back * cs)
	end
	-- the palms on the edge; on a high wall each goes ahead of the other, grip over grip
	local function palm(sg: number): Vector3
		local y, back = 0.12, -C.HandIn
		if c.wall > 0 and w < 1 then
			local k = c.t / C.GripSeconds * 0.5 + (if sg > 0 then 0 else 0.5)
			local f = k % 1
			local reach = 2.9 - (if f < 0.3 then smooth(f / 0.3) * -2.2 + 2.2 else (f - 0.3) / 0.7 * 2.2)
			y = math.min(0.12, v.up + reach + 0.6)
			if y < 0 then back = 0.12 end
		end
		return place(C.Hands * sg, y, back)
	end
	c.speed = C.Run * run * smooth((u - 0.55) / 0.45)
	local on = smooth(c.t / 0.11) * (1 - smooth((u - 0.7) / 0.16))
	local trail = smooth((u - 0.66) / 0.3) -- the arms let go one after the other and are running already
	local pose = {
		R = { 0, 0, 0 }, W = { v.W, 0, 0 }, N = { v.N, 0, 0 },
		RS = { 60 - 105 * trail, 0, 12 }, LS = { 60 - 5 * trail, 0, -12 }, RE = { 30 + 45 * trail, 0, 0 }, LE = { 30 + 50 * trail, 0, 0 }, RW = { 0, 0, 0 }, LW = { 0, 0, 0 },
		RH = { v.RH, 0, 5 }, RK = { v.RK, 0, 0 }, LH = { v.LH, 0, -5 }, LK = { v.LK, 0, 0 }, RA = { v.RA, 0, 0 }, LA = { v.LA, 0, 0 },
	}
	return {
		root = CFrame.new(place(side, v.up, v.back)) * CFrame.Angles(0, c.yaw, 0) * CFrame.Angles(-lean, 0, 0),
		speed = c.speed, done = u >= 1,
		handR = palm(1), handL = palm(-1), hands = on,
		footR = place(C.FootSide, C.Ankle, -C.FootIn), foot = smooth((u - 0.54) / 0.1) * (1 - smooth((u - 0.9) / 0.1)),
		pose = pose,
	}
end

-- Feet find the ground under a crawl: how much of the lying is left, and how much of the swimmer's pose still shows, t seconds later.
function WaterEdge.stand(t: number): (number, number)
	return 1 - smooth(t / C.StandSeconds), 1 - smooth((t - 0.06) / (C.StandSeconds * 0.9))
end

-- Walking and running in water this deep (over the ground): `deep` 0..1, `lift` 0..1 how far the knees come out of it (only while that is possible), `slow` the share of the speed that is left (cost: what the deepest takes).
function WaterEdge.wade(depth: number, cost: number?): Wade
	local deep = math.clamp((depth - C.WadeFrom) / (C.WadeFull - C.WadeFrom), 0, 1)
	local lift = smooth(depth / 0.9) * (1 - smooth((depth - 1.6) / 1.2))
	return { deep = deep, lift = lift, slow = 1 - (cost or C.WadeSlow) * smooth(deep) }
end

-- A sprint into deep water: arms ahead, body in one line. t: seconds until the water (negative: in it), down: studs/s it falls, over: studs/s it goes forward.
WaterEdge.FLAT = {
	R = { 0, 0, 0 }, W = { 8, 0, 0 }, N = { -30, 0, 0 }, RS = { 184, 0, -13 }, LS = { 184, 0, 13 }, RE = { 4, 0, 0 }, LE = { 4, 0, 0 }, RW = { 0, 0, 0 }, LW = { 0, 0, 0 },
	RH = { -8, 0, 1 }, LH = { -8, 0, -1 }, RK = { -5, 0, 0 }, LK = { -9, 0, 0 }, RA = { -45, 0, 0 }, LA = { -45, 0, 0 },
}
function WaterEdge.flat(t: number, down: number, over: number): (number, number)
	local w = smooth(1 - t / C.FlatFrom)
	return w, (math.pi / 2 + math.atan2(math.max(down, 0), math.max(over, 1)) * 0.75) * w
end

return WaterEdge
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.DeckStand', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: where a character stands when that is not plain ground: on a ship's planks, or in water over its feet. Gives CombatClient what Locomotion needs for it. Client only, looks only.
-- Dependencies: DeckLegs, WaterEdge, WeaponAnims, CharacterLayers; ReplicatedStorage.Ships (ShipClient, ShipSim) and Sea + SeaClock when they are in the place. Without them everything here answers nil.
-- Public: DeckStand.legs(char) -> DeckLegs.State; .slip(char, free, floors, dt) -> dx, dz (ShipClient.carry adds it to my place on the planks); .frame(char, root, stand, grounded, dt) -> Stand?;
--   .ground(stand, fn) / .onFoot(stand, fn): the same functions in the space of the planks; .hands(char, root, joints, stand, freeR, freeL, dt); .wade(char, root, stand); .HOLDS
--
-- A foot that stands still on a deck moves through the world with the ship. So the walk is worked out in ship space, where the plank stands still too.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DeckLegs = require(ReplicatedStorage:WaitForChild("DeckLegs")) :: any
local WaterEdge = require(ReplicatedStorage:WaitForChild("WaterEdge")) :: any
local Anims = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any
local Layers = require(ReplicatedStorage:WaitForChild("CharacterLayers")) :: any

local DeckStand = {}

local CFG = {
	BodyWide = 0.9, BodyLong = 1.1, -- studs from the middle of a body to the rail that catches it, and to a cabin wall or mast in the way
	SlidesBy = 5, -- studs/s somebody else moves over the planks beyond their own walking: they are sliding
	Shoulder = Vector3.new(1, 0.56, 0), -- where an arm begins, from the middle of the chest
	Rest = Vector3.new(1.25, -0.1, -1.1), -- where a hand looks for a hold
}

type Hold = { ax: number, ay: number, az: number, bx: number, by: number, bz: number }
-- What hands find along each hull, in ship space: its rail as a line from point to point, and its shrouds. A hull without a list offers nothing.
DeckStand.HOLDS = {} :: { [string]: { Hold } }
local RAILS: { [string]: { { number } } } = {}
local function both(hull: string, rail: { { number } }, shrouds: { { number } })
	local list: { Hold } = {}
	for _, side in { -1, 1 } do
		for i = 1, #rail - 1 do
			local p, q = rail[i], rail[i + 1]
			table.insert(list, { ax = side * p[2], ay = p[3], az = p[1], bx = side * q[2], by = q[3], bz = q[1] })
		end
		for _, r in shrouds do
			table.insert(list, { ax = side * r[1], ay = r[2], az = r[3], bx = side * r[4], by = r[5], bz = r[6] })
		end
	end
	DeckStand.HOLDS[hull], RAILS[hull] = list, rail
end
-- Measured on the models (tools/animlab/holds.py): the rail as { z, x, top }, each shroud from its foot to a place 8 studs higher.
both("Skiff", { { -9.6, 1.52, 3.83 }, { -7.4, 2.21, 3.41 }, { -5.2, 2.77, 3.13 }, { -3.0, 3.15, 2.96 }, { -0.8, 3.32, 2.90 }, { 1.4, 3.31, 2.91 }, { 3.6, 3.19, 2.96 }, { 5.8, 2.94, 3.06 }, { 8.0, 2.57, 3.20 }, { 10.2, 2.13, 3.39 } },
	{  })
both("Coaster", { { -16.6, 2.66, 7.08 }, { -12.8, 4.08, 5.87 }, { -9.0, 5.12, 5.04 }, { -5.2, 5.79, 4.57 }, { -1.4, 6.08, 4.39 }, { 2.4, 6.06, 4.41 }, { 6.2, 5.85, 4.55 }, { 10.0, 5.44, 4.81 }, { 13.8, 4.87, 5.19 }, { 17.6, 4.21, 5.70 } },
	{ { 6.06, 4.32, -4.59, 4.21, 12.32, -4.32 }, { 6.25, 4.21, -2.16, 4.34, 12.21, -2.75 } })
both("BellTender", { { -19.5, 4.55, 5.74 }, { -15.0, 6.74, 5.07 }, { -10.6, 7.98, 4.61 }, { -6.1, 8.56, 4.35 }, { -1.7, 8.73, 4.26 }, { 2.8, 8.71, 4.25 }, { 7.3, 8.54, 4.28 }, { 11.7, 8.19, 4.32 }, { 16.2, 7.66, 4.38 }, { 20.7, 6.96, 4.47 } },
	{ { 8.03, 4.48, -11.34, 5.12, 12.48, -11.83 }, { 8.51, 4.28, -8.64, 5.43, 12.28, -10.20 } })
both("StormCutter", { { -28.7, 2.08, 8.29 }, { -22.1, 4.11, 7.20 }, { -15.6, 5.82, 6.46 }, { -9.0, 7.07, 6.04 }, { -2.4, 7.72, 5.88 }, { 4.1, 7.73, 5.90 }, { 10.7, 7.41, 6.09 }, { 17.2, 6.83, 6.43 }, { 23.8, 6.06, 6.95 }, { 30.4, 5.21, 7.62 } },
	{ { 7.65, 5.73, -5.94, 6.60, 13.73, -5.65 }, { 7.84, 5.69, -3.65, 6.77, 13.69, -3.70 }, { 7.95, 5.67, -1.35, 6.86, 13.67, -1.76 } })
both("Cog", { { -33.3, 9.82, 16.89 }, { -25.7, 11.93, 14.97 }, { -18.1, 13.46, 13.67 }, { -10.4, 14.39, 12.92 }, { -2.8, 14.73, 12.63 }, { 4.8, 14.70, 12.70 }, { 12.4, 14.27, 13.16 }, { 20.0, 13.16, 14.03 }, { 27.6, 11.18, 15.31 }, { 35.2, 8.08, 16.99 } },
	{ { 14.94, 12.42, -1.35, 13.11, 20.42, -1.23 }, { 14.94, 12.43, 1.62, 13.11, 20.43, 1.36 }, { 14.91, 12.49, 4.59, 13.08, 20.49, 3.94 }, { 14.81, 12.62, 7.56, 12.99, 20.62, 6.52 }, { 14.63, 12.81, 10.53, 12.83, 20.81, 9.10 } })
both("Longship", { { -44.8, 3.49, 9.40 }, { -34.5, 5.96, 7.49 }, { -24.3, 7.81, 6.55 }, { -14.0, 8.97, 6.20 }, { -3.8, 9.44, 6.14 }, { 6.4, 9.38, 6.14 }, { 16.7, 8.74, 6.24 }, { 26.9, 7.39, 6.66 }, { 37.1, 5.38, 7.71 }, { 47.4, 2.77, 9.73 } },
	{ { 9.68, 5.94, 2.70, 8.32, 13.94, 2.53 }, { 9.63, 5.94, 5.40, 8.28, 13.94, 4.82 }, { 9.55, 5.95, 8.10, 8.20, 13.95, 7.11 } })

export type Stand = {
	root: { CFrame: CFrame, AssemblyLinearVelocity: Vector3 }, -- the body in the space of the planks
	legs: any, pose: any, hull: string, floor: number, tall: number, y: number, fresh: boolean, pace: number,
	grounded: boolean, wantX: number, wantZ: number, feltX: number, feltZ: number,
}
type Seen = { legs: any, stand: Stand?, x: number, y: number, z: number, last: { [string]: number }, hull: string }
local seen: { [Model]: Seen } = setmetatable({}, { __mode = "k" }) :: any

-- ships and sea come later than this module, or never
local found: { [string]: any } = {}
local function lazy(name: string, folder: string?): any
	if found[name] == nil then
		local at: Instance? = if folder then ReplicatedStorage:FindFirstChild(folder) else ReplicatedStorage
		local mod = at and at:FindFirstChild(name)
		if mod and mod:IsA("ModuleScript") then
			found[name] = false
			task.spawn(function() -- (whoever asks first may have to wait for what it needs; a frame never does)
				local ok, res = pcall(require, mod)
				found[name] = ok and res or false
			end)
		end
	end
	return found[name] or nil
end

local function of(char: Model): Seen
	local s = seen[char]
	if not s then
		s = { legs = DeckLegs.new(), stand = nil, x = 0, y = 0, z = 0, last = {}, hull = "" }
		seen[char] = s
	end
	return s
end

function DeckStand.legs(char: Model): any
	return of(char).legs
end

-- Once per frame, before Locomotion. `fresh` = the body has only just come aboard: whatever it remembers of the ground belongs to another space.
function DeckStand.frame(char: Model, root: BasePart, tall: number, grounded: boolean, dt: number): Stand?
	local Ship, Sim = lazy("ShipClient", "Ships"), lazy("ShipSim", "Ships")
	local deck = Ship and Sim and Ship.deck and char:GetAttribute("SeaSwim") == nil and Ship.deck(char) or nil
	local s = of(char)
	if not deck then
		if s.stand then
			seen[char] = nil
		end
		return nil
	end
	local pose, at = deck.pose, root.Position
	local x, y, z = Sim.toShip(pose, at.X, at.Y - tall, at.Z)
	local stand = s.stand
	local fresh = not stand or s.hull ~= deck.hull
	if fresh or not stand then
		stand = { root = { CFrame = CFrame.identity, AssemblyLinearVelocity = Vector3.zero }, legs = s.legs, pose = pose, hull = deck.hull, floor = y, tall = tall, y = y, fresh = true, pace = 0, grounded = false, wantX = 0, wantZ = 0, feltX = 0, feltZ = 0 }
		s.stand, s.hull, s.x, s.y, s.z = stand, deck.hull, x, y, z
		s.legs.seen = false
		s.legs.slidX, s.legs.slidZ = 0, 0
		table.clear(s.last)
	end
	assert(stand)
	stand.fresh, stand.pose, stand.tall, stand.y = fresh, pose, tall, at.Y
	if grounded then
		stand.floor = y
	end
	local legs = s.legs
	local c, n = math.cos(pose.yaw), math.sin(pose.yaw)
	local vel = root.AssemblyLinearVelocity
	local wx, wz = vel.X * c - vel.Z * n, vel.X * n + vel.Z * c -- their own walking, over the planks
	-- somebody else's slide is seen, not told: they move and do not walk
	if char ~= Players.LocalPlayer.Character and not fresh then
		local mx, mz = x - s.x, z - s.z
		local dx, dz = mx - wx * dt, mz - wz * dt
		local by = math.sqrt(dx * dx + dz * dz) / dt
		legs.sliding = grounded and math.abs(deck.slope) > DeckLegs.CFG.SlideTo and by > CFG.SlidesBy and by < DeckLegs.CFG.SlideMost * 2
		if legs.sliding then
			legs.slidX += dx
			legs.slidZ += dz
		end
	end
	s.x, s.y, s.z = x, y, z
	-- the plank underfoot: how it lies, and how it moved since the last frame
	local ox, oy, oz = Sim.toWorld(pose, x, stand.floor, z)
	local _, ax = Sim.toWorld(pose, x + 1, stand.floor, z)
	local _, az = Sim.toWorld(pose, x, stand.floor, z + 1)
	local lx, ly, lz = 0, 0, 0
	if s.last.yaw then
		local px, py, pz = Sim.toWorld(s.last, x, stand.floor, z)
		lx, ly, lz = (ox - px) / dt, (oy - py) / dt, (oz - pz) / dt
	end
	for k, v in pose do
		if type(v) == "number" then
			s.last[k] = v
		end
	end
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z) - pose.yaw
	stand.pace = math.sqrt(wx * wx + wz * wz)
	stand.grounded, stand.wantX, stand.wantZ, stand.feltX, stand.feltZ = grounded, wx, wz, -math.sin(deck.slope), az - oy
	DeckLegs.step(legs, dt, { x = x, z = z, yaw = yaw, upX = ax - oy, upZ = az - oy, feltX = stand.feltX, feltZ = stand.feltZ, vx = wx, vz = wz,
		liftX = lx * c - lz * n, liftY = ly, liftZ = lx * n + lz * c, brace = deck.brace == true, grounded = grounded })
	local up = if grounded then 0 else at.Y - oy - tall
	stand.root.CFrame = CFrame.new(x - legs.slidX, stand.floor + tall + up, z - legs.slidZ) * CFrame.Angles(0, yaw, 0)
	stand.root.AssemblyLinearVelocity = Vector3.new(wx, if grounded then 0 else vel.Y, wz)
	return stand
end

-- fn(x, z, y) -> height a body would stand higher there, and the ground's normal, all in the world (CombatClient's own feeler). The same for the planks.
function DeckStand.ground(s: Stand, fn: (number, number, number) -> (number?, Vector3?)): (number, number, number) -> (number?, Vector3?)
	local plane = DeckLegs.ground(s.legs, s.tall)
	return function(x: number, z: number, y: number): (number?, Vector3?)
		local Sim = lazy("ShipSim", "Ships")
		local wx, _, wz = Sim.toWorld(s.pose, x + s.legs.slidX, s.floor, z + s.legs.slidZ)
		local h, normal = fn(wx, wz, s.y)
		if not h or not normal then
			return plane(x, z, y - s.floor)
		end
		local c, n = math.cos(s.pose.yaw), math.sin(s.pose.yaw)
		return h, Vector3.new(normal.X * c - normal.Z * n, normal.Y, normal.X * n + normal.Z * c)
	end
end

function DeckStand.onFoot(s: Stand, fn: (number, number, number, number, string, number) -> ()): (number, number, number, number, string, number) -> ()
	return function(side: number, x: number, z: number, y: number, kind: string, strength: number)
		local wx, wy, wz = lazy("ShipSim", "Ships").toWorld(s.pose, x + s.legs.slidX, s.floor, z + s.legs.slidZ)
		fn(side, wx, wz, wy + s.tall, kind, strength)
	end
end

local function after(base: CFrame, joint: any): CFrame
	local c0, c1
	if joint:IsA("Motor6D") then
		c0, c1 = joint.C0, joint.C1
	else
		c0, c1 = joint.Attachment0.CFrame, joint.Attachment1.CFrame
	end
	return base * c0 * joint.Transform * c1:Inverse()
end

-- how far out the rail stands at z
local function railAt(hull: string, z: number): number
	local rail = RAILS[hull]
	if not rail then
		return math.huge
	end
	for i = 1, #rail - 1 do
		local p, q = rail[i], rail[i + 1]
		if z <= q[1] or i == #rail - 1 then
			return p[2] + (q[2] - p[2]) * math.clamp((z - p[1]) / (q[1] - p[1]), 0, 1)
		end
	end
	return math.huge
end

local bumps = RaycastParams.new()
bumps.FilterType, bumps.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
local edge: DeckLegs.Floor = { x0 = 0, x1 = 0, z0 = 0, z1 = 0, y = 0 }

-- My own slide down a steep deck, in ship space, for this frame. free: not at a wheel, a post or a repair. floors: ShipDeck.floors of the hull.
-- ReplicatedStorage attribute DeckSlide = false switches the rule off for everybody.
function DeckStand.slip(char: Model, free: boolean, floors: { DeckLegs.Floor }, dt: number): (number, number)
	local s = seen[char]
	local stand = s and s.stand
	if not s or not stand then
		return 0, 0
	end
	local legs = s.legs
	local under: DeckLegs.Floor? = nil
	for _, f in floors do
		if s.x >= f.x0 - 1 and s.x <= f.x1 + 1 and s.z >= f.z0 - 1 and s.z <= f.z1 + 1 and math.abs(f.y - stand.floor) < 2 then
			under = f
			break
		end
	end
	free = free and under ~= nil and stand.grounded and char:GetAttribute("Parkour") == nil and ReplicatedStorage:GetAttribute("DeckSlide") ~= false
	if not free and not legs.sliding and legs.slideVX == 0 and legs.slideVZ == 0 then
		legs.steepFor = 0
		return 0, 0
	end
	if legs.sliding then -- a cabin or a mast in the way stops me as the rail does
		local at, way = stand.root.CFrame, Vector3.new(legs.slideVX, 0, legs.slideVZ)
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local Sim = lazy("ShipSim", "Ships")
		if root and Sim and way.Magnitude > 1 then
			local to = Vector3.new(s.x, at.Position.Y, s.z) + way.Unit * CFG.BodyLong
			local target = Vector3.new(Sim.toWorld(stand.pose, to.X, to.Y, to.Z))
			local from = Vector3.new(Sim.toWorld(stand.pose, s.x, to.Y, s.z))
			bumps.FilterDescendantsInstances = { char }
			if workspace:Raycast(from, target - from, bumps) then
				legs.caught = if way.Magnitude > 3 then 1 else legs.caught
				legs.sliding, legs.steepFor, legs.slideVX, legs.slideVZ = false, -DeckLegs.CFG.SlideAfter, 0, 0
				return 0, 0
			end
		end
	end
	local f = under or floors[1]
	local rail = railAt(stand.hull, s.z) - CFG.BodyWide
	edge.x0, edge.x1, edge.z0, edge.z1, edge.y = math.max(f.x0, -rail), math.min(f.x1, rail), f.z0, f.z1, f.y
	return DeckLegs.slide(legs, stand.feltX, stand.feltZ, stand.wantX, stand.wantZ, free, s.x, s.z, edge, dt)
end

-- After every joint has its pose: a free hand near a rail or a shroud takes it.
function DeckStand.hands(char: Model, root: BasePart, joints: { [string]: any }, s: Stand, freeR: boolean, freeL: boolean, dt: number)
	local holds = DeckStand.HOLDS[s.hull]
	local Sim = lazy("ShipSim", "Ships")
	if not holds or not (joints.R and joints.W) then
		return
	end
	local layer = Layers.peek(char)
	local busy = layer and layer.work and layer.work.weight or 0 -- a post on the ship has its own work for them (ShipHands)
	local chest = after(after(root.CFrame, joints.R), joints.W)
	for _, right in { true, false } do
		local free, sg = if right then freeR else freeL, if right then 1 else -1
		local shoulder, elbow = joints[if right then "RS" else "LS"], joints[if right then "RE" else "LE"]
		if not (shoulder and elbow) then
			continue
		end
		local function place(v: Vector3): Vector3
			local p = chest * Vector3.new(v.X * sg, v.Y, v.Z)
			return Vector3.new(Sim.toShip(s.pose, p.X, p.Y, p.Z))
		end
		-- (a hand that is needed elsewhere lets go softly: for it every hold is out of reach)
		local reach = if free and busy < 0.5 then place(CFG.Shoulder) else Vector3.new(0, 1e4, 0)
		local spot, w = DeckLegs.grab(s.legs, right, reach, place(CFG.Rest), holds, s.pace, dt)
		w *= 1 - busy
		if spot and w > 0.01 then
			local up, low = Anims.armTo(char, right, Vector3.new(Sim.toWorld(s.pose, spot.X, spot.Y, spot.Z)), chest)
			if up then
				shoulder.Transform = shoulder.Transform:Lerp(up, w)
				elbow.Transform = elbow.Transform:Lerp(low, w)
			end
		end
	end
end

-- Standing in the sea: how deep, and what that does to the walk. Nil on dry land, while swimming, or in a place without the sea.
function DeckStand.wade(char: Model, root: BasePart, tall: number): any
	local Sea, Clock = lazy("Sea"), lazy("SeaClock")
	local p = root.Position
	if not Sea or not Clock or char:GetAttribute("SeaSwim") ~= nil or not Sea.covers(p.X, p.Z) then
		return nil
	end
	local depth = Sea.height(p.X, p.Z, Clock.now()) - (p.Y - tall)
	return if depth > 0.1 then WaterEdge.wade(depth) else nil -- (looks only; the slower walk comes from the server)
end

return DeckStand
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.TouchGuess', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: where your own weapon meets a body on your own screen, before the server's word arrives: the clip can then stop in the target at any
--   ping. It is only for the eye. Who is hit, and what it does, stays with CombatServer, whose sweep this repeats.
-- Dependencies: Kinematics, Clips.
-- Public: TouchGuess.body(char, root, player) -> Body?; sweep(play, frame, aim, bodies) -> body?, touched; ahead(play, frame, aim, body) -> boolean.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any
local CLIPS = require(ReplicatedStorage:WaitForChild("Clips")) :: any

export type Body = { char: Model, from: Vector3, to: Vector3, radius: number }
export type Aim = { root: CFrame, rig: any, wdef: any } -- who strikes: the root part's CFrame, the rig (Kinematics) and the weapon

local TouchGuess = {}

-- As CombatServer.capsuleOf: studs under and over the root at scale 1, and the radius.
local STAND, LYING = { -2.7, 2.2, 1, 0.35 }, { -2.7, -1.4, 2.1, 0 }
local LYING_IN = { knockdown = true, downed = true }
local UNTOUCHED = { dead = true, dash = true } -- a dash may slip the blow: that is for the server to say
local SAMPLES, LOOK = 8, 0.25 -- samples a frame, as the server; frames between two samples of a whole swing
local CLOSE = 1.3 -- studs: a swing that passes this near a body it wounds has met it, to the eye

local function sheltered(at: Vector3): boolean
	for _, zone in CollectionService:GetTagged("NoPvP") do
		if zone:IsA("BasePart") then
			local p, h = zone.CFrame:PointToObjectSpace(at), zone.Size / 2
			if math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z then return true end
		end
	end
	return false
end

-- The capsule of someone a blow can meet, or nil. `player`: you strike at another player's body.
function TouchGuess.body(char: Model, root: BasePart, player: boolean?): Body?
	local phase = char:GetAttribute("CombatPhase")
	if type(phase) ~= "string" or UNTOUCHED[phase] or (player and sheltered(root.Position)) then return nil end
	local size, scale = if LYING_IN[phase] then LYING else STAND, char:GetScale()
	local at = root.Position
	local up = if char:GetAttribute("Swim") then root.CFrame.UpVector else Vector3.yAxis -- a swimmer is met where the body lies
	return { char = char, from = at + up * size[1] * scale, to = at + up * size[2] * scale, radius = size[3] * scale + size[4] }
end

local scratch = {}
-- The weapon at frame `at` of `clip`, seen from the root part, as the server holds it for the test.
local function weapon(clip: any, at: number, move: any, aim: Aim): (Vector3?, Vector3)
	local pose, roll, yaw = CLIPS.sample(clip, at, scratch)
	pose.yaw = yaw
	local base, tip, blade = KIN.striker(aim.rig, pose, aim.wdef, move.src, roll)
	pose.yaw = nil
	if not base then return nil, Vector3.zero end
	if clip.type == "thrust" and blade and blade.grip and move.src ~= "Butt" then
		base = blade.grip.Position + blade.axis * math.min(0.5, (tip - blade.grip.Position).Magnitude)
	end
	return base, tip
end

-- A clip's whole swing, sampled once: it is the same at every blow.
type Swing = { scale: number, at: { number }, base: { Vector3 }, tip: { Vector3 } }
local swings: { [any]: Swing } = setmetatable({}, { __mode = "k" }) :: any
local function swingOf(clip: any, play: any, aim: Aim): Swing
	local swing = swings[clip]
	if swing and swing.scale == aim.rig.scale then return swing end
	swing = { scale = aim.rig.scale, at = {}, base = {}, tip = {} }
	for at = play.clip.marks.HitStart, play.clip.marks.HitEnd, LOOK do
		local base, tip = weapon(clip, at, play.move, aim)
		if base then
			table.insert(swing.at, at)
			table.insert(swing.base, base)
			table.insert(swing.tip, tip)
		end
	end
	swings[clip] = swing
	return swing
end

-- The first frame from `from` on in which `clip` meets the body, if any.
local function meets(clip: any, from: number, play: any, aim: Aim, body: Body): number?
	local swing = swingOf(clip, play, aim)
	local low, high = aim.root:PointToObjectSpace(body.from), aim.root:PointToObjectSpace(body.to)
	for i, at in swing.at do
		if at >= from then
			local tip = swing.tip[i]
			if KIN.segDist(swing.base[i], tip, low, high) <= body.radius then return at end
			if i > 1 and KIN.segDist(swing.tip[i - 1], tip, low, high) <= body.radius then return at end
		end
	end
	return nil
end

-- Will the swing you see still meet this body?
function TouchGuess.ahead(play: any, frame: number, aim: Aim, body: Body): boolean
	return meets(play.clip, frame, play, aim, body) ~= nil
end

-- Follows the weapon you see from where the last call ended up to `frame`: the first body it meets, and the frame of the clip in which it does.
-- The swing that wounds (clip.hit) may differ from the one you see. It has to meet the body too, at any time; and where the one you see
-- only passes close by, it stops at its nearest. `play.met[char]`: what was met already.
function TouchGuess.sweep(play: any, frame: number, aim: Aim, bodies: { Body }): (Body?, number)
	local clip, move, marks = play.clip, play.move, play.clip.marks
	local from, to = math.max(play.swept or 0, marks.HitStart), math.min(frame, marks.HitEnd)
	if to <= from then return nil, 0 end
	local steps = math.clamp(math.ceil((to - from) * SAMPLES), 1, 32)
	local last: Vector3?, refused: { [Model]: boolean } = play.sweptTip, {}
	for i = if last then 1 else 0, steps do
		local at = from + (to - from) * i / steps
		local base, tip = weapon(clip, at, move, aim)
		if not base then return nil, 0 end
		local a, b = aim.root * base, aim.root * tip
		for _, body in bodies do
			local met = play.met[body.char]
			if not met then
				met = { near = math.huge }
				play.met[body.char] = met
			end
			if not refused[body.char] and (not met.shown or (move.rehit and at - met.shown >= move.rehit)) then
				local gap = KIN.segDist(a, b, body.from, body.to)
				if gap > body.radius and last then gap = math.min(gap, (KIN.segDist(last, b, body.from, body.to))) end
				gap -= body.radius
				local passed = gap > met.near + 0.02 and met.near <= CLOSE and not meets(clip, at, play, aim, body)
				if gap <= 0 or passed then
					local wound = meets(clip.hit or clip, if met.wound then met.wound + move.rehit else 0, play, aim, body)
					if wound then
						met.shown, met.wound, met.near = at, wound, math.huge
						play.swept, play.sweptTip = at, b
						return body, at
					end
					refused[body.char] = true -- (not asked again before the next frame)
				end
				met.near = math.min(met.near, gap)
			end
		end
		last = b
	end
	play.swept, play.sweptTip = to, last
	return nil, 0
end

return TouchGuess
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.ClearView', class = 'ModuleScript', source = [=[
--!strict
-- ClearView: plants that stand between the view and the player turn see-through, so the player is never lost behind them.
-- Dependencies: workspace.ElysiumMap (parts named Trunk, Leaves, Leaves1; Bush, Fern, Birch in folders named Plants).
-- API: step(dt, char, root) by ParkourClient after the camera is placed; mark(part) for code that already knows what is in the way (TravelCam).
local CFG = {
	Fade = 0.78, In = 12, Out = 4, Hold = 0.25, -- how see-through, how quickly it goes and comes back (per second), and the seconds it stays after the way is free
	Every = 0.1, -- seconds between two looks
	Most = 24, -- plants faded at once
	Pierce = 4, -- plants one ray looks through
	Points = { 1.6, 0, -1.8 }, -- heights on the body that must be seen, from its middle
	Fill = 0.85, -- a bush counts as filling this share of its box
	Cell = 48,
	Near = 9, -- a trunk this near behind the player goes first: before it stops the default camera
}
local PLANT = { Trunk = true, Leaves = true, Leaves1 = true }
local SMALL = { Bush = true, Fern = true, Birch = true } -- these can't be hit by a ray

local faded: { [BasePart]: { seen: number, fade: number } } = {}
local count = 0
local cells: { [string]: { [BasePart]: boolean } } = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local near = OverlapParams.new()
near.FilterType = Enum.RaycastFilterType.Exclude

local ClearView = {}
function ClearView.mark(part: BasePart)
	local f = faded[part]
	if f then
		f.seen = os.clock()
	elseif count < CFG.Most then
		count += 1
		faded[part] = { seen = os.clock(), fade = 0 }
	end
end

local function key(x: number, z: number): string
	return math.floor(x / CFG.Cell) .. "," .. math.floor(z / CFG.Cell)
end
local function plants(folder: Instance)
	local function add(part: Instance)
		if not (part:IsA("BasePart") and SMALL[part.Name]) then return end
		local k = key(part.Position.X, part.Position.Z)
		cells[k] = cells[k] or {}
		cells[k][part] = true
	end
	folder.ChildAdded:Connect(add)
	folder.ChildRemoved:Connect(function(part)
		if not part:IsA("BasePart") then return end
		local cell = cells[key(part.Position.X, part.Position.Z)]
		if cell then cell[part] = nil end
		if faded[part] then -- streamed out: nothing left to give back
			part.LocalTransparencyModifier = 0
			faded[part] = nil
			count -= 1
		end
	end)
	for _, part in folder:GetChildren() do add(part) end
end
local function wood(folder: Instance)
	local function look(child: Instance)
		if child.Name == "Plants" and child:IsA("Folder") then plants(child) end
	end
	folder.ChildAdded:Connect(look)
	for _, child in folder:GetChildren() do look(child) end
end

local function look(eye: Vector3, char: Model, root: BasePart)
	for _, y in CFG.Points do
		params.FilterDescendantsInstances = { char }
		local target = root.Position + Vector3.yAxis * y
		for _ = 1, CFG.Pierce do
			local hit = workspace:Raycast(eye, target - eye, params)
			if not hit then break end
			local part = hit.Instance :: BasePart
			if PLANT[part.Name] and part.Anchored then
				ClearView.mark(part)
			elseif part.Transparency < 0.5 then
				break -- a wall: that is the camera's business
			end
			params:AddToFilter(part)
		end
	end
	near.FilterDescendantsInstances = { char }
	local back = ((eye - root.Position) * Vector3.new(1, 0, 1))
	if back.Magnitude > 1 then
		back = back.Unit
		for _, part in workspace:GetPartBoundsInRadius(root.Position + back * 4, CFG.Near, near) do
			if part.Name == "Trunk" and part.CanCollide and part.Anchored then
				local to = (part.Position - root.Position) * Vector3.new(1, 0, 1)
				local along = to:Dot(back)
				if along > 0 and (to - back * along).Magnitude < CFG.Near / 2 then ClearView.mark(part) end
			end
		end
	end
	-- bushes: an egg as big as the bush, and the line from the view to the body
	local x0, x1 = math.min(eye.X, root.Position.X) - 10, math.max(eye.X, root.Position.X) + 10
	local z0, z1 = math.min(eye.Z, root.Position.Z) - 10, math.max(eye.Z, root.Position.Z) + 10
	for cx = math.floor(x0 / CFG.Cell), math.floor(x1 / CFG.Cell) do
		for cz = math.floor(z0 / CFG.Cell), math.floor(z1 / CFG.Cell) do
			for part in cells[cx .. "," .. cz] or {} do
				local size = part.Size / 2 * CFG.Fill + Vector3.one * 0.5
				local a, b = part.CFrame:PointToObjectSpace(eye) / size, part.CFrame:PointToObjectSpace(root.Position) / size
				local way = b - a
				local t = math.clamp(-a:Dot(way) / math.max(way:Dot(way), 1e-6), 0, 1)
				if (a + way * t).Magnitude < 1 then ClearView.mark(part) end
			end
		end
	end
end

local nextLook, started = 0, false
function ClearView.step(dt: number, char: Model, root: BasePart)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local now = os.clock()
	if not started then
		local function map(m: Instance)
			m.ChildAdded:Connect(wood)
			for _, child in m:GetChildren() do wood(child) end
		end
		local m = workspace:FindFirstChild("ElysiumMap")
		if m then
			started = true
			map(m)
		end
	end
	if now >= nextLook then
		nextLook = now + CFG.Every
		if cam.CameraType == Enum.CameraType.Custom then look(cam.CFrame.Position, char, root) end
	end
	for part, f in faded do
		local goal = if now - f.seen < CFG.Hold and part.Parent then CFG.Fade else 0
		f.fade += (goal - f.fade) * (1 - math.exp(-math.min(dt, 0.1) * (if goal > 0 then CFG.In else CFG.Out)))
		if goal == 0 and f.fade < 0.02 then
			part.LocalTransparencyModifier = 0
			faded[part] = nil
			count -= 1
		else
			part.LocalTransparencyModifier = f.fade
		end
	end
end

return ClearView
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.TravelCam', class = 'ModuleScript', source = [=[
--!strict
-- TravelCam: a wider, lower camera while roaming; the normal camera as soon as you fight or are hit.
-- The figure stands in the middle, always (the user's word, Dec 24). In a fight the view swings up a little and back round the figure, so the opponent's weapon can be read over the shoulder.
-- Dependencies: ClearView (trees never push the view), ElysiumUI (settings TravelCamera, ReducedMotion), the default Roblox camera, attributes CombatState, CombatPhase, Parkour, Sprinting, Traverse.
-- API: Start() once; step(dt, char, root, hum) by ParkourClient, last in its camera step (before the head-injury sway);
--      lens() / setLens(value) = the field of view the rest of the game wants, for code that writes it while a frame is drawn (MountClient).
-- Off until Lighting has the attribute TravelCam = 1.
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CLEAR = require(ReplicatedStorage:WaitForChild("ClearView")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
if UI.Settings.TravelCamera == nil then UI.Settings.TravelCamera = true end

local CFG = {
	Back = 15, -- studs further back than the player's own zoom
	SprintBack = 10, -- a little less while sprinting, so running keeps its speed
	Up = 4.2, -- camera and aim rise together, so the figure stands lower in the picture
	Side = 0, -- studs to the side: none, the figure stays in the middle
	Fov = 55, -- narrower lens: far places grow against the figure (normal 70)
	-- the player's own zoom decides how much of this is laid on: nothing when close, less when already far
	ZoomFrom = 5, ZoomFull = 10, ZoomLess = 20, ZoomNone = 45,
	-- how fast each thing settles (seconds until nearly there); all of them start and stop softly
	OpenOver = 3.5, OpenTime = 2.8, FightTime = 0.8, CloseTime = 2.2, OffsetTime = 3, -- (OpenOver: the seconds over which the goal itself moves, so the opening starts from nothing)
	FightTilt = 12, FightBack = 2, -- in a fight: degrees the view swings up round the figure and looks down more, and studs further back
	TiltLow = -60, TiltFull = -20, TiltFade = -5, TiltHigh = 25, -- between the middle two (degrees up) all of it; none for whoever looks steeply down, or up at something tall
	FightSide = 0, FightUp = 0, FightIn = 1.2, FightOut = 2.6, -- studs aside and up without turning (both take the figure out of the middle), and the seconds it takes to go there and back
	WalkFirst = 2, MoveFrom = 5, -- seconds on the move (faster than MoveFrom studs/s, also on a horse) before the view opens; standing takes the count back at half speed
	FightHold = 8, -- quiet seconds after a fight before it may open again
	Roof = 45, RoofHold = 1.2, -- something overhead this near and this long = indoors; a branch or gate in passing changes nothing
	ParkourHold = 1.2, -- seconds after a wall run, vault or climb before the view moves sideways again
	-- while it opens, the view rises a little towards the horizon or tall things ahead: one movement, once, and any steering ends it
	Pitch = -1.5, LookUp = 0.42, LookMax = 9, LookFar = 700,
	LookMost = 10, -- degrees at most
	LookLow = -32, LookHigh = 14, -- a view steeper than this was chosen on purpose and stays
	Skin = 1, Thin = 2.5, -- distance kept from walls; posts thinner than this never move the camera
	Probe = 0.6, Wide = 2.4, -- the wide probe draws the view in gently before a wall is reached, the narrow one is the limit
	Ahead = 0.35, AheadMost = 0.4, -- on the move or while the view turns, the walls of this many seconds from now draw it in by up to this share
	Shoulder = 0.9, -- in a passage: distance kept between the shoulder view and the wall beside or the ceiling above, before the view has to come closer
	WallSoft = 6, WallHard = 22, WallOut = 3.2, -- how quickly each of them moves it, and the seconds in which it goes back
	ZoomRate = 6, -- the player's zoom is followed softly
	-- even running (see `steady`); TC_Steady = 0 shows the bare engine for comparison
	Steady = 1, PhysicsRate = 240, -- Roblox moves bodies in whole steps of 1/240 s, so 3, 4 or 5 of them fall into a picture
	SteadyFrom = 4, SteadyMost = 0.35, -- from this speed on, and never more studs than this
	RiseRate = 12, RiseAir = 40, RiseMost = 0.8, -- how closely the view follows height on the ground and in a jump, and the studs it may trail
}
-- values can be tried live: Lighting attributes TC_Back, TC_Up, TC_Side, TC_Fov ... 
local function v(k: string): number
	local a = Lighting:GetAttribute("TC_" .. k)
	return if type(a) == "number" then a else (CFG :: any)[k]
end

-- a value on a critically damped spring: moves off softly, arrives softly, never swings past, never jumps when the goal changes
type Glide = { x: number, v: number }
local function glide(g: Glide, goal: number, seconds: number, dt: number): number
	local rate = 5.8 / math.max(seconds, 0.05)
	local off = g.x - goal
	local push = (g.v + rate * off) * dt
	local fade = math.exp(-rate * dt)
	g.x, g.v = goal + (off + push) * fade, (g.v - rate * push) * fade
	return g.x
end
local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local open: Glide = { x = 0, v = 0 }
local aim, backTo = 0, CFG.Back -- the goal of `open` on its way to 1; how far back it stands while roaming
local back: Glide = { x = CFG.Back, v = 0 }
local side: Glide = { x = CFG.Side, v = 0 }
local up: Glide = { x = CFG.Up, v = 0 }
local guard: Glide = { x = 0, v = 0 } -- how far it stands over the shoulder, 0 to 1
local turn: Glide = { x = 0, v = 0 } -- degrees a second the view is rising or sinking by itself
local lastFight, lastTouch, lastParkour, walkedFor, nextLook = -99, -99, -99, 0, 0
local roof, roofSince, tall = false, 0, 0
local health = math.huge
local room: Glide = { x = 1, v = 0 } -- share of the way back that no wall takes
local beside: Glide = { x = 1, v = 0 } -- share of the way to the side, and up, that no wall or ceiling takes
local above: Glide = { x = 1, v = 0 }
local lastPitch = nil :: number?
local lastLook, swing = Vector3.zAxis, 0 -- how fast the view turns sideways, smoothed (radians a second)
local tilted, tiltAxis = 0, Vector3.xAxis -- our own look down, taken off again before Roblox's camera reads the look
local lens, shown = nil :: number?, 0 -- the lens the rest of the game wants; ours lies on top only while the frame is drawn
local zoom = CFG.ZoomFull
local rise, risen = 0, 0 -- degrees the view rises over this opening, and how far it had opened at the last frame
local running = false -- the view is open or on its way
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

-- only the player's OWN fighting closes the view, so the camera never gives away somebody hiding nearby
local QUIET = { [""] = true, idle = true, none = true, sprint = true, run = true, walk = true, dash = true }
local function fighting(char: Model): boolean
	local s, p = char:GetAttribute("CombatState"), char:GetAttribute("CombatPhase")
	return (s ~= nil and not QUIET[string.lower(tostring(s))]) or (p ~= nil and not QUIET[string.lower(tostring(p))])
end

-- a wall, a rock, the ground: something that moves the view (not a person, a post or a tree)
local function solid(part: BasePart): boolean
	local size = part.Size
	return part.Name ~= "Trunk" and (part:IsA("Terrain") or math.min(size.X, size.Z) >= CFG.Thin or math.max(size.X, size.Z) >= CFG.Thin * 2)
end

-- how much of the way back is free; thin things and trees are looked past
local function freeWay(from: Vector3, way: Vector3, radius: number): number
	local start, left = from, way
	for _ = 1, 4 do
		local hit = workspace:Spherecast(start, radius, left, params)
		if not hit then return 1 end
		local part = hit.Instance :: BasePart
		if part.Name == "Trunk" then
			CLEAR.mark(part)
		elseif solid(part) then
			return math.clamp(((start - from).Magnitude + hit.Distance - v("Skin")) / way.Magnitude, 0.05, 1)
		end
		local past = hit.Distance + 1.5
		if past >= left.Magnitude then return 1 end
		start += left.Unit * past
		left -= left.Unit * past
	end
	return 1
end

-- How much of a step sideways or up is free, with a little room to spare; quickly in, slowly out. used: what the view already
-- takes of that way. Second result: the room between the view and that wall.
local function freeStep(g: Glide, from: Vector3, way: Vector3, used: number, dt: number): (number, number)
	local long = way.Magnitude
	if long < 0.05 then return g.x, math.huge end
	local keep = v("Shoulder")
	local hit = workspace:Raycast(from, way.Unit * (used + long + v("Wide")), params)
	if hit and not solid(hit.Instance :: BasePart) then hit = nil end
	local free = if hit then math.clamp((hit.Distance - used - keep) / long, 0, 1) else 1
	if free < g.x then
		g.x += (free - g.x) * (1 - math.exp(-dt * v("WallSoft")))
		g.v = 0
	else
		glide(g, free, v("WallOut"), dt)
	end
	return g.x, if hit then hit.Distance - used - g.x * long else math.huge
end

-- Even running. The engine moves the body in whole physics steps, but a picture lasts no whole number of them: at 60 a
-- second the run advances by 3, 4 or 5 steps, a jitter of 25 to 33 % that the camera copies. The missing (or surplus)
-- part of a step is laid on again, on the shown body and the view alike. Only looks: the root part, its speed and
-- everything the server sees stay as they are. Heights are followed softly, so plate edges and folds in the ground don't knock the view.
local owed, even = 0, 1 / 60 -- seconds the shown world is ahead of the physics; how long a picture lasts, smoothed
local lastPos, lastVel = nil :: Vector3?, Vector3.zero
local rise0, riseV = 0, 0
local stuck = 0 -- pictures in a row without a move although the body has speed: it pushes against something
-- The body is shown a little aside from its root. Characters have Motor6Ds or Roblox's newer AnimationConstraints (the
-- default since 2026), so the ways to do it are tried in turn until the hips really follow; if none does, the view stays bare too.
-- Root: the whole figure goes aside for the picture alone and is back in its place before the next physics step, so speed, hits and
-- the server never see it (Dec 24 in Studio: today's joints obey neither an attachment nor a pose set this late in the frame)
local WAYS = { "C0", "Attachment", "Transform", "Root", "none" }
local rootAside, rootTrue, rootShown = nil :: BasePart?, CFrame.identity, CFrame.identity
local function rootBack()
	local r = rootAside
	if not r then return end
	rootAside = nil
	if not r.Parent then return end
	local at = r.CFrame
	r.CFrame = if at == rootShown then rootTrue else at + (rootTrue.Position - rootShown.Position) -- (moved by someone since: their word counts)
end
local hips, hipsOf, low = nil :: any, nil :: Model?, nil :: BasePart?
local hipsRest, hipsSet = CFrame.identity, nil :: CFrame?
local way, wayTried, wayWorked, wayKept = 1, 0, 0, false
local asideNow = Vector3.zero

local function readHips(): CFrame
	if WAYS[way] == "C0" then return hips.C0 end
	return if WAYS[way] == "Attachment" then hips.Attachment0.CFrame else hips.Transform
end
local function writeHips(cf: CFrame)
	if WAYS[way] == "C0" then
		hips.C0 = cf
	elseif WAYS[way] == "Attachment" then
		hips.Attachment0.CFrame = cf
	else
		hips.Transform = cf
	end
end
-- a way that suits this kind of joint
local function nextWay(char: Model, root: BasePart, from: number)
	way, wayTried, wayWorked, wayKept, hipsSet = from, 0, 0, false, nil
	local kind = if hips and hips:IsA("Motor6D") then 1 elseif hips and hips:IsA("AnimationConstraint") and hips.Attachment0 and hips.Attachment0.Parent == root then 2 else 4
	if way < kind or (kind == 1 and way == 2) then way = if kind == 1 and way == 2 then 3 else kind end
	char:SetAttribute("SteadyBy", WAYS[way]) -- to be read while testing
end

-- returns whether the body follows
local function showBody(char: Model, root: BasePart, by: Vector3): boolean
	if hipsOf ~= char or not (hips and hips.Parent) then
		hipsOf, asideNow = char, Vector3.zero
		low = char:FindFirstChild("LowerTorso") :: BasePart?
		hips = low and low:FindFirstChild("Root")
		nextWay(char, root, 1)
	end
	if WAYS[way] == "none" then return false end
	local still = by.Magnitude < 0.004
	if WAYS[way] == "Root" then
		rootBack()
		if still then return true end
		local before = (low :: BasePart).Position
		rootAside, rootTrue = root, root.CFrame
		root.CFrame = rootTrue + by
		rootShown = root.CFrame
		if not wayKept and by.Magnitude > 0.03 then
			wayTried += 1
			if ((low :: BasePart).Position - before - by).Magnitude < by.Magnitude * 0.3 then wayWorked += 1 end
			if wayTried >= 6 then
				wayKept = wayWorked >= 4
				if not wayKept then
					rootBack()
					nextWay(char, root, way + 1)
					return false
				end
			end
		end
		return true
	end
	if still and not hipsSet then return true end
	-- whoever else sets the joint's rest wins; the pose of an animated joint is new every frame anyway
	local now = readHips()
	if not hipsSet or now ~= hipsSet then hipsRest = now end
	local was = (low :: BasePart).Position
	if still then
		writeHips(hipsRest)
		hipsSet, asideNow = nil, Vector3.zero
		return true
	end
	local lay = root.CFrame:VectorToObjectSpace(by)
	if WAYS[way] == "Transform" then
		local rest = if hips:IsA("Motor6D") then hips.C0 else hips.Attachment0.CFrame
		lay = rest:VectorToObjectSpace(lay)
	end
	writeHips(CFrame.new(lay) * hipsRest)
	hipsSet = readHips()
	if not wayKept then
		local want = if WAYS[way] == "Transform" and hipsRest == now then by else by - asideNow
		if want.Magnitude > 0.03 then
			wayTried += 1
			if ((low :: BasePart).Position - was - want).Magnitude < want.Magnitude * 0.3 then wayWorked += 1 end
			if wayTried >= 6 then
				if wayWorked >= 4 then
					wayKept = true
				else
					writeHips(hipsRest)
					asideNow = Vector3.zero
					nextWay(char, root, way + 1)
					return false
				end
			end
		end
	end
	asideNow = by
	return true
end

local function steady(dt: number, cam: Camera, char: Model, root: BasePart, hum: Humanoid)
	local pos, vel, was = root.Position, root.AssemblyLinearVelocity, lastPos
	lastPos = pos
	local own = v("Steady") > 0 and cam.CameraType == Enum.CameraType.Custom and hum.Health > 0 and not hum.SeatPart and not root.Anchored
	if not own or hipsOf ~= char or not was or (pos - was).Magnitude > 6 then -- a new body, a seat, a scene, a leap through space
		owed, rise0, riseV, lastVel = 0, pos.Y, 0, vel
		showBody(char, root, Vector3.zero)
		return
	end
	-- a hitch is shown as what it is, the small wobble of the clock is not
	local odd = math.abs(dt - even) > even * 0.35
	even += (dt - even) * (if odd then 0.25 else 0.08)
	local mean, moved = (vel + lastVel) / 2, pos - was
	lastVel = vel
	local speed, by = mean.Magnitude, Vector3.zero
	if speed > v("SteadyFrom") then
		local took = moved:Dot(mean) / (speed * speed) -- seconds of physics in this step
		local aside = (moved - mean * took).Magnitude
		stuck = if moved.Magnitude < 0.01 then stuck + 1 else 0
		if stuck > 1 or math.abs(took - dt) > 0.01 or aside > 0.35 * moved.Magnitude + 0.02 then
			took = if odd then dt else even -- pushed, stopped or set down by something else: nothing to even out
		else
			local rate = v("PhysicsRate")
			took = math.round(took * rate) / rate
		end
		owed = (owed + (if odd then dt else even) - took) * math.exp(-1.5 * dt)
		owed = math.clamp(owed, -0.014, 0.014)
		by = vel * owed
		if by.Magnitude > v("SteadyMost") then by = by.Unit * v("SteadyMost") end
	else
		owed *= math.exp(-12 * dt)
		by = vel * owed
	end
	if not showBody(char, root, by) then by = Vector3.zero end -- never one without the other
	-- height: runs up a slope without trailing, takes a fold or an edge as a soft curve
	local y, most = pos.Y + by.Y, v("RiseMost")
	local w = v("RiseRate") + (v("RiseAir") - v("RiseRate")) * smooth(15, 35, math.abs(vel.Y))
	local h = dt / 4
	for _ = 1, 4 do
		local off = y - rise0
		riseV += w * w * off * h
		rise0 += (riseV + 2 * w * off) * h
	end
	rise0 = math.clamp(rise0, y - most, y + most)
	cam.CFrame += Vector3.new(by.X, rise0 - pos.Y, by.Z)
end

local TravelCam = {}
local place
function TravelCam.step(dt: number, char: Model, root: BasePart, hum: Humanoid)
	local cam = workspace.CurrentCamera
	if not cam then return end
	rootBack() -- (normally long done)
	place(dt, char, root, hum)
	steady(math.clamp(dt, 1e-3, 0.1), cam, char, root, hum)
end

function place(dt: number, char: Model, root: BasePart, hum: Humanoid) -- where the view stands
	local cam = workspace.CurrentCamera
	if not cam then return end
	dt = math.min(dt, 0.1)
	local now = os.clock()
	local moving = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > v("MoveFrom")
	-- own fighting, or being hit by anyone, brings the normal camera back
	if fighting(char) or hum.Health < health then lastFight = now end
	health = hum.Health
	local calm = now - lastFight > v("FightHold")
	walkedFor = if calm then math.clamp(walkedFor + (if moving then dt else -dt / 2), 0, v("WalkFirst")) else 0

	if now >= nextLook then
		nextLook = now + 0.3
		local seat = hum.SeatPart
		params.FilterDescendantsInstances = { char, seat and (seat:FindFirstAncestorWhichIsA("Model") or seat) or char } -- the horse is no wall either
		local covered = workspace:Raycast(root.Position, Vector3.yAxis * v("Roof"), params) ~= nil
		if covered == roof then roofSince = now elseif now - roofSince > v("RoofHold") then roof, roofSince = covered, now end
		-- how high does the world stand straight ahead? four rays, about three times a second
		local flat = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		tall = 0
		if walkedFor > 0 and not running and flat.Magnitude > 0.1 then -- only wanted at the moment the view opens
			for _, deg in { 26, 20, 14, 8 } do
				local a = math.rad(deg)
				if workspace:Raycast(root.Position + Vector3.yAxis * 3, (flat.Unit * math.cos(a) + Vector3.yAxis * math.sin(a)) * v("LookFar"), params) then
					tall = deg
					break
				end
			end
		end
	end

	if cam.CameraType ~= Enum.CameraType.Custom then -- a scene or menu holds the camera
		open.x, open.v, aim, turn.x, turn.v, lastPitch, running, walkedFor = 0, 0, 0, 0, 0, nil, false, 0
		guard.x, guard.v = 0, 0
		return
	end
	-- it takes a walk to open, but standing still does not close it
	local may = UI.Settings.TravelCamera and Lighting:GetAttribute("TravelCam") == 1 and hum.Health > 0 and calm and not roof
	local on = may and (running or walkedFor >= v("WalkFirst"))
	if on and not running then
		-- a view steeper than LookLow or LookHigh was chosen on purpose and stays
		local pitch = math.deg(math.asin(math.clamp(cam.CFrame.LookVector.Y, -1, 1)))
		local to = math.clamp(math.max(-v("Pitch"), tall * v("LookUp")), 0, v("LookMax"))
		rise = if UI.Settings.ReducedMotion or pitch < v("LookLow") or pitch > v("LookHigh") then 0 else math.clamp(to - pitch, -v("LookMost"), v("LookMost"))
	end
	running = on == true
	local settle = if on then v("OpenTime") elseif calm then v("CloseTime") else v("FightTime")
	aim = if on then math.min(1, math.max(aim, open.x) + dt / v("OpenOver")) else 0
	local e = math.clamp(glide(open, aim, settle, dt), 0, 1)
	local g = math.clamp(glide(guard, if calm or hum.Health <= 0 then 0 else 1, if calm then v("FightOut") else v("FightIn"), dt), 0, 1)
	local ownZoom = (cam.CFrame.Position - cam.Focus.Position).Magnitude
	if e < 0.001 and g < 0.001 then
		lastPitch, zoom, risen, room.x, room.v = nil, ownZoom, 0, 1, 0
		beside.x, beside.v, above.x, above.v = 1, 0, 1, 0
		return
	end
	zoom += (ownZoom - zoom) * (1 - math.exp(-dt * v("ZoomRate")))
	local close = smooth(v("ZoomFrom"), v("ZoomFull"), zoom)
	e *= close
	g *= close
	local far = e * (1 - smooth(v("ZoomLess"), v("ZoomNone"), zoom))
	lens = cam.FieldOfView
	cam.FieldOfView += (v("Fov") - 70) * e
	shown = cam.FieldOfView

	local parkour, hook = char:GetAttribute("Parkour") ~= nil, char:GetAttribute("Traverse") ~= nil
	if parkour then lastParkour = now end
	local busy = hook or now - lastParkour < v("ParkourHold")
	local time = v("OffsetTime")
	if moving then backTo = if char:GetAttribute("Sprinting") == true then v("SprintBack") else v("Back") end -- stopping moves nothing
	glide(back, backTo, time, dt)
	glide(side, if busy then 0 else v("Side"), time, dt)
	glide(up, if hook then 0 else v("Up"), time, dt)

	-- the view rises with the opening and only then; whoever steers has it to themselves
	local cf = cam.CFrame
	local pitch = math.deg(math.asin(math.clamp(cf.LookVector.Y, -1, 1)))
	if lastPitch and math.abs(pitch - lastPitch) > 0.05 then lastTouch = now end
	if now - lastTouch < 0.1 or busy then rise = 0 end
	glide(turn, if on then rise * math.max(0, open.x - risen) / dt else 0, 0.3, dt)
	risen = open.x
	if math.abs(turn.x) > 0.01 then
		cf *= CFrame.Angles(math.rad(turn.x * dt), 0, 0)
		pitch += turn.x * dt
	end
	lastPitch = pitch

	-- only our own offset is added, so the landing dip and other camera moves stay
	local focus = cam.Focus.Position
	-- in a doorway, a passage or under a low ceiling the view gives up its place over the shoulder first and comes closer only after that
	local overSide = cf.RightVector * (side.x * e + v("FightSide") * g)
	local overUp = Vector3.yAxis * (up.x * e + v("FightUp") * g)
	local base = cf.Position - focus - cf.LookVector * (back.x * far + v("FightBack") * g)
	local level = Vector3.new(base.X, 0, base.Z).Magnitude
	local tilt = v("FightTilt") * g * math.clamp((pitch - v("TiltLow")) / (v("TiltFull") - v("TiltLow")), 0, 1) * math.clamp((v("TiltHigh") - pitch) / (v("TiltHigh") - v("TiltFade")), 0, 1)
	local climb = level * math.sin(math.rad(tilt)) -- how much higher the swing brings the view
	local upShare, upRoom = freeStep(above, focus, overUp + Vector3.yAxis * climb, math.max(0, base.Y), dt)
	overUp *= upShare
	tilt *= upShare
	local sideShare, sideRoom = freeStep(beside, focus, overSide, 0, dt)
	overSide *= sideShare
	local wide = math.clamp(math.min(upRoom, sideRoom) - 0.2, v("Probe"), v("Wide")) -- (a wall the view runs along is no wall in its way)
	tilted, tiltAxis = math.rad(tilt), cf.RightVector
	local swung = CFrame.fromAxisAngle(tiltAxis, -tilted)
	local dir = swung * base + overSide + overUp
	local limit, soft = freeWay(focus, dir, v("Probe")), freeWay(focus, dir, wide)
	-- round a corner the wall comes from the side: look where the camera will stand in a moment
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	swing += (math.clamp(lastLook:Angle(look, Vector3.yAxis) / math.max(dt, 1 / 240), -4, 4) - swing) * (1 - math.exp(-dt * 10))
	lastLook = look
	local ahead = v("Ahead")
	local step = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1) * ahead
	if math.abs(swing) > 0.3 or step.Magnitude > 1.5 then
		if step.Magnitude < 0.1 or not workspace:Raycast(focus, step, params) then
			local later = freeWay(focus + step, CFrame.Angles(0, swing * ahead, 0) * dir, v("Probe"))
			soft = math.min(soft, math.max(later, 1 - v("AheadMost")))
		end
	end
	local free = math.min(limit, soft)
	if free < room.x then
		room.x += (free - room.x) * (1 - math.exp(-dt * v(if limit < room.x then "WallHard" else "WallSoft")))
		room.v = 0
	else
		glide(room, free, v("WallOut"), dt)
	end
	-- the wall check fades in with the view: with a wall right behind, nothing jumps when it starts to open
	cam.CFrame = CFrame.new(cf.Position:Lerp(focus + dir * room.x, smooth(0, 0.2, math.max(e, g)))) * swung * cf.Rotation
end

function TravelCam.lens(): number
	return lens or workspace.CurrentCamera.FieldOfView
end

function TravelCam.setLens(value: number)
	local cam = workspace.CurrentCamera
	if lens then
		cam.FieldOfView += value - lens
		lens, shown = value, cam.FieldOfView
	else
		cam.FieldOfView = value
	end
end

local started = false
function TravelCam.Start()
	if started then return end
	started = true
	UserInputService.InputChanged:Connect(function(i)
		local steering = i.UserInputType == Enum.UserInputType.Touch or i.KeyCode == Enum.KeyCode.Thumbstick2
			or (i.UserInputType == Enum.UserInputType.MouseMovement and UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default)
		if steering and i.Delta.Magnitude > 0.2 then lastTouch = os.clock() end
	end)
	RunService.PreSimulation:Connect(rootBack)
	-- sprint, gallop and landing read the lens between frames: they must find their own value, never ours
	RunService.Heartbeat:Connect(function()
		local cam = workspace.CurrentCamera
		if lens and cam and cam.FieldOfView == shown then cam.FieldOfView = lens end -- (else a tween set a new one since: that one counts)
		lens = nil
	end)
	-- Roblox's camera starts each frame from the look it finds, so our own look down comes off just before it runs; until then
	-- everything that aims by the view (hook, hands on things) sees what the player sees
	RunService:BindToRenderStep("TravelCamOff", Enum.RenderPriority.Camera.Value - 1, function()
		if tilted == 0 then return end
		local cam = workspace.CurrentCamera
		if cam and cam.CameraType == Enum.CameraType.Custom then
			cam.CFrame = CFrame.new(cam.CFrame.Position) * CFrame.fromAxisAngle(tiltAxis, tilted) * cam.CFrame.Rotation -- (turned from outside, so a shake or sway on top of it stays whole)
		end
		tilted = 0
	end)
end

return TravelCam
]=] })
table.insert(PATCHES, { path = 'ReplicatedStorage.Locomotion', hunks = { { [=[
--   walk / jog / run / sprint   four gaits blended by speed: heel strike, push-off
--              from the toes, the hips bob, sway and roll over the standing leg,
--              opposite arm and leg with the arms trailing, a steadied head
--   start, stop, sharp 180 turn   one-shot transitions laid over the stride
--   strafe     8 directions: the legs step along the way you move while the
--              body keeps facing where you look (lock-on, shift-lock)
--   backpedal  short, careful steps, weight back
--   jump, fall, land soft / land hard
--   dash       one pose set per kind: shoulder charge, roll, slide, backflip, blink
--   parkour    wall run, wall climb, kick-off, air dash, slide, vault, landing roll
--              (opts.parkour names the move; ParkourClient simulates it)
]=], [=[
--   walk / jog / run / sprint   four gaits blended by speed: heel strike, push-off
--              from the toes, the hips bob, sway and roll over the standing leg,
--              opposite arm and leg with the arms trailing, a steadied head
--   start, stop, turn   no poses of their own: springs carry the weight (Footwork), the
--              head turns first, then chest and hips, and the feet close with real steps
--   strafe     8 directions: the legs step along the way you move while the
--              body keeps facing where you look (lock-on, shift-lock)
--   backpedal  short, careful steps, weight back
--   jump       a leap off one leg on the run, off both from a stand; the legs reach for
--              the ground before they meet it and run on. Only a long fall lands hard
--   dash       one pose set per kind: shoulder charge, roll, slide, backflip, blink
--   parkour    wall run, wall climb, kick-off, air dash, slide, vault, landing roll
--              (opts.parkour names the move; ParkourClient simulates it)
]=] }, { [=[
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics"))
local BANK = require(ReplicatedStorage:WaitForChild("MoveBank"))
local LC = CFG.Loco
local LEG = KIN.Leg
]=], [=[
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics"))
local FOOT = require(ReplicatedStorage:WaitForChild("Footwork"))
local BANK = require(ReplicatedStorage:WaitForChild("MoveBank"))
local LC = CFG.Loco
local LEG = KIN.Leg
]=] }, { [=[
local function approach(cur, target, rate, dt) return cur + (target - cur) * (1 - math.exp(-rate * dt)) end
local function smooth(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
local TAU = math.pi * 2
local function wrapDeg(a) return (a + 180) % 360 - 180 end

---------------------------------------------------------------------------
-- CARRY POSES: the upper body while travelling with a weapon out of guard.
]=], [=[
local function approach(cur, target, rate, dt) return cur + (target - cur) * (1 - math.exp(-rate * dt)) end
local function smooth(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
local TAU = math.pi * 2
-- close to x while small, never past `most`
local function soft(x, most) return most * math.tanh(x / most) end
local function wrapDeg(a) return (a + 180) % 360 - 180 end
local function wrapRad(a) return (a + math.pi) % TAU - math.pi end

---------------------------------------------------------------------------
-- CARRY POSES: the upper body while travelling with a weapon out of guard.
]=] }, { [=[
	-- flat of the blade resting on the right shoulder
	greatsword = { pose = { RS = { 40, 0, 18 }, RE = { 128, 0, 0 }, RW = { -25, 0, 0 } },
		run = { RS = { 46, 0, 20 }, RE = { 124, 0, 0 }, RW = { -22, 0, 0 } }, swing = { 0.08, 0.8 } },
	-- upright at the side; levelled at the trail when running
	spear = { pose = { RS = { 8, 0, 12 }, RE = { 30, 0, 0 }, RW = { 40, 0, 0 } },
		run = { RS = { -10, 0, 14 }, RE = { 70, 0, 0 }, RW = { -55, 0, 0 } }, swing = { 0.15, 0.9 } },
	-- low and forward, ready
	dagger = { pose = { RS = { -10, 0, 10 }, RE = { 55, 0, 0 }, RW = { -60, 0, 0 } },
]=], [=[
	-- flat of the blade resting on the right shoulder
	greatsword = { pose = { RS = { 40, 0, 18 }, RE = { 128, 0, 0 }, RW = { -25, 0, 0 } },
		run = { RS = { 46, 0, 20 }, RE = { 124, 0, 0 }, RW = { -22, 0, 0 } }, swing = { 0.08, 0.8 } },
	-- upright at the side, the fist at the ribs so the butt clears the ground; levelled at the trail when running
	spear = { pose = { RS = { 24, 0, 12 }, RE = { 84, 0, 0 }, RW = { -30, 0, 0 } },
		run = { RS = { -10, 0, 14 }, RE = { 70, 0, 0 }, RW = { -55, 0, 0 } }, swing = { 0.15, 0.9 } },
	-- low and forward, ready
	dagger = { pose = { RS = { -10, 0, 10 }, RE = { 55, 0, 0 }, RW = { -60, 0, 0 } },
]=] }, { [=[

function L.new()
	return {
		phase = 0, speed = 0, prevSpeed = 0, accel = 0, air = 0,
		time = 0, sideS = 0, fwdS = 1, vy = 0, lastVy = 0,
		start = 0, stop = 0, turn = 0, turnSide = 1, jump = 0,
		landSoft = 0, landHard = 0, slowDir = Vector3.zero, slowSpeed = 0,
		dashT = 0, dashDur = 0.3, dashKind = nil, dashF = 1, dashS = 0,
		pkState = nil, pkT = 0, pkW = 0,
		move = {}, pkShown = {}, pkLast = {}, -- poses reused every frame
		curve = 0, seed = math.random() * 40,
	}
end

]=], [=[

function L.new()
	return {
		phase = 0, speed = 0, pace = 0, air = 0, airT = 0,
		time = 0, sideS = 0, fwdS = 1, vy = 0, lastVy = 0,
		lead = 1, leap = 0, landHard = 0, landPow = 0, skid = 0, exert = 0, low = 0,
		dashT = 0, dashDur = 0.3, dashKind = nil, dashF = 1, dashS = 0,
		pkState = nil, pkT = 0, pkW = 0, pkOut = 0, pkSlow = 0,
		move = {}, pkShown = {}, pkLast = {}, moveArms = {}, pkArms = {}, -- poses reused every frame
		seed = math.random() * 40,
		fw = FOOT.new(),
		frame = { x = 0, y = 0, z = 0, yaw = 0, point = 0, face = 0, scale = 1, rx = 1, rz = 0, bx = 0, bz = 1, vx = 0, vz = 0, speed = 0, grounded = true, dashing = false, aim = 0, own = 1 },
		gait = { phase = 0, duty = 0.5, swing = 0.2, alongX = 0, alongZ = -1, contact = 1, front = 0.5,
			R = { x = 0, z = 0, up = 0, toe = 0, u = 0, ahead = 0, homeX = 0, homeZ = 0, homeUp = 0 },
			L = { x = 0, z = 0, up = 0, toe = 0, u = 0, ahead = 0, homeX = 0, homeZ = 0, homeUp = 0 } },
	}
end

]=] }, { [=[
---------------------------------------------------------------------------
-- One-shot poses (added on top, weight = an envelope that rises and falls)
---------------------------------------------------------------------------
-- (on the ground the legs follow from the hips and the planted feet)
local START = { R = { -12, 0, 0 }, W = { -8, 0, 0 }, RS = { -30, 0, 6 }, LS = { 34, 0, -6 }, RE = { 60, 0, 0 }, LE = { 70, 0, 0 } }
local STOP = { R = { 11, 0, 0 }, W = { -4, 0, 0 }, RS = { 22, 0, 26 }, LS = { 22, 0, -26 }, RE = { 30, 0, 0 }, LE = { 30, 0, 0 } }
-- sharp 180: the outside foot plants and skids, the body drops and winds round it (authored turning left)
local TURN = { R = { 4, 28, -14 }, W = { -10, 30, 8 }, RS = { 10, 0, 40 }, LS = { -20, 0, -20 }, RE = { 35, 0, 0 }, LE = { 60, 0, 0 } }
local JUMP = { R = { -6, 0, 0 }, W = { 6, 0, 0 }, RH = { -14, 0, 0 }, LH = { -22, 0, 0 }, RK = { -6, 0, 0 }, LK = { -10, 0, 0 }, RA = { 30, 0, 0 }, LA = { 34, 0, 0 }, RS = { 70, 0, 16 }, LS = { 70, 0, -16 }, RE = { 30, 0, 0 }, LE = { 30, 0, 0 } }
local LAND_SOFT = { R = { -8, 0, 0 }, W = { -6, 0, 0 }, RS = { 10, 0, 14 }, LS = { 10, 0, -14 } }
local LAND_HARD = { R = { -26, 0, 0 }, W = { -22, 0, 0 }, N = { 20, 0, 0 },
	RS = { 20, 0, 26 }, RE = { 30, 0, 0 }, LS = { 58, 0, -10 }, LE = { 16, 0, 0 } }

-- rise fast, hold, fall: u is 0..1 through the one-shot
local function envelope(u, attack, release)
]=], [=[
---------------------------------------------------------------------------
-- One-shot poses (added on top, weight = an envelope that rises and falls)
---------------------------------------------------------------------------
local LAND_HARD = { R = { -20, 0, 0 }, W = { -20, 0, 0 }, N = { 18, 0, 0 },
	RS = { 20, 0, 26 }, RE = { 30, 0, 0 }, LS = { 58, 0, -10 }, LE = { 16, 0, 0 } }

-- In the air: how the body looks at these shares of a plain jump's speed (1 leaving the ground, 0 the
-- top, -1 meeting it again). Each row: hip, knee, ankle of the leading leg, the same of the trailing
-- one, chest, then the arm opposite the leading leg (shoulder, out, elbow) and the other arm.
local AIR_AT = { 1, 0.45, 0, -0.5, -1, -1.8 }
local LEAP = {
	{ 60, -74, 2, -36, -6, -46, -8, 56, 8, 64, -50, 12, 50 },
	{ 82, -42, -14, -40, -16, -48, 5, 66, 22, 40, -58, 26, 34 },
	{ 92, -100, -16, 46, -108, -34, -16, 44, 42, 46, -26, 46, 44 },
	{ 66, -40, -4, 34, -92, -28, -12, 30, 50, 40, -12, 52, 40 },
	{ 31, -15, 9, -4, -66, -22, -7, 26, 38, 44, -10, 36, 46 },
	{ 24, -26, 0, 2, -58, -20, -10, 52, 62, 34, 28, 66, 36 },
}
local HOP = {
	{ -6, -8, -40, -10, -6, -42, 5, 96, 12, 34, 84, 14, 40 },
	{ 2, -14, -46, -10, -12, -46, 8, 118, 20, 26, 104, 22, 30 },
	{ 62, -92, -20, 46, -88, -26, -13, 66, 38, 44, 56, 40, 48 },
	{ 40, -44, -6, 26, -42, -12, -9, 34, 50, 40, 26, 52, 42 },
	{ 16, -22, 4, 8, -22, 2, -3, 26, 38, 40, 20, 40, 40 },
	{ 26, -40, -4, 4, -34, -12, -8, 50, 64, 34, 44, 66, 36 },
}
local airRow = table.create(13, 0)
local function airAt(c, leap)
	local i = 1
	while i < #AIR_AT - 1 and c < AIR_AT[i + 1] do i += 1 end
	local t = math.clamp((AIR_AT[i] - c) / (AIR_AT[i] - AIR_AT[i + 1]), 0, 1)
	local i0, i3 = math.max(i - 1, 1), math.min(i + 2, #AIR_AT)
	local t2, t3 = t * t, t * t * t
	local w0, w1, w2, w3 = -0.5 * t3 + t2 - 0.5 * t, 1.5 * t3 - 2.5 * t2 + 1, -1.5 * t3 + 2 * t2 + 0.5 * t, 0.5 * t3 - 0.5 * t2
	for n = 1, 13 do
		local a = LEAP[i0][n] * w0 + LEAP[i][n] * w1 + LEAP[i + 1][n] * w2 + LEAP[i3][n] * w3
		local b = HOP[i0][n] * w0 + HOP[i][n] * w1 + HOP[i + 1][n] * w2 + HOP[i3][n] * w3
		airRow[n] = b + (a - b) * leap
	end
	return airRow
end

-- rise fast, hold, fall: u is 0..1 through the one-shot
local function envelope(u, attack, release)
]=] }, { [=[
		legR = m.full and limb("R"), legL = m.full and limb("L"),
		armR = { [false] = limb("r0", "arm"), [true] = limb("r1", "arm") }, armL = { [false] = limb("l0", "arm"), [true] = limb("l1", "arm"), shield = limb("l2", "arm") },
		footR = not m.full and { tr.rf1 or 0, tr.rf2 or 0, tr.rf3 or 0, tr.rf4 or 0 }, footL = not m.full and { tr.lf1 or 0, tr.lf2 or 0, tr.lf3 or 0, tr.lf4 or 0 } }
end
local i0, i1, i2, i3, w0, w1, w2, w3 = 1, 1, 1, 1, 0, 1, 0, 0
-- the four samples around u and their weights; they serve every channel
]=], [=[
		legR = m.full and limb("R"), legL = m.full and limb("L"),
		armR = { [false] = limb("r0", "arm"), [true] = limb("r1", "arm") }, armL = { [false] = limb("l0", "arm"), [true] = limb("l1", "arm"), shield = limb("l2", "arm") },
		footR = not m.full and { tr.rf1 or 0, tr.rf2 or 0, tr.rf3 or 0, tr.rf4 or 0 }, footL = not m.full and { tr.lf1 or 0, tr.lf2 or 0, tr.lf3 or 0, tr.lf4 or 0 } }
end
-- Empty hands on a wall swing in plain curves: fn(u, own) -> shoulder x, out, elbow, wrist. own: the arm on the side
-- the move was made for (the wall's side in a wall run).
MOVES.wallrun.swing = function(u, own)
	local c = math.cos(u * TAU)
	if own then return 22 - 38 * c, 8 + 4 * c, 60 - 14 * c, 12 end -- fingertips along the stone
	return -16 + 56 * c, 30 - 8 * c, 66 + 10 * c, 0 -- the free arm drives against the leading leg
end
-- A blade in the hand: low and back. On the wall's side it is carried along the body, tip and pommel clear of the
-- stone, and held still in the world while the body bounds: mean, cos, sin, cos 2, sin 2 of the shoulder (x, y, out),
-- the elbow and the wrist (x, y, z). The hands follow a breath late (MoveArms); these run that much ahead.
local TRAIL = { { -27.1, 3.9, -0.1, -1.4, 1.4 }, { 30.1, 10, -4.1, 0.2, 1 }, { -19.9, -0.4, 0.8, 0.3, -0.1 }, { 30.4, -7.3, 0.5, 1.6, -0.5 },
	{ 214.3, -2.1, 1.3, 3.8, 2.6 }, { 18.2, 4.8, -1.3, -1.7, -0.5 }, { 30.5, 2, -1.1, -0.5, 0.8 } }
MOVES.wallrun.trail = function(u, own)
	local c, s = math.cos(u * TAU), math.sin(u * TAU)
	if not own then return -34 - 10 * c, 22, 40 - 6 * c, 196, 0, 0, 0 end
	local c2, s2 = c * c - s * s, 2 * s * c
	local function at(i) local t = TRAIL[i] return t[1] + t[2] * c + t[3] * s + t[4] * c2 + t[5] * s2 end
	return at(1), at(3), at(4), at(5), at(2), at(6), at(7)
end
MOVES.climb.swing = function(u, own)
	local a = (u + (own and 0.5 or 0)) * TAU
	return 92 + 56 * math.cos(a), 13 + 5 * math.sin(a), 78 - 42 * math.cos(a - 0.35), 16 * math.sin(a)
end
local i0, i1, i2, i3, w0, w1, w2, w3 = 1, 1, 1, 1, 0, 1, 0, 0
-- the four samples around u and their weights; they serve every channel
]=] }, { [=[
			local blade = sg > 0 and bladeR or sg < 0 and bladeL or false
			local arm = (own and m.armR or m.armL)[blade] or m.armL[blade]
			-- arms are kept as angles of their own side: + is always outward
			put(out, side .. "S", chan(arm[1]), chan(arm[2]) * sg, chan(arm[3]) * sg)
			put(out, side .. "E", chan(arm[4]), 0, 0)
			put(out, side .. "W", chan(arm[5]), chan(arm[7]) * sg, chan(arm[6]) * sg)
		end
	end
	return chan(m.y)
]=], [=[
			local blade = sg > 0 and bladeR or sg < 0 and bladeL or false
			local arm = (own and m.armR or m.armL)[blade] or m.armL[blade]
			-- arms are kept as angles of their own side: + is always outward
			if m.swing and (not blade or blade == true and m.trail) then
				local x, z, e, h, y, hy, hz = (blade and m.trail or m.swing)(u, own)
				put(out, side .. "S", x, (y or 0) * sg, z * sg)
				put(out, side .. "E", e, 0, 0)
				put(out, side .. "W", h, (hy or 0) * sg, (hz or 0) * sg)
			else
				put(out, side .. "S", chan(arm[1]), chan(arm[2]) * sg, chan(arm[3]) * sg)
				put(out, side .. "E", chan(arm[4]), 0, 0)
				put(out, side .. "W", chan(arm[5]), chan(arm[7]) * sg, chan(arm[6]) * sg)
			end
		end
	end
	return chan(m.y)
]=] }, { [=[
		p[1] += (v[1] - p[1]) * k
		p[2] += (v[2] - p[2]) * k
		p[3] += (v[3] - p[3]) * k
	end
end

]=], [=[
		p[1] += (v[1] - p[1]) * k
		p[2] += (v[2] - p[2]) * k
		p[3] += (v[3] - p[3]) * k
	end
end

-- The arms of a finished move, taken a breath later and rounder than they were solved: a hand that changes its grip
-- in two samples would flick. `store` keeps what was shown; fresh starts it over.
local ARMS = { "RS", "RE", "RW", "LS", "LE", "LW" }
local function soften(store, pose, dt, fresh)
	local k = 1 - math.exp(-LC.MoveArms * dt)
	for _, key in ipairs(ARMS) do
		local v = pose[key]
		if v then
			local q = store[key]
			if not q or fresh then
				q = q or {}
				store[key] = q
				for i = 1, 3 do q[i], q[i + 3] = v[i], v[i] end
			else
				for i = 1, 3 do
					q[i] += (v[i] - q[i]) * k
					q[i + 3] += (q[i] - q[i + 3]) * k
				end
			end
			v[1], v[2], v[3] = q[4], q[5], q[6]
		end
	end
end

]=] }, { [=[

-- Parkour poses -----------------------------------------------------------------
-- The moves of the Parkour system, by the name of their state: seconds of a one-shot (nil: held).
local PK_TIME = { vault = 0.36, vaultside = 0.3, vaultstep = 0.22, airdash = 0.35, kick = 0.3, roll = 0.45 }
local PK_MOVE = { climb = "climb", airdash = "airdash", slide = "slide", vault = "vault", vaultside = "vaultside", vaultstep = "vaultstep", roll = "roll" }
-- the move, its mirror, and u at `t` seconds. from: the state before (a kick-off depends on the wall it leaves)
local function parkourMove(state, t, from)
]=], [=[

-- Parkour poses -----------------------------------------------------------------
-- The moves of the Parkour system, by the name of their state: seconds of a one-shot (nil: held).
local PK_TIME = { vault = 0.36, vaultside = 0.3, vaultstep = 0.22, airdash = 0.35, kick = 0.43, roll = 0.45 }
local PK_MOVE = { climb = "climb", airdash = "airdash", slide = "slide", vault = "vault", vaultside = "vaultside", vaultstep = "vaultstep", roll = "roll" }
-- the move, its mirror, and u at `t` seconds. from: the state before (a kick-off depends on the wall it leaves)
local function parkourMove(state, t, from)
]=] }, { [=[
	end
	local m = MOVES[PK_MOVE[state] or ""]
	if not m then return nil end
	if state == "slide" then return m, 1, 0.5 * smooth(0.1 + t / 0.3) end -- down, and it stays there
	return m, 1, m.loop and t / m.seconds or t / PK_TIME[state]
end
-- Poses written here: fn(pose, t, u, w, lean) adds itself with weight w and returns the sink.
]=], [=[
	end
	local m = MOVES[PK_MOVE[state] or ""]
	if not m then return nil end
	if state == "slide" then return m, 1, 0.36 * smooth(0.2 + t / 0.24) end -- down at once; the rest of the way as it slows
	return m, 1, m.loop and t / m.seconds or t / PK_TIME[state]
end
-- Poses written here: fn(pose, t, u, w, lean) adds itself with weight w and returns the sink.
]=] }, { [=[
	return (BALL * (1 - cs) + SOLE * sn) * (toe < 0 and -1 or 1), BALL * sn + SOLE * (cs - 1)
end
-- One foot of the stride at phase u (0 = it lands): how far ahead of the hips it is,
-- how far its roll shifts the ankle along the foot, how high the ankle is above standing, the heel's lift in degrees.
-- tip: share of the toe and heel roll (less when stepping sideways, the other way round going back)
local function stride(u, duty, contact, g, tip)
	local front = contact * LC.FootFront
]=], [=[
	return (BALL * (1 - cs) + SOLE * sn) * (toe < 0 and -1 or 1), BALL * sn + SOLE * (cs - 1)
end
-- One foot of the stride at phase u (0 = it lands): how far ahead of the hips it is,
-- how high the foot is lifted (its roll not counted), the heel's lift in degrees.
-- tip: share of the toe and heel roll (less when stepping sideways, the other way round going back)
local function stride(u, duty, contact, g, tip)
	local front = contact * LC.FootFront
]=] }, { [=[
		toe = g.toe * (1 - smooth(v / 0.75)) - g.strike * smooth((v - 0.55) / 0.45)
		up = g.lift * math.sin(math.pi * v ^ 0.82)
	end
	toe *= tip
	local da, du = rolled(toe)
	return a, da, up + du, toe
end

-- Puts an ankle at (x, z) of root space, `up` above standing. pel: the hips' rotation;
-- px, py, pz: the hips' pivot. Writes the leg angles into out (weight w over what is there).
local REACH = LEG.Thigh + LEG.Shin - 0.015
local STAND = LEG.Thigh + LEG.Shin -- hip above a standing ankle
local function plant(pose, side, x, z, up, toe, pel, px, py, pz, w)
	local sg = side == "R" and 1 or -1
	local hip = pel * Vector3.new(LEG.HipX * sg, 0, 0)
	local dx, dy, dz = x - px - hip.X, -STAND + up - py - hip.Y, z - pz - hip.Z
]=], [=[
		toe = g.toe * (1 - smooth(v / 0.75)) - g.strike * smooth((v - 0.55) / 0.45)
		up = g.lift * math.sin(math.pi * v ^ 0.82)
	end
	return a, up, toe * tip
end

-- Puts an ankle at (x, z) of root space, `up` above standing. pel: the hips' rotation;
-- px, py, pz: the hips' pivot. Writes the leg angles into out (weight w over what is there).
local REACH = LEG.Thigh + LEG.Shin - 0.015
local STAND = LEG.Thigh + LEG.Shin -- hip above a standing ankle
-- turn: degrees the foot points away from the hips; weight: 0..1, how far it stands on the ground.
local function plant(pose, side, x, z, up, toe, pel, px, py, pz, w, turn, weight)
	local sg = side == "R" and 1 or -1
	local hip = pel * Vector3.new(LEG.HipX * sg, 0, 0)
	local dx, dy, dz = x - px - hip.X, -STAND + up - py - hip.Y, z - pz - hip.Z
]=] }, { [=[
		-- too far: up on the toes first, then the foot comes along
		local rise = math.min((flat - most) * 0.8, 0.34)
		dy += rise
		toe = math.max(toe, 0) + math.deg(math.asin(rise / 0.5)) * (1 - math.clamp(toe, 0, 50) / 80)
		most = math.sqrt(math.max(0.01, REACH * REACH - dy * dy))
		if flat > most then dx, dz = dx * most / flat, dz * most / flat end
	end
]=], [=[
		-- too far: up on the toes first, then the foot comes along
		local rise = math.min((flat - most) * 0.8, 0.34)
		dy += rise
		toe += (math.max(toe, 0) + math.deg(math.asin(rise / 0.5)) * (1 - math.clamp(toe, 0, 50) / 80) - toe) * weight
		most = math.sqrt(math.max(0.01, REACH * REACH - dy * dy))
		if flat > most then dx, dz = dx * most / flat, dz * most / flat end
	end
]=] }, { [=[
		local p = pose[key]
		if not p then p = { 0, 0, 0 } pose[key] = p end
		p[1] = p[1] * v + (i == 1 and hx or i == 2 and k or ax) * w
		p[2] *= v
		p[3] = p[3] * v + (i == 1 and hz or i == 3 and az or 0) * w
	end
end
]=], [=[
		local p = pose[key]
		if not p then p = { 0, 0, 0 } pose[key] = p end
		p[1] = p[1] * v + (i == 1 and hx or i == 2 and k or ax) * w
		p[2] = p[2] * v + (i == 3 and turn or 0) * w
		p[3] = p[3] * v + (i == 1 and hz or i == 3 and az or 0) * w
	end
end
]=] }, { [=[
}

local NONE = { 1, 1 }
local weightsOut = { move = 0, run = 0, air = 0, full = 0, carry = 0, phase = 0, land = 0 }

-- st: state from L.new; root: HumanoidRootPart; grounded: bool.
-- opts: "none" | "one" | "two" (how busy the arms are; the old signature), or
--   { armed = "none"|"one"|"two", carry = L.Carry key or nil, hold = the weapon's Carry class or nil, build = "STR"|"DEX"|"MAG", frozen = bool,
--     parkour = a Parkour state name, or swing / hang / perch / reel, or nil;
--     lean = radians, for swing;
--     baseR = the LowerTorso angles, baseYaw = the turn (degrees), sink = the drop (studs) the
--       combat layer adds under this pose: the feet are solved for the sum;
--     feet = { R = { x, z }, L = { x, z } } where the stance's ankles stand;
--     quiet = 0..1, how far a clip owns the hips and legs; upper = share of this pose the torso keeps;
--     guard = bool (ready stance: a light bounce, no gestures), scale = leg length over a stock body's }
-- Returns pose { key = { x, y, z } }, rootDrop (studs), weights
--   { move, run, air, full (a dash pose owns the whole body), phase, land,
--     swayX, swayZ (studs to shift the root sideways and back), legs (1 = the leg angles are final) }.
function L.update(st, dt, root, grounded, opts)
	local armed, carry, build
]=], [=[
}

local NONE = { 1, 1 }
local weightsOut = { move = 0, travel = 0, run = 0, air = 0, full = 0, carry = 0, phase = 0, land = 0 }

-- The body now lives in another space (it came aboard a ship, or left one): what it remembers of places is forgotten, its stride goes on.
function L.moved(st)
	FOOT.free(st.fw)
	st.fw.primed = false
	st.takeY = nil
end

-- st: state from L.new; root: HumanoidRootPart; grounded: bool.
-- opts: "none" | "one" | "two" (how busy the arms are; the old signature), or
--   { armed = "none"|"one"|"two", carry = L.Carry key or nil, hold = the weapon's Carry class or nil, build = "STR"|"DEX"|"MAG", load = 0..1 (heavy armour), frozen = bool,
--     parkour = a Parkour state name, or swing / hang / perch / reel, or nil;
--     lean = radians, for swing;
--     baseR = the LowerTorso angles, baseYaw = the turn (degrees), sink = the drop (studs) the
--       combat layer adds under this pose: the feet are solved for the sum;
--     feet = { R = { x, z }, L = { x, z } } where the stance's ankles stand;
--     quiet = 0..1, how far a clip owns the hips and legs; upper = share of this pose the torso keeps;
--     ground = fn(x, z, y) -> how much higher than y (its root) the body would stand there, normal; nil: flat floor (near characters only);
--     onFoot = fn(side, x, z, y, "step" | "push" | "land" | "skid" | "slide", strength 0..1), world studs, y as a root height;
--     deck = a DeckLegs State, on a moving ship: balance, stagger, brace, slide; wade = WaterEdge.wade(depth), standing in water;
--     skirt = bool (a long stiff skirt: see L.skirt);
--     guard = bool (ready stance: a light bounce, no gestures), scale = leg length over a stock body's }
-- Returns pose { key = { x, y, z } }, rootDrop (studs), weights
--   { move, travel (the same, kept through a jump), run, air, full (a dash pose owns the whole body), phase, land,
--     swayX, swayZ (studs to shift the root sideways and back), legs (1 = the leg angles are final) }.
function L.update(st, dt, root, grounded, opts)
	local armed, carry, build
]=] }, { [=[
	local fl = LC.Flavour[build or ""]
	st.time += dt
	local vel = root.AssemblyLinearVelocity
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local localV = root.CFrame:VectorToObjectSpace(flat)
	local speed = flat.Magnitude

	st.prevSpeed = st.speed
	st.speed = approach(st.speed, speed, 12, dt)
	local rawAccel = (st.speed - st.prevSpeed) / math.max(dt, 1e-3)
	st.accel = approach(st.accel, rawAccel, 6, dt)
	local dashing = st.dashT > 0
	local dirRate = dashing and 35 or 10
	if speed > 1 then
		st.fwdS = approach(st.fwdS, -localV.Z / speed, dirRate, dt)
		st.sideS = approach(st.sideS, localV.X / speed, dirRate, dt)
	end
	st.vy = vel.Y
	if dashing and st.dashKind then
		-- the burst of a dash is not a run: it leaves no stride, skid or lean behind when it ends
		st.speed, st.accel, st.slowSpeed = math.min(st.speed, LC.Gaits.run.speed), 0, 0
	end

	-- one-shots: start, stop, sharp turn ---------------------------------
	local FPS = CFG.FPS
	if not dashing and grounded then
		if st.start <= 0 and st.stop <= 0 and st.prevSpeed < 5 and speed > 7 and rawAccel > LC.StartAccel * 0.5 then
			st.start = 1
		end
		if st.stop <= 0 and st.slowSpeed > 15 and speed < 6 then
			st.stop = 1
			st.stopLead = math.sin(st.phase + 0.6) >= 0 and 1 or -1 -- the foot that is coming down
			st.start = 0
		end
		if speed > 2 then
			local dir = flat.Unit
			if st.turn <= 0 and st.slowSpeed > LC.TurnMinSpeed and st.slowDir.Magnitude > 0.5
				and st.slowDir.Unit:Dot(dir) < LC.TurnDot then
				st.turn = 1
				st.turnSide = st.slowDir:Cross(dir).Y >= 0 and 1 or -1
				st.slowDir = dir
			end
			st.slowDir = st.slowDir:Lerp(dir, 1 - math.exp(-7 * dt))
		end
	end
	st.slowSpeed = approach(st.slowSpeed, speed, 5, dt)
	-- how hard the path bends (sideways g): the body leans into it
	local look = root.CFrame.LookVector
	if st.look and speed > 3 and grounded and st.turn <= 0 then
		local rate = math.clamp((st.look.Z * look.X - st.look.X * look.Z) / math.max(dt, 1e-3), -8, 8)
		st.curve = approach(st.curve, rate * st.speed * math.max(0, st.fwdS), 7, dt)
	else
		st.curve = approach(st.curve, 0, 9, dt)
	end
	st.look = look
	st.start = math.max(0, st.start - dt * FPS / LC.StartFrames)
	st.stop = math.max(0, st.stop - dt * FPS / LC.StopFrames)
	st.turn = math.max(0, st.turn - dt * FPS / LC.TurnFrames)

	-- air ------------------------------------------------------------------
	local wasAir = st.air > 0.5
	if not wasAir and not grounded and vel.Y > 8 and st.jump <= 0 then st.jump = 1 end
	st.air = approach(st.air, grounded and 0 or 1, grounded and 18 or 10, dt)
	if wasAir and grounded then
		local fall = -st.lastVy
		if fall >= LC.LandHard then st.landHard = 1 elseif fall >= LC.LandSoft then st.landSoft = 1 end
	end
	if not grounded then st.lastVy = vel.Y end
	st.jump = math.max(0, st.jump - dt * FPS / 10)
	st.landSoft = math.max(0, st.landSoft - dt * FPS / LC.LandSoftFrames)
	st.landHard = math.max(0, st.landHard - dt * FPS / LC.LandHardFrames)
	st.dashT = math.max(0, st.dashT - dt)

	-- dash weight: quick in, hold, ease out
	local dw, dashU = 0, 0
]=], [=[
	local fl = LC.Flavour[build or ""]
	st.time += dt
	local vel = root.AssemblyLinearVelocity
	local pkNow = full_.parkour
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local localV = root.CFrame:VectorToObjectSpace(flat)
	local speed = flat.Magnitude

	local fps = CFG.FPS
	st.pace = st.speed
	st.speed = approach(st.speed, speed, 18, dt)
	local dashing = st.dashT > 0
	local dirRate = dashing and 35 or 14
	if speed > 1 then
		st.fwdS = approach(st.fwdS, -localV.Z / speed, dirRate, dt)
		st.sideS = approach(st.sideS, localV.X / speed, dirRate, dt)
	end
	st.vy = vel.Y
	-- (the burst of a dash is not a run: it leaves no long stride behind when it ends)
	if dashing and st.dashKind then st.speed = math.min(st.speed, LC.Gaits.run.speed) end
	local scale = full_.scale or 1
	local quiet = full_.quiet or 0
	local onFoot = full_.onFoot

	-- the body in the world, for the feet and the springs ---------------------
	local fw, fr = st.fw, st.frame
	local cf = root.CFrame
	local right, look, at = cf.RightVector, cf.LookVector, cf.Position
	fr.x, fr.y, fr.z, fr.scale = at.X, at.Y, at.Z, scale
	fr.yaw = math.atan2(-look.X, -look.Z)
	fr.rx, fr.rz, fr.bx, fr.bz = right.X, right.Z, -look.X, -look.Z
	fr.vx, fr.vz, fr.speed = vel.X, vel.Z, speed
	fr.grounded, fr.dashing = grounded, dashing or full_.parkour ~= nil
	fr.aim = math.max(quiet, full_.guard and 1 or 0)
	fr.ground, fr.onFoot = full_.ground, onFoot
	local deck = full_.deck -- a moving deck underfoot (DeckLegs): balance, brace, slide
	fr.tilts = deck ~= nil
	local wade = full_.wade -- water over the ground (WaterEdge.wade): { deep, lift }
	if wade and wade.deep <= 0 and wade.lift <= 0 then wade = nil end
	FOOT.weight(fw, dt, fr)
	local WT = LC.Weight

	-- air ------------------------------------------------------------------
	local wasAir = st.air > 0.5
	if not grounded and st.airT == 0 then
		-- the leg that is swinging through leads the leap, the standing one pushes off
		st.lead = (st.phase / TAU - 0.25) % 1 >= 0.5 and 1 or -1
		st.leap = smooth((speed - 3) / (LC.Jump.run - 3))
		st.takeY = at.Y
	end
	st.airT = grounded and 0 or st.airT + dt
	st.air = approach(st.air, grounded and 0 or 1, grounded and 45 or 17, dt)
	if grounded and wasAir and not st.down then
		-- meeting the ground: the knees take it, and on the run the leading foot steps right on
		local fall = -st.lastVy
		local moving = smooth((speed - 3) / 9)
		if fall > 6 and not pkNow then
			FOOT.touch(fw, fall * lerp(1, LC.Load.land, full_.load or 0), moving)
			if fall >= LC.LandHard then
				st.landHard = 1
				st.landPow = lerp(0.4, 1, math.clamp((fall - LC.LandHard) / (LC.LandWorst - LC.LandHard), 0, 1)) * (1 - 0.6 * moving)
			end
			if onFoot then onFoot(st.lead, at.X, at.Z, at.Y, "land", math.clamp(fall / LC.LandWorst, 0.1, 1)) end
		end
		st.phase = TAU * (st.lead > 0 and 0.27 or 0.77)
		FOOT.free(fw)
	end
	st.airArm = approach(st.airArm or 0, grounded and 0 or 1, grounded and 13 or 17, dt) -- the arms float down after the body
	st.down = grounded
	if not grounded then st.lastVy = vel.Y end
	st.landHard = math.max(0, st.landHard - dt * fps / LC.LandHardFrames)
	st.dashT = math.max(0, st.dashT - dt)
	-- braking hard scrapes the soles over the ground
	st.skid = math.max(0, st.skid - dt)
	if grounded and not dashing and st.skid <= 0 and st.pace > LC.Skid.speed and (st.pace - st.speed) / math.max(dt, 1e-3) > LC.Skid.brake then
		st.skid = 0.4
		if onFoot then onFoot(st.lead, at.X, at.Z, at.Y, "skid", math.clamp(st.pace / 30, 0.3, 1)) end
	end
	-- a long sprint is heard in the chest afterwards
	st.exert = math.clamp(st.exert + (speed > LC.Gaits.run.speed + 2 and dt / LC.Breath.after or -dt / LC.Breath.calm), 0, 1)

	-- dash weight: quick in, hold, ease out
	local dw, dashU = 0, 0
]=] }, { [=[
	local g = gaitAt(st.speed)
	local cadMul, bobMul, leanMul, armMul = 1, 1, 1, 1
	if fl then cadMul, bobMul, leanMul, armMul = fl.cadence, fl.bob, fl.lean, fl.arm end
	local move = math.clamp((st.speed - 0.6) / 3.4, 0, 1) * (1 - st.air) * (1 - 0.9 * dw)
	local run = math.clamp((st.speed - LC.Gaits.jog.speed) / (LC.Gaits.run.speed - LC.Gaits.jog.speed), 0, 1)
	local f, s = st.fwdS, st.sideS
	local fa, sa = math.abs(f), math.abs(s)
	local back = math.clamp(-f, 0, 1) -- 1 = straight backwards
	local BP, SF = LC.Backpedal, LC.Strafe
	local scale = full_.scale or 1
	-- a quicker cadence means a shorter stride at the same speed, and the other way round;
	-- small steps when creeping, sideways and backwards
	local short = lerp(1, SF.stride, sa * sa) * lerp(1, BP.stride, back) * lerp(0.5, 1, smooth(st.speed / LC.Gaits.walk.speed))
	local len = g.stride / cadMul * short
	st.phase = (st.phase + dt * st.speed / scale / len * TAU * (1 - dw)) % TAU
	local p = st.phase
	-- the right foot lands at phase 90 degrees, so its leg is furthest forward at sin = 1
	local uR = (p / TAU - 0.25) % 1
	local uL = (uR + 0.5) % 1
	local contact = math.min(len * g.duty, LC.MaxContact * lerp(1, 0.62, sa * sa))
	local duty = contact / len
	local sR = math.sin(p)
	local mid = math.cos((uR - duty / 2) * TAU) -- 1 while the right leg carries, -1 while the left does
	local twice = math.cos((uR - duty / 2) * 2 * TAU) -- 1 over each standing leg

	local pose = {}
	local w = move
	local alongX, alongZ = s, -f
	do local m = math.sqrt(s * s + f * f) local k = math.max(m, 0.5) alongX, alongZ = s / k, -f / k end -- (a reversal passes through small steps, never a jump)

	-- hips and torso ---------------------------------------------------------
	local swayX, swayZ = g.sway * mid * w * (1 - 0.6 * sa), 0
	local sink = (g.sink - g.bob * bobMul * twice) * w
	local twist = g.twist * w
	add(pose, "R", 0, sR * twist * f, 0, 1) -- the pelvis turns with the forward leg
]=], [=[
	local g = gaitAt(st.speed)
	local cadMul, bobMul, leanMul, armMul = 1, 1, 1, 1
	if fl then cadMul, bobMul, leanMul, armMul = fl.cadence, fl.bob, fl.lean, fl.arm end
	-- heavy armour: the body stays more upright, drops deeper into every step and moves its arms less
	local LD, load = LC.Load, full_.load or 0
	cadMul, bobMul, leanMul, armMul = cadMul * lerp(1, LD.cadence, load), bobMul * lerp(1, LD.bob, load), leanMul * lerp(1, LD.lean, load), armMul * lerp(1, LD.arm, load)
	local going = math.clamp((st.speed - 0.6) / 3.4, 0, 1) * (1 - 0.9 * dw)
	local move = going * (1 - st.air)
	local run = math.clamp((st.speed - LC.Gaits.jog.speed) / (LC.Gaits.run.speed - LC.Gaits.jog.speed), 0, 1)
	local f, s = st.fwdS, st.sideS
	local fa, sa = math.abs(f), math.abs(s)
	local back = math.clamp(-f, 0, 1) -- 1 = straight backwards
	local BP, SF = LC.Backpedal, LC.Strafe
	-- a quicker cadence means a shorter stride at the same speed, and the other way round;
	-- small steps when creeping, sideways and backwards
	local short = lerp(1, SF.stride, sa * sa) * lerp(1, BP.stride, back) * lerp(0.5, 1, smooth(st.speed / LC.Gaits.walk.speed))
	if deck then short *= deck.short end
	if wade then
		-- in the shallows the feet come clear of the water; deeper they push through it in shorter steps
		short *= 1 - 0.24 * wade.deep
		g.lift += 0.62 * wade.lift * math.clamp(st.speed / 4, 0, 1)
	end
	local len = g.stride / cadMul * short
	local contact = math.min(len * g.duty, LC.MaxContact * lerp(1, 0.62, sa * sa))
	local duty = contact / len
	local alongX, alongZ = s, -f
	do local m = math.sqrt(s * s + f * f) local k = math.max(m, 0.5) alongX, alongZ = s / k, -f / k end -- (a reversal passes through small steps, never a jump)
	local gt = st.gait
	gt.duty, gt.contact, gt.front, gt.alongX, gt.alongZ = duty, contact, contact * LC.FootFront, alongX, alongZ
	gt.swing = (1 - duty) * len * scale / math.max(speed, 3)
	if grounded and fw.live and not fw.gait and speed > LC.Feet.GoSpeed and speed > fw.speed0 then
		st.phase = FOOT.startPhase(fw, fr, gt) -- off from the feet as they stand
	elseif grounded then
		-- (a foot in the air comes down even while the body hardly moves: a reversal is quick small steps)
		local pace = fw.gait and math.max(speed, LC.Feet.Least) or speed
		st.phase = (st.phase + dt * pace / scale / len * TAU * (1 - dw)) % TAU
	end
	local p = st.phase
	-- the right foot lands at phase 90 degrees, so its leg is furthest forward at sin = 1
	local uR = (p / TAU - 0.25) % 1
	local uL = (uR + 0.5) % 1
	local sR = math.sin(p)
	local mid = math.cos((uR - duty / 2) * TAU) -- 1 while the right leg carries, -1 while the left does
	local twice = math.cos((uR - duty / 2) * 2 * TAU) -- 1 over each standing leg

	local pose = {}
	local w = move

	-- hips and torso ---------------------------------------------------------
	local swayX, swayZ = g.sway * lerp(1, LD.sway, load) * mid * w * (1 - 0.6 * sa), 0
	local sink = (g.sink - g.bob * bobMul * twice) * w
	local twist = g.twist * w
	add(pose, "R", 0, sR * twist * f, 0, 1) -- the pelvis turns with the forward leg
]=] }, { [=[
	add(pose, "R", 0, st.open, 0, 1)
	add(pose, "W", 0, -st.open * 0.8, 0, 1)
	local lean = (g.lean * leanMul * math.max(0, f) + BP.lean * back) * w
	local curve = math.clamp(st.curve * 0.24, -LC.TurnLean, LC.TurnLean) * w
	add(pose, "R", -lean * 0.62 - math.clamp(st.accel * 0.4, -8, 10) * (1 - dw), 0, curve - s * 5 * w, 1)
	add(pose, "W", -lean * 0.38 + 1.6 * twice * run * w, curve * 0.5, -s * 2 * w - curve * 0.35, 1)

	-- arms: opposite arm and leg, a beat behind them; elbows fold as the pace rises -------
	local sw = carry and carry.swing or NONE
	local rArm = (armed == "none" and 1 or (carry and sw[1] or 0.25))
	local lArm = (armed == "two" and 0.2 or (carry and sw[2] or 1))
	local aR, eR = math.sin(p - LC.ArmLag), math.sin(p - LC.ArmLag * 2)
	local armAmp = g.arm * w * armMul * lerp(1, BP.arm, back) * lerp(1, 0.55, sa)
	local elbow = g.elbow * w * lerp(1, 0.75, sa)
	-- (the arm swings further back than forward at the elbow's height: the hand travels a curve)
	add(pose, "RS", -armAmp * aR - 5 * run * w, 0, (6 - 5 * math.max(0, -aR) * run) * w, rArm)
	add(pose, "LS", armAmp * aR - 5 * run * w, 0, -(6 - 5 * math.max(0, aR) * run) * w, lArm)
	add(pose, "RE", elbow - (10 + 12 * run) * eR * w, 0, 0, rArm)
	add(pose, "LE", elbow + (10 + 12 * run) * eR * w, 0, 0, lArm)
	add(pose, "RW", 8 * eR * w, 0, 0, armed == "none" and 1 or 0)
	add(pose, "LW", -8 * eR * w, 0, 0, lArm)

]=], [=[
	add(pose, "R", 0, st.open, 0, 1)
	add(pose, "W", 0, -st.open * 0.8, 0, 1)
	local lean = (g.lean * leanMul * math.max(0, f) + BP.lean * back) * w
	-- the push of the legs: the body leans into every change of speed and swings back past it, the hips arrive last
	local free = (1 - quiet) * (1 - dw)
	local pushF = soft(-(fw.leanX * fr.bx + fw.leanZ * fr.bz), WT.LeanMost) * free
	local pushR = soft(fw.leanX * fr.rx + fw.leanZ * fr.rz, WT.LeanSide) * free
	-- a hard push is made from low hips
	sink += WT.Brace * smooth((math.sqrt(pushF * pushF + pushR * pushR) - 4) / 14) * (1 - st.air)
	local lagHip, lagChest = math.deg(wrapRad(fw.hip - fr.yaw)) * free, math.deg(wrapRad(fw.chest - fw.hip)) * free
	add(pose, "R", 0, lagHip, 0, 1)
	add(pose, "W", 0, lagChest, 0, 1)
	local across = math.cos(math.rad(lagHip))
	add(pose, "R", -lean * 0.6 - pushF * 0.6, 0, -pushR * 0.75 * across - s * 4 * w, 1)
	add(pose, "W", -lean * 0.4 - pushF * 0.4 + 2 * twice * run * w, 0, -pushR * 0.2 * across - s * 2 * w, 1)
	local most = WT.ShiftMost
	swayX += math.clamp((fw.shiftX * fr.rx + fw.shiftZ * fr.rz) / scale, -most, most) * free
	swayZ += math.clamp((fw.shiftX * fr.bx + fw.shiftZ * fr.bz) / scale, -most, most) * free

	if deck then
		-- hips first, chest after them; the neck keeps the eyes on the horizon
		local on = (1 - st.air) * (1 - dw)
		add(pose, "R", deck.tiltF * 0.45, 0, -deck.tiltR * 0.45, on)
		add(pose, "W", deck.tiltF * 0.55, 0, -deck.tiltR * 0.55, on)
		swayX += deck.hipX / scale * on
		swayZ += deck.hipZ / scale * on
		sink += deck.sink * on
	end

	-- arms: opposite arm and leg, a beat behind them; elbows fold as the pace rises -------
	local sw = carry and carry.swing or NONE
	local rArm = (armed == "none" and 1 or (carry and sw[1] or 0.25))
	local lArm = (armed == "two" and 0.2 or (carry and sw[2] or 1))
	local aR, eR = math.sin(p - LC.ArmLag), math.sin(p - LC.ArmLag * 2)
	local wa = going * (1 - st.airArm) -- (falling out of a jump they come back to the swing in their own time)
	local armAmp = g.arm * wa * armMul * lerp(1, BP.arm, back) * lerp(1, 0.55, sa)
	local elbow = g.elbow * wa * lerp(1, 0.75, sa)
	-- (the arm swings further back than forward at the elbow's height: the hand travels a curve)
	add(pose, "RS", -armAmp * aR - LC.ArmBack * run * wa, 0, (6 - 5 * math.max(0, -aR) * run) * wa, rArm)
	add(pose, "LS", armAmp * aR - LC.ArmBack * run * wa, 0, -(6 - 5 * math.max(0, aR) * run) * wa, lArm)
	add(pose, "RE", elbow - 8 * eR * wa, 0, 0, rArm)
	add(pose, "LE", elbow + 8 * eR * wa, 0, 0, lArm)
	if deck then
		-- out to both sides for balance, the one over the high side higher; a catching step flings the other one up
		local out, hi, fl = deck.arms, deck.high, deck.fling
		add(pose, "RS", 10 * out - 8 * deck.crouch, 0, 38 * out + 26 * hi * out - 42 * math.min(0, fl) + 14 * math.max(0, fl), rArm)
		add(pose, "LS", 10 * out - 8 * deck.crouch, 0, -(38 * out - 26 * hi * out + 42 * math.max(0, fl) - 14 * math.min(0, fl)), lArm)
		add(pose, "RE", 26 * out + 30 * deck.crouch, 0, 0, rArm)
		add(pose, "LE", 26 * out + 30 * deck.crouch, 0, 0, lArm)
	end
	if wade then
		-- the body leans into the water and turns from the hips; the arms are kept out of it, bent, and row along
		local on = wade.deep * (1 - st.air) * (1 - dw)
		local row = 14 * aR * w
		add(pose, "R", -7 * on * w, 0, 0, 1)
		add(pose, "W", -5 * on * w, 8 * aR * on * w, 0, 1)
		add(pose, "RS", 24 * on + (armAmp * aR * 0.6 + row) * on, 0, 46 * on, rArm)
		add(pose, "LS", 24 * on - (armAmp * aR * 0.6 + row) * on, 0, -46 * on, lArm)
		add(pose, "RE", 22 * on, 0, 0, rArm)
		add(pose, "LE", 22 * on, 0, 0, lArm)
	end
	-- they are the last to hear of a start or a stop
	local tuck = pushF * pushF / WT.LeanMost
	add(pose, "RS", -pushF * 1.3, 0, tuck * 0.5, rArm)
	add(pose, "LS", -pushF * 1.3, 0, -tuck * 0.5, lArm)
	add(pose, "RE", tuck * 0.8, 0, 0, rArm)
	add(pose, "LE", tuck * 0.8, 0, 0, lArm)
	add(pose, "RW", 8 * eR * w, 0, 0, armed == "none" and 1 or 0)
	add(pose, "LW", -8 * eR * w, 0, 0, lArm)

]=] }, { [=[
	local idle = (1 - move) * (1 - st.air) * (1 - dw) * (1 - (full_.quiet or 0)) -- an attack brings its own hips
	local calm = full_.guard and 0.25 or 1
	local tm = st.time + st.seed
	local breath = math.sin(tm * 1.7)
	add(pose, "W", 1.8 * breath, 0, 0, idle)
	add(pose, "N", -1.4 * breath, 0, 0, idle)
	add(pose, "RS", -0.8 * breath, 0, 3 + 1.8 * breath, idle * (armed == "none" and 1 or 0))
]=], [=[
	local idle = (1 - move) * (1 - st.air) * (1 - dw) * (1 - (full_.quiet or 0)) -- an attack brings its own hips
	local calm = full_.guard and 0.25 or 1
	local tm = st.time + st.seed
	st.breathT = (st.breathT or 0) + dt * lerp(1.7, 4.6, st.exert)
	local breath = math.sin(st.breathT + st.seed) * lerp(1, 2.6, st.exert)
	add(pose, "W", 1.8 * breath, 0, 0, idle)
	add(pose, "N", -1.4 * breath, 0, 0, idle)
	add(pose, "RS", -0.8 * breath, 0, 3 + 1.8 * breath, idle * (armed == "none" and 1 or 0))
]=] }, { [=[
	end
	-- a small gesture now and then, never twice the same
	local stepR, stepL = 0, 0
	if idle > 0.95 and not full_.guard and st.start <= 0 and st.stop <= 0 then
		if not st.nextGesture then st.nextGesture = st.time + lerp(ID.every[1], ID.every[2], math.random()) end
		if not st.gesture and st.time >= st.nextGesture then
			local n = math.random(1, #GESTURES - 1)
]=], [=[
	end
	-- a small gesture now and then, never twice the same
	local stepR, stepL = 0, 0
	if idle > 0.95 and not full_.guard and not (deck and deck.rough > 0.2) and fw.R.step < 0 and fw.L.step < 0 then
		if not st.nextGesture then st.nextGesture = st.time + lerp(ID.every[1], ID.every[2], math.random()) end
		if not st.gesture and st.time >= st.nextGesture then
			local n = math.random(1, #GESTURES - 1)
]=] }, { [=[
		sink += math.max(0, fl.stance) * 0.012 * on
	end

	-- one-shots ---------------------------------------------------------------
	if st.start > 0 then addPose(pose, START, envelope(1 - st.start, 0.25, 0.5) * math.max(0, f) * 0.8) end
	if st.stop > 0 then addPose(pose, STOP, envelope(1 - st.stop, 0.2, 0.55)) end
	local turnDrop = 0
	if st.turn > 0 then
		local e = envelope(1 - st.turn, 0.22, 0.5)
		turnDrop = 0.35 * e
		if st.turnSide >= 0 then
			addPose(pose, TURN, e)
		else
			for key, v in pairs(TURN) do
				local k2 = key
				local c1 = string.sub(key, 1, 1)
				if #key == 2 and (c1 == "R" or c1 == "L") then k2 = (c1 == "R" and "L" or "R") .. string.sub(key, 2) end
				add(pose, k2, v[1], -v[2], -v[3], e)
			end
		end
	end

	-- air: launch, tuck going up, open and reach coming down --------------------
	local a = st.air
	local up = math.clamp(st.vy / 30, 0, 1)
	local down = math.clamp(-st.vy / 40, 0, 1)
	if st.jump > 0 then addPose(pose, JUMP, envelope(1 - st.jump, 0.2, 0.5)) end
	add(pose, "RH", lerp(15, 45, up) - 10 * down, 0, 4, a)
	add(pose, "LH", lerp(-5, 20, up) + 6 * down, 0, -4, a)
	add(pose, "RK", lerp(-35, -75, up) + 14 * down, 0, 0, a)
	add(pose, "LK", lerp(-15, -45, up) - 8 * down, 0, 0, a)
	add(pose, "W", lerp(4, -6, up) - 6 * down, 0, 0, a)
	add(pose, "R", -4 * down, 0, 0, a)
	add(pose, "RS", 25 + 40 * down, 0, 28 + 22 * down, a * (armed == "none" and 1 or 0.2))
	add(pose, "LS", 25 + 40 * down, 0, -28 - 22 * down, a * (armed == "two" and 0 or 1))

	-- landings: weight sinks into the legs, then pushes back up -------------------
	local ls = st.landSoft > 0 and envelope(1 - st.landSoft, 0.2, 0.6) or 0
	local lh = st.landHard > 0 and envelope(1 - st.landHard, 0.12, 0.55) or 0
	addPose(pose, LAND_SOFT, ls)
	addPose(pose, LAND_HARD, lh)

	-- dash ------------------------------------------------------------------------
	local hold = full_.hold
]=], [=[
		sink += math.max(0, fl.stance) * 0.012 * on
	end

	-- air: off one leg on the run, off both from a stand -----------------------------
	local a = st.air
	local aa = st.airArm
	if a > 0.001 or aa > 0.001 then
		local c = math.clamp(st.vy / LC.Jump.speed, -1.8, 1.15)
		local q = airAt(c, st.leap)
		-- a long fall: the limbs row slowly for balance
		local row = smooth((st.airT - 0.75) / 0.5)
		local r1, r2 = 9 * math.sin(st.time * 6.1) * row, 12 * math.sin(st.time * 5.3 + 1) * row
		local ld, tr = st.lead > 0 and "R" or "L", st.lead > 0 and "L" or "R"
		add(pose, ld .. "H", q[1] + r1, 0, 3 * st.lead, a)
		add(pose, ld .. "K", q[2] - math.abs(r1), 0, 0, a)
		add(pose, ld .. "A", q[3], 0, 0, a)
		add(pose, tr .. "H", q[4] - r1, 0, -3 * st.lead, a)
		add(pose, tr .. "K", q[5] + math.abs(r2) * 0.5, 0, 0, a)
		add(pose, tr .. "A", q[6], 0, 0, a)
		add(pose, "W", q[7], 0, 0, a)
		add(pose, "R", -4 * st.leap, 7 * st.lead * st.leap * math.clamp(c + 0.6, 0, 1), 0, a)
		add(pose, "W", 0, -12 * st.lead * st.leap * math.clamp(c + 0.6, 0, 1), 0, a)
		local mineR, mineL = armed == "none" and 1 or 0.08, armed == "two" and 0 or 1
		-- the arm across from the leading leg goes forward with it
		local rA, lA = st.lead > 0 and 11 or 8, st.lead > 0 and 8 or 11
		add(pose, "RS", q[rA] + r2, 0, q[rA + 1] + r1, aa * mineR)
		add(pose, "RE", q[rA + 2], 0, 0, aa * mineR)
		add(pose, "LS", q[lA] - r2, 0, -q[lA + 1] + r1, aa * mineL)
		add(pose, "LE", q[lA + 2], 0, 0, aa * mineL)
	end

	-- landings: the knees give, the chest and the arms come after, then all of it rises again --
	local dip = math.max(soft(fw.dip, WT.DipDeep), -0.1) * free
	local lh = st.landHard > 0 and envelope(1 - st.landHard, 0.14, 0.6) * st.landPow or 0
	addPose(pose, LAND_HARD, lh)
	add(pose, "R", -16 * dip, 0, 0, 1)
	add(pose, "W", -12 * dip - 0.5 * math.clamp(fw.dipV, -8, 8), 0, 0, 1)
	add(pose, "RS", 14 * dip, 0, 26 * dip, armed == "none" and 1 or 0.25)
	add(pose, "LS", 14 * dip, 0, -26 * dip, armed == "two" and 0 or 1)
	add(pose, "RE", 26 * dip, 0, 0, armed == "none" and 1 or 0)
	add(pose, "LE", 26 * dip, 0, 0, armed == "two" and 0 or 1)

	-- dash ------------------------------------------------------------------------
	local hold = full_.hold
]=] }, { [=[
			local k = smooth(dashU * m.seconds / 0.08) * (1 - smooth((dashU - 0.8) / 0.2)) -- five frames in, whatever the weapon was doing
			local sinkTo = readMove(st.move, m, dashU, mir, bladeR, bladeL)
			if m.full then
				toward(pose, st.move, k)
				full = k
			else
]=], [=[
			local k = smooth(dashU * m.seconds / 0.08) * (1 - smooth((dashU - 0.8) / 0.2)) -- five frames in, whatever the weapon was doing
			local sinkTo = readMove(st.move, m, dashU, mir, bladeR, bladeL)
			if m.full then
				soften(st.moveArms, st.move, dt, dashU * m.seconds <= dt * 1.5)
				toward(pose, st.move, k)
				full = k
			else
]=] }, { [=[
			st.pkFade = (st.pkW or 0) > 0.3 and 1 or 0
			if st.pkFade > 0 then
				for key, v in pairs(st.pkShown) do put(st.pkLast, key, v[1], v[2], v[3]) end
				st.pkLastDrop = st.pkDrop or 0
			end
		end
		st.pkT += dt
	end
	st.pkW = approach(st.pkW or 0, pk and 1 or 0, pk and 26 or 12, dt)
	if st.pkW < 0.01 and not pk then st.pkW, st.pkState = 0, nil end
	if st.pkState and st.pkW > 0 then
		local pw = st.pkW
		st.pkLean = approach(st.pkLean or 0, math.deg(type(opts) == "table" and tonumber(opts.lean) or 0), 14, dt)
		local shownPose = st.pkShown
		local d
		local m, mir, u = parkourMove(st.pkState, st.pkT or 0, st.pkFrom)
		if m then
			d = readMove(shownPose, m, u, mir, bladeR, bladeL) * scale
			if st.pkState == "slide" then
				-- the ground rattles through the body
				local rt = st.pkT * 23
				d += 0.03 * math.sin(rt)
				shownPose.W[1] += 1.2 * math.sin(rt + 0.8)
				shownPose.N[1] -= 0.8 * math.sin(rt + 1.4)
			end
		else
			for _, v in pairs(shownPose) do v[1], v[2], v[3] = 0, 0, 0 end
			d = PK[st.pkState](shownPose, st.pkT or 0, 0, 1, st.pkLean)
		end
		if (st.pkFade or 0) > 0 then
			st.pkFade = math.max(0, st.pkFade - dt / 0.09)
			local k = smooth(st.pkFade)
			toward(shownPose, st.pkLast, k)
			d += (st.pkLastDrop - d) * k
		end
		st.pkDrop = d
]=], [=[
			st.pkFade = (st.pkW or 0) > 0.3 and 1 or 0
			if st.pkFade > 0 then
				for key, v in pairs(st.pkShown) do put(st.pkLast, key, v[1], v[2], v[3]) end
				st.pkLastDrop, st.pkNew = st.pkDrop or 0, true
			end
		end
		st.pkT += dt
	end
	-- (eased at both ends: no limb starts or stops with a jerk)
	-- a slide on the ground is got up from: its own way back onto the feet runs into the stride
	local rising = not pk and st.pkState == "slide" and grounded
	if rising then
		if st.pkOut == 0 then st.phase = TAU * 0.3 FOOT.free(fw) end
		st.pkOut += dt
	else
		st.pkOut = 0
	end
	st.pkW = math.clamp((st.pkW or 0) + (pk and dt / 0.12 or -dt / (rising and 0.36 or 0.2)), 0, 1)
	if st.pkW <= 0 and not pk then st.pkState = nil end
	if st.pkState and st.pkW > 0 then
		local pw = smooth(rising and st.pkW * 1.5 or st.pkW) -- (the hand has to finish its push)
		st.pkLean = approach(st.pkLean or 0, math.deg(type(opts) == "table" and tonumber(opts.lean) or 0), 14, dt)
		local shownPose = st.pkShown
		local d
		local m, mir, u = parkourMove(st.pkState, st.pkT or 0, st.pkFrom)
		if m then
			if st.pkState == "slide" then
				-- the slower it gets the further it sinks back; then up off the hand
				if pk then st.pkSlow = approach(st.pkT <= dt * 1.5 and 0 or st.pkSlow, 0.14 * (1 - math.clamp((speed - 16) / 13, 0, 1)), 9, dt) end
				u += st.pkSlow
				if rising then u += (0.86 - u) * smooth(st.pkOut / 0.3) end
			end
			d = readMove(shownPose, m, u, mir, bladeR, bladeL) * scale
			soften(st.pkArms, shownPose, dt, st.pkT <= dt * 1.5)
			if st.pkState == "slide" then
				st.rasp = (st.rasp or 0) - dt
				if onFoot and pk == "slide" and st.rasp <= 0 then
					st.rasp = 0.07
					onFoot(1, at.X, at.Z, at.Y, "slide", 0.8)
				end
				-- the ground rattles through the body
				local rt, hard = st.pkT * 27, math.clamp(speed / 28, 0, 1) * (rising and 0 or 1)
				d += (0.03 * math.sin(rt) + 0.02 * math.sin(rt * 1.73)) * hard
				shownPose.W[1] += (1.4 * math.sin(rt + 0.8) + 0.9 * math.sin(rt * 1.61)) * hard
				shownPose.N[1] -= 1.1 * math.sin(rt + 1.4) * hard
				shownPose.R[3] += 3.5 * math.sin(st.pkT * 5.3) * hard -- and it balances on its hip
				shownPose.W[2] += 5 * math.sin(st.pkT * 5.3 - 0.5) * hard
				shownPose.RS[1] += 12 * math.sin(st.pkT * 5.3 + 0.7) * hard
				shownPose.RS[3] += (5 + 5 * math.sin(st.pkT * 5.3 - 0.6)) * hard
			end
		else
			for _, v in pairs(shownPose) do v[1], v[2], v[3] = 0, 0, 0 end
			d = PK[st.pkState](shownPose, st.pkT or 0, 0, 1, st.pkLean)
		end
		if (st.pkFade or 0) > 0 then
			st.pkFade = math.max(0, st.pkFade - dt / (st.pkState == "kick" and 0.13 or 0.09))
			if st.pkNew then
				-- (a blade held behind reads the same a whole turn on: the wrist takes the short way over)
				st.pkNew = false
				for _, key in ipairs({ "RW", "LW" }) do
					local v, p = st.pkLast[key], shownPose[key]
					if v and p then v[1] = p[1] + wrapDeg(v[1] - p[1]) end
				end
			end
			local k = smooth(st.pkFade)
			local kb = st.pkState == "kick" and smooth(st.pkFade * 2.9 - 1.9) or k -- the push off a wall is short: legs and body show all of it, the arms swing over
			for key, v in pairs(st.pkLast) do
				local p = shownPose[key]
				if p then
					local e = L.CarryJoints[key] and k or kb
					p[1] += (v[1] - p[1]) * e
					p[2] += (v[2] - p[2]) * e
					p[3] += (v[3] - p[3]) * e
				end
			end
			k = kb
			d += (st.pkLastDrop - d) * k
		end
		st.pkDrop = d
]=] }, { [=[
		full = math.max(full, pw)
	end

	-- feet off the ground: roughly in line with the shin ----------------------------
	for _, side in ipairs({ "R", "L" }) do
		local h, k = pose[side .. "H"], pose[side .. "K"]
		local hx, kx = h and h[1] or 0, k and k[1] or 0
		add(pose, side .. "A", -(hx + kx) * 0.55, 0, 0, (1 - a * 0.6) * (1 - full))
	end
	local stopE = st.stop > 0 and envelope(1 - st.stop, 0.2, 0.55) or 0
	sink += 0.34 * ls + 1.0 * lh + turnDrop + 0.24 * stopE
	if st.start > 0 then sink += 0.1 * envelope(1 - st.start, 0.25, 0.5) end
	local drop = sink * (1 - a) * (1 - full) * scale + dashDrop
	-- feet on the ground: solved from where they stand -------------------------------
	local own = (1 - full) * (spots and 1 or 1 - (st.dashKind and dw or 0)) * (1 - smooth(a * 1.3))
	if spots then own = math.max(own, spotK) end
	if own > 0.01 then
		local r, br = pose.R, full_.baseR
		local up_ = full_.upper or 1
		local pel = CFrame.Angles(math.rad(r[1] * up_), math.rad(r[2] * up_), math.rad(r[3] * up_))
		if full_.baseYaw and full_.baseYaw ~= 0 then pel *= CFrame.Angles(0, math.rad(full_.baseYaw), 0) end
		if br then pel *= CFrame.Angles(math.rad(br[1]), math.rad(br[2]), math.rad(br[3])) end
		local py = -(drop + (full_.sink or 0)) / scale
		local feet = full_.feet or ID.feet
		local wide = fl and fl.stance * 0.02 or 0
		local yaw = math.rad(st.open)
		local cy, sy = math.cos(yaw), math.sin(yaw)
		local tip = f >= 0 and lerp(0.35, 1, fa) or lerp(0.35, -0.5, fa)
		for _, side in ipairs({ "R", "L" }) do
			local sg = side == "R" and 1 or -1
			local ahead, along, up, toe = stride(side == "R" and uR or uL, duty, contact, g, tip)
			-- the stride turns with the opened hips; a run comes in under the middle
			local half = lerp(0.48, 0.4, run) * sg
			local gx, gz = half * cy + alongX * ahead - sy * along, -half * sy + alongZ * ahead - cy * along
			local home = feet[side]
			local ix, iz = home[1] + wide * sg, home[2]
			local iu = side == "R" and stepR or stepL
			-- a hard stop digs the front foot in ahead of the body, a sharp turn the outer one beside it
			if stopE > 0 then
				local lead = (st.stopLead or 1) * sg
				ix, iz = ix + alongX * (lead > 0 and 0.62 or -0.3) * stopE, iz + alongZ * (lead > 0 and 0.62 or -0.3) * stopE
			end
			if lh > 0 then iz += (sg > 0 and -0.5 or 0.42) * lh end
			if st.turn > 0 then gx += (sg == st.turnSide and 0.5 or 0.12) * sg * turnDrop / 0.35 end
			local x, z = lerp(ix, gx, w), lerp(iz, gz, w)
			local rise, tilt = lerp(iu, up, w), toe * w
			if spots then
				seek(spots, dashU)
				local spot = sg * spotMir > 0 and spots.footR or spots.footL
				x, z = lerp(x, chan(spot[1]) * spotMir, spotK), lerp(z, chan(spot[2]), spotK)
				rise, tilt = lerp(rise, chan(spot[3]), spotK), lerp(tilt, chan(spot[4]), spotK)
			end
			plant(pose, side, x, z, rise, tilt, pel, swayX, py, swayZ, own)
		end
	end
	-- head stabilisation: the neck takes back a share of what the body below it does
	local r, wst = pose.R, pose.W
]=], [=[
		full = math.max(full, pw)
	end

	sink += dip + 0.55 * lh
	if full_.skirt then sink *= L.Skirt.Sink end -- legs that may not bend cannot let the hips down
	-- hips over uneven ground: low enough for the lower foot, and a stair is climbed, not jumped
	local R_, L_ = fw.R, fw.L
	local want = fw.live and math.min(0, R_.down and R_.ground or 0, L_.down and L_.ground or 0) or 0
	st.low = approach(st.low, want, 12, dt)
	local drop = (sink * scale - st.low * scale - fw.stairs) * (1 - a) * (1 - full) + dashDrop
	-- feet on the ground: solved from where they stand -------------------------------
	local own = (1 - full) * (spots and 1 or 1 - (st.dashKind and dw or 0)) * (1 - smooth(a * 1.3))
	if rising then own = math.max(own, smooth((1 - full) * 2.2)) end -- the feet find the ground before the body is all the way up
	if spots then own = math.max(own, spotK) end
	if own > 0.01 then
		local r, br = pose.R, full_.baseR
		local up_ = full_.upper or 1
		local pel = CFrame.Angles(math.rad(r[1] * up_), math.rad(r[2] * up_), math.rad(r[3] * up_))
		local base = (full_.baseYaw or 0) + (br and br[2] or 0)
		if full_.baseYaw and full_.baseYaw ~= 0 then pel *= CFrame.Angles(0, math.rad(full_.baseYaw), 0) end
		if br then pel *= CFrame.Angles(math.rad(br[1]), math.rad(br[2]), math.rad(br[3])) end
		local py = -(drop + (full_.sink or 0)) / scale
		local feet = full_.feet or ID.feet
		local wide = fl and fl.stance * 0.02 or 0
		local open = math.rad(st.open + lagHip)
		local cy, sy = math.cos(open), math.sin(open)
		local tip = f >= 0 and lerp(0.35, 1, fa) or lerp(0.35, -0.5, fa)
		local split = st.landHard > 0.3 and st.landPow or 0 -- a hard landing catches itself with one foot ahead
		gt.phase = p
		for sg = 1, -1, -2 do
			local wish, home = sg > 0 and gt.R or gt.L, sg > 0 and feet.R or feet.L
			local u = sg > 0 and uR or uL
			local ahead, up, toe = stride(u, duty, contact, g, tip)
			-- a run comes in under the middle
			up *= 1 - 0.6 * math.clamp(dip, 0, 1) -- (low hips leave the swinging foot less room)
			local half = lerp(0.48, 0.4, run) * sg
			if deck then half += deck.wide * 0.7 * sg end
			wish.x, wish.z, wish.up, wish.toe, wish.u, wish.ahead = half * cy + alongX * ahead, -half * sy + alongZ * ahead, up, toe, u, ahead
			wish.homeX, wish.homeZ = home[1] + wide * sg, home[2] + (sg > 0 and -0.5 or 0.42) * split
			wish.homeUp = sg > 0 and stepR or stepL
			if deck then
				-- the foot on the side of the fall goes furthest; sliding, one leads down the deck and one trails
				local lead = (math.abs(deck.splitX) > 0.2 and (deck.splitX > 0 and 1 or -1) or 1) * sg
				wish.homeX += deck.wide * sg + deck.stepX * (deck.stepX * sg > 0 and 1 or 0.55) + deck.splitX * lead
				wish.homeZ += deck.stepZ + deck.splitZ * lead
				wish.x += deck.stepX * 0.6
				wish.z += deck.stepZ * 0.4
			end
		end
		if grounded then
			fr.point, fr.face = fr.yaw + open + math.rad(base), fr.yaw + math.rad(base)
			-- under a clip that owns the legs, or a dash, the feet have no spot of their own
			if quiet > 0.6 and not fw.gait or spots or pkNow then FOOT.free(fw) end
			FOOT.feet(fw, dt, fr, gt)
		end
		for sg = 1, -1, -2 do
			local side, ft = sg > 0 and "R" or "L", sg > 0 and R_ or L_
			local wx, wz = (ft.x - fr.x) / scale, (ft.z - fr.z) / scale
			local toe, rise = ft.toe, ft.up + ft.ground
			if not fw.gait then
				-- a leg never crosses the other under a turning body
				local px, pz = wx * fr.rx + wz * fr.rz, wx * fr.bx + wz * fr.bz
				local over = LC.Feet.Apart - (px * cy - pz * sy) * sg
				if over > 0 then
					px, pz = over * sg * cy, -over * sg * sy
					wx, wz = wx + px * fr.rx + pz * fr.bx, wz + px * fr.rz + pz * fr.bz
				end
			end
			local turn = wrapRad(ft.yaw - fr.yaw)
			if not grounded then
				-- pushing off: the toes are the last to leave
				rise -= math.max(0, fr.y - (st.takeY or fr.y)) / scale
				toe = math.max(toe, 50 * smooth(a * 1.6))
			end
			local da, du = rolled(toe)
			local x = wx * fr.rx + wz * fr.rz - math.sin(turn) * da
			local z = wx * fr.bx + wz * fr.bz - math.cos(turn) * da
			rise += du
			local tilt = toe - ft.pitch * (1 - math.clamp(ft.up * 2, 0, 1))
			if spots then
				seek(spots, dashU)
				local spot = sg * spotMir > 0 and spots.footR or spots.footL
				x, z = lerp(x, chan(spot[1]) * spotMir, spotK), lerp(z, chan(spot[2]), spotK)
				rise, tilt = lerp(rise, chan(spot[3]), spotK), lerp(tilt, chan(spot[4]), spotK)
			end
			local away = math.clamp(wrapDeg(math.deg(turn) - r[2] * up_ - base), -LC.Feet.Turn, LC.Feet.Turn)
			plant(pose, side, x, z, rise, tilt, pel, swayX, py, swayZ, own, spots and 0 or away, spots and 1 or ft.load)
			if deck then pose[side .. "A"][3] += math.deg(math.atan(deck.sideR)) * own * (1 - math.clamp(ft.up * 2, 0, 1)) end -- the sole lies on the slanting plank
		end
	end
	if rising and full > 0.01 then
		-- halfway between the slide and a stand a leg can point through the floor: the hips come up that much sooner
		local r = pose.R
		local pel = CFrame.new(0, -drop / scale, 0) * CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3]))
		local deep = 0
		for sg = 1, -1, -2 do
			local side = sg > 0 and "R" or "L"
			local h, k, an = pose[side .. "H"], pose[side .. "K"], pose[side .. "A"]
			local knee = pel * CFrame.new(LEG.HipX * sg, 0, 0) * CFrame.Angles(math.rad(h[1]), math.rad(h[2]), math.rad(h[3])) * CFrame.new(0, -LEG.Thigh, 0)
			local shin = knee * CFrame.Angles(math.rad(k and k[1] or 0), 0, 0) * CFrame.new(0, -LEG.Shin, 0)
			local ankle = shin * CFrame.Angles(math.rad(an and an[1] or 0), 0, 0)
			deep = math.max(deep, -STAND - 0.2 - (shin * CFrame.new(0, -0.12, 0.5)).Y, -STAND - 0.2 - (shin * CFrame.new(0, -0.12, -0.5)).Y,
				-STAND - 0.25 - (ankle * CFrame.new(0, -0.25, -0.5)).Y, -STAND - 0.25 - (ankle * CFrame.new(0, -0.25, 0.5)).Y)
		end
		drop -= deep * scale
	end
	-- head stabilisation: the neck takes back a share of what the body below it does
	local r, wst = pose.R, pose.W
]=] }, { [=[
	-- and the share fades with `full` instead of switching, so the head never snaps as a move ends
	local hs = LC.HeadStable * (1 - full)
	local rx, ry, rz = wrapDeg(r[1]) * (1 - full), wrapDeg(r[2]), wrapDeg(r[3])
	add(pose, "N", -(rx + wst[1]) * hs, -(ry + wst[2]) * (hs + 0.1) + headLook, -(rz + wst[3]) * hs * 0.85, 1)

	weightsOut.move = math.max(move, dw)
	weightsOut.run = run
	weightsOut.air = st.air
	weightsOut.full = full
	weightsOut.phase = p
	weightsOut.swayX, weightsOut.swayZ = swayX * scale * (1 - a) * (1 - full), swayZ * scale * (1 - a) * (1 - full)
	weightsOut.legs = own
	weightsOut.land = math.max(ls, lh)
	return pose, drop, weightsOut
end

-- Long skirts: a character with the attribute LongSkirt takes shorter steps, so no leg comes through the cloth, and
-- the skirt turns a little with the stride. Call it after the joints are posed. Degrees; the limits fit the skirts of
-- roblox/models/items/npc_gear.py and are checked by roblox/tools/check_skirts.py.
L.Skirt = { Hip = { 4.5, 2, 1.5 }, Knee = 2, Ankle = 8, Twist = 2, Ease = 10 }
local SKIRT_LIMIT = { RH = L.Skirt.Hip, LH = L.Skirt.Hip, RK = { L.Skirt.Knee, 0, 0 }, LK = { L.Skirt.Knee, 0, 0 },
	RA = { L.Skirt.Ankle, 4, 4 }, LA = { L.Skirt.Ankle, 4, 4 } }
local skirtTurn = setmetatable({}, { __mode = "k" }) -- [weld] = shown twist
]=], [=[
	-- and the share fades with `full` instead of switching, so the head never snaps as a move ends
	local hs = LC.HeadStable * (1 - full)
	local rx, ry, rz = wrapDeg(r[1]) * (1 - full), wrapDeg(r[2]), wrapDeg(r[3])
	add(pose, "N", -(rx + wst[1]) * hs, math.clamp(-(ry + wst[2]) * (hs + 0.1), -70, 70) + headLook, -(rz + wst[3]) * hs * 0.85, 1)

	weightsOut.move = math.max(move, dw)
	weightsOut.travel = math.max(going, st.air) -- also off the ground: a carried weapon stays carried
	weightsOut.run = run
	weightsOut.air = st.air
	weightsOut.full = full
	weightsOut.phase = p
	weightsOut.swayX, weightsOut.swayZ = swayX * scale * (1 - a) * (1 - full), swayZ * scale * (1 - a) * (1 - full)
	weightsOut.legs = own
	weightsOut.land = math.max(dip, lh)
	return pose, drop, weightsOut
end

-- Long skirts: a character with the attribute LongSkirt takes shorter steps, so no leg comes through the cloth, and
-- the skirt turns a little with the stride. Call it after the joints are posed. Degrees; the limits fit the skirts of
-- roblox/models/items/npc_gear.py and are checked by roblox/tools/check_skirts.py.
L.Skirt = { Hip = { 4.5, 2, 1.5 }, Knee = 2, Ankle = 8, Twist = 2, Ease = 10, Sink = 0.3 }
local SKIRT_LIMIT = { RH = L.Skirt.Hip, LH = L.Skirt.Hip, RK = { L.Skirt.Knee, 0, 0 }, LK = { L.Skirt.Knee, 0, 0 },
	RA = { L.Skirt.Ankle, 4, 4 }, LA = { L.Skirt.Ankle, 4, 4 } }
local skirtTurn = setmetatable({}, { __mode = "k" }) -- [weld] = shown twist
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.MoveBank', hunks = { { [=[
-- tools/animlab/moveplan.luau: do not edit. ModuleScript in ReplicatedStorage, read by Locomotion.
-- One list per angle (degrees), n + 1 samples from the first frame to the last; a plain number never moves.
return {
	roll = { frames = 26, n = 13, loop = false, full = true, tr = { LA1={-11.8,32.2,33.6,-19.6,-25.2,-25.9,-22.6,-10.7,1.7,13.4,6.2,0.8,21.2,12.8}, LA3={-1.9,-0.5,0,0,0,0,0,0,0,0,-0.3,-0.1,-1,0.7}, LH1={61.8,97.4,91.3,75.2,82.9,102,103.8,103.1,103.1,103.8,110.2,111.1,75.5,35.1}, LH2={4.7,-1.7,-3.1,-0.2,0,0,0,0,0,0,0.2,-0.3,0.8,3.9}, LH3={-1.8,-0.9,-1.1,-3.5,-5.4,-6.9,-7,-7,-6.9,-6.2,-3.2,0.4,-0.5,-1.4}, LK1={-35.8,-116.8,-118.8,-86.5,-98.2,-128.8,-132,-132,-129.6,-118.7,-103.4,-88.9,-76.8,-33.5}, N1={12,13.5,6.2,-30.5,-36.3,-37.9,-37,-32.5,-21.9,-0.1,17.9,25.8,20.1,14}, R1={-14,-32.1,-59.6,-98.4,-136,-173.6,-211.6,-249.4,-283,-314.1,-359.4,-383.8,-379.1,-374}, R3={0,2.3,5.6,9.5,11.1,11.9,10.9,7.3,4.5,2.4,0.7,0,0,0}, RA1={19.5,39,30.3,-25.7,-29.4,-27,-22.7,-14.3,-1.1,18.3,34.4,40.6,21.2,0}, RA3={-0.3,0.2,-0.3,0,0,0,0,0,0,0,0,0,0,0}, RH1={59.8,59.6,46.9,34.8,52.6,93.2,99.1,99.9,98.9,93.6,80,61.7,48.1,38}, RH2={0.1,-2,-2.3,-0.2,0,0,0,0,0,0,0,0,0,0}, RH3={0,-1.2,-1.8,3.2,5.5,6.9,7,7,6.9,6.2,3,0.3,1.1,2}, RK1={-76.8,-111,-93.3,-41.9,-66.7,-128.9,-136.9,-137.7,-138.8,-139.9,-137.4,-128.5,-100,-72}, W1={-10,-19.7,-31.5,-43.3,-43,-40.6,-39.3,-38.4,-37.5,-36.4,-31.1,-22.5,-15.4,-10}, l01={-46,-25,16,25,16,-21,-24,-38,-45,-60,-77,-80,-67,-49}, l02={13,32,43,45,46,56,54,45,41,39,32,11,18,10}, l03={-15,19,15,21,27,50,51,61,66,72,15,-37,-27,-12}, l04={115,130,125,109,93,73,73,93,95,84,113,141,126,108}, l05={8,16,21,18,10,5,3,2,-2,-3,-1,-2,-1,-7}, l06={-2,-1,-4,-1,-5,-5,-8,-4,-4,-3,-7,-17,-4,1}, l11={-40,-2,15,25,17,4,4,4,7,13,-36,-80,-68,-48}, l12={11,34,47,52,46,30,27,27,21,4,-6,-29,1,11}, l13={-14,10,20,29,24,4,0,0,-4,-3,3,17,-5,-12}, l14={106,109,118,98,96,100,101,99,98,60,96,132,121,107}, l15={31,50,55,71,72,47,41,42,33,47,34,-4,-6,-8}, l16={0,-17,-1,20,37,45,45,45,45,12,-2,-26,-13,5}, l17={-69,-55,-49,-53,-60,-70,-70,-70,-70,-70,-50,-27,-22,-14}, l21={-71,-31,-14,-25,-24,-46,-48,-49,-48,-41,-60,-80,-80,-80}, l22={40,18,6,15,21,20,19,23,21,33,12,-7,11,28}, l23={34,57,67,55,58,85,85,85,82,48,43,52,46,42}, l24={94,124,133,122,118,97,99,96,97,82,99,105,105,105}, l25={9,3,-1,12,-2,11,10,9,6,2,1,8,6,4}, l26={-1,-4,-6,2,0,2,2,1,0,-1,0,-5,-4,-2}, r01={-46,-26,-11,25,13,-25,-36,-39,-45,-59,-77,-80,-69,-52}, r02={13,22,27,42,46,48,47,48,47,46,21,-11,7,10}, r03={-15,5,28,19,28,46,55,58,64,73,30,-14,-18,-14}, r04={115,134,135,110,97,90,90,90,89,85,106,128,118,106}, r05={8,3,10,16,11,1,2,3,0,-4,1,5,3,-4}, r06={-2,0,-1,-1,-4,-5,-4,-2,-3,-4,-5,-11,-2,0}, r11={-41,-11,15,26,23,11,9,6,10,11,-34,-80,-67,-52}, r12={13,25,39,51,42,29,24,26,21,2,-14,-23,-6,8}, r13={-14,6,11,27,17,5,0,0,-2,-12,-3,11,-4,-15}, r14={107,112,116,98,90,85,89,93,88,83,100,119,114,106}, r15={35,65,59,70,63,60,47,53,39,20,10,11,0,-8}, r16={5,2,-5,18,25,45,45,45,45,32,1,-15,-8,2}, r17={-68,-62,-57,-56,-59,-64,-66,-70,-70,-70,-56,-30,-20,-14}, y={0.29,0.66,0.55,-0.62,-1.18,-0.7,0.47,1.34,1.5,1.29,0.91,0.78,0.43,0.07} } },
	backflip = { frames = 28, n = 14, loop = false, full = true, tr = { LA1={41.2,32.2,4.4,-31.9,-31.5,-26.5,-26,-26,-23.8,-13,3.6,29,40.5,31,11.2}, LA3={0.5,0.3,-0.3,0,0,0,0,0,0,0,0.2,1.5,2.5,2.2,1.6}, LH1={9.8,55.7,64.6,2.1,29.7,95.7,108.2,111.6,103.4,72.2,62.8,61.2,74.1,94.2,59.9}, LH2={1.8,-0.6,0,0,0,0,0,0,0,0,-0.1,-0.7,-0.9,-2.1,-0.3}, LH3={-1,0.8,-0.1,-2.5,-4.5,-5.9,-6,-6,-5.9,-5.4,-4.4,-2.8,-3.2,-1.6,-2.1}, LK1={-55.2,-96.6,-90.1,-18.7,-47.3,-115.9,-127.2,-129.7,-116.6,-69.1,-61.8,-83.7,-101.7,-104.9,-64.6}, N1={4,6.1,9.3,13.8,12.4,7.7,0.5,-8.7,-7.4,3.3,10.9,16.2,22.7,24.6,10}, R1={4,8.7,18.2,41.7,77.1,123.7,167.6,210.8,251.6,290.1,319.4,341.9,341.3,339.4,354}, RA1={42.8,35.4,8.3,-31.7,-31.5,-26.5,-26,-26,-23.9,-13.2,4.5,33.4,45,44.2,21.8}, RA3={-0.8,0.1,0.3,0,0,0,0,0,0,0,-0.3,-1.8,-2.8,-2.5,-2.2}, RH1={5.6,52.7,62.7,-3.6,23.1,89,104.2,109.4,104,79.9,63.7,53.5,64.2,85,55.6}, RH2={-1.8,0.1,0,0,0,0,0,0,0,0,0.1,0.7,1.1,2.6,2.5}, RH3={1,-0.3,0.1,2.5,4.5,5.9,6,6,5.9,5.4,4.5,2.9,3.1,1,0.6}, RK1={-52.5,-97.6,-92.7,-15.2,-41.5,-108.5,-125.1,-131.3,-119.7,-76.1,-68.7,-85,-101.4,-108.1,-70.8}, W1={-10,-18.4,-17.8,13.9,4.3,-21.6,-30.9,-35.5,-33.6,-24.7,-21.2,-20.1,-22.7,-24.6,-10}, l01={-69,-56,-17,101,74,-2,-26,-44,-23,-10,-10,-46,-72,-80,-47}, l02={12,8,9,15,20,43,52,53,48,19,-18,-70,-58,-27,15}, l03={-16,15,23,-23,-20,24,49,67,48,16,11,34,20,13,-8}, l04={96,130,139,101,92,88,77,79,81,111,129,144,148,143,107}, l05={-14,-12,-10,-11,-10,-9,-2,3,0,-6,-6,2,3,2,-10}, l06={0,3,3,-11,-10,-9,-7,-3,-5,3,4,8,1,-5,1}, l07={0,0,0,1,1,0,0,0,0,0,0,0,0,0,0}, l11={-65,-31,12,103,77,14,7,13,10,16,9,-35,-63,-76,-42}, l12={-11,2,17,15,15,25,23,20,18,1,-24,-62,-60,-33,9}, l13={-1,-12,-7,-25,-23,-2,-4,-2,-7,-14,-5,44,45,8,-10}, l14={90,129,140,98,92,87,97,91,101,118,135,146,148,148,107}, l15={-28,-24,-33,-35,-14,35,34,28,12,-60,-79,-80,-66,-26,-20}, l16={-20,-4,-7,-27,-7,37,45,45,28,1,-1,15,5,-9,3}, l17={-48,-64,-70,-47,-53,-70,-70,-70,-70,-69,-65,-49,-45,-26,-20}, l21={-67,-53,-7,99,68,-2,-6,-10,-8,-17,-22,-40,-46,-49,-80}, l22={27,15,7,12,16,50,46,44,39,19,-14,-59,-60,-45,23}, l23={-15,15,18,-21,-15,44,43,45,46,44,34,40,43,46,46}, l24={75,116,134,100,84,61,69,78,80,102,121,132,133,123,106}, l25={6,5,0,3,0,5,0,-1,3,2,0,0,0,0,3}, l26={-1,-1,-1,-1,-1,-5,0,-3,-6,-1,0,1,1,-4,-2}, r01={-69,-56,-17,101,76,0,-32,-33,-16,-8,-10,-47,-73,-80,-48}, r02={12,8,9,16,19,41,47,55,48,19,-18,-70,-58,-20,7}, r03={-16,15,23,-23,-20,22,49,57,42,14,9,31,17,-6,-12}, r04={96,130,139,101,91,87,88,75,79,111,129,142,145,142,107}, r05={-14,-12,-9,-10,-11,-8,-4,4,-2,-7,-6,3,2,0,-11}, r06={0,3,3,-11,-11,-9,-6,-6,-6,3,5,10,5,-4,-1}, r07={0,0,0,1,1,1,0,0,0,0,0,0,0,0,0}, r11={-65,-31,12,103,78,14,11,14,9,16,8,-37,-62,-80,-47}, r12={-11,2,18,15,14,24,21,20,20,2,-22,-58,-57,-24,6}, r13={-1,-12,-7,-25,-24,-4,-4,-1,-5,-13,-5,40,30,-3,-15}, r14={90,129,141,98,91,90,88,88,99,118,135,145,148,146,112}, r15={-28,-24,-32,-35,-15,31,41,33,23,-60,-78,-80,-64,-21,-30}, r16={-20,-6,-4,-27,-7,41,45,45,36,2,3,28,8,0,4}, r17={-48,-64,-70,-47,-53,-70,-69,-70,-70,-69,-66,-50,-35,-27,-13}, y={0.26,0.6,0.68,-0.34,-1.24,-1.98,-2.25,-2.38,-2.3,-1.82,-1.05,0.18,0.59,0.73,0.35} } },
	slide = { frames = 30, n = 15, loop = false, full = true, tr = { LA1={-16.8,30.2,43.2,1.6,-33.9,-34,-34,-34,-32.9,-25,-12.7,12,42.5,38.8,17.9,0}, LA3={-0.4,-0.8,-9.8,-4.5,0,0,0,0,0,0,0,0.2,0.6,0.5,0.2,0}, LH1={39.6,33.1,2.5,39.3,71.8,73.6,74.5,75.3,77.3,81.2,83.9,76,57.2,45.7,36.6,30}, LH2={-0.6,0.8,0,0,0,0,0,0,0,0,0,1,3,2.7,1.2,0}, LH3={1.5,2.3,14.9,-0.4,-13.9,-15,-15.6,-16,-15.6,-13.4,-10.5,-7.7,-4.9,-3.5,-2.6,-2}, LK1={-3.6,-72.4,-101.8,-125.2,-137.9,-139.7,-140.8,-141.6,-142.5,-143.4,-144,-143.2,-140.3,-128.2,-96.6,-70}, N1={12,6.2,-1.8,-13.8,-21.9,-22.9,-23.6,-24,-23,-16.8,-7.8,5.1,18.9,18.9,15.2,12}, N2={0,1.9,4.6,9.1,12,12,12,12,11.8,10.5,8.4,4.7,0.4,0,0,0}, N3={0,0,-0.3,-8.2,-15.9,-17.8,-19.2,-19.9,-18.2,-8.3,-0.3,0,0,0,0,0}, R1={-14,0.6,17,33.6,43.9,45.9,47.2,47.9,47.2,41.4,32.1,11.8,-13.8,-15.7,-14.8,-14}, R2={0,-4,-9,-15.3,-19.9,-21.7,-23.1,-23.9,-23.6,-20.7,-16.8,-12.2,-7.1,-4,-1.7,0}, R3={0,0,0.4,9.3,17.9,19.8,21.2,21.9,20.6,12.6,4.8,1.8,0.1,0,0,0}, RA1={6,12.5,16,14.9,14,14,14,14,14,14,14,5.9,-9.6,0.9,19.1,14}, RA3={0,0,0,0,0,0,0,0,0,0,0,0.2,0.6,-1.4,0.6,0.6}, RH1={42,62.8,73.2,53.6,36.1,34.6,33.6,33.1,33.9,40.6,51.5,77.9,112.7,100.9,72.5,43.4}, RH2={0,0,0,0,0,0,0,0,0,0,0,-1.1,-3.2,0.9,-0.1,-0.2}, RH3={0,1.1,2.1,2.7,3,3,3,3,3,3,3,0.7,-3.9,-5.5,-1.1,0}, RK1={-62,-39.8,-22.1,-14.2,-10.1,-8.6,-7.6,-7.1,-8.8,-20.3,-36.7,-60.5,-85.9,-87.7,-82,-50.8}, W1={-8,-9,-10.3,-12.1,-13.9,-15.1,-16.1,-17.2,-19.3,-23.2,-25.9,-25.2,-22.8,-19,-12.9,-8}, W2={0,2,4.5,7.4,9.9,11.6,13,13.9,13.8,12.4,10.4,7.8,4.7,2.7,1.1,0}, W3={0,0,0.1,2.2,4,4,4,4,3.6,1.7,0.1,0,0,0,0,0}, l01={-54,-74,-80,-58,-43,-42,-42,-41,-40,-28,-19,-37,-72,-72,-62,-52}, l02={9,-14,-32,-18,2,-7,-7,-9,3,18,33,32,6,8,14,17}, l03={-18,20,42,14,-13,-7,-7,-6,-12,-12,-12,-14,-17,-16,-14,-9}, l04={115,106,91,39,2,2,2,2,2,2,4,40,119,123,115,107}, l05={10,-9,-22,-10,-2,-2,-2,-1,-2,-2,0,3,3,3,-1,-5}, l06={-4,5,7,8,7,6,6,6,7,8,5,5,-3,-3,1,1}, l07={0,0,-1,-1,0,0,0,0,0,0,0,0,0,0,0,0}, l11={-52,-54,-44,-22,-21,-21,-21,-22,-21,0,10,-17,-73,-73,-61,-48}, l12={1,-42,-67,-70,-70,-70,-70,-70,-70,-65,-70,-39,-11,0,6,9}, l13={-8,10,16,18,23,23,23,23,21,8,-3,3,-1,1,-2,-4}, l14={120,110,99,44,10,10,10,10,12,2,2,24,115,117,110,101}, l15={-36,-7,29,48,47,48,48,48,44,37,38,42,8,2,-7,-6}, l16={-20,0,29,42,34,34,34,33,29,45,45,30,-8,-15,-14,-11}, l17={-11,-51,-70,-68,-70,-70,-70,-70,-70,-70,-70,-61,-31,-27,-24,-20}, l21={-79,-79,-80,-63,-49,-52,-45,-44,-40,-27,-14,-22,-57,-77,-78,-79}, l22={35,15,4,0,-3,-3,-3,-3,0,4,2,-15,-18,2,20,36}, l23={30,22,13,0,-8,-8,-8,-8,-10,-7,-3,8,23,33,29,29}, l24={102,93,78,39,13,17,2,2,4,6,2,32,98,96,99,102}, l25={6,2,0,0,0,1,2,1,0,0,0,0,1,7,6,3}, l26={-3,-1,0,0,0,0,-1,-1,-1,1,1,-1,-2,-4,-3,-2}, r01={-54,-42,-28,2,22,25,28,29,30,28,24,-11,-76,-78,-65,-54}, r02={-2,2,9,13,15,15,14,11,9,12,13,9,14,13,9,7}, r03={-9,0,6,3,2,3,3,2,1,3,4,0,-23,-23,-18,-14}, r04={84,110,122,68,23,24,23,24,24,27,35,68,132,132,117,103}, r05={3,-7,-11,-8,-3,-1,0,0,0,1,0,3,4,4,-1,-4}, r06={-4,2,5,5,4,4,3,3,3,5,5,-1,-9,-8,-3,0}, r11={-51,-44,-31,2,34,38,45,48,49,48,46,5,-76,-78,-63,-52}, r12={-10,-1,12,22,25,26,15,14,13,11,13,1,-3,-3,-3,0}, r13={-3,20,30,25,9,9,0,0,1,-1,3,2,-8,-8,-8,-11}, r14={82,112,121,63,14,14,8,6,4,7,11,54,133,134,118,103}, r15={-5,-58,-80,-69,-61,-63,-64,-64,-63,-59,-53,-36,-12,-10,-12,-13}, r16={-20,-22,-24,-14,6,5,8,12,14,11,8,-6,-18,-20,-14,-9}, r17={-5,-28,-39,-28,-11,-7,-3,-3,-4,-12,-19,-16,-8,-7,-5,-5}, y={0.05,0.28,0.55,0.62,0.88,0.91,0.91,0.91,0.89,0.74,0.6,0.67,0.86,0.75,0.42,0.1} } },
	charge = { frames = 20, n = 10, loop = false, full = true, tr = { LA1={18,11.6,0,45,6.8,-7,4.8,-12,28.9,40.2,32.5}, LA3={0.9,0.1,0.7,-0.5,-6.2,0,-6.8,3.6,2.7,2.2,0.1}, LH1={68.7,75.8,104,63.8,-9.6,18.8,94.3,100.9,97.5,82.8,45.4}, LH2={1.6,0.4,-19.4,13.5,5.4,0,-6,-30,-13,2.8,6.5}, LH3={-11.5,-2.6,-34.2,-29.1,8,-2.9,-15.8,-60,-57.5,-35.9,-7.9}, LK1={-72.1,-94.6,-91,-104.9,-60.2,-82.3,-85.3,-80.3,-111.4,-107.4,-67.4}, N1={10,22.8,25.7,26,26,26,25.8,24,21.4,16.4,10}, N2={20,45.5,51.5,49.8,46.5,49.6,58.4,62,51.8,36.6,22}, R1={-14,-28.3,-33.4,-34,-34,-34.9,-35.2,-30,-22.9,-15.8,-10}, R2={-18,-41.3,-49.2,-48,-43.3,-45.6,-54.4,-58,-49.2,-34.9,-20}, RA1={24.2,-1.4,-7.6,-1.9,-9.3,-33,-35.5,-16,28.3,42,21}, RA3={0.5,3.7,-0.5,0,-1.8,-5.1,10.1,0,-7.5,-8.4,-7.1}, RH1={55.2,37.2,5.6,35,73.9,68,68.2,-6,61.4,40.3,-22.9}, RH2={8.1,16.9,5.3,0,-0.8,-1.5,-25.6,0,21.6,30,5.6}, RH3={-11.4,-11.4,-4.1,2,-21.9,-40,-30.9,6,-14.8,-8.9,13.5}, RK1={-80.2,-47,-78.8,-92.7,-46.6,-3,-55.9,-54,-112.6,-96.6,-10.8}, W1={-8,-13.6,-12.5,-12,-12,-12,-12.4,-14,-14,-12.4,-8}, W2={-8,-14.9,-19.4,-18.7,-18,-20.3,-24.9,-26,-19.2,-12.5,-8}, l01={-9,-9,-14,-9,-9,-9,-9,-4,-10,-8,-8}, l02={66,66,67,65,66,66,65,61,65,65,65}, l03={20,20,28,20,20,20,21,22,22,18,18}, l04={90,90,90,90,90,90,90,86,90,90,90}, l05={17,17,18,17,17,17,17,21,18,18,18}, l06={0,0,-2,-1,0,0,0,0,-1,-1,-1}, l11={-4,-5,-10,-11,-6,-9,-6,-6,-6,-10,-10}, l12={63,67,67,67,64,66,65,63,64,67,67}, l13={20,27,28,24,27,25,25,28,25,24,23}, l14={88,82,88,93,91,91,87,86,89,90,89}, l15={9,16,5,4,-16,1,10,4,-10,4,14}, l16={-6,-10,-12,1,-22,-2,2,-8,-22,-12,0}, l17={-19,-26,-37,-31,-33,-28,-24,-44,-41,-45,-32}, l21={-47,-53,-49,-43,-43,-32,-40,-38,-40,-42,-42}, l22={65,67,68,70,65,67,68,67,70,70,70}, l23={79,85,76,65,80,67,74,64,62,63,63}, l24={95,83,93,96,91,90,81,90,95,96,96}, l25={0,7,0,0,5,2,3,1,1,0,0}, l26={0,0,1,1,0,0,-1,0,0,0,0}, r01={-77,-76,-77,-76,-77,-77,-77,-77,-77,-69,-48}, r02={1,6,8,9,7,8,9,9,9,13,31}, r03={-12,-13,-14,-15,-14,-15,-15,-15,-15,-10,2}, r04={108,107,107,107,107,107,107,107,107,106,103}, r05={-16,-19,-19,-20,-20,-20,-19,-19,-19,-20,-16}, r06={4,2,2,3,3,3,3,3,3,3,1}, r07={0,0,0,-1,0,0,0,0,0,0,0}, r11={-42,-56,-61,-62,-60,-59,-60,-62,-62,-65,-58}, r12={27,18,15,14,7,4,14,26,16,20,45}, r13={-14,-13,-12,-12,-9,-8,-11,-16,-14,0,8}, r14={50,92,102,103,102,103,104,104,102,101,93}, r15={182,246,260,260,260,260,260,260,260,206,13}, r16={16,2,-3,-6,0,2,-2,-5,-2,-8,-7}, r17={-27,-67,-64,-63,-60,-56,-57,-67,-70,-69,-51}, y={0.33,0.11,0.39,0.45,0.29,0.38,0.18,0.66,0.68,0.64,0.26} } },
	sidehop = { frames = 26, n = 13, loop = false, full = false, tr = { N1={0,0,0,0,0,0,0,0,0,0.3,1.8,1.1,0,0}, R1={-8,-12.2,-13.8,-11.4,-10,-10,-10,-10.4,-12.6,-15.1,-17.6,-16.9,-12.1,-4}, R3={-4,-12.3,-15.9,-15.2,-13.8,-10.2,-4.7,1,7.6,11,12.8,11,5.7,2}, W1={-6,-7.4,-7.9,-6.7,-6,-6.5,-7.5,-8.4,-9.3,-10.9,-13.6,-12.8,-8.7,-4}, W3={2,4.1,5,5,5,4.3,2.8,0.8,-2.6,-4.7,-5.9,-5,-2.3,0}, lf1={-0.2,-1.1,-1.51,-1.54,-1.55,-1.24,-0.83,-0.75,-0.75,-0.74,-0.67,-0.62,-0.74,-1}, lf2={0.05,0.05,0.06,0.22,0.36,0.41,0.45,0.45,0.42,0.39,0.36,0.32,0.3,0.3}, lf3={0,0,0.02,0.22,0.47,0.71,0.92,0.92,0.72,0.52,0.3,0.09,0,0}, lf4={0,26.8,41.2,44.1,45,42.3,37.4,32.8,27.9,22.9,17.7,7,0,0}, rf1={0.7,1.21,1.55,1.68,1.76,1.8,1.83,1.88,1.94,1.89,1.46,1.19,0.76,0.5}, rf2={0,-0.16,-0.27,-0.33,-0.35,-0.31,-0.24,-0.16,-0.08,-0.03,0,0,0,0}, rf3={0,0.23,0.46,0.67,0.75,0.7,0.6,0.49,0.36,0.21,0.03,0,0,0}, y={0.35,0.49,0.52,0.18,-0.05,-0.08,-0.1,-0.06,0.19,0.48,0.81,0.79,0.57,0.25} } },
	blink = { frames = 18, n = 9, loop = false, full = false, tr = { N1={0,2.3,11.6,17.5,12,12,10.8,7.3,3.6,0}, N2={0,21.2,21.4,-7.5,-17.1,-14.6,-11.5,-7.5,-3.5,0}, R1={-4,-7.4,-21,-15.3,7.4,1,-2.9,-5.7,-4.4,0}, R2={0,-13.1,-14.2,3.9,13.6,12.3,10.3,7.2,3.6,0}, W1={-4,-10,-12.8,-17.8,-21.2,-18.6,-15,-9.9,-4.7,0}, W2={0,-14.7,-10.6,8.5,9.6,8.3,6,2.8,1.1,0}, lf1={-0.5,-0.5,-0.48,-0.47,-0.5,-0.5,-0.5,-0.5,-0.5,-0.5}, lf2={-0.25,-0.25,-0.26,-0.81,-1.33,-1.27,-1.13,-0.89,-0.65,-0.45}, lf3={0,0,0.13,0.19,0,0,0,0,0,0}, lf4={0,0,0,-6.3,-9.4,-0.5,0,0,0,0}, rf1={0.5,0.5,0.5,0.57,0.65,0.65,0.63,0.57,0.53,0.5}, rf2={0.25,0.25,0.53,0.94,0.82,0.81,0.7,0.51,0.38,0.3}, rf4={0,0,19.4,47.7,40,38.6,30.3,15.6,8.6,5}, y={0.2,0.69,0.69,0.7,0.94,0.91,0.77,0.49,0.27,0.1} } },
	wallrun = { frames = 24, n = 12, loop = true, full = true, tr = { LA1={45,41,13.5,-14,-17,-24,-10,36,31,23,45,45,45}, LA3={-40,-12.5,-23.1,-12.5,-8.8,-3.8,6.9,-0.6,1.9,-11.2,-9.7,-25.9,-40}, LH1={54.6,122.5,135,135,121.2,90,82.6,59.9,-10,-12.1,0.1,24,54.6}, LH2={26.6,30,25,14.7,10.6,11.2,14.7,11.9,-1.9,-4.7,4.1,1.2,26.2}, LH3={40,9.5,0.5,0.1,-2.5,8,10.2,25.2,26,24.5,13.6,35.8,40}, LK1={-139.5,-148,-126,-99.6,-81.1,-39.8,-44.6,-70.8,-3,-19.9,-73.5,-109.9,-139.5}, N1=12, N2={-1,-1.9,-4.5,-8,-11.5,-14.1,-15,-14.1,-11.5,-8,-4.5,-1.9,-1}, N3=-13, R1=-14, R2={-10,-10.9,-13.5,-17,-20.5,-23.1,-24,-23.1,-20.5,-17,-13.5,-10.9,-10}, R3={30,29.6,28.5,27,25.5,24.4,24,24.4,25.5,27,28.5,29.6,30}, RA1={-28.5,22,24.5,14.5,28.5,45,45,37,9.5,-14.5,-26.5,-34,-30}, RA3={24.1,30.3,21.6,14.1,10.9,13.4,20.9,13.1,9.7,7.2,8.8,8.4,23.1}, RH1={53.8,46.9,-9.5,-12.2,5.8,36.4,73.9,106.7,114.8,107.9,83.8,61.3,53.6}, RH2={1.9,0.6,1.2,1.6,-1.2,3.8,1.2,-10.6,-10,-6.2,-6.2,3.8,4.7}, RH3={-5.8,-8,-4.2,-4.2,-2.8,-11.4,-33.1,-19.6,-14.8,-11.8,-8.4,-7.6,-6.1}, RK1={-6.9,-55.6,-3.7,-12.6,-52.9,-96.9,-123.1,-123.7,-103.2,-72.9,-37.8,-3,-6.1}, W1=-8, W2={6,7.7,12.5,19,25.5,30.3,32,30.3,25.5,19,12.5,7.7,6}, W3={-12,-11.6,-10.5,-9,-7.5,-6.4,-6,-6.4,-7.5,-9,-10.5,-11.6,-12}, l01={195,195,195,188,195,195,192,189,189,189,180,176,195}, l02={-6,-7,-12,25,9,-1,-7,-5,6,23,42,46,-5}, l03={-27,-24,-3,85,85,85,85,85,85,85,85,85,-27}, l04={148,147,147,125,110,99,94,98,111,124,140,145,148}, l05={18,14,11,-36,-41,-44,-47,-49,-47,-41,-37,-39,13}, l06={4,7,21,2,7,8,5,3,3,0,-2,-19,4}, l07={0,1,1,0,-2,-2,-1,-1,-1,0,0,4,0}, l11={195,195,195,195,-28,-35,-50,-56,-55,-56,-62,-69,-79}, l12={-9,-9,-1,2,4,13,18,21,18,23,28,10,8}, l13={68,70,85,85,7,2,-2,-5,-4,-7,-10,-5,-8}, l14={130,126,116,107,22,20,36,47,53,60,76,98,111}, l15={175,178,193,204,212,214,211,206,198,190,176,164,161}, l16={24,23,30,41,24,27,29,27,30,29,17,13,14}, l17={-21,-20,-6,-7,-40,-35,-35,-34,-35,-33,-32,-44,-46}, l21={172,173,192,195,195,195,195,195,195,195,195,182,169}, l22={-2,-3,0,11,13,5,-2,-1,6,14,12,4,1}, l23={1,2,6,39,73,81,76,71,67,56,33,13,7}, l24={148,148,144,130,111,97,93,97,108,122,136,148,148}, l25={2,1,0,0,0,0,0,0,0,0,0,0,1}, l26={-1,-1,0,1,2,1,1,1,2,2,1,0,-1}, r01={-20,-24,-37,-52,-63,-64,-64,-64,-62,-52,-38,-26,-20}, r02={-25,-27,-28,-30,-42,-51,-58,-56,-47,-31,-25,-24,-25}, r03={-2,1,6,12,11,12,16,16,14,13,4,0,-1}, r04={123,124,125,124,129,129,129,130,130,124,123,122,122}, r05={3,4,8,15,15,17,19,18,16,16,9,6,3}, r06={8,8,11,14,10,10,10,10,9,13,11,9,8}, r07={0,0,0,1,1,1,1,1,1,1,1,0,0}, r11={16,14,13,13,13,13,12,12,15,13,13,14,14}, r12={-69,-68,-68,-67,-67,-67,-62,-63,-68,-67,-69,-69,-68}, r13={4,4,3,1,3,4,6,6,4,1,2,3,4}, r14={3,6,7,7,7,6,3,3,2,6,7,6,6}, r15={229,225,221,217,215,207,205,206,215,218,224,226,225}, r16={-42,-44,-44,-45,-45,-45,-45,-45,-45,-45,-44,-43,-43}, r17={-59,-56,-53,-52,-47,-42,-35,-37,-47,-52,-55,-57,-58}, y={0.05,0.05,0.01,-0.05,-0.05,-0.01,0.05,0.05,0.01,-0.05,-0.05,-0.01,0.05} } },
	climb = { frames = 22, n = 11, loop = true, full = true, tr = { LA1={12,37.6,45,45,44.5,44.1,45,45,40.2,25.4,26,13.5}, LA3={-2.2,-1.9,-2.3,-2.9,-3.1,-2.9,-2.3,-2.2,-1.8,-0.1,-0.8,-2.2}, LH1={50.5,64.8,75.5,100.4,125.2,129.5,118.8,95.8,75.2,51.3,50.1,50.3}, LH2={-3.4,-2.7,-0.5,2.5,3.6,2.8,2.7,2.6,2.3,2,-0.1,-2.8}, LH3={1.6,3.2,3.9,2.8,-2.5,-4.6,-3.6,-0.5,0.8,0.9,0.9,1.2}, LK1={-59.1,-87.8,-107.3,-122.7,-129.3,-122.6,-109.5,-91.1,-66.3,-30.2,-39.2,-59.1}, N1=24, N2={4,3.4,1.7,-0.6,-2.6,-3.8,-3.8,-2.6,-0.6,1.7,3.4,4}, R1=-4, R2={5,4.2,2.1,-0.7,-3.3,-4.8,-4.8,-3.3,-0.7,2.1,4.2,5}, R3={4,3.4,1.7,-0.6,-2.6,-3.8,-3.8,-2.6,-0.6,1.7,3.4,4}, RA1={43.5,45,44.6,33.8,24.9,20.6,24.9,43.5,45,45,43.5,45}, RA3={2.2,2.2,2.2,1.1,0.2,1.6,2,2,2.7,3.1,3.1,2.5}, RH1={127.5,106.5,85.2,63.6,50.1,50.2,56.6,69.2,86.6,116.3,130.1,127.4}, RH2={-1.9,-2.8,-2.4,-2.1,-1.3,1.7,2.8,1.8,-1.2,-3.6,-3.2,-2.5}, RH3={3.6,1.9,-0.3,-0.9,-0.9,-1,-2.2,-3.7,-3.7,0.2,4.3,4.8}, RK1={-115.8,-101.2,-79.3,-49.6,-30.7,-48.1,-73.8,-98.3,-115.3,-129.2,-126.9,-116.1}, W1=-6, W2={-10,-8.5,-4.2,1.4,6.6,9.5,9.5,6.6,1.4,-4.2,-8.5,-10}, W3={-5,-4.2,-2.1,0.7,3.3,4.8,4.8,3.3,0.7,-2.1,-4.2,-5}, l01={97,84,53,35,7,2,-10,-5,1,9,85,97}, l02={14,13,21,50,47,47,50,50,50,38,28,22}, l03={-36,-35,-24,12,13,8,12,6,12,85,-20,-26}, l04={89,100,111,114,115,111,118,118,125,144,104,89}, l05={-9,-12,3,-8,4,9,16,34,30,-10,-7,-9}, l06={2,6,0,7,6,5,0,-7,-5,1,-5,1}, l07={0,-1,0,0,0,0,0,-1,-1,0,0,0}, l11={-48,-42,-26,-5,8,5,10,7,8,-20,-46,-53}, l12={-6,-1,14,31,32,40,31,30,23,10,10,9}, l13={-6,-7,-4,0,2,5,3,1,-1,-4,-9,-12}, l14={90,83,58,23,6,11,9,10,2,50,83,91}, l15={151,152,161,175,176,173,171,173,183,165,156,154}, l16={-17,-13,-12,0,29,40,40,31,0,-10,-13,-12}, l17={-29,-27,-11,4,0,5,-4,-1,-3,-13,-17,-21}, l21={96,80,67,62,60,58,63,-19,-13,8,9,11}, l22={15,12,12,14,13,11,16,28,45,20,20,26}, l23={-31,-33,-28,-25,-23,-29,-26,55,48,70,72,76}, l24={87,99,99,92,72,71,62,115,122,146,144,138}, l25={0,1,1,1,0,-4,-4,3,8,3,2,1}, l26={-1,-1,-2,-2,-2,2,-3,-1,-3,0,2,3}, r01={0,-8,-2,10,25,94,93,68,21,10,5,1}, r02={48,49,50,52,27,27,21,20,51,49,46,47}, r03={8,6,8,23,60,-27,-29,-26,27,18,9,7}, r04={112,113,122,126,136,94,94,105,120,119,110,112}, r05={14,33,33,18,-8,-10,-12,1,1,1,5,14}, r06={2,-6,-8,-7,5,-3,6,0,7,6,7,2}, r07={0,-1,-1,-1,0,0,0,0,0,0,0,0}, r11={12,9,9,3,-35,-50,-50,-37,-18,-2,0,6}, r12={29,33,23,16,8,9,8,13,29,40,45,40}, r13={2,3,0,-2,-5,-10,-11,-9,-3,2,5,5}, r14={8,7,6,11,70,88,89,74,42,15,15,12}, r15={169,174,177,180,159,155,154,157,170,178,176,173}, r16={39,40,17,-8,-13,-13,-11,-7,-3,16,42,40}, r17={-6,-1,-5,-8,-17,-19,-21,-15,3,11,11,4}, y={0.05,0.02,-0.03,-0.05,-0.01,0.04,0.04,-0.01,-0.05,-0.03,0.02,0.05} } },
	kick = { frames = 18, n = 9, loop = false, full = true, tr = { LA1={-10,-12.3,-14.2,-15.3,-15.9,-15.8,-14.7,-13,-11.2,-10}, LH1={50,70.8,81.9,80,76.2,71.1,61.6,49.8,38.4,30}, LH3={-4,-5.1,-6.2,-7.2,-7.9,-7.9,-7.4,-6.5,-5.6,-5}, LK1={-90,-99.1,-103.9,-100.8,-95.1,-88.4,-78.1,-66,-54.5,-46}, N1={10,6.1,4,4,4,4.1,4.4,5,5.6,6}, N2={6,6,6,5.4,4.5,3.6,2.6,1.6,0.7,0}, N3={-10,-16.5,-19.9,-17.4,-13.6,-10.7,-8.1,-5.7,-3.6,-2}, R1={-12,-8.1,-6.1,-7.7,-9.6,-9.9,-9.6,-9,-8.4,-8}, R2={0,3.9,6,5.4,4.5,3.6,2.6,1.6,0.7,0}, R3={24,34.4,39.8,34.8,27.1,21.6,16.9,12.6,8.9,6}, RA1={45,-6.3,-34,-34,-34,-33.3,-28.8,-22,-15,-10}, RA3={27.8,9.8,0,0,0,0,0,0,0,0}, RH1={50.5,13.9,-12.1,-20.6,-25.4,-24.6,-15.3,-1,13.7,24}, RH2={-1.2,-0.4,0,0,0,0,0,0,0,0}, RH3={5.5,24,33.8,29.4,22.6,17.9,14,10.4,7.4,5}, RK1={-85.2,-33.2,-5.3,-14.9,-28.9,-37.6,-44,-49.6,-54.3,-58}, W1={-10,1.7,8,8,8,7.7,5.4,2,-1.5,-4}, W2={0,6.5,10,8.8,6.8,5.3,3.8,2.3,1,0}, W3={-8,-11.9,-14,-12.8,-10.9,-9.1,-7.2,-5.2,-3.4,-2}, l01={-78,-43,15,17,18,16,-11,-40,-57,-68}, l02={29,-2,-38,-38,-39,-38,-29,-16,-6,-4}, l03={-55,-12,-19,-20,-24,-24,-7,-3,-7,-8}, l04={145,148,148,148,148,148,142,141,137,135}, l05={1,21,6,7,7,5,13,9,4,-2}, l06={-19,13,6,7,7,8,15,17,12,9}, l07={0,2,0,0,0,0,1,1,0,0}, l11={-53,-38,-24,-21,-18,-20,-30,-46,-60,-73}, l12={24,-11,-35,-35,-36,-35,-29,-20,-10,-4}, l13={-19,5,17,16,14,14,11,10,7,8}, l14={120,139,148,148,148,148,148,146,144,143}, l15={114,87,59,55,49,43,21,-3,-32,-46}, l16={-18,10,18,17,15,15,12,8,6,5}, l17={-26,-47,-65,-67,-69,-68,-64,-58,-47,-43}, l21={195,179,153,149,147,149,161,181,195,195}, l22={47,43,40,38,35,35,40,45,47,55}, l23={44,-1,-19,-23,-24,-23,-14,-4,11,29}, l24=148, l25={12,4,3,4,4,4,3,2,3,5}, l26={1,0,1,0,1,1,1,1,1,2}, r01={-20,-3,9,10,10,9,0,-24,-37,-46}, r02={-24,-43,-54,-54,-54,-53,-48,-37,-27,-22}, r03={0,-3,-9,-10,-11,-10,-6,7,6,5}, r04={25,105,148,148,148,147,138,128,118,111}, r05={8,5,2,2,3,2,-1,2,-3,-5}, r06={-3,3,5,5,6,6,6,9,7,7}, r11={-22,38,65,65,66,64,50,26,1,-17}, r12={65,16,-16,-16,-16,-17,-21,-26,-28,-29}, r13={-22,14,38,38,37,35,26,14,5,-1}, r14={14,103,148,148,148,148,142,133,123,117}, r15={260,244,227,223,221,225,234,249,253,260}, r16={45,34,18,16,15,14,15,15,12,8}, r17={51,-25,-70,-70,-70,-68,-57,-38,-21,-13}, y={0.15,-0.01,-0.1,-0.1,-0.1,-0.1,-0.08,-0.05,-0.02,0} } },
	kickback = { frames = 18, n = 9, loop = false, full = true, tr = { LA1={45,-2.1,-36,-34.8,-32.1,-28.9,-24.5,-19,-13.8,-10}, LA3={-4.4,-1.8,0,0,0,0,0,0,0,0}, LH1={24.4,9,-2,7.8,24.2,30.6,31.9,32.8,33.5,34}, LH2={1.6,0.7,0,0,0,0,0,0,0,0}, LH3={6.9,1.1,-3,-3,-3,-3,-3.4,-4,-4.6,-5}, LK1={-125.9,-60.8,-14,-30,-56.1,-63.8,-60.7,-55.4,-49.9,-46}, N1={26,29.5,32,31.6,30.8,29.4,25.6,19.9,14.1,10}, R1={-16,-39.3,-56,-53.5,-48,-42.1,-34.6,-26.1,-18,-12}, RA1={45,-2.1,-36,-36,-36,-35.7,-31.2,-23.6,-15.7,-10}, RA3={2.5,1.1,0,0,0,0,0,0,0,0}, RH1={29.7,4.3,-14,-12.4,-8.8,-4.5,2.1,10.3,18.2,24}, RH2={-2.5,-1.1,0,0,0,0,0,0,0,0}, RH3={-1.6,1.1,3,3,3,3,3.4,4,4.6,5}, RK1={-116.1,-52,-6,-13.2,-26.8,-36.3,-43.1,-49.1,-54.1,-58}, W1={-26,-2.7,14,13.7,12.8,11.4,7.9,2.9,-2.3,-6}, l01={-35,29,72,59,35,12,-24,-45,-56,-64}, l02={-21,-9,3,-4,-31,-39,-34,-26,-20,-20}, l03={2,-4,-9,-10,-21,-21,1,6,5,6}, l04={31,80,123,138,146,146,139,135,130,125}, l05={9,0,-5,-2,4,7,18,11,3,-1}, l06={-2,-1,0,4,7,9,20,18,13,8}, l07={0,0,0,0,0,0,2,1,0,0}, l11={12,61,113,142,167,178,186,191,191,195}, l12={-67,-24,-8,-3,30,39,39,39,39,38}, l13={13,17,-5,-22,6,25,41,56,77,85}, l14={6,52,95,129,145,148,141,132,114,110}, l15={256,216,180,198,197,200,192,177,161,149}, l16={-44,-38,-39,-15,-8,5,15,29,32,41}, l17={-44,-42,-33,-22,-8,3,7,9,12,10}, l21={-40,22,68,56,29,9,-10,-32,-54,-62}, l22={-15,-3,2,-3,-20,-30,-28,-25,-18,-18}, l23={0,-1,-7,-4,-1,-5,-4,12,40,33}, l24={39,83,122,138,148,148,143,130,108,102}, l25={0,0,0,0,1,2,0,0,4,3}, l26={0,0,0,0,1,1,1,0,-2,-2}, r01={-35,17,68,105,141,142,102,44,-14,-63}, r02={-21,-14,0,10,20,24,13,5,-8,-18}, r03={2,-5,-7,-17,-24,-20,-19,-9,-9,5}, r04={31,82,126,139,146,148,145,136,130,125}, r05={9,1,-5,-3,-5,-3,0,-1,-4,-2}, r06={-2,2,5,5,2,3,6,6,5,9}, r11={12,66,110,90,77,56,34,5,-9,-28}, r12={-67,-20,-5,-10,-20,-26,-34,-32,-31,-28}, r13={13,19,4,13,31,33,18,13,3,3}, r14={6,53,93,132,144,147,146,142,135,132}, r15={256,221,184,208,199,205,220,242,249,260}, r16={-44,-36,-28,-26,-16,-9,-7,1,3,-1}, r17={-44,-42,-28,-53,-65,-70,-63,-44,-24,-19}, y={0.4,0.11,-0.1,-0.1,-0.1,-0.1,-0.08,-0.05,-0.02,0} } },
	airdash = { frames = 21, n = 11, loop = false, full = true, tr = { LA1={-10,-26.3,-38,-38,-38,-38,-38,-37.3,-33.8,-28.7,-23.6,-20}, LH1={56,26,1.9,-3,-6.5,-8.8,-9.9,-9.4,-6.7,-2.8,1.2,4}, LH3={-3,-3,-3,-3,-3,-3,-3,-3,-3.2,-3.5,-3.8,-4}, LK1={-96,-55.8,-23.9,-18.1,-14,-11.3,-10.1,-10.8,-14.7,-20.3,-26,-30}, N1={16,30,40,40,40,40,40,39,33.9,26.6,19.2,14}, N2={0,8.2,14,13.5,12.1,10.4,8.6,7,5.1,3.1,1.3,0}, N3={0,3.5,6,4.6,1.6,-1.7,-3.8,-3.8,-3.1,-1.9,-0.8,0}, R1={-18,-45.9,-66,-65.8,-65.1,-64,-62.6,-59.4,-50.1,-37.4,-24.9,-16}, R3={0,-9.3,-16,-12.5,-4.6,3.9,9.4,9.7,8.1,5.9,3.6,2}, RA1={-10,-26.3,-38,-38,-38,-38,-38,-36.9,-31.4,-23.5,-15.6,-10}, RH1={40,9.8,-12,-11.4,-9.9,-7.8,-5.1,-1.3,6,15,23.7,30}, RH3={3,3,3,3,3,3,3,3,3.2,3.5,3.8,4}, RK1={-84,-39.8,-8,-9.1,-12,-15.9,-20.3,-25.3,-32.5,-40.7,-48.3,-54}, W1={-20,-4,8,8.9,9.5,9.8,10,9.4,6.7,2.8,-1.2,-4}, W2={0,-9.3,-16,-15.5,-14.2,-12.5,-10.7,-8.8,-6.5,-4,-1.7,0}, l01={-63,29,101,103,104,104,105,98,64,7,-45,-78}, l02={37,70,17,16,14,13,13,15,19,21,8,-9}, l03={-44,11,-43,-43,-44,-44,-44,-41,-32,-6,-17,-3}, l04={148,106,94,94,95,95,95,98,107,113,131,139}, l05={30,28,-1,-3,-6,-6,-6,-7,-7,12,4,6}, l06={-22,-20,-25,-25,-24,-24,-23,-19,-10,2,9,12}, l07={-3,-3,0,0,1,1,1,0,0,0,0,0}, l11={-62,57,132,132,132,132,132,133,145,163,182,195}, l12={43,36,-2,-1,-3,-9,-12,-10,8,20,28,34}, l13={-27,-25,-57,-55,-55,-57,-59,-50,-27,11,45,70}, l14={135,90,80,81,81,81,83,86,97,106,112,119}, l15={85,183,256,254,253,253,250,246,220,189,157,136}, l16={-18,-37,-22,-19,-18,-20,-16,-18,5,14,24,33}, l17={-25,-3,-10,-10,-11,-12,-13,-12,-10,-5,-3,-2}, l21={195,143,103,102,100,100,100,102,136,151,185,195}, l22={67,42,25,24,23,22,21,19,29,33,39,44}, l23={32,-7,-22,-24,-26,-26,-26,-24,-17,-9,3,25}, l24={148,122,92,91,92,93,95,99,102,127,141,148}, l25={14,1,1,1,1,1,0,1,1,0,0,4}, l26={0,2,-5,-5,-5,-5,-5,-5,1,1,2,2}, r01={-42,-54,-64,-65,-64,-64,-65,-64,-65,-66,-65,-65}, r02={-9,-4,5,8,7,7,8,4,-3,-11,-25,-31}, r03={-4,-4,-4,-6,-5,-7,-8,-6,-1,5,13,17}, r04={57,72,83,84,84,85,85,86,89,91,94,96}, r05={10,-3,-13,-14,-15,-17,-16,-17,-14,-9,-4,-2}, r06={0,1,0,1,-1,0,0,1,3,6,9,10}, r11={14,-2,-8,-9,-9,-10,-10,-9,-9,-11,-11,-12}, r12={-70,-54,-46,-43,-42,-39,-39,-38,-42,-45,-51,-51}, r13={-2,6,8,8,8,8,8,8,9,12,13,14}, r14={7,35,49,45,43,40,38,37,44,55,66,72}, r15={246,234,228,225,222,219,219,219,217,215,217,216}, r16={-42,-44,-28,-28,-31,-33,-34,-34,-34,-35,-34,-34}, r17={-57,-48,-47,-44,-41,-37,-35,-35,-40,-47,-54,-59}, y={0.1,0.04,0,0,0,0,0,0,0,0,0,0} } },
	vaultstep = { frames = 13, n = 7, loop = false, full = true, tr = { LA1={-34,-34,-34,-28.8,-15.4,-7.1,-0.7,4}, LH1={-24,-22.2,-19.1,2,44.1,59.8,68.3,74}, LH3={0,-6.5,-15.6,-30.1,-46.4,-42.7,-23,-6}, LK1={-14,-26.3,-43.4,-70.7,-101,-103.5,-101.6,-100}, N1={12,19,25.6,25.2,22.9,19.8,15.5,12}, N2={6,7,8,6,1.1,-1.3,-2.9,-4}, R1={-14,-19,-23.7,-23.6,-22.5,-20.5,-16.9,-14}, R2={8,10,11.9,8.4,-0.2,-4,-6.4,-8}, RA1={0,5,9.7,9.3,6.9,3.2,-3,-8}, RH1={40,74.1,106.2,102.9,87.4,69.8,47.6,30}, RH3={0,1,1.9,2,2,1.8,0.8,0}, RK1={-88,-82.6,-74.5,-56.9,-32.4,-23.6,-19.1,-16}, W1={-8,-13,-17.7,-17.2,-14.8,-12.5,-9.9,-8}, W2={-14,-17,-19.9,-13.9,0.9,7.4,11.3,14}, l01={-54,-33,8,-16,-38,-44,-46,-47}, l02={29,34,43,27,-6,-6,4,12}, l03={-26,7,9,13,-8,-7,-7,-7}, l04={140,135,127,126,107,90,75,63}, l05={13,17,25,14,7,4,-1,-4}, l06={-7,-1,-3,0,4,4,3,0}, l07={-1,0,0,0,0,0,0,0}, l11={-45,-18,8,1,-31,-32,-9,7}, l12={13,26,42,30,0,-5,-33,-58}, l13={-18,11,23,11,-10,-6,-2,0}, l14={134,124,122,110,92,66,32,26}, l15={4,18,12,30,78,140,186,230}, l16={-22,-26,-31,-17,29,25,-3,-41}, l17={-12,-22,-35,-48,-70,-53,-58,-70}, l21={-54,-39,-3,-20,-69,-63,-57,-45}, l22={8,17,40,36,25,16,18,2}, l23={43,56,42,41,45,19,4,-3}, l24={121,127,121,115,93,82,67,61}, l25={3,3,8,4,8,3,4,0}, l26={-4,-1,-3,-3,-5,-1,-1,-1}, r01={-47,-29,-13,-20,-38,-49,-58,-64}, r02={-4,8,13,-1,-18,-16,-4,3}, r03={-3,-3,-3,-1,4,2,-8,-14}, r04={62,29,2,15,47,71,93,109}, r05={-5,0,3,5,6,9,14,17}, r06={2,0,0,3,1,0,0,-3}, r11={16,14,14,18,15,10,-7,-22}, r12={-70,-70,-70,-70,-70,-61,-29,-9}, r13={0,-1,-2,0,6,6,-1,-6}, r14={6,11,12,5,14,21,37,59}, r15={251,255,256,255,248,231,190,153}, r16={-41,-42,-45,-45,-44,-41,-19,-8}, r17={-68,-65,-63,-60,-55,-48,-36,-32}, y={0.1,0,-0.1,-0.09,-0.06,-0.02,0.05,0.1} } },
]=], [=[
-- tools/animlab/moveplan.luau: do not edit. ModuleScript in ReplicatedStorage, read by Locomotion.
-- One list per angle (degrees), n + 1 samples from the first frame to the last; a plain number never moves.
return {
	roll = { frames = 26, n = 13, loop = false, full = true, tr = { LA1={-11.8,32.2,33.6,-19.6,-25.2,-25.9,-22.6,-10.7,1.7,13.4,6.2,0.8,21.2,12.8}, LA3={-1.9,-0.5,0,0,0,0,0,0,0,0,-0.3,-0.1,-1,0.7}, LH1={61.8,97.4,91.3,75.2,82.9,102,103.8,103.1,103.1,103.8,110.2,111.1,75.5,35.1}, LH2={4.7,-1.7,-3.1,-0.2,0,0,0,0,0,0,0.2,-0.3,0.8,3.9}, LH3={-1.8,-0.9,-1.1,-3.5,-5.4,-6.9,-7,-7,-6.9,-6.2,-3.2,0.4,-0.5,-1.4}, LK1={-35.8,-116.8,-118.8,-86.5,-98.2,-128.8,-132,-132,-129.6,-118.7,-103.4,-88.9,-76.8,-33.5}, N1={12,13.5,6.2,-30.5,-36.3,-37.9,-37,-32.5,-21.9,-0.1,17.9,25.8,20.1,14}, R1={-14,-32.1,-59.6,-98.4,-136,-173.6,-211.6,-249.4,-283,-314.1,-359.4,-383.8,-379.1,-374}, R3={0,2.3,5.6,9.5,11.1,11.9,10.9,7.3,4.5,2.4,0.7,0,0,0}, RA1={19.5,39,30.3,-25.7,-29.4,-27,-22.7,-14.3,-1.1,18.3,34.4,40.6,21.2,0}, RA3={-0.3,0.2,-0.3,0,0,0,0,0,0,0,0,0,0,0}, RH1={59.8,59.6,46.9,34.8,52.6,93.2,99.1,99.9,98.9,93.6,80,61.7,48.1,38}, RH2={0.1,-2,-2.3,-0.2,0,0,0,0,0,0,0,0,0,0}, RH3={0,-1.2,-1.8,3.2,5.5,6.9,7,7,6.9,6.2,3,0.3,1.1,2}, RK1={-76.8,-111,-93.3,-41.9,-66.7,-128.9,-136.9,-137.7,-138.8,-139.9,-137.4,-128.5,-100,-72}, W1={-10,-19.7,-31.5,-43.3,-43,-40.6,-39.3,-38.4,-37.5,-36.4,-31.1,-22.5,-15.4,-10}, l01={-46,-25,16,25,16,-21,-24,-38,-45,-60,-77,-80,-67,-49}, l02={13,32,43,45,46,56,54,45,41,39,32,11,18,10}, l03={-15,19,15,21,27,50,51,61,66,72,15,-37,-27,-12}, l04={115,130,125,109,93,73,73,93,95,84,113,141,126,108}, l05={8,16,21,18,10,5,3,2,-2,-3,-1,-2,-1,-7}, l06={-2,-1,-4,-1,-5,-5,-8,-4,-4,-3,-7,-17,-4,1}, l11={-40,-2,15,25,17,4,4,4,7,13,-36,-80,-68,-48}, l12={11,34,47,52,46,30,27,27,21,4,-6,-29,1,11}, l13={-14,10,20,29,24,4,0,0,-4,-3,3,17,-5,-12}, l14={106,109,118,98,96,100,101,99,98,60,96,132,121,107}, l15={31,50,55,71,72,47,41,42,33,47,34,-4,-6,-8}, l16={0,-17,-1,20,37,45,45,45,45,12,-2,-26,-13,5}, l17={-69,-55,-49,-53,-60,-70,-70,-70,-70,-70,-50,-27,-22,-14}, l21={-71,-31,-13,-24,-18,-45,-47,-48,-48,-42,-60,-80,-80,-80}, l22={40,17,4,18,23,23,24,26,24,34,12,-6,10,28}, l23={34,57,70,53,58,85,85,85,84,47,43,52,47,42}, l24={94,124,132,118,113,94,95,93,95,81,98,105,105,105}, l25={9,4,0,15,-3,11,10,9,4,1,1,8,6,4}, l26={-1,-4,-7,2,-5,2,2,2,0,0,0,-5,-3,-2}, r01={-46,-26,-11,25,13,-25,-36,-39,-45,-59,-77,-80,-69,-52}, r02={13,22,27,42,46,48,47,48,47,46,21,-11,7,10}, r03={-15,5,28,19,28,46,55,58,64,73,30,-14,-18,-14}, r04={115,134,135,110,97,90,90,90,89,85,106,128,118,106}, r05={8,3,10,16,11,1,2,3,0,-4,1,5,3,-4}, r06={-2,0,-1,-1,-4,-5,-4,-2,-3,-4,-5,-11,-2,0}, r11={-41,-11,15,26,23,11,9,6,10,11,-34,-80,-67,-52}, r12={13,25,39,51,42,29,24,26,21,2,-14,-23,-6,8}, r13={-14,6,11,27,17,5,0,0,-2,-12,-3,11,-4,-15}, r14={107,112,116,98,90,85,89,93,88,83,100,119,114,106}, r15={35,65,59,70,63,60,47,53,39,20,10,11,0,-8}, r16={5,2,-5,18,25,45,45,45,45,32,1,-15,-8,2}, r17={-68,-62,-57,-56,-59,-64,-66,-70,-70,-70,-56,-30,-20,-14}, y={0.29,0.66,0.55,-0.62,-1.18,-0.7,0.47,1.34,1.5,1.29,0.91,0.78,0.43,0.07} } },
	backflip = { frames = 28, n = 14, loop = false, full = true, tr = { LA1={41.2,32.2,4.4,-31.9,-31.5,-26.5,-26,-26,-23.8,-13,3.6,29,40.5,31,11.2}, LA3={0.5,0.3,-0.3,0,0,0,0,0,0,0,0.2,1.5,2.5,2.2,1.6}, LH1={9.8,55.7,64.6,2.1,29.7,95.7,108.2,111.6,103.4,72.2,62.8,61.2,74.1,94.2,59.9}, LH2={1.8,-0.6,0,0,0,0,0,0,0,0,-0.1,-0.7,-0.9,-2.1,-0.3}, LH3={-1,0.8,-0.1,-2.5,-4.5,-5.9,-6,-6,-5.9,-5.4,-4.4,-2.8,-3.2,-1.6,-2.1}, LK1={-55.2,-96.6,-90.1,-18.7,-47.3,-115.9,-127.2,-129.7,-116.6,-69.1,-61.8,-83.7,-101.7,-104.9,-64.6}, N1={4,6.1,9.3,13.8,12.4,7.7,0.5,-8.7,-7.4,3.3,10.9,16.2,22.7,24.6,10}, R1={4,8.7,18.2,41.7,77.1,123.7,167.6,210.8,251.6,290.1,319.4,341.9,341.3,339.4,354}, RA1={42.8,35.4,8.3,-31.7,-31.5,-26.5,-26,-26,-23.9,-13.2,4.5,33.4,45,44.2,21.8}, RA3={-0.8,0.1,0.3,0,0,0,0,0,0,0,-0.3,-1.8,-2.8,-2.5,-2.2}, RH1={5.6,52.7,62.7,-3.6,23.1,89,104.2,109.4,104,79.9,63.7,53.5,64.2,85,55.6}, RH2={-1.8,0.1,0,0,0,0,0,0,0,0,0.1,0.7,1.1,2.6,2.5}, RH3={1,-0.3,0.1,2.5,4.5,5.9,6,6,5.9,5.4,4.5,2.9,3.1,1,0.6}, RK1={-52.5,-97.6,-92.7,-15.2,-41.5,-108.5,-125.1,-131.3,-119.7,-76.1,-68.7,-85,-101.4,-108.1,-70.8}, W1={-10,-18.4,-17.8,13.9,4.3,-21.6,-30.9,-35.5,-33.6,-24.7,-21.2,-20.1,-22.7,-24.6,-10}, l01={-69,-56,-17,101,74,-2,-26,-44,-23,-10,-10,-46,-72,-80,-47}, l02={12,8,9,15,20,43,52,53,48,19,-18,-70,-58,-27,15}, l03={-16,15,23,-23,-20,24,49,67,48,16,11,34,20,13,-8}, l04={96,130,139,101,92,88,77,79,81,111,129,144,148,143,107}, l05={-14,-12,-10,-11,-10,-9,-2,3,0,-6,-6,2,3,2,-10}, l06={0,3,3,-11,-10,-9,-7,-3,-5,3,4,8,1,-5,1}, l07={0,0,0,1,1,0,0,0,0,0,0,0,0,0,0}, l11={-65,-31,12,103,77,14,7,13,10,16,9,-35,-63,-76,-42}, l12={-11,2,17,15,15,25,23,20,18,1,-24,-62,-60,-33,9}, l13={-1,-12,-7,-25,-23,-2,-4,-2,-7,-14,-5,44,45,8,-10}, l14={90,129,140,98,92,87,97,91,101,118,135,146,148,148,107}, l15={-28,-24,-33,-35,-14,35,34,28,12,-60,-79,-80,-66,-26,-20}, l16={-20,-4,-7,-27,-7,37,45,45,28,1,-1,15,5,-9,3}, l17={-48,-64,-70,-47,-53,-70,-70,-70,-70,-69,-65,-49,-45,-26,-20}, l21={-67,-53,-7,99,68,-2,-6,-10,-8,-17,-22,-40,-46,-49,-80}, l22={27,15,7,12,16,50,46,44,39,19,-14,-59,-60,-45,23}, l23={-15,15,18,-21,-15,44,43,45,46,44,34,40,43,46,46}, l24={75,116,134,100,84,61,69,78,80,102,121,132,133,123,106}, l25={6,5,0,3,0,5,0,-1,3,2,0,0,0,0,3}, l26={-1,-1,-1,-1,-1,-5,0,-3,-6,-1,0,1,1,-4,-2}, r01={-69,-56,-17,101,76,0,-32,-33,-16,-8,-10,-47,-73,-80,-48}, r02={12,8,9,16,19,41,47,55,48,19,-18,-70,-58,-20,7}, r03={-16,15,23,-23,-20,22,49,57,42,14,9,31,17,-6,-12}, r04={96,130,139,101,91,87,88,75,79,111,129,142,145,142,107}, r05={-14,-12,-9,-10,-11,-8,-4,4,-2,-7,-6,3,2,0,-11}, r06={0,3,3,-11,-11,-9,-6,-6,-6,3,5,10,5,-4,-1}, r07={0,0,0,1,1,1,0,0,0,0,0,0,0,0,0}, r11={-65,-31,12,103,78,14,11,14,9,16,8,-37,-62,-80,-47}, r12={-11,2,18,15,14,24,21,20,20,2,-22,-58,-57,-24,6}, r13={-1,-12,-7,-25,-24,-4,-4,-1,-5,-13,-5,40,30,-3,-15}, r14={90,129,141,98,91,90,88,88,99,118,135,145,148,146,112}, r15={-28,-24,-32,-35,-15,31,41,33,23,-60,-78,-80,-64,-21,-30}, r16={-20,-6,-4,-27,-7,41,45,45,36,2,3,28,8,0,4}, r17={-48,-64,-70,-47,-53,-70,-69,-70,-70,-69,-66,-50,-35,-27,-13}, y={0.26,0.6,0.68,-0.34,-1.24,-1.98,-2.25,-2.38,-2.3,-1.82,-1.05,0.18,0.59,0.73,0.35} } },
	slide = { frames = 30, n = 15, loop = false, full = true, tr = { LA1={-16.8,33.9,42.6,-10.1,-41.5,-45.6,-46,-46,-44.4,-33.7,-18.2,13.4,42.7,38.8,17.9,0}, LA3={-0.4,-2.4,-17.3,-5.9,0,0,0,0,0,0,0,0.3,0.6,0.5,0.2,0}, LH1={39.6,33.5,-1.3,39.3,63,65.7,64.4,59.1,59.8,68.9,73.9,67,55.6,46.3,37,30}, LH2={-0.6,4,0.3,0.1,0,0,0,0,0,0,0,1.4,3,2.7,1.2,0}, LH3={1.5,-2.1,19.4,-2.8,-17,-19.4,-20.8,-21.8,-20.6,-13.3,-7.8,-5.9,-4.6,-3.5,-2.6,-2}, LK1={-3.6,-77.4,-110.7,-131.4,-141.4,-145.3,-146.5,-146.9,-146.6,-144.1,-141.9,-140.9,-139.8,-128.9,-97.1,-70}, N1={12,5.3,-4.1,-17.2,-28.3,-36.5,-38.9,-39.9,-36.7,-18.1,-0.8,11.4,19.4,18.9,15.2,12}, N2={0,1.9,4.7,9.9,12,12,12,12,11.9,11.1,9.8,5.2,0.4,0,0,0}, N3={0,-1.8,-4.8,-11.6,-16.9,-19.7,-20,-20,-19.4,-15.9,-11.6,-5.5,-0.4,0,0,0}, R1={-14,2.4,21.6,41,54.4,61.5,68.3,74.9,71.7,47.1,22.1,0.4,-14.9,-15.7,-14.8,-14}, R2={0,-5.2,-11.1,-16.4,-21.1,-24.8,-27.6,-29.7,-29.3,-24.9,-19.5,-13.2,-7.2,-3.9,-1.6,0}, R3={0,1.8,4.8,10.8,17.7,25,29.1,31.6,31,24.7,17.3,8,0.6,0,0,0}, RA1={6,12.5,15.8,11.4,3.5,-11.6,-12.8,-8.9,-10,-20.3,-26,-22.4,-15.3,-0.9,18.5,14}, RA3={0,0,0,0,0,0,0,0,-0.1,-0.8,-1.2,-1.2,-1,-2.3,0,-0.3}, RH1={42,62.8,72.7,44.5,30.1,30.9,29.8,25.9,29.4,54.7,79.8,100.6,115.1,102.1,72.7,43.4}, RH2={0,0,0,0,0,0,0,0,-1.4,-8.3,-12.1,-7.9,-2.3,2.3,0.6,0.1}, RH3={0,1.1,2.1,2.6,3.1,3.7,4.6,5.8,2.9,-12.7,-21.3,-15.8,-7.9,-7.4,-1.6,0}, RK1={-62,-40.1,-21.8,-12.2,-8.7,-8.1,-8.6,-11.7,-20.5,-46.8,-68.2,-80.2,-87.5,-88.5,-82,-50.8}, W1={-8,-11.9,-14,-14,-13.6,-8.9,-8.2,-9.2,-12.3,-21.3,-26,-24.9,-22.8,-19.1,-13,-8}, W2={0,3.3,6.5,8.5,10.6,13.1,15.4,17.6,16.8,10.3,5.9,5,4.3,3,1.3,0}, W3={0,0,0.1,1.9,4.8,8.6,11.9,14.6,14.9,14.6,13.9,7.6,0.6,0,0,0}, l01={-54,-68,-61,-47,-36,-74,-80,-78,-67,-32,-19,-43,-73,-71,-60,-50}, l02={9,-40,-70,-29,-21,-21,-17,-12,-23,-9,-8,-6,0,5,10,14}, l03={-18,26,34,13,4,1,-6,-12,0,-2,0,-4,-11,-13,-12,-11}, l04={115,117,117,40,2,47,51,40,27,3,3,55,120,122,114,107}, l05={10,-7,-24,-10,-4,-17,-20,-18,-15,-4,-1,3,3,2,-2,-6}, l06={-4,11,15,9,8,10,10,9,10,4,10,5,-4,-3,0,2}, l07={0,0,-2,-1,0,-1,-1,-1,-1,0,0,0,0,0,0,0}, l11={-26,-57,-72,-47,-1,35,40,40,40,23,7,-3,-27,-22,-18,-14}, l12={22,19,9,-45,-67,-70,-69,-69,-67,-69,-66,-47,-19,-9,9,20}, l13={-4,-5,-4,7,29,65,79,85,80,33,6,3,1,-4,-3,-3}, l14={69,74,74,42,2,2,4,2,2,2,2,23,84,82,64,47}, l15={148,160,165,96,43,9,5,7,8,18,40,119,151,156,157,158}, l16={-3,12,25,44,44,38,45,17,16,28,45,18,-19,-17,-11,-3}, l17={-12,-13,-19,-51,-69,-51,-48,-48,-49,-66,-69,-64,-40,-39,-23,-13}, l21={-79,-79,-80,-63,-61,-80,-80,-80,-80,-69,-56,-48,-60,-60,-74,-80}, l22={35,3,-7,-6,-8,-13,-20,-26,-31,-17,-9,-30,-23,-20,16,30}, l23={30,30,19,4,-2,11,20,22,24,8,3,16,26,27,30,34}, l24={102,94,86,44,39,68,69,66,64,60,54,75,101,102,97,103}, l25={6,5,0,0,-2,-11,-16,-18,-15,-2,0,-1,2,3,8,4}, l26={-3,-3,0,0,0,-4,-8,-8,-6,-1,0,-2,-3,-5,-3,-2}, l27={0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0}, r01={-54,-46,-32,7,30,37,35,26,21,18,12,-32,-78,-78,-65,-55}, r02={-2,2,5,7,7,11,13,18,17,9,2,4,12,10,8,9}, r03={-9,15,27,13,6,7,4,3,2,7,10,1,-20,-21,-16,-14}, r04={84,109,120,56,13,3,3,4,7,28,58,100,135,133,117,104}, r05={3,-7,-12,-5,1,1,0,1,1,3,3,4,4,4,-1,-4}, r06={-4,2,5,4,4,6,6,1,3,2,-2,-5,-10,-9,-4,1}, r11={2,10,17,23,24,23,22,20,20,21,15,-6,-44,-40,-25,-15}, r12={-10,-15,-22,-41,-53,-50,-48,-49,-54,-65,-70,-43,-26,-17,-2,5}, r13={2,16,25,18,9,4,2,1,-3,-10,-14,2,10,8,1,-6}, r14={3,3,3,2,2,2,3,3,2,4,19,36,86,84,51,31}, r15={195,200,198,101,45,29,29,29,17,-31,-38,95,194,206,206,207}, r16={-40,-40,-38,13,35,26,26,27,15,-24,-27,-4,-8,3,3,10}, r17={-28,-44,-55,-66,-68,-66,-65,-63,-65,-69,-70,-48,-18,-21,-20,-21}, y={0.05,0.31,0.63,0.69,0.9,1,1,0.86,0.82,0.91,0.73,0.74,0.82,0.75,0.43,0.1} } },
	charge = { frames = 20, n = 10, loop = false, full = true, tr = { LA1={18,11.6,0,45,6.8,-7,4.8,-12,28.9,40.2,32.5}, LA3={0.9,0.1,0.7,-0.5,-6.2,0,-6.8,3.6,2.7,2.2,0.1}, LH1={68.7,75.8,104,63.8,-9.6,18.8,94.3,100.9,97.5,82.8,45.4}, LH2={1.6,0.4,-19.4,13.5,5.4,0,-6,-30,-13,2.8,6.5}, LH3={-11.5,-2.6,-34.2,-29.1,8,-2.9,-15.8,-60,-57.5,-35.9,-7.9}, LK1={-72.1,-94.6,-91,-104.9,-60.2,-82.3,-85.3,-80.3,-111.4,-107.4,-67.4}, N1={10,22.8,25.7,26,26,26,25.8,24,21.4,16.4,10}, N2={20,45.5,51.5,49.8,46.5,49.6,58.4,62,51.8,36.6,22}, R1={-14,-28.3,-33.4,-34,-34,-34.9,-35.2,-30,-22.9,-15.8,-10}, R2={-18,-41.3,-49.2,-48,-43.3,-45.6,-54.4,-58,-49.2,-34.9,-20}, RA1={24.2,-1.4,-7.6,-1.9,-9.3,-33,-35.5,-16,28.3,42,21}, RA3={0.5,3.7,-0.5,0,-1.8,-5.1,10.1,0,-7.5,-8.4,-7.1}, RH1={55.2,37.2,5.6,35,73.9,68,68.2,-6,61.4,40.3,-22.9}, RH2={8.1,16.9,5.3,0,-0.8,-1.5,-25.6,0,21.6,30,5.6}, RH3={-11.4,-11.4,-4.1,2,-21.9,-40,-30.9,6,-14.8,-8.9,13.5}, RK1={-80.2,-47,-78.8,-92.7,-46.6,-3,-55.9,-54,-112.6,-96.6,-10.8}, W1={-8,-13.6,-12.5,-12,-12,-12,-12.4,-14,-14,-12.4,-8}, W2={-8,-14.9,-19.4,-18.7,-18,-20.3,-24.9,-26,-19.2,-12.5,-8}, l01={-9,-9,-14,-9,-9,-9,-9,-4,-10,-8,-8}, l02={66,66,67,65,66,66,65,61,65,65,65}, l03={20,20,28,20,20,20,21,22,22,18,18}, l04={90,90,90,90,90,90,90,86,90,90,90}, l05={17,17,18,17,17,17,17,21,18,18,18}, l06={0,0,-2,-1,0,0,0,0,-1,-1,-1}, l11={-4,-5,-10,-11,-6,-9,-6,-6,-6,-10,-10}, l12={63,67,67,67,64,66,65,63,64,67,67}, l13={20,27,28,24,27,25,25,28,25,24,23}, l14={88,82,88,93,91,91,87,86,89,90,89}, l15={9,16,5,4,-16,1,10,4,-10,4,14}, l16={-6,-10,-12,1,-22,-2,2,-8,-22,-12,0}, l17={-19,-26,-37,-31,-33,-28,-24,-44,-41,-45,-32}, l21={-47,-53,-49,-43,-43,-32,-40,-38,-40,-42,-42}, l22={65,67,68,70,65,67,68,67,70,70,70}, l23={79,85,76,65,80,67,74,64,62,63,63}, l24={95,83,93,96,91,90,81,90,95,96,96}, l25={0,7,0,0,5,2,3,1,1,0,0}, l26={0,0,1,1,0,0,-1,0,0,0,0}, r01={-77,-76,-77,-76,-77,-77,-77,-77,-77,-69,-48}, r02={1,6,8,9,7,8,9,9,9,13,31}, r03={-12,-13,-14,-15,-14,-15,-15,-15,-15,-10,2}, r04={108,107,107,107,107,107,107,107,107,106,103}, r05={-16,-19,-19,-20,-20,-20,-19,-19,-19,-20,-16}, r06={4,2,2,3,3,3,3,3,3,3,1}, r07={0,0,0,-1,0,0,0,0,0,0,0}, r11={-42,-56,-61,-62,-60,-59,-60,-62,-62,-65,-58}, r12={27,18,15,14,7,4,14,26,16,20,45}, r13={-14,-13,-12,-12,-9,-8,-11,-16,-14,0,8}, r14={50,92,102,103,102,103,104,104,102,101,93}, r15={182,246,260,260,260,260,260,260,260,206,13}, r16={16,2,-3,-6,0,2,-2,-5,-2,-8,-7}, r17={-27,-67,-64,-63,-60,-56,-57,-67,-70,-69,-51}, y={0.33,0.11,0.39,0.45,0.29,0.38,0.18,0.66,0.68,0.64,0.26} } },
	sidehop = { frames = 26, n = 13, loop = false, full = false, tr = { N1={0,0,0,0,0,0,0,0,0,0.3,1.8,1.1,0,0}, R1={-8,-12.2,-13.8,-11.4,-10,-10,-10,-10.4,-12.6,-15.1,-17.6,-16.9,-12.1,-4}, R3={-4,-12.3,-15.9,-15.2,-13.8,-10.2,-4.7,1,7.6,11,12.8,11,5.7,2}, W1={-6,-7.4,-7.9,-6.7,-6,-6.5,-7.5,-8.4,-9.3,-10.9,-13.6,-12.8,-8.7,-4}, W3={2,4.1,5,5,5,4.3,2.8,0.8,-2.6,-4.7,-5.9,-5,-2.3,0}, lf1={-0.2,-1.1,-1.51,-1.54,-1.55,-1.24,-0.83,-0.75,-0.75,-0.74,-0.67,-0.62,-0.74,-1}, lf2={0.05,0.05,0.06,0.22,0.36,0.41,0.45,0.45,0.42,0.39,0.36,0.32,0.3,0.3}, lf3={0,0,0.02,0.22,0.47,0.71,0.92,0.92,0.72,0.52,0.3,0.09,0,0}, lf4={0,26.8,41.2,44.1,45,42.3,37.4,32.8,27.9,22.9,17.7,7,0,0}, rf1={0.7,1.21,1.55,1.68,1.76,1.8,1.83,1.88,1.94,1.89,1.46,1.19,0.76,0.5}, rf2={0,-0.16,-0.27,-0.33,-0.35,-0.31,-0.24,-0.16,-0.08,-0.03,0,0,0,0}, rf3={0,0.23,0.46,0.67,0.75,0.7,0.6,0.49,0.36,0.21,0.03,0,0,0}, y={0.35,0.49,0.52,0.18,-0.05,-0.08,-0.1,-0.06,0.19,0.48,0.81,0.79,0.57,0.25} } },
	blink = { frames = 18, n = 9, loop = false, full = false, tr = { N1={0,2.3,11.6,17.5,12,12,10.8,7.3,3.6,0}, N2={0,21.2,21.4,-7.5,-17.1,-14.6,-11.5,-7.5,-3.5,0}, R1={-4,-7.4,-21,-15.3,7.4,1,-2.9,-5.7,-4.4,0}, R2={0,-13.1,-14.2,3.9,13.6,12.3,10.3,7.2,3.6,0}, W1={-4,-10,-12.8,-17.8,-21.2,-18.6,-15,-9.9,-4.7,0}, W2={0,-14.7,-10.6,8.5,9.6,8.3,6,2.8,1.1,0}, lf1={-0.5,-0.5,-0.48,-0.47,-0.5,-0.5,-0.5,-0.5,-0.5,-0.5}, lf2={-0.25,-0.25,-0.26,-0.81,-1.33,-1.27,-1.13,-0.89,-0.65,-0.45}, lf3={0,0,0.13,0.19,0,0,0,0,0,0}, lf4={0,0,0,-6.3,-9.4,-0.5,0,0,0,0}, rf1={0.5,0.5,0.5,0.57,0.65,0.65,0.63,0.57,0.53,0.5}, rf2={0.25,0.25,0.53,0.94,0.82,0.81,0.7,0.51,0.38,0.3}, rf4={0,0,19.4,47.7,40,38.6,30.3,15.6,8.6,5}, y={0.2,0.69,0.69,0.7,0.94,0.91,0.77,0.49,0.27,0.1} } },
	wallrun = { frames = 28, n = 14, loop = true, full = true, tr = { LA1={-12,-3.4,1.7,4.6,7.1,9.3,8.4,6,4.4,-21.3,-35.4,-34.2,-27.9,-20.3,-12}, LA3={0,0,1.7,4.6,8.8,14.2,17.6,20,20,20,16.2,9.4,5,1.1,0}, LH1={56,78.9,90.9,95.6,91.4,78.2,61.9,44,11.3,-22.6,-32.3,-22.1,2.9,31.4,56}, LH3={-4,-4,-1.9,1.7,6.9,13.8,18,21,21,21,16.3,7.7,2.2,-2.6,-4}, LK1={-113.3,-106.7,-92,-72,-53.2,-35.6,-26.8,-22,-25.3,-15.9,-33.9,-77.3,-98.2,-113.4,-113.3}, N1=18, N2={1,0.1,-2.4,-6,-10,-13.6,-16.1,-17,-16.1,-13.6,-10,-6,-2.4,0.1,1}, N3=-16, R1={-21.4,-22.9,-22.3,-19.9,-17.6,-17.1,-18.8,-21.4,-22.9,-22.3,-19.9,-17.6,-17.1,-18.8,-21.4}, R2={1,-0.3,-3.9,-9.1,-14.9,-20.1,-23.7,-25,-23.7,-20.1,-14.9,-9.1,-3.9,-0.3,1}, R3={36,35.6,34.5,32.9,31.1,29.5,28.4,28,28.4,29.5,31.1,32.9,34.5,35.6,36}, RA1={6,4.4,-21.3,-35.4,-34.2,-27.9,-20.3,-12,-3.4,1.7,4.6,7.1,9.3,8.4,6}, RA3={20,20,20,16.2,9.4,5,1.1,0,0,1.7,4.6,8.8,14.2,17.6,20}, RH1={44,11.3,-22.6,-32.3,-22.1,2.9,31.4,56,78.9,90.9,95.6,91.4,78.2,61.9,44}, RH3={-12,-12,-12,-9.2,-4,-0.7,2.1,3,3,1.7,-0.4,-3.6,-7.7,-10.2,-12}, RK1={-22,-25.3,-15.9,-33.9,-77.3,-98.2,-113.4,-113.3,-106.7,-92,-72,-53.2,-35.6,-26.8,-22}, W1={-9.4,-10.9,-10.3,-7.9,-5.6,-5.1,-6.8,-9.4,-10.9,-10.3,-7.9,-5.6,-5.1,-6.8,-9.4}, W2={-7,-4.8,1.3,10.1,19.9,28.7,34.8,37,34.8,28.7,19.9,10.1,1.3,-4.8,-7}, W3={-15,-14.6,-13.5,-11.9,-10.1,-8.5,-7.4,-7,-7.4,-8.5,-10.1,-11.9,-13.5,-14.6,-15}, l01={175,188,195,195,187,195,195,195,195,193,182,180,180,177,173}, l02={-18,-11,-22,-14,24,15,3,-12,-23,-19,9,38,53,46,-19}, l03={-23,-45,-13,0,85,85,85,85,85,85,85,85,85,85,-22}, l04={147,127,123,141,126,113,100,85,77,88,120,142,147,148,148}, l05={21,28,45,11,-38,-42,-40,-39,-42,-53,-47,-39,-31,-33,16}, l06={-1,-4,17,21,0,6,15,19,17,5,0,-8,-19,-34,-1}, l07={0,-1,4,1,0,-1,-4,-4,-4,-1,0,2,3,6,0}, l11={186,194,193,195,195,-20,-23,-27,-37,-40,-56,-66,-67,-75,-80}, l12={-9,-19,-20,-9,6,-5,6,16,16,24,26,27,25,12,-17}, l13={71,62,70,85,85,13,8,2,-1,-9,-9,-14,-11,-15,-8}, l14={134,130,120,113,112,31,13,2,10,4,44,84,93,111,127}, l15={174,177,182,189,199,204,219,253,249,240,213,167,158,147,151}, l16={-1,-20,5,20,42,4,20,17,19,29,16,19,11,19,27}, l17={-19,-38,-23,-7,-4,-47,-42,-64,-64,-68,-70,-39,-36,-49,-62}, l21={170,172,182,195,195,195,195,195,195,195,195,195,195,180,171}, l22={-14,-13,-16,-6,9,17,8,-4,-14,-11,1,5,4,0,-12}, l23={-10,-8,2,9,37,70,84,85,84,78,55,25,12,7,-4}, l24={148,139,133,136,131,114,97,85,78,88,115,139,148,148,148}, l25={0,0,0,0,0,0,0,0,0,0,0,0,1,3,0}, l26={-2,0,0,0,1,2,2,1,1,1,1,1,-1,-2,-2}, r01={-10,-15,-26,-39,-50,-55,-55,-57,-55,-52,-56,-34,-19,-11,-10}, r02={-34,-39,-42,-40,-38,-51,-67,-70,-70,-70,-51,-33,-27,-29,-35}, r03={-2,5,13,17,18,17,24,26,28,26,33,8,-1,-3,-2}, r04={107,112,113,112,108,111,110,107,102,111,111,106,100,101,107}, r05={2,2,6,12,17,18,22,34,43,29,21,13,9,6,3}, r06={6,6,9,10,14,10,11,29,35,23,16,10,9,8,6}, r07={0,0,0,1,1,1,1,5,7,4,2,1,0,0,0}, r11={12,8,12,-19,-27,-32,-34,-40,-42,-40,-29,-22,-22,-24,-22}, r12={-70,-70,-70,70,70,70,70,70,70,70,69,70,70,70,70}, r13={2,8,-1,-22,-26,-27,-30,-36,-38,-34,-26,-21,-25,-25,-25}, r14={2,2,2,8,22,31,32,44,49,46,28,15,12,15,10}, r15={-80,-72,-79,-21,-36,-50,-47,-60,-69,-68,-41,-21,-15,-19,-24}, r16={-45,-45,-45,37,45,45,45,45,45,45,40,33,38,39,40}, r17={-70,-70,-70,70,70,70,64,51,47,51,65,70,70,70,70}, y={0.09,0.17,0.14,0.02,-0.1,-0.12,-0.04,0.09,0.17,0.14,0.02,-0.1,-0.12,-0.04,0.09} } },
	climb = { frames = 22, n = 11, loop = true, full = true, tr = { LA1={12,37.6,45,45,44.5,44.1,45,45,40.2,25.4,26,13.5}, LA3={-2.2,-1.9,-2.3,-2.9,-3.1,-2.9,-2.3,-2.2,-1.8,-0.1,-0.8,-2.2}, LH1={50.5,64.8,75.5,100.4,125.2,129.5,118.8,95.8,75.2,51.3,50.1,50.3}, LH2={-3.4,-2.7,-0.5,2.5,3.6,2.8,2.7,2.6,2.3,2,-0.1,-2.8}, LH3={1.6,3.2,3.9,2.8,-2.5,-4.6,-3.6,-0.5,0.8,0.9,0.9,1.2}, LK1={-59.1,-87.8,-107.3,-122.7,-129.3,-122.6,-109.5,-91.1,-66.3,-30.2,-39.2,-59.1}, N1=24, N2={4,3.4,1.7,-0.6,-2.6,-3.8,-3.8,-2.6,-0.6,1.7,3.4,4}, R1=-4, R2={5,4.2,2.1,-0.7,-3.3,-4.8,-4.8,-3.3,-0.7,2.1,4.2,5}, R3={4,3.4,1.7,-0.6,-2.6,-3.8,-3.8,-2.6,-0.6,1.7,3.4,4}, RA1={43.5,45,44.6,33.8,24.9,20.6,24.9,43.5,45,45,43.5,45}, RA3={2.2,2.2,2.2,1.1,0.2,1.6,2,2,2.7,3.1,3.1,2.5}, RH1={127.5,106.5,85.2,63.6,50.1,50.2,56.6,69.2,86.6,116.3,130.1,127.4}, RH2={-1.9,-2.8,-2.4,-2.1,-1.3,1.7,2.8,1.8,-1.2,-3.6,-3.2,-2.5}, RH3={3.6,1.9,-0.3,-0.9,-0.9,-1,-2.2,-3.7,-3.7,0.2,4.3,4.8}, RK1={-115.8,-101.2,-79.3,-49.6,-30.7,-48.1,-73.8,-98.3,-115.3,-129.2,-126.9,-116.1}, W1=-6, W2={-10,-8.5,-4.2,1.4,6.6,9.5,9.5,6.6,1.4,-4.2,-8.5,-10}, W3={-5,-4.2,-2.1,0.7,3.3,4.8,4.8,3.3,0.7,-2.1,-4.2,-5}, l01={97,84,53,35,7,2,-10,-5,1,9,85,97}, l02={14,13,21,50,47,47,50,50,50,38,28,22}, l03={-36,-35,-24,12,13,8,12,6,12,85,-20,-26}, l04={89,100,111,114,115,111,118,118,125,144,104,89}, l05={-9,-12,3,-8,4,9,16,34,30,-10,-7,-9}, l06={2,6,0,7,6,5,0,-7,-5,1,-5,1}, l07={0,-1,0,0,0,0,0,-1,-1,0,0,0}, l11={-48,-42,-26,-5,8,5,10,7,8,-20,-46,-53}, l12={-6,-1,14,31,32,40,31,30,23,10,10,9}, l13={-6,-7,-4,0,2,5,3,1,-1,-4,-9,-12}, l14={90,83,58,23,6,11,9,10,2,50,83,91}, l15={151,152,161,175,176,173,171,173,183,165,156,154}, l16={-17,-13,-12,0,29,40,40,31,0,-10,-13,-12}, l17={-29,-27,-11,4,0,5,-4,-1,-3,-13,-17,-21}, l21={96,80,67,62,60,58,63,-19,-13,8,9,11}, l22={15,12,12,14,13,11,16,28,45,20,20,26}, l23={-31,-33,-28,-25,-23,-29,-26,55,48,70,72,76}, l24={87,99,99,92,72,71,62,115,122,146,144,138}, l25={0,1,1,1,0,-4,-4,3,8,3,2,1}, l26={-1,-1,-2,-2,-2,2,-3,-1,-3,0,2,3}, r01={0,-8,-2,10,25,94,93,68,21,10,5,1}, r02={48,49,50,52,27,27,21,20,51,49,46,47}, r03={8,6,8,23,60,-27,-29,-26,27,18,9,7}, r04={112,113,122,126,136,94,94,105,120,119,110,112}, r05={14,33,33,18,-8,-10,-12,1,1,1,5,14}, r06={2,-6,-8,-7,5,-3,6,0,7,6,7,2}, r07={0,-1,-1,-1,0,0,0,0,0,0,0,0}, r11={12,9,9,3,-35,-50,-50,-37,-18,-2,0,6}, r12={29,33,23,16,8,9,8,13,29,40,45,40}, r13={2,3,0,-2,-5,-10,-11,-9,-3,2,5,5}, r14={8,7,6,11,70,88,89,74,42,15,15,12}, r15={169,174,177,180,159,155,154,157,170,178,176,173}, r16={39,40,17,-8,-13,-13,-11,-7,-3,16,42,40}, r17={-6,-1,-5,-8,-17,-19,-21,-15,3,11,11,4}, y={0.05,0.02,-0.03,-0.05,-0.01,0.04,0.04,-0.01,-0.05,-0.03,0.02,0.05} } },
	kick = { frames = 26, n = 13, loop = false, full = true, tr = { LA1={-1,0.9,-2.6,-11,-15.9,-19.4,-21.7,-21.7,-19.9,-17,-14,-10.7,-6.9,-4}, LA3={-22.8,-25.2,-18,-3.1,0,0,0,0,0,0,0,0,0,0}, LH1={90.2,64,73.4,95.5,99,93,86.1,82.9,81.5,80.2,78,69.9,56.5,46}, LH2={28.8,28,19.3,3.3,0,0,0,0,0,0,0,0,0,0}, LH3={36.9,39.9,26.7,-1.3,-9.2,-11,-11.9,-11.8,-10.4,-8.5,-7,-6.2,-5.5,-5}, LK1={-74.9,-53.9,-67.6,-97.8,-101.8,-89.1,-76.2,-74.2,-75.6,-77.2,-78,-68.7,-49.4,-34}, N1={14,15.9,12.8,5.8,3.4,2.5,2.1,2.3,4.3,6.8,8,8,8,8}, N2={14,15.9,14.5,11.1,9.5,8.9,8.4,7.5,6.5,5.3,4,2.6,1.1,0}, N3={-16,-19.4,-24.2,-29.1,-29.2,-24.4,-18.3,-14.3,-11.1,-8.3,-6,-4,-2.3,-1}, R1={-20,-23.8,-21.3,-15.6,-13.5,-12.8,-12.3,-11.7,-11.1,-10.6,-10,-9.3,-8.6,-8}, R2={-14,-12.4,-2.4,14.6,18,18,18,17.6,15.1,11.4,8,5.1,2.2,0}, R3={38,45,50.8,55.2,54.6,45.5,34.2,26.9,21.1,16.2,12,8.4,5.3,3}, RA1={45,45,19.4,-33.2,-43.9,-43.4,-42.5,-40.9,-36.2,-30.4,-26,-23.5,-21.5,-20}, RA3={14.4,2.7,0.8,0.1,0,0,0,0,0,0,0,0,0,0}, RH1={68.7,51,24.8,-4.4,-20,-30.6,-37.1,-34,-9.8,19.6,34,29.8,21,14}, RH2={15.6,4.3,1.5,0.2,0,0,0,0,0,0,0,0,0,0}, RH3={-2.8,20.8,30.1,35.2,35.3,30.5,24.4,20,16.2,12.7,10,8,6.2,5}, RK1={-121.6,-95.3,-54.3,-10.9,-5.1,-18.5,-36.4,-51.2,-67.7,-81.9,-88,-84.2,-76.3,-70}, W1={-20,-25.7,-15.3,7,12.6,13.5,13.9,12.8,5.4,-3.6,-8,-7.6,-6.7,-6}, W2={-6,-7.9,1.8,21.9,25.4,21.4,16.2,12.1,7.9,4.2,2,1.1,0.5,0}, W3={-12,-13.7,-15.7,-17.7,-17.7,-15.8,-13.1,-11,-8.9,-6.8,-5,-3.5,-2,-1}, l01={-80,-74,-31,53,64,51,33,14,-19,-42,-52,-58,-63,-66}, l02={-34,-46,-28,-16,-11,-24,-41,-41,-33,-21,-13,-10,-10,-10}, l03={-10,-3,4,-4,-3,-7,-15,-15,0,1,-2,-4,-3,-3}, l04={50,46,63,111,128,134,137,140,142,146,148,145,137,132}, l05={22,25,17,-2,-6,-7,-7,-7,5,15,18,11,4,-2}, l06={13,13,18,12,14,15,14,14,17,11,5,6,8,9}, l07={2,2,1,0,-1,-1,-1,-1,1,1,0,0,0,0}, l11={-39,-45,-30,0,2,-1,-11,-21,-38,-55,-63,-60,-55,-49}, l12={-70,-62,-39,-18,-17,-23,-32,-32,-17,2,12,11,12,11}, l13={23,14,33,76,84,74,61,48,35,21,9,2,-5,-12}, l14={19,24,43,93,109,109,111,116,124,134,138,130,117,107}, l15={258,260,218,135,118,120,122,122,120,117,116,120,125,128}, l16={-40,-41,-15,28,41,37,37,36,29,21,16,20,29,37}, l17={-42,-46,-32,-17,-12,-18,-22,-22,-19,-16,-14,-15,-18,-23}, l21={-49,-52,-50,-53,-53,-19,5,6,-7,-25,-41,-36,-58,-65}, l22={10,13,14,11,7,-12,-32,-34,-29,-25,-25,-25,-18,-22}, l23={51,38,33,40,45,17,11,7,3,3,12,12,43,42}, l24={108,117,118,118,117,125,134,140,145,148,148,135,112,108}, l25={3,1,1,0,2,0,0,0,0,1,0,-1,6,3}, l26={-2,0,0,0,1,1,1,1,1,0,-1,-4,-4,-2}, r01={-2,-2,2,10,13,13,12,11,-19,-42,-44,-56,-53,-53}, r02={1,10,-19,-64,-70,-70,-68,-67,-61,-59,-63,-49,-33,-21}, r03={2,-1,-2,-2,-5,-11,-15,-15,24,40,32,32,16,6}, r04={4,4,49,123,143,143,142,139,123,107,100,103,111,118}, r05={1,2,-5,-10,-14,-16,-17,-17,-7,0,0,1,-2,-4}, r06={3,4,5,14,23,18,14,13,19,16,8,12,9,7}, r07={0,0,0,-1,-2,-1,-1,-1,-1,0,0,0,0,0}, r11={-28,-26,-32,-49,-54,-50,-45,-44,-50,-62,-68,-65,-59,-55}, r12={56,53,44,49,47,57,50,54,49,40,42,38,39,40}, r13={-18,-14,-23,-53,-60,-59,-47,-48,-36,-18,-12,-6,-6,-5}, r14={10,14,16,37,39,30,6,4,17,47,69,77,85,90}, r15={260,260,260,260,260,259,258,260,246,219,199,183,168,158}, r16={39,40,41,45,45,45,42,39,35,34,33,34,36,36}, r17={22,30,42,57,58,54,46,39,29,18,14,12,10,10}, y={0.4,0.45,0.26,-0.12,-0.2,-0.18,-0.16,-0.14,-0.11,-0.08,-0.05,-0.03,-0.01,0} } },
	kickback = { frames = 18, n = 9, loop = false, full = true, tr = { LA1={45,-2.1,-36,-34.8,-32.1,-28.9,-24.5,-19,-13.8,-10}, LA3={-4.4,-1.8,0,0,0,0,0,0,0,0}, LH1={24.4,9,-2,7.8,24.2,30.6,31.9,32.8,33.5,34}, LH2={1.6,0.7,0,0,0,0,0,0,0,0}, LH3={6.9,1.1,-3,-3,-3,-3,-3.4,-4,-4.6,-5}, LK1={-125.9,-60.8,-14,-30,-56.1,-63.8,-60.7,-55.4,-49.9,-46}, N1={26,29.5,32,31.6,30.8,29.4,25.6,19.9,14.1,10}, R1={-16,-39.3,-56,-53.5,-48,-42.1,-34.6,-26.1,-18,-12}, RA1={45,-2.1,-36,-36,-36,-35.7,-31.2,-23.6,-15.7,-10}, RA3={2.5,1.1,0,0,0,0,0,0,0,0}, RH1={29.7,4.3,-14,-12.4,-8.8,-4.5,2.1,10.3,18.2,24}, RH2={-2.5,-1.1,0,0,0,0,0,0,0,0}, RH3={-1.6,1.1,3,3,3,3,3.4,4,4.6,5}, RK1={-116.1,-52,-6,-13.2,-26.8,-36.3,-43.1,-49.1,-54.1,-58}, W1={-26,-2.7,14,13.7,12.8,11.4,7.9,2.9,-2.3,-6}, l01={-35,29,72,59,35,12,-24,-45,-56,-64}, l02={-21,-9,3,-4,-31,-39,-34,-26,-20,-20}, l03={2,-4,-9,-10,-21,-21,1,6,5,6}, l04={31,80,123,138,146,146,139,135,130,125}, l05={9,0,-5,-2,4,7,18,11,3,-1}, l06={-2,-1,0,4,7,9,20,18,13,8}, l07={0,0,0,0,0,0,2,1,0,0}, l11={12,61,113,142,167,178,186,191,191,195}, l12={-67,-24,-8,-3,30,39,39,39,39,38}, l13={13,17,-5,-22,6,25,41,56,77,85}, l14={6,52,95,129,145,148,141,132,114,110}, l15={256,216,180,198,197,200,192,177,161,149}, l16={-44,-38,-39,-15,-8,5,15,29,32,41}, l17={-44,-42,-33,-22,-8,3,7,9,12,10}, l21={-40,22,68,56,29,9,-10,-32,-54,-62}, l22={-15,-3,2,-3,-20,-30,-28,-25,-18,-18}, l23={0,-1,-7,-4,-1,-5,-4,12,40,33}, l24={39,83,122,138,148,148,143,130,108,102}, l25={0,0,0,0,1,2,0,0,4,3}, l26={0,0,0,0,1,1,1,0,-2,-2}, r01={-35,17,68,105,141,142,102,44,-14,-63}, r02={-21,-14,0,10,20,24,13,5,-8,-18}, r03={2,-5,-7,-17,-24,-20,-19,-9,-9,5}, r04={31,82,126,139,146,148,145,136,130,125}, r05={9,1,-5,-3,-5,-3,0,-1,-4,-2}, r06={-2,2,5,5,2,3,6,6,5,9}, r11={12,66,110,90,77,56,34,5,-9,-28}, r12={-67,-20,-5,-10,-20,-26,-34,-32,-31,-28}, r13={13,19,4,13,31,33,18,13,3,3}, r14={6,53,93,132,144,147,146,142,135,132}, r15={256,221,184,208,199,205,220,242,249,260}, r16={-44,-36,-28,-26,-16,-9,-7,1,3,-1}, r17={-44,-42,-28,-53,-65,-70,-63,-44,-24,-19}, y={0.4,0.11,-0.1,-0.1,-0.1,-0.1,-0.08,-0.05,-0.02,0} } },
	airdash = { frames = 21, n = 11, loop = false, full = true, tr = { LA1={-10,-26.3,-38,-38,-38,-38,-38,-37.3,-33.8,-28.7,-23.6,-20}, LH1={56,26,1.9,-3,-6.5,-8.8,-9.9,-9.4,-6.7,-2.8,1.2,4}, LH3={-3,-3,-3,-3,-3,-3,-3,-3,-3.2,-3.5,-3.8,-4}, LK1={-96,-55.8,-23.9,-18.1,-14,-11.3,-10.1,-10.8,-14.7,-20.3,-26,-30}, N1={16,30,40,40,40,40,40,39,33.9,26.6,19.2,14}, N2={0,8.2,14,13.5,12.1,10.4,8.6,7,5.1,3.1,1.3,0}, N3={0,3.5,6,4.6,1.6,-1.7,-3.8,-3.8,-3.1,-1.9,-0.8,0}, R1={-18,-45.9,-66,-65.8,-65.1,-64,-62.6,-59.4,-50.1,-37.4,-24.9,-16}, R3={0,-9.3,-16,-12.5,-4.6,3.9,9.4,9.7,8.1,5.9,3.6,2}, RA1={-10,-26.3,-38,-38,-38,-38,-38,-36.9,-31.4,-23.5,-15.6,-10}, RH1={40,9.8,-12,-11.4,-9.9,-7.8,-5.1,-1.3,6,15,23.7,30}, RH3={3,3,3,3,3,3,3,3,3.2,3.5,3.8,4}, RK1={-84,-39.8,-8,-9.1,-12,-15.9,-20.3,-25.3,-32.5,-40.7,-48.3,-54}, W1={-20,-4,8,8.9,9.5,9.8,10,9.4,6.7,2.8,-1.2,-4}, W2={0,-9.3,-16,-15.5,-14.2,-12.5,-10.7,-8.8,-6.5,-4,-1.7,0}, l01={-63,29,101,103,104,104,105,98,64,7,-45,-78}, l02={37,70,17,16,14,13,13,15,19,21,8,-9}, l03={-44,11,-43,-43,-44,-44,-44,-41,-32,-6,-17,-3}, l04={148,106,94,94,95,95,95,98,107,113,131,139}, l05={30,28,-1,-3,-6,-6,-6,-7,-7,12,4,6}, l06={-22,-20,-25,-25,-24,-24,-23,-19,-10,2,9,12}, l07={-3,-3,0,0,1,1,1,0,0,0,0,0}, l11={-62,57,132,132,132,132,132,133,145,163,182,195}, l12={43,36,-2,-1,-3,-9,-12,-10,8,20,28,34}, l13={-27,-25,-57,-55,-55,-57,-59,-50,-27,11,45,70}, l14={135,90,80,81,81,81,83,86,97,106,112,119}, l15={85,183,256,254,253,253,250,246,220,189,157,136}, l16={-18,-37,-22,-19,-18,-20,-16,-18,5,14,24,33}, l17={-25,-3,-10,-10,-11,-12,-13,-12,-10,-5,-3,-2}, l21={195,143,103,102,100,100,100,102,136,151,185,195}, l22={67,42,25,24,23,22,21,19,29,33,39,44}, l23={32,-7,-22,-24,-26,-26,-26,-24,-17,-9,3,25}, l24={148,122,92,91,92,93,95,99,102,127,141,148}, l25={14,1,1,1,1,1,0,1,1,0,0,4}, l26={0,2,-5,-5,-5,-5,-5,-5,1,1,2,2}, r01={-42,-54,-64,-65,-64,-64,-65,-64,-65,-66,-65,-65}, r02={-9,-4,5,8,7,7,8,4,-3,-11,-25,-31}, r03={-4,-4,-4,-6,-5,-7,-8,-6,-1,5,13,17}, r04={57,72,83,84,84,85,85,86,89,91,94,96}, r05={10,-3,-13,-14,-15,-17,-16,-17,-14,-9,-4,-2}, r06={0,1,0,1,-1,0,0,1,3,6,9,10}, r11={14,-2,-8,-9,-9,-10,-10,-9,-9,-11,-11,-12}, r12={-70,-54,-46,-43,-42,-39,-39,-38,-42,-45,-51,-51}, r13={-2,6,8,8,8,8,8,8,9,12,13,14}, r14={7,35,49,45,43,40,38,37,44,55,66,72}, r15={246,234,228,225,222,219,219,219,217,215,217,216}, r16={-42,-44,-28,-28,-31,-33,-34,-34,-34,-35,-34,-34}, r17={-57,-48,-47,-44,-41,-37,-35,-35,-40,-47,-54,-59}, y={0.1,0.04,0,0,0,0,0,0,0,0,0,0} } },
	vaultstep = { frames = 13, n = 7, loop = false, full = true, tr = { LA1={-34,-34,-34,-28.8,-15.4,-7.1,-0.7,4}, LH1={-24,-22.2,-19.1,2,44.1,59.8,68.3,74}, LH3={0,-6.5,-15.6,-30.1,-46.4,-42.7,-23,-6}, LK1={-14,-26.3,-43.4,-70.7,-101,-103.5,-101.6,-100}, N1={12,19,25.6,25.2,22.9,19.8,15.5,12}, N2={6,7,8,6,1.1,-1.3,-2.9,-4}, R1={-14,-19,-23.7,-23.6,-22.5,-20.5,-16.9,-14}, R2={8,10,11.9,8.4,-0.2,-4,-6.4,-8}, RA1={0,5,9.7,9.3,6.9,3.2,-3,-8}, RH1={40,74.1,106.2,102.9,87.4,69.8,47.6,30}, RH3={0,1,1.9,2,2,1.8,0.8,0}, RK1={-88,-82.6,-74.5,-56.9,-32.4,-23.6,-19.1,-16}, W1={-8,-13,-17.7,-17.2,-14.8,-12.5,-9.9,-8}, W2={-14,-17,-19.9,-13.9,0.9,7.4,11.3,14}, l01={-54,-33,8,-16,-38,-44,-46,-47}, l02={29,34,43,27,-6,-6,4,12}, l03={-26,7,9,13,-8,-7,-7,-7}, l04={140,135,127,126,107,90,75,63}, l05={13,17,25,14,7,4,-1,-4}, l06={-7,-1,-3,0,4,4,3,0}, l07={-1,0,0,0,0,0,0,0}, l11={-45,-18,8,1,-31,-32,-9,7}, l12={13,26,42,30,0,-5,-33,-58}, l13={-18,11,23,11,-10,-6,-2,0}, l14={134,124,122,110,92,66,32,26}, l15={4,18,12,30,78,140,186,230}, l16={-22,-26,-31,-17,29,25,-3,-41}, l17={-12,-22,-35,-48,-70,-53,-58,-70}, l21={-54,-39,-3,-20,-69,-63,-57,-45}, l22={8,17,40,36,25,16,18,2}, l23={43,56,42,41,45,19,4,-3}, l24={121,127,121,115,93,82,67,61}, l25={3,3,8,4,8,3,4,0}, l26={-4,-1,-3,-3,-5,-1,-1,-1}, r01={-47,-29,-13,-20,-38,-49,-58,-64}, r02={-4,8,13,-1,-18,-16,-4,3}, r03={-3,-3,-3,-1,4,2,-8,-14}, r04={62,29,2,15,47,71,93,109}, r05={-5,0,3,5,6,9,14,17}, r06={2,0,0,3,1,0,0,-3}, r11={16,14,14,18,15,10,-7,-22}, r12={-70,-70,-70,-70,-70,-61,-29,-9}, r13={0,-1,-2,0,6,6,-1,-6}, r14={6,11,12,5,14,21,37,59}, r15={251,255,256,255,248,231,190,153}, r16={-41,-42,-45,-45,-44,-41,-19,-8}, r17={-68,-65,-63,-60,-55,-48,-36,-32}, y={0.1,0,-0.1,-0.09,-0.06,-0.02,0.05,0.1} } },
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.AnimConfig', hunks = { { [=[
	ReactionTime = 0.215, -- (proposed) visual reaction time of a ready player
	MaxRewind = 0.200, -- lag compensation never rewinds a target further than this
	InterpDelay = 0.030, -- (proposed) what clients add on top of ping when drawing others
	DefenderGrace = 0.150, -- a block, parry or dash is back-dated by the defender's ping, up to this
	GraceJitter = 0.035, -- (proposed) a hit waits this much longer than the defender's ping for their answer, so an input that arrives a frame or two late still counts
	History = 0.5, -- seconds of positions kept per fighter
]=], [=[
	ReactionTime = 0.215, -- (proposed) visual reaction time of a ready player
	MaxRewind = 0.200, -- lag compensation never rewinds a target further than this
	InterpDelay = 0.030, -- (proposed) what clients add on top of ping when drawing others
	BodyDelay = 0.150, -- (measured Dec 24: 0.15 to 0.17) how late a running player's own body arrives on the server, whatever their ping
	LeadMax = 4, -- (proposed) studs an attack out of a run is moved ahead for that at most
	DropMax = 6, -- (proposed) studs an attack out of a jump is moved down for the same delay at most
	LeadSpeed = 4, -- (proposed) studs/s the body must still be coming forward for it
	DefenderGrace = 0.150, -- a block, parry or dash is back-dated by the defender's ping, up to this
	GraceJitter = 0.035, -- (proposed) a hit waits this much longer than the defender's ping for their answer, so an input that arrives a frame or two late still counts
	History = 0.5, -- seconds of positions kept per fighter
]=] }, { [=[
	SkillCooldown = 6, -- (proposed) seconds between uses of a weapon skill
	AttackMove = 0.4, -- (proposed) share of walk speed you keep while an attack plays (full again once it can be cancelled)
}

---------------------------------------------------------------------------
-- HUES. The Elysium Game design system's Sunless palette: an effect's hue says
]=], [=[
	SkillCooldown = 6, -- (proposed) seconds between uses of a weapon skill
	AttackMove = 0.4, -- (proposed) share of walk speed you keep while an attack plays (full again once it can be cancelled)
}

---------------------------------------------------------------------------
-- STEP. Where the step of an attack (and a push) ends before another body.
---------------------------------------------------------------------------
C.Step = {
	Gap = 3, -- (proposed) studs between the middles of the two: an arm's length
	GapOf = { -- what only wounds closer up: a move's id, or what it strikes with (Movesets `src`)
		Shoulder = 1.8, Body = 1.8, Head = 1.9, LKnee = 1.8, RKnee = 1.8, LElbow = 2.2, RElbow = 2,
		Dagger3 = 2.5, DaggerKick = 2.8, Silat3 = 2.4, SilatKick = 3.2, SilatSprint = 2.7, Kali3 = 2.8, KaliRedonda = 2.6, Spear2 = 1.8,
		Brawl2 = 2.8, Muay3 = 3.2, Fist1 = 3.2, Fist2 = 2.9, Fist3 = 2.5, FistHeavy = 2.8,
		-- the sole or the knuckles touch the body here, instead of going into it (tools/animlab/reach.luau)
		MuaySprint = 3.4, FistSprint = 3.3, BrawlSprint = 2.4, SwordShove = 3.4, FistShove = 3.5, BrawlOverhand = 3.3, MuayTeep = 2.8,
		FistAir = 3.3, BrawlAir = 3.2, MuayAir = 2.4,
	},
	RunOut = { Speed = 14, Frames = 15 }, -- (proposed) studs/s a running attack still has as the blow ends, and the frames in which it fades
	Beside = 1.5, -- a body whose middle lies further beside the way than this doesn't stop it
	Height = 4, -- nor does one this far above or below
	Chest = 0.85, -- (proposed) the share of a GapOf that is the other's chest and the striker's sole or knuckles; the rest grows and shrinks with the striker
}
-- Where a move's step ends, for a striker of this size (`body` of Kinematics.rigOf, 1 = human): short legs step in closer, or a dwarf's kick would fall short.
function C.stepGap(move, body)
	local gap = move and (C.Step.GapOf[move.id] or C.Step.GapOf[move.src])
	if not gap then return C.Step.Gap end
	return C.Step.Chest + (gap - C.Step.Chest) * (body or 1)
end

---------------------------------------------------------------------------
-- HUES. The Elysium Game design system's Sunless palette: an effect's hue says
]=] }, { [=[
	FxRange = 150, -- studs from the camera beyond which no combat effect is spawned (proposed)
	AnimRange = 260, -- studs beyond which other characters are not posed at all (proposed)
	HitStop = { light = 3, heavy = 6, finisher = 6, sprint = 4, air = 5, skill = 6, block = 2, parry = 8 }, -- frames (proposed)
	CameraKick = { light = 0, heavy = 0.45, finisher = 0.4, sprint = 0, air = 0.35, skill = 0.5 }, -- studs; one small kick on a heavy hit, nothing else moves the camera
	CameraKickTime = 0.16,
	ParrySlow = { scale = 0.35, time = 0.22 }, -- the parried attacker plays at this speed for this long (proposed)
]=], [=[
	FxRange = 150, -- studs from the camera beyond which no combat effect is spawned (proposed)
	AnimRange = 260, -- studs beyond which other characters are not posed at all (proposed)
	HitStop = { light = 3, heavy = 6, finisher = 6, sprint = 4, air = 5, skill = 6, block = 2, parry = 8 }, -- frames (proposed)
	HitStopIn = 0.3, HitStopAhead = 1.5, -- frames past the touch in which a hit-stop shows the weapon; the most a clip skips ahead for that
	HitStopWait = 0.45, HitStopRepay = 0.2, -- your own blow stops by itself: seconds the server may take to confirm it; the share of a clip's speed by which a stop too long or too short is made up for (proposed)
	CameraKick = { light = 0, heavy = 0.45, finisher = 0.4, sprint = 0, air = 0.35, skill = 0.5 }, -- studs; one small kick on a heavy hit, nothing else moves the camera
	CameraKickTime = 0.16,
	ParrySlow = { scale = 0.35, time = 0.22 }, -- the parried attacker plays at this speed for this long (proposed)
]=] }, { [=[
	-- The hips: sink and bob in studs (bob > 0 rises over the standing leg, < 0 drops
	-- into it), sway in studs over the standing foot, roll and twist in degrees.
	Gaits = {
		walk = { speed = 8, cadence = 2.25, duty = 0.55, lift = 0.26, toe = 34, strike = 14, sink = 0.17, bob = 0.06, sway = 0.13, roll = 4.5, twist = 7, lean = 3, arm = 24, elbow = 16 },
		jog = { speed = 14, cadence = 2.7, duty = 0.42, lift = 0.55, toe = 44, strike = 6, sink = 0.24, bob = -0.08, sway = 0.08, roll = 4, twist = 9, lean = 8, arm = 36, elbow = 62 },
		run = { speed = 19, cadence = 2.95, duty = 0.34, lift = 0.78, toe = 52, strike = 2, sink = 0.26, bob = -0.13, sway = 0.05, roll = 4, twist = 11, lean = 12, arm = 50, elbow = 82 },
		sprint = { speed = 26, cadence = 3.3, duty = 0.28, lift = 0.92, toe = 58, strike = -6, sink = 0.28, bob = -0.15, sway = 0.03, roll = 4, twist = 13, lean = 19, arm = 66, elbow = 94 },
	},
	MaxContact = 2.35, -- studs a planted foot may pass under the body: the legs reach no further
	FootFront = 0.45, -- share of that in front of the hips at landing
	Backpedal = { stride = 0.72, lean = -4, arm = 0.45 }, -- multipliers on the gait when moving backwards
	Strafe = { stride = 0.5, open = 38 }, -- sideways steps: shorter, with the hips opened this far toward the way you go
	TurnLean = 13, -- most degrees the body leans into a curve
	ArmLag = 0.4, -- radians the arms trail the legs, the forearms twice that
	Idle = { feet = { R = { 0.52, 0.08 }, L = { -0.5, -0.14 } }, sink = 0.05, sway = 0.15, every = { 7, 13 } }, -- every = seconds between small idle gestures
	Ready = { bounce = 0.05, rate = 1.05 }, -- in guard: a light bounce on the knees
	StartFrames = 12, StopFrames = 14, TurnFrames = 16, -- one-shot transitions
	StartAccel = 55, StopDecel = 60, -- studs/s^2 that trigger them
	TurnDot = -0.5, TurnMinSpeed = 9, -- a move direction flipped past this at this speed is the 180 turn
	Jump = { crouch = 4 }, -- frames of take-off crouch
	LandSoft = 18, LandHard = 42, -- fall speeds (studs/s) for the soft and the hard landing
	LandSoftFrames = 12, LandHardFrames = 26,
	HeadStable = 0.6, -- share of the body's lean and twist the neck takes back out
	-- build flavour: subtle multipliers by the character's Build attribute
	Flavour = {
		STR = { cadence = 0.93, bob = 1.3, lean = 1.15, arm = 0.85, stance = 4, chest = -2 },
]=], [=[
	-- The hips: sink and bob in studs (bob > 0 rises over the standing leg, < 0 drops
	-- into it), sway in studs over the standing foot, roll and twist in degrees.
	Gaits = {
		walk = { speed = 8, cadence = 1.95, duty = 0.56, lift = 0.24, toe = 36, strike = 16, sink = 0.13, bob = 0.06, sway = 0.12, roll = 4, twist = 8, lean = 3, arm = 26, elbow = 16 },
		jog = { speed = 14, cadence = 2.3, duty = 0.37, lift = 0.62, toe = 48, strike = 5, sink = 0.14, bob = -0.1, sway = 0.07, roll = 4, twist = 10, lean = 7, arm = 36, elbow = 60 },
		run = { speed = 19, cadence = 2.4, duty = 0.29, lift = 0.92, toe = 56, strike = 2, sink = 0.15, bob = -0.15, sway = 0.045, roll = 4, twist = 12, lean = 12, arm = 46, elbow = 70 },
		sprint = { speed = 26, cadence = 2.6, duty = 0.24, lift = 1.2, toe = 62, strike = -4, sink = 0.17, bob = -0.17, sway = 0.03, roll = 3.5, twist = 15, lean = 23, arm = 56, elbow = 76 },
	},
	MaxContact = 2.35, -- studs a planted foot may pass under the body: the legs reach no further
	FootFront = 0.45, -- share of that in front of the hips at landing
	Backpedal = { stride = 0.72, lean = -4, arm = 0.45 }, -- multipliers on the gait when moving backwards
	Strafe = { stride = 0.5, open = 38 }, -- sideways steps: shorter, with the hips opened this far toward the way you go
	ArmBack = 22, -- degrees a run holds the elbows behind the ribs: the hands stay under the chest
	ArmLag = 0.4, -- radians the arms trail the legs, the forearms twice that
	Idle = { feet = { R = { 0.52, 0.08 }, L = { -0.5, -0.14 } }, sink = 0.05, sway = 0.15, every = { 7, 13 } }, -- every = seconds between small idle gestures
	Ready = { bounce = 0.05, rate = 1.05 }, -- in guard: a light bounce on the knees
	Jump = { speed = 50, run = 9 }, -- studs/s a plain jump leaves and lands with; from this pace it is a leap off one leg
	LandHard = 64, LandWorst = 105, LandHardFrames = 26, -- fall speeds (studs/s) where a landing starts to hurt and hurts most: a plain jump (50) only bends the knees
	FeetRange = 70, -- studs from the camera within which feet look for slopes and steps and raise dust
	-- Feet that keep their spot in the world (Footwork)
	Feet = {
		GoSpeed = 1.2, StopSpeed = 4.5, Least = 7, -- studs/s: from here a stride begins; slowing below this the feet close to a stand; the slowest pace of the steps
		Settle = 5, -- how surely a foot is back on the stride's path when its swing ends
		Slack = 0.85, -- studs a standing foot may fall behind the stride before it slips along
		StepTime = 0.2, StepLift = 0.1, StepLiftFar = 0.16, -- a step on the spot: seconds, height, extra height of a wide one
		Off = 0.42, OffTurn = 0.7, OffBoth = 1.15, -- studs or radians off its place that make a foot step; from OffBoth on it does not wait for the other
		Apart = 0.26, -- studs each foot keeps to its own side while the body turns on the spot
		StepTurn = 3.6, -- radians one step on the spot turns at most: a half turn is one step of each foot
		Tidy = 0.12, TidyTurn = 0.2, TidyAfter = 0.22, -- smaller gaps are closed after this many seconds
		GroundUp = 1.05, GroundDown = 0.6, PitchMost = 32, -- how far feet follow steps (body studs) and slopes (degrees)
		Turn = 30, -- degrees a planted foot may point away from the hips
	},
	-- Where the weight goes. Springs: rate (radians/s), damp (1 = no overshoot), kick per stud/s of change
	Weight = {
		LeanRate = 13, LeanDamp = 0.55, LeanKick = 17, LeanMost = 21, LeanSide = 19, -- degrees toward the push
		Brace = 0.36, -- studs the hips drop into a hard push: a sharp turn, a stop, a start
		ShiftRate = 12, ShiftDamp = 0.55, ShiftKick = 0.24, ShiftMost = 0.32, -- studs the hips trail
		DipRate = 12.5, DipDamp = 0.6, DipKick = 0.38, DipMoving = 0.2, DipMost = 100, DipDeep = 1.15, -- knees under a landing
		HipRate = 17, ChestRate = 25, AimRate = 45, TurnDamp = 0.8, HipMost = 1.75, TwistMost = 0.8, -- turning: head, chest, then hips
		JoltMost = 14, AirGrip = 0.12, -- a bigger change of speed in one frame is no push of the legs
		StairRate = 12, StairMost = 0.9,
	},
	Skid = { speed = 17, brake = 90 }, -- slowing this hard from this pace scrapes the ground
	Breath = { after = 3, calm = 7 }, -- seconds of sprinting until it is heard in the chest, seconds to calm down
	MoveArms = 42, -- how closely the arms follow a finished dash or parkour move (per second)
	HeadStable = 0.6, -- share of the body's lean and twist the neck takes back out
	-- heavy armour: multipliers at full load; From, Full = the worn Armour (attribute GearArmor) where it begins to tell and tells most
	Load = { From = 20, Full = 40, cadence = 0.96, bob = 1.55, lean = 0.68, arm = 0.8, sway = 1.7, land = 1.45 },
	-- build flavour: subtle multipliers by the character's Build attribute
	Flavour = {
		STR = { cadence = 0.93, bob = 1.3, lean = 1.15, arm = 0.85, stance = 4, chest = -2 },
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Kinematics', hunks = { { [=[
}

-- The grip sits in the palm; the weapon's +Y (blade) points forward out of the fist.
K.GRIP = CFrame.new(0, -0.25, 0) * CFrame.Angles(-math.pi / 2, 0, 0)

local ID = CFrame.identity
local ZERO = { 0, 0, 0 }
]=], [=[
}

-- The grip sits in the palm; the weapon's +Y (blade) points forward out of the fist.
-- A two-handed shaft lies under both palms (deeper it runs through the left forearm); a one-handed grip sits inside the fist.
K.GRIP = CFrame.new(0, -0.25, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
K.FIST = CFrame.new(0, -0.14, 0) * CFrame.Angles(-math.pi / 2, 0, 0)

-- Where a weapon (WeaponData entry) is held in the hand. Every weapon in a hand is placed with this, on the server and here.
function K.held(wdef)
	return if wdef and not wdef.LeftHand then K.FIST else K.GRIP
end

-- Where the model is shown: a one-handed grip runs through the middle of the fist, not along its palm, and a hilt with a guard is pushed out of the fist until the guard lies against its front, else a fist
-- (in a gauntlet even more) swallows it. Looks only: what wounds, and how far it reaches, is K.held. depth: the hand's size
-- from back to front.
K.GUARD = { Sword = 0.27, Sabre = 0.24, Rapier = 0.14, Gladius = 0.2, Dagger = 0.2, WillowBlade = 0.2 } -- by model: the guard's underside, studs above the grip
K.GLOVE = 0.08 -- (proposed) how far the thickest gauntlets stand out in front of the hand
K.SEAT = CFrame.new(0, 0.13, 0) -- from the palm, where K.FIST wounds from, up into the middle of the hand
function K.shown(wdef, depth)
	if not wdef or wdef.LeftHand then return K.held(wdef) end
	local guard = K.GUARD[wdef.Model]
	return K.SEAT * K.held(wdef) * CFrame.new(0, if guard then math.max(0, depth / 2 + K.GLOVE - guard) else 0, 0)
end

local ID = CFrame.identity
local ZERO = { 0, 0, 0 }
]=] }, { [=[
function K.stockRig(scale)
	scale = scale or 1
	if scale == 1 and stock then return stock end
	local rig = { scale = scale, joints = {} }
	for key, v in pairs(STOCK) do
		rig.joints[key] = { p0 = CFrame.new(v[1] * scale), fix = CFrame.new(-v[2] * scale) }
	end
]=], [=[
function K.stockRig(scale)
	scale = scale or 1
	if scale == 1 and stock then return stock end
	local rig = { scale = scale, body = scale, joints = {} }
	for key, v in pairs(STOCK) do
		rig.joints[key] = { p0 = CFrame.new(v[1] * scale), fix = CFrame.new(-v[2] * scale) }
	end
]=] }, { [=[
			if not rig.joints[key] then rig.joints[key] = j end
		end
	end
	rigs[char] = rig
	return rig
end
]=], [=[
			if not rig.joints[key] then rig.joints[key] = j end
		end
	end
	local leg = rig.joints.RK.p0.Position.Magnitude + rig.joints.RA.p0.Position.Magnitude
	rig.body = math.clamp(leg / (STOCK.RK[1].Magnitude + STOCK.RA[1].Magnitude), 0.6, 1.6) -- how big this body is against the stock one (`scale` stays 1: a weapon's reach is the same in every hand)
	rigs[char] = rig
	return rig
end
]=] }, { [=[
end

-- The weapon's grip frame in root space. hand: "R" or "L".
-- grip: optional per-weapon CFrame offset; roll: degrees about the blade axis.
function K.grip(rig, pose, hand, grip, roll, cache)
	local h = partCF(rig, pose, hand == "L" and "LW" or "RW", cache or {})
	local cf = h * K.GRIP
	if grip then cf = cf * grip end
	if roll and roll ~= 0 then cf = cf * CFrame.Angles(0, math.rad(roll), 0) end
	return cf
end
]=], [=[
end

-- The weapon's grip frame in root space. hand: "R" or "L".
-- wdef: WeaponData entry, optional; roll: degrees about the blade axis.
function K.grip(rig, pose, hand, wdef, roll, cache)
	local h = partCF(rig, pose, hand == "L" and "LW" or "RW", cache or {})
	local cf = h * K.held(wdef)
	if wdef and wdef.GripCF then cf = cf * wdef.GripCF end
	if roll and roll ~= 0 then cf = cf * CFrame.Angles(0, math.rad(roll), 0) end
	return cf
end
]=] }, { [=[
-- base and tip of the striking length, blade axis, edge direction.
-- wdef: WeaponData entry (Reach, Butt, Edge, GripCF); hand "R"/"L".
function K.blade(rig, pose, wdef, hand, roll)
	local g = K.grip(rig, pose, hand, wdef and wdef.GripCF, (roll or 0) + (wdef and wdef.GripRoll or 0))
	local reach = (wdef and wdef.Reach or 3) * (rig.scale or 1)
	local from = (wdef and wdef.StrikeFrom or 0.2) * reach
	local up = g.UpVector
]=], [=[
-- base and tip of the striking length, blade axis, edge direction.
-- wdef: WeaponData entry (Reach, Butt, Edge, GripCF); hand "R"/"L".
function K.blade(rig, pose, wdef, hand, roll)
	local g = K.grip(rig, pose, hand, wdef, (roll or 0) + (wdef and wdef.GripRoll or 0))
	local reach = (wdef and wdef.Reach or 3) * (rig.scale or 1)
	local from = (wdef and wdef.StrikeFrom or 0.2) * reach
	local up = g.UpVector
]=] }, { [=[
	return ((p0 + d1 * s) - (q0 + d2 * t)).Magnitude, s, t
end

return K
]=], [=[
	return ((p0 + d1 * s) - (q0 + d2 * t)).Magnitude, s, t
end

-- A one-handed blade on its way past its own arm (from the guard to the carry and back, the elbow still bent) goes round
-- the outside: the wrist turns out as far as the blade needs to clear the upper arm, and back once the arm is down. Looks only.
K.CLEAR = {
	Pad = 0.1, -- (proposed) studs kept from the arm, half a blade's width with it
	Soft = 0.5, -- (proposed) studs before the arm in which the turn begins
	Most = 84, -- degrees at most
	In = 45, Out = 11, -- how quickly it goes and comes back (per second)
	Hold = 3, -- a dash takes over only once most of its pose is there: until then the arm still comes out of the carry
}
local CLEAR = K.CLEAR
local UPPER_ARM = Vector3.new(1, 1.17, 1)
-- elbow, wrist: the two joints; grip: the weapon's frame in the hand; side: 1 right, -1 left; size: the upper arm's.
-- state holds the turn between frames (state[key]); share: how much of the turn is wanted (0 lets it go). Sets the wrist's Transform.
function K.clearArm(elbow, wrist, grip, side, size, state, key, dt, share)
	local e0, e1 = jointFrames(elbow)
	local w0, w1 = jointFrames(wrist)
	if not (e0 and w0) then return end
	local fore = e0 * elbow.Transform * e1:Inverse() * w0 -- the wrist's joint in the upper arm's space
	local goal = 0
	share = math.min(share * CLEAR.Hold, 1)
	if share > 0 then
		local g = fore * wrist.Transform * w1:Inverse() * grip
		local half = (size or UPPER_ARM) / 2 + Vector3.one * CLEAR.Pad
		local p, b = g.Position, g.UpVector
		local flat = math.sqrt(b.Y * b.Y + b.Z * b.Z)
		if flat > 0.05 then
			-- where the blade, seen from the side, runs into the arm and out of it again
			local y, z = b.Y / flat, b.Z / flat
			local t0, t1 = 0, 3
			local function slab(at, way, h)
				if math.abs(way) < 1e-3 then
					if math.abs(at) > h then t1 = -1 end
					return
				end
				local a, c = (-h - at) / way, (h - at) / way
				t0, t1 = math.max(t0, math.min(a, c)), math.min(t1, math.max(a, c))
			end
			slab(p.Y, y, half.Y)
			slab(p.Z, z, half.Z)
			local through = t1 - t0
			if through > 0 then
				local out = math.max(0, half.X - p.X * side)
				local need = math.deg(math.atan2(out, math.max(t0, 0.02))) - math.deg(math.atan2(b.X * side, flat))
				local k = math.clamp(through / CLEAR.Soft, 0, 1)
				goal = math.clamp(need, 0, CLEAR.Most) * k * k * (3 - 2 * k) * share
			end
		end
	end
	local was = state[key] or 0
	local turn = was + (goal - was) * (1 - math.exp(-dt * (if goal > was then CLEAR.In else CLEAR.Out)))
	state[key] = turn
	if turn < 0.1 then return end
	local b = (fore * wrist.Transform * w1:Inverse() * grip).UpVector
	local axis = b:Cross(Vector3.xAxis * side)
	if axis.Magnitude < 1e-3 then return end
	local spin = fore.Rotation
	wrist.Transform = spin:Inverse() * CFrame.fromAxisAngle(axis.Unit, math.rad(turn)) * spin * wrist.Transform
end

-- The point (or the butt) of a carried weapon stays above the ground: where it would dig in, the wrist lifts it just far enough,
-- in the direction it already lies. Follows the pose exactly, so nothing lags or springs. Looks only.
K.FLOOR = {
	Gap = 0.12, -- (proposed) studs kept above the ground
	Soft = 0.3, -- (proposed) studs before that in which the lift begins
	Trail = 0.15, -- a blade that hangs straight down is lifted towards the back
	Ease = 9, -- how quickly it is let go and taken up when an attack takes the hand (per second)
}
local FLOOR = K.FLOOR
-- fore: the forearm's frame in the world; grip: the weapon's frame in the hand; tip, butt: how far it reaches either way;
-- ground: the height under the feet; back: the way behind the body. state[key] holds the share between frames.
function K.clearFloor(fore, wrist, grip, tip, butt, ground, back, state, key, dt, share)
	local on = state[key] or 0
	on += (share - on) * (1 - math.exp(-dt * FLOOR.Ease))
	state[key] = on
	local w0, w1 = jointFrames(wrist)
	if on < 0.01 or not w0 then return end
	local pre = fore * w0
	local g = pre * wrist.Transform * w1:Inverse() * grip
	local b, long = g.UpVector, tip
	if b.Y > 0 then b, long = -b, butt end
	local short = ground + FLOOR.Gap - (g.Position.Y + b.Y * long) -- studs the end is too low
	if short <= -FLOOR.Soft or long < 0.1 then return end
	local lift = if short < FLOOR.Soft then (short + FLOOR.Soft) ^ 2 / (4 * FLOOR.Soft) else short
	if long ~= tip then lift *= math.clamp((0.9 + b.Y) / 0.3, 0, 1) end -- a shaft held upright stands on its butt
	local y = math.clamp(b.Y + lift * on / long, -1, 0.2)
	local flat = Vector3.new(b.X, 0, b.Z) + back * (if long == tip then FLOOR.Trail else -FLOOR.Trail)
	if y <= b.Y or flat.Magnitude < 1e-3 then return end
	local to = flat.Unit * math.sqrt(1 - y * y) + Vector3.yAxis * y
	local axis = b:Cross(to)
	if axis.Magnitude < 1e-3 then return end
	local spin = pre.Rotation
	wrist.Transform = spin:Inverse() * CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, b:Dot(to))) * spin * wrist.Transform
end

local LEFT_ARM, RIGHT_ARM = { "R", "W", "LS", "LE" }, { "R", "W", "RS", "RE" }
-- How much of the lift a weapon gets: long two-handed ones are led by the body in a dash, and a great blade rests on the
-- shoulder, where a turn of the wrist would lay it into the back.
function K.floorShare(wdef, full)
	if not wdef.LeftHand then return 1 end
	return if wdef.Carry == "greatsword" then 0 else 1 - full
end

-- The forearm's frame in the world from this frame's joints (the parts still stand where the last frame left them).
function K.forearm(root, joints, left)
	local cf = root.CFrame
	for _, key in ipairs(if left then LEFT_ARM else RIGHT_ARM) do
		local j = joints[key]
		local c0, c1
		if j then c0, c1 = jointFrames(j) end
		if not c0 then return nil end
		cf = cf * c0 * j.Transform * c1:Inverse()
	end
	return cf
end

return K
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Parkour', hunks = { { [=[
		Key = Enum.KeyCode.C, Pad = Enum.KeyCode.ButtonB,
		Boost = 5, Friction = 11, Slope = 55, -- speed gained on entry, lost per second, gained per second downhill
		MinTime = 0.35, MaxTime = 1.6, EndSpeed = 9,
		Steer = 1.6, -- radians per second you can bend the slide
		JumpBoost = 4, -- a jump out of a slide keeps the speed and adds this
	},
]=], [=[
		Key = Enum.KeyCode.C, Pad = Enum.KeyCode.ButtonB,
		Boost = 5, Friction = 11, Slope = 55, -- speed gained on entry, lost per second, gained per second downhill
		MinTime = 0.35, MaxTime = 1.6, EndSpeed = 9,
		SlowSprint = 14, -- a sprint this fast still slides, when it is all the armour or the load allows
		Steer = 1.6, -- radians per second you can bend the slide
		JumpBoost = 4, -- a jump out of a slide keeps the speed and adds this
	},
]=] }, { [=[
		Time = 0.26, Forward = 1.8, MinSpeed = 10, ExitKeep = 0.9, -- a mantle from the air: time, how far onto the top, share of speed kept
		-- from a sprint the edge height picks the vault: a step-over, a one-hand speed
		-- vault (needs SideSpeed), or a two-hand kong
		StepMin = 1.0, StepMax = 2.1, SideMax = 3.6, SideSpeed = 20,
		MaxDepth = 4, -- an obstacle no deeper than this is cleared; a deeper one is landed on
		Past = 1.3, -- how far beyond the far edge the body is let go
		Clear = { vaultstep = 2.2, vaultside = 2.0, vault = 1.9 }, -- the body's centre above the edge at the top of the arc (the legs tuck)
]=], [=[
		Time = 0.26, Forward = 1.8, MinSpeed = 10, ExitKeep = 0.9, -- a mantle from the air: time, how far onto the top, share of speed kept
		-- from a sprint the edge height picks the vault: a step-over, a one-hand speed
		-- vault (needs SideSpeed), or a two-hand kong
		StepMin = 1.2, StepMax = 2.1, SideMax = 3.6, SideSpeed = 20,
		MaxDepth = 4, -- an obstacle no deeper than this is cleared; a deeper one is landed on
		Past = 1.3, -- how far beyond the far edge the body is let go
		Clear = { vaultstep = 2.2, vaultside = 2.0, vault = 1.9 }, -- the body's centre above the edge at the top of the arc (the legs tuck)
]=] }, { [=[
		Fov = 12, FovFrom = 22, FovTo = 48, -- extra field of view between these speeds
		Roll = 8, SlideRoll = 0, -- degrees of tilt on a wall
		Smooth = 9,
	},
	Fx = { TrailFrom = 30, TrailTime = 0.16, Ring = true, RingSize = 9, RingTime = 0.28 },
	SlideBuffer = 0.25, -- a slide asked for in the air starts if you land within this long
	JumpGap = 0.12, -- two jump requests closer than this are one held press

	-- CollectionService tags the map can put on parts:
]=], [=[
		Fov = 12, FovFrom = 22, FovTo = 48, -- extra field of view between these speeds
		Roll = 8, SlideRoll = 0, -- degrees of tilt on a wall
		Smooth = 9,
		-- the eye gives a little with the knees when you land: studs per stud/s of the fall, and at most
		Dip = 0.006, DipMost = 0.55, DipFrom = 30, DipRate = 13, DipDamp = 0.7,
	},
	Fx = { TrailFrom = 30, TrailTime = 0.16, Ring = true, RingSize = 9, RingTime = 0.28 },
	SlideBuffer = 0.25, -- a slide asked for in the air starts if you land within this long
	-- a jump pressed this long after running off an edge still counts, and one pressed this long before landing waits for it
	EdgeGrace = 0.12, JumpBuffer = 0.13,
	JumpGap = 0.12, -- two jump requests closer than this are one held press

	-- CollectionService tags the map can put on parts:
]=] }, { [=[
P.States = { wallrunL = true, wallrunR = true, climb = true, slide = true, vault = true, vaultstep = true, vaultside = true, airdash = true, kick = true, roll = true }

-- how long the one-shot poses last (the others last as long as the move)
P.PoseTime = { vault = P.Config.Vault.Time, airdash = P.Config.AirDash.PoseTime, kick = 0.3, roll = P.Config.Roll.Time }

-- The local player's own state, written by ParkourClient and read by CombatClient
-- so their own body never waits for the server (same module instance on a client).
]=], [=[
P.States = { wallrunL = true, wallrunR = true, climb = true, slide = true, vault = true, vaultstep = true, vaultside = true, airdash = true, kick = true, roll = true }

-- how long the one-shot poses last (the others last as long as the move)
P.PoseTime = { vault = P.Config.Vault.Time, airdash = P.Config.AirDash.PoseTime, kick = 0.43, roll = P.Config.Roll.Time }

-- The local player's own state, written by ParkourClient and read by CombatClient
-- so their own body never waits for the server (same module instance on a client).
]=] }, { [=[
--   Local.busy                 true while a move owns the body's velocity
--   Local.launch(velocity, pose, seconds)   throw the body: ends any move, keeps the
--       momentum, refills the air dash; pose is a P.States name or nil
--   Local.hold(on)             true: parkour starts no move (while another system
--       swings or reels the body); false gives it back
P.Local = { state = nil, since = 0, speed = 0, busy = false, launch = nil, hold = nil }

-- On a gamepad the slide button is also the dodge (B): it slides when you run on the ground
-- and dodges otherwise. ParkourClient and ControlsClient both ask this, so exactly one happens.
function P.padSlides(root, humanoid)
	if not (root and humanoid) or humanoid.FloorMaterial == Enum.Material.Air then return false end
	local v = root.AssemblyLinearVelocity
	return Vector3.new(v.X, 0, v.Z).Magnitude >= P.Config.MinSpeed
end

return P
]=], [=[
--   Local.busy                 true while a move owns the body's velocity
--   Local.launch(velocity, pose, seconds)   throw the body: ends any move, keeps the
--       momentum, refills the air dash; pose is a P.States name or nil
--   Local.hold(on, owner)      true: parkour starts no move (while another system
--       swings, reels or swims the body); false gives it back. Each owner lets go of
--       its own hold only
--   Local.dip(fall)            the camera gives a little, as after a fall at this speed
P.Local = { state = nil, since = 0, speed = 0, busy = false, launch = nil, hold = nil, dip = nil }

-- On a gamepad the slide button is also the dodge (B): it slides when you run on the ground
-- and dodges otherwise. ParkourClient and ControlsClient both ask this, so exactly one happens.
function P.padSlides(root, humanoid)
	if not (root and humanoid) or humanoid.FloorMaterial == Enum.Material.Air then return false end
	return P.fastEnough(root, humanoid)
end

-- Fast enough to slide: a run at MinSpeed, or the full sprint of somebody whom armour, a load
-- or short legs keep slower than that
function P.fastEnough(root, humanoid)
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	if speed >= P.Config.MinSpeed then return true end
	local char = humanoid.Parent
	return char ~= nil and char:GetAttribute("Sprinting") == true and speed >= math.max(P.Config.Slide.SlowSprint, humanoid.WalkSpeed * 0.85)
end

return P
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.MountClient', hunks = { { [=[
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")

]=], [=[
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TRAVEL = require(ReplicatedStorage:WaitForChild("TravelCam")) -- the field of view without the wide roaming view on top
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")

]=] }, { [=[
		wantJump = false
		wind.Rate = 0
		local cam = workspace.CurrentCamera
		if fovSet and math.abs(cam.FieldOfView - fovSet) < 0.5 then cam.FieldOfView = fovBase end
		fovSet = nil
		rideGui.Enabled = false
		ride.on = false
]=], [=[
		wantJump = false
		wind.Rate = 0
		local cam = workspace.CurrentCamera
		if fovSet and math.abs(TRAVEL.lens() - fovSet) < 0.5 then TRAVEL.setLens(fovBase) end
		fovSet = nil
		rideGui.Enabled = false
		ride.on = false
]=] }, { [=[
	end
	wind.Rate = CONFIG.windRate * k
	-- only nudge the field of view if nothing else has changed it since we last did
	if not fovSet or math.abs(cam2.FieldOfView - fovSet) > 0.5 then fovBase = cam2.FieldOfView end
	local fovWant = fovBase + CONFIG.fovBoost * k
	cam2.FieldOfView += (fovWant - cam2.FieldOfView) * (1 - math.exp(-3 * dt))
	fovSet = cam2.FieldOfView
end

-- the aura attachment is looked up once per horse, not searched for every frame;
]=], [=[
	end
	wind.Rate = CONFIG.windRate * k
	-- only nudge the field of view if nothing else has changed it since we last did
	local lens = TRAVEL.lens()
	if not fovSet or math.abs(lens - fovSet) > 0.5 then fovBase = lens end
	local fovWant = fovBase + CONFIG.fovBoost * k
	TRAVEL.setLens(lens + (fovWant - lens) * (1 - math.exp(-3 * dt)))
	fovSet = TRAVEL.lens()
end

-- the aura attachment is looked up once per horse, not searched for every frame;
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.ParkourClient', hunks = { { [=[
local THEME = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local CFG = PARKOUR.Config
local LOCAL = PARKOUR.Local
local INK = (THEME.Color and THEME.Color.Ink) or Color3.fromRGB(233, 227, 217)
local remote = ReplicatedStorage:WaitForChild("ParkourRemote")

]=], [=[
local THEME = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local CFG = PARKOUR.Config
local LOCAL = PARKOUR.Local
local TRAVEL = require(ReplicatedStorage:WaitForChild("TravelCam"))
TRAVEL.Start()
local CLEAR = require(ReplicatedStorage:WaitForChild("ClearView"))
local INK = (THEME.Color and THEME.Color.Ink) or Color3.fromRGB(233, 227, 217)
local remote = ReplicatedStorage:WaitForChild("ParkourRemote")

]=] }, { [=[
local lastJumpAt = 0
local autoRotate, holding = true, false
local camRoll, fovExtra = 0, 0

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function unit(v) local m = v.Magnitude return m > 1e-4 and v / m or Vector3.zero, m end
]=], [=[
local lastJumpAt = 0
local autoRotate, holding = true, false
local camRoll, fovExtra = 0, 0
local fovSprint: number? = nil -- the sprint's share of the widening, while this script sets the view
local camDip, camDipV = 0, 0
local jumped, wantJump = false, 0 -- left the ground by a jump; a jump asked for just before landing

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function unit(v) local m = v.Magnitude return m > 1e-4 and v / m or Vector3.zero, m end
]=] }, { [=[
local function grounded()
	return hum.FloorMaterial ~= Enum.Material.Air
end
local held = false -- another system has the body (Parkour.Local.hold)
local function free()
	if held or not (hum and hum.Health > 0) or hum.SeatPart then return false end
	local phase = char:GetAttribute("CombatPhase")
	return phase == nil or CFG.Server.Phases[phase] == true
end
]=], [=[
local function grounded()
	return hum.FloorMaterial ~= Enum.Material.Air
end
local holders = {} -- the systems that have the body now, by name (Parkour.Local.hold)
local function free()
	if next(holders) or not (hum and hum.Health > 0) or hum.SeatPart then return false end
	local phase = char:GetAttribute("CombatPhase")
	return phase == nil or CFG.Server.Phases[phase] == true
end
]=] }, { [=[
	launch(velocity, pose, pose and (seconds or PARKOUR.PoseTime[pose] or 0.3))
	airDashes, climbed, dashHoldUntil = 0, false, 0
end
LOCAL.hold = function(on)
	held = on == true
	if held and root and hum then
		dashHoldUntil = 0
		leave(false)
		clearShown()
]=], [=[
	launch(velocity, pose, pose and (seconds or PARKOUR.PoseTime[pose] or 0.3))
	airDashes, climbed, dashHoldUntil = 0, false, 0
end
LOCAL.hold = function(on, owner)
	holders[owner or "other"] = on == true or nil
	if on == true and root and hum then
		dashHoldUntil = 0
		leave(false)
		clearShown()
]=] }, { [=[
	end
end

-- starting moves --------------------------------------------------------------
local function wallFree(part, normal)
	return part ~= lastWall or clock() - lastWallAt > CFG.SameWallLock or (normal ~= nil and normal:Dot(lastNormal) < 0.5)
end

local function tryVault(fromAir)
]=], [=[
	end
end

LOCAL.dip = function(fall)
	camDipV += math.clamp((fall - CFG.Camera.DipFrom) * CFG.Camera.Dip, 0, 0.5) * CFG.Camera.DipRate * 3
end

-- starting moves --------------------------------------------------------------
local function wallFree(part, normal)
	return part ~= lastWall or clock() - lastWallAt > CFG.SameWallLock or (normal ~= nil and normal:Dot(lastNormal) < 0.5)
end

-- A flight of steps is run up, not vaulted: a tread lies before this edge, or the next riser follows it.
local function onStairs(face, top, above, pos, half, look)
	local rise = CFG.Vault.StepMin + 0.4
	local before = ray(Vector3.new(face.X, pos.Y, face.Z) - look * 0.4, -UP * (half + 0.5))
	local tread = before and before.Position.Y - (pos.Y - half) or 0
	if tread > 0.3 and above - tread < rise then return true end
	if above > rise then return false end
	local riser = ray(top + UP * 0.3, look * CFG.Vault.Reach)
	local next_ = isWall(riser) and ray(riser.Position + look * 0.3 + UP * rise, -UP * (rise + 0.3))
	return next_ and next_.Position.Y - top.Y < rise
end

local function tryVault(fromAir)
]=] }, { [=[
	if above < (fromAir and V.MinHeight or V.StepMin) then return false end
	if not fromAir and above > V.GroundMax then return false end
	if ray(top.Position + UP * 0.2, UP * (half * 2 + 0.5)) then return false end -- no room to stand
	local speed = math.max(flat(root.AssemblyLinearVelocity).Magnitude, hum.WalkSpeed)
	local plan
	if fromAir then
]=], [=[
	if above < (fromAir and V.MinHeight or V.StepMin) then return false end
	if not fromAir and above > V.GroundMax then return false end
	if ray(top.Position + UP * 0.2, UP * (half * 2 + 0.5)) then return false end -- no room to stand
	if not fromAir and onStairs(front.Position, top.Position, above, pos, half, look) then return false end
	local speed = math.max(flat(root.AssemblyLinearVelocity).Magnitude, hum.WalkSpeed)
	local plan
	if fromAir then
]=] }, { [=[

local function startSlide()
	local dir, speed = unit(flat(root.AssemblyLinearVelocity))
	if speed < CFG.MinSpeed or not grounded() or not free() then return false end
	leave(false)
	state, t0 = "slide", clock()
	slideDir, slideSpeed = dir, math.min(speed + CFG.Slide.Boost, CFG.MaxSpeed)
	slideWanted = 0
	show("slide")
	return true
end

-- jump: kick-off, air dash, or out of a slide -----------------------------------
]=], [=[

local function startSlide()
	local dir, speed = unit(flat(root.AssemblyLinearVelocity))
	if not PARKOUR.fastEnough(root, hum) or not grounded() or not free() then return false end
	leave(false)
	state, t0 = "slide", clock()
	slideDir, slideSpeed = dir, math.min(speed + CFG.Slide.Boost, CFG.MaxSpeed)
	slideWanted = 0
	show("slide")
	return true
end

-- a plain jump, made here when the Humanoid itself would refuse it (just off an edge, just landed)
local function plainJump()
	if hum.JumpPower <= 0 and hum.JumpHeight <= 0 or not hum:GetStateEnabled(Enum.HumanoidStateType.Jumping) then return end
	jumped = true
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
end

-- jump: kick-off, air dash, or out of a slide -----------------------------------
]=] }, { [=[
		carry = math.clamp(v.Magnitude - hum.WalkSpeed, 0, CFG.Carry.Max)
		carryDir = slideDir
		clearShown() -- the Humanoid makes the jump itself
	elseif state == nil and not grounded() and airTime > 0.12 and airDashes < CFG.AirDash.Charges then
		airDashes += 1
		local A = CFG.AirDash
]=], [=[
		carry = math.clamp(v.Magnitude - hum.WalkSpeed, 0, CFG.Carry.Max)
		carryDir = slideDir
		clearShown() -- the Humanoid makes the jump itself
	elseif state == nil and not grounded() and not jumped and airTime > 0 and airTime <= CFG.EdgeGrace then
		plainJump() -- the edge was only just behind you
	elseif state == nil and not grounded() and airTime > 0.12 and airDashes < CFG.AirDash.Charges then
		airDashes += 1
		local A = CFG.AirDash
]=] }, { [=[
		local rise = math.max(root.AssemblyLinearVelocity.Y, A.Up)
		launch(dir * speed + UP * rise, "airdash", A.PoseTime)
		dashHoldUntil = clock() + A.Hold
	end
end

]=], [=[
		local rise = math.max(root.AssemblyLinearVelocity.Y, A.Up)
		launch(dir * speed + UP * rise, "airdash", A.PoseTime)
		dashHoldUntil = clock() + A.Hold
	elseif state == nil and not grounded() then
		wantJump = clock()
	end
end

]=] }, { [=[
			end
			if slideWanted > 0 and (slideHeld or now - slideWanted <= CFG.SlideBuffer) then startSlide() end
			slideWanted = 0
		end
		airTime, airDashes, climbed = 0, 0, false
		dashHoldUntil = 0
	else
		airTime += dt
		if now < dashHoldUntil and vel.Y < 0 and state == nil and not held then
			-- air dash: hold height while it lasts
			vel = Vector3.new(vel.X, 0, vel.Z)
			root.AssemblyLinearVelocity = vel
]=], [=[
			end
			if slideWanted > 0 and (slideHeld or now - slideWanted <= CFG.SlideBuffer) then startSlide() end
			slideWanted = 0
			LOCAL.dip(fall)
			if state == nil and now - wantJump <= CFG.JumpBuffer and free() then plainJump() end
			wantJump = 0
			lastVy = 0
		else
			jumped = false
		end
		airTime, airDashes, climbed = 0, 0, false
		dashHoldUntil = 0
	else
		airTime += dt
		if vel.Y > 12 then jumped = true end
		if now < dashHoldUntil and vel.Y < 0 and state == nil and not next(holders) then
			-- air dash: hold height while it lasts
			vel = Vector3.new(vel.X, 0, vel.Z)
			root.AssemblyLinearVelocity = vel
]=] }, { [=[
end)

-- camera: wider at speed, tilted on a wall ------------------------------------------
RunService:BindToRenderStep("ParkourCamera", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local cam = workspace.CurrentCamera
	if not (cam and root and root.Parent) then return end
	local C = CFG.Camera
	local speed = flat(root.AssemblyLinearVelocity).Magnitude
	local k = 1 - math.exp(-C.Smooth * dt)
	local wantFov = C.Fov * math.clamp((speed - C.FovFrom) / (C.FovTo - C.FovFrom), 0, 1)
	local wasWide = fovExtra > 0.05
	fovExtra += (wantFov - fovExtra) * k
	if fovExtra > 0.05 then
		-- CombatClient owns the base and its sprint widening; this only adds to it
		cam.FieldOfView = BASE_FOV + (char:GetAttribute("Sprinting") == true and SPRINT_FOV or 0) + fovExtra
	elseif wasWide then
		cam.FieldOfView = BASE_FOV + (char:GetAttribute("Sprinting") == true and SPRINT_FOV or 0)
	end
	local wantRoll = 0
	if state == "wallrun" and wall then wantRoll = -wall.side * C.Roll end
]=], [=[
end)

-- camera: wider at speed, tilted on a wall ------------------------------------------
-- Before the head-injury sway (ConditionClient, + 2) and the mining shake (+ 5): those take themselves off again next
-- frame, and find the look they had only when nothing moves the camera after them.
RunService:BindToRenderStep("ParkourCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local cam = workspace.CurrentCamera
	if not (cam and root and root.Parent) then return end
	local C = CFG.Camera
	local speed = flat(root.AssemblyLinearVelocity).Magnitude
	local k = 1 - math.exp(-C.Smooth * dt)
	local wantFov = C.Fov * math.clamp((speed - C.FovFrom) / (C.FovTo - C.FovFrom), 0, 1)
	local wasWide = fovExtra > 0.05 or fovSprint ~= nil
	fovExtra += (wantFov - fovExtra) * k
	-- CombatClient owns the base and eases its own sprint widening. While the speed widening lies on top this has
	-- to ease that part too: switched on at once it jumps by all of SPRINT_FOV in one frame.
	local sprintTo = char:GetAttribute("Sprinting") == true and SPRINT_FOV or 0
	if fovExtra > 0.05 or fovSprint and math.abs(fovSprint - sprintTo) > 0.05 then
		fovSprint = fovSprint or math.clamp(cam.FieldOfView - BASE_FOV, 0, SPRINT_FOV)
		fovSprint += (sprintTo - fovSprint) * k
		cam.FieldOfView = BASE_FOV + fovSprint + fovExtra
	elseif wasWide then
		fovSprint = nil
		cam.FieldOfView = BASE_FOV + sprintTo
	end
	local wantRoll = 0
	if state == "wallrun" and wall then wantRoll = -wall.side * C.Roll end
]=] }, { [=[
	if math.abs(camRoll) > 0.05 then
		cam.CFrame = cam.CFrame * CFrame.Angles(0, 0, math.rad(camRoll))
	end
end)

-- character ---------------------------------------------------------------------
]=], [=[
	if math.abs(camRoll) > 0.05 then
		cam.CFrame = cam.CFrame * CFrame.Angles(0, 0, math.rad(camRoll))
	end
	-- the landing is felt in the eye too, softly and once
	if camDip ~= 0 or camDipV ~= 0 then
		local h = math.min(dt, 0.05) / 4
		for _ = 1, 4 do
			camDipV -= (C.DipRate * C.DipRate * camDip + 2 * C.DipDamp * C.DipRate * camDipV) * h
			camDip += camDipV * h
		end
		camDip = math.min(camDip, C.DipMost)
		if math.abs(camDip) < 0.002 and math.abs(camDipV) < 0.02 then camDip, camDipV = 0, 0 end
		if cam.CameraType == Enum.CameraType.Custom then cam.CFrame -= UP * camDip end
	end
	TRAVEL.step(dt, char, root, hum) -- the wide view while roaming comes last
	CLEAR.step(dt, char, root) -- then nothing green may hide the player
end)

-- character ---------------------------------------------------------------------
]=] }, { [=[
	char, root, hum, drive = c, nil, nil, nil
	state, wall, vault, shown = nil, nil, nil, nil
	LOCAL.state = nil
	carry, airTime, airDashes, climbed, wasGrounded, held = 0, 0, 0, false, true, false
	local r = c:WaitForChild("HumanoidRootPart", 10)
	local h = c:WaitForChild("Humanoid", 10)
	if not (r and h) or player.Character ~= c then return end
]=], [=[
	char, root, hum, drive = c, nil, nil, nil
	state, wall, vault, shown = nil, nil, nil, nil
	LOCAL.state = nil
	carry, airTime, airDashes, climbed, wasGrounded = 0, 0, 0, false, true
	table.clear(holders)
	local r = c:WaitForChild("HumanoidRootPart", 10)
	local h = c:WaitForChild("Humanoid", 10)
	if not (r and h) or player.Character ~= c then return end
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
local GHOSTS = require(ReplicatedStorage:WaitForChild("DashGhosts"))
-- riding poses, when the horse system is installed
]=], [=[
local GHOSTS = require(ReplicatedStorage:WaitForChild("DashGhosts"))
local GUESS = require(ReplicatedStorage:WaitForChild("TouchGuess"))
local TRAVEL = require(ReplicatedStorage:WaitForChild("TravelCam")) -- the field of view without the wide roaming view on top
local FOOTFALL = require(ReplicatedStorage:WaitForChild("Footfall"))
local STAND = require(ReplicatedStorage:WaitForChild("DeckStand")) -- a ship's planks and the shallows: the walk belongs to the plank, not to the world
-- riding poses, when the horse system is installed
]=] }, { [=[
	p.rate = rate
	p.t0 = t - frame / (FPS * rate)
end

-- hit-stop: the clip freezes for a few frames on contact
local function freeze(p, frames, t)
	if not p or p.holdAt then return end
	p.freezeFrame = frameOf(p, t)
	p.freezeUntil = t + frames / FPS
	p.t0 += frames / FPS
end
]=], [=[
	p.rate = rate
	p.t0 = math.max(t, p.freezeUntil or 0) - frame / (FPS * rate) -- (a freeze still runs to its end)
end

-- hit-stop: the clip freezes for a few frames on contact. `touched` = the frame of the clip in which the server saw the
-- weapon arrive: a fast blade that is still short of it here is shown in the target, and stands until its own time gets there.
local function freeze(p, frames, t, touched)
	if not p or p.holdAt then return end
	local feel, frame, ahead = ACFG.Feel, frameOf(p, t), 0
	if touched and p.kind == "attack" then
		ahead = math.min(touched + feel.HitStopIn, p.clip.marks.HitEnd) - frame
		if ahead < 0 or ahead > feel.HitStopAhead then ahead = 0 end -- already past it, or a blow of an earlier clip
	end
	p.freezeFrame = frame + ahead
	-- (a blow that meets two bodies stands still for both, one after the other, as on the server)
	p.freezeUntil = math.max(t, p.freezeUntil or 0) + (frames + ahead / p.rate) / FPS
	p.t0 = p.freezeUntil - p.freezeFrame / (FPS * p.rate)
end

local function bodyOf(char, at)
	return GUESS.body(char, at, Players:GetPlayerFromCharacter(char) ~= nil)
end

local function aimOf(r, root)
	local rig = KIN.rigOf(r.char)
	rig.scale = r.char:GetScale()
	return { root = root.CFrame, rig = rig, wdef = r.wdef }
end

-- Your own blow: word of a hit comes a whole ping after your blade went through. So it stops at the touch you see (TouchGuess), and the
-- server's word only settles how long. Whatever it does not confirm is made up for in small steps.
local function foresee(r, p, frame, t)
	local feel, marks = ACFG.Feel, p.clip.marks
	if not p.met then p.met, p.stops, p.told, p.owed, p.ticked = {}, {}, {}, 0, t end
	while p.stops[1] and t - p.stops[1].at > feel.HitStopWait do -- it was no hit
		p.owed += table.remove(p.stops, 1).frames
	end
	local most = (t - p.ticked) * FPS * feel.HitStopRepay
	p.ticked = t
	if p.freezeUntil and t < p.freezeUntil then return frame end
	local paid = math.clamp(p.owed, -most, most)
	p.owed, p.t0 = p.owed - paid, p.t0 - paid / FPS
	local root = r.char:FindFirstChild("HumanoidRootPart")
	if not root or frame <= marks.HitStart or (p.swept or 0) >= marks.HitEnd then return frame end
	local bodies = {}
	for char, o in pairs(rigs) do
		local at = o ~= r and char:FindFirstChild("HumanoidRootPart")
		if at and (at.Position - root.Position).Magnitude <= (r.wdef.Reach or 3) + 6 * r.char:GetScale() then table.insert(bodies, bodyOf(char, at)) end
	end
	if #bodies == 0 then return frame end
	local body, touched = GUESS.sweep(p, frame, aimOf(r, root), bodies)
	if not body then return frame end
	local o, frames = rigs[body.char], p.told[body.char]
	if frames then
		p.told[body.char] = nil
	else
		frames = o and o.guardMode ~= "off" and feel.HitStop.block or feel.HitStop[p.move.kind] or feel.HitStop.light
		table.insert(p.stops, { who = body.char, frames = frames, at = t })
	end
	p.freezeFrame = math.min(touched + feel.HitStopIn, marks.HitEnd)
	p.freezeUntil = t + frames / FPS
	p.t0 = p.freezeUntil - p.freezeFrame / (FPS * p.rate)
	return p.freezeFrame
end

-- The server's word on a blow: stops the clip, unless it stopped by itself already, or is about to.
local function hitStop(r, who, frames, t, touched)
	local p = r.play
	if p and p.met then
		for i, stop in ipairs(p.stops) do
			if stop.who == who then
				p.owed += stop.frames - frames
				table.remove(p.stops, i)
				return
			end
		end
		local root, at = r.char:FindFirstChild("HumanoidRootPart"), who:FindFirstChild("HumanoidRootPart")
		local body = root and at and bodyOf(who, at)
		if body and not (p.met[who] and p.met[who].shown) and GUESS.ahead(p, frameOf(p, t), aimOf(r, root), body) then
			p.told[who] = frames
			return
		end
		p.met[who] = { near = math.huge, shown = frameOf(p, t), wound = touched } -- (no second stop for the same touch)
	end
	freeze(p, frames, t, touched)
end
]=] }, { [=[
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local LEGS = { RH = true, LH = true, RK = true, LK = true, RA = true, LA = true }
]=], [=[
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- the ground under the feet: only what a body can stand on, only for bodies near the camera
local footParams = RaycastParams.new()
footParams.FilterType = Enum.RaycastFilterType.Exclude
footParams.RespectCanCollide = true
local function standHeight(hum, root) return hum.HipHeight + root.Size.Y / 2 end
local function wireFeet(r, root, hum)
	r.ground = function(x, z, y)
		local stand = standHeight(hum, root)
		footParams.FilterDescendantsInstances = { r.char }
		local hit = workspace:Raycast(Vector3.new(x, y - stand + 1.6, z), Vector3.new(0, -3, 0), footParams)
		if not hit then return nil end
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") then return nil end -- never up on another's boots
		return hit.Position.Y + stand - y, hit.Normal
	end
	r.onFoot = function(side, x, z, y, kind, strength)
		-- (someone struck or falling has effects of their own)
		if r.play and r.play.kind == "react" then return end
		FOOTFALL.fire(r.char, side, Vector3.new(x, y - standHeight(hum, root), z), kind, strength)
	end
end
local LEG_BLOWS = { LFoot = true, RFoot = true, LKnee = true, RKnee = true }
local LEGS = { RH = true, LH = true, RK = true, LK = true, RA = true, LA = true }
]=] }, { [=[
			local move = p.move
			if marks.Glint and not p.fired.glint and frame >= marks.Glint then
]=], [=[
			local move = p.move
			if r.char == player.Character and not p.holdAt and not p.slowUntil then frame = foresee(r, p, frame, t) end
			if marks.Glint and not p.fired.glint and frame >= marks.Glint then
]=] }, { [=[
			opts.build = char:GetAttribute("Build")
			opts.parkour = char:GetAttribute("Traverse") or (char == player.Character and PARKOUR and PARKOUR.Local.state) or char:GetAttribute("Parkour") opts.lean = char:GetAttribute("TraverseLean")
]=], [=[
			opts.build = char:GetAttribute("Build")
			opts.load = math.clamp(((char:GetAttribute("GearArmor") or 0) - ACFG.Loco.Load.From) / (ACFG.Loco.Load.Full - ACFG.Loco.Load.From), 0, 1)
			opts.parkour = char:GetAttribute("Traverse") or (char == player.Character and PARKOUR and PARKOUR.Local.state) or char:GetAttribute("Parkour") opts.lean = char:GetAttribute("TraverseLean")
]=] }, { [=[
			opts.guard, opts.quiet, opts.upper = set ~= nil and not relaxed, math.max(r.legW, r.fullW), attackingNow and 0.35 or 1
			opts.scale = r.scale
			pose, drop, weights = LOCO.update(r.loco, dt, root, grounded, opts)
			local seat = hum.SeatPart
]=], [=[
			opts.guard, opts.quiet, opts.upper = set ~= nil and not relaxed, math.max(r.legW, r.fullW), attackingNow and 0.35 or 1
			opts.scale, opts.skirt = r.scale, char:GetAttribute("LongSkirt") ~= nil
			local cam = workspace.CurrentCamera
			local near = not hum.SeatPart and cam and (cam.CFrame.Position - root.Position).Magnitude < ACFG.Loco.FeetRange
			if near and not r.ground then wireFeet(r, root, hum) end
			opts.ground, opts.onFoot = near and r.ground or nil, near and r.onFoot or nil
			local tall = standHeight(hum, root)
			local deck = near and STAND.frame(char, root, tall, grounded, dt) or nil
			if deck and (not r.deck or deck.fresh) or r.deck and not deck then LOCO.moved(r.loco) end -- the feet's old places belong to another space
			if deck and r.deck ~= deck then r.deckGround, r.deckFoot = STAND.ground(deck, r.ground), STAND.onFoot(deck, r.onFoot) end
			r.deck = deck
			opts.deck, opts.wade = deck and deck.legs, near and not deck and STAND.wade(char, root, tall) or nil
			if deck then opts.ground, opts.onFoot = r.deckGround, r.deckFoot end
			pose, drop, weights = LOCO.update(r.loco, dt, deck and deck.root or root, grounded, opts)
			local seat = hum.SeatPart
]=] }, { [=[
		-- carry: travelling out of guard, the weapon is carried, not presented
		local carryTarget = wantCarry and (relaxed and weights.move or weights.run) or 0
		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-9 * dt))
]=], [=[
		-- carry: travelling out of guard, the weapon is carried, not presented
		local carryTarget = wantCarry and weights.travel or 0 -- all of it, also in the slow sprint of short or loaded legs: half a carry has the blade in the arm
		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-9 * dt))
]=] }, { [=[
		-- whose legs: the movement layer's (its feet stand on the ground, stance included), a
		-- clip's while it plays, shared when you strike on the move
		local wantLegs = full and 1 or (r.play and 1 - 0.75 * math.max(weights.move, weights.air * 0.3)) or 0
		r.legW += (wantLegs - r.legW) * (1 - math.exp(-16 * dt))
]=], [=[
		-- whose legs: the movement layer's (its feet stand on the ground, stance included), a
		-- clip's while it plays, shared when you strike on the move; a kick or knee always has its own
		local src = r.play and r.play.move and r.play.move.src
		local wantLegs = (full or src and LEG_BLOWS[src]) and 1 or (r.play and 1 - 0.75 * math.max(weights.move, weights.air * 0.3)) or 0
		r.legW += (wantLegs - r.legW) * (1 - math.exp(-16 * dt))
]=] }, { [=[

		-- the weapon turns in the fist so the edge leads the cut ------------------------
]=], [=[

		-- on a rolling deck a free hand takes the rail or a rope ------------------------
		if r.deck and not riding and hum and hum.Health > 0 then
			local still = not p and r.guardMode == "off" and relaxed and not LAYERS.casting(char)
			STAND.hands(char, root, r.joints, r.deck, still and not w, still and not (w and (w.LeftHand or w.OffHand)), dt)
		end

		-- the weapon turns in the fist so the edge leads the cut ------------------------
]=] }, { [=[
					r.welds[weld] = base
				end
]=], [=[
					r.welds[weld] = base
				end
				local left = weld.Part0 and weld.Part0.Name == "LeftHand" or weld.Part1 and weld.Part1.Name == "LeftHand"
				local elbow, wrist = r.joints[left and "LE" or "RE"], r.joints[left and "LW" or "RW"]
				local arm = char:FindFirstChild(left and "LeftUpperArm" or "RightUpperArm")
				if elbow and wrist and arm and w and (if left then w.OffHand ~= nil and w.OffHand.Kind == "weapon" else name == "EquippedWeapon") then
					if not w.LeftHand or w.Carry == "sword" then
						KIN.clearArm(elbow, wrist, base, left and -1 or 1, arm.Size, r, left and "clearL" or "clearR", dt, if p then 0 else (1 - (weights.full or 0)) * (if w.LeftHand then r.carryW else 1)) -- (attacks and dashes keep clear by themselves)
					end
					local fore = not riding and hum and root and KIN.forearm(root, r.joints, left)
					if fore then
						KIN.clearFloor(fore, wrist, base, w.Reach, w.Butt or 0.5, root.Position.Y - root.Size.Y / 2 - hum.HipHeight, -root.CFrame.LookVector, r, left and "floorL" or "floorR", dt, if p or char:GetAttribute("Swim") then 0 else KIN.floorShare(w, weights.full or 0))
					end
				end
]=] }, { [=[

RunService.Heartbeat:Connect(function(dt)
]=], [=[

-- How much of a step is left before the walker stands `Gap` from somebody in the way (AnimConfig.Step).
-- Great creatures are left to the ray: their root lies deep inside them.
local STEP, RUNOUT = ACFG.Step, ACFG.Step.RunOut
local bodyParams = OverlapParams.new()
bodyParams.FilterType = Enum.RaycastFilterType.Exclude
local function stopAtBodies(char, from, dir, dist, move)
	local gap = ACFG.stepGap(move, move and KIN.rigOf(char).body)
	bodyParams.FilterDescendantsInstances = { char }
	for _, part in ipairs(workspace:GetPartBoundsInRadius(from, gap + dist, bodyParams)) do
		local body = part.Name == "HumanoidRootPart" and part.Parent
		local hum = body and body:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and not body:HasTag("Creature") then
			local to = part.Position - from
			local ahead = to:Dot(dir)
			local beside = (Vector3.new(to.X, 0, to.Z) - dir * ahead).Magnitude
			if ahead > 0 and beside < STEP.Beside and math.abs(to.Y) < STEP.Height then
				dist = math.min(dist, math.max(0, ahead - math.sqrt(gap * gap - beside * beside)))
			end
		end
	end
	return dist
end

-- Whoever keeps walking during a blow doesn't walk into the other body either: what the feet carried past the gap since the last frame is taken back.
-- Only the walker's own steps count; an opponent who comes closer pushes nobody.
local function walkedInto(char, root, p)
	local was = p.stoodAt
	if not was then return end
	local walked = (root.Position - was) * Vector3.new(1, 0, 1)
	local far = walked.Magnitude
	if far < 1e-3 or far > 3 then return end
	local dir = walked / far
	local over = far - stopAtBodies(char, was, dir, far, p.move)
	if over < 1e-3 then return end
	root.CFrame -= dir * over
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = v - dir * math.max(0, v:Dot(dir))
end

RunService.Heartbeat:Connect(function(dt)
]=] }, { [=[
	local p = r and r.play
	if p and p.kind == "attack" and p.clip.move then
]=], [=[
	local p = r and r.play
	local striking = p and p.kind == "attack" and p.clip.marks and p.clip.marks.HitEnd and frameOf(p, t) < p.clip.marks.HitEnd + RUNOUT.Frames
	if striking then walkedInto(char, root, p) end
	if p and p.kind == "attack" and p.clip.move then
]=] }, { [=[
			add += Vector3.new(look.X, 0, look.Z).Unit * d
		end
]=], [=[
			add += Vector3.new(look.X, 0, look.Z).Unit * d
		end
		-- an attack out of a run does not stop dead: what is left of the speed runs out after the blow
		if p.move and p.move.kind == "sprint" then
			local from = p.clip.marks.HitEnd - 1
			local left = 1 - math.clamp((frame - from) / RUNOUT.Frames, 0, 1)
			local gone = math.max(p.ranOut or 0, (1 - left * left * left) * RUNOUT.Speed * RUNOUT.Frames / FPS / 3) -- (a clip set back by the server never walks backwards)
			local look = root.CFrame.LookVector
			add += Vector3.new(look.X, 0, look.Z).Unit * (gone - (p.ranOut or 0))
			p.ranOut = gone
		end
]=] }, { [=[
		if hit then dist = math.min(dist, math.max(0, hit.Distance - 1.3)) end
		if dist > 0 then root.CFrame += dir * dist end
	end
end)
]=], [=[
		if hit then dist = math.min(dist, math.max(0, hit.Distance - 1.3)) end
		if not d then dist = stopAtBodies(char, root.Position, dir, dist, p and p.kind == "attack" and p.move) end
		if dist > 0 then root.CFrame += dir * dist end
	end
	if striking then p.stoodAt = root.Position end
end)
]=] }, { [=[
local sprintFov = 0
fovKick = function()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local base = BASE_FOV + sprintFov
	cam.FieldOfView = base + 8
	TweenService:Create(cam, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = base }):Play()
end
]=], [=[
local sprintFov = 0
-- The tween moves a number, not the camera: a tween on the camera could start from the lens of the wide roaming view.
local eye = Instance.new("NumberValue")
eye.Value = BASE_FOV
eye.Changed:Connect(function(value) TRAVEL.setLens(value) end)
local function easeLens(from, to, info)
	eye.Value = from
	local tween = TweenService:Create(eye, info, { Value = to })
	tween:Play()
	return tween
end
fovKick = function() -- widens over a few frames, then settles: never in a single one
	local up = easeLens(TRAVEL.lens(), BASE_FOV + sprintFov + 7, TweenInfo.new(0.1, Enum.EasingStyle.Sine, Enum.EasingDirection.Out))
	up.Completed:Once(function(state)
		if state ~= Enum.PlaybackState.Completed then return end -- a sprint or the next kick took over
		easeLens(eye.Value, BASE_FOV + sprintFov, TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut))
	end)
end
]=] }, { [=[
	sprintFov = on and 6 or 0
	local cam = workspace.CurrentCamera
	if cam then
		TweenService:Create(cam, TweenInfo.new(0.3, Enum.EasingStyle.Sine), { FieldOfView = BASE_FOV + sprintFov }):Play()
	end
end
]=], [=[
	sprintFov = on and 6 or 0
	easeLens(TRAVEL.lens(), BASE_FOV + sprintFov, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut))
end
]=] }, { [=[

handlers.Blocked = function(a, b, heavy, stop)
	local pos, dir = midpoint(a, b)
]=], [=[

handlers.Blocked = function(a, b, heavy, stop, touched)
	local pos, dir = midpoint(a, b)
]=] }, { [=[
	local rb = b and rigs[b]
	if rb then freeze(rb.play, stop or ACFG.Feel.HitStop.block, clock()) end
end
]=], [=[
	local rb = b and rigs[b]
	if rb then hitStop(rb, a, stop or ACFG.Feel.HitStop.block, clock(), touched) end
end
]=] }, { [=[
	local rb = b and rigs[b]
	if rb and (info.stop or 0) > 0 then freeze(rb.play, info.stop, t) end
	-- one small kick on a heavy hit, given or taken; the camera never shakes
]=], [=[
	local rb = b and rigs[b]
	if rb and (info.stop or 0) > 0 then hitStop(rb, a, info.stop, t, info.frame) end
	-- one small kick on a heavy hit, given or taken; the camera never shakes
]=] }, { [=[
	if r and move then startAttack(r, move, 1, true) end
	if kind == "Heavy" then
		heavyDown = hold == true
		remote:FireServer("Heavy", hold == true)
	else
		remote:FireServer(kind)
	end
end
]=], [=[
	if r and move then startAttack(r, move, 1, true) end
	if kind == "Heavy" then heavyDown = hold == true end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	remote:FireServer(kind, hold == true, hum ~= nil and hum.FloorMaterial == Enum.Material.Air)
end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ClothSim', hunks = { { [=[
	bones: { Bone },
	restLocal: { CFrame }, -- each bone's rest CFrame in the part's space
	shown: { vector }, -- where each point is drawn, from the middle of the part (see Data.Follow)
	offset: { CFrame }, -- from the frame the solver gives a point to the bone's own frame
	pins: { vector },
	outward: { vector },
]=], [=[
	bones: { Bone },
	restLocal: { CFrame }, -- each bone's rest CFrame in the part's space
	shown: { vector }, -- where each point is drawn, from the middle of the part (see Data.Follow)
	drawn: { vector }, -- and where that is in the world
	lift: { number }, -- how far out each point is laid over the skirt below
	offset: { CFrame }, -- from the frame the solver gives a point to the bone's own frame
	pins: { vector },
	outward: { vector },
]=] }, { [=[
	side: Vector3?, -- their outer side in that part's space,
	colliders: { BasePart }, -- and the parts that push them away
	armor: { [string]: Reach }, -- studs worn armour stands off each limb, measured when cloths are re-ranked
	under: Entry?, -- the cloth worn under this one on the same body (a coat skirt under a cape)
	from: CFrame?, -- where the part was when this cloth was last stepped
	share: number, -- 0..1 how much of the body's movement it shares now
	distance: number,
	wait: number, -- seconds since this cloth was last stepped
	hanging: boolean, -- left in its rest shape (out of range or over the cap)
]=], [=[
	side: Vector3?, -- their outer side in that part's space,
	colliders: { BasePart }, -- and the parts that push them away
	armor: { [string]: Reach }, -- studs worn armour stands off each limb, measured when cloths are re-ranked
	under: Entry?, -- the skirt worn under this one on the same body (Data.Kinds[..].Over)
	from: CFrame?, -- where the part was when this cloth was last stepped
	share: number, -- 0..1 how much of the body's movement it shares now
	tumble: number, -- the part of that which comes from tipping over (a roll, a flip), not from speed
	wet: number, -- 0..1 how far water has taken hold of it
	dry: Solver.Config, -- how it hangs in air, and
	soaked: Solver.Config, -- the same with as much of Data.Water as there is now
	sunk: number, -- studs the ground lies lower for the sheet than it is: a roll drops it away, afterwards it comes back up
	distance: number,
	wait: number, -- seconds since this cloth was last stepped
	hanging: boolean, -- left in its rest shape (out of range or over the cap)
]=] }, { [=[
local sortClock = 0
local simulated = 0
local windField: any = nil

-- The frame of a cloth point: Y up along the cloth toward the pin, X across it. The axes must be made square and one long here:
-- CFrame.fromMatrix takes them as they are, and a bone with other axes shrinks and shears the mesh round it.
]=], [=[
local sortClock = 0
local simulated = 0
local windField: any = nil
local groundRay = RaycastParams.new()
groundRay.RespectCanCollide, groundRay.IgnoreWater = true, true

-- The frame of a cloth point: Y up along the cloth toward the pin, X across it. The axes must be made square and one long here:
-- CFrame.fromMatrix takes them as they are, and a bone with other axes shrinks and shears the mesh round it.
]=] }, { [=[
	local entry: Entry = {
		part = part, kind = kind, char = characterOf(part), cloth = cloth,
		anchor = (anchor and anchor:IsA("BasePart")) and anchor or nil, side = (typeof(side) == "Vector3") and side or nil, colliders = colliders, bones = bones, restLocal = restLocal,
		offset = offset, shown = {}, aim = {}, gap = {}, speed = 0, pins = table.create(cols), outward = table.create(cols), away = {}, shape = {}, snug = {}, down = -Vector3.yAxis, share = 0, fall = table.create(cols), distance = math.huge, wait = 0, hanging = true, armor = {},
	}
	entries[part] = entry
	table.insert(order, entry)
]=], [=[
	local entry: Entry = {
		part = part, kind = kind, char = characterOf(part), cloth = cloth,
		anchor = (anchor and anchor:IsA("BasePart")) and anchor or nil, side = (typeof(side) == "Vector3") and side or nil, colliders = colliders, bones = bones, restLocal = restLocal,
		offset = offset, shown = {}, drawn = {}, lift = {}, aim = {}, gap = {}, speed = 0, pins = table.create(cols), outward = table.create(cols), away = {}, shape = {}, snug = {}, down = -Vector3.yAxis, share = 0, tumble = 0, sunk = 0, fall = table.create(cols), distance = math.huge, wait = 0, hanging = true, armor = {}, wet = 0, dry = cloth.cfg, soaked = table.clone(cloth.cfg),
	}
	entries[part] = entry
	table.insert(order, entry)
]=] }, { [=[
	if spec.Arms then -- so a cape blown sideways drapes over the arm, not through it
		for _, side in ipairs({ "Left", "Right" }) do
			capsule(char:FindFirstChild(side .. "UpperArm"), char:FindFirstChild(side .. "LowerArm"), 0, list, entry)
		end
	end
	return list
end

-- The points of the cloth worn underneath that face this cloth's side, as small balls to stay outside of.
local function underOf(entry: Entry, outward: { vector }?): { Solver.Capsule }?
	local under = entry.under
	if not (under and outward and not under.hanging and under.part.Parent) then return nil end
	local inner, facing = under.cloth, under.outward
	local list: { Solver.Capsule } = {}
	for i = inner.cols + 1, inner.cols * inner.rows do
		local normal = facing[(i - 1) % inner.cols + 1]
		if normal and (normal :: any):Dot(outward[1]) > 0.3 then
			local at = inner.pos[i]
			table.insert(list, { a = at, b = at, radius = Data.OverRadius })
		end
	end
	return list
end

-- How far worn armour stands off each limb, in studs: so cloth rides over a greave or a backplate, not through it.
]=], [=[
	if spec.Arms then -- so a cape blown sideways drapes over the arm, not through it
		for _, side in ipairs({ "Left", "Right" }) do
			capsule(char:FindFirstChild(side .. "UpperArm"), char:FindFirstChild(side .. "LowerArm"), 0, list, entry)
		end
	end
	return list
end

-- How far worn armour stands off each limb, in studs: so cloth rides over a greave or a backplate, not through it.
]=] }, { [=[
	end
end

-- While the body rolls, down is not the ground: the cloth falls along the body and against it, so it wraps round the tucked legs.
local function fallOf(entry: Entry, outward: { vector }?): { vector }?
	if entry.share <= 0 or not outward then return nil end
	local along = entry.part.CFrame * entry.restLocal[#entry.restLocal]
	local body = (entry.part.CFrame * entry.restLocal[1]).Position
	local down = along.Position - body
]=], [=[
	end
end

-- While the body rolls or swims, down is not the ground: the cloth falls along the body and against it, so it wraps round the tucked legs.
local function fallOf(entry: Entry, outward: { vector }?): { vector }?
	local share = math.max(entry.share, entry.wet)
	if share <= 0 or not outward then return nil end
	local along = entry.part.CFrame * entry.restLocal[#entry.restLocal]
	local body = (entry.part.CFrame * entry.restLocal[1]).Position
	local down = along.Position - body
]=] }, { [=[
	local weight = Data.CarryDown + (1 - Data.CarryDown) * math.max(0, -down.Y)
	for col = 1, entry.cloth.cols do
		local lean = down * weight - (outward[col] :: any) * Data.CarryCling
		entry.fall[col] = (Vector3.yAxis * -(1 - entry.share) + lean * entry.share) :: any
	end
	return entry.fall
end
]=], [=[
	local weight = Data.CarryDown + (1 - Data.CarryDown) * math.max(0, -down.Y)
	for col = 1, entry.cloth.cols do
		local lean = down * weight - (outward[col] :: any) * Data.CarryCling
		entry.fall[col] = (Vector3.yAxis * -(1 - share) + lean * share) :: any
	end
	return entry.fall
end
]=] }, { [=[
	local up = to.UpVector
	local tipped = math.acos(math.clamp(up:Dot(from.UpVector), -1, 1))
	local spin, speed = math.max(tipped, math.abs(turned) * Data.CarryTurn) / dt, (to.Position - from.Position).Magnitude / dt
	local share = math.max(
		math.clamp((spin - Data.CarrySpin[1]) / (Data.CarrySpin[2] - Data.CarrySpin[1]), 0, 1),
		math.clamp((speed - Data.CarrySpeed[1]) / (Data.CarrySpeed[2] - Data.CarrySpeed[1]), 0, 1)
	) * Data.CarryMost
	share = math.clamp(share, entry.share - dt / Data.CarryFade, entry.share + dt / Data.CarryRise) -- never at once: that shows as a jerk
	entry.share = math.max(share, 0)
	if share <= 0 then return end
	local cloth = entry.cloth
	local calm = math.min(1, share * Data.CarryCalm * dt)
]=], [=[
	local up = to.UpVector
	local tipped = math.acos(math.clamp(up:Dot(from.UpVector), -1, 1))
	local spin, speed = math.max(tipped, math.abs(turned) * Data.CarryTurn) / dt, (to.Position - from.Position).Magnitude / dt
	local function ease(was: number, by: number, range: { number }): number -- never at once: that shows as a jerk
		local to = math.clamp((by - range[1]) / (range[2] - range[1]), 0, 1) * Data.CarryMost
		return math.max(math.clamp(to, was - dt / Data.CarryFade, was + dt / Data.CarryRise), 0)
	end
	entry.tumble = ease(entry.tumble, spin, Data.CarrySpin)
	local share = math.max(entry.tumble, ease(entry.share, speed, Data.CarrySpeed))
	entry.share = share
	if share <= 0 then return end
	local cloth = entry.cloth
	local calm = math.min(1, share * Data.CarryCalm * dt)
]=] }, { [=[
	end
end

local drawn: { vector } = {} -- this frame's points as they are drawn; shared, each cloth fills it anew
local function advance(entry: Entry, dt: number)
	local part, cloth = entry.part, entry.cloth
	local cols, rows = cloth.cols, cloth.rows
]=], [=[
	end
end

-- The ground under the wearer, when their cloth is long enough to reach it (a slide, a crouch, a train). Not in the saddle: there the horse is under them.
local function floorOf(entry: Entry): Solver.Floor?
	local char, cloth = entry.char, entry.cloth
	local body = char and char:FindFirstChild("LowerTorso")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and body and body:IsA("BasePart") and hum) or hum.SeatPart then return nil end
	local top, long = math.huge, 0
	for col = 1, cloth.cols do top = math.min(top, (entry.pins[col] :: any).Y) end
	for row = 2, cloth.rows do long += cloth.down[(row - 1) * cloth.cols + 1] end
	local reach = body.Position.Y - top + long + Data.GroundGap
	if reach <= 0 then return nil end
	groundRay.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(body.Position, Vector3.new(0, -reach, 0), groundRay)
	if not hit or hit.Normal.Y < Data.GroundSteep then return nil end
	return { at = (hit.Position + hit.Normal * Data.GroundGap) :: any, up = hit.Normal :: any, spread = Data.GroundSpread }
end

-- Water takes hold of the cloth of a swimmer, and lets go of it again: never at once. Returns how the water itself moves there.
local function soak(entry: Entry, dt: number): Vector3
	local char = entry.char
	local goal = if char and char:GetAttribute(Data.WaterAttribute) then 1 else 0
	if goal == entry.wet and goal == 0 then return Vector3.zero end
	local wet = math.clamp(goal, entry.wet - dt / Data.WaterTime, entry.wet + dt / Data.WaterTime)
	entry.wet = wet
	for key, value in pairs(Data.Water) do
		(entry.soaked :: any)[key] = (entry.dry :: any)[key] + (value - (entry.dry :: any)[key]) * wet
	end
	entry.cloth.cfg = if wet > 0 then entry.soaked else entry.dry
	local t = entry.cloth.clock
	return Vector3.new(math.sin(t * 0.9), 0.5 * math.sin(t * 0.63 + 1), math.sin(t * 0.74 + 2)) * Data.WaterSway * wet
end

local function advance(entry: Entry, dt: number)
	local part, cloth = entry.part, entry.cloth
	local cols, rows = cloth.cols, cloth.rows
]=] }, { [=[
	end
	if entry.hanging then
		Solver.hang(cloth, entry.pins)
		entry.hanging, entry.from, entry.share, entry.hang, entry.swung = false, nil, 0, nil, nil
		table.clear(entry.shown)
	end
	local spun = entry.from and (partCFrame * entry.from:Inverse()).Rotation
	if entry.from and dt > 0 then entry.speed += ((partCFrame.Position - entry.from.Position).Magnitude / dt - entry.speed) * (1 - math.exp(-20 * dt)) end
	carry(entry, partCFrame, dt)
	local with = math.max(entry.share, Data.FollowTurn)
	local here = partCFrame.Position
	local wind = windField and (windField.vector(here.X, here.Z) * Data.WindScale) or Vector3.zero
	local outward = outwardOf(entry)
	local fall, hold, boxes = fallOf(entry, outward), Data.Kinds[entry.kind].Hold, blocksOf(entry)
	local hang = nil
	local spec = Data.Kinds[entry.kind]
	if outward and hold and spec.Lean then
		hang = limbHang(entry, outward, partCFrame, spec.Lean, hold, dt)
	elseif outward and boxes and hold then
		-- the way it falls: the ground's, or the body's own while it rolls
		local down = -Vector3.yAxis:Lerp(-entry.down, entry.share)
		down = if down.Magnitude > 0.05 then down.Unit else entry.down
		aimCorners(entry, outward, boxes, partCFrame, dt)
		-- standing still it sinks at once; in a run it stays out from stride to stride
		local sink = Data.SinkStill + (Data.SinkTime - Data.SinkStill) * math.clamp(entry.speed / Data.SinkSpeed, 0, 1)
		hang = Solver.drape(cloth, entry.pins, outward, down :: any, boxes, entry.shape, entry.snug, Data.LimbFade, hold, entry.hang, math.exp(-dt / sink), math.exp(-dt / Data.LiftTime))
		entry.hang = hang
	end
	Solver.step(cloth, entry.pins, dt, {
		wind = wind :: any, capsules = bodyOf(entry), flutter = Data.Flutter,
		outward = outward, inward = Data.InwardSlack, fall = fall, late = underOf(entry, outward),
		hang = hang, boxes = if hang and not spec.Lean then nil else boxes,
	})
	-- A knee or a heel that strikes the sheet moves a point a long way in one frame, which shows as a jerk. So the points are
	-- drawn a moment behind the simulated ones, seen from the body: the swing stays, the jerks go. In a roll they turn with the
	-- body, but not when it only turns on its feet: the hem would be flung round with it.
	local shown, follow, middle = entry.shown, 1 - math.exp(-Data.Follow * dt), here :: any
	for i, p in ipairs(cloth.pos) do
		local to = p - middle
		local was = i > cols and shown[i] or to
]=], [=[
	end
	if entry.hanging then
		Solver.hang(cloth, entry.pins)
		entry.hanging, entry.from, entry.share, entry.tumble, entry.sunk, entry.hang, entry.swung = false, nil, 0, 0, 0, nil, nil
		table.clear(entry.shown)
		table.clear(entry.lift)
	end
	local spun = entry.from and (partCFrame * entry.from:Inverse()).Rotation
	if entry.from and dt > 0 then entry.speed += ((partCFrame.Position - entry.from.Position).Magnitude / dt - entry.speed) * (1 - math.exp(-20 * dt)) end
	carry(entry, partCFrame, dt)
	local with = math.max(entry.share, Data.FollowTurn)
	local here = partCFrame.Position
	local sway, wet = soak(entry, dt), entry.wet
	local wind = sway + (windField and (windField.vector(here.X, here.Z) * Data.WindScale * (1 - wet)) or Vector3.zero)
	local outward = outwardOf(entry)
	local fall, hold, boxes = fallOf(entry, outward), Data.Kinds[entry.kind].Hold, blocksOf(entry)
	if hold then hold *= 1 + (Data.WaterHold - 1) * wet end
	local hang, ground = nil, floorOf(entry)
	-- in a roll the body carries the sheet round: lying on the ground it would be left behind and whipped over the head after it,
	-- so there the ground only holds back what is drawn, and it lifts the sheet again when the roll is over
	entry.sunk = if entry.tumble > Data.GroundTumble then Data.GroundSink else math.max(entry.sunk - Data.GroundSink * dt / Data.GroundRise, 0)
	local floor: Solver.Floor? = if ground then { at = ground.at - ground.up * entry.sunk, up = ground.up, spread = ground.spread } else nil
	local spec = Data.Kinds[entry.kind]
	if outward and hold and spec.Lean then
		-- (under water the arms reach ahead of the body for a long time: there it goes all the way with the arm, or it would lie through it)
		hang = limbHang(entry, outward, partCFrame, spec.Lean + (Data.WaterLean - spec.Lean) * wet, spec.Hold * (1 + (Data.WaterLimbHold - 1) * wet), dt)
	elseif outward and boxes and hold then
		-- the way it falls: the ground's, or the body's own while it rolls
		local down = -Vector3.yAxis:Lerp(-entry.down, math.max(entry.share, wet))
		down = if down.Magnitude > 0.05 then down.Unit else entry.down
		aimCorners(entry, outward, boxes, partCFrame, dt)
		-- standing still it sinks at once; in a run it stays out from stride to stride
		local sink = Data.SinkStill + (Data.SinkTime - Data.SinkStill) * math.clamp(entry.speed / Data.SinkSpeed, 0, 1)
		hang = Solver.drape(cloth, entry.pins, outward, down :: any, boxes, entry.shape, entry.snug, Data.LimbFade, hold, entry.hang, math.exp(-dt / sink), math.exp(-dt / Data.LiftTime), floor)
		entry.hang = hang
	end
	Solver.step(cloth, entry.pins, dt, {
		wind = wind :: any, capsules = bodyOf(entry), flutter = Data.Flutter,
		outward = outward, inward = Data.InwardSlack, fall = fall,
		hang = hang, boxes = if hang and not spec.Lean then nil else boxes, floor = floor,
	})
	-- A knee or a heel that strikes the sheet moves a point a long way in one frame, which shows as a jerk. So the points are
	-- drawn a moment behind the simulated ones, seen from the body: the swing stays, the jerks go. In a roll they turn with the
	-- body, but not when it only turns on its feet: the hem would be flung round with it.
	local shown, drawn, follow, middle = entry.shown, entry.drawn, 1 - math.exp(-(Data.Follow + (Data.WaterFollow - Data.Follow) * wet) * dt), here :: any
	for i, p in ipairs(cloth.pos) do
		local to = p - middle
		local was = i > cols and shown[i] or to
]=] }, { [=[
				local least = hang.bare[i] - Data.LateMost - vector.dot(drawn[i] - entry.pins[col], hang.out[col])
				if least > 0 then drawn[i] += hang.out[col] * least end
			end
		end
	end
	for row = 2, rows do
]=], [=[
				local least = hang.bare[i] - Data.LateMost - vector.dot(drawn[i] - entry.pins[col], hang.out[col])
				if least > 0 then drawn[i] += hang.out[col] * least end
			end
		end
	end
	local under = entry.under
	if under and outward and not under.hanging and under.part.Parent then
		local out = outward[1]
		local along: vector = -partCFrame.UpVector :: any
		local gap = Data.OverGap + (Data.Kinds[under.kind].Thick or 0)
		Solver.lay(drawn, cols, rows, under.drawn, under.cloth.cols, under.cloth.rows, vector.cross(along, out), along, out, gap, entry.lift, math.exp(-dt / Data.OverSink))
	end
	if ground then
		for i = cols + 1, cols * rows do
			local deep = vector.dot(ground.at - drawn[i], ground.up)
			if deep > 0 then drawn[i] += ground.up * deep end
		end
	end
	for row = 2, rows do
]=] }, { [=[
	sortClock += dt
	if sortClock >= Data.SortEvery then
		sortClock = 0
		for _, entry in ipairs(order) do
			entry.distance = (entry.part.Position - eye).Magnitude
		end
		table.sort(order, function(a: Entry, b: Entry) return a.distance < b.distance end)
		for _, entry in ipairs(order) do
			if entry.distance <= Data.SlowRange then measureArmor(entry) end
			local inner = Data.Kinds[entry.kind].Over
			entry.under = nil
			if inner and entry.char then
				for _, other in ipairs(order) do
					if other.kind == inner and other.char == entry.char then entry.under = other break end
				end
			end
		end
		-- a cloth is tagged before its character reaches the workspace (or streams in), so look again for unbound ones
		for _, part in ipairs(CollectionService:GetTagged(Data.Tag)) do
]=], [=[
	sortClock += dt
	if sortClock >= Data.SortEvery then
		sortClock = 0
		local skirts: { [Model]: Entry } = {}
		for _, entry in ipairs(order) do
			entry.distance = (entry.part.Position - eye).Magnitude
			local spec = Data.Kinds[entry.kind]
			if entry.char and spec.Outward == "Ring" and spec.Legs then skirts[entry.char] = entry end
		end
		for _, entry in ipairs(order) do
			entry.under = if entry.char and Data.Kinds[entry.kind].Over then skirts[entry.char] else nil
			if entry.under then entry.distance = math.max(entry.distance, entry.under.distance + 0.01) end -- its turn comes after the skirt's
		end
		table.sort(order, function(a: Entry, b: Entry) return a.distance < b.distance end)
		for _, entry in ipairs(order) do
			if entry.distance <= Data.SlowRange then measureArmor(entry) end
		end
		-- a cloth is tagged before its character reaches the workspace (or streams in), so look again for unbound ones
		for _, part in ipairs(CollectionService:GetTagged(Data.Tag)) do
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ClothSolver', hunks = { { [=[
-- ClothSolver: the cloth mathematics, free of any instance: a grid of points hung from a pinned top row.
-- Dependencies: the Luau vector library only (so it also runs in the offline tests).
-- Public API: ClothSolver.new(rest, cols, rows, cfg) -> Cloth, ClothSolver.drape(...) -> Hang, ClothSolver.step(cloth, pins, dt, env), ClothSolver.hang(cloth, pins),
-- ClothSolver.tailBlocks(origin, x, y, z, lo, hi) -> { Box }

local ClothSolver = {}

]=], [=[
-- ClothSolver: the cloth mathematics, free of any instance: a grid of points hung from a pinned top row.
-- Dependencies: the Luau vector library only (so it also runs in the offline tests).
-- Public API: ClothSolver.new(rest, cols, rows, cfg) -> Cloth, ClothSolver.drape(...) -> Hang, ClothSolver.step(cloth, pins, dt, env), ClothSolver.hang(cloth, pins),
-- ClothSolver.lay(pos, cols, rows, under, underCols, underRows, right, down, out, gap, lift, keep), ClothSolver.tailBlocks(origin, x, y, z, lo, hi) -> { Box }

local ClothSolver = {}

]=] }, { [=[
-- to the body's side of its own pin. This is what stops a cape wrapping round to the chest in a hard sidestep.
-- boxes: optional solid blocks (limbs with their armour). A point whose outward line runs through a block is moved out
-- of its far face, so a sheet can never end up inside a leg or on the body's side of it. Needs `outward`.
-- late: capsules checked on the last pass only (many small ones, such as the points of a cloth worn underneath).
-- fall: optional, one vector per column: which way it falls and how hard (1 = Gravity), instead of straight down.
-- hang: optional, how each column falls from its pin over the limbs (ClothSolver.drape), instead of `boxes`. No point may lie
-- further in or lower than that, and `hold` draws the sheet to it.
-- Blocks are also a last-pass check: they have the final word, the capsules shape the drape on the way there.
export type Box = { centre: vector, x: vector, y: vector, z: vector, half: vector, room: number? } -- room: how much of `half` is air round the limb
export type Env = { wind: vector, capsules: { Capsule }, flutter: number, outward: { vector }?, inward: number?, boxes: { Box }?, late: { Capsule }?, fall: { vector }?, hang: Hang? }
-- Per column: `out` away from the body, `down` the way it falls, `along` across the two; per point how far along each it hangs.
export type Hang = { out: { vector }, down: vector, along: { vector }, far: { number }, bare: { number }, low: { number }, aside: { number }, hold: number }
export type Cloth = {
]=], [=[
-- to the body's side of its own pin. This is what stops a cape wrapping round to the chest in a hard sidestep.
-- boxes: optional solid blocks (limbs with their armour). A point whose outward line runs through a block is moved out
-- of its far face, so a sheet can never end up inside a leg or on the body's side of it. Needs `outward`.
-- fall: optional, one vector per column: which way it falls and how hard (1 = Gravity), instead of straight down.
-- hang: optional, how each column falls from its pin over the limbs (ClothSolver.drape), instead of `boxes`. No point may lie
-- further in or lower than that, and `hold` draws the sheet to it.
-- Blocks are also a last-pass check: they have the final word, the capsules shape the drape on the way there.
export type Box = { centre: vector, x: vector, y: vector, z: vector, half: vector, room: number? } -- room: how much of `half` is air round the limb
-- floor: optional, the ground as a plane (a point on it and its way up): no point goes under it, and what is too long for its height lies on it.
export type Floor = { at: vector, up: vector, spread: number } -- spread: the share of that length that goes outward; the rest lies in folds
export type Env = { wind: vector, capsules: { Capsule }, flutter: number, outward: { vector }?, inward: number?, boxes: { Box }?, fall: { vector }?, hang: Hang?, floor: Floor? }
-- Per column: `out` away from the body, `down` the way it falls, `along` across the two; per point how far along each it hangs.
export type Hang = { out: { vector }, down: vector, along: { vector }, far: { number }, bare: { number }, low: { number }, aside: { number }, hold: number }
export type Cloth = {
]=] }, { [=[
-- standing hip itself reaches past the pin (at the corners of the body). near: studs beside a limb
-- over which its push fades, so neighbouring columns follow one another. was, keep: the fall a frame ago and the share of it
-- that stays: cloth goes out with a knee at once but sinks back slowly, so in a run it rides on the stride and does not beat.
function ClothSolver.drape(cloth: Cloth, pins: { vector }, outward: { vector }, down: vector, boxes: { Box }, rest: { vector }, snug: { number }, near: number, hold: number, was: Hang?, keep: number, ease: number): Hang
	local cols, rows = cloth.cols, cloth.rows
	local hang: Hang = { out = table.create(cols), down = down, along = table.create(cols), far = table.create(cols * rows, 0), bare = table.create(cols * rows, 0), low = table.create(cols * rows, 0), aside = table.create(cols * rows, 0), hold = hold }
	local lows: { number }, outs: { number } = {}, {}
]=], [=[
-- standing hip itself reaches past the pin (at the corners of the body). near: studs beside a limb
-- over which its push fades, so neighbouring columns follow one another. was, keep: the fall a frame ago and the share of it
-- that stays: cloth goes out with a knee at once but sinks back slowly, so in a run it rides on the stride and does not beat.
function ClothSolver.drape(cloth: Cloth, pins: { vector }, outward: { vector }, down: vector, boxes: { Box }, rest: { vector }, snug: { number }, near: number, hold: number, was: Hang?, keep: number, ease: number, floor: Floor?): Hang
	local cols, rows = cloth.cols, cloth.rows
	local hang: Hang = { out = table.create(cols), down = down, along = table.create(cols), far = table.create(cols * rows, 0), bare = table.create(cols * rows, 0), low = table.create(cols * rows, 0), aside = table.create(cols * rows, 0), hold = hold }
	local lows: { number }, outs: { number } = {}, {}
]=] }, { [=[
				end
			end
		end
		local low, far = 0, 0
		for row = 2, rows do
			local i = at(cloth, col, row)
]=], [=[
				end
			end
		end
		-- the ground, seen from the pin: its height, and how much of it a step down and a step out cost
		local high, sinks, climbs = math.huge, 0, 0
		if floor then
			sinks, climbs = -vector.dot(down, floor.up), vector.dot(out, floor.up)
			if sinks > 0.3 then high = math.max(vector.dot(pins[col] - floor.at, floor.up), 0) end
		end
		local low, far = 0, 0
		for row = 2, rows do
			local i = at(cloth, col, row)
]=] }, { [=[
				-- the sheet cannot bend between two points: it stands off a little more, so it does not cut the corner
				cut = math.max(cut, math.min(dist, left) * math.sin(math.min(steepest, math.pi / 2)) * 0.5)
			end
			hang.low[i], hang.bare[i], hang.far[i], hang.aside[i] = low, far, far + cut, rest[i].z
			if was then -- a knee does not throw it out in one frame either
				hang.low[i] += (was.low[i] - low) * ease
]=], [=[
				-- the sheet cannot bend between two points: it stands off a little more, so it does not cut the corner
				cut = math.max(cut, math.min(dist, left) * math.sin(math.min(steepest, math.pi / 2)) * 0.5)
			end
			if floor and low * sinks - far * climbs > high then -- on the ground: the rest of its length lies along it
				local step = cloth.down[i]
				low = math.max((high + far * climbs) / sinks, 0)
				far = math.max(far, farWas + floor.spread * math.sqrt(math.max(step * step - (low - lowWas) ^ 2, 0)))
				low = math.max((high + far * climbs) / sinks, 0)
				cut = 0
			end
			hang.low[i], hang.bare[i], hang.far[i], hang.aside[i] = low, far, far + cut, rest[i].z
			if was then -- a knee does not throw it out in one frame either
				hang.low[i] += (was.low[i] - low) * ease
]=] }, { [=[
	local down, falls = vector.create(0, -pull, 0), env.fall
	cloth.clock += h
	local outward, slack = env.outward, env.inward or 0
	local boxes, hang = env.boxes, env.hang
	local hold = if hang then math.min(hang.hold * h * h, 0.5) else 0
	local with: { vector } = table.create(cols) -- how far each column's pin moves in this substep
	for col = 1, cols do
]=], [=[
	local down, falls = vector.create(0, -pull, 0), env.fall
	cloth.clock += h
	local outward, slack = env.outward, env.inward or 0
	local boxes, hang, floor = env.boxes, env.hang, env.floor
	local hold = if hang then math.min(hang.hold * h * h, 0.5) else 0
	local with: { vector } = table.create(cols) -- how far each column's pin moves in this substep
	for col = 1, cols do
]=] }, { [=[
			pos[i] += (pins[col] + hang.out[col] * hang.far[i] + hang.down * hang.low[i] + hang.along[col] * hang.aside[i] - p) * hold
		end
	end
	local late = env.late
	for pass = 1, cfg.Iterations do
		local last = pass == cfg.Iterations
		for row = 2, rows do
]=], [=[
			pos[i] += (pins[col] + hang.out[col] * hang.far[i] + hang.down * hang.low[i] + hang.along[col] * hang.aside[i] - p) * hold
		end
	end
	for pass = 1, cfg.Iterations do
		local last = pass == cfg.Iterations
		for row = 2, rows do
]=] }, { [=[
				local col = (i - 1) % cols + 1
				local depth = vector.dot(p - pos[col], outward[col]) + slack
				if depth < 0 then p -= outward[col] * depth end
				if last and late then
					for _, capsule in ipairs(late) do
						p = pushOut(p, capsule)
					end
				end
				if last and boxes then
					for _, box in ipairs(boxes) do
						local out = exitDistance(p, outward[col], box)
]=], [=[
				local col = (i - 1) % cols + 1
				local depth = vector.dot(p - pos[col], outward[col]) + slack
				if depth < 0 then p -= outward[col] * depth end
				if last and boxes then
					for _, box in ipairs(boxes) do
						local out = exitDistance(p, outward[col], box)
]=] }, { [=[
					local push = hang.out[col] * math.max(short, 0) - hang.down * math.max(under, 0)
					p += push
					prev[i] += push * 0.9 -- a limb lifts the cloth, it does not throw it
				end
			end
			pos[i] = p
]=], [=[
					local push = hang.out[col] * math.max(short, 0) - hang.down * math.max(under, 0)
					p += push
					prev[i] += push * 0.9 -- a limb lifts the cloth, it does not throw it
				end
			end
			if floor then
				local under = vector.dot(p - floor.at, floor.up)
				if under < 0 then
					p -= floor.up * under
					prev[i] -= floor.up * vector.dot(prev[i] - p, floor.up) -- it lies there, it does not bounce
				end
			end
			pos[i] = p
]=] }, { [=[
				end
			end
		end
	end
end

]=], [=[
				end
			end
		end
	end
end

type Seen = { x: { number }, y: { number }, z: { number } } -- a sheet as it is seen from outside: across, down, and how far out
local laidOver: Seen, laidUnder: Seen = { x = {}, y = {}, z = {} }, { x = {}, y = {}, z = {} }

local function look(into: Seen, pos: { vector }, count: number, right: vector, down: vector, out: vector)
	for i = 1, count do
		into.x[i], into.y[i], into.z[i] = vector.dot(pos[i], right), vector.dot(pos[i], down), vector.dot(pos[i], out)
	end
end

-- For every triangle of `sheet` that covers a point of `points`: visit(point, corners a b c, their shares).
-- Points and cells that lie further in than `least` are left out: the far side of a skirt is not looked at.
local near: { number }, inCell: { number } = {}, {}
local function covering(sheet: Seen, cols: number, rows: number, points: Seen, first: number, count: number, least: number, visit: (number, number, number, number, number, number, number) -> ())
	local X, Y, Z, px, py, pz = sheet.x, sheet.y, sheet.z, points.x, points.y, points.z
	local many = 0
	for n = first, count do
		if pz[n] >= least then
			many += 1
			near[many] = n
		end
	end
	for row = 1, rows - 1 do
		for col = 1, cols - 1 do
			local a = (row - 1) * cols + col
			local b, c, d = a + 1, a + cols, a + cols + 1
			if math.max(Z[a], Z[b], Z[c], Z[d]) < least then continue end
			local left, right = math.min(X[a], X[b], X[c], X[d]), math.max(X[a], X[b], X[c], X[d])
			local top, low = math.min(Y[a], Y[b], Y[c], Y[d]), math.max(Y[a], Y[b], Y[c], Y[d])
			local found = 0
			for m = 1, many do
				local n = near[m]
				local x = px[n]
				if x >= left and x <= right then
					local y = py[n]
					if y >= top and y <= low then
						found += 1
						inCell[found] = n
					end
				end
			end
			if found == 0 then continue end
			for half = 1, 2 do
				local i, j, k = if half == 1 then a else d, if half == 1 then b else c, if half == 1 then c else b
				local ux, uy, vx, vy = X[j] - X[i], Y[j] - Y[i], X[k] - X[i], Y[k] - Y[i]
				local area = ux * vy - uy * vx
				if math.abs(area) < 1e-4 then continue end -- seen edge on, or a closed vent
				for m = 1, found do
					local n = inCell[m]
					local x, y = px[n] - X[i], py[n] - Y[i]
					local s, t = (x * vy - y * vx) / area, (ux * y - uy * x) / area
					if s >= 0 and t >= 0 and s + t <= 1 then visit(n, i, j, k, 1 - s - t, s, t) end
				end
			end
		end
	end
end

-- Lays a sheet over the one worn under it: wherever the two cover each other, seen along `out`, `pos` ends up at least `gap`
-- outside `under`, between the points as well as at them. The pinned row stays. `lift` is how far out each point was laid a frame
-- ago and is written anew; `keep` is the share of it that remains, so the sheet does not beat with the skirt at every stride.
function ClothSolver.lay(pos: { vector }, cols: number, rows: number, under: { vector }, underCols: number, underRows: number, right: vector, down: vector, out: vector, gap: number, lift: { number }, keep: number)
	local count, beneath = cols * rows, underCols * underRows
	look(laidOver, pos, count, right, down, out)
	look(laidUnder, under, beneath, right, down, out)
	local Z, low = laidOver.z, laidUnder.z
	local least = math.huge
	for i = 1, count do
		lift[i] = if i > cols then (lift[i] or 0) * keep else 0
		least = math.min(least, Z[i] - gap)
	end
	covering(laidUnder, underCols, underRows, laidOver, cols + 1, count, least, function(n, i, j, k, a, b, c)
		lift[n] = math.max(lift[n], low[i] * a + low[j] * b + low[k] * c + gap - Z[n])
	end)
	covering(laidOver, cols, rows, laidUnder, 1, beneath, least, function(n, i, j, k, a, b, c)
		local short = low[n] + gap - (Z[i] + lift[i]) * a - (Z[j] + lift[j]) * b - (Z[k] + lift[k]) * c
		if short > 0 then
			short /= a * a + b * b + c * c
			lift[i] += short * a
			lift[j] += short * b
			lift[k] += short * c
		end
	end)
	for i = cols + 1, count do -- a point does not stand out alone: it takes the ones beside, above and below along
		local col = (i - 1) % cols
		local beside = if col > 0 and col < cols - 1 then (lift[i - 1] + lift[i + 1]) * 0.5 else 0
		local along = if i > cols and i <= count - cols then (lift[i - cols] + lift[i + cols]) * 0.5 else lift[i - cols]
		lift[i] = math.max(lift[i], beside, along)
	end
	for i = cols + 1, count do
		if lift[i] > 0 then pos[i] += out * lift[i] end
	end
end

]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ClothData', hunks = { { [=[
Cape = { Mesh = "Cape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "CoatSkirt"]=], [=[
Cape = { Mesh = "Cape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
FoldedCape = { Mesh = "FoldedCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ArmingSkirt"]=], [=[
FoldedCape = { Mesh = "FoldedCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
TornCape = { Mesh = "TornCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ArmingSkirtLong"]=], [=[
TornCape = { Mesh = "TornCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
ScarfCape = { Mesh = "ScarfCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "CaravanTunic"]=], [=[
ScarfCape = { Mesh = "ScarfCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
BearPelt = { Mesh = "BearPelt", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ClawCoat"]=], [=[
BearPelt = { Mesh = "BearPelt", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
WovenCape = { Mesh = "WovenCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "TuftedSkirt"]=], [=[
WovenCape = { Mesh = "WovenCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
LeafCape = { Mesh = "LeafCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "CinderRobe"]=], [=[
LeafCape = { Mesh = "LeafCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
RuledCape = { Mesh = "RuledCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "RuledRobe"]=], [=[
RuledCape = { Mesh = "RuledCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
FinCape = { Mesh = "FinCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "FinRobe"]=], [=[
FinCape = { Mesh = "FinCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
FlameCape = { Mesh = "FlameCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "EmberRobe"]=], [=[
FlameCape = { Mesh = "FlameCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
ClaimedCape = { Mesh = "ClaimedCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ClaimedSkirt"]=], [=[
ClaimedCape = { Mesh = "ClaimedCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
WindowCape = { Mesh = "WindowCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ArcadeRobe"]=], [=[
WindowCape = { Mesh = "WindowCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
StrapCape = { Mesh = "StrapCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "PorcelainSkirt"]=], [=[
StrapCape = { Mesh = "StrapCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
TrainCape = { Mesh = "TrainCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "TwigRobe"]=], [=[
TrainCape = { Mesh = "TrainCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
SpineCape = { Mesh = "SpineCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ShedSkirt"]=], [=[
SpineCape = { Mesh = "SpineCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
SunCape = { Mesh = "SunCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "SunSurcoat"]=], [=[
SunCape = { Mesh = "SunCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
OathCape = { Mesh = "OathCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "OathCoat"]=], [=[
OathCape = { Mesh = "OathCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
StormCape = { Mesh = "StormCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "TileSkirt"]=], [=[
StormCape = { Mesh = "StormCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
BoneCape = { Mesh = "BoneCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "BoneCoat"]=], [=[
BoneCape = { Mesh = "BoneCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
RuneCape = { Mesh = "RuneCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "BronzeCoat"]=], [=[
RuneCape = { Mesh = "RuneCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
LaurelCape = { Mesh = "LaurelCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "TonguedKilt"]=], [=[
LaurelCape = { Mesh = "LaurelCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
WolfPelt = { Mesh = "WolfPelt", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "WolfCoat"]=], [=[
WolfPelt = { Mesh = "WolfPelt", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
AlphaPelt = { Mesh = "AlphaPelt", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "AlphaCoat"]=], [=[
AlphaPelt = { Mesh = "AlphaPelt", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
MendedCloak = { Mesh = "MendedCloak", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "GrudgeSkirt"]=], [=[
MendedCloak = { Mesh = "MendedCloak", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
LeafCloak = { Mesh = "LeafCloak", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "AshRobe"]=], [=[
LeafCloak = { Mesh = "LeafCloak", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
TornScarf = { Mesh = "TornScarf", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ObsidianDexSkirt"]=], [=[
TornScarf = { Mesh = "TornScarf", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
LeafMantle = { Mesh = "LeafMantle", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "MithralArcaneSkirt"]=], [=[
LeafMantle = { Mesh = "LeafMantle", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
LeafTrain = { Mesh = "LeafTrain", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "KingRobe"]=], [=[
LeafTrain = { Mesh = "LeafTrain", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
WyrmTail = { Mesh = "WyrmTail", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "WyrmCoat"]=], [=[
WyrmTail = { Mesh = "WyrmTail", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
SealCape = { Mesh = "SealCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "SealCoat"]=], [=[
SealCape = { Mesh = "SealCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
FurMantle = { Mesh = "FurMantle", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ScaleCoat"]=], [=[
FurMantle = { Mesh = "FurMantle", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = true]=] }, { [=[
	Tabard = { Mesh = "Tabard", Hold = 20, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Front", Thin = true,]=], [=[
	Tabard = { Mesh = "Tabard", Hold = 20, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Front", Thin = true, Over = true,]=] }, { [=[
	BackTabard = { Mesh = "BackTabard", Hold = 20, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Back", Thin = true,]=], [=[
	BackTabard = { Mesh = "BackTabard", Hold = 20, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Back", Thin = true, Over = true,]=] }, { [=[
	FoldedTabard = { Mesh = "FoldedTabard", Hold = 20, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Front", Thin = true,]=], [=[
	FoldedTabard = { Mesh = "FoldedTabard", Hold = 20, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Front", Thin = true, Over = true,]=] }, { [=[
LadyGown = { Mesh = "LadyGown", Hold = 90,]=], [=[
LadyGown = { Mesh = "LadyGown", Hold = 90, Thick = 0.25,]=] }, { [=[
Over: string?]=], [=[
Over: boolean?, Thick: number?]=] }, { [=[
		-- Over: a cloth kind worn under this one on the same body; this one is kept outside it.]=], [=[
		-- Over: it is worn over the skirt (Ring, Legs) of the same body, whichever that is, and always drawn outside it.
		-- Thick: studs its mesh stands out beyond its points (two layers sewn into one), added to that room.]=] }, { [=[
	OverRadius = 0.24, -- studs an outer cloth keeps from each point of the cloth under it]=], [=[
	OverGap = 0.18, OverSink = 0.8, -- studs a cloth is drawn outside the skirt it is worn over; seconds in which it sinks back after the skirt has lifted it]=] }, { [=[
	LimbFade = 0.45, -- studs beside a limb over which its push on a cloth with Hold fades
]=], [=[
	LimbFade = 0.45, -- studs beside a limb over which its push on a cloth with Hold fades
	GroundGap = 0.12, GroundSteep = 0.5, GroundSpread = 0.2, -- studs cloth stays above the ground it lies on; a steeper face than this (its way up, Y) is a wall, not ground; the share of a skirt too long for its height that goes outward, the rest lies in folds
	GroundTumble = 0.35, GroundSink = 3, GroundRise = 0.25, -- from this share of tipping over the ground drops away by so many studs, and takes so many seconds to come back
]=] }, { [=[
	Thin = { Gravity = 95, Damping = 4, Drag = 1.2 } :: { [string]: number },
]=], [=[
	Thin = { Gravity = 95, Damping = 4, Drag = 1.2 } :: { [string]: number },
	-- Under water (the wearer's attribute WaterAttribute): nearly weightless, it streams after the swimmer and settles slowly. Only what differs.
	Water = { Gravity = 9, Damping = 2.2, Drag = 3.4, Bend = 0.6 } :: { [string]: number },
	WaterAttribute = "SeaSwim", WaterTime = 0.5, -- seconds in which water takes hold of a cloth, and lets go of it
	WaterHold = 0.12, WaterFollow = 14, -- the share of Kinds[..].Hold that is left there; Follow, there
	WaterLean = 180, WaterLimbHold = 0.4, -- and for a cloak on an arm: its Lean there, and the share of its Hold
	WaterSway = 1.3, -- studs a second the water moves by itself, to and fro
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CombatServer', hunks = { { [=[
-
local GRIP_OFFSET = KIN.GRIP
local SHIELD_C0]=], [=[
-
local SHIELD_C0]=] }, { [=[
	local c0 = GRIP_OFFSET * (def and]=], [=[
	local c0 = KIN.shown(def, hand.Size.Z) * (def and]=] }, { [=[
heavy, ACFG.Feel.HitStop.block)]=], [=[
heavy, ACFG.Feel.HitStop.block, a.hits[target])]=] }, { [=[
stop = stop, charge = a.charge or 0 })]=], [=[
stop = stop, charge = a.charge or 0, frame = a.hits[target] })]=] }, { [=[
local function sweep(f, a, f0, f1, t)
	local clip, move = a.clip, a.move
	local path = clip.hit or clip -- a finished clip carries the path that wounds apart from what is shown
	local rig = a.rig
	local rootCF = f.root.CFrame
]=], [=[
-- An attack out of a run: the attacker's own body reaches the server Net.BodyDelay late, so its lunge is still on the way when the blow
-- falls and a hit they see would miss. The place it strikes from is moved ahead by the part of the clip's own lunge that is
-- still on the way. Nothing here comes from the client, and it is never more than that lunge or Net.LeadMax.
local leadParams = RaycastParams.new()
leadParams.FilterType = Enum.RaycastFilterType.Exclude
local function fighterChars()
	local chars = {}
	for _, other in pairs(fighters) do table.insert(chars, other.char) end
	return chars
end
local function leadRoom(f, a, look)
	local track = (a.clip.hit or a.clip).move or a.clip.move
	if not (f.player and a.move.kind == "sprint" and track) then return 0 end
	if f.root.AssemblyLinearVelocity:Dot(look) < ACFG.Net.LeadSpeed then return 0 end -- it stands: nothing is on the way
	leadParams.FilterDescendantsInstances = fighterChars()
	local wall = workspace:Raycast(f.root.Position, look * (ACFG.Net.LeadMax + 1.3), leadParams)
	return wall and math.max(0, wall.Distance - 1.3) or ACFG.Net.LeadMax, track
end
-- never nearer to a target than the lunge itself would end (AnimConfig.Step)
local function leadTo(a, from, look, lead, pos)
	local gap = ACFG.stepGap(a.move, a.rig.body)
	local off = pos - from
	local ahead = off:Dot(look)
	local beside = (Vector3.new(off.X, 0, off.Z) - look * ahead).Magnitude
	if ahead <= 0 or beside >= gap then return lead end
	return math.min(lead, math.max(0, ahead - math.sqrt(gap * gap - beside * beside)))
end

-- A falling body is late as well, and a blow that lands on their screen would pass overhead. It is
-- moved down by the fall that is still on the way, never through the ground and never more than Net.DropMax.
local function dropRoom(f, a)
	if not f.player then return 0 end
	local late = ACFG.Net.BodyDelay
	local fall = workspace.Gravity * late * late / 2 - f.root.AssemblyLinearVelocity.Y * late
	if fall <= 0 then return 0 end
	leadParams.FilterDescendantsInstances = fighterChars()
	local stand = f.hum.HipHeight + f.root.Size.Y / 2
	local ground = workspace:Raycast(f.root.Position, Vector3.yAxis * -(ACFG.Net.DropMax + stand), leadParams)
	return math.min(fall, ACFG.Net.DropMax, ground and math.max(0, ground.Distance - stand) or math.huge)
end

local function sweep(f, a, f0, f1, t)
	local clip, move, look = a.clip, a.move, f.root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z).Unit
	local path = clip.hit or clip -- a finished clip carries the path that wounds apart from what is shown
	local rig = a.rig
	local rootCF = f.root.CFrame
]=] }, { [=[
	-- eight samples a frame: a great blade crosses its whole arc in a frame or two
	local steps = math.clamp(math.ceil((f1 - f0) * 8), 1, 32)
	local prevTip
	for i = 0, steps do
		local fr = f0 + (f1 - f0) * i / steps
		local pose, roll, yaw = CLIPS.sample(path, fr, scratch)
]=], [=[
	-- eight samples a frame: a great blade crosses its whole arc in a frame or two
	local steps = math.clamp(math.ceil((f1 - f0) * 8), 1, 32)
	local prevTip
	local room, track = leadRoom(f, a, look)
	rootCF -= Vector3.yAxis * dropRoom(f, a)
	for i = 0, steps do
		local fr = f0 + (f1 - f0) * i / steps
		local pose, roll, yaw = CLIPS.sample(path, fr, scratch)
]=] }, { [=[
			base = blade.grip.Position + blade.axis * math.min(0.5, (tip - blade.grip.Position).Magnitude)
		end
		local wb, wt = rootCF * base, rootCF * tip
		for idx = #cands, 1, -1 do
			local target = cands[idx]
			local pos = rewind > 0.001 and posAt(target, t - rewind) or target.root.Position
			local gap = gapTo(target, pos, wb, wt)
			if gap > 0 and prevTip then gap = gapTo(target, pos, prevTip, wt) end -- the path of the point between samples
			if gap <= 0 then
]=], [=[
			base = blade.grip.Position + blade.axis * math.min(0.5, (tip - blade.grip.Position).Magnitude)
		end
		local wb, wt = rootCF * base, rootCF * tip
		local lead = room > 0 and math.clamp(CLIPS.track(track, fr) - CLIPS.track(track, fr - ACFG.Net.BodyDelay * FPS * a.rate), 0, room) or 0
		for idx = #cands, 1, -1 do
			local target = cands[idx]
			local pos = rewind > 0.001 and posAt(target, t - rewind) or target.root.Position
			if lead > 0 then pos -= look * leadTo(a, rootCF.Position, look, lead, pos) end -- (the target nearer is the attacker further)
			local gap = gapTo(target, pos, wb, wt)
			if gap > 0 and prevTip then gap = gapTo(target, pos, prevTip, wt) end -- the path of the point between samples
			if gap <= 0 then
]=] }, { [=[
	return f.hum.FloorMaterial == Enum.Material.Air
end
]=], [=[
	return f.hum.FloorMaterial == Enum.Material.Air or f.root.AssemblyLinearVelocity.Y > 20 -- (a jump, before the floor is known to be gone)
end
]=] }, { [=[
	local t = now()
	if f.state ~= "idle" or f.blocking then
		-- an input made]=], [=[
	local t = now()
	-- whether they are in the air is the attacker's word, their body gets here later; the blow counts only once it was seen in the air
	local inAir = f.saysAir
	f.saysAir = nil
	if inAir == nil then inAir = airborne(f) end
	if f.state ~= "idle" or f.blocking then
		-- an input made]=] }, { [=[
		if airborne(f) and set.Air then
			slot = "Air"]=], [=[
		if inAir and set.Air then
			slot = "Air"]=] }, { [=[
		if airborne(f) and set.Air then slot = "Air" end
]=], [=[
		if inAir and set.Air then slot = "Air" end
]=] }, { [=[
		canCharge = move.charge ~= nil and clip.marks.ChargeAt ~= nil,
]=], [=[
		canCharge = move.charge ~= nil and clip.marks.ChargeAt ~= nil,
		unseen = slot == "Air" and not airborne(f) or nil,
]=] }, { [=[
	local frame = (t - a.t0) * FPS * a.rate
	local marks = clip.marks
]=], [=[
	local frame = (t - a.t0) * FPS * a.rate
	local marks = clip.marks
	if a.unseen and airborne(f) then a.unseen = nil end
]=] }, { [=[
		else
			sweep(f, a, a.lastFrame]=], [=[
		elseif not a.unseen then
			sweep(f, a, a.lastFrame]=] }, { [=[
		if action == "Heavy" then f.heavyHeld = arg == true end
]=], [=[
		if action == "Heavy" then f.heavyHeld = arg == true end
		if type(arg2) == "boolean" then f.saysAir = arg2 end
]=] }, { [=[
	char:GetAttributeChangedSignal("SkillRunMul"):Connect(function() updateSpeed(f) end) -- [ElysiumSkills] Dexterity run speed
]=], [=[
	char:GetAttributeChangedSignal("WadeMul"):Connect(function() updateSpeed(f) end) -- [ElysiumDeep] slower in deep water, set by DiveService
	char:GetAttributeChangedSignal("SkillRunMul"):Connect(function() updateSpeed(f) end) -- [ElysiumSkills] Dexterity run speed
]=] }, { [=[
		if f.atk and not f.atk.freed then speed *= ACFG.Input.AttackMove end
]=], [=[
		speed *= f.char:GetAttribute("WadeMul") or 1 -- [ElysiumDeep] deep water holds the legs, set by DiveService
		if f.atk and not f.atk.freed then speed *= ACFG.Input.AttackMove end
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.MenuClient', hunks = { { [=[
	UI.choice("Menu camera", { { "Drift", true }, { "Still", false } }, UI.Settings.MenuMotion, function(v)
		UI.setSetting("MenuMotion", v)
	end, { LayoutOrder = 12, Parent = side })
]=], [=[
	UI.choice("Menu camera", { { "Drift", true }, { "Still", false } }, UI.Settings.MenuMotion, function(v)
		UI.setSetting("MenuMotion", v)
	end, { LayoutOrder = 12, Parent = side })
	-- read by TravelCam: the view opens up while you roam, never in a fight
	if game:GetService("Lighting"):GetAttribute("TravelCam") == 1 then
		UI.choice("Roaming camera", { { "Wide", true }, { "Close", false } }, UI.Settings.TravelCamera ~= false, function(v)
			UI.setSetting("TravelCamera", v)
		end, { LayoutOrder = 12, Parent = side })
	end
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
-- [ElysiumCombat] shows your attacks as a fighter of this level would make them (nil = your own level). Looks only
]=], [=[
-- [ElysiumDeep] the two rules of the sea that can be switched: sliding down a steep deck (on = true or false), and the share of the speed that the deepest wading costs
handlers.SeaRule = function(_, which, value)
	local RS = game:GetService("ReplicatedStorage")
	if which == "slide" and type(value) == "boolean" then
		RS:SetAttribute("DeckSlide", value)
		return { ok = true, msg = if value then "A steep deck makes you slide." else "Nobody slides on a deck." }
	elseif which == "wade" and type(value) == "number" and value == value then
		RS:SetAttribute("WadeSlow", math.clamp(value, 0, 0.6))
		return { ok = true, msg = ("Deep water costs %d%% of the speed."):format(math.round(RS:GetAttribute("WadeSlow") * 100)) }
	end
	return { ok = false, msg = "Unknown rule." }
end

-- [ElysiumCombat] shows your attacks as a fighter of this level would make them (nil = your own level). Looks only
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
	-- [ElysiumMagic] every spell in SpellData is listed here by itself
]=], [=[
	-- [ElysiumDeep] rules of the sea, for everybody on this server until it closes
	row(tl, "Sliding on a steep deck", nil, "WITHOUT A HOLD YOU SLIP TO THE RAIL", {
		{ text = "On", width = 64, onClick = function() call("SeaRule", "slide", true) end },
		{ text = "Off", width = 64, onClick = function() call("SeaRule", "slide", false) end },
	}, 5)
	row(tl, "Slower in deep water", nil, "WHAT WADING UP TO THE CHEST COSTS", {
		{ text = "Off", width = 64, onClick = function() call("SeaRule", "wade", 0) end },
		{ text = "20%", width = 64, onClick = function() call("SeaRule", "wade", 0.2) end },
		{ text = "40%", width = 64, onClick = function() call("SeaRule", "wade", 0.4) end },
	}, 6)
	-- [ElysiumMagic] every spell in SpellData is listed here by itself
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("MovementInstallBackup") or Instance.new("Folder")
backup.Name = "MovementInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("MovementInstallReport") or Instance.new("StringValue")
rv.Name = "MovementInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[MovementInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


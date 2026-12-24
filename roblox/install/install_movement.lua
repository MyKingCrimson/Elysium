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
	sx: number, sz: number, su: number, st: number, len: number, -- where that step began, its seconds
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
		step = -1, sx = 0, sz = 0, su = 0, st = 0, len = 0.2, due = 0 }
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
					ft.sx, ft.sz, ft.su, ft.st = ft.x, ft.z, ft.up, ft.toe
				end
				ft.due = 0
			end
			if ft.step >= 0 then
				ft.step = math.min(1, ft.step + dt / ft.len)
				local k = smooth(ft.step)
				ft.x, ft.z = ft.sx + (hx - ft.sx) * k, ft.sz + (hz - ft.sz) * k
				local dx, dz = hx - ft.sx, hz - ft.sz
				local far = math.min(1, math.sqrt(dx * dx + dz * dz) / sc)
				local arc = math.sin(math.pi * ft.step ^ 0.85)
				ft.up = ft.su * (1 - k) + (FC.StepLift + FC.StepLiftFar * far) * arc
				ft.toe = ft.st * (1 - smooth(ft.step * 1.6)) + (10 + 16 * far) * math.sin(math.pi * math.min(1, ft.step * 1.5))
				ft.yaw += wrap(f.face - ft.yaw) * (1 - math.exp(-16 * dt))
				if ft.step > 0.4 and not ft.sampled then sample(ft, f, hx, hz) end
				if ft.step >= 1 then
					ft.step, ft.down, ft.due, ft.up, ft.toe = -1, true, 0, 0, 0
					ft.yaw = f.face
					say(f, ft, "step", 0.2 + 0.15 * far)
				end
			else
				local settle = 1 - math.exp(-14 * dt)
				ft.up -= ft.up * settle
				ft.toe -= ft.toe * settle
				local dx, dz = hx - ft.x, hz - ft.z
				local off = math.sqrt(dx * dx + dz * dz) / sc
				local turned = math.abs(wrap(f.face - ft.yaw))
				local tidy = off > FC.Tidy or turned > FC.TidyTurn
				ft.due = if tidy then ft.due + dt else 0
				local must = off > FC.Off or turned > FC.OffTurn
				local waits = other.step >= 0 and other.step < 0.75 and off < FC.OffBoth
				if (must or ft.due > FC.TidyAfter) and not waits then
					ft.step, ft.down, ft.sampled = 0, false, false
					ft.len = FC.StepTime * (if off > FC.OffBoth or turned > 1.4 then 0.7 else 1)
					ft.sx, ft.sz, ft.su, ft.st = ft.x, ft.z, ft.up, ft.toe
				end
				if w.homeUp > 0 then ft.up = math.max(ft.up, w.homeUp) end
			end
		end
		local k = 1 - math.exp(-(if ft.down then 30 else 16) * dt)
		ft.load += ((if ft.down then 1 else 0) - ft.load) * k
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
local function smooth(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
local TAU = math.pi * 2
local function wrapDeg(a) return (a + 180) % 360 - 180 end

---------------------------------------------------------------------------
-- CARRY POSES: the upper body while travelling with a weapon out of guard.
]=], [=[
local function smooth(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
local TAU = math.pi * 2
local function wrapDeg(a) return (a + 180) % 360 - 180 end
local function wrapRad(a) return (a + math.pi) % TAU - math.pi end

---------------------------------------------------------------------------
-- CARRY POSES: the upper body while travelling with a weapon out of guard.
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
		pkState = nil, pkT = 0, pkW = 0,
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
	{ 64, -84, 4, -34, -10, -42, -7, 52, 8, 78, -46, 12, 58 },
	{ 74, -80, 0, -32, -34, -40, -3, 58, 16, 70, -50, 24, 46 },
	{ 62, -52, -12, -30, -58, -34, 5, 46, 34, 48, -34, 42, 34 },
	{ 44, -28, -8, -18, -68, -28, 1, 36, 44, 40, -14, 46, 36 },
	{ 27, -17, 5, -4, -66, -22, -5, 28, 36, 44, -8, 34, 44 },
	{ 24, -26, 0, 2, -58, -20, -10, 52, 62, 34, 28, 66, 36 },
}
local HOP = {
	{ -6, -8, -40, -10, -6, -42, 5, 96, 12, 34, 84, 14, 40 },
	{ 26, -50, -26, 10, -40, -34, 3, 92, 22, 36, 76, 24, 42 },
	{ 38, -58, -16, 22, -54, -24, -4, 62, 34, 40, 50, 36, 44 },
	{ 28, -38, -8, 14, -38, -14, -3, 38, 44, 38, 30, 46, 40 },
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
	if own then return 34 + 26 * c, 34 - 6 * c, 48 + 14 * c, 12 end -- fingertips along the stone
	return -14 - 40 * c, 26 + 8 * c, 74 - 16 * c, 0 -- the free arm drives against the leading leg
end
MOVES.wallrun.trail = function(u, own) -- a blade in each hand: low and back, clear of the stone
	local c = math.cos(u * TAU) * (own and 1 or -1)
	return -34 + 10 * c, own and 6 or 22, 40 + 6 * c, 196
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
			if m.swing and (not blade or bladeL == true and bladeR and m.trail) then
				local x, z, e, h = m.swing(u, own)
				if blade then x, z, e, h = m.trail(u, own) end
				put(out, side .. "S", x, 0, z * sg)
				put(out, side .. "E", e, 0, 0)
				put(out, side .. "W", h, 0, 0)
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
--       combat layer adds under this pose: the feet are solved for the sum;
--     feet = { R = { x, z }, L = { x, z } } where the stance's ankles stand;
--     quiet = 0..1, how far a clip owns the hips and legs; upper = share of this pose the torso keeps;
--     guard = bool (ready stance: a light bounce, no gestures), scale = leg length over a stock body's }
-- Returns pose { key = { x, y, z } }, rootDrop (studs), weights
--   { move, run, air, full (a dash pose owns the whole body), phase, land,
]=], [=[
--       combat layer adds under this pose: the feet are solved for the sum;
--     feet = { R = { x, z }, L = { x, z } } where the stance's ankles stand;
--     quiet = 0..1, how far a clip owns the hips and legs; upper = share of this pose the torso keeps;
--     ground = fn(x, z, y) -> how much higher than y (its root) the body would stand there, normal; nil: flat floor (near characters only);
--     onFoot = fn(side, x, z, y, "step" | "push" | "land" | "skid" | "slide", strength 0..1), world studs, y as a root height;
--     skirt = bool (a long stiff skirt: see L.skirt);
--     guard = bool (ready stance: a light bounce, no gestures), scale = leg length over a stock body's }
-- Returns pose { key = { x, y, z } }, rootDrop (studs), weights
--   { move, run, air, full (a dash pose owns the whole body), phase, land,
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
			FOOT.touch(fw, fall, moving)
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
]=], [=[
	local g = gaitAt(st.speed)
	local cadMul, bobMul, leanMul, armMul = 1, 1, 1, 1
	if fl then cadMul, bobMul, leanMul, armMul = fl.cadence, fl.bob, fl.lean, fl.arm end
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
	local swayX, swayZ = g.sway * mid * w * (1 - 0.6 * sa), 0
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
	local pushF = math.clamp(-(fw.leanX * fr.bx + fw.leanZ * fr.bz), -WT.LeanMost, WT.LeanMost) * free
	local pushR = math.clamp(fw.leanX * fr.rx + fw.leanZ * fr.rz, -WT.LeanSide, WT.LeanSide) * free
	local lagHip, lagChest = math.deg(wrapRad(fw.hip - fr.yaw)) * free, math.deg(wrapRad(fw.chest - fw.hip)) * free
	add(pose, "R", 0, lagHip, 0, 1)
	add(pose, "W", 0, lagChest, 0, 1)
	local across = math.cos(math.rad(lagHip))
	add(pose, "R", -lean * 0.6 - pushF * 0.6, 0, -pushR * 0.75 * across - s * 4 * w, 1)
	add(pose, "W", -lean * 0.4 - pushF * 0.4 + 2 * twice * run * w, 0, -pushR * 0.2 * across - s * 2 * w, 1)
	local most = WT.ShiftMost
	swayX += math.clamp((fw.shiftX * fr.rx + fw.shiftZ * fr.rz) / scale, -most, most) * free
	swayZ += math.clamp((fw.shiftX * fr.bx + fw.shiftZ * fr.bz) / scale, -most, most) * free

	-- arms: opposite arm and leg, a beat behind them; elbows fold as the pace rises -------
	local sw = carry and carry.swing or NONE
	local rArm = (armed == "none" and 1 or (carry and sw[1] or 0.25))
	local lArm = (armed == "two" and 0.2 or (carry and sw[2] or 1))
	local aR, eR = math.sin(p - LC.ArmLag), math.sin(p - LC.ArmLag * 2)
	local wa = going * (1 - st.airArm) -- (falling out of a jump they come back to the swing in their own time)
	local armAmp = g.arm * wa * armMul * lerp(1, BP.arm, back) * lerp(1, 0.55, sa)
	local elbow = g.elbow * wa * lerp(1, 0.75, sa)
	-- (the arm swings further back than forward at the elbow's height: the hand travels a curve)
	add(pose, "RS", -armAmp * aR - 5 * run * wa, 0, (6 - 5 * math.max(0, -aR) * run) * wa, rArm)
	add(pose, "LS", armAmp * aR - 5 * run * wa, 0, -(6 - 5 * math.max(0, aR) * run) * wa, lArm)
	add(pose, "RE", elbow - (10 + 12 * run) * eR * wa, 0, 0, rArm)
	add(pose, "LE", elbow + (10 + 12 * run) * eR * wa, 0, 0, lArm)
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
	if idle > 0.95 and not full_.guard and fw.R.step < 0 and fw.L.step < 0 then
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
		local mineR, mineL = armed == "none" and 1 or 0.2, armed == "two" and 0 or 1
		-- the arm across from the leading leg goes forward with it
		local rA, lA = st.lead > 0 and 11 or 8, st.lead > 0 and 8 or 11
		add(pose, "RS", q[rA] + r2, 0, q[rA + 1] + r1, aa * mineR)
		add(pose, "RE", q[rA + 2], 0, 0, aa * mineR)
		add(pose, "LS", q[lA] - r2, 0, -q[lA + 1] + r1, aa * mineL)
		add(pose, "LE", q[lA + 2], 0, 0, aa * mineL)
	end

	-- landings: the knees give, the chest and the arms come after, then all of it rises again --
	local dip = math.clamp(fw.dip, -0.1, WT.DipDeep) * free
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
]=], [=[
		end
		st.pkT += dt
	end
	-- (eased at both ends: no limb starts or stops with a jerk)
	st.pkW = math.clamp((st.pkW or 0) + (pk and dt / 0.12 or -dt / 0.2), 0, 1)
	if st.pkW <= 0 and not pk then st.pkState = nil end
	if st.pkState and st.pkW > 0 then
		local pw = smooth(st.pkW)
		st.pkLean = approach(st.pkLean or 0, math.deg(type(opts) == "table" and tonumber(opts.lean) or 0), 14, dt)
		local shownPose = st.pkShown
		local d
		local m, mir, u = parkourMove(st.pkState, st.pkT or 0, st.pkFrom)
		if m then
			d = readMove(shownPose, m, u, mir, bladeR, bladeL) * scale
			soften(st.pkArms, shownPose, dt, st.pkT <= dt * 1.5)
			if st.pkState == "slide" then
				st.rasp = (st.rasp or 0) - dt
				if onFoot and pk == "slide" and st.rasp <= 0 then
					st.rasp = 0.07
					onFoot(1, at.X, at.Z, at.Y, "slide", 0.8)
				end
				-- the ground rattles through the body
				local rt = st.pkT * 23
				d += 0.03 * math.sin(rt)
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
	if spots then own = math.max(own, spotK) end
]=] }, { [=[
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
]=], [=[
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
			local half = lerp(0.48, 0.4, run) * sg
			wish.x, wish.z, wish.up, wish.toe, wish.u, wish.ahead = half * cy + alongX * ahead, -half * sy + alongZ * ahead, up, toe, u, ahead
			wish.homeX, wish.homeZ = home[1] + wide * sg, home[2] + (sg > 0 and -0.5 or 0.42) * split
			wish.homeUp = sg > 0 and stepR or stepL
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
		end
	end
	-- head stabilisation: the neck takes back a share of what the body below it does
]=] }, { [=[
	-- and the share fades with `full` instead of switching, so the head never snaps as a move ends
	local hs = LC.HeadStable * (1 - full)
	local rx, ry, rz = wrapDeg(r[1]) * (1 - full), wrapDeg(r[2]), wrapDeg(r[3])
	add(pose, "N", -(rx + wst[1]) * hs, -(ry + wst[2]) * (hs + 0.1) + headLook, -(rz + wst[3]) * hs * 0.85, 1)

	weightsOut.move = math.max(move, dw)
	weightsOut.run = run
]=], [=[
	-- and the share fades with `full` instead of switching, so the head never snaps as a move ends
	local hs = LC.HeadStable * (1 - full)
	local rx, ry, rz = wrapDeg(r[1]) * (1 - full), wrapDeg(r[2]), wrapDeg(r[3])
	add(pose, "N", -(rx + wst[1]) * hs, math.clamp(-(ry + wst[2]) * (hs + 0.1), -70, 70) + headLook, -(rz + wst[3]) * hs * 0.85, 1)

	weightsOut.move = math.max(move, dw)
	weightsOut.run = run
]=] }, { [=[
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
table.insert(PATCHES, { path = 'ReplicatedStorage.AnimConfig', hunks = { { [=[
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
]=], [=[
	-- The hips: sink and bob in studs (bob > 0 rises over the standing leg, < 0 drops
	-- into it), sway in studs over the standing foot, roll and twist in degrees.
	Gaits = {
		walk = { speed = 8, cadence = 1.95, duty = 0.56, lift = 0.24, toe = 36, strike = 16, sink = 0.13, bob = 0.06, sway = 0.12, roll = 4, twist = 8, lean = 3, arm = 26, elbow = 16 },
		jog = { speed = 14, cadence = 2.3, duty = 0.37, lift = 0.62, toe = 48, strike = 5, sink = 0.14, bob = -0.1, sway = 0.07, roll = 4, twist = 10, lean = 7, arm = 38, elbow = 66 },
		run = { speed = 19, cadence = 2.5, duty = 0.29, lift = 0.92, toe = 56, strike = 2, sink = 0.15, bob = -0.15, sway = 0.045, roll = 4, twist = 12, lean = 10, arm = 50, elbow = 82 },
		sprint = { speed = 26, cadence = 2.8, duty = 0.24, lift = 1.12, toe = 62, strike = -4, sink = 0.17, bob = -0.17, sway = 0.03, roll = 3.5, twist = 15, lean = 15, arm = 62, elbow = 92 },
	},
	MaxContact = 2.35, -- studs a planted foot may pass under the body: the legs reach no further
	FootFront = 0.45, -- share of that in front of the hips at landing
	Backpedal = { stride = 0.72, lean = -4, arm = 0.45 }, -- multipliers on the gait when moving backwards
	Strafe = { stride = 0.5, open = 38 }, -- sideways steps: shorter, with the hips opened this far toward the way you go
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
		Tidy = 0.12, TidyTurn = 0.2, TidyAfter = 0.22, -- smaller gaps are closed after this many seconds
		GroundUp = 0.75, GroundDown = 0.6, PitchMost = 32, -- how far feet follow steps (body studs) and slopes (degrees)
		Turn = 30, -- degrees a planted foot may point away from the hips
	},
	-- Where the weight goes. Springs: rate (radians/s), damp (1 = no overshoot), kick per stud/s of change
	Weight = {
		LeanRate = 10, LeanDamp = 0.5, LeanKick = 8.5, LeanMost = 15, LeanSide = 13, -- degrees toward the push
		ShiftRate = 12, ShiftDamp = 0.55, ShiftKick = 0.24, ShiftMost = 0.32, -- studs the hips trail
		DipRate = 14, DipDamp = 0.55, DipKick = 0.24, DipMoving = 0.3, DipMost = 100, DipDeep = 0.95, -- knees under a landing
		HipRate = 17, ChestRate = 25, AimRate = 45, TurnDamp = 0.8, HipMost = 1.75, TwistMost = 0.8, -- turning: head, chest, then hips
		JoltMost = 14, AirGrip = 0.12, -- a bigger change of speed in one frame is no push of the legs
		StairRate = 11, StairMost = 0.55,
	},
	Skid = { speed = 17, brake = 90 }, -- slowing this hard from this pace scrapes the ground
	Breath = { after = 3, calm = 7 }, -- seconds of sprinting until it is heard in the chest, seconds to calm down
	MoveArms = 42, -- how closely the arms follow a finished dash or parkour move (per second)
	HeadStable = 0.6, -- share of the body's lean and twist the neck takes back out
	-- build flavour: subtle multipliers by the character's Build attribute
	Flavour = {
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Parkour', hunks = { { [=[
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
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.ParkourClient', hunks = { { [=[
local lastJumpAt = 0
local autoRotate, holding = true, false
local camRoll, fovExtra = 0, 0

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function unit(v) local m = v.Magnitude return m > 1e-4 and v / m or Vector3.zero, m end
]=], [=[
local lastJumpAt = 0
local autoRotate, holding = true, false
local camRoll, fovExtra = 0, 0
local camDip, camDipV = 0, 0
local jumped, wantJump = false, 0 -- left the ground by a jump; a jump asked for just before landing

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function unit(v) local m = v.Magnitude return m > 1e-4 and v / m or Vector3.zero, m end
]=] }, { [=[
	return true
end

-- jump: kick-off, air dash, or out of a slide -----------------------------------
local function onJump()
	if not (root and hum) or not free() then return end
]=], [=[
	return true
end

-- a plain jump, made here when the Humanoid itself would refuse it (just off an edge, just landed)
local function plainJump()
	if hum.JumpPower <= 0 and hum.JumpHeight <= 0 or not hum:GetStateEnabled(Enum.HumanoidStateType.Jumping) then return end
	jumped = true
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
end

-- jump: kick-off, air dash, or out of a slide -----------------------------------
local function onJump()
	if not (root and hum) or not free() then return end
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
]=], [=[
			end
			if slideWanted > 0 and (slideHeld or now - slideWanted <= CFG.SlideBuffer) then startSlide() end
			slideWanted = 0
			camDipV += math.clamp((fall - CFG.Camera.DipFrom) * CFG.Camera.Dip, 0, 0.5) * CFG.Camera.DipRate * 3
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
		if now < dashHoldUntil and vel.Y < 0 and state == nil and not held then
			-- air dash: hold height while it lasts
			vel = Vector3.new(vel.X, 0, vel.Z)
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
end)

-- character ---------------------------------------------------------------------
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
local STYLES = require(ReplicatedStorage:WaitForChild("FightingStyles"))
local DEBUG = require(ReplicatedStorage:WaitForChild("WeaponDebug"))
local GHOSTS = require(ReplicatedStorage:WaitForChild("DashGhosts"))
-- riding poses, when the horse system is installed
local RIDING
do
]=], [=[
local STYLES = require(ReplicatedStorage:WaitForChild("FightingStyles"))
local DEBUG = require(ReplicatedStorage:WaitForChild("WeaponDebug"))
local GHOSTS = require(ReplicatedStorage:WaitForChild("DashGhosts"))
local FOOTFALL = require(ReplicatedStorage:WaitForChild("Footfall"))
-- riding poses, when the horse system is installed
local RIDING
do
]=] }, { [=[
---------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local LEGS = { RH = true, LH = true, RK = true, LK = true, RA = true, LA = true }
local clipScratch = {}
local scratchAngles = { 0, 0, 0 }
]=], [=[
---------------------------------------------------------------------------
local rayParams = RaycastParams.new()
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
local LEGS = { RH = true, LH = true, RK = true, LK = true, RA = true, LA = true }
local clipScratch = {}
local scratchAngles = { 0, 0, 0 }
]=] }, { [=[
			opts.baseR, opts.baseYaw, opts.sink = shown.R, yaw, cdrop
			opts.feet = set and set.Feet and (set.Feet[r.stance] or set.Feet.Guard) or nil
			opts.guard, opts.quiet, opts.upper = set ~= nil and not relaxed, math.max(r.legW, r.fullW), attackingNow and 0.35 or 1
			opts.scale = r.scale
			pose, drop, weights = LOCO.update(r.loco, dt, root, grounded, opts)
			local seat = hum.SeatPart
			if RIDING and seat and seat:GetAttribute("MountSeat") then
]=], [=[
			opts.baseR, opts.baseYaw, opts.sink = shown.R, yaw, cdrop
			opts.feet = set and set.Feet and (set.Feet[r.stance] or set.Feet.Guard) or nil
			opts.guard, opts.quiet, opts.upper = set ~= nil and not relaxed, math.max(r.legW, r.fullW), attackingNow and 0.35 or 1
			opts.scale, opts.skirt = r.scale, char:GetAttribute("LongSkirt") ~= nil
			local cam = workspace.CurrentCamera
			local near = not hum.SeatPart and cam and (cam.CFrame.Position - root.Position).Magnitude < ACFG.Loco.FeetRange
			if near and not r.ground then wireFeet(r, root, hum) end
			opts.ground, opts.onFoot = near and r.ground or nil, near and r.onFoot or nil
			pose, drop, weights = LOCO.update(r.loco, dt, root, grounded, opts)
			local seat = hum.SeatPart
			if RIDING and seat and seat:GetAttribute("MountSeat") then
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


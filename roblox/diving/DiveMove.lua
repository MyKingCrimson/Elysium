--!strict
-- Purpose: how a swimmer moves: strokes that push and let go, gliding, sinking, duck dives, waves that roll you, the leap out. Pure numbers.
-- Dependencies: DiveConfig, DiveRules (drift, burden).
-- Public: new(), step(state, input, env, dt) -> vx, vy, vz (what the body's speed becomes); facing(from, find, yaw, front?), take(state, input, from, find, yaw, lift) (sets the input so that the hands come to a find and the body keeps away); state.mode, .phase, .pitch, .yaw, .roll for the pose.

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local Rules = require((script.Parent :: any):WaitForChild("DiveRules")) :: any
local M, V = Config.Move, Config.Wave

export type Input = {
	x: number, y: number, z: number, -- where the player wants to go, world space, length 0..1; y from the look and the keys
	strong: boolean, kick: boolean, down: boolean,
	strike: number?, tip: number?, -- a blow under water: the yaw it goes to, and how far the look is raised (radians)
	take: number?, lift: number?, -- both hands at a find: the way the body faces meanwhile; how far it is lifted
}
export type Env = {
	y: number, -- the middle of the body
	surface: number, level: number, -- the water here now, and without its waves
	slope: number, slopeX: number, slopeZ: number, -- how steep the water stands, and which way it falls
	cx: number, cz: number, -- the sea's stream
	hx: number, hz: number, -- thrown by a leviathan's blow: no stroke beats it
	floor: number, -- the ground below
	load: number, armour: number, extra: number, speed: number, stone: boolean,
}
-- tread, breast, crawl at the surface; under, strong, glide, sink below it; tumble; leap for one step on the way out
export type State = {
	mode: string, vx: number, vy: number, vz: number, phase: number, pitch: number, yaw: number, roll: number,
	tumble: number, again: number, kick: number, kicked: number, out: boolean, plunge: number, time: number,
	was: number?, rise: number, riding: boolean, -- where the water stood a step ago, and how fast it climbs or falls under the swimmer
}

local Move = {}

function Move.new(): State
	return {
		mode = "tread", vx = 0, vy = 0, vz = 0, phase = 0, pitch = 0, yaw = 0, roll = 0,
		tumble = 0, again = 0, kick = 0, kicked = 0, out = false, plunge = 0, time = 0, rise = 0, riding = false,
	}
end

local function toward(v: number, want: number, rate: number, dt: number): number
	return v + (want - v) * (1 - math.exp(-rate * dt))
end

local function turn(v: number, want: number, rate: number, dt: number): number
	local d = (want - v + math.pi) % (2 * math.pi) - math.pi
	return v + d * (1 - math.exp(-rate * dt))
end

-- The way to face a find, settled once: whoever is right over it keeps their own. front = the way it opens: nobody reaches through a lid.
function Move.facing(from: Vector3, find: Vector3, yaw: number, front: Vector3?): number
	local dx, dz = find.X - from.X, find.Z - from.Z
	local own = if dx * dx + dz * dz > 0.8 then math.atan2(-dx, -dz) else yaw
	if front then
		local before = math.atan2(front.X, front.Z)
		return before + math.clamp((own - before + math.pi) % (2 * math.pi) - math.pi, -M.Take.Front, M.Take.Front)
	end
	return own
end

-- Never feet first and never too close: the body hangs an arm's length behind and above the find, head over the rim, and comes upright as it lifts it (lift 0..1).
function Move.take(s: State, input: Input, from: Vector3, find: Vector3, yaw: number, lift: number)
	local T = M.Take
	local back, up = T.Back[1] + (T.Back[2] - T.Back[1]) * lift, T.Up[1] + (T.Up[2] - T.Up[1]) * lift
	local sn, c = math.sin(yaw), math.cos(yaw)
	local x, y, z = find.X + sn * back - c * T.Side - from.X - s.vx * T.Brake, find.Y + up - from.Y - s.vy * T.Brake, find.Z + c * back + sn * T.Side - from.Z - s.vz * T.Brake
	local far = math.sqrt(x * x + y * y + z * z)
	local k = math.min(1, far / T.Near) / math.max(far, 0.1)
	input.x, input.y, input.z, input.take, input.lift = x * k, y * k, z * k, yaw, lift
	input.strong, input.kick, input.down = false, false, false
end

-- A stroke pushes for part of its cycle: strongest where legs snap shut (breast, under), twice a cycle in the crawl.
local function pulse(mode: string, phase: number): number
	local a = phase * 2 * math.pi
	if mode == "crawl" then
		return math.cos(a * 2)
	elseif mode == "strong" then
		return math.sin(a * 2)
	end
	return math.cos(a - 5.4)
end

function Move.step(s: State, input: Input, env: Env, dt: number): (number, number, number)
	s.time += dt
	s.again, s.kick = math.max(0, s.again - dt), math.max(0, s.kick - dt)
	s.kicked, s.plunge = math.max(0, s.kicked - dt), math.max(0, s.plunge - dt)
	s.out = false

	local depth = env.level - env.y
	local below = env.surface - env.y -- the middle of the body under the moving water
	local rose = s.rise
	s.rise = if s.was and dt > 0 then math.clamp((env.surface - s.was) / dt, -M.RideMost, M.RideMost) else 0
	s.was = env.surface
	local wants = math.sqrt(input.x * input.x + input.y * input.y + input.z * input.z)
	local flat = math.sqrt(input.x * input.x + input.z * input.z)
	-- at the surface until the body means to leave it; back at it only when it has nearly come up: never to and fro between the two
	local top = s.plunge <= 0 and (if s.riding then below < M.Float + 2.2 else below < M.Float + 0.6 and input.y > -0.05)

	-- a crest over the head: rolled under, unless the diver went below it in time
	if s.again <= 0 and below < V.Under and below > -3 and env.surface - env.level > V.Height and env.slope > V.Steep then
		s.tumble, s.again = V.Seconds, V.Again
	end
	if s.tumble > 0 then
		s.tumble -= dt
		s.mode, s.riding = "tumble", false
		local k = s.tumble / V.Seconds
		s.vx = toward(s.vx, env.slopeX * V.Push, 5, dt)
		s.vz = toward(s.vz, env.slopeZ * V.Push, 5, dt)
		s.vy = toward(s.vy, if k > 0.45 then -V.Down else 3, 5, dt)
		s.pitch += dt * 9 * k
		s.roll += dt * 5 * k
		return s.vx + env.hx, s.vy, s.vz + env.hz
	end

	local slow = env.speed * Rules.burden(env.load, env.armour)
	local drift = Rules.drift(math.max(0, depth), env.load, env.armour, env.extra)
	local mode: string
	if top then
		if input.y < -M.Slip and not input.down then -- it follows the look under, without a jolt
			s.vy = math.min(s.vy, 0)
			top, mode = false, "under"
		elseif input.down then -- the duck dive: fold at the hips and go
			s.plunge = 0.55
			s.vy = -M.Plunge * 0.55
			top, mode = false, "under"
		else
			mode = if flat < 0.15 then "tread" elseif input.strong then "crawl" else "breast"
		end
	else
		mode = if wants < 0.15 then (if drift < -3 or env.stone then "sink" else "glide") elseif input.strong then "strong" else "under"
	end
	if input.take and not top then
		mode = "take"
	elseif input.strike and not top and not env.stone then
		mode = "fight"
	end
	s.mode = mode

	if input.kick and s.kick <= 0 and not top and wants > 0.15 then
		s.kick, s.kicked = M.KickEvery, 0.4
		local k = M.Kick * slow / wants
		s.vx, s.vy, s.vz = input.x * k, input.y * k, input.z * k
	end

	local cycle = (M.Cycle :: { [string]: number })[mode] or 0.35
	s.phase = (s.phase + cycle * (if mode == "tread" then 1 else 0.75 + 0.25 * slow) * dt) % 1

	local fade = math.max(M.CurrentLeast, 1 - math.max(0, depth) / M.CurrentFades) * M.Current
	local cx, cz = env.cx * fade, env.cz * fade
	if top then
		local speed = (if mode == "crawl" then M.Crawl else M.Surface) * slow * (1 + M.Pulse * 0.5 * pulse(mode, s.phase))
		s.vx = toward(s.vx, input.x * speed + cx, M.Thrust, dt)
		s.vz = toward(s.vz, input.z * speed + cz, M.Thrust, dt)
		if s.vy - s.rise > M.Leap and below < M.Float + 0.6 then
			s.vy = math.min(M.LeapMost, s.vy * M.LeapUp)
			s.out, s.mode = true, "leap"
			return s.vx + env.hx, s.vy, s.vz + env.hz
		end
		-- too heavy to float: the swimmer has to work, and sinks without it
		local heavy = math.max(0, -drift - 3)
		local sit = (if mode == "crawl" then M.FloatLying elseif mode == "breast" then M.FloatBreast else M.Float) + (if flat > 0.15 then 0.25 else 0.6) * math.min(heavy, 5)
		local lift = math.clamp((below - sit) * M.Pull, -9, 12) - (if flat < 0.15 then heavy * 0.6 else 0)
		-- the swell carries the swimmer: only what comes on top of its own speed has to be swum
		local own = if s.riding then s.vy - rose else s.vy - s.rise
		s.vy = (if own > M.Leap then own else toward(own, lift, 9, dt)) + s.rise
	else
		local speed = (if mode == "strong" then M.Strong else M.Under) * slow * (1 + M.Pulse * pulse(mode, s.phase)) * (if mode == "fight" then Config.Fight.Speed else 1)
		local rate = if wants > 0.15 then M.Thrust else M.Drag
		if s.kicked > 0 then
			rate = 0.6 -- the burst carries on by itself
		end
		local fall = if env.stone then -Config.Weight.Stone else drift
		s.vx = toward(s.vx, input.x * speed + cx, rate, dt)
		s.vz = toward(s.vz, input.z * speed + cz, rate, dt)
		s.vy = toward(s.vy, input.y * speed + fall * (if wants > 0.15 then Config.Weight.Swum else 1), rate, dt)
		if s.plunge > 0 then
			s.vy = math.min(s.vy, -M.Plunge * 0.6)
		end
	end
	s.riding = top
	-- water stops a falling body within a few lengths; a stroke or a stone may still go this fast
	local free = if wants > 0.15 or env.stone or s.plunge > 0 then M.FastMost else M.FastIdle
	if math.abs(s.vy) > free and s.kicked <= 0 and not top then
		s.vy = toward(s.vy, if s.vy > 0 then free else -free, M.Brake, dt)
	end
	local room = env.y - env.floor - M.Belly
	if room < 0 or s.vy < 0 and -s.vy * dt * 6 > room then
		s.vy = math.max(s.vy, -room * 6) -- the ground comes up softly, and lifts whoever is in it
	end

	-- the body lies along its way: 0 upright, a quarter turn lying forward, more with the head down
	local vx, vz = s.vx - cx, s.vz - cz
	local going = math.sqrt(vx * vx + vz * vz)
	local before = s.yaw
	if mode == "take" then
		s.yaw = turn(s.yaw, input.take :: number, M.Turn * 0.6, dt)
	elseif mode == "fight" then
		s.yaw = turn(s.yaw, input.strike :: number, Config.Fight.Rise, dt)
	elseif flat > 0.15 or (going > 2.5 and not top) then
		local tx, tz = if flat > 0.15 then input.x else vx, if flat > 0.15 then input.z else vz
		s.yaw = turn(s.yaw, math.atan2(-tx, -tz), if top then M.TurnTop else M.Turn, dt)
	end
	local lie: number
	if mode == "take" then
		lie = M.Take.Lie[1] + (M.Take.Lie[2] - M.Take.Lie[1]) * (input.lift or 0)
	elseif mode == "fight" then
		lie = math.clamp(-(input.tip or 0), -Config.Fight.Tip, Config.Fight.Tip) -- the blow goes where the look goes
	elseif mode == "tread" then
		lie = 0.1
	elseif mode == "crawl" then
		lie = M.CrawlLie
	elseif mode == "breast" then
		lie = 1.18 + 0.14 * math.sin(s.phase * 2 * math.pi)
	elseif mode == "sink" then
		lie = if env.stone then 2.75 else 0.2
	elseif s.plunge > 0 then
		lie = 2.7
	elseif mode == "glide" and going < 3 and math.abs(s.vy) < 6 then
		lie = 0.35
	else
		lie = math.pi / 2 - math.atan2(s.vy, math.max(going, 0.01))
	end
	s.pitch = turn(s.pitch, lie, if mode == "fight" then Config.Fight.Rise elseif s.plunge > 0 then 6.5 else 4.2, dt)
	local bank = ((s.yaw - before + math.pi) % (2 * math.pi) - math.pi) / math.max(dt, 1e-4)
	s.roll = turn(s.roll, if top then 0 else math.clamp(bank * 0.16, -0.5, 0.5), 4, dt)
	return s.vx + env.hx, s.vy, s.vz + env.hz
end

return Move

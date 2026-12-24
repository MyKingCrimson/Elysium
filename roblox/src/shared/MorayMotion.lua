--!strict
-- Purpose: how the Moray moves: looking out of its burrow, rising to warn, striking, sliding back, shrinking from a lamp. Maths only.
-- Dependencies: MotionMath, StrikeFlow, BoneRig.
-- Public: MorayMotion.new(parts, seed) -> state; update(state, dt, input) -> pose; Strike (its frames, 60 a second).
--
-- The axes are those of the middle of its opening, upright and never turned: the body turns by itself towards `aim` and `look`.
-- pose: name -> CFrame about the joint, axes as at rest: exactly a Bone's Transform. Put the mesh's Root bone in the middle of the opening.
-- What shows of the body lies along one curve from the opening to the snout; the rest hangs straight down under the ground. So nothing
-- stretches: as the snout goes out, the body is drawn after it out of the burrow.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any
local FLOW = require(script.Parent:WaitForChild("StrikeFlow")) :: any
local RIG = require(script.Parent:WaitForChild("BoneRig")) :: any

export type Input = {
	since: number?, -- seconds since its warning began; nil or past the end: at rest
	aim: Vector3?, -- where it strikes: a direction from the opening, kept from the start of the warning
	reach: number?, -- studs from the opening to whom it strikes
	look: Vector3?, -- the nearest diver, from the opening
	lamp: boolean?, -- a lamp shines on it
}

local CFG = {
	Snout = 14, -- studs from the tail's end to the snout
	Longest = 12.6, Least = 5.5, -- studs of it that ever leave the burrow; and it strikes no shorter than this
	Points = 24, -- of the curve
	Low = 1.35, Near = { 7, 0.35 }, -- studs over the ground its snout strikes at least; and nearer than so many studs, higher by so much a stud: it cannot bend that tight
	-- shapes: where the snout is, how the body leaves the opening, and how it comes to the head (the longer, the farther it runs that way)
	Rest = { snout = Vector3.new(0, 2.9, -3.6), from = Vector3.new(0, 6, 0), to = Vector3.new(0, -1.2, -4.2) },
	Coil = { snout = Vector3.new(0, 5.2, -2.1), from = Vector3.new(0, 8, -5), to = 7.5 }, -- `to`: along the aim
	Strike = { from = Vector3.new(0, 11, 0), to = 8 },
	Hide = 0.6, -- studs its snout is under the ground when it hides from a lamp
	Breath = 3.6, Gape = { 0.05, 0.13 }, -- seconds a breath; radians the jaw is open, out and in: a moray breathes through its mouth
	Sway = { 0.28, 0.15, 0.16, 0.1 }, -- studs and swings a second: to the side, then up and down
	Wander = { 0.35, 0.07 }, -- radians and turns a second it looks about when nobody is there
	Turn = { 2.2, 10 }, -- how fast it turns after a diver, and to its aim
	Shy = { 16, 2.4 }, -- how fast it goes in from a lamp, and comes out again
	Wave = { 0.22, 0.85, 1.5 }, -- a slow bend that runs along what shows: studs, radians a stud, radians a second
	Shake = { 0.55, 0.42, 0.13 }, -- after the bite: studs its head goes to the side, radians a frame, share it loses a frame
	Nod = 0.3, -- the share of the jaw's opening that the skull tips back
}

-- frames: warning up to `strike`, the jaws close at `hit`, back in its burrow at `frames`
local MorayMotion = { Strike = { strike = 45, hit = 58, frames = 128 } }
local STRIKE = MorayMotion.Strike

-- frame, how far it is drawn up, how far it is out, radians the jaw is open
local KEYS = {
	{ 0, 0, 0, 0.09 }, { 20, 0.74, 0, 0.24 }, { 36, 1, 0, 0.56 }, { 45, 1.1, 0, 0.66 }, { 49, 0.92, 0.13, 0.8 }, { 54, 0.24, 0.76, 0.86 }, { 57, 0, 1, 0.62 },
	{ 59, 0, 1.02, 0.02 }, { 68, 0.04, 0.94, 0.02 }, { 92, 0.2, 0.42, 0.07 }, { 112, 0.1, 0.08, 0.12 }, { 128, 0, 0, 0.09 },
}

local pi, sin, cos = math.pi, math.sin, math.cos
local UP = Vector3.yAxis

type Curve = { at: { Vector3 }, along: { number } } -- points, and studs along the curve to each
export type State = { rig: any, chain: { string }, along: { number }, t: number, yaw: number?, home: number, spin: { x: number, v: number }, shy: { x: number, v: number }, curve: Curve }

function MorayMotion.new(parts: { [string]: any }, seed: number?): State
	local chain, along = {}, {}
	local name: string? = "Head"
	while name and name ~= "Root" do
		table.insert(chain, 1, name :: string)
		table.insert(along, 1, CFG.Snout + parts[name :: string].pivot.Z) -- studs behind the snout
		name = parts[name :: string].parent
	end
	return {
		rig = RIG.new(parts), chain = chain, along = along, t = 60 * MM.chance(seed or 1), yaw = nil, home = 0, spin = { x = 0, v = 0 }, shy = { x = 0, v = 0 },
		curve = { at = table.create(CFG.Points + 1, Vector3.zero), along = table.create(CFG.Points + 1, 0) },
	}
end

-- The curve from the opening to the snout; returns its length.
local function draw(curve: Curve, snout: Vector3, from: Vector3, to: Vector3): number
	local at, along, n = curve.at, curve.along, CFG.Points
	at[1], along[1] = Vector3.zero, 0
	for i = 1, n do
		local u = i / n
		local uu, uuu = u * u, u * u * u
		at[i + 1] = from * (uuu - 2 * uu + u) + snout * (3 * uu - 2 * uuu) + to * (uuu - uu)
		along[i + 1] = along[i] + (at[i + 1] - at[i]).Magnitude
	end
	return along[n + 1]
end

-- The point so many studs along it; before its start it hangs straight down, and past its end it goes straight on.
local function point(curve: Curve, s: number, ahead: Vector3): Vector3
	if s <= 0 then return Vector3.new(0, s, 0) end
	local over = s - curve.along[CFG.Points + 1]
	if over >= 0 then return curve.at[CFG.Points + 1] + ahead * over end
	local along, i = curve.along, 1
	while i < CFG.Points and along[i + 1] < s do i += 1 end
	return curve.at[i]:Lerp(curve.at[i + 1], (s - along[i]) / math.max(along[i + 1] - along[i], 1e-6))
end

local function yawOf(way: Vector3): number return math.atan2(-way.X, -way.Z) end

-- Turns towards `goal` the short way round.
local function turn(state: State, goal: number, speed: number, dt: number): number
	local yaw = state.yaw or goal
	local spin = state.spin
	spin.x = yaw
	yaw = MM.follow(spin, yaw + (goal - yaw + pi) % (2 * pi) - pi, speed, dt)
	state.yaw = yaw
	return yaw
end

function MorayMotion.update(state: State, dt: number, input: Input): { [string]: CFrame }
	state.t += dt
	local t, rig = state.t, state.rig
	local frame = if input.since then input.since * 60 else -1
	local busy = frame >= 0 and frame < STRIKE.frames
	local flat = if busy then input.aim else input.look
	if flat and flat.X ^ 2 + flat.Z ^ 2 < 0.04 then flat = nil end -- straight above it: it keeps its way
	if flat then state.home = yawOf(flat) end
	local goal = state.home + (if flat then 0 else CFG.Wander[1] * sin(t * CFG.Wander[2] * 2 * pi))
	local yaw = turn(state, goal, if busy then CFG.Turn[2] else CFG.Turn[1], dt)
	local shy = MM.follow(state.shy, if input.lamp then 1 else 0, if input.lamp then CFG.Shy[1] else CFG.Shy[2], dt)

	-- how much of each shape it has now
	local coil, out = 0, 0
	local breath = 0.5 - 0.5 * cos(t * 2 * pi / CFG.Breath)
	local gape = CFG.Gape[1] + (CFG.Gape[2] - CFG.Gape[1]) * breath
	local aim = Vector3.new(0, 0, -1)
	if busy then
		coil, out = FLOW.at(KEYS, frame, 2), FLOW.at(KEYS, frame, 3)
		local calm = MM.smooth(math.clamp(math.min(frame / 20, (STRIKE.frames - frame) / 16), 0, 1))
		gape += (FLOW.at(KEYS, frame, 4) - gape) * calm
		local way = (input.aim or aim)
		aim = Vector3.new(0, way.Y, -math.sqrt(way.X ^ 2 + way.Z ^ 2)).Unit -- in the plane it has turned to
	end
	local rest = 1 - coil - out
	local hit = aim * math.clamp(input.reach or CFG.Longest, CFG.Least, CFG.Longest)
	hit = Vector3.new(0, math.max(hit.Y, CFG.Low + math.max(CFG.Near[1] - hit.Magnitude, 0) * CFG.Near[2]), hit.Z)
	local snout = CFG.Rest.snout * rest + CFG.Coil.snout * coil + hit * out
	local from = CFG.Rest.from * rest + CFG.Coil.from * coil + CFG.Strike.from * out
	local to = CFG.Rest.to * rest + aim * (CFG.Coil.to * coil + CFG.Strike.to * out)

	-- alive: it sways, and after the bite it shakes its head
	local easy = math.max(rest, 0) * 0.8 + 0.2
	local side = CFG.Sway[1] * sin(t * CFG.Sway[2] * 2 * pi) * easy
	local after = frame - STRIKE.hit
	if busy and after > 0 then side += CFG.Shake[1] * sin(after * CFG.Shake[2]) * math.exp(-after * CFG.Shake[3]) end
	snout += Vector3.new(side, CFG.Sway[3] * sin(t * CFG.Sway[4] * 2 * pi + 1) * easy, 0)
	gape *= 1 - shy

	-- the head is one stiff piece at the end of the curve
	local curve, head = state.curve, state.along[#state.along]
	local ahead = to.Unit
	local neck = snout - ahead * head
	local long = draw(curve, neck, from, to)
	if long + head > CFG.Longest then -- it cannot come farther out
		neck *= (CFG.Longest - head) / long
		long = draw(curve, neck, from, to)
	end
	for i, p in curve.at do -- the slow bend along it, none at the opening and little at the head
		local s = curve.along[i]
		curve.at[i] = p + Vector3.new(CFG.Wave[1] * sin(s * CFG.Wave[2] - t * CFG.Wave[3]) * math.min(s / 3, 1) * easy * (1 - shy), 0, 0)
	end

	-- from a lamp it slides back the way it came out
	long += head
	long -= shy * (long + CFG.Hide)

	-- the bones along the curve; the skin keeps its back on the outside of the bend, so nothing twists
	local chain, along = state.chain, state.along
	local count = #chain
	local way, held = UP, CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, Vector3.zAxis, -UP)
	local around = CFrame.Angles(0, yaw, 0)
	local here = point(curve, long - CFG.Snout, ahead)
	local turns: { CFrame } = table.create(count)
	local root = held
	local spot, drift, weight = point(curve, long - along[1], ahead), Vector3.zero, 0
	for k = 1, count do
		local start = long - along[k]
		local a = point(curve, start, ahead)
		local b = point(curve, if k < count then long - along[k + 1] else long, ahead)
		local new = b - a
		if new.Magnitude > 1e-4 then new = new.Unit else new = way end
		-- a rigid piece is a little shorter than the bend it spans: what adds up is taken back where the body leaves the opening
		local w = math.max(1 - math.abs(start) / 1.6, 0)
		drift += (a - spot) * w
		weight += w
		spot += new * ((if k < count then along[k] - along[k + 1] else along[k]))
		held = MM.align(way, new) * held
		way = new
		turns[k] = held
	end
	if weight > 0 then drift /= weight end
	RIG.place(rig, "Root", CFrame.new(around * (here + drift)) * around * root)
	for k, name in chain do
		local last = k == count
		RIG.stand(rig, name, around * (if last then turns[k] * CFrame.Angles(gape * CFG.Nod, 0, 0) else turns[k]))
	end
	RIG.place(rig, "Jaw", CFrame.Angles(-gape, 0, 0))
	return rig.pose
end

return MorayMotion

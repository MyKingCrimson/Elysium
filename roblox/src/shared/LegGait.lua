--!strict
-- Purpose: how a creature with many legs puts its feet: one that is down stays exactly where it is on the ground, however the body moves.
-- Dependencies: MotionMath.
-- Public: leg(names, side, fore, phase) -> leg; step(leg, to, long, high); tread(state, cfg, velocity, turn, lying, dt) -> side, fore, up.
--
-- state: legs, stride, parts (name -> { pivot, centre }). cfg: Stride, Air, Pace, WalkHigh, StepHigh, Middle, Far (studs a foot may stay behind; none: as far as it goes), Frozen (no foot sets off), Settle (seconds a step takes when it stands); and for whoever lies in the way Beside, OverHigh, Careful.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any

local LegGait = {}

export type Leg = { -- at: the foot, from its place at rest; spot: where it likes to stand; a step goes from -> to in `long` seconds, `high` studs up
	names: { string }, side: number, fore: number, phase: number, stepped: boolean,
	at: Vector3, spot: Vector3, from: Vector3, to: Vector3, since: number, long: number, high: number, up: number,
	within: number?, -- studs a foot may stay behind towards the middle, before what hangs there: then it steps, and never lands further in than half of that
	lean: number, -- with `within`: studs that part of the body itself hangs over towards this foot
}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function LegGait.leg(names: { string }, side: number, fore: number, phase: number): Leg
	local none = Vector3.new()
	return { names = names, side = side, fore = fore, phase = phase, stepped = false, at = none, spot = none, from = none, to = none, lean = 0, since = 1, long = 1, high = 0, up = 0 }
end

function LegGait.step(leg: Leg, to: Vector3, long: number, high: number)
	leg.from, leg.to, leg.since, leg.long, leg.high = leg.at, to, 0, long, high
end

-- A step on the way: `high`, and where it lands, once whoever lies there is taken into account. `over`: how far the ground goes by meanwhile.
local function clear(cfg: any, foot: Vector3, from: Vector3, to: Vector3, over: Vector3, high: number, lying: { Vector3 }?): (Vector3, number)
	if not lying then return to, high end
	local a, b = flat(foot + from), flat(foot + to + over)
	for _ = 1, 2 do -- out of the way of one body may be into the next
		for _, body in lying do
			local off = b - flat(body)
			if off.Magnitude < cfg.Beside then
				local out = if off.Magnitude > 0.05 then off.Unit else Vector3.new(math.sign(foot.X), 0, 0)
				b = flat(body) + out * cfg.Beside
			end
		end
	end
	local way = b - a
	for _, body in lying do
		local u = math.clamp((flat(body) - a):Dot(way) / math.max(way:Dot(way), 0.01), 0, 1)
		if (a + way * u - flat(body)).Magnitude < cfg.Beside + 0.4 then high = cfg.OverHigh end
	end
	return b - flat(foot) - over, high
end

-- velocity: studs a second the body goes over the ground, in its own axes. Returns which side is up, which end (front more), and how many legs.
function LegGait.tread(state: any, cfg: any, velocity: Vector3, turn: number, lying: { Vector3 }?, dt: number): (number, number, number)
	local speed = velocity.Magnitude + 6 * math.abs(turn)
	local pace = math.clamp(cfg.Stride / math.max((1 - cfg.Air) * speed, 0.01), cfg.Pace[1], cfg.Pace[2])
	local walking = speed > 0.3
	if walking then state.stride += dt / pace end
	local lifted, side, fore, up = false, 0, 0, 0
	for _, leg in state.legs do if leg.since < 0.6 * leg.long then lifted = true end end
	for _, leg in state.legs do
		local home = state.parts[leg.names[4]].centre
		local over = velocity + Vector3.new(0, turn, 0):Cross(flat(home - Vector3.new(0, 0, cfg.Middle)))
		local moved = (over + Vector3.new(0, turn, 0):Cross(leg.at)) * dt -- where the foot is now, the ground goes by a little differently
		if leg.since >= leg.long then
			local phase = (state.stride + leg.phase) % 1
			if phase >= cfg.Air then leg.stepped = false end
			local left = cfg.Far and (-flat(leg.at):Dot(velocity) / math.max(speed, 0.01) > cfg.Far or flat(leg.at).Magnitude > 1.2 * cfg.Far) -- as it sets off: left too far behind to wait for its turn
			if leg.within and leg.lean - leg.side * leg.at.X > leg.within then left = true end
			if walking and (left or phase < cfg.Air and not leg.stepped) then
				leg.stepped = true
				local long = cfg.Air * pace
				local to, high = clear(cfg, state.parts[leg.names[4]].centre, leg.at, over * (0.5 * (1 - cfg.Air) * pace), over * long, cfg.WalkHigh * math.min(1, speed / 2), lying)
				if high > cfg.WalkHigh then -- a careful step takes longer
					long *= cfg.Careful
					to, high = clear(cfg, state.parts[leg.names[4]].centre, leg.at, over * (0.5 * (1 - cfg.Air) * pace), over * long, high, lying)
				end
				if leg.within then to += Vector3.new(leg.side * math.max(0, leg.lean - leg.side * to.X - 0.5 * leg.within), 0, 0) end
				LegGait.step(leg, to, long, high)
			elseif not walking and not cfg.Frozen and (left or not lifted) and (leg.at - leg.spot).Magnitude > 0.25 then
				lifted = true
				local to, high = clear(cfg, state.parts[leg.names[4]].centre, leg.at, leg.spot, Vector3.new(), cfg.StepHigh, lying)
				if (leg.at - to).Magnitude > 0.25 then LegGait.step(leg, to, cfg.Settle or 0.8, high) end
			end
		end
		if leg.since < leg.long then
			leg.since = math.min(leg.since + dt, leg.long)
			leg.from -= moved -- both ends of a step are places on the ground
			local tall = leg.high > cfg.WalkHigh -- up first, then across, then down
			local u = if tall then MM.between(leg.since, 0.2 * leg.long, 0.8 * leg.long) else math.clamp((leg.since / leg.long - 0.06) / 0.88, 0, 1)
			if not tall then u = u * u * (3 - 2 * u) end
			leg.at = leg.from:Lerp(leg.to + over * (leg.long - leg.since), u)
			leg.up = leg.high * MM.swell(leg.since, 0, (if tall then 0.38 else 0.45) * leg.long, (if tall then 0.6 else 0.5) * leg.long, leg.long)
		else
			leg.at -= moved
			leg.up = 0
		end
		local off = math.min(1, leg.up * 2)
		side -= leg.side * off
		fore += leg.fore * off
		up += off
	end
	return side, fore, up
end

return LegGait

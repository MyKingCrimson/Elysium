--!strict
-- Purpose: puts a boulder crab's eight feet on the ground that is really there. A foot that stands keeps its spot in the world, however the crab turns or the ground rises.
-- Dependencies: BoulderWay (handed over): every spot a foot will stand on follows from the road, so all players see the same steps, whenever they come.
-- Public: new(parts, tips, info, claws?) -> Feet (claws: { L, R }, the spot each claw rests on); walk(feet, pose, origin, way, gone, ground) -> landed: { Vector3 }; shuffle(feet, pose, origin, way, u, ground) (on the spot, from how it lay to its first step);
--   stand(feet, pose, origin, share, ground); drop(feet). From BoulderLiving, all may be nil: feet.live: how its body has swayed off the clip, while its feet stay where they are; feet.raised { leg, high, by }: the foot that is off the ground; feet.claws { L, R = { by, press, key } }: where its claws go. ground(at) -> the height of the ground there, or nil.
--
-- A leg is three pieces: the last one keeps the lean the clip gives it, the upper two are bent again so that the foot arrives where it has to be.
local BoulderFeet = {}

local CFG = {
	Reach = 0.995, -- how far a leg may stretch, of its full length
	Most = 16, -- studs the ground may lie off the road; farther off is no ground to stand on
	Sink = 0.5, -- studs a standing foot is in the ground
	Lift = 5, -- studs a foot is lifted when it is set down anew on the spot
	Claw = { Reach = 0.93, Near = 0.9, Steep = 0.55, Rounds = 8, Over = 0.4 }, -- how far an arm stretches to put its claw down, how much nearer than it hangs; how high the wrist stays, of the claw's length; steps in which the wrist finds its place; studs a claw in the air stays over the ground
	Each = 0.4, -- the share of the shuffle one foot takes
}

type Leg = { name: string, names: { string }, arm: { Vector3 }, tip: Vector3, rest: Vector3, lies: Vector3?, turn: number?, side: string?, spots: { [number]: Vector3 } }
export type Feet = { legs: { Leg }, arms: { Leg }, body: Vector3, info: any, live: CFrame?, raised: any, claws: any }
type Ground = (at: Vector3) -> number?

function BoulderFeet.new(parts: { [string]: { parent: string?, pivot: Vector3 } }, tips: { [string]: Vector3 }, info: any, claws: { [string]: Vector3 }?): Feet
	local legs, arms = {}, {}
	local body = parts.Body.pivot
	for leg, tip in tips do
		local names, at = { leg .. "_1", leg .. "_2", leg .. "_3" }, { body }
		for i, name in names do at[i + 1] = parts[name].pivot end
		table.insert(legs, { name = leg, names = names, arm = { at[2] - at[1], at[3] - at[2], at[4] - at[3] }, tip = tip - at[4], rest = tip, lies = nil, turn = nil, spots = {} })
	end
	for _, side in { "L", "R" } do
		local names = { "Arm" .. side, "Fore" .. side, "Claw" .. side }
		if not (parts[names[1]] and parts[names[2]] and parts[names[3]]) then continue end
		local a, b, c = parts[names[1]].pivot, parts[names[2]].pivot, parts[names[3]].pivot
		table.insert(arms, { name = names[1], names = names, arm = { a - body, b - a, c - b }, tip = if claws then claws[side] - c else Vector3.zero, rest = c, lies = nil, turn = nil, side = side, spots = {} })
	end
	table.sort(legs, function(a, b) -- neighbours never lift together
		local x, y = info.feet[a.name], info.feet[b.name]
		return if x == y then a.name < b.name else x > y
	end)
	return { legs = legs, arms = arms, body = body, info = info, live = nil, raised = nil, claws = nil }
end

-- The shortest turn from one direction to another.
local function between(a: Vector3, b: Vector3): CFrame
	local x, y = a.Unit, b.Unit
	local axis = x:Cross(y)
	local s = axis.Magnitude
	if s < 1e-6 then return CFrame.identity end
	return CFrame.fromAxisAngle(axis / s, math.atan2(s, x:Dot(y)))
end

-- Bends a leg so that its foot is `by` from where the clip has it.
local function bend(leg: Leg, body: CFrame, pose: { [string]: CFrame }, a: CFrame, b: CFrame, c: CFrame, by: Vector3)
	local A, K, W = a.Position, b.Position, c.Position
	local upper, lower = (K - A).Magnitude, (W - K).Magnitude
	local to = W + by - A
	local far = math.clamp(to.Magnitude, math.abs(upper - lower) * 1.02 + 0.01, (upper + lower) * CFG.Reach)
	local u = to.Unit
	local pole = (K - A) - u * (K - A):Dot(u)
	pole = if pole.Magnitude > 0.01 then pole.Unit else body.UpVector
	local along = (upper * upper + far * far - lower * lower) / (2 * far)
	local knee = A + u * along + pole * math.sqrt(math.max(upper * upper - along * along, 0))
	local wrist = A + u * far
	local r1 = between(K - A, knee - A) * a.Rotation
	local r2 = between(W - K, wrist - knee) * b.Rotation
	local names = leg.names
	pose[names[1]] = body.Rotation:Inverse() * r1 + pose[names[1]].Position
	pose[names[2]] = r1:Inverse() * r2 + pose[names[2]].Position
	pose[names[3]] = r2:Inverse() * c.Rotation + pose[names[3]].Position
end

local function settle(at: Vector3, ground: Ground): Vector3
	local y = ground(at)
	return if y and math.abs(y - at.Y) < CFG.Most then Vector3.new(at.X, y, at.Z) else at
end

-- Where a claw rests in this hold: it bends down at the wrist until its tip is on the ground, a little nearer than it could, so that the body can go on moving. Nothing if the ground is too far.
local function rests(arm: Leg, tip: Vector3, shoulder: Vector3, hand: Vector3, key: number, ground: Ground): Vector3?
	if arm.turn ~= key then
		arm.turn, arm.lies = key, nil
		local long, upper, lower = (tip - hand).Magnitude, arm.arm[2].Magnitude, arm.arm[3].Magnitude
		local flat = Vector3.new(tip.X - hand.X, 0, tip.Z - hand.Z).Unit
		local floor = ground(tip)
		if not floor then return nil end
		local out = Vector3.new(hand.X - shoulder.X, 0, hand.Z - shoulder.Z) * CFG.Claw.Near
		local most = (upper + lower) * CFG.Claw.Reach
		local lowest = shoulder.Y - math.sqrt(math.max(most * most - out.Magnitude ^ 2, 0))
		local wrist = Vector3.new(shoulder.X + out.X, math.clamp(floor + long * CFG.Claw.Steep, lowest, math.max(hand.Y, lowest)), shoulder.Z + out.Z)
		local drop = wrist.Y - floor
		if drop < long * 0.97 then
			local at = wrist + flat * math.sqrt(long * long - drop * drop) * 0.97
			local there = ground(at)
			if there and math.abs(there - floor) < long * 0.3 then arm.lies = Vector3.new(at.X, there, at.Z) end
		end
	end
	return arm.lies
end

-- goal(leg, over) -> where the foot has to be, `over` being how high the clip holds it above its own flat ground.
local function each(feet: Feet, pose: { [string]: CFrame }, origin: CFrame, share: number, ground: Ground, goal: (leg: Leg, tip: Vector3, over: number) -> Vector3?)
	local plain = origin * CFrame.new(feet.body) * (pose.Body or CFrame.identity)
	local body = if feet.live then plain * feet.live else plain
	local back = if feet.live then plain * body:Inverse() else CFrame.identity
	if feet.live then
		pose.Body = (pose.Body or CFrame.identity) * feet.live
		for _, arm in feet.arms do -- they go with the body, somewhere of their own, or down on the ground
			local names, hand = arm.names, feet.claws and feet.claws[arm.side]
			if not (pose[names[1]] and pose[names[2]] and pose[names[3]]) then continue end
			local a = body * CFrame.new(arm.arm[1]) * pose[names[1]]
			local b = a * CFrame.new(arm.arm[2]) * pose[names[2]]
			local c = b * CFrame.new(arm.arm[3]) * pose[names[3]]
			local is = c * arm.tip
			local to = is
			if hand then
				to += origin:VectorToWorldSpace(hand.by)
				local at = if hand.press > 0 then rests(arm, to, a.Position, c.Position - is + to, hand.key, ground) else nil
				if at then
					to = to:Lerp(at, hand.press)
					local wrist, shoulder = c.Position, a.Position -- it bends at the wrist first; the wrist goes no farther than the arm
					local most, long, w = (arm.arm[2].Magnitude + arm.arm[3].Magnitude) * 0.985, arm.tip.Magnitude, wrist
					for _ = 1, CFG.Claw.Rounds do
						local off = w - shoulder
						if off.Magnitude > most then w = shoulder + off.Unit * most end
						w = at + (w - at).Unit * long
					end
					local aim = CFrame.identity:Lerp(between(is - wrist, at - w), hand.press)
					c = aim * c.Rotation + wrist
					is = c * arm.tip
				end
			end
			local low = origin:PointToObjectSpace(to).Y - CFG.Claw.Over
			if low < 0 and not (hand and hand.press > 0) then to -= origin.UpVector * low end
			if (to - is).Magnitude > 0.02 or hand and hand.press > 0 then bend(arm, body, pose, a, b, c, to - is) end
		end
	end
	for _, leg in feet.legs do
		local names = leg.names
		local p1, p2, p3 = pose[names[1]], pose[names[2]], pose[names[3]]
		if not (p1 and p2 and p3) then continue end
		local a = body * CFrame.new(leg.arm[1]) * p1
		local b = a * CFrame.new(leg.arm[2]) * p2
		local c = b * CFrame.new(leg.arm[3]) * p3
		local tip = back * (c * leg.tip) -- where the clip has it
		local to = goal(leg, tip, origin:PointToObjectSpace(tip).Y)
		if not to then continue end
		local by = tip + (to - tip) * share - c * leg.tip
		if by.Magnitude > 0.02 then bend(leg, body, pose, a, b, c, by) end
	end
end

-- Where this foot stands in this turn of its legs; the ground is asked once.
local function spot(feet: Feet, leg: Leg, way: any, turn: number, ground: Ground): Vector3
	local found = leg.spots[turn]
	if not found then
		if not (leg.turn and math.abs(turn - (leg.turn :: number)) <= 1) then table.clear(leg.spots) end
		leg.spots[turn - 2] = nil
		found = settle(way:foot(feet.info, leg.name, turn), ground)
		leg.spots[turn] = found
	end
	return found
end

local function lift(at: Vector3, by: number): Vector3
	return at + Vector3.new(0, by, 0)
end

function BoulderFeet.walk(feet: Feet, pose: { [string]: CFrame }, origin: CFrame, way: any, gone: number, ground: Ground): { Vector3 }
	local info, landed = feet.info, {}
	local swing, stride = info.swing, info.stride
	local half = info.way * (stride * (1 - swing) / 2)
	each(feet, pose, origin, 1, ground, function(leg, tip, over)
		local at = info.feet[leg.name] + gone / stride
		local turn = math.floor(at)
		local phase = at - turn
		if phase >= swing then
			local to = spot(feet, leg, way, turn, ground)
			if leg.turn ~= turn then
				if leg.turn == turn - 1 then table.insert(landed, to) end
				leg.turn = turn
			end
			return lift(to, math.clamp(over, -CFG.Sink, 0.3 - CFG.Sink))
		end
		-- in the air: from what the last spot was off the clip's own to what the next one will be
		local mid = Vector3.new(info.mid[leg.name].X, 0, info.mid[leg.name].Z)
		local left = way:at(gone - phase * stride) * (mid - half)
		local down = way:at(gone + (swing - phase) * stride) * (mid + half)
		local u = phase / swing
		local e = u * u * (3 - 2 * u)
		local from, to = spot(feet, leg, way, turn - 1, ground) - left, spot(feet, leg, way, turn, ground) - down
		leg.turn = turn - 1
		return tip + from:Lerp(to, e)
	end)
	return landed
end

local function raised(feet: Feet, leg: Leg, origin: CFrame): Vector3
	local up = feet.raised
	return if up and up.leg == leg.name then origin:VectorToWorldSpace(up.by) + Vector3.new(0, up.high, 0) else Vector3.zero
end

local function lies(leg: Leg, origin: CFrame, ground: Ground): Vector3
	local at = leg.lies
	if not at then
		at = settle(origin * Vector3.new(leg.rest.X, 0, leg.rest.Z), ground)
		leg.lies = at
	end
	return at :: Vector3
end

-- Before it sets out every foot is lifted once and put where its first step wants it. u: 0 to 1.
function BoulderFeet.shuffle(feet: Feet, pose: { [string]: CFrame }, origin: CFrame, way: any, u: number, ground: Ground)
	local info, n = feet.info, #feet.legs
	local place: { [string]: number } = {}
	for i, leg in feet.legs do place[leg.name] = (i - 1) / (n - 1) * (1 - CFG.Each) end
	each(feet, pose, origin, 1, ground, function(leg, tip, over)
		local v = math.clamp((u - place[leg.name]) / CFG.Each, 0, 1)
		local at = info.feet[leg.name]
		local from = lift(lies(leg, origin, ground), -CFG.Sink) + raised(feet, leg, origin)
		local turn = math.floor(at)
		local to: Vector3
		if at - turn >= info.swing then to = lift(spot(feet, leg, way, turn, ground), -CFG.Sink)
		else -- its first step has begun already: it waits in the air
			local mid, half = info.mid[leg.name], info.way * (info.stride * (1 - info.swing) / 2)
			local left = way:at(-(at - turn) * info.stride) * (Vector3.new(mid.X, 0, mid.Z) - half)
			local down = way:at((info.swing - at + turn) * info.stride) * (Vector3.new(mid.X, 0, mid.Z) + half)
			local w = (at - turn) / info.swing
			to = tip + (spot(feet, leg, way, turn - 1, ground) - left):Lerp(spot(feet, leg, way, turn, ground) - down, w * w * (3 - 2 * w))
		end
		leg.turn = if at - turn >= info.swing then turn else turn - 1
		local e = v * v * (3 - 2 * v)
		return from:Lerp(to, e) + Vector3.new(0, CFG.Lift * math.sin(math.pi * e), 0)
	end)
end

-- It stands as it lay. share: 0 leaves the clip as it is, 1 holds every foot to the ground.
function BoulderFeet.stand(feet: Feet, pose: { [string]: CFrame }, origin: CFrame, share: number, ground: Ground)
	each(feet, pose, origin, share, ground, function(leg) return lift(lies(leg, origin, ground), -CFG.Sink) + raised(feet, leg, origin) end)
end

function BoulderFeet.drop(feet: Feet)
	for _, arm in feet.arms do arm.lies, arm.turn = nil, nil end
	for _, leg in feet.legs do
		leg.lies, leg.turn = nil, nil
		table.clear(leg.spots)
	end
end

return BoulderFeet

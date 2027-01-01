--!strict
-- Purpose: what keeps the feral Drake alive between his moves: where he looks and why, how he bears his weight, breathes, blinks, and what his tails feel of a turn. Nothing here is a loop or a clip.
-- Dependencies: DrakeRig (pivots). Pure numbers, no instances; run offline by tools/drake/alive.
-- Public: new(seed) -> life; step(life, dt, sense); draw(life, pose, weight): lays it over a pose, `weight` 0 to 1.
--
-- One will is born in the head and runs down the neck: the head turns first, each joint after it takes its share, and the head comes back to the middle of its range.
-- His feet hold the ground: whatever hips and chest do, the legs give way in hip, knee and ankle. Radians, studs, seconds; the axes of the creature, forward -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RIG = require(ReplicatedStorage:WaitForChild("DrakeRig")) :: any
local PARTS = RIG.Parts

export type Sense = { yaw: number?, pitch: number?, lead: string?, speed: number, turn: number, walk: number, effort: number } -- yaw, pitch: to whom he hunts, seen from his neck; effort: 1 after a blow

local CFG = {
	Step = 1 / 60, Most = 5, -- seconds the longest step of the muscles; the most of them for one picture
	Yaw = 1.2, Pitch = 0.4, -- how far he looks round, up and down
	Head = 0.42, Joint = 0.2, Nod = 0.2, -- the most the head, and one joint of the neck, turn against the next
	Run = 0.085, -- seconds a change of mind needs from one joint to the next
	Pull = { 7.5, 4.2 }, Damp = 0.82, -- how hard the head and the root of the neck pull themselves there
	Rise = { Up = 0.48, Down = 0.32 }, -- radians the root of the neck goes up or down at most
	Sway = { Side = 0.75, Ahead = 0.55, Down = 0.45, Roll = 0.035, Pull = 1.9, Stay = { 1.8, 6.5 } }, -- his weight goes from leg to leg
	Crouch = 0.35, -- studs his body sinks as he stalks
	Paw = { High = 1.5, Ahead = 0.9, Seconds = { 0.8, 1.25 }, After = { 5, 14 }, Speed = 0.6 }, -- now and then he lifts a paw and sets it down a little further
	Bend = 0.17, Bank = 0.03, -- how far his back bends into a turn for every radian a second, and leans
	Breath = { Long = 4.3, Short = 1.25, In = 0.38, Rest = 0.16, Deep = { 0.75, 1.25 }, Pant = 1.5 }, -- seconds a breath lasts at rest and out of breath, the shares of it he draws in and holds still
	Blink = { 1.1, 6.5 }, Lid = 0.44, Shut = 0.2,
	Tail = { Feel = 0.24, Up = 0.05, Pull = 2.3, Damp = 0.42 }, -- how far a turn leaves his tails behind, in radians for a radian a second
	Wings = { After = { 6, 17 }, Lift = 0.1, Pull = 6, Damp = 0.33, Spread = 0.13 }, -- he shakes them into place; and they rise a little when he makes himself large, and lie close when he stalks
}
-- How he can be: how often, the root of the neck up or down, how far past what he looks at, tilt of the head, seconds he stays so (least, most).
type Mood = { name: string, often: number, rise: number, past: number, tilt: number, stay: { number } }
local HUNTS: { Mood } = {
	{ name = "stare", often = 3, rise = 0, past = 0, tilt = 0.04, stay = { 0.5, 2 } },
	{ name = "stalk", often = 3, rise = -1, past = 0.05, tilt = 0.06, stay = { 0.6, 1.9 } }, -- head low, eyes up
	{ name = "tower", often = 2, rise = 1, past = 0.05, tilt = 0.03, stay = { 0.4, 1.5 } }, -- looks down on you
	{ name = "one eye", often = 2, rise = 0.2, past = 0.34, tilt = 0.14, stay = { 0.3, 1.2 } },
	{ name = "scent", often = 2, rise = -0.8, past = 0.12, tilt = 0.1, stay = { 0.3, 0.8 } },
	{ name = "beside", often = 1, rise = 0.15, past = 0.8, tilt = 0.08, stay = { 0.2, 0.6 } }, -- something else has his ear; then back to you
}
local ALONE: { Mood } = {
	{ name = "far", often = 3, rise = 0.8, past = 0.9, tilt = 0.04, stay = { 0.6, 2 } },
	{ name = "ground", often = 3, rise = -1, past = 0.6, tilt = 0.08, stay = { 0.3, 1.1 } },
	{ name = "behind", often = 1.5, rise = 0.3, past = 1.15, tilt = 0.1, stay = { 0.4, 1.4 } }, -- to his own tails
	{ name = "rest", often = 2, rise = -0.3, past = 0.15, tilt = 0.03, stay = { 0.8, 2 } },
}
-- Who leads shows in all of it: how long he stays with a thing, what he does most.
local TEMPERS: { [string]: { stay: number, more: string } } = {
	Red = { stay = 0.65, more = "one eye" }, Blue = { stay = 1.25, more = "stare" }, Green = { stay = 1.1, more = "tower" }, Ochre = { stay = 0.8, more = "scent" },
}
local NECK = { "Head", "Neck6", "Neck5", "Neck4", "Neck3", "Neck2", "Neck1" }
local LEGS = { { "FL1", "FL2", "FL3" }, { "FR1", "FR2", "FR3" }, { "HL1", "HL2", "HL3" }, { "HR1", "HR2", "HR3" } }

local DrakeLiving = {}

local function hash(n: number): number
	local v = math.sin(n * 127.1 + 311.7) * 43758.5453
	return v - math.floor(v)
end

-- a new number between 0 and 1 each time it is asked
local function dice(life: any): number
	life.throws += 1
	return hash(life.seed + life.throws * 1.618)
end

local function between(life: any, range: { number }): number
	return range[1] + (range[2] - range[1]) * dice(life)
end

local function spring(x: number, v: number, to: number, pull: number, damp: number, h: number): (number, number)
	v += h * (pull * pull * (to - x) - 2 * damp * pull * v)
	return x + h * v, v
end

local function soft(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

function DrakeLiving.new(seed: number): any
	local life = {
		seed = seed % 997 * 7.13, throws = 0, t = 0,
		mood = nil :: Mood?, moodUntil = 0, side = 1, past = 0, tiltTo = 0, rise = 0, hunting = false, gaze = 0, nod = 0,
		-- joint by joint, the head first: what has reached it, where it is, how fast it goes: yaw, nod, roll
		want = {} :: { { number } }, at = {} :: { { number } }, rate = {} :: { { number } },
		sway = { 0, 0, 0 }, swayRate = { 0, 0, 0 }, swayTo = { 0, 0, 0 }, swayUntil = 0, crouch = 0, crouchRate = 0,
		paw = 0, pawAt = 0, pawLong = 1, pawNext = 4, feet = { Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero }, stepFrom = Vector3.zero, stepTo = Vector3.zero,
		bend = 0, bendRate = 0, breath = hash(seed), deep = 1, swell = 0, later = 0, effort = 0,
		blinkAt = 1 + 3 * hash(seed + 2), blink = 0, tail = 0, tailRate = 0, tailUp = 0, tailUpRate = 0, turn = 0,
		spread = 0, spreadRate = 0, wing = { 0, 0 }, wingRate = { 0, 0 }, wingNext = 3 + 6 * hash(seed + 4), walk = 0,
	}
	for i = 1, #NECK do life.want[i], life.at[i], life.rate[i] = { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } end
	return life
end

-- Something else now: never the same twice, never as long as the last time.
local function change(life: any, sense: Sense, hunts: boolean)
	local temper = TEMPERS[sense.lead or ""] or { stay = 1, more = "" }
	local list, sum = if hunts then HUNTS else ALONE, 0
	local function often(mood: Mood): number
		return if mood == life.mood then 0 else mood.often * (if mood.name == temper.more then 2.2 else 1)
	end
	for _, mood in list do sum += often(mood) end
	local at, pick = dice(life) * sum, list[1]
	for _, mood in list do
		at -= often(mood)
		if at <= 0 then pick = mood break end
	end
	life.mood = pick
	life.side = if dice(life) < (if life.side > 0 then 0.3 else 0.7) then 1 else -1 -- mostly to the other side
	life.past = pick.past * (0.6 + 0.4 * dice(life)) * life.side
	life.tiltTo = pick.tilt * (dice(life) * 2 - 1) + pick.tilt * 0.5 * life.side
	life.rise = math.clamp(pick.rise * (0.6 + 0.5 * dice(life)), -1, 1)
	life.moodUntil = life.t + 0.75 + between(life, pick.stay) * temper.stay -- the way there, and the stay
end

local function neck(life: any, sense: Sense, h: number)
	local hunts = sense.yaw ~= nil
	if hunts ~= life.hunting or life.t >= life.moodUntil then change(life, sense, hunts) end
	life.hunting = hunts
	local yaw = math.clamp((sense.yaw or 0) + life.past, -CFG.Yaw, CFG.Yaw)
	local rise = life.rise * (if life.rise > 0 then CFG.Rise.Up else CFG.Rise.Down)
	local nod = math.clamp(if hunts then sense.pitch or 0 else -0.12 + life.rise * 0.1, -CFG.Pitch, CFG.Pitch)
	local n = #NECK
	-- what the head sees at once reaches the joints one after another
	local first = life.want[1]
	first[1], first[2], first[3] = yaw, nod, life.tiltTo
	local pass = 1 - math.exp(-h / CFG.Run)
	for i = 2, n do
		local mine, before = life.want[i], life.want[i - 1]
		for k = 1, 3 do mine[k] += (before[k] - mine[k]) * pass end
	end
	local turned, nodded = 0, 0
	for i = n, 2, -1 do -- from the chest up: each its share, and the root of the neck lifts or lowers the whole
		local want, at, rate = life.want[i], life.at[i], life.rate[i]
		local u = (i - 1) / (n - 1) -- 0 head, 1 root
		local pull = CFG.Pull[1] + (CFG.Pull[2] - CFG.Pull[1]) * u
		local share = want[1] / (n - 1) * (0.8 + 0.4 * u)
		local lift = if i >= n - 2 then rise / 3 else -rise / 4 -- up at the root, level again before the head
		at[1], rate[1] = spring(at[1], rate[1], math.clamp(share, -CFG.Joint, CFG.Joint), pull, CFG.Damp, h)
		at[2], rate[2] = spring(at[2], rate[2], math.clamp(want[2] * 0.06 + lift, -CFG.Nod, CFG.Nod), pull, CFG.Damp, h)
		at[3], rate[3] = spring(at[3], rate[3], want[3] * 0.1, pull, CFG.Damp, h)
		turned += at[1]
		nodded += at[2]
	end
	local at, rate = life.at[1], life.rate[1]
	at[1], rate[1] = spring(at[1], rate[1], math.clamp(yaw - turned, -CFG.Head, CFG.Head), CFG.Pull[1], CFG.Damp, h)
	at[2], rate[2] = spring(at[2], rate[2], math.clamp(nod - nodded, -CFG.Head, CFG.Head), CFG.Pull[1], CFG.Damp, h)
	at[3], rate[3] = spring(at[3], rate[3], life.tiltTo, CFG.Pull[1] * 0.7, CFG.Damp, h)
end

local function weight(life: any, sense: Sense, h: number)
	local S, P = CFG.Sway, CFG.Paw
	local still = sense.speed < P.Speed and math.abs(sense.turn) < 0.06 and sense.walk < 0.05
	if life.t >= life.swayUntil and life.paw == 0 then
		local side = if life.swayTo[1] > 0 then -1 else 1
		life.swayTo = { side * (0.25 + 0.75 * dice(life)), dice(life) * 2 - 1, dice(life) }
		life.swayUntil = life.t + between(life, S.Stay)
	end
	if life.paw == 0 and still and life.t >= life.pawNext then -- a paw has stood long enough; first his weight goes off it
		life.paw = 1 + math.floor(dice(life) * 4) % 4
		life.pawAt, life.pawLong = life.t + 0.7, between(life, P.Seconds)
		life.swayTo = { if life.paw % 2 == 1 then 1 else -1, if life.paw <= 2 then 0.7 else -0.7, 0.3 }
		life.swayUntil = life.pawAt + life.pawLong + 0.4
		life.stepFrom = life.feet[life.paw]
		life.stepTo = Vector3.new((dice(life) - 0.5) * P.Ahead, 0, (dice(life) * 2 - 1) * P.Ahead)
	end
	if life.paw > 0 then
		local u = (life.t - life.pawAt) / life.pawLong
		if u > 0 then
			-- up quickly, forward, and down with care
			local lift = if u < 0.4 then soft(u / 0.4) else 1 - soft((u - 0.4) / 0.6)
			life.feet[life.paw] = life.stepFrom:Lerp(life.stepTo, soft((u - 0.15) / 0.7)) + Vector3.new(0, lift * P.High, 0)
		end
		if u >= 1 then
			life.feet[life.paw] = life.stepTo
			life.paw, life.pawNext = 0, life.t + between(life, P.After)
		end
	elseif not still then
		for i, foot in life.feet do life.feet[i] = foot * math.exp(-5 * h) end -- the walk sets them down anew
	end
	life.crouch, life.crouchRate = spring(life.crouch, life.crouchRate, math.max(0, -life.rise) * CFG.Crouch, 2.4, 1, h)
	for k = 1, 3 do life.sway[k], life.swayRate[k] = spring(life.sway[k], life.swayRate[k], life.swayTo[k], S.Pull, 0.9, h) end
end

local function rest(life: any, sense: Sense, h: number)
	local B, W, L = CFG.Breath, CFG.Wings, CFG.Tail
	-- breath: short and deep after a blow, long and uneven at rest
	life.effort += (math.max(sense.effort, sense.walk * 0.25) - life.effort) * (1 - math.exp(-h / (if sense.effort > life.effort then 0.4 else 3.5)))
	life.breath += h / (B.Long + (B.Short - B.Long) * life.effort) / (0.8 + 0.2 * life.deep)
	if life.breath >= 1 then
		life.breath -= 1
		life.deep = between(life, B.Deep)
	end
	local u, full = life.breath, life.deep * (1 + (B.Pant - 1) * life.effort)
	local air = if u < B.In then soft(u / B.In) elseif u < 1 - B.Rest * (1 - life.effort) then 1 - soft((u - B.In) / (1 - B.Rest * (1 - life.effort) - B.In)) else 0
	life.swell += ((air * 2 - 0.8) * full - life.swell) * (1 - math.exp(-14 * h))
	life.later += (life.swell - life.later) * (1 - math.exp(-4.5 * h)) -- the belly after the chest
	-- lids
	if life.t >= life.blinkAt then
		life.blinkAt = life.t + (if dice(life) < 0.2 then 0.34 else between(life, CFG.Blink)) -- now and then twice
		life.blinked = life.t
	end
	local b = (life.t - (life.blinked or -9)) / CFG.Shut
	life.blink = if b < 1 then math.sin(math.pi * math.clamp(b, 0, 1)) ^ 0.6 else 0
	-- the back bends into a turn, the tails are left behind and come after
	life.turn += (sense.turn - life.turn) * (1 - math.exp(-5 * h))
	life.bend, life.bendRate = spring(life.bend, life.bendRate, math.clamp(life.turn, -1.2, 1.2), 3, 0.9, h)
	life.tail, life.tailRate = spring(life.tail, life.tailRate, math.clamp(-life.turn * L.Feel - life.swayRate[1] * 0.05, -0.3, 0.3), L.Pull, L.Damp, h)
	life.tailUp, life.tailUpRate = spring(life.tailUp, life.tailUpRate, math.clamp(life.swayRate[3] * 0.03 + life.later * 0.008, -L.Up, L.Up), L.Pull, L.Damp, h)
	life.spread, life.spreadRate = spring(life.spread, life.spreadRate, life.rise, 1.7, 0.85, h)
	-- wings: lifted off his back a little, and laid down again, one after the other
	if life.t >= life.wingNext then
		life.wingNext = life.t + between(life, W.After)
		life.wingFrom = { life.t, life.t + 0.12 + 0.3 * dice(life) }
	end
	for k = 1, 2 do
		local since = life.t - (if life.wingFrom then life.wingFrom[k] else life.t + 9)
		local to = life.spread * W.Spread + (if since > 0 and since < 0.55 then W.Lift else 0) + 0.008 * life.swell
		life.wing[k], life.wingRate[k] = spring(life.wing[k], life.wingRate[k], to, W.Pull, W.Damp, h)
	end
end

function DrakeLiving.step(life: any, dt: number, sense: Sense)
	life.walk = sense.walk
	local all = math.min(dt, CFG.Step * CFG.Most)
	local n = math.max(1, math.ceil(all / CFG.Step - 0.1))
	for _ = 1, n do -- whole steps of one picture, never a picture with none of them or two
		local h = all / n
		life.t += h
		neck(life, sense, h)
		weight(life, sense, h)
		rest(life, sense, h)
	end
end

---------------------------------------------------------------------------
-- Onto a pose
---------------------------------------------------------------------------
local ROOT = { "Hips", "Waist", "Rib", "Chest", "FL0", "FR0" }

local function frameOf(pose: { [string]: CFrame }, frames: { [string]: CFrame }, name: string): CFrame
	local part = PARTS[name]
	local parent = part.parent
	local pivot = if parent then part.pivot - PARTS[parent].pivot else part.pivot
	local own = pose[name] or CFrame.identity
	return if parent then frames[parent] * (own + pivot) else own + pivot
end

local function add(pose: { [string]: CFrame }, name: string, turn: CFrame, shift: Vector3?)
	local cf = pose[name]
	if cf then pose[name] = turn * cf.Rotation + cf.Position + (shift or Vector3.zero) end
end

-- One leg: hip and knee give way so that the ankle is where it was, turned as it was.
local function plant(pose: { [string]: CFrame }, leg: { string }, held: CFrame, above: CFrame)
	local one, two, three = PARTS[leg[1]], PARTS[leg[2]], PARTS[leg[3]]
	if not (pose[leg[1]] and pose[leg[2]] and pose[leg[3]]) then return end
	local a = above * (pose[leg[1]] + (one.pivot - PARTS[one.parent].pivot))
	local b = a * (pose[leg[2]] + (two.pivot - one.pivot))
	local c = (b * (pose[leg[3]] + (three.pivot - two.pivot))).Position
	local hip, knee, to = a.Position, b.Position, held.Position
	local upper, lower = (knee - hip).Magnitude, (c - knee).Magnitude
	local far = math.clamp((to - hip).Magnitude, math.abs(upper - lower) + 0.05, upper + lower - 0.02)
	-- the knee opens or closes in the plane it has
	local axis = (knee - hip):Cross(c - knee)
	if axis.Magnitude < 1e-3 then return end
	axis = axis.Unit
	local now = math.acos(math.clamp((knee - hip).Unit:Dot((c - knee).Unit), -1, 1))
	local want = math.acos(math.clamp((far * far - upper * upper - lower * lower) / (2 * upper * lower), -1, 1))
	local bent = CFrame.fromAxisAngle(axis, want - now)
	local newB = CFrame.new(knee) * bent * b.Rotation
	local newC = knee + bent * (c - knee)
	-- then the whole leg swings to where the ankle stood
	local from, goal = (newC - hip).Unit, (to - hip).Unit
	local about = from:Cross(goal)
	local swing = if about.Magnitude < 1e-6 then CFrame.identity else CFrame.fromAxisAngle(about.Unit, math.asin(math.clamp(about.Magnitude, -1, 1)))
	local A = swing * a.Rotation
	local B = swing * newB.Rotation
	pose[leg[1]] = above.Rotation:Inverse() * A + pose[leg[1]].Position
	pose[leg[2]] = A:Inverse() * B + pose[leg[2]].Position
	pose[leg[3]] = B:Inverse() * held.Rotation + pose[leg[3]].Position
end

local before: { [string]: CFrame }, after: { [string]: CFrame } = {}, {}
local held: { CFrame } = {}

function DrakeLiving.draw(life: any, pose: { [string]: CFrame }, w: number)
	if w <= 0.001 then return end
	local S, breath = CFG.Sway, life.swell
	-- where his ankles are now
	for _, name in ROOT do before[name] = frameOf(pose, before, name) end
	for i, leg in LEGS do
		local parent = PARTS[leg[1]].parent
		local cf = before[parent]
		for _, name in leg do cf *= (pose[name] or CFrame.identity) + (PARTS[name].pivot - PARTS[PARTS[name].parent].pivot) end
		held[i] = cf + life.feet[i] * w
	end
	-- his body over them
	local calm = w * (1 - 0.7 * life.walk)
	local side, ahead, down, bend = life.sway[1], life.sway[2], life.sway[3], life.bend * CFG.Bend
	local low = life.crouch
	local lift = Vector3.new(side * S.Side, -(down * S.Down) - low + 0.07 * breath, -ahead * S.Ahead)
	add(pose, "Hips", CFrame.Angles(0.006 * ahead * calm, 0, (-side * S.Roll - life.bend * CFG.Bank) * calm), lift * calm)
	add(pose, "Waist", CFrame.Angles(0, bend * 0.3 * w, side * S.Roll * 0.5 * calm))
	add(pose, "Rib", CFrame.Angles(0.008 * life.later * calm, bend * 0.35 * w, side * S.Roll * 0.5 * calm))
	add(pose, "Chest", CFrame.Angles((0.014 * breath - low * 0.05) * calm, bend * 0.35 * w, 0))
	for name, share in RIG.Breathes do
		if pose[name] then pose[name] += share * ((if name == "Belly" then life.later else breath) * w) end
	end
	for _, name in ROOT do after[name] = frameOf(pose, after, name) end
	for i, leg in LEGS do plant(pose, leg, held[i], after[PARTS[leg[1]].parent]) end
	-- his neck, his lids and jaw
	for i, name in NECK do
		local at = life.at[i]
		add(pose, name, CFrame.Angles(0, at[1] * w, 0) * CFrame.Angles((at[2] + (if i == 6 then -0.02 * life.later else 0)) * w, 0, at[3] * w))
	end
	add(pose, "Jaw", CFrame.Angles(-0.1 * math.max(0, life.effort - 0.3) * (1 + 0.5 * breath) * w, 0, 0))
	local lid = CFrame.Angles(CFG.Lid * life.blink * w, 0, 0)
	add(pose, "LdL", lid)
	add(pose, "LdR", lid)
	-- what hangs on him
	add(pose, "Tail0", CFrame.Angles(life.tailUp * w, life.tail * w, 0))
	add(pose, "WL0", CFrame.Angles(0, 0, -life.wing[1] * w))
	add(pose, "WR0", CFrame.Angles(0, 0, life.wing[2] * w))
end

return DrakeLiving

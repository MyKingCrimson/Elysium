--!strict
-- Purpose: what keeps the feral Drake alive between his moves: where he looks and why, how he bears his weight, breathes, blinks, and what his tails feel of a turn. Nothing here is a loop or a clip.
-- Dependencies: DrakeRig (pivots). Pure numbers, no instances; run offline by tools/drake/alive.
-- Public: new(seed) -> life; step(life, dt, sense); draw(life, pose, weight): lays it over a pose, `weight` 0 to 1.
--
-- To look at somebody is born in the head and runs down the neck: the head first, the shoulders half a second later with two small steps, the hips last.
-- What he is about to do is born in hips and shoulders: every mood is a stand of the whole body (Stand), the neck and the wings come after it.
-- He has weight when he goes, too: his body hangs back as he sets off and carries on as he stops, every paw stays where it landed until it is lifted, and what hangs on him feels it land.
-- His feet hold the ground: whatever hips and chest do, the legs give way in hip, knee and ankle. Radians, studs, seconds; the axes of the creature, forward -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RIG = require(ReplicatedStorage:WaitForChild("DrakeRig")) :: any
local PARTS = RIG.Parts

export type Sense = { yaw: number?, pitch: number?, lead: string?, speed: number, turn: number, walk: number, effort: number, moved: CFrame? } -- moved: how far the spot under him has gone since the last picture; yaw, pitch: to whom he hunts, seen from his neck; effort: 1 after a blow

local CFG = {
	Tick = 1 / 60, Most = 5, -- seconds the longest step of the muscles; the most of them for one picture
	Yaw = 1.2, Pitch = 0.4, -- how far he looks round, up and down
	Head = 0.42, Joint = 0.2, Nod = 0.2, -- the most the head, and one joint of the neck, turn against the next
	Run = 0.085, -- seconds a change of mind needs from one joint to the next
	Pull = { 7.5, 4.2 }, Damp = 0.82, -- how hard the head and the root of the neck pull themselves there
	Rise = { Up = 0.48, Down = 0.32 }, -- radians the root of the neck goes up or down at most
	Sway = { Side = 0.75, Ahead = 0.55, Down = 0.45, Roll = 0.035, Pull = 1.9, Stay = { 1.8, 6.5 } }, -- his weight goes from leg to leg
	Body = { Pull = 2.1, Damp = 0.86, Chest = 2.2, Hips = 1.5 }, -- how briskly his body goes into a mood; how the shoulders, then the hips, come after where he looks
	Follow = { Chest = 0.2, Hips = 0.07, From = 0.5 }, -- the share of his look that shoulders and hips take, and from how many radians on
	Paw = { High = 4.6, Ahead = 3.4, Feel = 0.6, Seconds = { 1.7, 2.6 }, After = { 6, 15 }, Keep = { 3, 7 }, Speed = 0.6 }, -- now and then a paw feels ahead: up, held, set down, and then only he leans on it; seconds until he takes it back
	Step = { Off = 1.1, High = 1.7, Seconds = 0.42 }, -- a paw that stands this far from where his body wants it takes a small step
	Ground = { Low = 1.35, High = 3.5, Most = 7, Swing = 7, Turn = 0.45 }, -- studs the ball of a paw is up at most while it bears him, and above that until it hangs free; studs and radians it stays behind the walk at most; how fast a lifted paw finds back into the walk
	Going = { Share = 0.85, Pull = 2.7, Damp = 0.62, Most = 2.6, Pitch = 0.035, Wing = 0.07, Neck = 0.05, Lean = 3.4, Side = 0.85 }, -- the share of a change of speed his body does not follow at once, how it comes after, studs at most; radians for a stud of it in back, wings and neck; how briskly his weight goes over from paw to paw as he walks
	Start = { From = 1.5, Sink = 4.2, Back = 1.7, Drive = 0.15, Neck = 0.27, Shoot = 0.6 }, -- from how many studs a second he sets off: studs he sinks into his hind legs and back, radians his chest then rises, his neck is drawn back at each joint, and the share of it that it shoots out beyond
	Tails = { Swing = { 1.45, -1.25 }, Apart = 0.16, Damp = 0.3 }, -- radians a whole tail swings up over his back as he stops, and stretches out behind him as he sets off; how far they drift apart afterwards
	Bounce = 1.6, Carry = 0.3, -- radians a second his wings give under each of the first two steps; how much higher they lie folded
	Lands = { Wing = 0.34, Tail = 0.1, Neck = 0.16, Most = 1 }, -- what wings, tails and neck feel of a front paw that lands, radians a second; hind ones half of it
	Chin = { Low = 10, Soft = 4, Reach = 27, Most = 0.4 }, -- studs the joint of his head stays above the ground
	Press = 0.16, Splay = 0.1, Put = CFrame.new(-11.9, 8.1, -8.6), Floor = { 0, 0, -0.1, -0.5 }, -- studs a paw sinks in and radians its toes spread under his weight; what it takes to set each paw of the stand down on the ground
	Bend = 0.17, Bank = 0.03, -- how far his back bends into a turn for every radian a second, and leans
	Breath = { Long = 4.6, Short = 1.25, In = 0.36, Rest = 0.2, Deep = { 0.7, 1.3 }, Pant = 1.5, Ribs = 2.4, Wings = 0.03 }, -- seconds a breath lasts at rest and out of breath, the shares of it he draws in and holds still; how far ribs and wings go with it
	Blink = { 1.1, 6.5 }, Lid = 0.44, Shut = 0.2,
	Tail = { Clear = 0.045, Feel = 0.24, Up = 0.05, Pull = 2.3, Damp = 0.42 }, -- how far a turn leaves his tails behind, in radians for a radian a second
	Wings = { After = { 6, 17 }, Lift = 0.1, Pull = 6, Damp = 0.33, Fold = 2.1, Late = 0.25, -- he shakes them into place; how briskly they fold and open, and how much later than his shoulders
		Arm = 0.62, Fore = -1.05, Hand = { 0.8, 0.6, 0.42, 0.26 }, In = 0.3, Open = 0.2 }, -- what folding them is, in radians of each joint and of the four fingers, which close like a fan; and opening them
	Jaw = { Shut = 0.3, Pull = 5, Lip = 0.35 }, -- radians from the jaw of the stand to a closed mouth; studs his lips draw up
}
-- How his whole body stands in a mood, against the plain stand: studs his hips go (y up, z back), radians his back pitches (up in front) and his chest opens, his hips sag to one side (roll, x), studs his
-- shoulder blades stand up through his back; wings: 1 folded flat, 0 as they are, below 0 open; shut: how closed his mouth is; anger: lips and the light in his neck; hold: he forgets to breathe; restless: how much sooner his weight goes over.
type Stand = { y: number, z: number, pitch: number, chest: number, roll: number, x: number, blade: number, wings: number, shut: number, anger: number, hold: number, restless: number }
local function stand(y: number, z: number, pitch: number, chest: number, roll: number, x: number, blade: number, wings: number, shut: number, anger: number, hold: number, restless: number): Stand
	return { y = y, z = z, pitch = pitch, chest = chest, roll = roll, x = x, blade = blade, wings = wings, shut = shut, anger = anger, hold = hold, restless = restless }
end
-- How he can be: how often, the root of the neck up or down, how far past what he looks at, tilt of the head, seconds he stays so (least, most), and the stand.
type Mood = { name: string, often: number, rise: number, past: number, tilt: number, stay: { number }, body: Stand }
local HUNTS: { Mood } = {
	{ name = "stare", often = 3, rise = 0.25, past = 0, tilt = 0.04, stay = { 1, 2.4 }, body = stand(-0.5, -0.8, 0.01, 0.02, 0, 0, 0, -0.35, 0.75, 0.25, 1, 0.3) }, -- he has you: wings a little open, not a breath
	{ name = "stalk", often = 3, rise = -0.45, past = 0.05, tilt = 0.06, stay = { 1.6, 3.4 }, body = stand(-1.2, -1.6, -0.15, 0, 0, 0, 2.7, 1, 0.55, 0.5, 0, 2.6) }, -- chest to the ground, hindquarters high
	{ name = "tower", often = 2, rise = 1, past = 0.05, tilt = 0.03, stay = { 0.9, 2.2 }, body = stand(-3.4, 3.2, 0.34, 0.14, 0, 0, -0.6, -1, 0.1, 1, 0, 0.6) }, -- front legs long, chest open, his weight behind
	{ name = "one eye", often = 2, rise = 0.2, past = 0.34, tilt = 0.14, stay = { 0.8, 1.9 }, body = stand(-0.6, 0.8, 0.02, 0.03, 0.05, 1.2, 0.8, 0.1, 0.8, 0.2, 0, 0.7) },
	{ name = "scent", often = 2, rise = -0.8, past = 0.12, tilt = 0.1, stay = { 0.8, 1.6 }, body = stand(-0.6, -1.8, -0.1, -0.02, 0, 0, 1.2, 0.5, 1, 0, 0, 1) },
	{ name = "beside", often = 1, rise = -0.1, past = 0.8, tilt = 0.08, stay = { 0.7, 1.6 }, body = stand(-3.6, 1.6, 0.1, -0.03, 0.24, 3.6, 0.3, 1, 1, 0, 0, 0.4) }, -- as if you were nothing: one hip sags
}
local ALONE: { Mood } = {
	{ name = "far", often = 3, rise = 0.8, past = 0.9, tilt = 0.04, stay = { 1, 2.6 }, body = stand(-1, 1, 0.1, 0.05, 0.03, 0.6, 0, 0.3, 1, 0, 0, 0.5) },
	{ name = "ground", often = 3, rise = -0.75, past = 0.6, tilt = 0.08, stay = { 0.8, 1.8 }, body = stand(-1.2, -0.8, -0.1, 0, 0.03, 0.6, 1, 0.7, 1, 0, 0, 1) },
	{ name = "behind", often = 1.5, rise = 0.3, past = 1.15, tilt = 0.1, stay = { 0.8, 1.8 }, body = stand(-1, 0.3, 0.03, 0, 0.06, 1, 0, 0.4, 1, 0, 0, 0.6) }, -- to his own tails
	{ name = "rest", often = 3, rise = -0.5, past = 0.15, tilt = 0.03, stay = { 2.5, 6 }, body = stand(-4.6, 1.8, 0.11, -0.02, 0.12, 2, 0.2, 1, 1, 0, 0, 0.3) },
}
local PLAIN = stand(0, 0, 0, 0, 0, 0, 0, 0, 0.5, 0, 0, 1)
-- Who leads shows in all of it: how long he stays with a thing, what he does most.
local TEMPERS: { [string]: { stay: number, more: string } } = {
	Red = { stay = 0.65, more = "one eye" }, Blue = { stay = 1.25, more = "stare" }, Green = { stay = 1.1, more = "tower" }, Ochre = { stay = 0.8, more = "scent" },
}
local NECK = { "Head", "Neck6", "Neck5", "Neck4", "Neck3", "Neck2", "Neck1" }
local TOES: { { string } } = {} -- of each paw, the root of each toe, the outermost first; the last one is the thumb
for i, leg in { "FL", "FR", "HL", "HR" } do
	TOES[i] = {}
	for k = 0, 3 do table.insert(TOES[i], leg .. "t" .. k .. "a") end
end
local PUT = { "FL4" } -- every joint of the front left paw
for k = 0, 4 do for _, half in { "a", "b" } do table.insert(PUT, "FLt" .. k .. half) end end
-- joints that only soften a bend: half of another one; and of a limb's own turning about its length, a share
local HALVES, TWISTS = {}, {} :: { { any } }
for _, side in { "L", "R" } do
	for _, leg in { "F", "H" } do
		local l = leg .. side
		HALVES[l .. "e"], HALVES[l .. "w"], HALVES[l .. "h"] = l .. "2", l .. "3", l .. "1"
		table.insert(TWISTS, { l .. "u", l .. "1", (PARTS[l .. "2"].pivot - PARTS[l .. "1"].pivot).Unit, -0.65 })
		table.insert(TWISTS, { l .. "v", l .. "3", (PARTS[l .. "3"].pivot - PARTS[l .. "2"].pivot).Unit, 0.6 })
	end
	HALVES["W" .. side .. "h"], HALVES["W" .. side .. "e"] = "W" .. side .. "1", "W" .. side .. "2"
end
local LEGS = { { "FL1", "FL2", "FL3" }, { "FR1", "FR2", "FR3" }, { "HL1", "HL2", "HL3" }, { "HR1", "HR2", "HR3" } }

-- his tails, each with its own weight: its joints, how briskly it comes, how much later than the first, to which side it drifts, its share of the swing and of the stretch
local TAILS = {
	{ "T", 1, 14, 2.9, 0, 1, 1, 0.75 }, { "O", 1, 10, 3.6, 0.16, -1, 0.9, 0.1 }, { "B", 1, 9, 3.3, 0.2, 1, 0.3, 1 }, { "R", 1, 9, 5, 0.5, -1, 0.5, 0.5 },
}
local BALLS = { "FL4", "FR4", "HL4", "HR4" } -- what of a paw the ground bears

-- the way each knee folds, in the limb above it
local BENDS: { [string]: Vector3 } = {}
for _, leg in LEGS do
	local one, two, three = PARTS[leg[1]].pivot, PARTS[leg[2]].pivot, PARTS[leg[3]].pivot
	BENDS[leg[1]] = (two - one):Cross(three - two).Unit
end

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
		sway = { 0, 0, 0 }, swayRate = { 0, 0, 0 }, swayTo = { 0, 0, 0 }, swayUntil = 0, body = table.clone(PLAIN) :: any, bodyRate = {} :: { [string]: number }, yaw = 0, chest = 0, chestRate = 0, hips = 0, hipsRate = 0, neckRise = 0,
		paw = 0, pawAt = 0, pawLong = 1, pawNext = 4, feels = false, feet = { Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero }, stepFrom = Vector3.zero, stepTo = Vector3.zero,
		ahead = { Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero }, backAt = math.huge, lifted = { 0, 0, 0, 0 },
		bend = 0, bendRate = 0, breath = hash(seed), deep = 1, swell = 0, later = 0, effort = 0,
		blinkAt = 1 + 3 * hash(seed + 2), blink = 0, tail = 0, tailRate = 0, tailUp = 0, tailUpRate = 0, turn = 0,
		moved = nil :: CFrame?, fresh = 0, balls = {} :: { Vector3 }, down = { true, true, true, true }, twist = { 0, 0, 0, 0 }, air = { 0, 0, 0, 0 }, landed = {} :: { number }, rested = true, top = 0, startAt = -99, stopAt = -99, trod = 9, bounceAt = math.huge, tails = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }, speed = 0, surge = 0, surgeRate = 0, dip = 0, dipRate = 0,
		wing = { 0, 0 }, wingRate = { 0, 0 }, wingNext = 3 + 6 * hash(seed + 4), fold = 0, folded = 0, foldRate = 0, held = 0, walk = 0,
	}
	for name in PLAIN :: any do life.bodyRate[name] = 0 end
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
	life.moodUntil = life.t + 1 + between(life, pick.stay) * temper.stay -- the way there, and the stay
end

local function neck(life: any, sense: Sense, h: number)
	local hunts = sense.yaw ~= nil
	if hunts ~= life.hunting or life.t >= life.moodUntil then change(life, sense, hunts) end
	life.hunting = hunts
	local yaw = math.clamp((sense.yaw or 0) + life.past, -CFG.Yaw, CFG.Yaw)
	life.neckRise += (life.rise - life.neckRise) * (1 - math.exp(-h / 0.35)) -- after his shoulders
	life.yaw = yaw
	local rise = life.neckRise * (if life.neckRise > 0 then CFG.Rise.Up else CFG.Rise.Down)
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

-- Hips and shoulders go into the mood; the shoulders come round to where he looks, and the hips after them.
local function torso(life: any, sense: Sense, h: number)
	local B, F = CFG.Body, CFG.Follow
	local mood = life.mood
	local to: any, at, rate = if mood then mood.body else PLAIN, life.body, life.bodyRate
	for name, want in to do
		if name == "roll" or name == "x" then want *= life.side end
		at[name], rate[name] = spring(at[name], rate[name], want, if name == "shut" or name == "anger" then CFG.Jaw.Pull else B.Pull, B.Damp, h)
	end
	local past = math.max(0, math.abs(life.yaw) - F.From * 0.3) * math.sign(life.yaw)
	life.chest, life.chestRate = spring(life.chest, life.chestRate, past * F.Chest, B.Chest, 1, h)
	life.hips, life.hipsRate = spring(life.hips, life.hipsRate, life.chest * F.Hips / F.Chest, B.Hips, 1, h)
end

-- Where his body wants a paw, against the stand: the front ones go round with his shoulders.
local function wanted(life: any, i: number): Vector3
	if i > 2 then return life.ahead[i] end
	local pivot = PARTS[LEGS[i][3]].pivot
	local arm = Vector3.new(pivot.X, 0, pivot.Z - PARTS.Hips.pivot.Z)
	return CFrame.Angles(0, life.chest * 0.8, 0) * arm - arm + life.ahead[i]
end

local function weight(life: any, sense: Sense, h: number)
	local S, P, Q = CFG.Sway, CFG.Paw, CFG.Step
	local still = sense.speed < P.Speed and math.abs(sense.turn) < 0.06 and sense.walk < 0.05
	if life.t >= life.swayUntil and life.paw == 0 then
		local side = if life.swayTo[1] > 0 then -1 else 1
		life.swayTo = { side * (0.35 + 0.65 * dice(life)), dice(life) * 2 - 1, dice(life) }
		life.swayUntil = life.t + between(life, S.Stay) / math.max(0.3, life.body.restless)
	end
	if life.t > life.backAt and life.paw == 0 then -- the paw that felt ahead comes home
		for i = 1, 4 do life.ahead[i] = Vector3.zero end
		life.backAt = math.huge
	end
	if life.paw == 0 and still then
		local off, which = Q.Off, 0
		for i = 1, 4 do
			local gap = (wanted(life, i) - life.feet[i]).Magnitude
			if gap > off then off, which = gap, i end
		end
		if which > 0 then -- a small step
			life.paw, life.feels, life.pawAt, life.pawLong = which, false, life.t + 0.06, Q.Seconds
			life.stepFrom = life.feet[which]
		elseif life.t >= life.pawNext and life.body.hold < 0.5 and life.body.restless > 0.55 then -- a paw feels ahead; first his weight goes off it
			which = 1 + math.floor(dice(life) * 2) % 2
			life.paw, life.feels, life.pawAt, life.pawLong = which, true, life.t + 0.6, between(life, P.Seconds)
			life.swayTo, life.swayUntil = { if which == 1 then 1 else -1, -0.7, 0.3 }, life.pawAt + life.pawLong
			life.stepFrom = life.feet[which]
			life.ahead[which] = Vector3.new((dice(life) - 0.5) * 1.2, 0, -P.Ahead * (0.7 + 0.3 * dice(life)))
			life.backAt = life.pawAt + life.pawLong + between(life, P.Keep)
		end
	end
	for i = 1, 4 do life.lifted[i] *= math.exp(-9 * h) end
	if life.paw > 0 then
		local u = (life.t - life.pawAt) / life.pawLong
		local foot = life.paw
		if u > 0 then
			local goal = wanted(life, foot)
			if life.feels then
				-- up, held there while it feels about, down with care
				local lift = if u < 0.28 then soft(u / 0.28) else 1 - soft((u - 0.68) / 0.32)
				local feel = math.sin(math.clamp((u - 0.28) / 0.45, 0, 1) * math.pi * 3) * P.Feel * soft(lift * 4 - 3)
				life.feet[foot] = life.stepFrom:Lerp(goal, soft((u - 0.2) / 0.5)) + Vector3.new(0, lift * P.High + feel * 0.4, feel)
				life.lifted[foot] = lift
			else
				local lift = math.sin(math.pi * math.clamp(u, 0, 1)) ^ 1.3
				life.feet[foot] = life.stepFrom:Lerp(goal, soft(u)) + Vector3.new(0, lift * Q.High, 0)
				life.lifted[foot] = math.max(life.lifted[foot], lift * 0.6)
			end
		end
		if u >= 1 then
			life.feet[foot] = wanted(life, foot)
			life.paw = 0
			if life.feels then -- and only now he leans on it
				life.pawNext = life.t + between(life, P.After)
				life.swayTo, life.swayUntil = { if foot == 1 then -1 else 1, 1, 0.5 }, life.t + 2
			end
		end
	elseif not still then
		for i, foot in life.feet do
			if not sense.moved then life.feet[i] = foot * math.exp(-5 * h) end -- else each stays where it landed (bear)
			life.ahead[i] = Vector3.zero
		end
		local up = life.lifted -- his weight goes over to the paws that stand
		life.swayTo[1] = math.clamp(up[1] - up[2] + 0.6 * (up[3] - up[4]), -1, 1) * CFG.Going.Side
		life.swayUntil = life.t + 0.4
	end
	if still then for i, foot in life.feet do if i ~= life.paw and foot.Y > 0 then life.feet[i] = Vector3.new(foot.X, foot.Y * math.exp(-9 * h), foot.Z) end end end
	for k = 1, 3 do life.sway[k], life.swayRate[k] = spring(life.sway[k], life.swayRate[k], life.swayTo[k], if still then S.Pull * (0.8 + 0.2 * life.body.restless) else CFG.Going.Lean, 0.9, h) end
end

-- He is heavy: a change of speed takes hold of his feet first, his body comes after.
local function going(life: any, sense: Sense, h: number)
	local G = CFG.Going
	life.surgeRate += math.clamp(sense.speed - life.speed, -12, 12) * G.Share -- behind him is +z
	life.speed = sense.speed
	life.surge, life.surgeRate = spring(life.surge, life.surgeRate, 0, G.Pull, G.Damp, h)
	life.surge = math.clamp(life.surge, -G.Most, G.Most)
	life.dip, life.dipRate = spring(life.dip, life.dipRate, 0, 7, 0.45, h)
	life.top = math.max(life.top * math.exp(-h), sense.speed)
	if life.rested and sense.speed > CFG.Start.From then
		life.rested, life.startAt, life.trod = false, life.t, 0
	elseif not life.rested and sense.speed < CFG.Start.From * 0.6 then
		if life.top > 3 then life.stopAt = life.t end
		life.rested = true
	end
	if life.t > life.bounceAt then
		life.bounceAt = math.huge
		for k = 1, 2 do life.wingRate[k] -= CFG.Bounce end
	end
	local T = CFG.Tails
	for k, tail in TAILS do
		local go, halt = life.t - life.startAt - tail[5] * 0.5, life.t - life.stopAt - tail[5]
		local to = T.Swing[1] * (soft(halt / 0.25) - soft((halt - 0.55) / 0.5)) + T.Swing[2] * tail[8] * (soft(go / 0.3) - soft((go - 0.9) / 0.9))
		local one = life.tails[k]
		one[1], one[2] = spring(one[1], one[2], to, tail[4], T.Damp, h)
	end
end

local function rest(life: any, sense: Sense, h: number)
	local B, W, L = CFG.Breath, CFG.Wings, CFG.Tail
	-- breath: short and deep after a blow, long and uneven at rest
	life.effort += (math.max(sense.effort, sense.walk * 0.25) - life.effort) * (1 - math.exp(-h / (if sense.effort > life.effort then 0.4 else 3.5)))
	life.held += ((if life.body.hold > 0.5 and life.effort < 0.25 then 1 else 0) - life.held) * (1 - math.exp(-5 * h)) -- who stares forgets to breathe
	life.breath += h * (1 - 0.97 * life.held) / (B.Long + (B.Short - B.Long) * life.effort) / (0.8 + 0.2 * life.deep)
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
	-- his wings belong to his mood, a little after his shoulders
	life.fold += (life.body.wings - life.fold) * (1 - math.exp(-h / W.Late))
	life.folded, life.foldRate = spring(life.folded, life.foldRate, life.fold, W.Fold, 0.9, h)
	-- wings: lifted off his back a little, and laid down again, one after the other
	if life.t >= life.wingNext then
		life.wingNext = life.t + between(life, W.After)
		life.wingFrom = { life.t, life.t + 0.12 + 0.3 * dice(life) }
	end
	for k = 1, 2 do
		local since = life.t - (if life.wingFrom then life.wingFrom[k] else life.t + 9)
		local to = (if since > 0 and since < 0.55 then W.Lift else 0) + 0.008 * life.swell
		life.wing[k], life.wingRate[k] = spring(life.wing[k], life.wingRate[k], to, W.Pull, W.Damp, h)
	end
end

function DrakeLiving.step(life: any, dt: number, sense: Sense)
	life.walk = sense.walk
	life.moved, life.fresh = sense.moved, dt
	table.clear(life.landed)
	local all = math.min(dt, CFG.Tick * CFG.Most)
	local n = math.max(1, math.ceil(all / CFG.Tick - 0.1))
	for _ = 1, n do -- whole steps of one picture, never a picture with none of them or two
		local h = all / n
		life.t += h
		neck(life, sense, h)
		torso(life, sense, h)
		weight(life, sense, h)
		rest(life, sense, h)
		going(life, sense, h)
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
	local now = math.acos(math.clamp((knee - hip).Unit:Dot((c - knee).Unit), -1, 1))
	local own = a:VectorToWorldSpace(BENDS[leg[1]])
	if axis:Dot(own) < 0 then axis, now = -axis, -now end -- a straight leg never folds over to the wrong side
	-- nearly straight, its plane is that of the limb itself
	axis = (axis / (upper * lower) + own * 0.08).Unit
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

-- A paw that bears him stays where it landed, however the walk goes on or stops; a lifted one finds back into the walk. ball: where the pose has it.
local function bear(life: any, i: number, ball: Vector3)
	local G, dt, moved = CFG.Ground, life.fresh, life.moved :: CFrame
	local low = ball.Y < G.Low
	life.air[i] = math.clamp((ball.Y - G.Low) / G.High, 0, 1)
	life.lifted[i] = math.max(life.lifted[i], life.air[i])
	local was = life.balls[i]
	if i == life.paw or not was then
		life.twist[i] *= math.exp(-G.Swing * dt)
	elseif low then
		local _, about = moved:ToEulerAnglesYXZ()
		life.twist[i] = math.clamp(life.twist[i] - about, -G.Turn, G.Turn)
		local off = moved:PointToObjectSpace(was) - ball
		off = Vector3.new(off.X, 0, off.Z)
		if off.Magnitude > G.Most then off = off.Unit * G.Most end
		life.feet[i] = off + Vector3.new(0, life.feet[i].Y * math.exp(-G.Swing * dt), 0)
		if not life.down[i] then -- it lands, and he feels it
			local L, much = CFG.Lands, if i <= 2 then 1 else 0.5
			for k = 1, 2 do life.wingRate[k] -= L.Wing * much * (if k % 2 == i % 2 then 1 else 0.6) end
			life.tailUpRate -= L.Tail * (1.5 - much)
			life.dipRate -= L.Neck * much
			table.insert(life.landed, i)
			if life.trod < 2 then life.trod += 1 life.bounceAt = life.t + 0.1 end
		end
	else
		life.feet[i] *= math.exp(-G.Swing * dt)
		life.twist[i] *= math.exp(-G.Swing * dt)
	end
	life.down[i] = low
	life.balls[i] = ball + life.feet[i]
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
		if life.moved and life.fresh > 0 then bear(life, i, cf * (PARTS[BALLS[i]].pivot - PARTS[leg[3]].pivot)) end
		if life.twist[i] ~= 0 then -- turned about its ball
			local ball = cf * (PARTS[BALLS[i]].pivot - PARTS[leg[3]].pivot)
			cf = CFrame.new(ball) * CFrame.Angles(0, life.twist[i] * w, 0) * CFrame.new(-ball) * cf
		end
		local load = (1 - life.lifted[i]) * (1 + (if i % 2 == 1 then -1 else 1) * life.sway[1] * 0.5) -- what he puts on it
		if i == 1 then -- the stand of the clip has this paw on tiptoe: he puts it down whole
			local down = w * (1 - life.walk)
			cf = cf:Lerp(CFG.Put, down) + Vector3.new(0, 6 * down * (1 - down), 0)
			for _, toe in PUT do if pose[toe] then pose[toe] = pose[toe]:Lerp(CFrame.identity, down) end end
		end
		held[i] = cf + (life.feet[i] + Vector3.new(0, CFG.Floor[i] * (1 - life.walk) - CFG.Press * load, 0)) * w
		for k, toe in TOES[i] do -- the toes spread under his weight, and hang together in the air
			local way = (k - 2.5) * (if i % 2 == 1 then -1 else 1)
			add(pose, toe, CFrame.Angles(-0.45 * life.lifted[i] * w, way * CFG.Splay * (load - 0.5) * w, 0))
		end
	end
	life.fresh = 0
	-- his body over them
	local calm = w * (1 - 0.7 * life.walk)
	local side, ahead, down, bend = life.sway[1], life.sway[2], life.sway[3], life.bend * CFG.Bend
	local B = life.body
	local lift = Vector3.new(B.x, -(down * S.Down) + B.y + 0.09 * breath, B.z - ahead * S.Ahead)
	-- setting off: he sinks into his hind legs, pushes, and his chest comes up; his head goes last
	local A, go = CFG.Start, life.t - life.startAt
	local sink = (soft(go / 0.24) - soft((go - 0.28) / 0.4)) * w
	local drive = (soft((go - 0.3) / 0.36) - soft((go - 0.78) / 0.7)) * w
	local drawn = (soft(go / 0.24) - soft((go - 0.52) / 0.18)) * w - A.Shoot * (soft((go - 0.58) / 0.16) - soft((go - 0.84) / 0.7)) * w
	local G, lean = CFG.Going, side * w * (1 - 0.25 * life.walk)
	local pitch, roll = B.pitch * calm + life.surge * G.Pitch * w + A.Drive * drive, B.roll * calm
	add(pose, "Hips", CFrame.Angles(0.006 * ahead * calm + pitch * 0.5, life.hips * w, -lean * S.Roll - life.bend * CFG.Bank * w - roll), lift * calm + Vector3.new(lean * S.Side, -0.3 * math.abs(life.surge) * w - A.Sink * sink, life.surge * w + A.Back * sink))
	add(pose, "Waist", CFrame.Angles(pitch * 0.3, bend * 0.3 * w + (life.chest - life.hips) * 0.4 * w, lean * S.Roll * 0.5 + roll * 0.6))
	add(pose, "Rib", CFrame.Angles(0.012 * life.later * calm + pitch * 0.2, bend * 0.35 * w + (life.chest - life.hips) * 0.35 * w, lean * S.Roll * 0.5 + roll * 0.6))
	add(pose, "Chest", CFrame.Angles((0.022 * breath + B.chest) * calm, bend * 0.35 * w + (life.chest - life.hips) * 0.25 * w, 0))
	for name, share in RIG.Breathes do
		if pose[name] then pose[name] += share * ((if name == "Belly" then life.later else breath) * CFG.Breath.Ribs * w) end
	end
	-- the blades stand up through his back, in turn, as his weight goes over
	add(pose, "FL0", CFrame.identity, Vector3.new(0, B.blade * (0.62 - 0.38 * side) * calm, 0))
	add(pose, "FR0", CFrame.identity, Vector3.new(0, B.blade * (0.62 + 0.38 * side) * calm, 0))
	for _, name in ROOT do after[name] = frameOf(pose, after, name) end
	for i, leg in LEGS do -- a paw in the air goes with his body, not with the ground
		local up, over = life.air[i] * w, PARTS[leg[1]].parent
		if up > 0.01 then held[i] = held[i]:Lerp(after[over] * before[over]:Inverse() * held[i], up) end
	end
	for i = 1, 2 do -- a front leg at full stretch draws its shoulder blade down with it
		local one, two, three = PARTS[LEGS[i][1]], PARTS[LEGS[i][2]], PARTS[LEGS[i][3]]
		local blade = after[one.parent]
		local way = held[i].Position - blade * (one.pivot - PARTS[one.parent].pivot)
		local over = way.Magnitude - 0.985 * ((two.pivot - one.pivot).Magnitude + (three.pivot - two.pivot).Magnitude)
		if over > 0 then
			local shift = way.Unit * over
			after[one.parent] = blade + shift
			add(pose, one.parent, CFrame.identity, after.Chest:VectorToObjectSpace(shift))
		end
	end
	for i, leg in LEGS do plant(pose, leg, held[i], after[PARTS[leg[1]].parent]) end
	-- his neck, his lids and jaw
	for i, name in NECK do
		local at = life.at[i]
		if name == "Neck1" then add(pose, name, CFrame.Angles(-(pitch + B.chest * calm) * 0.8, 0, -roll * 0.2)) end -- his neck does not go with his back
		if name == "Neck2" or name == "Neck3" then add(pose, name, CFrame.Angles(0, -life.chest * 0.5 * w, 0)) end
		if i >= 4 then add(pose, name, CFrame.Angles((life.surge * G.Neck + life.dip) * (i - 3) / 4 * w, 0, 0)) end -- it swings on as he stops, and gives as a paw lands
		if drawn ~= 0 then add(pose, name, CFrame.Angles(A.Neck * drawn * (if i >= 6 then 1 elseif i >= 3 then -0.35 else -0.5), 0, 0)) end
		add(pose, name, CFrame.Angles(0, at[1] * w, 0) * CFrame.Angles((at[2] + (if i == 6 then -0.02 * life.later else 0)) * w, 0, at[3] * w))
	end
	-- never with the chin in the ground: the root of the neck carries him higher
	local head = after.Chest
	for i = #NECK, 1, -1 do
		local part = PARTS[NECK[i]]
		head *= (pose[NECK[i]] or CFrame.identity) + (part.pivot - PARTS[part.parent].pivot)
	end
	local low = CFG.Chin.Low - head.Position.Y
	low = 0.5 * (low + math.sqrt(low * low + CFG.Chin.Soft ^ 2)) -- it begins softly
	add(pose, NECK[#NECK], CFrame.Angles(math.min(CFG.Chin.Most, low / CFG.Chin.Reach) * w, 0, 0))
	local gasp = math.max(0, life.effort - 0.3)
	add(pose, "Jaw", CFrame.Angles((CFG.Jaw.Shut * B.shut * (1 - math.min(1, gasp * 1.6)) - 0.1 * gasp * (1 + 0.5 * breath)) * w, 0, 0))
	for _, name in { "LiL", "LiR", "NoL", "NoR" } do add(pose, name, CFrame.identity, Vector3.new(0, CFG.Jaw.Lip * B.anger * w, 0)) end
	local lid = CFrame.Angles(CFG.Lid * life.blink * w, 0, 0)
	add(pose, "LdL", lid)
	add(pose, "LdR", lid)
	-- what hangs on him
	add(pose, "Tail0", CFrame.Angles(life.tailUp * w - pitch * 0.45 + B.y * calm * CFG.Tail.Clear, (life.tail - life.hips * 0.6) * w, roll * 0.7))
	for k, tail in TAILS do
		local swing, halt = life.tails[k][1], life.t - life.stopAt - tail[5]
		local apart = (soft((halt - 0.6) / 0.6) - soft((halt - 1.6) / 2)) * CFG.Tails.Apart * tail[6]
		if math.abs(swing) < 0.002 and apart == 0 then continue end
		local n = tail[3] - tail[2] + 1
		for j = tail[2], tail[3] do add(pose, tail[1] .. j, CFrame.Angles(-swing * tail[7] * w / n * (0.6 + 0.8 * j / n), apart * w / n * 2, 0)) end
	end
	local W = CFG.Wings
	local fold, open = math.max(0, life.folded) * w, math.max(0, -life.folded) * w
	local breathes = CFG.Carry * math.clamp(1 + 3 * life.folded, 0, 1) * w + CFG.Breath.Wings * breath * w + math.max(0, life.surge) * CFG.Going.Wing * w -- he lifts them as he pushes off: his back tips them towards the ground
	for k, arm in { "WL", "WR" } do
		local way = if k == 1 then 1 else -1
		add(pose, arm .. "0", CFrame.Angles(-pitch * 0.5 - (A.Drive * drive + life.surge * G.Pitch * w) * 0.6, 0, -way * (life.wing[k] * w + open * W.Open + breathes)))
		add(pose, arm .. "1", CFrame.Angles(W.Arm * fold - 0.12 * open, 0, 0))
		add(pose, arm .. "2", CFrame.Angles(W.Fore * fold + 0.1 * open, 0, 0))
		for f = 0, 3 do add(pose, arm .. "F" .. f .. "0", CFrame.Angles(W.Hand[f + 1] * fold, way * (W.In * fold - 0.1 * open), 0)) end
	end
	for name, of in HALVES do
		if pose[name] and pose[of] then pose[name] = CFrame.identity:Lerp(pose[of].Rotation, 0.5) + pose[name].Position end
	end
	for _, twist in TWISTS do
		if pose[twist[1]] and pose[twist[2]] then
			local about, angle = pose[twist[2]]:ToAxisAngle()
			local round = 2 * math.atan2(math.sin(angle / 2) * about:Dot(twist[3]), math.cos(angle / 2))
			pose[twist[1]] = CFrame.fromAxisAngle(twist[3], round * twist[4]) + pose[twist[1]].Position
		end
	end
end

return DrakeLiving

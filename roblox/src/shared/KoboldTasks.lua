--!strict
-- Purpose: what the kobolds do with themselves at home: dig at the rock, hold a lamp over it, scratch a sign, copy the Elder, nod off, steal a sack, roll a lump of coal, sort what they carried off. All of it follows from the time, so every player sees the same and those who do a thing together keep time.
-- Dependencies: none (maths only). The modes are set by KoboldMind (KoboldDen.Bands), drawn by KoboldPoses.
-- Public: Holds[mode]: what they have in their hands (Thing: a part of workspace.KoboldCorner); held(mode, rest, high, now, w) -> where it is, its pull, how much hands hold it (by which end);
--   Moves[mode]; move(mode, pose, now, w, who); minds(mode, now) -> how much it looks at what it holds; nod(mode) -> where it looks, down (radians); hits(before, now) -> true when the claw strikes the rock or breaks free of it between two moments;
--   stretch(mode, now, w) -> how much longer and thinner what they pull at becomes; heed(mode, now, late) -> how much it listens, and where to (radians). They work like lizards: on, a stop, the head snaps round to something, and on.
local KoboldTasks = {}

export type Who = { heavy: string?, tail: { string }, lamp: boolean, shut: { [string]: CFrame }, seed: number, heed: number }

-- Thing: which part; where the two hands take hold of it (studs, in its own frame: -z along the way); Ease: how fast they have it.
KoboldTasks.Holds = {
	tug = { Thing = "KoboldSack", Grip = 0.93, Wide = 0.13, Lift = 0.72, Lean = 0.42, Pull = 0.17, Ease = 3, Long = 0.36, Thin = 0.24 },
	sneak = { Thing = "KoboldSack", Grip = 0.93, Wide = 0.13, Lift = 0.05, Lean = -0.1, Pull = 0.6, Ease = 2 }, -- while the other one sleeps
	show = { Thing = "KoboldFind", Grip = 0, Wide = 0.14, Lift = 0, Lean = -0.06, Pull = 0, Ease = 2.5 },
	roll = { Thing = "KoboldLump", Grip = 0.1, Wide = 0.2, Lift = 0, Lean = -0.42, Pull = 0, Ease = 3 },
	sort = { Thing = "KoboldStone", Grip = 0, Wide = 0.16, Lift = 0, Lean = -0.3, Pull = 0, Ease = 2.5 },
} :: { [string]: any }

local CFG = {
	Dig = { Every = 3.1, Up = 1.2, Down = 0.42, Lean = 0.2, Strikes = 0.4, Free = 0.66 }, -- seconds from blow to blow; radians the arm goes up, and down; the back with it; when in that time the claw goes in, and when it comes out again
	Heed = { Every = 7.3, Often = 0.6, Long = { 0.5, 1.5 }, Far = { 0.5, 1 }, Late = 0.3 }, -- seconds in which something makes them listen once at most, how often, how long, how far round the head goes; how much later the second of a pair looks up
	Tail = { Up = 1, Open = 2 }, -- radians the tail comes up at its root, and opens again towards the lamp, so that it hangs out over the dig
	Write = { Up = 0.95, Wide = 0.3, Fast = 7.5 },
	Copy = { Up = 1.25, Late = 0.7 },
	Nap = 9.5, -- seconds from one start out of its sleep to the next
	Roll = { There = 1.05, Wait = { 1.5, 0.8 }, Size = 0.42 }, -- seconds the lump is on its way; how long each of them keeps it; its radius in studs
	Sort = 7.5,
}

local function soft(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function hash(x: number): number
	local v = math.sin(x * 127.1 + 311.7) * 43758.5453
	return v - math.floor(v)
end

-- Beats that are never quite even: which beat it is, and how far into it (0 to 1).
local function beat(now: number, every: number): (number, number)
	local t = now / every
	t += 0.09 * math.sin(t * 2.17) + 0.06 * math.sin(t * 0.73 + 1)
	local i = math.floor(t)
	return i, t - i
end

-- Who works together hears the same thing.
local COMPANY = { dig = 1, light = 1, tug = 2, show = 4, copy = 4, write = 5, sort = 6, roll = 7 }

local function sound(mode: string, now: number): (number?, number, number, number, number) -- how far into this stretch, when it comes, how long they listen, the stretch's beginning, its number
	local of, H = COMPANY[mode], CFG.Heed
	if not of then return nil, 0, 0, 0, 0 end
	local t = now + of * 3.1
	local i = math.floor(t / H.Every)
	if hash(i * 7 + of) > H.Often then return nil, 0, 0, 0, 0 end
	return t - i * H.Every, 1 + 3 * hash(i * 3 + of), H.Long[1] + (H.Long[2] - H.Long[1]) * hash(i + of * 5), i * H.Every - of * 3.1, i * 11 + of
end

-- The time their work has come to: it stands still while they listen, and they make up for it afterwards.
local function work(mode: string, now: number): number
	local u, at, long, from = sound(mode, now)
	if not u or u <= at then return now end
	local every = CFG.Heed.Every
	return from + at + (if u < at + long then 0 else (u - at - long) * (every - at) / (every - at - long))
end

function KoboldTasks.heed(mode: string, now: number, second: boolean): (number, number)
	local u, at, long, _, i = sound(mode, now % 7200)
	if not u then return 0, 0 end
	u -= if second then CFG.Heed.Late else 0
	local F = CFG.Heed.Far
	return if u > at and u < at + long then 1 else 0, (if hash(i + 2) < 0.5 then -1 else 1) * (F[1] + (F[2] - F[1]) * hash(i + 5))
end

-- How deep the sleeper is under: sinks by stages, then starts up and looks about.
local function nap(now: number): number
	local _, u = beat(now, CFG.Nap)
	if u > 0.93 then return 1 - soft((u - 0.93) / 0.02) end
	return soft((u - 0.12) / 0.16) * 0.55 + soft((u - 0.38) / 0.1) * 0.45
end

-- Where the thing is at a moment. rest: where it lies; high: where it is held up, or its other end; w: from 0, lying there, to 1, in their hands.
-- The second number: how it pulls at their backs. The last two: how much they have hold of it at either end (the one it lies by, the other).
function KoboldTasks.held(mode: string, rest: CFrame, high: CFrame?, now: number, w: number): (CFrame, number, number, number)
	now = work(mode, now % 7200)
	local hold = KoboldTasks.Holds[mode]
	if mode == "roll" and high then
		local R = CFG.Roll
		local u = now % (2 * R.There + R.Wait[1] + R.Wait[2])
		local there, near, far = 0, 0, 0
		if u < R.There then there = 1 - (1 - u / R.There) ^ 2 near = 1 - u / 0.3 far = (u - R.There + 0.25) / 0.25
		elseif u < R.There + R.Wait[1] then there, far = 1, 1
		elseif u < 2 * R.There + R.Wait[1] then
			local v = (u - R.There - R.Wait[1]) / R.There
			there = (1 - v) ^ 2
			far, near = 1 - v * R.There / 0.3, (v - 1) * R.There / 0.25 + 1
		else near = 1 end
		local way = (high.Position - rest.Position).Magnitude
		local a, b = soft(near), soft(far)
		-- the one who has it gives it a turn or two before it lets go
		local play = 0.08 * math.sin(now * 5) * (a * (1 - there) + b * there)
		local at = rest.Rotation + rest.Position:Lerp(high.Position, there * w)
		return at * CFrame.new(0, 0, play * w) * CFrame.Angles(-(there * way - play) / R.Size * w, 0, 0), 0, a, b
	end
	local pull, turn, tip, sway, has = 0, 0, 0, 0, 1
	if mode == "tug" then
		local to = math.sin(now * 2.3 + 1.7 * math.sin(now * 0.61))
		pull = hold.Pull * (to * math.abs(to) + 0.35 * math.sin(now * 0.43)) -- it gives, and holds, and gives
		sway = 0.05 * math.sin(now * 9.1) * math.abs(to)
	elseif mode == "sneak" then -- by inches; when the sleeper starts, it has never touched the sack
		local _, u = beat(now, CFG.Nap)
		has = soft((u - 0.42) / 0.06) * (1 - soft((u - 0.925) / 0.015))
		local inch = math.clamp((u - 0.5) / 0.42, 0, 1) * 4
		pull = hold.Pull * (math.floor(inch) + soft((inch % 1) * 3)) / 4.0 * has
		sway = 0.03 * math.sin(now * 13) * has
	elseif mode == "sort" then -- out of the heap, up to its eye, round and round, and back
		local _, u = beat(now, CFG.Sort)
		w *= soft((u - 0.05) / 0.12) * (1 - soft((u - 0.78) / 0.12))
		turn, tip = 5 * soft((u - 0.2) / 0.5), 0.6 * math.sin(now * 2.2)
		has = 1
	else
		turn = 0.9 * math.sin(now * 0.7 + math.sin(now * 0.31) * 2)
		sway = 0.1 * math.max(0, math.sin(now * 0.9 + 2 * math.sin(now * 0.23)))
	end
	local from = if high then rest:Lerp(high, w) else rest
	return from * CFrame.new(0, (hold.Lift + sway) * w, -pull * w) * CFrame.Angles(tip * w, turn * w, sway * w), pull, has, has
end

function KoboldTasks.stretch(mode: string, now: number, w: number): (number, number)
	local hold = KoboldTasks.Holds[mode]
	if not hold.Long then return 1, 1 end
	local to = math.abs(math.sin(work(mode, now % 7200) * 2.3))
	return 1 + (hold.Long + 0.05 * to) * w, 1 - hold.Thin * w
end

local function turn(pose: { [string]: CFrame }, name: string, x: number, y: number, z: number)
	local cf = pose[name]
	if cf then pose[name] = CFrame.Angles(x, y, z) * cf.Rotation + cf.Position end
end

local function bow(pose: { [string]: CFrame }, by: number) -- forward, without moving its hips: its feet stay where they are
	turn(pose, "Waist", -by * 0.5, 0, 0)
	turn(pose, "Chest", -by * 0.5, 0, 0)
	turn(pose, "Neck1", by * 0.6, 0, 0)
end

-- Up it goes, hangs there, comes down hard, and sticks: it braces itself and jerks at it until the claw breaks out with a piece of the seam.
local function blow(now: number): (number, number, number)
	local D = CFG.Dig
	local i, u = beat(now, D.Every)
	if hash(i) < 0.15 then return 0, 0, 0 end -- now and then it only looks
	local up = soft(u / 0.27)
	local down = soft((u - D.Strikes + 0.05) / 0.05)
	local free = soft((u - D.Free) / 0.05)
	local rest = soft((u - 0.78) / 0.2)
	local arm = D.Up * up * (1 - down) + D.Down * down * (1 - free) + 0.8 * free
	local jerk = down * (1 - free) * (0.4 + 0.6 * math.max(0, math.sin((u - D.Strikes) * 62)))
	return arm * (1 - rest), down * (1 - free), jerk
end

local Moves: { [string]: (pose: { [string]: CFrame }, now: number, w: number, who: Who) -> () } = {}
KoboldTasks.Moves = Moves

function Moves.dig(pose, now, w, who)
	local arm, down, jerk = blow(now)
	local side = who.heavy or "R"
	local way = if side == "R" then 1 else -1
	turn(pose, "Arm" .. side, (arm + 0.25) * w, 0, way * 0.1 * w)
	turn(pose, "Fore" .. side, (arm * 0.45 + 0.1 - 0.16 * jerk) * w, 0, 0)
	bow(pose, CFG.Dig.Lean * (down - 0.5 * math.max(0, arm) + 0.5 - 1.7 * jerk) * w)
	turn(pose, "Chest", 0, way * (arm * 0.22) * w, 0)
	-- the free hand leans on the rock
	local other = if side == "R" then "L" else "R"
	turn(pose, "Arm" .. other, 0.75 * w, 0, -way * 0.15 * w)
	turn(pose, "Fore" .. other, 0.3 * w, 0, 0)
end

-- The tail comes up over its back with the lamp on it; who has none leans in and looks.
function Moves.light(pose, now, w, who)
	local n = #who.tail
	if who.lamp then
		local sum = 0
		for i, name in who.tail do
			local by = -CFG.Tail.Up * math.max(0, 1 - 2 * (i - 1) / n) * 4 / (n + 2) + CFG.Tail.Open * math.max(0, 2 * i / n - 1) * 4 / (n + 2)
			by += 0.02 * math.sin(now * 0.9 - i * 0.4)
			sum += by
			turn(pose, name, by * w, 0.05 * math.sin(now * 0.6 - i * 0.5) * w, 0)
		end
		turn(pose, "Lamp", -sum * w, 0, 0.12 * math.sin(now * 1.9) * w) -- it hangs straight down all the same
	end
	local lean = 0.16 + 0.1 * math.sin(now * 0.47 + 2 * math.sin(now * 0.19))
	bow(pose, lean * w)
	turn(pose, "Chest", 0, 0, 0.08 * math.sin(now * 0.53) * w)
end

-- Short strokes, a step back of the head to see how it looks, more strokes.
function Moves.write(pose, now, w, who)
	local i, u = beat(now, 3.1)
	local on = soft(u / 0.12) * (1 - soft((u - 0.62) / 0.12))
	local W = CFG.Write
	local stroke = math.sin(now * W.Fast + math.sin(now * 2.7)) * on
	turn(pose, "ArmR", (W.Up * (0.45 + 0.55 * on) + 0.12 * stroke) * w, (hash(i) - 0.5) * W.Wide * on * w + 0.1 * stroke * w, 0)
	turn(pose, "ForeR", (0.2 * on + 0.16 * stroke) * w, 0, 0)
	bow(pose, (0.14 * on - 0.1) * w)
	turn(pose, "Head", 0, 0, (1 - on) * 0.3 * (if hash(i + 3) < 0.5 then -1 else 1) * w)
end

-- The Elder holds its head up for once: it is being looked at.
function Moves.tug(pose, now, w) -- heads back and aside: nobody wants the other one's horn in its face
	local pull = math.abs(math.sin(now * 2.3))
	turn(pose, "Neck1", (0.2 + 0.1 * pull) * w, -0.1 * w, 0)
	turn(pose, "Head", 0.16 * w, -0.06 * w, 0.12 * w)
end

function Moves.show(pose, now, w, who)
	local _, u = beat(now, 5.3)
	for _, name in { "Neck1", "Neck2", "Head" } do
		local cf = pose[name]
		if cf then pose[name] = cf:Lerp(CFrame.new(cf.Position), 0.75 * w * (1 - who.heed)) end
	end
	turn(pose, "Head", 0.07 * math.sin(now * 1.3 + math.sin(now * 0.6)) * w, 0, 0.16 * (soft(u / 0.1) - soft((u - 0.5) / 0.1)) * w)
end

-- As the Elder does, a little late and far too much of it.
function Moves.copy(pose, now, w, who)
	local late = now - CFG.Copy.Late * (1 + who.seed % 3 * 0.6)
	local i, u = beat(late, 4.3 + who.seed % 3 * 0.4)
	local up = soft(u / 0.1) * (1 - soft((u - 0.55) / 0.1)) * (0.6 + 0.4 * hash(i))
	local wave = 0.14 * math.sin(now * 8.3) * up
	for side, way in { L = -1, R = 1 } do
		turn(pose, "Arm" .. side, (CFG.Copy.Up * up + wave * way) * w, 0, way * 0.22 * up * w)
		turn(pose, "Fore" .. side, 0.5 * up * w, 0, 0)
	end
	bow(pose, -0.2 * up * w)
	turn(pose, "Chest", 0, 0.25 * math.sin(late * 0.7 + math.sin(late * 0.31) * 2) * up * w, 0)
end

-- It has sunk back where it stands, snout in the air, its horn against the wall, its mouth open.
function Moves.doze(pose, now, w, who)
	local deep = nap(now)
	local air = math.sin(now * 2 * math.pi / 3.4)
	bow(pose, (-0.34 * deep + 0.03 * air) * w)
	turn(pose, "Chest", 0, 0.12 * deep * w, 0.08 * deep * w)
	turn(pose, "ArmL", -0.5 * deep * w, 0, 0)
	turn(pose, "ArmR", -0.3 * deep * w, 0, 0)
	turn(pose, "Neck1", 0.34 * deep * w, 0.1 * deep * w, 0.1 * deep * w)
	turn(pose, "Neck2", 0.2 * deep * w, 0.14 * deep * w, 0.16 * deep * w)
	turn(pose, "Head", (0.06 * deep + 0.03 * air) * w, 0.2 * deep * w, 0.24 * deep * w)
	turn(pose, "Jaw", -(0.34 + 0.1 * air) * deep * w, 0, 0)
	local _, u = beat(now, CFG.Nap)
	if u > 0.93 or u < 0.1 then -- what was that?
		local v = if u > 0.93 then u - 0.93 else u + 0.07
		turn(pose, "Head", 0, 0.6 * math.sign(math.sin(v * 110)) * math.min(1, math.abs(math.sin(v * 110)) * 2) * (1 - soft((v - 0.12) / 0.05)) * w, 0)
	end
	for lid, shut in who.shut do
		local cf = pose[lid]
		if cf then pose[lid] = cf:Lerp(shut, soft(deep * 1.5) * w) end
	end
end

function KoboldTasks.move(mode: string, pose: { [string]: CFrame }, now: number, w: number, who: Who)
	local move = Moves[mode]
	if move and w > 0.001 then move(pose, work(mode, now % 7200), w, who) end
end

-- How much those who have something in their hands look at it (1), and at the others (0): a glance down, a long look up.
function KoboldTasks.minds(mode: string, now: number): number
	local i, u = beat(now % 7200, if mode == "show" then 3.7 else 2.6)
	if mode == "show" then return if hash(i) < 0.4 then 0.2 * soft(u / 0.06) * (1 - soft((u - 0.5) / 0.06)) else 0 end
	if mode == "sneak" then return if hash(i) < 0.55 then 0.15 else 0.8 end -- is it still asleep?
	if mode == "tug" then return 0.35 end
	return 1
end

-- What it looks at, for those who have nothing in their hands.
function KoboldTasks.nod(mode: string): number
	if mode == "dig" or mode == "light" then return -0.3 end
	return if mode == "write" or mode == "copy" then 0.12 else 0
end

function KoboldTasks.hits(before: number, now: number): boolean
	local D = CFG.Dig
	local i, a = beat(work("dig", before % 7200), D.Every)
	local j, b = beat(work("dig", now % 7200), D.Every)
	return i == j and hash(i) >= 0.15 and (a < D.Strikes and b >= D.Strikes or a < D.Free and b >= D.Free)
end

return KoboldTasks

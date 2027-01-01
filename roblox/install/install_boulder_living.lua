-- Elysium: BoulderLiving installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[BoulderLivingInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.BoulderData', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the six boulder crabs' rows for CreatureData.Kinds, when they wake, and the numbers of how they look.
-- Dependencies: none.
-- Public: Kinds[kind], Order, Who[kind] = the crab's name in BoulderRig and BoulderClips, Life, Look, Hits.
--
-- A boulder crab sleeps on land for generations, and people build on it. One morning it stands up, walks to the sea and is gone. It hunts nobody and hardly notices anybody; but whoever stands under its foot, in the way of its claw or beside the bursting rock is hurt.
local BoulderData = {}

BoulderData.Life = {
	Dawn = 0.04, -- the chance, every dawn, that one of them has slept enough
	Menu = 6, -- seconds one from the F2 menu lies still before it wakes
	Same = 260, -- studs: the F2 menu wakes the one of its kind that sleeps this near, instead of making a second
	Heal = 60, -- seconds until whatever was done to it is mended
	Set = 2.6, -- seconds its feet take to find their first step
	Again = 60, -- seconds until a sleeper that was cleared away lies there again
}

BoulderData.Look = {
	Far = 1500, -- studs up to which it is drawn
	Close = 260, Way = 700, -- studs up to which it moves on every picture (NearHz of CreatureData.View), and at WayHz
	WayHz = 30, FarHz = 12, SleepHz = 2,
	Mix = { waking = 0, idle = 0.7, walking = 0.9 }, -- seconds from one movement into the next
	Upright = 2, -- seconds until it leans as the ground does
	Low = { Forest = -1.5, Moor = 0.6, Meadow = 0.6 }, -- studs it carries itself lower on the road (or higher), so that its legs reach the ground in a hollow and are not cramped on a hump
	Claws = { -- the lowest point of each claw as it hangs, from the models (tools/boulder/claws.py): it rests on that
		Meadow = { L = Vector3.new(-37.7, 4.7, -61), R = Vector3.new(24.2, 8.6, -58.6) }, Shore = { L = Vector3.new(-27.4, 10.3, -73.3), R = Vector3.new(27, 12.1, -67.1) },
		Moor = { L = Vector3.new(1.9, 2.7, -38.1), R = Vector3.new(16.9, 31.1, -42.2) }, Forest = { L = Vector3.new(-6.4, -1.7, -45.3), R = Vector3.new(12, 0, -46.5) },
		Basalt = { L = Vector3.new(-32.3, 12.7, -65.2), R = Vector3.new(19.7, 18.2, -53.4) }, Young = { L = Vector3.new(-10.5, -0.8, -21.3), R = Vector3.new(3, 3.7, -19.7) },
	},
	Free = { Forest = 0.45 }, -- its legs are stretched as it stands: it sways less, so that no foot slides
	Loose = { Vector3.new(42, 5, -8), Vector3.new(41, 7, 16), Vector3.new(36, 8, -28) }, -- where stones fall off the shell, studs from its middle, for the loaded side
	Dust = 420, -- studs up to which its steps raise dust
	Fire = Color3.fromRGB(255, 176, 88), -- lamps in the windows, the beacon
	Under = 6, -- seconds before the end of its road in which the water closes over it
}

-- What touches whoever stands in its way (BoulderHits). damage and poise; most: how often one person is hurt by it while one crab wakes and walks; rest: seconds between two of them
BoulderData.Hits = {
	Foot = { damage = 38, poise = 60, most = math.huge, rest = 0.5 },
	Claw = { damage = 34, poise = 60, most = 3, rest = 0.8 },
	Slab = { damage = 24, poise = 45, most = 2, rest = 1.2 }, -- a great piece of the bursting rock
	Rubble = { damage = 8, poise = 10, most = 2, rest = 1.2 },
	Scale = { Young = 0.35 }, -- the small one
	Low = 1.9, High = 1.2, Body = 1.1, -- the body a blow has to reach, as HITBOX-RULES has it (HitboxData.Body + Margin): studs under and over the middle, and half as wide
	Near = 1.6, -- of its width: people farther off are not looked at
	Ray = 16, -- studs over and under the road the ground is looked for
	Step = 1 / 30, Missed = 0.5, -- after a held-up server beat it looks at the missed time in such steps, at most so many seconds back
	Each = 0.4, Down = 0.7, -- of the shuffle before it sets out: the share one foot takes (as in BoulderFeet), and from where on that foot comes down
}

type Row = { [string]: any }
local function row(name: string, desc: string, middle: number, radius: number, wide: number): Row
	return {
		name = name, desc = desc, mind = "Boulder", body = "",
		health = 9000, speed = 0, stroll = 0, notice = 0, giveUp = 0,
		root = Vector3.new(12, 6, 12), float = 4, height = 0, rooted = true, remains = 20, fades = 8, room = wide + 20, wide = wide,
		bodies = { { from = Vector3.new(0, middle, -4), to = Vector3.new(0, middle, 4), radius = radius } }, -- its stone, over the heads of the people
		attacks = {}, own = {},
	}
end

BoulderData.Kinds = {
	BoulderMeadow = row("Meadow Boulder Crab", "A mossy boulder with a cottage on it. It has been there since your grandparents were small. One morning it is gone.", 34, 26, 80),
	BoulderShore = row("Cliff Boulder Crab", "A piece of sea cliff with a beacon on top. Of all six it goes the fastest, and sideways.", 36, 26, 96),
	BoulderMoor = row("Moor Boulder Crab", "A standing stone nobody ever set up. It leans on its one great claw when it walks.", 40, 20, 66),
	BoulderForest = row("Forest Boulder Crab", "A knoll with six trees and a hut. The trees sway when it shuffles off.", 32, 26, 70),
	BoulderBasalt = row("Basalt Boulder Crab", "Black columns with a tower grown into them, on the longest legs of all.", 42, 22, 84),
	BoulderYoung = row("Young Boulder Crab", "It has only begun to collect: stones, ore, a jar, a cart wheel. It hides behind its claw, and thinks you cannot see it.", 13, 8, 28),
} :: { [string]: any }

BoulderData.Order = { "BoulderMeadow", "BoulderShore", "BoulderMoor", "BoulderForest", "BoulderBasalt", "BoulderYoung" }
BoulderData.Who = {} :: { [string]: string }
for _, kind in BoulderData.Order do
	BoulderData.Kinds[kind].body = kind
	BoulderData.Who[kind] = string.sub(kind, 8)
end

return BoulderData
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.BoulderDust', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the earth a boulder crab throws up: where its claws break the ground, where its feet come down; the small stones that fall off its shell.
-- Dependencies: ObjectPool, QualityService, StrikeData (the dust picture), ElysiumTheme.
-- Public: ground(at) -> height?, colour? (of the world itself, never of who walks on it); puff(at, strength, colour?); shed(at, strength, size): stones and dust fall from there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local STRIKE = require(ReplicatedStorage:WaitForChild("StrikeData")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	Puffs = { [0] = 4, 7, 11, 16 }, -- for strength 1, per quality level
	Seconds = { 1.1, 2.2 }, Speed = { 5, 15 }, Size = { 4, 13 }, Alpha = 0.45, Pale = 0.35,
	Wide = 7, Spare = 12, Most = 20, -- studs across; emitters kept; puffs at once
	Shed = { Stones = { [0] = 3, 6, 11, 16 }, Dust = { [0] = 0, 2, 4, 6 }, Seconds = 1.7, Pull = 45, Size = { 0.9, 2 }, Most = 9, Spare = 4 }, -- per quality level; studs a second faster every second; studs; at once
	Up = 40, Down = 70, -- studs above and below a spot in which its ground is looked for
}

local pool = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency, part.Size = "BoulderDust", true, 1, Vector3.new(CFG.Wide, 0.4, CFG.Wide)
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	local dust = Instance.new("ParticleEmitter")
	dust.Name, dust.Enabled, dust.Texture = "Dust", false, "rbxassetid://" .. STRIKE.Assets.Dust
	dust.Shape, dust.ShapeStyle, dust.ShapeInOut = Enum.ParticleEmitterShape.Cylinder, Enum.ParticleEmitterShapeStyle.Surface, Enum.ParticleEmitterShapeInOut.Outward
	dust.Speed, dust.Drag, dust.Lifetime = NumberRange.new(CFG.Speed[1], CFG.Speed[2]), 2.4, NumberRange.new(CFG.Seconds[1], CFG.Seconds[2])
	dust.SpreadAngle, dust.Rotation, dust.RotSpeed = Vector2.new(25, 25), NumberRange.new(0, 360), NumberRange.new(-25, 25)
	dust.Acceleration, dust.LightInfluence = Vector3.new(0, 2, 0), 1
	dust.Parent = part
	return part
end, CFG.Spare)

-- stones, and the dust that hangs after them
local sheds = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency, part.Size = "BoulderShed", true, 1, Vector3.new(14, 1, 14)
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	local S = CFG.Shed
	for _, name in { "Stones", "Dust" } do
		local stones = name == "Stones"
		local fall = Instance.new("ParticleEmitter")
		fall.Name, fall.Enabled, fall.Texture, fall.LightInfluence = name, false, "rbxassetid://" .. STRIKE.Assets.Dust, 1
		fall.Shape, fall.Rotation = Enum.ParticleEmitterShape.Box, NumberRange.new(0, 360)
		fall.EmissionDirection, fall.SpreadAngle = Enum.NormalId.Bottom, Vector2.new(30, 30)
		fall.Speed, fall.Lifetime = NumberRange.new(1, 6), NumberRange.new(S.Seconds * 0.6, S.Seconds)
		fall.Acceleration = Vector3.new(0, if stones then -S.Pull else -6, 0)
		fall.Parent = part
	end
	return part
end, CFG.Shed.Spare)

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Include
local seen: Instance? = nil
local others = RaycastParams.new()
others.FilterType = Enum.RaycastFilterType.Exclude

local BoulderDust = {}
local flying, falling = 0, 0

function BoulderDust.ground(at: Vector3): (number?, Color3?)
	local map = workspace:FindFirstChild("ElysiumMap")
	local land = map and map:FindFirstChild("Ground")
	local params = rays
	if land then
		if seen ~= land then seen, rays.FilterDescendantsInstances = land, { land, workspace.Terrain } end
	else -- a test place without the map
		local skip: { Instance } = {}
		local creatures = workspace:FindFirstChild("Creatures")
		if creatures then table.insert(skip, creatures) end
		for _, player in Players:GetPlayers() do
			if player.Character then table.insert(skip, player.Character) end
		end
		others.FilterDescendantsInstances = skip
		params = others
	end
	local hit = workspace:Raycast(at + Vector3.new(0, CFG.Up, 0), Vector3.new(0, -CFG.Up - CFG.Down, 0), params)
	if not hit then return nil, nil end
	return hit.Position.Y, hit.Instance and hit.Instance:IsA("BasePart") and hit.Instance.Color or nil
end

function BoulderDust.puff(at: Vector3, strength: number, colour: Color3?)
	if flying >= CFG.Most then return end
	flying += 1
	local part = pool:take() :: Part
	part.Size = Vector3.new(CFG.Wide * strength, 0.4, CFG.Wide * strength)
	part.CFrame = CFrame.new(at + Vector3.new(0, 0.6, 0))
	local dust = part:FindFirstChild("Dust") :: ParticleEmitter
	dust.Size = NumberSequence.new(CFG.Size[1] * strength, CFG.Size[2] * strength)
	dust.Transparency = NumberSequence.new(1 - CFG.Alpha * math.min(strength, 1.4), 1)
	dust.Color = ColorSequence.new((colour or Theme.Color.Ink):Lerp(Theme.Color.Fog, CFG.Pale))
	part.Parent = workspace
	dust:Emit(math.round((CFG.Puffs[QualityService.GetLevel()] or CFG.Puffs[3]) * strength))
	task.delay(CFG.Seconds[2] + 0.1, function()
		flying -= 1
		pool:give(part)
	end)
end

function BoulderDust.shed(at: Vector3, strength: number, size: number)
	local S = CFG.Shed
	if falling >= S.Most then return end
	falling += 1
	local part, level = sheds:take() :: Part, QualityService.GetLevel()
	part.CFrame, part.Size = CFrame.new(at), Vector3.new(14, 1, 14) * size
	local stones, dust = part:FindFirstChild("Stones") :: ParticleEmitter, part:FindFirstChild("Dust") :: ParticleEmitter
	stones.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, S.Size[2] * size, (S.Size[2] - S.Size[1]) * size), NumberSequenceKeypoint.new(1, S.Size[1] * size) })
	stones.Transparency, stones.Color = NumberSequence.new(0), ColorSequence.new(Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.3))
	dust.Size, dust.Transparency = NumberSequence.new(2 * size, 7 * size), NumberSequence.new(0.7, 1)
	dust.Color = ColorSequence.new(Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.6))
	part.Parent = workspace
	stones:Emit(math.round((S.Stones[level] or S.Stones[3]) * strength))
	dust:Emit(math.round((S.Dust[level] or S.Dust[3]) * strength))
	task.delay(S.Seconds + 0.1, function()
		falling -= 1
		sheds:give(part)
	end)
end

return BoulderDust
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.BoulderLiving', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what keeps a boulder crab alive on top of its clips: its weight goes over from side to side, the shell sinking and rolling onto the loaded legs; it breathes, puts a claw down, feels for the ground with a foot, every footfall goes through its shell, feelers, eyes, mouth and trees follow late and never together.
-- Dependencies: none (maths only). All of it follows from the time and the way it has gone, so every player sees the same.
-- Public: new(parts, info, seed, free?) -> Living (free: 1, or less for legs that are stretched as they stand); body(living, t, gone) -> CFrame laid on its body bone (gone: studs on its way, nil while it stands); foot(living, t, out) fills in leg, high, by: the foot that is off the ground (standing);
--   claw(living, t, side, out) fills in by (studs off the clip), press (0 to 1: on the ground), key (which hold); landed(living, from, to) -> what came down between two moments: { kind, side or leg, strength };
--   dress(living, pose, t, gone, w): the small parts. t: seconds in this mode; w: 0 to 1, how much of it.
local BoulderLiving = {}

local CFG = {
	Leg = 73, -- studs, a leg stretched out, of the crab these numbers are made for; the others by their size
	Stand = { Side = 4.6, Ahead = 2.2, Down = 2.6, Roll = 0.115, Pitch = 0.034, Yaw = 0.03, Every = { 5.6, 7.9 }, Over = 3.1, Late = 0.45, Rock = 0.22 }, -- studs and radians its weight goes over; about how often (sideways, ahead); seconds it takes; seconds the sinking comes after the going over; how far it gives once more when the weight is there
	Breath = { Long = 6.2, Up = 0.5, Pitch = 0.009 },
	Foot = { Every = 9.7, From = 2.2, To = 7, Lean = 2.2, Before = 0.9, High = 6, Feel = { 2, 4.5 } }, -- now and then one foot is lifted, studs high: when within that time; studs the body goes off it, seconds before; studs off its spot it feels for the ground
	Hand = { Every = 11.3, Over = 2.4, Down = 0.58, By = { 3.5, 3, 4 }, Lean = 0.016 }, -- its claws: seconds in one place, and on the way to it; how often that is the ground; studs about in the air; radians the body leans on it
	Fall = { Down = 1.1, Tilt = 0.02, Time = 0.17 }, -- what one footfall does: studs, radians, seconds until it is deepest
	Walk = { Side = 1.8, Yaw = 0.012, Pitch = 0.008 },
	Trees = { Late = 0.75, More = 2.2, Wind = 0.018 }, -- seconds they come after the shell, and how much farther they swing
	Feel = { Sway = 0.2, Late = 0.32, More = 1.5, Flick = 0.34, Every = 4.7 },
	Eyes = { Yaw = 0.34, Nod = 0.14, Every = 2.6, Over = 0.3 },
	Mouth = { Chew = 0.13, Fast = 6.4 },
	Claws = { Turn = 0.07, Open = 0.3, Every = 3.7 },
}

type Leg = { name: string, side: number, ahead: number, at: number }
export type Living = { seed: number, size: number, info: any, legs: { Leg }, trees: { string }, free: number }

local function hash(x: number): number
	local v = math.sin(x * 127.1 + 311.7) * 43758.5453
	return v - math.floor(v)
end

local function soft(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (u * (u * 6 - 15) + 10)
end

-- Wanders between -1 and 1.
local function drift(t: number, seed: number): number
	local i = math.floor(t)
	local a, b = hash(i + seed * 17.3), hash(i + 1 + seed * 17.3)
	return (a + (b - a) * soft(t - i)) * 2 - 1
end

-- Goes somewhere, stays there, goes somewhere else: about `every` seconds apart, never evenly.
-- Also says when it was there, and where it came from.
local function stays(t: number, seed: number, every: number, over: number): (number, number, number)
	local i = math.floor(t / every)
	local begins = (i + 0.45 * hash(i * 3.7 + seed)) * every
	if t < begins then i -= 1 begins = (i + 0.45 * hash(i * 3.7 + seed)) * every end
	local function place(k: number): number -- mostly over to the other side
		return (if k % 2 == 0 then 1 else -1) * (0.55 + 0.45 * hash(k * 9.1 + seed)) * (if hash(k * 5.3 + seed) < 0.18 then -0.4 else 1)
	end
	local a, b = place(i - 1), place(i)
	return a + (b - a) * soft((t - begins) / over), begins + over, b - a
end

-- A short beat now and then: 0 for the most part, one sweep up and down when it comes.
local function beat(t: number, seed: number, every: number, long: number): number
	local i = math.floor(t / every)
	local u = (t - (i + hash(i * 2.9 + seed) * (1 - long / every)) * every) / long
	return if u <= 0 or u >= 1 then 0 else math.sin(math.pi * u) ^ 2
end

function BoulderLiving.new(parts: { [string]: { parent: string?, pivot: Vector3 } }, info: any, seed: number, free: number?): Living
	local legs, trees, long = {}, {}, 0
	for name, at in info.feet do
		local hip, knee, ankle = parts[name .. "_1"].pivot, parts[name .. "_2"].pivot, parts[name .. "_3"].pivot
		long += ((knee - hip).Magnitude + (ankle - knee).Magnitude) * 1.3 -- and the last piece, about
		table.insert(legs, { name = name, side = math.sign(hip.X), ahead = -hip.Z / 16, at = at })
	end
	table.sort(legs, function(a, b) return a.name < b.name end)
	for name in parts do if string.sub(name, 1, 4) == "Tree" then table.insert(trees, name) end end
	table.sort(trees)
	return { seed = seed % 89, size = long / math.max(1, #legs) / CFG.Leg, info = info, legs = legs, trees = trees, free = free or 1 }
end

-- Which foot is lifted, from when to when, and how far the body has gone off it.
local function lifted(living: Living, t: number): (Leg, number, number, number, number)
	local F = CFG.Foot
	local i = math.floor(t / F.Every)
	local from, to = F.From + hash(i + living.seed) * 0.8, F.To + hash(i * 7 + living.seed) * 1.4
	local leg = living.legs[1 + math.floor(hash(i * 13.7 + living.seed) * #living.legs)]
	local u = t - i * F.Every
	return leg, i * F.Every + from, i * F.Every + to, soft((u - from + F.Before) / 1.3) * (1 - soft((u - to + 0.3) / 1.2)), i
end

-- share of the time, share of the height, which of its two spots it is at, how far
local FEELS = { { 0, 0, 1, 0 }, { 0.2, 1, 1, 0.5 }, { 0.38, 0.07, 1, 1 }, { 0.44, 0.07, 1, 1 }, { 0.55, 0.42, 1, 0.6 }, { 0.68, 0.07, 2, 1 }, { 0.75, 0.07, 2, 1 }, { 0.87, 0.4, 2, 0.25 }, { 1, 0, 2, 0 } }

-- It lifts a foot, touches the ground here and there with the tip, and puts it down where it stood.
function BoulderLiving.foot(living: Living, t: number, out: any)
	local F, s = CFG.Foot, living.size
	local leg, from, to, _, i = lifted(living, t)
	out.leg, out.high, out.by = leg.name, 0, Vector3.zero
	local u = (t - from) / (to - from)
	if u <= 0 or u >= 1 then return end
	local function off(key: { number }): Vector3
		local way = hash(i * 3.3 + key[3] * 7.7 + living.seed) * 2 * math.pi
		return Vector3.new(math.cos(way), 0, math.sin(way)) * (F.Feel[1] + (F.Feel[2] - F.Feel[1]) * hash(i + key[3] * 2.1)) * key[4] * s
	end
	for k = 2, #FEELS do
		local a, b = FEELS[k - 1], FEELS[k]
		if u > b[1] then continue end
		local e = (u - a[1]) / (b[1] - a[1])
		e = e * e * (3 - 2 * e)
		out.high, out.by = (a[2] + (b[2] - a[2]) * e) * F.High * s, off(a):Lerp(off(b), e)
		return
	end
end

-- Where a claw is in its hold number k: on the ground, or somewhere in the air.
local function hold(living: Living, k: number, own: number): (Vector3, number)
	local B, s = CFG.Hand.By, living.size
	if hash(k * 4.3 + own) < CFG.Hand.Down then return Vector3.new(hash(k + own) * 2 - 1, 0, hash(k * 2.2 + own) * 2 - 1) * 2 * s, 1 end
	return Vector3.new((hash(k + own) * 2 - 1) * B[1], hash(k * 1.7 + own) * B[2], (hash(k * 2.2 + own) * 2 - 1) * B[3]) * s, 0
end

-- which hold it is in, since when, and from when on it is there
local function holds(living: Living, t: number, side: string): (number, number, number, number)
	local H = CFG.Hand
	local own = living.seed + (if side == "L" then 3 else 57)
	local late = t + (if side == "L" then 0 else H.Every * 0.47) -- never both at once
	local k = math.floor(late / H.Every)
	local begins = (k + 0.4 * hash(k * 6.1 + own)) * H.Every
	if late < begins then k -= 1 begins = (k + 0.4 * hash(k * 6.1 + own)) * H.Every end
	return k, late - begins, begins - late + t + H.Over, own
end

function BoulderLiving.claw(living: Living, t: number, side: string, out: any)
	local k, since, _, own = holds(living, t, side)
	local a, was = hold(living, k - 1, own)
	local b, now = hold(living, k, own)
	local u = math.clamp(since / CFG.Hand.Over, 0, 1)
	local e = soft(u)
	out.by = a:Lerp(b, e) + Vector3.new(0, math.sin(math.pi * u) ^ 2 * 2.5 * living.size, 0)
	out.press = if since > CFG.Hand.Over then now elseif now == 1 and was == 1 then 1 - soft(u * 2.6) * (1 - soft(u * 2.6 - 1.6)) elseif now == 1 then soft(u ^ 1.5) else was * (1 - soft(u * 1.8))
	out.key = if now == 1 and (was == 0 or u > 0.5) then k else k - 1
end

-- What came down after one moment and up to another; for what falls off the shell, and the dust.
function BoulderLiving.landed(living: Living, before: number, t: number): { any }
	local out = {}
	local S = CFG.Stand
	local _, there, way = stays(t, living.seed, S.Every[1], S.Over)
	local at = there - S.Over * 0.22 + S.Late -- the weight arrives
	if at > before and at <= t and math.abs(way) > 0.5 then table.insert(out, { kind = "weight", side = math.sign(way), strength = math.min(1, math.abs(way) / 1.6) }) end
	local leg, _, to = lifted(living, t)
	if to > before and to <= t then table.insert(out, { kind = "foot", leg = leg.name, side = leg.side, strength = 0.5 }) end
	for _, side in { "L", "R" } do
		local k, _, down, own = holds(living, t, side)
		local _, now = hold(living, k, own)
		if now == 1 and down > before and down <= t then table.insert(out, { kind = "claw", arm = side, side = if side == "L" then -1 else 1, strength = 0.6 }) end
	end
	return out
end

local HAND: any = {} -- used again and again

-- sideways, up, back (studs); nose up, turned, rolled (radians)
local function sways(living: Living, t: number, gone: number?): (number, number, number, number, number, number)
	local s, seed = living.size, living.seed
	if not gone then
		local S, B = CFG.Stand, CFG.Breath
		local side = stays(t, seed, S.Every[1], S.Over)
		local sunk, there, way = stays(t - S.Late, seed, S.Every[1], S.Over)
		local ahead = stays(t, seed + 31, S.Every[2], S.Over * 1.2)
		local past = math.max(t - S.Late - there + S.Over * 0.25, 0)
		sunk += way * 0.5 * S.Rock * math.sin(past * 3.4) * math.exp(-past * 1.5) -- it gives once more, and comes back
		local air = math.sin(2 * math.pi * (t / B.Long + 0.13 * math.sin(t * 0.37 + seed)))
		local leg, _, _, off = lifted(living, t)
		local lean = 0
		for _, arm in { "L", "R" } do
			local hand = HAND
			BoulderLiving.claw(living, t, arm, hand)
			lean += hand.press
		end
		local x = (side * S.Side * living.free - leg.side * off * CFG.Foot.Lean) * s
		return x, (air * B.Up - S.Down * math.abs(sunk)) * s, (-(ahead * living.free + lean * 0.4) * S.Ahead + leg.ahead * off * 0.5) * s,
			-ahead * S.Pitch + air * B.Pitch - lean * CFG.Hand.Lean, drift(t * 0.21, seed + 5) * S.Yaw, -sunk * S.Roll * living.free - leg.side * off * 0.012
	end
	local F, W, info = CFG.Fall, CFG.Walk, living.info
	local round = info.stride / info.speed -- seconds from one fall of a foot to the next of the same foot
	local time = math.min(F.Time, round * 0.09)
	local down, roll, pitch = 0, 0, 0
	for _, leg in living.legs do
		local age = ((leg.at + gone / info.stride - info.swing) % 1) * round / time
		local hit = age * math.exp(1 - age)
		down += hit
		roll -= hit * leg.side
		pitch -= hit * leg.ahead
	end
	local soften = math.min(1, round / 1.5) -- who trips along does not stamp
	return drift(t * 0.4, seed) * W.Side * s, -down * F.Down * s * soften, 0,
		pitch * F.Tilt * soften + drift(t * 0.31, seed + 9) * W.Pitch, drift(t * 0.27, seed + 5) * W.Yaw, roll * F.Tilt * soften
end

function BoulderLiving.body(living: Living, t: number, gone: number?, w: number): CFrame
	local x, y, z, pitch, yaw, roll = sways(living, t, gone)
	return CFrame.new(x * w, y * w, z * w) * CFrame.Angles(pitch * w, yaw * w, roll * w)
end

local function turn(pose: { [string]: CFrame }, name: string, x: number, y: number, z: number)
	local cf = pose[name]
	if cf then pose[name] = CFrame.Angles(x, y, z) * cf.Rotation + cf.Position end
end

function BoulderLiving.dress(living: Living, pose: { [string]: CFrame }, t: number, gone: number?, w: number)
	local seed = living.seed
	-- trees and feelers come after the shell
	local T = CFG.Trees
	local _, _, _, pitch, _, roll = sways(living, t, gone)
	local past = math.max(t - T.Late, 0)
	local _, _, _, wasPitch, _, wasRoll = sways(living, past, gone and gone - (t - past) * living.info.speed)
	local nod, lean = (wasPitch - pitch) * T.More, (wasRoll - roll) * T.More
	for i, name in living.trees do
		turn(pose, name, (nod + drift(t * 0.5, seed + i * 3) * T.Wind) * w, 0, (lean + drift(t * 0.43, seed + i * 5) * T.Wind) * w)
	end
	local F, E, M, C = CFG.Feel, CFG.Eyes, CFG.Mouth, CFG.Claws
	for i, side in { "L", "R" } do
		local own = seed + i * 41
		local way = if i == 1 then 1 else -1
		local function feeler(at: number): (number, number)
			return drift(at * 0.62, own) * F.Sway + beat(at, own, F.Every, 0.7) * F.Flick, drift(at * 0.5, own + 7) * F.Sway
		end
		local a, b = feeler(t)
		turn(pose, "FeelA" .. side, (a + nod) * w, b * w, lean * w)
		a, b = feeler(t - F.Late)
		turn(pose, "FeelB" .. side, (a + nod) * F.More * w, b * F.More * w, 0)
		turn(pose, "Eye" .. side, stays(t, own + 3, E.Every * 1.3, E.Over) * E.Nod * w, stays(t, own, E.Every, E.Over) * E.Yaw * w, 0)
		local chews = soft(drift(t * 0.24, seed + 77) * 1.6 + 0.3)
		turn(pose, "Mouth" .. side, 0, way * chews * M.Chew * (0.5 + 0.5 * math.sin(t * M.Fast + i * 2.2 + math.sin(t * 1.7))) * w, 0)
		if not gone then
			turn(pose, "Claw" .. side, 0, drift(t * 0.3, own + 13) * C.Turn * w, 0)
			turn(pose, "Fing" .. side, 0, way * (beat(t, own + 19, C.Every, 1.1) + 0.35 * beat(t, own + 23, C.Every * 0.63, 0.5)) * C.Open * w, 0)
		end
	end
end

return BoulderLiving
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.BoulderFeet', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.BoulderPoses', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a boulder crab looks at a moment on this client: a boulder, the crab breaking out of it, standing, on its way to the sea with every foot on the ground that is there.
-- Dependencies: BoulderData, BoulderRig, BoulderClips, BoulderFeet, BoulderLiving, BoulderWay, BoulderDust, CreatureClips, CreatureData, QualityService. CreaturePoses.Boulder<Name> are made here.
-- Public: of(kind) -> { Parts, new, wait, update } as CreaturePoses describes them; wait(body, dist, ahead) -> seconds between two pictures now, or nil: none (CreatureClient asks, boulder/patches.py).
--
-- The model carries Mode (roam or asleep, waking, idle, walking), At, and Site, if it lies at one of BoulderSites. All else follows from the time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("BoulderData")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("BoulderRig")) :: any
local BOOKS = require(ReplicatedStorage:WaitForChild("BoulderClips")) :: any
local FEET = require(ReplicatedStorage:WaitForChild("BoulderFeet")) :: any
local LIVING = require(ReplicatedStorage:WaitForChild("BoulderLiving")) :: any
local WAY = require(ReplicatedStorage:WaitForChild("BoulderWay")) :: any
local DUST = require(ReplicatedStorage:WaitForChild("BoulderDust")) :: any
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any
local VIEW = (require(ReplicatedStorage:WaitForChild("CreatureData")) :: any).View
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local LOOK, LIFE = DATA.Look, DATA.Life
-- what shows close by, asleep and awake, and far off, where all of it is one mesh
local ASLEEP = { Main = true, Top = true, Trees = true, Glow = true }
local AWAKE = { Main = true, Top = true, Trees = true, Glow = true, Limbs = true }
local WHOLE = { Main = true }

local BoulderPoses = {}

local function ground(at: Vector3): number?
	return (DUST.ground(at))
end

function BoulderPoses.of(kind: string): any
	local who = DATA.Who[kind]
	local rig, info = RIG[who], BOOKS.Info[who]
	local frames = info.frames
	local Looks = { Parts = rig.Body }

	function Looks.new(seed: number): any
		return { pose = {}, mix = CLIPS.mix(), feet = FEET.new(rig.Body, rig.Feet, info, LOOK.Claws[who]), raised = {}, hands = { L = {}, R = {} }, living = LIVING.new(rig.Body, info, #kind * 7 + string.byte(kind, 8), LOOK.Free[who]), mode = "", idle = 0, seed = seed }
	end

	function Looks.wait(body: any, dist: number, ahead: number): number?
		local own, mode = body.own, body.model:GetAttribute("Mode")
		own.dist = dist
		if dist > LOOK.Far then return nil end
		if mode == "roam" or mode == "asleep" then return 1 / LOOK.SleepHz end
		if ahead < -body.wide then return 1 / LOOK.SleepHz end -- behind the camera
		return 1 / (if dist < LOOK.Close then VIEW.NearHz[QualityService.GetLevel()] or 240 elseif dist < LOOK.Way then LOOK.WayHz else LOOK.FarHz)
	end

	local function raise(body: any, at: Vector3, strength: number)
		if (body.own.dist or 0) > LOOK.Dust then return end
		local y, colour = DUST.ground(at)
		DUST.puff(Vector3.new(at.X, y or at.Y, at.Z), strength, colour)
	end

	-- Standing, its foot and its claws at a moment; w: how much of it.
	local function hands(state: any, t: number, w: number)
		local feet, living = state.feet, state.living
		LIVING.foot(living, t, state.raised)
		state.raised.high *= w
		state.raised.by *= w
		for side, hand in state.hands do
			LIVING.claw(living, t, side, hand)
			hand.by *= w
			hand.press *= w
		end
		feet.raised, feet.claws = state.raised, state.hands
	end

	-- The weight comes down: what lies loose on the shell falls off it on that side, and the ground gives dust.
	local function falls(body: any, pose: { [string]: CFrame }, origin: CFrame, before: number, t: number)
		if (body.own.dist or 0) > LOOK.Dust then return end
		local state = body.state
		for _, event in LIVING.landed(state.living, before, t) do
			local legs = if event.kind == "weight" then info.feet else { [event.leg or ""] = true }
			if event.kind == "claw" then
				for _, arm in state.feet.arms do if arm.side == event.arm and arm.lies then raise(body, arm.lies, 0.8 * state.living.size) end end
			else
				for _, leg in state.feet.legs do
					if legs[leg.name] and leg.lies and leg.rest.X * event.side > 0 then raise(body, leg.lies, 0.7 * event.strength * state.living.size) end
				end
			end
			local shell = origin * CFrame.new(rig.Body.Body.pivot) * (pose.Body or CFrame.identity)
			for i, at in LOOK.Loose do
				if event.kind == "weight" or i == 1 then DUST.shed(shell * (Vector3.new(at.X * event.side, at.Y, at.Z) * state.living.size), event.strength, state.living.size) end
			end
		end
	end

	function Looks.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame, any, number?, number?)
		local own, state, model = body.own, body.state, body.model
		local pose, feet = state.pose, state.feet
		local mode = model:GetAttribute("Mode")
		local site = model:GetAttribute("Site")
		if not own.lay or mode == "roam" or mode == "asleep" then own.lay = body.root.CFrame * CFrame.new(0, -body.lift, 0) end
		if not own.way or own.site ~= site then own.site, own.way = site, (site and WAY.of(site)) or WAY.ahead(who, own.lay) end
		local way, origin, fade = own.way, own.lay, nil
		if site and mode ~= "roam" then origin = way:lies() end -- not where the network last moved it
		if mode == "roam" then mode = "asleep" end

		if mode ~= state.mode then
			if mode == "asleep" or mode == "waking" then FEET.drop(feet) state.stood = nil end
			CLIPS.start(state.mix, math.max(LOOK.Mix[mode] or 0, 0.001))
			-- whoever comes late does not see what has long passed
			state.dust, state.mode = since, mode
		end

		local near = (own.dist or 0) < LOOK.Way -- farther off nobody sees it breathe
		feet.live, feet.raised, feet.claws = nil, nil, nil
		if mode == "asleep" then
			if not own.still then
				own.still = {}
				BOOKS.of(who).body:sample("Asleep", 0, own.still)
			end
			for name, cf in own.still do pose[name] = cf end
			CLIPS.apply(state.mix, pose, 1)
		elseif mode == "waking" then
			BOOKS.of(who).body:sample("Wake", math.min(since * 60, frames.Wake), pose)
			CLIPS.apply(state.mix, pose, 1)
			for _, event in info.dust do
				if event[1] > state.dust and event[1] <= since then raise(body, origin * event[2], event[3]) end
			end
			state.dust = since
		elseif mode == "idle" then
			BOOKS.of(who).body:sample("Idle", (since * 60) % frames.Idle, pose)
			CLIPS.apply(state.mix, pose, dt)
			local u = math.clamp(since / LOOK.Upright, 0, 1)
			u = u * u * (3 - 2 * u)
			origin = origin:Lerp(way:at(0), u)
			if near then
				feet.live = LIVING.body(state.living, since, nil, u)
				hands(state, since, u)
				LIVING.dress(state.living, pose, since, nil, u)
				if state.stood then falls(body, pose, origin, math.max(state.stood, since - 0.2), since) end
				state.stood = since
			end
			FEET.stand(feet, pose, origin, u, ground)
		else
			local gone = way:gone(since - LIFE.Set)
			origin = way:at(gone) * CFrame.new(0, -(LOOK.Low[who] or 0) * math.clamp(since / LIFE.Set, 0, 1), 0)
			BOOKS.of(who).body:sample("Walk", gone / (info.stride * info.turns) % 1 * frames.Walk, pose)
			CLIPS.apply(state.mix, pose, dt)
			local on = since - LIFE.Set
			if near then -- it comes out of its standing, into its stride
				local w = math.clamp(since / LIFE.Set, 0, 1)
				w = w * w * (3 - 2 * w)
				feet.live = LIVING.body(state.living, since, math.max(gone, 0), w)
				if state.stood and w < 1 then
					hands(state, state.stood + since, 1 - w)
					feet.live = LIVING.body(state.living, state.stood + since, nil, 1 - w) * feet.live
					LIVING.dress(state.living, pose, state.stood + since, nil, 1 - w)
				end
				LIVING.dress(state.living, pose, since, math.max(gone, 0), w)
			end
			if on < 0 then
				FEET.shuffle(feet, pose, origin, way, since / LIFE.Set, ground)
			else
				for _, at in FEET.walk(feet, pose, origin, way, gone, ground) do
					if gone < way.sea then raise(body, at, if who == "Young" then 0.5 else 1.1) end
				end
			end
			local left = way:seconds() + LIFE.Set - since
			fade = math.clamp(1 - left / LOOK.Under, 0, 1)
		end
		own.origin, own.mode, own.since = origin, mode, since

		local main = body.meshes.shapes.Main
		local shapes = if main and main.detail ~= "Near" then WHOLE elseif mode == "asleep" then ASLEEP else AWAKE
		return pose, origin, shapes, nil, if body.hum.Health > 0 then fade else nil
	end

	return Looks
end

return BoulderPoses
]=] })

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
			if not at and h[3] then continue end -- a line only some files have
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
local backup = ServerStorage:FindFirstChild("BoulderLivingInstallBackup") or Instance.new("Folder")
backup.Name = "BoulderLivingInstallBackup"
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
local rv = ServerStorage:FindFirstChild("BoulderLivingInstallReport") or Instance.new("StringValue")
rv.Name = "BoulderLivingInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[BoulderLivingInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


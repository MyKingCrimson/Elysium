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

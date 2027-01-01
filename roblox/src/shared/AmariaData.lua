--!strict
-- Purpose: the rows of Amaria's corrupted people for CreatureData.Kinds: five wishes, each in four stages, from somebody still human to what she made of them.
-- Dependencies: AmariaRestMotion (when the shadow of "to rest" stands and when it lies).
-- Public: Kinds[kind], Order, Who[kind] = the name in AmariaRig, AmariaClips and AmariaReach, Hidden, Strands, Ring, Near, Mist, Two, Rest[kind] = its stage.
--
-- To be known (coats within coats), to be seen (pulled at by every look), to have her back (carries whom they lost), to be held (does not let go), to rest (the shadow is the monster, the person lies in the shadow's place).
-- Every one strikes one blow with a long warning, and stays in it for a moment: that is the players' chance.
local MOTION = require(game:GetService("ReplicatedStorage"):WaitForChild("AmariaRestMotion")) :: any
local AmariaData = {}

type Stage = {
	health: number, speed: number, walk: number, damage: number, poise: number, reach: { number }, rest: { number }, root: Vector3, turn: number,
	radius: number, above: number, wide: number, remains: number, people: { string }, kind: string?, back: number?, alert: number?,
}

local FOUR, SIX = { "f1", "m1", "f2", "m2" }, { "f1", "m1", "f2", "m2", "f3", "m3" }
local PAIR = { "f2", "m3" }
local NUMBER = { "I", "II", "III", "IV" }
local V = Vector3.new

local WISHES: { { id: string, name: string, desc: { string }, stages: { Stage } } } = {
	{
		id = "Known", name = "To be known",
		desc = {
			"Somebody who wishes to be understood to the bottom. Still buttoned up.",
			"The coat stands open a little, and there is only dark behind it.",
			"A coat inside the coat. It closes before it falls on you.",
			"Coat within coat within coat. It closes itself, leans back and comes down with all of its weight; while it lies there it cannot get up at once.",
		},
		stages = {
			{ health = 90, speed = 8.5, walk = 3.4, damage = 10, poise = 20, reach = { 0, 4.2 }, rest = { 1, 2 }, root = V(2, 2, 1.6), turn = 6, radius = 1.4, above = 2.6, wide = 6, remains = -3, people = FOUR },
			{ health = 140, speed = 8, walk = 3.8, damage = 14, poise = 26, reach = { 0, 5.2 }, rest = { 1, 2.2 }, root = V(2.4, 2.4, 2), turn = 5, radius = 1.8, above = 4.4, wide = 7, remains = -3, people = FOUR },
			{ health = 240, speed = 7.2, walk = 2.8, damage = 20, poise = 34, reach = { 0, 7.2 }, rest = { 1.2, 2.6 }, root = V(3, 3, 2.6), turn = 4, radius = 2.4, above = 7, wide = 10, remains = -2, people = FOUR },
			{ health = 480, speed = 6.6, walk = 3, damage = 28, poise = 46, reach = { 1, 9.4 }, rest = { 1.4, 3 }, root = V(4, 3.6, 3.4), turn = 3, radius = 3.3, above = 11, wide = 14, remains = 2, people = SIX },
		},
	},
	{
		id = "Seen", name = "To be seen",
		desc = {
			"Somebody who was never looked at. It takes hold of you with both hands.",
			"Its skin has gone clear, and a first look pulls at it like a strand.",
			"Three looks hold it now. It is drawn wherever they go.",
			"Every strand is somebody's look. They are drawn back, its head comes up, and all of them land where you stand.",
		},
		stages = {
			{ health = 80, speed = 8.5, walk = 3.4, damage = 9, poise = 16, reach = { 1, 4.8 }, rest = { 0.9, 1.8 }, root = V(2, 2, 1.6), turn = 6, radius = 1.3, above = 2.6, wide = 6, remains = 0, people = FOUR, kind = "light" },
			{ health = 130, speed = 8, walk = 3.4, damage = 13, poise = 22, reach = { 2, 6 }, rest = { 1, 2 }, root = V(2.4, 2.4, 2), turn = 5, radius = 1.6, above = 4.4, wide = 7, remains = 0, people = FOUR },
			{ health = 220, speed = 7, walk = 2.6, damage = 19, poise = 30, reach = { 4.4, 8.6 }, rest = { 1.2, 2.4 }, root = V(3, 3, 2.6), turn = 4, radius = 2, above = 7.4, wide = 12, remains = 1, people = FOUR },
			{ health = 430, speed = 6.2, walk = 2.4, damage = 26, poise = 40, reach = { 4.6, 12.6 }, rest = { 1.4, 2.8 }, root = V(3.4, 3.6, 3), turn = 3, radius = 2.6, above = 11.4, wide = 18, remains = 1.5, people = SIX },
		},
	},
	{
		id = "Back", name = "To have her back",
		desc = {
			"Somebody who misses somebody. There is something under the cloth on their back.",
			"Whom they lost has come back far enough to lay two hands on you.",
			"The one they carry bends over them now, and reaches further than they do.",
			"At rest the two stand face to face. When it notices you, the lost one rises over the one who carries her and walks for both.",
		},
		stages = {
			{ health = 90, speed = 8.8, walk = 3.6, damage = 10, poise = 20, reach = { 1, 4.4 }, rest = { 0.9, 1.8 }, root = V(2, 2, 1.6), turn = 6, radius = 1.3, above = 2.6, wide = 6, remains = -1, people = FOUR },
			{ health = 140, speed = 8.2, walk = 3.4, damage = 14, poise = 26, reach = { 1.6, 5 }, rest = { 1, 2 }, root = V(2, 2, 1.8), turn = 5, radius = 1.4, above = 4.2, wide = 7, remains = -1, people = FOUR },
			{ health = 230, speed = 7.8, walk = 3, damage = 20, poise = 34, reach = { 2.4, 6 }, rest = { 1.1, 2.2 }, root = V(2.2, 2, 2), turn = 4, radius = 1.7, above = 6.6, wide = 10, remains = -1, people = FOUR },
			{ health = 460, speed = 8, walk = 4, damage = 28, poise = 46, reach = { 7.6, 13 }, rest = { 1.4, 2.8 }, root = V(2.6, 2.4, 2.6), turn = 2.6, radius = 1.8, above = 6, wide = 18, remains = 0.5, people = SIX, back = 1, alert = 3 },
		},
	},
	{
		id = "Held", name = "To be held",
		desc = {
			"Two who found each other and do not let go.",
			"A few more have joined. None of them is heard to complain.",
			"They carry each other. Whoever comes near is taken in.",
			"More than forty people, one embrace. One arm sweeps in low from the side, the other closes the ring.",
		},
		stages = {
			{ health = 130, speed = 8, walk = 3.4, damage = 11, poise = 22, reach = { 0, 4.2 }, rest = { 1, 2 }, root = V(2.6, 2, 1.8), turn = 5, radius = 1.9, above = 2.6, wide = 7, remains = 0, people = { "a", "b", "c" } },
			{ health = 190, speed = 7.2, walk = 2.6, damage = 15, poise = 30, reach = { 0, 6 }, rest = { 1.1, 2.2 }, root = V(3, 2, 3), turn = 4, radius = 2.3, above = 2.8, wide = 7, remains = 0, people = { "a", "b", "c" } },
			{ health = 320, speed = 6.6, walk = 2.2, damage = 20, poise = 38, reach = { 1, 6.6 }, rest = { 1.3, 2.6 }, root = V(3.4, 3, 3), turn = 3.4, radius = 2.9, above = 4.8, wide = 10, remains = 1, people = { "a", "b" } },
			{ health = 620, speed = 6.4, walk = 2.5, damage = 26, poise = 50, reach = { 5, 11.4 }, rest = { 1.5, 3 }, root = V(5, 4, 4), turn = 2.6, radius = 4.4, above = 10.4, wide = 20, remains = 1.5, people = { "a", "b" } },
		},
	},
	{
		id = "Rest", name = "To rest",
		desc = {
			"Somebody who has not slept for a long time. Their shadow has sat up beside them.",
			"They have sat down. It is the shadow that stands now.",
			"The two have changed places. Whoever lies there is asleep, flat as paint on the floor, and cannot be hurt.",
			"The shadow is the monster. A dark strip grows over the floor towards you, the candles in it go out, and it falls its whole length. While it lies there, it can be struck anywhere.",
		},
		stages = {
			{ health = 90, speed = 7.6, walk = 2.6, damage = 10, poise = 20, reach = { 0, 6.4 }, rest = { 1, 2 }, root = V(2, 2, 1.6), turn = 5, radius = 1.3, above = 2.6, wide = 10, remains = 0, people = PAIR },
			{ health = 140, speed = 7.4, walk = 2.6, damage = 14, poise = 26, reach = { 0, 6.4 }, rest = { 1, 2.2 }, root = V(2.4, 2.4, 2), turn = 4.5, radius = 1.5, above = 4.4, wide = 10, remains = 0, people = PAIR },
			{ health = 230, speed = 7.2, walk = 2.6, damage = 20, poise = 34, reach = { 0, 8 }, rest = { 1.2, 2.4 }, root = V(2.4, 2.4, 2), turn = 3.6, radius = 1.6, above = 7, wide = 12, remains = 0, people = PAIR },
			{ health = 460, speed = 6.8, walk = 2.6, damage = 28, poise = 46, reach = { 0, 12.4 }, rest = { 1.4, 2.8 }, root = V(3, 3, 2.4), turn = 2.6, radius = 2, above = 11, wide = 18, remains = 0.6, people = PAIR },
		},
	},
}

AmariaData.Kinds = {} :: { [string]: any }
AmariaData.Order = {} :: { string }
AmariaData.Who = {} :: { [string]: string }

-- Her last stage is two people: the one who carries and, over them, the long arch of the one who is carried. Heights from the ground.
local ARCH = {
	{ from = V(0, 1.4, 0), to = V(0, 5, 0), radius = 1.4 },
	{ from = V(0, 4, 0.8), to = V(0, 6.2, 3), radius = 1.1 },
	{ from = V(0, 6.6, 3), to = V(0, 9, 0.6), radius = 1.1 },
	{ from = V(0, 9.1, -0.6), to = V(0, 9.4, -4.6), radius = 1.4 },
}
-- The shadow for blades: upright while it stands; its whole length on the ground while it lies there after its fall (`strike`, `upright`: seconds of the blow in which a body counts, or does not).
local function shadowBodies(stage: number, radius: number): { any }
	local s = MOTION.Stages[stage]
	local down, up = s.at[3] - 0.05, s.at[4] + 0.5
	local x, half = s.base.X, s.wide * 0.16
	return {
		{ from = V(x, 1, s.base.Z * 0.5), to = V(x, s.long * 0.82, s.base.Z), radius = radius, upright = { down, up } },
		{ from = V(x, 0.7, -0.5), to = V(x, 0.7, -s.long * 0.86), radius = half, strike = { down, up } },
	}
end
AmariaData.Rest = {} :: { [string]: number }
local FLOAT = 0.6 -- studs its root part hangs over the ground: it climbs steps and never drags

for _, wish in WISHES do
	for stage, n in wish.stages do
		local kind, who = `Amaria{wish.id}{stage}`, wish.id .. stage
		AmariaData.Kinds[kind] = {
			name = `{wish.name} {NUMBER[stage]}`, desc = wish.desc[stage], mind = "Hunter", body = kind, people = n.people,
			health = n.health, speed = n.speed, stroll = n.walk, notice = 26 + 6 * stage, giveUp = 70 + 10 * stage,
			root = n.root, float = FLOAT, turn = n.turn, wide = n.wide, remains = n.remains, fades = 0.3, steady = wish.id == "Back" or wish.id == "Rest" or nil,
			hit = { radius = n.radius, below = FLOAT + n.root.Y / 2 - 0.2, above = n.above, back = n.back or 0 },
			bodies = if who == "Back4" then ARCH elseif wish.id == "Rest" then shadowBodies(stage, n.radius) else nil,
			attacks = { Strike = { kind = n.kind or "heavy", damage = n.damage, poise = n.poise, knockback = 4 + 3 * stage, reach = n.reach, rest = n.rest } },
			own = {
				Alert = n.alert or (0.8 + 0.2 * stage), Engage = n.reach[2] * 1.5, Rouse = 0.4, Dash = if n.alert then { 0, 0 } else { 4, if stage > 2 then 9 else 13 },
				Pause = if n.alert then { 1e6, 1e6 } else { 3, 9 }, -- one that has to get up first does not stroll about
				Roam = 24,
			},
		}
		table.insert(AmariaData.Order, kind)
		AmariaData.Who[kind] = who
		if wish.id == "Rest" then AmariaData.Rest[kind] = stage end
	end
end

-- Parts no one can see because what is over them is closed: they lie under the ground then, and would show from a room below. Seconds into the clip.
AmariaData.Hidden = {
	Known3 = { B = { Strike = { 0.95, 2.86 } } },
	Known4 = { B = { Strike = { 1.02, 3.12 } }, C = { Strike = { 1.02, 3.12 } }, Child = { Strike = { 0.64, 3.24 } } },
} :: { [string]: { [string]: { [string]: { number } } } }

-- "To be seen": its blow never goes into anybody. Every strand stops a little before whoever it strikes, on its own side; whoever stands close has them come round from left and right (AmariaStrands).
-- The server's hitbox (AmariaReach) fills the place they stand round. At: seconds into the clip between which they turn to that place, and let go of it; far: studs to the farthest they follow.
AmariaData.Strands = {
	Seen2 = { at = { 0.97, 1.09, 2.16, 2.7 }, far = 7.5 }, Seen3 = { at = { 0.96, 1.06, 2.12, 2.65 }, far = 10 }, Seen4 = { at = { 1.04, 1.15, 2.3, 2.9 }, far = 14 },
} :: { [string]: { at: { number }, far: number } }
-- Degrees round whoever it is, from the side it stands on (above 0: its left), and studs over the ground. Near: when they stand close, Ring: from a distance on.
AmariaData.Ring = { { 38, 2.9 }, { -38, 3.4 }, { 68, 2.5 }, { -68, 3.1 }, { 14, 1.9 }, { -12, 4.3 } }
AmariaData.Near = { { 74, 3.6 }, { -74, 3.9 }, { 96, 2.2 }, { -96, 2.7 }, { 84, 1.2 }, { -84, 4.9 } }

-- The pale mist those who hold each other go into: seconds into the clip Die, studs wide and high. Two: when the first two stand there again, and for how long they come.
AmariaData.Mist = {
	Held1 = { from = 2.6, to = 4.1, wide = 5, high = 5 }, Held2 = { from = 2.6, to = 4.1, wide = 6, high = 5 },
	Held3 = { from = 2.6, to = 4.2, wide = 8, high = 8 }, Held4 = { from = 2.8, to = 4.5, wide = 13, high = 14 },
} :: { [string]: { from: number, to: number, wide: number, high: number } }
AmariaData.Two = { from = 3.6, to = 4.4 }

return AmariaData

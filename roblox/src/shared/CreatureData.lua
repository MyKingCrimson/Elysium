--!strict
-- Purpose: every creature that has a body of its own: its numbers, its attacks, how it is built. (Animals to hunt are in Skills.SkillConfig.)
-- Dependencies: none.
-- Public: CreatureData.Kinds[kind], Order, Service, View, Ring, ringAt(seconds) -> studs.

export type Attack = {
	kind: string, -- "light" | "heavy": how much of it a guard and a parry take, as with every weapon
	damage: number, poise: number, knockback: number?, stun: number?,
	reach: { number }, -- studs from its middle at which it chooses this one: from, to
	aside: number?, -- radians it turns off its target: both its arms pass beside someone straight ahead
	armor: boolean?, -- light blows do not stop it
	rest: { number }, -- seconds before its next attack: least, most
}
export type Body = { from: Vector3, to: Vector3, radius: number }
export type Kind = {
	name: string, desc: string, -- what players may read about it
	mind: string, -- CreatureMinds
	body: string, -- the template in ReplicatedStorage.Creatures
	health: number, speed: number, stroll: number, -- studs a second when it hunts and when it does not
	notice: number, giveUp: number, -- studs
	root: Vector3, float: number, -- its HumanoidRootPart, and how far the underside of that hangs over the ground
	glow: number?, -- how strongly the lights in its eyes shine (none: CreatureMeshes)
	height: number?, -- studs from the ground to the point its model was made about (none: 0)
	turn: number?, -- radians a second it can turn at most; none: at once
	rooted: boolean?, -- it never leaves its place
	sleepers: boolean?, -- people sleep under its feelers (CreatureSleepers)
	remains: number?, -- seconds a dead one lies there longer than the others
	fades: number?, -- seconds it takes to go at the end of that (none: 1.2)
	wide: number?, -- studs from its middle to the farthest of it, so it is still moved when only a side of it is in view (none: 8)
	room: number?, -- studs from you at which the admin menu puts it (none: 12)
	hit: { radius: number, below: number, above: number, back: number }?, -- its body for blades, studs from the middle of the root
	bodies: { Body }?, -- the same for a large one: studs from the spot on the ground under it, forward -Z; only what a blade can reach counts
	attacks: { [string]: Attack },
	own: { [string]: any }, -- what only its mind reads. A Hunter: Alert, Rouse (seconds it watches, and stands up before its first attack), Engage (studs), Dash, Pause, Roam (studs, seconds, studs from home)
}

local CreatureData = {}

CreatureData.Service = {
	ThinkHz = 10, FarHz = 1, Far = 160, -- decisions a second near a player, and further off than Far studs
	Most = 40, -- alive at once on the whole server
	Remains = 6, -- seconds a dead one lies there
}

CreatureData.View = {
	Far = 140, Near = 50, FarHz = 20, -- studs: beyond Far nothing moves, closer than Near every frame
	NearHz = { [0] = 30, [1] = 45, [2] = 240, [3] = 240 }, -- per quality level
	Behind = 20, -- studs: one out of view still moves when it is this close
}

CreatureData.Kinds = {
	Clinger = {
		name = "Clinger", desc = "Small and quick. Leaps onto your back and drinks; a dodge shakes it off.",
		mind = "Clinger", body = "Clinger",
		health = 45, speed = 15, stroll = 7, notice = 32, giveUp = 70,
		root = Vector3.new(1.3, 0.5, 1.8), float = 0.1,
		hit = { radius = 1.2, below = 0.3, above = 2.5, back = 0 }, -- far taller than it is: blades swing at the height of a person's chest
		attacks = {
			Leap = { kind = "light", damage = 5, poise = 12, reach = { 4, 12 }, rest = { 1.6, 2.8 } },
		},
		own = {
			Alert = 0.9, -- seconds it watches you before it comes
			Dash = { 3, 8 }, Pause = { 0.8, 3.5 }, Roam = 24, -- it goes in short dashes: studs, seconds between two, studs from home
			Low = 0.35, -- studs it sits lower on the back of someone awake than on a sleeper's
			Hold = 1.2, -- seconds from taking hold to the first mouthful
			Sip = 1.4, Sips = 6, Drink = 3, Heal = 6, -- seconds between mouthfuls, how many, health each takes from you and gives it
			Slow = 0.7, -- how fast someone it sits on still is
			Throw = { 7, 0.75 }, Dazed = 1.5, -- studs and seconds it flies when shaken off, rolled up; seconds it then lies there
			Flee = 16, -- studs it rolls away once it has fed
		},
	},
	Keeper = { -- without a sleeper: it crawls, and rolls up to strike
		name = "Keeper", desc = "Crawls low like an insect and rears up to strike with two long arms.",
		mind = "Hunter", body = "FieldKeeperCrawl",
		health = 220, speed = 11, stroll = 4, notice = 38, giveUp = 90,
		root = Vector3.new(3, 2, 5), float = 0.6, height = 3, turn = 2.6,
		bodies = {
			{ from = Vector3.new(0, 0.6, -0.4), to = Vector3.new(0, 5, 0), radius = 1.5 },
			{ from = Vector3.new(0, 5, -0.6), to = Vector3.new(0, 6, -3), radius = 1.3 },
			{ from = Vector3.new(0, 1.4, 0), to = Vector3.new(0, 1.2, 4), radius = 1.6 },
		},
		attacks = {
			Lash = { kind = "light", damage = 12, poise = 18, reach = { 5, 10 }, rest = { 0.2, 0.9 } },
			Sweep = { kind = "light", damage = 10, poise = 22, reach = { 3, 9 }, rest = { 0.2, 0.9 } },
			Embrace = { kind = "heavy", damage = 20, poise = 45, knockback = 30, reach = { 4, 10 }, rest = { 1.2, 2 }, aside = math.rad(18), armor = true },
		},
		own = { Alert = 1.1, Engage = 9, Rouse = 1.5, Dash = { 6, 14 }, Pause = { 1.5, 4 }, Roam = 30 },
	},
	Stooper = { -- without its sleepers
		name = "Stooper", desc = "Slow and high on its legs. A sickle on one arm, a lash on the other.",
		mind = "Hunter", body = "Stooper",
		health = 480, speed = 4.8, stroll = 2.6, notice = 45, giveUp = 80,
		root = Vector3.new(5, 5, 8), float = 2, height = 3, turn = 0.9, room = 26, wide = 18,
		bodies = {
			{ from = Vector3.new(-6, 0.5, 4), to = Vector3.new(-4.5, 5, 6), radius = 1.1 }, { from = Vector3.new(6, 0.5, 4), to = Vector3.new(4.5, 5, 6), radius = 1.1 },
			{ from = Vector3.new(-7.5, 0.5, 10), to = Vector3.new(-6, 5, 10.5), radius = 1.1 }, { from = Vector3.new(7.8, 0.5, 10), to = Vector3.new(6, 5, 10.5), radius = 1.1 },
			{ from = Vector3.new(-6.5, 0.5, 18), to = Vector3.new(-5, 5, 17), radius = 1.1 }, { from = Vector3.new(7, 0.5, 18), to = Vector3.new(5.5, 5, 17), radius = 1.1 },
			{ from = Vector3.new(0.5, 5.5, 0.5), to = Vector3.new(0.5, 10, 2), radius = 2.2 }, -- its hanging head
			{ from = Vector3.new(0.6, 7, 15), to = Vector3.new(0.5, 1.5, 19), radius = 1.8 }, -- its tail
		},
		attacks = {
			Sweep = { kind = "light", damage = 18, poise = 30, reach = { 4, 11 }, rest = { 0, 0.4 } },
			Reap = { kind = "heavy", damage = 26, poise = 45, knockback = 24, reach = { 2, 5.6 }, rest = { 0, 0.4 } },
		},
		own = { Alert = 1.6, Engage = 10, Rouse = 0.6, Dash = { 5, 12 }, Pause = { 3, 7 }, Roam = 24 },
	},
	ElderMind = { -- its walking form
		name = "Elder Mind", desc = "The greatest of them, on its legs. Four lances, and a stamp that runs through the ground: jump it.",
		mind = "Hunter", body = "ElderWalker",
		health = 2200, speed = 13, stroll = 6, notice = 90, giveUp = 170,
		root = Vector3.new(9, 8, 16), float = 5, height = 14, turn = 0.75, room = 45, wide = 38,
		bodies = {
			{ from = Vector3.new(-10, 0.5, -25), to = Vector3.new(-12.5, 11, -20.5), radius = 1.7 }, { from = Vector3.new(10, 0.5, -25), to = Vector3.new(12.5, 11, -20.5), radius = 1.7 },
			{ from = Vector3.new(-16.4, 0.5, 0.7), to = Vector3.new(-13, 13, 3.5), radius = 1.6 }, { from = Vector3.new(16.4, 0.5, 0.7), to = Vector3.new(13, 13, 3.5), radius = 1.6 },
			{ from = Vector3.new(-16.9, 0.5, 14.7), to = Vector3.new(-13, 12, 14.5), radius = 1.6 }, { from = Vector3.new(16.9, 0.5, 14.7), to = Vector3.new(13, 12, 14.5), radius = 1.6 },
			{ from = Vector3.new(-15.4, 0.5, 29.7), to = Vector3.new(-12.8, 10, 25.5), radius = 1.6 }, { from = Vector3.new(15.4, 0.5, 29.7), to = Vector3.new(12.8, 10, 25.5), radius = 1.6 },
			{ from = Vector3.new(0, 12, 6), to = Vector3.new(-2, 9, 18), radius = 4 }, -- its belly
			{ from = Vector3.new(-2, 8, 18), to = Vector3.new(-3, 3, 34), radius = 3 }, -- its tail
		},
		attacks = {
			Lance = { kind = "light", damage = 24, poise = 35, reach = { 20, 36 }, rest = { 0.5, 1.2 } },
			Volley = { kind = "light", damage = 14, poise = 25, reach = { 19, 34 }, rest = { 1, 2 }, armor = true },
			Stamp = { kind = "heavy", damage = 30, poise = 60, knockback = 40, reach = { 0, 30 }, rest = { 1.2, 2.4 }, armor = true },
		},
		own = { Alert = 1.8, Engage = 28, Rouse = 0.8, Dash = { 20, 40 }, Pause = { 2, 6 }, Roam = 70 },
	},
	ElderRest = { -- the same Elder Mind before it has legs: a hill of bodies in its shell, its feelers holding on to the rock 52 studs over the ground
		name = "Elder Mind, at rest", desc = "It sleeps under its shell. Whoever comes close or strikes it makes it close up, and what breaks out has legs.",
		mind = "Chrysalis", body = "ElderRest",
		health = 2200, speed = 0, stroll = 0, notice = 46, giveUp = 110,
		root = Vector3.new(50, 18, 44), float = 0.1, height = 14, rooted = true, remains = 4, room = 64, wide = 40,
		bodies = { -- its rim, a little before what one bumps into
			{ from = Vector3.new(-28, 3.5, -16), to = Vector3.new(-28, 3.5, 16), radius = 4.5 }, { from = Vector3.new(28, 3.5, -16), to = Vector3.new(28, 3.5, 16), radius = 4.5 },
			{ from = Vector3.new(-20, 3.5, -23), to = Vector3.new(20, 3.5, -23), radius = 4.5 }, { from = Vector3.new(-20, 3.5, 23), to = Vector3.new(20, 3.5, 23), radius = 4.5 },
		},
		attacks = {},
		own = {
			Child = "ElderMind", Ahead = 2, -- what breaks out, and studs before the middle at which it does
			Dark = 3, -- seconds it stays shut before the first blow from within
			Least = 0.5, -- the share of its health that what comes out has at least
		},
	},
	Cradle = { -- with its feelers on 27 sleepers
		name = "The Cradle", desc = "It never leaves its place. Four feelers slam and sweep before it, and its young come out for whoever they cannot reach.",
		mind = "Brooder", body = "Cradle",
		health = 1800, speed = 0, stroll = 0, notice = 42, giveUp = 70,
		root = Vector3.new(24, 14, 5), float = 3.5, height = 20.5, rooted = true, sleepers = true, remains = 14, fades = 6, room = 42, wide = 26,
		bodies = { -- the underside of its curl, over the heads of the people round it
			{ from = Vector3.new(-14, 9, 1), to = Vector3.new(-9, 5.6, 1.4), radius = 2.8 },
			{ from = Vector3.new(-9, 5.6, 1.4), to = Vector3.new(6.5, 5.6, 1), radius = 2.8 },
			{ from = Vector3.new(6.5, 5.6, 1), to = Vector3.new(12, 9, 0), radius = 2.8 },
		},
		attacks = {},
		own = {
			Rouse = 5, -- seconds until its four feelers have laid their sleepers down and stand
			Aims = { -0.25, -0.08, -0.42 }, -- radians a feeler turns inward: the rows of CreatureReach, the first that touches somebody counts
			Birth = { First = 9, Every = 22, Below = 2, Roll = 5, Dazed = 1.2 }, -- seconds; only while fewer than Below of its young live; studs and seconds they roll on
			Call = { First = 30, Every = 34 }, -- seconds between two calls: its young leap at once, then it hangs open and still
		},
	},
} :: { [string]: Kind }
for arm = 1, 4 do
	local K = CreatureData.Kinds.Cradle.attacks
	K["Slam" .. arm] = { kind = "heavy", damage = 26, poise = 50, knockback = 20, reach = { 0, 40 }, rest = { 0.3, 1 }, armor = true }
	K["Sweep" .. arm] = { kind = "light", damage = 20, poise = 35, knockback = 14, reach = { 0, 40 }, rest = { 0.3, 1 }, armor = true }
end
CreatureData.Order = { "Clinger", "Keeper", "Stooper", "Cradle", "ElderRest", "ElderMind" }

-- The ring a stamp sends out over the ground, from the spot `Ahead` studs before its middle: it starts `From` studs wide and runs `Far` studs further in
-- `Seconds`, slower and slower (its speed halves `Halves` times a second). It wounds whoever stands on the ground where it passes.
CreatureData.Ring = { Ahead = 26, From = 6, Far = 30, Seconds = 1.3, Halves = 1.5, Thick = 1.4, High = 1 } -- High: studs off the ground at which someone is over it

function CreatureData.ringAt(seconds: number): number
	local R = CreatureData.Ring
	return R.From + R.Far * (1 - 2 ^ (-R.Halves * math.clamp(seconds, 0, R.Seconds))) / (1 - 2 ^ (-R.Halves * R.Seconds))
end

return CreatureData

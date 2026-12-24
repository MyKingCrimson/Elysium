--!strict
-- Purpose: every creature that has a body of its own: its numbers, its attacks, how it is built. (Animals to hunt are in Skills.SkillConfig.)
-- Dependencies: none.
-- Public: CreatureData.Kinds[kind], CreatureData.Order, CreatureData.Service, CreatureData.View.

export type Attack = {
	kind: string, -- "light" | "heavy": how much of it a guard and a parry take, as with every weapon
	damage: number, poise: number, knockback: number?, stun: number?,
	reach: { number }, -- studs from its middle at which it chooses this one: from, to
	rest: { number }, -- seconds before its next attack: least, most
}
export type Kind = {
	name: string, desc: string, -- what players may read about it
	mind: string, -- CreatureMinds
	body: string, -- the template in ReplicatedStorage.Creatures
	health: number, speed: number, stroll: number, -- studs a second when it hunts and when it does not
	notice: number, giveUp: number, -- studs
	root: Vector3, float: number, -- its HumanoidRootPart, and how far the underside of that hangs over the ground
	hit: { radius: number, below: number, above: number, back: number }, -- its body for blades, studs from the middle of the root
	attacks: { [string]: Attack },
	own: { [string]: any }, -- what only its mind reads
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
} :: { [string]: Kind }
CreatureData.Order = { "Clinger" }

return CreatureData

--!strict
-- Purpose: every number of the two lamp thieves of the sea under the continent: visits, patience, health, blows, loot, lights, sounds, distances.
-- Dependencies: none. (How they move and where a blow lands is in StalkMotion and SnufferMotion, where they climb in LampThiefRoad.)
-- Public: Kinds[kind], Order, Visits, Lamp, View, Sounds.

export type Kind = {
	name: string, desc: string,
	health: number, damage: number, poise: number, knockback: number, heavy: boolean,
	from: number, to: number, armor: boolean, -- seconds of its strike in which it can wound (the same as CFG.Blow of its movement); armor: light blows do not stop it
	reach: number, -- studs from its middle within which it strikes
	watch: { number }, patience: { number }, near: number, -- seconds it plays a spar first; and at most, when somebody stands within `near` studs of the after end of the deck
	linger: { number }, -- seconds it stays with the lamp in its body: the time to get the lamp back
	temper: number, blows: number, -- chance that it strikes somebody who only stands too near; how often it strikes before it leaves
	pause: number, -- seconds at least between two blows
	loot: { { id: string, least: number, most: number } },
	below: number, -- studs of road it starts under the water
	turns: boolean?, -- needs a post it can wind itself round
}

local Data = {}

Data.Kinds = {
	Stalk = {
		name = "Stalk", desc = "Holds still among the spars until nobody looks. Then the lamp is gone.",
		health = 90, damage = 18, poise = 25, knockback = 14, heavy = false,
		from = 0.92, to = 1.24, armor = false,
		reach = 26,
		watch = { 14, 40 }, patience = { 70, 110 }, near = 9,
		linger = { 22, 34 },
		temper = 0, blows = 2, pause = 2.3,
		loot = { { id = "WhaleOil", least = 1, most = 2 } }, -- the other ship's lamp in its breast still has oil
		below = 47,
	},
	Snuffer = {
		name = "Snuffer", desc = "Winds itself round the stern post. Its mouth is as wide as a lantern, and it goes dark along its whole neck when it is hurt.",
		health = 320, damage = 34, poise = 55, knockback = 34, heavy = true,
		from = 1.12, to = 1.6, armor = true,
		reach = 29,
		watch = { 8, 16 }, patience = { 24, 40 }, near = 8,
		linger = { 30, 45 },
		temper = 0.6, blows = 4, pause = 3.0,
		loot = { { id = "WhaleOil", least = 3, most = 5 }, { id = "WhaleSinew", least = 1, most = 2 } },
		below = 90, turns = true,
	},
} :: { [string]: Kind }
Data.Order = { "Stalk", "Snuffer" }

-- Who gets a visit: a ship in the sea under the continent whose lamp burns, with somebody aboard. Never two thieves on one ship: there is one lamp to take.
Data.Visits = {
	Every = 5, -- seconds between two looks round
	Mean = 420, -- seconds a lit ship sails on average until the next visit
	Quiet = 150, -- seconds after a visit without another
	Snuffer = 0.12, -- share of the visits that is a snuffer's, on ships it can climb
	SnufferQuiet = 1500, -- seconds a ship has peace from snuffers after one
	Most = 6, -- alive on the server at once
	Deep = -1500, -- a ship lower than this is under the continent
}

Data.Lamp = {
	Dark = 150, -- seconds until the crew has rigged a new lamp when the thief got away with hers
}

Data.View = {
	Near = 120, Mid = 260, Far = 700, -- studs from the eye: the lighter pieces take over; beyond Far nothing is drawn
	Hz = { Near = { [0] = 30, [1] = 40, [2] = 240, [3] = 240 }, Mid = 30, Far = 12 }, -- poses a second (Near: by quality level); beyond Far it is not worked out at all
	Slack = 0.1,
	Light = { [0] = 0, [1] = 0.7, [2] = 1, [3] = 1 }, -- share of the lamps' light by quality level; the glowing plates and slits always show
}

-- The stolen lamp inside it. Amber, as every lamp of whale oil.
Data.Glow = {
	Color = { 255, 190, 120 }, Core = { 255, 120, 40 }, Ball = 0.9, -- Ball: the flame while the claws carry it, studs
	Stolen = { Range = 16, Brightness = 1.6 }, -- the lamp just taken
	Ember = { Range = 7, Brightness = 0.5 }, -- the old one in the stalk's lower sac
}

-- Studio's own sounds, played low and slow until the game has its own. Id = "" is silence.
Data.Sounds = {
	Far = 110,
	Stalk = {
		grip = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.35, Speed = 0.45 }, -- hooks on wood: the only warning
		taken = { Id = "rbxasset://sounds/snap.mp3", Volume = 0.5, Speed = 0.6 },
		off = { Id = "rbxasset://sounds/unsheath.wav", Volume = 0.45, Speed = 0.5 },
		stowed = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.5, Speed = 0.3 },
		throw = { Id = "rbxasset://sounds/swordlunge.wav", Volume = 0.6, Speed = 0.7 },
		hurt = { Id = "rbxasset://sounds/snap.mp3", Volume = 0.6, Speed = 0.9 },
		splash = { Id = "rbxasset://sounds/impact_water.mp3", Volume = 0.6, Speed = 0.9 },
	},
	Snuffer = {
		grip = { Id = "rbxasset://sounds/action_swim.mp3", Volume = 0.3, Speed = 0.4 }, -- wet skin round the post
		dark = { Id = "rbxasset://sounds/bass.wav", Volume = 0.45, Speed = 0.5 },
		off = { Id = "rbxasset://sounds/unsheath.wav", Volume = 0.5, Speed = 0.35 },
		warn = { Id = "rbxasset://sounds/bass.wav", Volume = 0.5, Speed = 0.35 }, -- it gapes: the blow comes in a second
		throw = { Id = "rbxasset://sounds/swordlunge.wav", Volume = 0.8, Speed = 0.45 },
		hurt = { Id = "rbxasset://sounds/action_swim.mp3", Volume = 0.6, Speed = 0.55 },
		splash = { Id = "rbxasset://sounds/impact_water.mp3", Volume = 0.9, Speed = 0.6 },
	},
} :: { [string]: any }

return Data

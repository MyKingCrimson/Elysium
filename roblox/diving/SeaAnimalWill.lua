--!strict
-- Purpose: what each of the nine sea animals is like when it is left alone: how it drives itself, how it breathes, looks and rests (data only; its bones and its blow stand in SeaAnimalMoves).
-- Dependencies: none. Degrees, seconds, studs; axis 1 roll, 2 pitch (+ = nose down), 3 yaw (+ = nose to its left).
-- Public: [kind] = { ... }, see `Kind`; Every = what all of them share.

export type Kind = {
	pace: number, -- studs a second on the way, the mean of hurry and rest
	hurry: { { number } }, -- how its pace swells and sinks: { seconds, share } each; the shares together stay under 0.9, so it never goes backwards
	body: { axis: number, root: number, tip: number, waves: number, beat: { number }, glide: number, sweep: number? }, -- the wave that drives it: degrees per bone, waves along the body, seconds a beat at work and at rest, share of the wave left when it glides, tail bones later still
	recoil: number, -- the head answers the tail: share of the wave, the other way
	bank: number, -- degrees it leans into a tight bend
	stiff: number, -- how much of a bend in the road the trunk takes (1 = lies wholly on it)
	stroke: { kind: string, chains: { string }, up: number, twist: number, tuck: number, beat: number, lag: number, bout: number }?, -- limbs that drive: degrees up and down, twist, held back in the glide, seconds a stroke, later per bone, strokes in a row
	hold: { { any } }, -- limbs that only steer: { chains, axis, rest, with the glide, with the bend (the inner one more), sway, seconds }
	breath: { chain: string, axis: number, rest: number, open: number, every: number }?,
	look: { turn: number, dip: number, quick: number, shy: number }, -- degrees it turns to what it watches, how quickly, and how far off it lets you come before it starts (studs, 0 = never)
	loose: { chains: { string }, soft: number, weight: number, curl: number, every: number, spread: number? }?, -- threads, lures and arms: pulled along, never swung in step
}

local function two(name: string): { string }
	return { name .. "L", name .. "R" }
end
local function all(names: { string }): { string }
	local out = {}
	for _, n in names do
		table.insert(out, n .. "L")
		table.insert(out, n .. "R")
	end
	return out
end
local arms = {}
for i = 0, 7 do
	table.insert(arms, "arm" .. i)
end

local Will = {}

Will.Every = {
	Steps = 32, -- a picture is worked out in steps no longer than a 32nd of a second, however seldom it is drawn
	Start = 0.5, -- seconds the fright of a shy one lasts
	Flee = 7, -- studs it is then ahead of its own plan
	See = 62, -- studs at which it looks at whoever swims there
	Twitch = { 3.5, 11 }, -- seconds between two small flicks
}

Will.Kinds = {
	-- a shark of the bottom: lazy, heavy behind, head swinging from side to side as it smells
	cobbleshark = {
		pace = 3.4, hurry = { { 13, 0.5 }, { 5.3, 0.28 } },
		body = { axis = 3, root = 4, tip = 23, waves = 0.95, beat = { 2.1, 4.2 }, glide = 0.22 },
		recoil = 0.55, bank = 9, stiff = 1,
		hold = { { two("fin"), 1, -6, 8, 16, 4, 5.7 }, { two("fin"), 2, 0, 0, 10, 4, 7.9 } },
		breath = { chain = "jaw", axis = 2, rest = 1, open = 5, every = 2.6 },
		look = { turn = 26, dip = 9, quick = 2.2, shy = 0 },
	},
	-- three or four strokes of the fore flippers, then a long slide with them laid along the body; it rolls as it slides
	seal = {
		pace = 8.5, hurry = { { 11, 0.38 }, { 4.9, 0.34 } },
		body = { axis = 2, root = 3, tip = 13, waves = 0.6, beat = { 1.5, 3.4 }, glide = 0.2, sweep = 0.06 },
		recoil = 0.5, bank = 34, stiff = 0.9,
		stroke = { kind = "row", chains = two("fin"), up = 38, twist = 24, tuck = 42, beat = 1.25, lag = 0.13, bout = 3 },
		hold = {},
		breath = { chain = "jaw", axis = 2, rest = -9, open = 1.5, every = 3.1 },
		look = { turn = 48, dip = 30, quick = 5.5, shy = 20 },
	},
	-- wings in a wave from the shoulder to the tip, down hard and up slowly, then a glide with the tips high
	ray = {
		pace = 7, hurry = { { 14.5, 0.42 }, { 6.1, 0.3 } },
		body = { axis = 2, root = 0.4, tip = 2.6, waves = 0.5, beat = { 2.3, 4.6 }, glide = 0.4 },
		recoil = 0.3, bank = 30, stiff = 1,
		stroke = { kind = "wing", chains = two("wing"), up = 17, twist = 9, tuck = -5, beat = 2.4, lag = 0.24, bout = 3 },
		hold = {},
		look = { turn = 12, dip = 10, quick = 1.8, shy = 14 },
	},
	-- stiff in front, all its strength behind: short hard beats that run out into the long tail, then a straight slide
	thresher = {
		pace = 10, hurry = { { 9.7, 0.46 }, { 4.1, 0.26 } },
		body = { axis = 3, root = 1.8, tip = 15, waves = 0.95, beat = { 1.25, 2.9 }, glide = 0.14 },
		recoil = 0.3, bank = 24, stiff = 0.75,
		hold = { { two("fin"), 1, -4, 9, 20, 3, 4.7 }, { two("fin"), 2, 0, 0, 12, 2.5, 6.3 } },
		breath = { chain = "jaw", axis = 2, rest = 0, open = 2.5, every = 1.9 },
		look = { turn = 14, dip = 8, quick = 3, shy = 0 },
	},
	-- a lizard in the sea: legs laid back, the whole trunk winds; when it slows the legs come out and feel for the ground
	saltdrake = {
		pace = 8, hurry = { { 12.3, 0.48 }, { 5.1, 0.3 } },
		body = { axis = 3, root = 4, tip = 18, waves = 1.05, beat = { 1.7, 3.9 }, glide = 0.2 },
		recoil = 0.45, bank = 18, stiff = 1,
		hold = { { { "armL", "armR" }, 3, 44, -58, 14, 6, 4.3 }, { { "legL", "legR" }, 3, 40, -44, 12, 6, 5.9 }, { { "armL", "armR", "legL", "legR" }, 1, -7, 15, 8, 4, 6.7 } },
		breath = { chain = "jaw", axis = 2, rest = -3, open = 3.5, every = 4.1 },
		look = { turn = 40, dip = 20, quick = 4, shy = 0 },
	},
	-- hangs almost still with a bend in its body, its lamp swinging; then a few quick beats
	viper = {
		pace = 3.6, hurry = { { 10.9, 0.55 }, { 3.9, 0.32 } },
		body = { axis = 3, root = 3.5, tip = 13, waves = 1.25, beat = { 1.5, 4.8 }, glide = 0.3 },
		recoil = 0.35, bank = 10, stiff = 1,
		hold = { { two("fin"), 1, 0, 6, 12, 15, 1.15 } },
		breath = { chain = "jaw", axis = 2, rest = -9, open = 5, every = 5.3 },
		look = { turn = 24, dip = 12, quick = 2.4, shy = 0 },
		loose = { chains = { "lure", "rod" }, soft = 3.4, weight = 2.2, curl = 9, every = 4.4 },
	},
	-- forty tons: one beat in six seconds, a glide of ten; the breath of its throat; threads that follow long after
	whale = {
		pace = 6, hurry = { { 23, 0.4 }, { 11.7, 0.26 } },
		body = { axis = 2, root = 2, tip = 15, waves = 0.5, beat = { 4.6, 9 }, glide = 0.18 },
		recoil = 0.35, bank = 12, stiff = 1,
		hold = { { two("fin"), 1, 4, 10, 16, 6, 9.7 }, { two("fin"), 3, 6, -8, 9, 4, 13.1 } },
		breath = { chain = "jaw", axis = 2, rest = 0, open = 3, every = 9 },
		look = { turn = 9, dip = 6, quick = 0.7, shy = 0 },
		loose = { chains = all({ "threadA", "threadB", "threadC", "threadD" }), soft = 1.5, weight = 3.2, curl = 11, every = 7.3 },
	},
	-- swims mantle first in jets: the arms snap together behind it, then open slowly like a hand
	kraken = {
		pace = 5, hurry = { { 15.1, 0.36 }, { 6.7, 0.24 } },
		body = { axis = 2, root = 0.8, tip = 2.4, waves = 0.5, beat = { 3.4, 6 }, glide = 0.5 },
		recoil = 0, bank = 14, stiff = 0.8,
		stroke = { kind = "jet", chains = arms, up = 17, twist = 0, tuck = 0, beat = 3.6, lag = 0.17, bout = 2 },
		hold = {},
		look = { turn = 9, dip = 7, quick = 1.6, shy = 22 },
		loose = { chains = { "whipL", "whipR", table.unpack(arms) }, soft = 2.2, weight = 2, curl = 13, every = 5.1, spread = 1 },
	},
	-- oars one after another, five pairs; stops, turns its eyes each its own way, goes on
	caskbreaker = {
		pace = 3.8, hurry = { { 8.3, 0.52 }, { 3.1, 0.34 } },
		body = { axis = 2, root = 0.8, tip = 3, waves = 0.5, beat = { 1.1, 3.1 }, glide = 0.35 },
		recoil = 0.2, bank = 13, stiff = 1,
		stroke = { kind = "oars", chains = all({ "oar0", "oar1", "oar2", "oar3", "oar4" }), up = 44, twist = 0, tuck = 16, beat = 0.7, lag = 0, bout = 7 },
		hold = { { all({ "leg0", "leg1", "leg2" }), 2, 18, -14, 0, 7, 2.3 }, { two("horn"), 3, 0, 0, 7, 7, 2.9 }, { two("club"), 2, 0, 0, 0, 2.5, 3.7 } },
		look = { turn = 20, dip = 12, quick = 6, shy = 15 },
	},
} :: { [string]: Kind }

return Will

--!strict
-- Purpose: what each of the nine sea animals is like when it is left alone: how it drives itself, how it breathes, looks and rests (data only; its bones and its blow stand in SeaAnimalMoves).
-- Dependencies: none. Degrees, seconds, studs; axis 1 roll, 2 pitch (+ = nose down), 3 yaw (+ = nose to its left).
-- Public: [kind] = { ... }, see `Kind`; Every = what all of them share.

export type Kind = {
	strikes: { string }, -- the limbs of its blow, as in SeaAnimalBlows
	brace: { at: number, limbs: { { any } } }?, -- what the other limbs do in that blow: seconds at which it is let go (as in SeaAnimalBlows); { chains, axis, degrees while the body draws back, degrees while it is thrown }
	pace: number, -- studs a second on the way, the mean of hurry and rest
	high: number, -- studs from its middle to the top of its back
	air: { number }?, -- it breathes air: seconds from one breath to the next, seconds up (and down), seconds at the surface, studs its back stands out
	hurry: { { number } }, -- how its pace swells and sinks: { seconds, share } each; the shares together stay under 0.9, so it never goes backwards
	rest: { number }?, -- lies still, then goes: { seconds from one start to the next, the least and the most of them it lies still (share), how sharply it starts (1 soft, below 1 sharper), share of its way swum like that }
	body: { axis: number, root: number, tip: number, waves: number, beat: { number }, glide: number, sweep: number? }, -- the wave that drives it: degrees per bone, waves along the body, seconds a beat at work and at rest, share of the wave left when it glides, tail bones later still
	recoil: number, -- the head answers the tail: share of the wave, the other way
	bank: number, -- degrees it leans into a tight bend
	stiff: number, -- how much of a bend in the road the trunk takes (1 = lies wholly on it)
	steer: number?, -- degrees the last bones of the tail turn into a bend
	whip: number?, -- degrees the tail swings out before a bend
	dart: { back: number, curl: number }?, -- startled it goes backwards so many studs, its tail snapped under it by so many degrees a bone
	folded: { [string]: { number } }?, -- limbs held against the body (pitch, degrees per bone) and let go for the blow
	out: { number }?, -- seconds of the blow: they begin to shoot out, are out, begin to fold again, are folded
	stroke: { kind: string, chains: { string }, up: number, twist: number, tuck: number, beat: number, lag: number, bout: number, low: number?, least: number? }?, -- limbs that drive: degrees up and down, twist, held back in the glide, seconds a stroke, later per bone, strokes in a row, how much lower than level the stroke lies, share of it that never stops
	walk: { near: number, stride: number, swing: number, ahead: number, lift: number, feet: { { any } } }?, -- legs that reach for the ground: studs under its middle at which they begin to, studs of a step, degrees they swing fore and back and how far that lies to the front, degrees a foot is lifted; feet = { chain, its place in the round (0..1), studs its foot hangs under the middle with the leg as it grew, studs lower for each degree it is pitched down } (all for size 1)
	hold: { { any } }, -- limbs that only steer: { chains, axis, rest, with the glide, with the bend (the inner one more), sway, seconds }
	breath: { chain: string, axis: number, rest: number, open: number, every: number }?,
	look: { turn: number, dip: number, quick: number, shy: number, lean: number? }, -- degrees it turns to what it watches, how quickly, and how far off it lets you come before it starts (studs, 0 = never); degrees it leans over to see better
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
	Steady = 8, -- seconds before its blow in which nothing startles it any more: it strikes from the place the server knows
	Flee = 7, -- studs it is then ahead of its own plan
	See = 62, -- studs at which it looks at whoever swims there
	Under = 1.5, -- studs of water it keeps over its back when the tide goes out
	Twitch = { 3.5, 11 }, -- seconds between two small flicks
	Blow = { Quiet = 0.97, Free = 0.45, Brace = 1.4 }, -- in a blow: how still the striking limb's own swimming gets (it must stand the same for everybody), and the rest of the body; how far fins fold back (times their fold in a glide) when the body is thrown forward by its own length in a second
}

Will.Kinds = {
	-- a shark of the bottom: lies still, smells, then throws itself forward and slides out
	cobbleshark = {
		strikes = { "fore" },
		brace = { at = 1.08, limbs = { { two("fin"), 1, -20, 16 }, { two("fin"), 3, -16, 26 } } },
		pace = 3.4, high = 2.3, hurry = { { 13, 0.3 }, { 5.3, 0.15 } }, rest = { 12.5, 0.3, 0.52, 0.55, 0.9 },
		body = { axis = 3, root = 4, tip = 20, waves = 0.95, beat = { 1.3, 4.2 }, glide = 0.2 },
		recoil = 0.55, bank = 9, stiff = 1,
		hold = { { two("fin"), 1, -6, 8, 16, 4, 5.7 }, { two("fin"), 2, 0, 0, 10, 4, 7.9 } },
		breath = { chain = "jaw", axis = 2, rest = 1, open = 5, every = 2.6 },
		look = { turn = 26, dip = 9, quick = 2.2, shy = 0 },
	},
	-- two pulls with both fore flippers, then a long straight slide with them laid along the body; half on its side in a bend, the hind flippers steer
	seal = {
		strikes = { "fore", "jaw" },
		brace = { at = 1.1, limbs = { { two("fin"), 1, -14, 10 }, { two("fin"), 3, -22, 34 } } },
		pace = 8.5, high = 2.5, air = { 97, 7, 5, 1.1 }, hurry = { { 11, 0.38 }, { 4.9, 0.34 } },
		body = { axis = 2, root = 1, tip = 8, waves = 0.45, beat = { 1.5, 3.8 }, glide = 0.1 },
		recoil = 0.35, bank = 52, stiff = 1, steer = 16,
		stroke = { kind = "row", chains = two("fin"), up = 25, twist = 24, tuck = 40, beat = 1.25, lag = 0.13, bout = 2, low = 15 },
		hold = {},
		breath = { chain = "jaw", axis = 2, rest = -9, open = 1.5, every = 3.1 },
		look = { turn = 48, dip = 30, quick = 5.5, shy = 20 },
	},
	-- wings in a wave from the shoulder to the tip, down hard and up slowly, then a glide with the tips high
	ray = {
		strikes = { "back" },
		brace = { at = 1.24, limbs = { { two("wing"), 1, 9, -10 } } },
		pace = 7, high = 2, hurry = { { 19, 0.14 }, { 8.3, 0.08 } },
		body = { axis = 2, root = 0.4, tip = 2.6, waves = 0.5, beat = { 2.3, 4.6 }, glide = 0.4 },
		recoil = 0.3, bank = 30, stiff = 1,
		stroke = { kind = "wing", chains = two("wing"), up = 17, twist = 9, tuck = -5, beat = 2.4, lag = 0.24, bout = 3 },
		hold = {},
		look = { turn = 12, dip = 10, quick = 1.8, shy = 14 },
	},
	-- stiff in front, all its strength behind: short hard beats that run out into the long tail, then a straight slide
	thresher = {
		strikes = { "back" },
		brace = { at = 1.24, limbs = { { two("fin"), 1, -18, 14 }, { two("fin"), 3, -12, 16 } } },
		pace = 10, high = 5.9, hurry = { { 7.3, 0.4 }, { 2.9, 0.34 } },
		body = { axis = 3, root = 2.6, tip = 9, waves = 0.85, beat = { 1.15, 2.6 }, glide = 0.16 },
		recoil = 0.3, bank = 26, stiff = 0.8, whip = 7,
		hold = { { two("fin"), 1, -4, 9, 20, 3, 4.7 }, { two("fin"), 2, 0, 0, 12, 2.5, 6.3 } },
		breath = { chain = "jaw", axis = 2, rest = 0, open = 2.5, every = 1.9 },
		look = { turn = 14, dip = 8, quick = 3, shy = 0 },
	},
	-- a lizard in the sea: legs laid back, the whole trunk winds; when it slows the legs come out and feel for the ground
	saltdrake = {
		strikes = { "fore", "jaw" },
		brace = { at = 1.12, limbs = { { two("arm"), 3, -24, 42 }, { two("arm"), 1, 14, -8 }, { two("leg"), 3, 16, 30 }, { two("leg"), 1, -14, 8 } } },
		pace = 8, high = 3.5, hurry = { { 12.3, 0.48 }, { 5.1, 0.3 } },
		body = { axis = 3, root = 4, tip = 18, waves = 1.05, beat = { 1.7, 3.9 }, glide = 0.2 },
		recoil = 0.45, bank = 18, stiff = 1,
		walk = { near = 8.2, stride = 5, swing = 25, ahead = 46, lift = 17, feet = { { "armL", 0, 4.25, 0.08 }, { "legR", 0.07, 4.05, 0.115 }, { "armR", 0.5, 4.25, 0.08 }, { "legL", 0.57, 4.05, 0.115 } } },
		hold = { { { "armL", "armR" }, 3, 44, -58, 14, 6, 4.3 }, { { "legL", "legR" }, 3, 40, -44, 12, 6, 5.9 }, { { "armL", "armR", "legL", "legR" }, 1, -7, 15, 8, 4, 6.7 } },
		breath = { chain = "jaw", axis = 2, rest = -3, open = 3.5, every = 4.1 },
		look = { turn = 40, dip = 20, quick = 4, shy = 0 },
	},
	-- hangs almost still with a bend in its body, its lamp swinging; then it is somewhere else
	viper = {
		strikes = { "fore", "jaw" },
		brace = { at = 1.16, limbs = { { two("fin"), 1, 24, -12 }, { two("fin"), 3, -24, 30 }, { { "rod" }, 2, 10, -26 } } },
		pace = 3.6, high = 4, hurry = { { 10.9, 0.3 }, { 3.9, 0.2 } }, rest = { 15, 0.5, 0.7, 0.5, 0.86 },
		body = { axis = 3, root = 3.5, tip = 13, waves = 1.25, beat = { 1, 4.8 }, glide = 0.3 },
		recoil = 0.35, bank = 10, stiff = 1,
		hold = { { two("fin"), 1, 0, 6, 12, 15, 1.15 } },
		breath = { chain = "jaw", axis = 2, rest = -9, open = 5, every = 5.3 },
		look = { turn = 24, dip = 12, quick = 2.4, shy = 0 },
		loose = { chains = { "lure", "rod" }, soft = 3.4, weight = 2.2, curl = 9, every = 4.4 },
	},
	-- forty tons: one beat in six seconds, a glide of ten; turns on its side to look at a diver; the breath of its throat; threads that follow long after
	whale = {
		strikes = { "back" },
		brace = { at = 2.25, limbs = { { two("fin"), 1, 14, -14 }, { two("fin"), 3, -14, 16 } } },
		pace = 6, high = 5.7, air = { 131, 11, 6, 3 }, hurry = { { 23, 0.4 }, { 11.7, 0.26 } },
		body = { axis = 2, root = 4, tip = 9, waves = 0.42, beat = { 4.6, 9 }, glide = 0.18 },
		recoil = 0.35, bank = 12, stiff = 1,
		hold = { { two("fin"), 1, 4, 10, 16, 6, 9.7 }, { two("fin"), 3, 6, -8, 9, 4, 13.1 } },
		breath = { chain = "jaw", axis = 2, rest = 0, open = 3, every = 9 },
		look = { turn = 17, dip = 9, quick = 0.7, shy = 0, lean = 22 },
		loose = { chains = all({ "threadA", "threadB", "threadC", "threadD" }), soft = 1.5, weight = 3.2, curl = 11, every = 7.3 },
	},
	-- swims mantle first in jets: the arms snap together behind it, then open slowly like a hand
	kraken = {
		strikes = { "whipL", "whipR", "arm0", "arm1", "arm2", "arm3", "arm4", "arm5", "arm6", "arm7" },
		pace = 5, high = 5.3, hurry = { { 15.1, 0.25 }, { 6.7, 0.12 } }, rest = { 6.4, 0.06, 0.2, 0.5, 0.8 },
		body = { axis = 2, root = 0.8, tip = 2.4, waves = 0.5, beat = { 3.4, 6 }, glide = 0.5 },
		recoil = 0, bank = 14, stiff = 0.8,
		stroke = { kind = "jet", chains = arms, up = 17, twist = 0, tuck = 0, beat = 3.4, lag = 0.17, bout = 1 },
		hold = {},
		look = { turn = 9, dip = 7, quick = 1.6, shy = 22 },
		loose = { chains = { "whipL", "whipR", table.unpack(arms) }, soft = 2.2, weight = 2, curl = 13, every = 5.1, spread = 1 },
	},
	-- five pairs of oars beat in a wave from the last to the first and never quite stop; the eyes look each its own way; the club lies folded against its chest until it strikes; startled it snaps its tail and is gone, backwards
	caskbreaker = {
		strikes = { "clubL", "clubR" },
		brace = { at = 1.1, limbs = { { two("horn"), 2, 16, -14 }, { two("horn"), 3, -8, 16 }, { all({ "oar0", "oar1", "oar2", "oar3", "oar4" }), 2, -22, 34 }, { all({ "leg0", "leg1", "leg2" }), 2, -10, 16 } } },
		pace = 3.8, high = 2.6, hurry = { { 8.3, 0.52 }, { 3.1, 0.34 } },
		body = { axis = 2, root = 0.8, tip = 3, waves = 0.5, beat = { 1.1, 3.1 }, glide = 0.35 },
		recoil = 0.2, bank = 13, stiff = 1, dart = { back = 13, curl = 15 },
		folded = { clubR = { -40, 20, 150 } }, out = { 1.12, 1.32, 1.9, 3 },
		stroke = { kind = "oars", chains = all({ "oar0", "oar1", "oar2", "oar3", "oar4" }), up = 46, twist = 0, tuck = 12, beat = 0.85, lag = 0, bout = 7, least = 0.5 },
		hold = { { all({ "leg0", "leg1", "leg2" }), 2, 18, -14, 0, 7, 2.3 }, { two("horn"), 3, 0, 0, 7, 7, 2.9 }, { two("club"), 2, 0, 0, 0, 2.5, 3.7 } },
		look = { turn = 20, dip = 12, quick = 6, shy = 15 },
	},
} :: { [string]: Kind }

return Will

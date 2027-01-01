--!strict
-- Purpose: the five leviathans: which sea, how long, where they can be hurt, what they ask, how they strike, what is left of them.
-- Dependencies: none. Zone places are studs behind the head (at), to starboard (side) and above the water (up).
-- Public: Data.Order, Data.Kinds[id], Data.ofRegion(region) -> kind?
--
-- length and girth are hers in full; real = studs of a very long body that exist as parts, the rest is only the shadow under the water or the ice.
-- room = how far off she keeps from the ship; every distance of a hunt grows with it.
-- A zone is open "always", "slack" (while she lies tired on the surface), "strike" (while she winds up a blow, and the seconds after it while she is still down) or
-- after `needs` zones of the group `after` are broken. `heart` zones kill. body: "serpent" follows its own head,
-- "island" is one stiff piece, "ring" never leaves its place.

export type Zone = { id: string, group: string, at: number, side: number, up: number, down: number?, size: { number }, hp: number, open: string, after: string?, needs: number?, heart: boolean?, weak: { [string]: number }? }
export type Attack = { id: string, kind: string, near: number, far: number, windup: number, rest: number, reach: number, amount: number, push: number?, hold: number?, wave: { kind: string, radius: number, height: number, speed: number?, spin: number? }?, group: string?, arm: { number }?, tell: string }
export type Kind = { id: string, name: string, title: string, region: string, length: number, body: string, girth: number, real: number?, room: number, speed: number, turn: number, depth: number, ride: number, question: string, ask: { [string]: any }, zones: { Zone }, attacks: { Attack }, gift: string, parts: { string }, bone: string, holes: { zones: { Zone }, off: number, far: number, feelers: number }? }

local function pairsOf(list: { Zone }, id: string, group: string, n: number, from: number, step: number, side: number, up: number, size: { number }, hp: number, weak: any?, down: number?)
	for i = 1, n do
		for _, s in { 1, -1 } do
			table.insert(list, { id = id .. i .. (s > 0 and "R" or "L"), group = group, at = from + (i - 1) * step, side = side * s, up = up, down = down, size = size, hp = hp, open = "always", weak = weak })
		end
	end
end
local function ring(list: { Zone }, id: string, group: string, n: number, radius: number, up: number, size: { number }, hp: number, open: string, weak: any?)
	for i = 1, n do
		local a = (i - 1) / n * math.pi * 2
		table.insert(list, { id = id .. i, group = group, at = math.cos(a) * radius, side = math.sin(a) * radius, up = up, size = size, hp = hp, open = open, weak = weak })
	end
end

-- Places are measured on the approved game models as she stands over a ship. Her head is hundreds of studs up then, so
-- what bows can reach is where she leaves the water, and what she brings down: `down` is the height for the seconds after a blow and while she lies tired.
local lotan: { Zone } = {}
pairsOf(lotan, "limb", "limb", 6, 620, 90, 200, 62, { 60, 150, 60 }, 260)
pairsOf(lotan, "mouth", "mouth", 2, -160, 170, 90, 700, { 70, 120, 130 }, 340, nil, 45)
table.insert(lotan, { id = "seam", group = "seam", at = 320, side = 0, up = 760, down = 150, size = { 160, 70, 420 }, hp = 900, open = "strike" })
table.insert(lotan, { id = "heart", group = "heart", at = 860, side = 0, up = 420, down = 90, size = { 140, 110, 180 }, hp = 1900, open = "slack", after = "limb", needs = 5, heart = true })

local kishar: { Zone } = {}
pairsOf(kishar, "knee", "knee", 4, 60, 520, 1080, 60, { 140, 260, 140 }, 420, { ram = 1.5 }) -- the shins, where they leave the water
table.insert(kishar, { id = "crest", group = "face", at = 40, side = 0, up = 620, down = 150, size = { 240, 170, 160 }, hp = 700, open = "always" })
table.insert(kishar, { id = "claw", group = "claw", at = -900, side = -60, up = 960, down = 90, size = { 260, 180, 460 }, hp = 1200, open = "always", weak = { fire = 1.3 } })
table.insert(kishar, { id = "heart", group = "heart", at = 520, side = 0, up = 560, down = 130, size = { 220, 160, 260 }, hp = 3600, open = "strike", after = "claw", needs = 1, heart = true })

-- the same where her living body carries them (LeviathanLivingKishar): her place is then the middle of her shell, and she keeps her face to the ship
local kisharAlive: { Zone } = {}
for i, foot in { { 885, 1187 }, { 300, 1332 }, { -360, 1303 }, { -1030, 1042 } } do
	for _, s in { 1, -1 } do
		table.insert(kisharAlive, { id = "knee" .. i .. (s > 0 and "R" or "L"), group = "knee", at = -foot[1], side = foot[2] * s, up = 60, size = { 230, 260, 230 }, hp = 420, open = "always", weak = { ram = 1.5 } })
	end
end
table.insert(kisharAlive, { id = "crest", group = "face", at = -820, side = 0, up = 640, down = 330, size = { 420, 260, 260 }, hp = 700, open = "always" })
table.insert(kisharAlive, { id = "claw", group = "claw", at = -1290, side = -365, up = 1230, down = 130, size = { 420, 300, 560 }, hp = 1200, open = "always", weak = { fire = 1.3 } })
table.insert(kisharAlive, { id = "heart", group = "heart", at = -800, side = 0, up = 480, down = 150, size = { 260, 200, 260 }, hp = 3600, open = "strike", after = "claw", needs = 1, heart = true }) -- behind the doors of her mouth

local shaqum: { Zone } = {}
pairsOf(shaqum, "leg", "leg", 7, 840, 50, 130, 40, { 70, 60, 40 }, 210) -- the bristled feet of the rings that stand in the ice
pairsOf(shaqum, "sickle", "sickle", 1, -110, 0, 140, 760, { 90, 130, 300 }, 400, { ram = 1.5 }, 40)
for i = 1, 5 do -- he is blind and hears with these
	table.insert(shaqum, { id = "feeler" .. i, group = "feeler", at = -420, side = (i - 3) * 190, up = 640, down = 24, size = { 60, 60, 260 }, hp = 180, open = "always", weak = { fire = 2 } })
end
table.insert(shaqum, { id = "heart", group = "heart", at = 330, side = 0, up = 1000, down = 80, size = { 130, 110, 200 }, hp = 2100, open = "slack", after = "feeler", needs = 4, heart = true })

-- the same zones where his living body carries them (LeviathanLivingShaqum): his place is then his hole, the head hangs 35 lengths before it
local shaqumAlive: { Zone } = {}
pairsOf(shaqumAlive, "leg", "leg", 7, 1130, 25, 130, 40, { 70, 60, 40 }, 210) -- the feet of the arch that breaks out of the ice behind him
pairsOf(shaqumAlive, "sickle", "sickle", 1, -1060, 0, 200, 640, { 90, 130, 300 }, 400, { ram = 1.5 }, 40)
for i = 1, 5 do
	table.insert(shaqumAlive, { id = "feeler" .. i, group = "feeler", at = -1020, side = (i - 3) * 190, up = 900, down = 40, size = { 60, 60, 260 }, hp = 180, open = "always", weak = { fire = 2 } })
end
table.insert(shaqumAlive, { id = "heart", group = "heart", at = -560, side = 0, up = 1000, down = 150, size = { 130, 110, 200 }, hp = 2100, open = "slack", after = "feeler", needs = 4, heart = true })

local nuru: { Zone } = {}
pairsOf(nuru, "lantern", "lantern", 1, -780, 0, 620, 1100, { 150, 190, 150 }, 480, nil, 90)
pairsOf(nuru, "eye", "eye", 1, 66, 0, 200, 190, { 60, 110, 110 }, 420, nil)
pairsOf(nuru, "arm", "arm", 3, -240, -190, 300, 50, { 150, 150, 190 }, 240) -- where they leave the water
table.insert(nuru, { id = "shell", group = "shell", at = 420, side = 0, up = 230, size = { 700, 460, 620 }, hp = 1600, open = "always", weak = { fire = 1.25 } })
table.insert(nuru, { id = "heart", group = "heart", at = 330, side = 0, up = 200, size = { 260, 220, 260 }, hp = 3400, open = "always", after = "shell", needs = 1, heart = true })

-- the same where her living body carries them (LeviathanLivingNuru): her place is then the middle of her shell, and she keeps her face to the ship
local nuruAlive: { Zone } = {}
pairsOf(nuruAlive, "lantern", "lantern", 1, -1010, 0, 780, 520, { 220, 300, 220 }, 480, nil, 100)
pairsOf(nuruAlive, "eye", "eye", 1, -225, 0, 190, 215, { 110, 130, 110 }, 420, nil)
for i, q in { { 750, 360, 660, 560 }, { 690, 900, 420, 870 }, { 190, 710, -130, 760 } } do -- where they leave the water: the right one, the left one
	for k, s in { "R", "L" } do
		table.insert(nuruAlive, { id = "arm" .. i .. s, group = "arm", at = -q[k * 2 - 1], side = q[k * 2] * (k == 1 and 1 or -1), up = 190, size = { 220, 330, 220 }, hp = 240, open = "always" })
	end
end
table.insert(nuruAlive, { id = "shell", group = "shell", at = 110, side = 0, up = 480, size = { 700, 620, 620 }, hp = 1600, open = "always", weak = { fire = 1.25 } })
table.insert(nuruAlive, { id = "heart", group = "heart", at = 60, side = 0, up = 330, size = { 260, 220, 260 }, hp = 3400, open = "always", after = "shell", needs = 1, heart = true })

local labbu: { Zone } = {}
ring(labbu, "stone", "stone", 8, 520, 120, { 150, 420, 150 }, 480, "always", { ram = 1.6 })
ring(labbu, "feeler", "feeler", 8, 400, 20, { 60, 70, 190 }, 165, "always", nil) -- the legs of her mouth
table.insert(labbu, { id = "throat", group = "heart", at = 0, side = 0, up = -40, size = { 640, 120, 640 }, hp = 3800, open = "strike", heart = true, weak = { fire = 1.6 } })

local Data = {}
Data.Order = { "Kishar", "Lotan", "Shaqum", "Nuru", "Labbu" }
Data.Kinds = {
	Kishar = {
		id = "Kishar", name = "Kishar", title = "The Drowned Shore", region = "orchard", length = 4300, body = "island", girth = 1100, room = 760, speed = 85, turn = 0.14, depth = 900, ride = 0,
		-- with the living body she walks the sea floor, in any direction, and always faces the ship. room = studs she keeps; speed, haste, spin as in LeviathanLivingKishar; land = where a blow comes down: ahead of her middle, and to her left; back, long = the shell to stand on
		strides = { zones = kisharAlive, room = 1700, far = 2200, speed = 162, haste = 255, spin = 0.34, drift = 0.1, set = 1.45, reach = 360, back = -1000, long = 1700, land = { claw = { 1960, 190 }, stamp = { 1410, 510 } } },
		question = "What will you take?", ask = { kind = "give" }, zones = kishar, gift = "reef", bone = "KisharHeartBone",
		parts = { "ShoreShellPlating", "DrownedBell" },
		attacks = {
			{ id = "stamp", kind = "wave", near = 0, far = 1500, windup = 3.4, rest = 7, reach = 420, amount = 190, push = 18, group = "knee", wave = { kind = "ring", radius = 130, height = 22, speed = 80 }, tell = "A leg as thick as a tower lifts out of the water." },
			{ id = "tilt", kind = "wave", near = 0, far = 1600, windup = 4.2, rest = 9, reach = 560, amount = 230, push = 24, wave = { kind = "hollow", radius = 480, height = 30 }, tell = "The whole shore leans towards you." },
			{ id = "claw", kind = "ram", near = 0, far = 1500, windup = 3.8, rest = 8, reach = 230, amount = 300, push = 26, group = "claw", wave = { kind = "ring", radius = 150, height = 26, speed = 85 }, tell = "The great claw opens over the masts." },
		},
	},
	Lotan = {
		id = "Lotan", name = "Lotan", title = "The Thunder's Coil", region = "storm", length = 6000, body = "serpent", girth = 350, real = 3000, room = 480, speed = 110, turn = 0.30, depth = 420, ride = 0,
		question = "Will you turn?", ask = { kind = "headon", need = 6, angle = 28 }, zones = lotan, gift = "thunder", bone = "LotanHeartBone",
		parts = { "StormLimbBows", "CoilKeel" },
		attacks = {
			{ id = "bolt", kind = "fire", near = 0, far = 1400, windup = 3.2, rest = 6, reach = 70, amount = 210, group = "limb", tell = "Her raised limbs drink the lightning." },
			{ id = "coil", kind = "grip", near = 0, far = 900, windup = 5.4, rest = 9, reach = 115, amount = 130, hold = 0.65, tell = "Her back rises on both sides of the ship." },
			{ id = "ram", kind = "ram", near = 0, far = 1600, windup = 3.4, rest = 7, reach = 120, amount = 270, push = 28, wave = { kind = "ring", radius = 120, height = 22, speed = 85 }, tell = "Her sails fold flat and her head goes back." },
			{ id = "tail", kind = "tail", near = 0, far = 1100, windup = 5.2, rest = 6, reach = 115, amount = 170, push = 20, wave = { kind = "ring", radius = 90, height = 16, speed = 80 }, tell = "Her tail stands out of the sea beside you." },
		},
	},
	Shaqum = {
		id = "Shaqum", name = "Shaqum", title = "The White Silence", region = "north", length = 22000, body = "serpent", girth = 250, real = 3000, room = 460, speed = 95, turn = 0.28, depth = 330, ride = 0,
		question = "Can you be quiet?", ask = { kind = "quiet", need = 16, noise = 0.45 }, zones = shaqum, gift = "echo", bone = "ShaqumHeartBone",
		holes = { zones = shaqumAlive, off = 1050, far = 1650, feelers = 1020 }, -- with the living body he never swims about while he is up: he stays in one hole and comes up in another. off = studs from the ship, far = when he changes, feelers = how far before the hole they are
		parts = { "SilentTusk", "HushHideSails" },
		attacks = {
			{ id = "sickles", kind = "ram", near = 0, far = 1500, windup = 3.0, rest = 8, reach = 170, amount = 310, push = 24, group = "sickle", splash = true, tell = "The sickles open, turned towards the last sound." },
			{ id = "breach", kind = "wave", near = 0, far = 1200, windup = 3.6, rest = 9, reach = 420, amount = 210, push = 26, wave = { kind = "ring", radius = 150, height = 24, speed = 80 }, tell = "The ice lifts." },
			{ id = "feelers", kind = "grip", near = 0, far = 900, windup = 4.2, rest = 7, reach = 190, amount = 140, push = 14, hold = 0.45, group = "feeler", tell = "Pale feelers come up on both sides of the hull." },
		},
	},
	Nuru = {
		id = "Nuru", name = "Nuru", title = "The Drowning Lantern", region = "south", length = 1900, body = "island", girth = 900, room = 620, speed = 72, turn = 0.18, depth = 700, ride = 0,
		-- with the living body she drifts, in any direction, and always faces the ship: the same words as for Kishar
		strides = { zones = nuruAlive, room = 1450, far = 1750, speed = 110, haste = 250, spin = 0.3, drift = 0.14, set = 1.2, reach = 400, back = -420, long = 1000, land = { arms = { 1440, 45 }, lure = { 1420, 5 } } },
		question = "What are you following?", ask = { kind = "away", need = 12, angle = 100 }, zones = nuru, gift = "harbour", bone = "NuruHeartBone",
		parts = { "DrownedLantern", "ShellRudder" },
		attacks = {
			{ id = "arms", kind = "grip", near = 0, far = 1400, windup = 2.8, rest = 7, reach = 210, amount = 150, hold = 0.6, group = "arm", splash = true, tell = "Lights run up the arms beside you." },
			{ id = "drown", kind = "wave", near = 0, far = 1500, windup = 3.8, rest = 9, reach = 480, amount = 200, push = 16, wave = { kind = "hollow", radius = 420, height = 36 }, tell = "The harbour lights go out." },
			{ id = "lure", kind = "tail", near = 0, far = 1500, windup = 2.6, rest = 6, reach = 180, amount = 160, push = 18, group = "lantern", splash = true, tell = "One lantern swings back like a mace." },
		},
	},
	Labbu = {
		id = "Labbu", name = "Labbu", title = "The Ring of Stones", region = "reefs", length = 1500, body = "ring", girth = 0, room = 900, speed = 0, turn = 0, depth = 460, ride = 0,
		question = "Will you leave in time?", ask = { kind = "leave", radius = 1400, time = 30 }, zones = labbu, gift = "ring", bone = "LabbuHeartBone",
		parts = { "WhirlKeel", "StandingTooth" },
		attacks = {
			{ id = "drink", kind = "jaw", near = 0, far = 1700, windup = 6.5, rest = 8, reach = 520, amount = 320, wave = { kind = "hollow", radius = 1000, height = 130, spin = 2.2 }, tell = "She drinks. The sea turns towards her." },
			{ id = "stones", kind = "jaw", near = 0, far = 620, windup = 2.8, rest = 6, reach = 560, amount = 220, group = "stone", splash = true, tell = "The stones bend inwards." },
			{ id = "feeler", kind = "tail", near = 0, far = 1200, windup = 2.6, rest = 5, reach = 170, amount = 130, push = 16, hold = 0.35, group = "feeler", arm = { 650, 740 }, tell = "A leg as long as the ship reaches over the rim." },
		},
	},
} :: { [string]: Kind }

function Data.ofRegion(region: string): Kind?
	for _, id in Data.Order do
		if Data.Kinds[id].region == region then
			return Data.Kinds[id]
		end
	end
	return nil
end

return Data

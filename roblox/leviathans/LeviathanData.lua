--!strict
-- Purpose: the five leviathans: which sea, how long, where they can be hurt, what they ask, how they strike, what is left of them.
-- Dependencies: none. Zone places are studs behind the head (at), to starboard (side) and above the water (up).
-- Public: Data.Order, Data.Kinds[id], Data.ofRegion(region) -> kind?
--
-- A zone is open "always", "slack" (while she lies tired on the surface), "strike" (while she winds up a blow) or
-- after `needs` zones of the group `after` are broken. `heart` zones kill. body: "serpent" follows its own head,
-- "island" is one stiff piece, "ring" never leaves its place.

export type Zone = { id: string, group: string, at: number, side: number, up: number, size: { number }, hp: number, open: string, after: string?, needs: number?, heart: boolean?, weak: { [string]: number }? }
export type Attack = { id: string, kind: string, near: number, far: number, windup: number, rest: number, reach: number, amount: number, push: number?, hold: number?, wave: { kind: string, radius: number, height: number, speed: number?, spin: number? }?, group: string?, tell: string }
export type Kind = { id: string, name: string, title: string, region: string, length: number, body: string, girth: number, speed: number, turn: number, depth: number, ride: number, question: string, ask: { [string]: any }, zones: { Zone }, attacks: { Attack }, gift: string, parts: { string }, bone: string }

local function pairsOf(list: { Zone }, id: string, group: string, n: number, from: number, step: number, side: number, up: number, size: { number }, hp: number, weak: any?)
	for i = 1, n do
		for _, s in { 1, -1 } do
			table.insert(list, { id = id .. i .. (s > 0 and "R" or "L"), group = group, at = from + (i - 1) * step, side = side * s, up = up, size = size, hp = hp, open = "always", weak = weak })
		end
	end
end
local function ring(list: { Zone }, id: string, group: string, n: number, radius: number, up: number, size: { number }, hp: number, open: string, weak: any?)
	for i = 1, n do
		local a = (i - 1) / n * math.pi * 2
		table.insert(list, { id = id .. i, group = group, at = math.cos(a) * radius, side = math.sin(a) * radius, up = up, size = size, hp = hp, open = open, weak = weak })
	end
end

local lotan: { Zone } = {}
pairsOf(lotan, "limb", "limb", 6, 90, 56, 16, 62, { 14, 120, 14 }, 260)
pairsOf(lotan, "mouth", "mouth", 2, -18, 16, 12, 14, { 12, 30, 24 }, 340)
table.insert(lotan, { id = "seam", group = "seam", at = 210, side = 0, up = 26, size = { 40, 14, 190 }, hp = 900, open = "strike" })
table.insert(lotan, { id = "heart", group = "heart", at = 170, side = 0, up = 30, size = { 26, 18, 40 }, hp = 1900, open = "slack", after = "limb", needs = 5, heart = true })

local kishar: { Zone } = {}
pairsOf(kishar, "knee", "knee", 4, 110, 130, 170, 40, { 60, 90, 60 }, 420, { ram = 1.5 })
table.insert(kishar, { id = "crest", group = "face", at = -10, side = 0, up = 120, size = { 90, 60, 60 }, hp = 700, open = "always" })
table.insert(kishar, { id = "tower", group = "tower", at = 330, side = 20, up = 210, size = { 40, 120, 40 }, hp = 1200, open = "always", weak = { fire = 1.3 } })
table.insert(kishar, { id = "heart", group = "heart", at = 330, side = 0, up = 120, size = { 40, 40, 40 }, hp = 3600, open = "always", after = "tower", needs = 1, heart = true })

local shaqum: { Zone } = {}
pairsOf(shaqum, "leg", "leg", 7, 0, 18, 42, 30, { 22, 90, 18 }, 210)
table.insert(shaqum, { id = "tusk", group = "tusk", at = -70, side = 0, up = 40, size = { 24, 24, 130 }, hp = 800, open = "always", weak = { ram = 1.5 } })
table.insert(shaqum, { id = "dish", group = "dish", at = 60, side = 0, up = 190, size = { 110, 90, 30 }, hp = 900, open = "always", weak = { fire = 2 } })
table.insert(shaqum, { id = "heart", group = "heart", at = 150, side = 0, up = 110, size = { 50, 40, 60 }, hp = 2100, open = "slack", after = "dish", needs = 1, heart = true })

local nuru: { Zone } = {}
pairsOf(nuru, "lantern", "lantern", 1, -120, 0, 90, 60, { 30, 40, 30 }, 480)
pairsOf(nuru, "eye", "eye", 1, 10, 0, 46, 80, { 26, 26, 26 }, 420)
table.insert(nuru, { id = "shell", group = "shell", at = 150, side = 0, up = 150, size = { 90, 80, 60 }, hp = 1600, open = "always", weak = { fire = 1.25 } })
table.insert(nuru, { id = "heart", group = "heart", at = 190, side = 0, up = 110, size = { 44, 40, 50 }, hp = 3400, open = "always", after = "shell", needs = 1, heart = true })

local labbu: { Zone } = {}
ring(labbu, "stone", "stone", 13, 118, 70, { 34, 150, 34 }, 300, "always", { ram = 1.6 })
ring(labbu, "feeler", "feeler", 5, 260, 8, { 26, 18, 120 }, 260, "always", nil)
table.insert(labbu, { id = "throat", group = "heart", at = 0, side = 0, up = -10, size = { 110, 40, 110 }, hp = 3800, open = "strike", heart = true, weak = { fire = 1.6 } })

local Data = {}
Data.Order = { "Kishar", "Lotan", "Shaqum", "Nuru", "Labbu" }
Data.Kinds = {
	Kishar = {
		id = "Kishar", name = "Kishar", title = "The Drowned Shore", region = "orchard", length = 750, body = "island", girth = 260, speed = 34, turn = 0.10, depth = 170, ride = 0,
		question = "What will you take?", ask = { kind = "give" }, zones = kishar, gift = "reef", bone = "KisharHeartBone",
		parts = { "ShoreShellPlating", "DrownedBell" },
		attacks = {
			{ id = "stamp", kind = "wave", near = 0, far = 420, windup = 3.4, rest = 7, reach = 260, amount = 190, push = 16, group = "knee", wave = { kind = "ring", radius = 60, height = 16, speed = 60 }, tell = "A leg as thick as a tower lifts out of the water." },
			{ id = "tilt", kind = "wave", near = 0, far = 600, windup = 4.2, rest = 9, reach = 340, amount = 230, push = 22, wave = { kind = "hollow", radius = 240, height = 20 }, tell = "The whole shore leans towards you." },
			{ id = "feelers", kind = "grip", near = 0, far = 260, windup = 2.6, rest = 8, reach = 110, amount = 120, hold = 0.5, tell = "Roots crawl out from under the beach." },
		},
	},
	Lotan = {
		id = "Lotan", name = "Lotan", title = "The Thunder's Coil", region = "storm", length = 1200, body = "serpent", girth = 52, speed = 74, turn = 0.42, depth = 112, ride = 12,
		question = "Will you turn?", ask = { kind = "headon", need = 6, angle = 28 }, zones = lotan, gift = "thunder", bone = "LotanHeartBone",
		parts = { "StormLimbBows", "CoilKeel" },
		attacks = {
			{ id = "bolt", kind = "fire", near = 0, far = 520, windup = 2.8, rest = 6, reach = 45, amount = 210, group = "limb", tell = "Her raised limbs drink the lightning." },
			{ id = "coil", kind = "grip", near = 0, far = 240, windup = 3.0, rest = 9, reach = 90, amount = 130, hold = 0.65, tell = "Her back rises on both sides of the ship." },
			{ id = "ram", kind = "ram", near = 160, far = 700, windup = 2.4, rest = 7, reach = 60, amount = 260, push = 26, tell = "Her crest folds flat and she comes straight at you." },
			{ id = "tail", kind = "tail", near = 0, far = 420, windup = 2.6, rest = 6, reach = 100, amount = 170, push = 18, wave = { kind = "ring", radius = 45, height = 12, speed = 70 }, tell = "Her tail stands out of the sea behind you." },
		},
	},
	Shaqum = {
		id = "Shaqum", name = "Shaqum", title = "The White Silence", region = "north", length = 730, body = "serpent", girth = 80, speed = 58, turn = 0.30, depth = 140, ride = 0,
		question = "Can you be quiet?", ask = { kind = "quiet", need = 16, noise = 0.45 }, zones = shaqum, gift = "echo", bone = "ShaqumHeartBone",
		parts = { "SilentTusk", "HushHideSails" },
		attacks = {
			{ id = "tusk", kind = "ram", near = 100, far = 640, windup = 3.0, rest = 8, reach = 70, amount = 300, push = 24, group = "tusk", tell = "The tusk lies level with the water, pointing at the last sound." },
			{ id = "breach", kind = "wave", near = 0, far = 360, windup = 3.6, rest = 9, reach = 220, amount = 210, push = 26, wave = { kind = "ring", radius = 70, height = 20, speed = 62 }, tell = "The ice lifts." },
			{ id = "legs", kind = "grip", near = 0, far = 220, windup = 2.4, rest = 7, reach = 90, amount = 140, hold = 0.45, group = "leg", tell = "Fourteen pale legs open under the bow." },
		},
	},
	Nuru = {
		id = "Nuru", name = "Nuru", title = "The Drowning Lantern", region = "south", length = 710, body = "island", girth = 120, speed = 40, turn = 0.24, depth = 200, ride = 0,
		question = "What are you following?", ask = { kind = "away", need = 12, angle = 100 }, zones = nuru, gift = "harbour", bone = "NuruHeartBone",
		parts = { "DrownedLantern", "ShellRudder" },
		attacks = {
			{ id = "arms", kind = "grip", near = 0, far = 330, windup = 2.6, rest = 7, reach = 110, amount = 150, hold = 0.6, tell = "Lights run up the arms beside you." },
			{ id = "drown", kind = "wave", near = 0, far = 420, windup = 3.8, rest = 9, reach = 230, amount = 200, push = 14, wave = { kind = "hollow", radius = 200, height = 26 }, tell = "The harbour lights go out." },
			{ id = "lure", kind = "tail", near = 80, far = 560, windup = 2.2, rest = 6, reach = 90, amount = 160, push = 14, group = "lantern", tell = "One lantern swings back like a mace." },
		},
	},
	Labbu = {
		id = "Labbu", name = "Labbu", title = "The Ring of Stones", region = "reefs", length = 300, body = "ring", girth = 0, speed = 0, turn = 0, depth = 60, ride = 0,
		question = "Will you leave in time?", ask = { kind = "leave", radius = 420, time = 20 }, zones = labbu, gift = "ring", bone = "LabbuHeartBone",
		parts = { "WhirlKeel", "StandingTooth" },
		attacks = {
			{ id = "drink", kind = "jaw", near = 0, far = 520, windup = 6.5, rest = 8, reach = 130, amount = 320, wave = { kind = "hollow", radius = 320, height = 34, spin = 2.2 }, tell = "She drinks. The sea turns towards her." },
			{ id = "stones", kind = "jaw", near = 0, far = 190, windup = 2.6, rest = 6, reach = 150, amount = 220, group = "stone", tell = "The stones bend inwards." },
			{ id = "feeler", kind = "tail", near = 120, far = 460, windup = 2.4, rest = 5, reach = 90, amount = 130, push = 16, hold = 0.35, group = "feeler", tell = "A feeler as long as the ship lifts out of the reef." },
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

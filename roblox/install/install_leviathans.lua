-- Elysium: Leviathans installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[LeviathansInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
local RENEW = '[ElysiumLeviathans]'
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the leviathans' folder in ReplicatedStorage; its children are the modules (LeviathanConfig, LeviathanData, LeviathanItems, LeviathanHunt, SeaFavour, LeviathanClient).
-- Dependencies: none.
-- Public: nothing of its own; require the child you need.
return {}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.LeviathanConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number of the mark, the hunt, the carcass and the sea goddess's favour (data only).
-- Dependencies: none, so the server, the client and the offline tests read the same table.
-- Public: the table below. Lengths in studs, times in seconds.
local C = {}

C.Tick = 0.1 -- seconds between two thoughts of a leviathan
C.MaxHunts = 3 -- at once on one server

C.Mark = {
	Deep = 0.55, -- Sea.deepness from which she notices a captain
	Need = 40, -- seconds in her own waters before the hush begins
	Quick = 18, -- the same for a captain she has refused, one who is already marked, or one at the heart of her realm
	Far = 150, -- the same in the open deep between the realms: time enough to cross a lane
	Own = 0.3, -- Sea.deepness that is enough inside her own border
	Reach = 1600, -- ships this close belong to the same hunt as onlookers and witnesses
}
C.Stage = { hush = 16, mark = 12, shadow = 45, measure = 34, slack = 28, slackAgain = 40, carcass = 480 }
C.Shelf = { Deep = 0.12, Longest = 240, Forget = 900 } -- hold the shelf until the tide turns, at most Longest
C.Realm = { Border = 350, Chase = 1500, Turn = 40, Yield = 6 } -- studs past the border before it counts as left; studs beyond it, and seconds out there, after which she turns back; seconds in the Storm Sovereign's water until she yields
C.Notice = { Loud = 0.62, Quicken = 1.8 } -- noise that cuts the shadow short, and by how much

C.Hit = {
	Closed = 0.08, -- share of a hit on a shut zone
	Broken = 0.25, -- share of a hit on a broken zone that still reaches the heart's strength
	Tire = 1 / 32, -- tiredness a second on a harpoon line
	Rest = 1 / 90, -- and what she wins back without one
	TireBreak = 0.22, -- tiredness from a broken zone
	Edge = 0.7, -- share of a blow lost at the edge of its reach
	Longest = 4000, -- more than this in one hit is a mistake or a cheat
}
C.Low = 3.5 -- seconds a blow leaves her down at the water, where bows reach her
C.Lure = 2400 -- studs from which she turns to a light, a sound or burning oil
C.Pull = { hunt = 0.7, slack = 0.12, other = 0.35 } -- how hard she hauls on a harpoon line, 0..1
C.Rage = { { left = 0.33, rest = 0.62 }, { left = 0.66, rest = 0.8 } } -- the less heart left, the shorter her rests

C.Carcass = { Shares = 8, Free = 5, Reach = 60 }

C.Favour = {
	Tiers = { -- lowest points for each step
		{ id = "refused", name = "Refused", from = -math.huge }, { id = "trespassing", name = "Trespassing", from = -250 },
		{ id = "unmet", name = "Unmet", from = 0 }, { id = "notrefused", name = "Not refused", from = 60 },
		{ id = "acknowledged", name = "Acknowledged", from = 600 }, { id = "known", name = "Known by name", from = 2000 },
	},
	Unmet = 3, -- where everyone begins
	Low = -1000, High = 6000,
	Deed = { offering = 15, letgo = 80, words = 60, silent = -200, waste = -90, slain = 120, heart = 500, crossed = -20, name_returned = 10, offering_robbed = -60 },
	OfferingRest = 1200, -- one offering counts in this time
	Names = { Most = 6, Rest = 3600 }, -- this many returned names count in this time, so nobody farms them
	Carry = { boon = 3, skill = 2, leave = 1, trophy = 1, gift = 1 }, -- one of each from the leviathans, whoever gave it
	LetGoPeace = 1800, -- seconds that sea leaves the captain alone
	SlainPeace = 3600,
}
-- Her blessing is the only time she shows herself, and she stays in the sea: the swimmer goes to her.
C.Bless = {
	Deep = 0.3, -- Sea.deepness she needs
	Under = 10, -- studs below the surface
	Seconds = 14, -- how long the swimmer is hers; nothing can hurt them meanwhile
	Clear = 900, -- no hunt this close
}
C.Standing = { heart = 400, pristane = 600, witnessed = 250 } -- with the bloc sirens_end and House Pristane
C.Offerings = { "PathCoin", "Ration", "WhaleOil" } -- what the sea takes, first one carried
C.Rail = { Hold = 2.5, Reach = 45 } -- seconds to cut a share, studs from the heart
C.Net = { Asks = 4, Interest = 6000 }

-- What a blow touches (LeviathanHitbox): solid shapes on the bones, then the water they throw up.
C.Living = { Up = 9.5, Back = 18, Hole = 8, Leap = 13, Free = { Lotan = { tail = 5.7, coil = 8.1, bolt = 3.5 } }, Squeeze = { { 1.1, 6 }, { 2.2, -6 } }, Lift = { coil = { radius = 210, height = 18, late = 3, long = 6.4 }, tail = { radius = 260, height = 9, late = 1, long = 4 } }, Ring = { stones = { radius = 190, height = 30, speed = 130, long = 9, late = 0 }, drink = { radius = 260, height = 15, speed = 70, long = 12, late = 2.5 } }, Gone = 1, Burst = 3.5, Bulge = { radius = 170, height = 16 }, Wave = { radius = 110, height = 13, speed = 85 }, Drag = { radius = 120, height = 7 } } -- seconds a living body needs to rise, and to dive, swim round and rise again after a blow; for one who lives in holes: to come up in the next one (for the ring: to go down and open elsewhere), to be gone from the last, and from the order to break out of the next; seconds until the serpent can strike again after a blow she gives standing, seconds after the coil shut and how hard it heels the ship over, the sea that lifts the ship between her backs and over her tail; the water that lifts over him first, the wave he leaves, and how far the feelers draw a hull down
C.Contact = {
	Beam = 24, Length = 90, -- a hull that doesn't say how big it is
	Core = 0.85, -- of a limb's thickness: fins, hair and spines brush past, the hard middle strikes
	Step = 1 / 60, -- seconds between two looks at a moving shape
	Wide = 260, -- studs round the warning in which her body can still touch something
	High = 40, Under = 80, -- thrown water reaches this high and this deep
	Water = 0.5, -- share of the push in the water a solid part throws up. It wounds nobody: only the limb does
	Person = { Down = 1.9, Up = 1.2, Radius = 1.1 }, -- the body that is struck, from the root (HITBOX-RULES.md: 0.9 and 0.2 for lag)
	Body = 0.25, BodyMost = 80, -- somebody in the water: share of the blow, and no more than this
	Throw = 2.2, -- how hard thrown water pushes somebody swimming
}

return C
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.LeviathanData', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.LeviathanItems', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what is cut from a leviathan: common salvage, five heart-bones, ten great ship parts, in ItemData's item shape.
-- Dependencies: none. ItemData merges .Items (patch marker [ElysiumLeviathans]), so inventory, F2 and GiveItem see them by themselves.
-- Public: .Items { [itemId] = def }, .Fittings { [itemId] = { slot, stats } } (slots and stats are ShipConfig's), .share(kind, n) -> { { id, count } }.

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local M = {}
M.Items = {} :: { [string]: any }
M.Fittings = {} :: { [string]: { slot: string, stats: { [string]: number }, from: string } }

local function material(id: string, name: string, rarity: string, icon: string, color: string, weight: number, desc: string)
	M.Items[id] = { name = name, kind = "material", rarity = rarity, stack = 20, weight = weight, icon = icon, iconColor = hex(color), caption = "Salvage", desc = desc }
end
-- Rib, fin, vertebra, sinew and tusk are the names ShipConfig.Upgrades already asks for.
material("LeviathanRib", "Leviathan Rib", "rare", "charm", "#A9A28A", 6, "Pale, curved and lighter than it should be. The bone-shipwrights build hulls inside such ribs.")
material("LeviathanVertebra", "Leviathan Vertebra", "rare", "charm", "#B6AE97", 5, "One joint of a back that carried weather on it.")
material("LeviathanFin", "Leviathan Fin", "rare", "roll", "#86A0AA", 3, "A sheet of cold skin on fine bones. It fills with wind like canvas and does not tear.")
material("LeviathanSinew", "Leviathan Sinew", "rare", "roll", "#7D7053", 2, "Strung in a rib bow it never tires.")
material("LeviathanTusk", "Leviathan Tusk", "legendary", "charm", "#E7E3DA", 8, "Mounted under a bow it opens a hull like a door.")
material("LeviathanHide", "Leviathan Hide", "rare", "roll", "#39422F", 4, "Olive black. Water runs off it as if it were still in a hurry to go home.")
material("SeamPlate", "Seam-plate", "rare", "charm", "#A9D6DE", 1.5, "One of the oval plates along her side. In the dark a thin cold light still walks round its edge.")

local function heart(id: string, whose: string, color: string)
	M.Items[id] = {
		name = "Heart-bone of " .. whose, kind = "material", rarity = "unique", stack = 1, weight = 10, icon = "charm", iconColor = hex(color), caption = "Heart-bone",
		desc = "It is still warm, and it still answers the tide. Siren's End would honour it. So would the sea. Not both.",
	}
end
heart("KisharHeartBone", "Kishar", "#8D9A72")
heart("LotanHeartBone", "Lotan", "#C9D2FF")
heart("ShaqumHeartBone", "Shaqum", "#E7EEF0")
heart("NuruHeartBone", "Nuru", "#E0C08A")
heart("LabbuHeartBone", "Labbu", "#A3826F")

local function part(id: string, name: string, from: string, slot: string, stats: { [string]: number }, color: string, desc: string)
	M.Items[id] = { name = name, kind = "material", rarity = "legendary", stack = 1, weight = 20, icon = "charm", iconColor = hex(color), caption = "Great ship part", desc = desc }
	M.Fittings[id] = { slot = slot, stats = stats, from = from }
end
part("ShoreShellPlating", "Shore-shell Plating", "Kishar", "plating", { hullHealth = 1.25, speed = 0.96 }, "#6F7A5E", "Shell from the drowned shore, thick as a wall. Hull +25%, speed -4%.")
part("DrownedBell", "Drowned Bell", "Kishar", "figurehead", { waveDamage = 0.80 }, "#7FB09A", "It rings by itself before a great wave. Waves hurt the hull 20% less.")
part("StormLimbBows", "Storm-limb Bows", "Lotan", "bows", { reload = 0.85, damage = 1.08 }, "#86A0AA", "Bow arms from the limbs that drank lightning. Reload 15% faster, damage +8%.")
part("CoilKeel", "Coil Keel", "Lotan", "keel", { turn = 1.14, slopePull = 0.85 }, "#39422F", "A keel cut from her back. Turns 14% better, loses less speed uphill.")
part("SilentTusk", "Silent Sickle", "Shaqum", "ram", { ram = 1.35 }, "#E7EEF0", "It goes in without a sound. Ramming +35%.")
part("HushHideSails", "Hush-hide Sails", "Shaqum", "sails", { noise = 0.60 }, "#C9CED2", "White sails that do not flap. Heard 40% less.")
part("DrownedLantern", "Drowned Lantern", "Nuru", "lantern", { brace = 1.15, noise = 0.85 }, "#E0C08A", "One of her harbour lights. The crew braces 15% better by it.")
part("ShellRudder", "Shell Rudder", "Nuru", "rudder", { turn = 1.20 }, "#A3826F", "It remembers which way the water goes. Turns 20% better.")
part("WhirlKeel", "Whirl Keel", "Labbu", "keel", { accel = 1.18 }, "#7D5557", "Grooved by a thousand years of whirlpools. Gathers speed 18% faster.")
part("StandingTooth", "Standing Tooth", "Labbu", "ram", { ram = 1.20, hullHealth = 1.08 }, "#8D8D86", "A standing stone that was never a stone. Ramming +20%, hull +8%.")

-- Eight shares, best ones first, so five are worth taking and three are greed.
local SHARES = {
	{ { "PART1", 1 }, { "SeamPlate", 2 } }, { { "LeviathanRib", 2 }, { "LeviathanHide", 2 } }, { { "PART2", 1 }, { "LeviathanSinew", 1 } },
	{ { "LeviathanTusk", 1 }, { "LeviathanHide", 2 } }, { { "LeviathanVertebra", 2 }, { "LeviathanFin", 2 } }, { { "LeviathanRib", 1 }, { "LeviathanHide", 2 } },
	{ { "LeviathanSinew", 2 } }, { { "LeviathanFin", 1 }, { "SeamPlate", 1 } },
}
M.Shares = #SHARES

function M.share(kind: any, n: number): { { id: string, count: number } }
	local out = {}
	for _, s in SHARES[n] or {} do
		local id: any = s[1]
		id = id == "PART1" and kind.parts[1] or id == "PART2" and kind.parts[2] or id
		table.insert(out, { id = id, count = s[2] :: any })
	end
	return out
end

return M
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.LeviathanBoxes', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: hitboxes on the bones that strike, baked by model/lowpoly/boxes.py from the movements (do not edit). Read by LeviathanHitbox.
-- frames: thirty a second from `from` seconds before the blow lands; six numbers a box: one end x y z, the other end x y z.
return {
	rate = 30,
	Lotan = { from = -0.3, till = 0.4, bones = { "Head", "Jaw", "S00", "S01", "S02", "S03" }, radius = { 140, 117, 134, 139, 158, 166 }, reach = 451, frames = {
		{ -110, 695, 179, -94, 439, -29, -110, 634, 171, -112, 315, 222, -111, 702, 182, -114, 791, 262, -115, 793, 260, -121, 884, 339, -118, 879, 344, -116, 958, 434, -111, 949, 441, -100, 1010, 544 },
		{ -100, 639, 125, -83, 379, -78, -100, 578, 118, -103, 260, 176, -100, 646, 128, -105, 736, 207, -106, 738, 205, -112, 830, 282, -109, 826, 287, -109, 907, 375, -105, 899, 382, -96, 965, 482 },
		{ -90, 580, 70, -72, 317, -128, -89, 519, 64, -93, 203, 128, -90, 588, 72, -95, 679, 150, -96, 681, 148, -102, 774, 224, -100, 770, 228, -101, 854, 314, -97, 847, 320, -91, 917, 418 },
		{ -79, 521, 13, -60, 253, -179, -79, 460, 8, -84, 145, 80, -79, 529, 15, -85, 621, 92, -86, 623, 90, -92, 717, 165, -90, 714, 168, -92, 799, 252, -89, 793, 258, -85, 866, 353 },
		{ -69, 463, -44, -49, 190, -229, -68, 401, -47, -74, 87, 29, -69, 471, -41, -75, 564, 34, -75, 565, 32, -82, 660, 106, -81, 657, 109, -84, 745, 191, -81, 739, 197, -78, 815, 289 },
		{ -58, 406, -99, -38, 129, -277, -58, 344, -100, -62, 26, -46, -59, 413, -96, -65, 508, -23, -65, 509, -24, -72, 605, 48, -71, 602, 51, -75, 691, 131, -72, 686, 137, -71, 765, 227 },
		{ -49, 351, -151, -27, 70, -323, -48, 290, -151, -51, -32, -119, -49, 359, -149, -55, 454, -77, -56, 456, -78, -63, 552, -8, -62, 550, -4, -66, 640, 74, -64, 636, 79, -64, 717, 167 },
		{ -39, 300, -200, -18, 14, -364, -39, 239, -198, -39, -84, -188, -40, 308, -198, -46, 405, -127, -47, 406, -129, -54, 504, -60, -53, 501, -56, -57, 593, 21, -55, 589, 26, -57, 673, 111 },
		{ -31, 253, -245, -9, -37, -401, -31, 192, -242, -29, -131, -252, -31, 261, -243, -38, 359, -174, -38, 360, -175, -46, 459, -108, -45, 457, -104, -49, 549, -29, -48, 546, -24, -50, 632, 60 },
		{ -23, 212, -285, -2, -82, -433, -24, 151, -280, -19, -171, -311, -24, 220, -283, -31, 319, -215, -31, 320, -217, -38, 420, -151, -37, 417, -147, -42, 511, -73, -41, 508, -69, -44, 596, 13 },
		{ -17, 176, -319, 5, -123, -459, -17, 115, -313, -10, -204, -365, -17, 184, -318, -24, 284, -252, -24, 285, -253, -32, 385, -189, -31, 383, -185, -36, 478, -112, -35, 475, -108, -39, 564, -28 },
		{ -12, 145, -349, 8, -158, -480, -12, 84, -341, -4, -231, -413, -12, 153, -348, -19, 254, -283, -19, 255, -285, -26, 356, -221, -25, 354, -218, -30, 450, -146, -30, 447, -143, -34, 538, -64 },
		{ -8, 118, -374, 10, -188, -497, -9, 57, -364, 0, -256, -442, -8, 126, -373, -14, 228, -310, -15, 228, -311, -21, 331, -249, -21, 329, -246, -26, 426, -176, -26, 424, -173, -30, 516, -96 },
		{ -6, 93, -396, 10, -216, -512, -7, 33, -385, 0, -282, -457, -6, 101, -395, -11, 204, -333, -11, 205, -334, -17, 308, -274, -17, 306, -270, -22, 404, -201, -22, 402, -199, -27, 496, -124 },
		{ -5, 71, -415, 9, -240, -524, -6, 11, -402, 0, -304, -471, -5, 79, -414, -10, 183, -353, -10, 183, -354, -14, 287, -294, -14, 285, -291, -19, 384, -223, -19, 382, -221, -24, 477, -148 },
		{ -5, 51, -433, 7, -263, -536, -5, -9, -419, -1, -325, -484, -5, 59, -432, -8, 162, -371, -8, 163, -372, -12, 267, -312, -12, 265, -309, -17, 365, -243, -17, 364, -241, -22, 460, -169 },
		{ -5, 31, -448, 4, -283, -547, -6, -28, -433, -3, -345, -498, -5, 39, -447, -8, 143, -387, -8, 144, -388, -11, 248, -328, -11, 246, -325, -15, 346, -260, -16, 345, -258, -21, 442, -188 },
		{ -7, 13, -463, 0, -303, -558, -7, -47, -447, -6, -363, -511, -7, 21, -462, -9, 124, -401, -8, 125, -402, -10, 229, -342, -11, 227, -340, -14, 328, -275, -15, 327, -273, -20, 425, -204 },
		{ -9, -5, -477, -4, -321, -572, -9, -65, -461, -9, -381, -527, -9, 3, -476, -9, 106, -415, -9, 106, -415, -9, 210, -355, -10, 209, -353, -13, 310, -288, -14, 309, -287, -19, 408, -219 },
		{ -11, -23, -490, -8, -339, -587, -11, -82, -475, -12, -398, -545, -11, -15, -489, -11, 88, -428, -10, 88, -428, -9, 192, -367, -11, 191, -365, -13, 292, -301, -14, 291, -300, -18, 390, -232 },
		{ -14, -40, -503, -12, -355, -602, -13, -100, -488, -16, -414, -564, -14, -32, -502, -12, 70, -440, -12, 70, -440, -10, 173, -378, -11, 172, -377, -12, 274, -313, -14, 273, -312, -18, 373, -245 },
		{ -17, -58, -516, -17, -372, -617, -16, -117, -501, -20, -430, -582, -17, -50, -515, -14, 52, -452, -13, 53, -452, -10, 155, -389, -12, 154, -388, -12, 255, -324, -14, 255, -323, -17, 355, -257 },
	} },
	Kishar = { from = -0.3, till = 0.2, bones = { "ArmRC", "ArmRD" }, radius = { 129, 128 }, reach = 1241, frames = {
		{ 660, 313, -840, 76, -48, -1160, 383, 256, -985, -78, 205, -1215 },
		{ 662, 310, -836, 81, -54, -1157, 386, 251, -983, -73, 193, -1215 },
		{ 664, 306, -832, 85, -61, -1154, 389, 246, -980, -68, 181, -1214 },
		{ 667, 303, -828, 90, -68, -1150, 393, 240, -978, -62, 168, -1214 },
		{ 670, 299, -824, 95, -76, -1146, 396, 235, -975, -56, 154, -1213 },
		{ 672, 294, -819, 100, -84, -1142, 400, 229, -971, -49, 139, -1212 },
		{ 675, 290, -815, 106, -92, -1137, 404, 223, -968, -42, 124, -1211 },
		{ 678, 285, -810, 112, -101, -1132, 408, 216, -965, -35, 109, -1209 },
		{ 681, 281, -805, 117, -110, -1127, 413, 210, -961, -27, 93, -1207 },
		{ 684, 276, -800, 123, -118, -1122, 417, 203, -957, -20, 78, -1205 },
		{ 686, 272, -795, 128, -126, -1117, 421, 197, -954, -13, 63, -1202 },
		{ 689, 268, -791, 133, -134, -1112, 424, 191, -950, -6, 49, -1200 },
		{ 691, 264, -786, 138, -141, -1107, 428, 186, -947, 0, 37, -1197 },
		{ 693, 261, -782, 142, -147, -1103, 431, 181, -944, 5, 26, -1194 },
		{ 695, 258, -779, 145, -152, -1099, 433, 177, -941, 10, 17, -1192 },
		{ 697, 256, -776, 148, -157, -1096, 436, 174, -938, 14, 9, -1190 },
	} },
	Shaqum = { from = -0.3, till = 0.45, bones = { "SickleBigL", "SickleBigR", "SickleSmallL", "SickleSmallR", "SickleBigLTip", "SickleBigRTip", "SickleSmallLTip", "SickleSmallRTip", "Head" }, radius = { 74, 74, 37, 37, 45, 45, 23, 23, 159 }, reach = 496, frames = {
		{ -191, 689, -112, -391, 508, -292, 82, 660, -74, 287, 440, -196, -150, 668, -45, -239, 536, -148, 21, 650, -22, 91, 496, -107, -391, 508, -292, -73, 251, -396, 287, 440, -196, -27, 240, -395, -239, 536, -148, -106, 417, -201, 91, 496, -107, -58, 419, -189, -56, 749, -30, -28, 699, -160 },
		{ -191, 645, -147, -370, 448, -332, 82, 618, -110, 268, 387, -243, -150, 624, -80, -227, 487, -184, 22, 607, -57, 82, 451, -145, -370, 448, -332, -23, 221, -408, 268, 387, -243, -75, 217, -422, -227, 487, -184, -83, 377, -227, 82, 451, -145, -75, 385, -220, -55, 706, -65, -27, 656, -196 },
		{ -190, 600, -183, -346, 388, -372, 83, 574, -146, 247, 334, -290, -149, 580, -116, -215, 436, -220, 22, 564, -93, 72, 405, -184, -346, 388, -372, 26, 194, -417, 247, 334, -290, -122, 198, -445, -215, 436, -220, -60, 338, -253, 72, 405, -184, -93, 350, -251, -55, 662, -102, -27, 611, -232 },
		{ -190, 554, -220, -321, 328, -412, 84, 529, -183, 224, 281, -337, -148, 535, -153, -201, 386, -256, 23, 519, -130, 62, 359, -223, -321, 328, -412, 72, 173, -425, 224, 281, -337, -166, 182, -466, -201, 386, -256, -38, 300, -278, 62, 359, -223, -110, 316, -281, -55, 617, -139, -27, 565, -269 },
		{ -189, 508, -256, -294, 270, -449, 84, 484, -220, 201, 229, -383, -147, 489, -189, -187, 335, -292, 24, 474, -166, 52, 313, -262, -294, 270, -449, 112, 156, -430, 201, 229, -383, -205, 169, -483, -187, 335, -292, -16, 264, -302, 52, 313, -262, -125, 282, -310, -54, 572, -176, -26, 520, -306 },
		{ -189, 464, -290, -267, 216, -484, 85, 442, -255, 178, 181, -424, -147, 445, -223, -174, 288, -325, 25, 432, -201, 42, 270, -298, -267, 216, -484, 146, 142, -435, 178, 181, -424, -237, 157, -497, -174, 288, -325, 3, 231, -325, 42, 270, -298, -139, 250, -337, -54, 529, -211, -26, 476, -341 },
		{ -188, 423, -322, -244, 167, -514, 86, 402, -287, 159, 139, -461, -146, 405, -255, -162, 245, -356, 26, 392, -233, 35, 230, -331, -244, 167, -514, 170, 130, -441, 159, 139, -461, -260, 145, -509, -162, 245, -356, 19, 200, -346, 35, 230, -331, -148, 220, -363, -53, 489, -244, -25, 435, -373 },
		{ -187, 385, -351, -225, 125, -541, 87, 366, -316, 144, 101, -493, -145, 368, -284, -152, 207, -383, 27, 356, -262, 29, 194, -360, -225, 125, -541, 188, 118, -449, 144, 101, -493, -276, 132, -521, -152, 207, -383, 31, 173, -366, 29, 194, -360, -155, 191, -385, -53, 453, -273, -25, 398, -402 },
		{ -187, 352, -376, -209, 88, -564, 88, 335, -342, 133, 68, -520, -144, 335, -309, -143, 173, -406, 28, 324, -288, 26, 162, -385, -209, 88, -564, 199, 106, -458, 133, 68, -520, -287, 117, -533, -143, 173, -406, 40, 148, -384, 26, 162, -385, -159, 165, -406, -52, 420, -299, -24, 366, -428 },
		{ -186, 322, -398, -197, 57, -583, 89, 307, -364, 125, 39, -543, -143, 306, -331, -136, 143, -427, 29, 296, -310, 24, 134, -407, -197, 57, -583, 208, 92, -469, 125, 39, -543, -293, 101, -544, -136, 143, -427, 47, 125, -400, 24, 134, -407, -161, 140, -424, -51, 392, -321, -23, 337, -450 },
		{ -185, 297, -417, -188, 30, -600, 90, 283, -383, 120, 14, -563, -142, 281, -350, -131, 118, -444, 31, 272, -329, 23, 110, -425, -188, 30, -600, 213, 79, -479, 120, 14, -563, -296, 85, -556, -131, 118, -444, 53, 105, -415, 23, 110, -425, -162, 117, -441, -51, 368, -341, -23, 312, -469 },
		{ -184, 275, -433, -182, 7, -615, 91, 262, -400, 117, -7, -579, -140, 260, -366, -126, 96, -459, 32, 252, -345, 24, 89, -441, -182, 7, -615, 217, 66, -489, 117, -7, -579, -298, 69, -566, -126, 96, -459, 57, 88, -428, 24, 89, -441, -162, 97, -455, -50, 346, -357, -22, 290, -485 },
		{ -183, 256, -446, -177, -13, -627, 92, 244, -413, 116, -25, -592, -139, 241, -379, -123, 77, -471, 33, 234, -358, 25, 71, -454, -177, -13, -627, 220, 53, -499, 116, -25, -592, -299, 53, -576, -123, 77, -471, 61, 72, -439, 25, 71, -454, -161, 78, -468, -49, 328, -370, -21, 272, -499 },
		{ -182, 240, -457, -173, -29, -637, 93, 229, -424, 116, -41, -603, -138, 226, -390, -120, 61, -482, 34, 219, -369, 26, 55, -465, -173, -29, -637, 223, 41, -507, 116, -41, -603, -299, 39, -585, -120, 61, -482, 63, 59, -448, 26, 55, -465, -159, 62, -478, -48, 313, -382, -20, 256, -510 },
		{ -181, 227, -466, -170, -43, -645, 94, 217, -434, 116, -54, -611, -137, 213, -399, -117, 48, -490, 35, 206, -379, 28, 43, -473, -170, -43, -645, 225, 31, -515, 116, -54, -611, -298, 26, -593, -117, 48, -490, 66, 48, -456, 28, 43, -473, -157, 48, -487, -48, 300, -391, -19, 243, -519 },
		{ -180, 216, -473, -168, -55, -652, 95, 206, -441, 117, -64, -619, -136, 201, -406, -115, 37, -497, 36, 195, -386, 30, 32, -481, -168, -55, -652, 226, 22, -522, 117, -64, -619, -297, 15, -599, -115, 37, -497, 68, 39, -462, 30, 32, -481, -155, 36, -495, -47, 289, -399, -19, 232, -526 },
		{ -179, 206, -479, -166, -64, -658, 96, 197, -447, 119, -73, -625, -135, 192, -412, -112, 28, -503, 37, 186, -392, 32, 23, -486, -166, -64, -658, 228, 14, -527, 119, -73, -625, -296, 6, -605, -112, 28, -503, 70, 31, -467, 32, 23, -486, -153, 26, -501, -46, 280, -405, -18, 223, -532 },
		{ -178, 198, -484, -165, -72, -662, 97, 189, -452, 120, -81, -629, -134, 184, -417, -110, 20, -508, 38, 179, -397, 34, 15, -491, -165, -72, -662, 229, 7, -532, 120, -81, -629, -295, -2, -610, -110, 20, -508, 72, 25, -471, 34, 15, -491, -151, 17, -507, -45, 272, -410, -17, 215, -537 },
		{ -177, 192, -488, -164, -79, -666, 98, 183, -456, 121, -87, -633, -133, 178, -421, -108, 14, -511, 39, 172, -401, 36, 8, -495, -164, -79, -666, 230, 1, -535, 121, -87, -633, -294, -9, -614, -108, 14, -511, 74, 19, -474, 36, 8, -495, -150, 9, -511, -44, 266, -413, -16, 209, -541 },
		{ -176, 186, -491, -162, -84, -669, 99, 178, -459, 122, -93, -636, -132, 172, -424, -106, 8, -514, 40, 167, -404, 38, 3, -498, -162, -84, -669, 231, -4, -538, 122, -93, -636, -293, -15, -617, -106, 8, -514, 76, 15, -476, 38, 3, -498, -148, 3, -515, -43, 261, -417, -15, 204, -544 },
		{ -176, 182, -493, -161, -89, -672, 100, 173, -462, 123, -97, -639, -132, 168, -426, -105, 4, -516, 41, 162, -407, 39, -2, -501, -161, -89, -672, 232, -9, -541, 123, -97, -639, -292, -20, -620, -105, 4, -516, 77, 12, -478, 39, -2, -501, -146, -2, -518, -42, 256, -419, -14, 199, -547 },
		{ -175, 178, -495, -160, -92, -674, 101, 169, -463, 124, -101, -641, -131, 164, -428, -103, 0, -518, 42, 159, -408, 41, -6, -502, -160, -92, -674, 233, -12, -542, 124, -101, -641, -291, -24, -622, -103, 0, -518, 79, 9, -479, 41, -6, -502, -145, -7, -520, -41, 252, -421, -13, 195, -549 },
		{ -174, 175, -497, -159, -95, -676, 102, 166, -465, 125, -104, -643, -130, 161, -430, -101, -3, -520, 43, 155, -410, 42, -9, -504, -159, -95, -676, 234, -15, -544, 125, -104, -643, -290, -27, -624, -101, -3, -520, 81, 7, -479, 42, -9, -504, -143, -11, -522, -40, 249, -422, -12, 192, -550 },
	} },
	Nuru = { from = -0.3, till = 0.2, bones = { "Arm1_4", "Arm1_5", "Arm1_6", "Arm1_8", "Arm1_9", "Arm2_4", "Arm3_4", "Arm3_5", "Arm3_6", "Arm3_7", "Arm4_4", "Arm4_5", "Arm4_6", "Arm4_7", "Arm5_4", "Arm5_5", "Arm5_6", "Arm6_4", "Arm6_5", "Arm6_6", "Arm7_4", "Arm7_5", "Arm7_6", "Arm7_7", "Arm7_8" }, radius = { 97, 92, 89, 88, 62, 90, 93, 81, 77, 75, 97, 87, 79, 88, 100, 100, 85, 89, 84, 67, 94, 92, 90, 79, 94 }, reach = 1343, frames = {
		{ -134, 75, -374, -199, 118, -601, -202, 84, -557, -234, 179, -788, -202, 178, -723, -113, 394, -836, -94, 453, -1004, -30, 677, -1129, -97, 638, -1109, -41, 837, -1007, -679, 97, -127, -883, 137, -210, -9, -78, -406, 19, -98, -592, 47, -78, -588, 225, 25, -608, 218, 18, -663, 401, 121, -702, 388, 132, -728, 563, 264, -742, -726, -40, -40, -967, -57, -120, -962, -53, -122, -1193, -9, -235, -1186, -5, -235, -1348, 110, -414, -1340, 100, -417, -1385, 245, -649, -369, -50, -482, -546, -68, -707, -544, -59, -712, -667, 8, -967, -654, 30, -968, -679, 232, -1193, -683, -58, 193, -867, -51, 285, -861, -39, 298, -896, 72, 487, -908, 67, 485, -888, 181, 682, -501, -59, -257, -742, -86, -390, -745, -85, -396, -966, -98, -573, -959, -93, -588, -1083, -29, -844, -1112, -29, -833, -1209, 91, -1091, -1214, 78, -1096, -1234, 206, -1366 },
		{ -130, 75, -363, -196, 117, -590, -198, 82, -543, -234, 171, -775, -209, 164, -711, -134, 377, -839, -97, 392, -1006, -15, 567, -1187, -86, 551, -1138, -16, 748, -1040, -680, 97, -128, -884, 137, -211, -9, -79, -408, 20, -98, -594, 50, -77, -590, 228, 27, -607, 221, 20, -665, 403, 124, -706, 391, 136, -732, 564, 270, -748, -726, -40, -40, -968, -57, -120, -962, -53, -122, -1193, -8, -235, -1186, -4, -236, -1348, 111, -415, -1340, 101, -418, -1384, 246, -650, -370, -50, -483, -547, -68, -708, -544, -59, -713, -668, 8, -968, -655, 31, -969, -679, 232, -1194, -682, -58, 193, -867, -51, 285, -860, -39, 298, -896, 72, 487, -908, 67, 485, -888, 181, 682, -501, -59, -257, -742, -86, -390, -745, -85, -396, -965, -98, -573, -959, -93, -587, -1083, -28, -844, -1112, -29, -832, -1208, 92, -1090, -1214, 79, -1095, -1233, 207, -1365 },
		{ -128, 75, -357, -194, 117, -584, -195, 81, -534, -234, 167, -767, -212, 157, -703, -149, 368, -840, -100, 334, -1006, -6, 423, -1236, -73, 449, -1167, 9, 644, -1075, -680, 96, -129, -884, 137, -213, -9, -79, -410, 21, -98, -596, 53, -75, -592, 230, 29, -606, 224, 22, -667, 406, 127, -711, 393, 139, -736, 565, 275, -755, -727, -40, -41, -968, -57, -121, -963, -53, -122, -1194, -8, -235, -1187, -4, -236, -1348, 112, -416, -1339, 102, -419, -1384, 247, -651, -371, -51, -483, -548, -68, -708, -545, -59, -714, -668, 8, -968, -655, 31, -969, -680, 232, -1195, -682, -57, 193, -867, -50, 285, -860, -39, 298, -896, 72, 487, -908, 67, 485, -889, 181, 681, -500, -59, -257, -741, -86, -390, -744, -85, -395, -965, -98, -573, -959, -93, -587, -1083, -28, -843, -1111, -29, -832, -1208, 92, -1090, -1213, 80, -1094, -1233, 208, -1364 },
		{ -128, 75, -358, -194, 117, -585, -195, 81, -535, -234, 168, -768, -212, 159, -703, -148, 372, -837, -101, 316, -1009, -3, 350, -1252, -59, 329, -1198, 38, 524, -1123, -681, 96, -130, -885, 137, -214, -9, -80, -413, 22, -98, -598, 55, -74, -594, 233, 31, -606, 227, 25, -669, 408, 129, -715, 395, 143, -740, 565, 281, -762, -727, -40, -41, -968, -57, -121, -963, -52, -122, -1194, -7, -236, -1187, -3, -237, -1347, 112, -417, -1339, 103, -420, -1383, 248, -652, -371, -51, -484, -548, -68, -709, -545, -60, -714, -669, 9, -969, -656, 31, -970, -681, 232, -1195, -682, -57, 194, -867, -50, 285, -860, -39, 298, -896, 71, 487, -908, 66, 485, -889, 181, 681, -500, -59, -257, -741, -86, -390, -744, -85, -395, -965, -98, -572, -958, -93, -587, -1083, -28, -843, -1111, -28, -831, -1208, 93, -1089, -1213, 80, -1093, -1232, 209, -1363 },
		{ -137, 75, -379, -201, 118, -606, -204, 85, -564, -233, 183, -794, -200, 190, -724, -112, 413, -823, -89, 303, -1060, 19, 213, -1283, -45, 191, -1225, 71, 389, -1210, -682, 96, -131, -885, 137, -215, -9, -80, -415, 23, -97, -601, 58, -72, -596, 235, 33, -605, 230, 27, -672, 410, 132, -720, 397, 147, -744, 566, 286, -769, -728, -40, -41, -969, -57, -121, -964, -52, -123, -1194, -7, -236, -1187, -3, -238, -1347, 113, -418, -1339, 104, -421, -1382, 249, -653, -372, -51, -484, -549, -68, -710, -546, -60, -715, -670, 9, -970, -657, 31, -971, -681, 232, -1196, -682, -57, 194, -866, -50, 286, -860, -39, 298, -896, 71, 487, -909, 66, 484, -889, 181, 681, -500, -59, -257, -741, -86, -390, -744, -85, -395, -965, -98, -572, -958, -93, -586, -1082, -28, -842, -1111, -28, -830, -1207, 94, -1088, -1212, 81, -1092, -1232, 210, -1362 },
		{ -145, 75, -400, -208, 120, -626, -212, 90, -593, -227, 205, -816, -185, 222, -741, -83, 444, -827, -80, 261, -1093, 21, 96, -1272, -40, 86, -1226, 111, 178, -1375, -682, 96, -132, -886, 138, -216, -9, -81, -417, 24, -97, -603, 60, -71, -598, 237, 35, -605, 233, 29, -674, 412, 135, -725, 399, 151, -748, 566, 291, -776, -728, -40, -41, -969, -57, -121, -964, -52, -123, -1195, -7, -237, -1188, -2, -238, -1347, 114, -418, -1339, 104, -422, -1382, 250, -653, -372, -52, -485, -549, -69, -710, -547, -60, -715, -670, 9, -970, -658, 30, -972, -682, 232, -1197, -682, -57, 194, -866, -50, 286, -859, -38, 298, -897, 71, 487, -909, 66, 484, -890, 181, 681, -500, -59, -257, -741, -86, -390, -744, -85, -395, -964, -98, -572, -958, -93, -586, -1082, -28, -842, -1110, -28, -830, -1207, 94, -1088, -1212, 81, -1091, -1231, 211, -1361 },
		{ -141, 75, -390, -205, 119, -617, -209, 87, -580, -230, 194, -807, -192, 207, -734, -96, 431, -823, -85, 281, -1078, 18, 135, -1272, -46, 109, -1209, 110, 157, -1371, -683, 96, -133, -886, 138, -217, -9, -81, -419, 24, -97, -605, 63, -69, -600, 239, 37, -605, 236, 32, -676, 413, 137, -730, 401, 154, -753, 566, 296, -783, -729, -40, -41, -970, -57, -122, -965, -52, -123, -1195, -6, -237, -1188, -2, -239, -1347, 115, -419, -1339, 105, -423, -1381, 251, -654, -373, -52, -485, -550, -69, -711, -547, -60, -716, -671, 9, -971, -659, 30, -972, -683, 231, -1198, -681, -57, 194, -866, -49, 286, -859, -38, 298, -897, 72, 487, -909, 66, 484, -890, 181, 681, -500, -59, -257, -741, -86, -390, -743, -85, -395, -964, -98, -572, -957, -93, -586, -1082, -27, -842, -1110, -28, -829, -1207, 95, -1087, -1212, 82, -1090, -1231, 212, -1360 },
		{ -154, 75, -421, -215, 122, -648, -218, 100, -623, -209, 243, -830, -168, 255, -759, -62, 469, -858, -70, 219, -1133, 30, 49, -1309, -24, 42, -1278, 131, 110, -1434, -683, 96, -134, -886, 138, -219, -9, -82, -422, 25, -97, -607, 65, -68, -601, 242, 39, -605, 238, 34, -679, 415, 140, -735, 403, 158, -757, 566, 301, -790, -729, -41, -41, -970, -57, -122, -965, -52, -124, -1196, -6, -238, -1188, -1, -239, -1347, 116, -420, -1339, 106, -423, -1380, 252, -655, -373, -52, -486, -550, -69, -711, -548, -60, -717, -671, 9, -971, -659, 30, -973, -684, 231, -1199, -681, -57, 194, -866, -49, 286, -859, -38, 299, -897, 72, 487, -909, 66, 484, -890, 181, 681, -500, -59, -257, -741, -86, -390, -743, -85, -395, -964, -98, -572, -957, -93, -586, -1082, -27, -841, -1110, -27, -829, -1206, 95, -1086, -1211, 83, -1090, -1230, 213, -1359 },
		{ -158, 75, -430, -218, 124, -657, -219, 105, -636, -199, 261, -832, -161, 268, -767, -57, 475, -883, -65, 200, -1148, 34, 28, -1322, -18, 20, -1296, 139, 80, -1453, -683, 95, -135, -886, 138, -220, -9, -82, -424, 26, -96, -609, 67, -67, -603, 244, 40, -605, 241, 36, -681, 417, 143, -739, 404, 161, -762, 566, 306, -798, -730, -41, -42, -971, -57, -122, -966, -52, -124, -1196, -6, -238, -1189, -1, -240, -1346, 116, -421, -1338, 107, -424, -1379, 253, -656, -374, -52, -486, -551, -69, -711, -548, -60, -717, -672, 9, -972, -660, 30, -974, -685, 231, -1199, -681, -56, 195, -865, -49, 287, -859, -38, 299, -897, 72, 487, -909, 66, 484, -890, 181, 681, -500, -60, -257, -741, -86, -390, -743, -85, -395, -964, -98, -572, -957, -92, -585, -1082, -27, -841, -1109, -27, -829, -1206, 96, -1086, -1211, 83, -1089, -1230, 214, -1358 },
		{ -158, 75, -431, -218, 124, -657, -219, 105, -636, -199, 261, -832, -161, 268, -767, -57, 475, -884, -65, 200, -1148, 34, 28, -1322, -18, 20, -1296, 139, 80, -1453, -684, 95, -136, -886, 138, -221, -9, -82, -426, 27, -96, -611, 69, -65, -605, 246, 42, -605, 243, 38, -684, 418, 145, -744, 406, 165, -766, 566, 311, -805, -730, -41, -42, -971, -57, -122, -966, -52, -124, -1196, -5, -238, -1189, 0, -241, -1346, 117, -422, -1338, 108, -425, -1379, 254, -657, -374, -53, -487, -551, -69, -712, -549, -60, -718, -673, 9, -972, -661, 30, -974, -686, 230, -1200, -681, -56, 195, -865, -48, 287, -858, -38, 299, -896, 72, 488, -908, 66, 484, -891, 181, 681, -500, -60, -257, -741, -86, -390, -743, -85, -395, -964, -98, -572, -957, -92, -585, -1081, -27, -841, -1109, -27, -828, -1205, 96, -1085, -1210, 84, -1088, -1229, 215, -1357 },
		{ -158, 75, -431, -218, 124, -658, -219, 105, -636, -199, 261, -832, -161, 268, -768, -57, 475, -884, -65, 200, -1148, 34, 27, -1322, -18, 20, -1296, 139, 80, -1453, -684, 95, -136, -886, 138, -222, -9, -83, -428, 28, -95, -613, 72, -64, -606, 248, 44, -605, 245, 40, -686, 419, 147, -749, 407, 168, -770, 565, 315, -812, -731, -41, -42, -972, -57, -123, -967, -52, -125, -1197, -5, -239, -1189, 0, -241, -1346, 118, -423, -1338, 109, -426, -1378, 255, -658, -375, -53, -487, -552, -70, -712, -550, -61, -718, -673, 9, -973, -662, 30, -975, -687, 230, -1201, -681, -56, 195, -865, -48, 287, -858, -37, 299, -896, 72, 488, -908, 67, 484, -891, 181, 681, -500, -60, -257, -741, -86, -390, -743, -85, -395, -963, -98, -572, -956, -92, -585, -1081, -27, -841, -1109, -27, -828, -1205, 97, -1085, -1210, 84, -1088, -1229, 216, -1357 },
		{ -158, 75, -431, -218, 124, -658, -219, 105, -636, -199, 262, -832, -161, 268, -768, -57, 475, -884, -65, 200, -1148, 34, 27, -1322, -18, 20, -1296, 139, 79, -1453, -684, 95, -137, -886, 138, -223, -9, -83, -430, 29, -95, -615, 74, -63, -608, 250, 45, -606, 247, 42, -689, 420, 150, -754, 408, 171, -774, 564, 319, -818, -731, -41, -42, -972, -57, -123, -967, -52, -125, -1197, -5, -239, -1190, 1, -242, -1346, 119, -424, -1338, 109, -427, -1377, 256, -659, -375, -53, -487, -552, -70, -713, -550, -61, -719, -674, 9, -973, -663, 30, -975, -688, 230, -1202, -681, -56, 195, -865, -48, 288, -858, -37, 299, -896, 72, 488, -908, 67, 484, -891, 181, 681, -500, -60, -257, -741, -86, -391, -743, -85, -395, -963, -98, -572, -956, -92, -585, -1081, -27, -841, -1108, -27, -828, -1205, 97, -1085, -1210, 85, -1087, -1228, 217, -1356 },
		{ -158, 74, -431, -218, 124, -658, -219, 105, -636, -199, 262, -832, -161, 268, -768, -57, 475, -884, -65, 200, -1149, 34, 27, -1322, -18, 20, -1296, 139, 79, -1453, -684, 95, -138, -886, 138, -224, -9, -83, -432, 30, -94, -616, 75, -61, -609, 251, 47, -607, 249, 44, -691, 421, 152, -758, 409, 174, -779, 564, 323, -825, -732, -41, -42, -972, -58, -123, -968, -52, -125, -1198, -4, -240, -1190, 1, -242, -1346, 120, -424, -1338, 110, -428, -1376, 257, -660, -376, -53, -488, -553, -70, -713, -551, -61, -719, -674, 9, -973, -663, 29, -976, -689, 229, -1202, -681, -56, 196, -865, -48, 288, -858, -37, 300, -896, 72, 488, -908, 67, 485, -891, 181, 681, -500, -60, -258, -741, -87, -391, -742, -85, -395, -963, -98, -572, -956, -92, -585, -1081, -27, -841, -1108, -26, -828, -1205, 97, -1084, -1209, 85, -1087, -1228, 218, -1355 },
		{ -158, 74, -431, -218, 124, -658, -219, 105, -636, -199, 262, -831, -161, 268, -768, -57, 475, -885, -65, 200, -1149, 34, 27, -1322, -18, 20, -1296, 139, 79, -1453, -684, 95, -139, -886, 138, -225, -9, -84, -433, 31, -94, -618, 77, -60, -610, 253, 48, -607, 251, 46, -693, 421, 154, -763, 409, 177, -783, 563, 327, -832, -732, -41, -43, -973, -58, -123, -968, -52, -126, -1198, -4, -240, -1190, 1, -243, -1345, 120, -425, -1338, 111, -429, -1375, 258, -660, -376, -53, -488, -553, -70, -713, -551, -61, -719, -675, 9, -974, -664, 29, -976, -690, 229, -1203, -681, -56, 196, -865, -47, 289, -857, -37, 300, -896, 73, 489, -908, 67, 485, -891, 182, 682, -500, -60, -258, -741, -87, -391, -742, -85, -395, -963, -98, -572, -956, -92, -585, -1081, -27, -841, -1108, -26, -827, -1204, 98, -1084, -1209, 85, -1086, -1227, 219, -1354 },
		{ -158, 74, -431, -218, 124, -658, -219, 105, -636, -198, 262, -831, -161, 268, -768, -57, 475, -885, -65, 200, -1149, 34, 27, -1322, -18, 20, -1296, 139, 79, -1453, -684, 94, -139, -886, 138, -226, -9, -84, -435, 32, -93, -619, 79, -59, -612, 255, 50, -608, 252, 48, -696, 422, 156, -767, 410, 180, -787, 561, 331, -838, -732, -42, -43, -973, -58, -124, -969, -52, -126, -1198, -4, -241, -1191, 2, -244, -1345, 121, -426, -1337, 112, -430, -1375, 259, -661, -377, -54, -488, -554, -70, -714, -552, -61, -720, -676, 9, -974, -665, 29, -976, -691, 228, -1203, -681, -55, 196, -865, -47, 289, -857, -36, 300, -895, 73, 489, -908, 67, 485, -891, 182, 682, -500, -60, -258, -741, -87, -391, -742, -85, -395, -963, -98, -572, -956, -92, -585, -1080, -27, -841, -1108, -26, -827, -1204, 98, -1084, -1209, 86, -1086, -1227, 220, -1354 },
		{ -158, 74, -431, -218, 124, -658, -219, 105, -637, -198, 263, -831, -161, 268, -768, -57, 475, -885, -65, 199, -1149, 34, 27, -1322, -18, 19, -1296, 139, 79, -1453, -684, 94, -140, -885, 138, -227, -9, -84, -436, 33, -93, -621, 80, -58, -613, 256, 51, -609, 254, 49, -698, 422, 158, -771, 410, 183, -791, 560, 334, -844, -733, -42, -43, -974, -58, -124, -969, -52, -126, -1199, -3, -241, -1191, 2, -244, -1345, 122, -427, -1337, 112, -431, -1374, 260, -662, -377, -54, -489, -554, -70, -714, -552, -61, -720, -676, 9, -974, -666, 29, -977, -692, 228, -1204, -681, -55, 196, -865, -47, 290, -857, -36, 301, -895, 73, 490, -908, 67, 485, -891, 182, 682, -500, -60, -258, -741, -87, -391, -742, -85, -395, -963, -98, -573, -955, -92, -585, -1080, -27, -841, -1107, -26, -827, -1204, 99, -1084, -1208, 86, -1085, -1227, 221, -1353 },
	} },
	Labbu = { from = -0.6, till = 0.25, bones = { "Stone1", "Stone2", "Stone3", "Stone4", "Stone5", "Stone6", "Stone7", "Stone8" }, radius = { 198, 182, 226, 197, 209, 187, 145, 181 }, reach = 0, frames = {
		{ -208, -256, -466, -112, 372, -255, -493, -256, -131, -337, 252, -40, -490, -256, 141, -274, 430, 66, -143, -256, 490, -131, 269, 292, 223, -256, 459, 154, 348, 270, 450, -256, 240, 330, 259, 133, 434, -256, -268, 495, 81, -304, 208, -256, -466, 162, 305, -293 },
		{ -208, -256, -466, -112, 371, -254, -493, -256, -131, -335, 252, -39, -490, -256, 141, -272, 429, 65, -143, -256, 490, -131, 269, 291, 223, -256, 459, 154, 348, 269, 450, -256, 240, 329, 258, 132, 434, -256, -268, 494, 82, -304, 208, -256, -466, 161, 305, -291 },
		{ -208, -256, -466, -111, 370, -252, -493, -256, -131, -334, 251, -39, -490, -256, 141, -270, 428, 65, -143, -256, 490, -130, 268, 289, 223, -256, 459, 153, 347, 267, 450, -256, 240, 327, 258, 132, 434, -256, -268, 493, 82, -303, 208, -256, -466, 160, 304, -290 },
		{ -208, -256, -466, -110, 370, -250, -493, -256, -131, -332, 251, -39, -490, -256, 141, -268, 428, 64, -143, -256, 490, -130, 268, 288, 223, -256, 459, 152, 347, 266, 450, -256, 240, 326, 258, 131, 434, -256, -268, 492, 82, -302, 208, -256, -466, 160, 304, -288 },
		{ -208, -256, -466, -109, 369, -248, -493, -256, -131, -330, 250, -38, -490, -256, 141, -266, 427, 64, -143, -256, 490, -130, 267, 286, 223, -256, 459, 151, 347, 264, 450, -256, 240, 325, 257, 130, 434, -256, -268, 491, 83, -302, 208, -256, -466, 159, 303, -286 },
		{ -208, -256, -466, -108, 369, -247, -493, -256, -131, -329, 250, -38, -490, -256, 141, -264, 427, 63, -143, -256, 490, -129, 267, 285, 223, -256, 459, 151, 346, 263, 450, -256, 240, 324, 257, 130, 434, -256, -268, 490, 83, -301, 208, -256, -466, 158, 303, -285 },
		{ -208, -256, -466, -108, 368, -245, -493, -256, -131, -327, 249, -37, -490, -256, 141, -262, 426, 62, -143, -256, 490, -129, 267, 284, 223, -256, 459, 150, 346, 262, 450, -256, 240, 322, 257, 129, 434, -256, -268, 489, 83, -301, 208, -256, -466, 158, 302, -283 },
		{ -208, -256, -466, -107, 367, -243, -493, -256, -131, -326, 249, -37, -490, -256, 141, -260, 425, 62, -143, -256, 490, -128, 266, 282, 223, -256, 459, 149, 345, 260, 450, -256, 240, 321, 256, 128, 434, -256, -268, 489, 84, -300, 208, -256, -466, 157, 302, -281 },
		{ -208, -256, -466, -106, 367, -241, -493, -256, -131, -324, 248, -36, -490, -256, 141, -258, 425, 61, -143, -256, 490, -128, 266, 281, 223, -256, 459, 148, 345, 259, 450, -256, 240, 320, 256, 128, 434, -256, -268, 488, 84, -300, 208, -256, -466, 156, 301, -280 },
		{ -208, -256, -466, -105, 366, -240, -493, -256, -131, -323, 248, -36, -490, -256, 141, -256, 424, 61, -143, -256, 490, -128, 265, 280, 223, -256, 459, 148, 344, 257, 450, -256, 240, 319, 256, 127, 434, -256, -268, 487, 84, -299, 208, -256, -466, 155, 301, -278 },
		{ -208, -256, -466, -105, 365, -238, -493, -256, -131, -321, 247, -36, -490, -256, 141, -254, 423, 60, -143, -256, 490, -127, 265, 278, 223, -256, 459, 147, 344, 256, 450, -256, 240, 317, 255, 126, 434, -256, -268, 486, 84, -299, 208, -256, -466, 155, 300, -276 },
		{ -208, -255, -466, -104, 365, -236, -493, -255, -131, -320, 247, -35, -490, -255, 141, -252, 423, 60, -143, -255, 490, -127, 264, 277, 223, -255, 459, 146, 343, 254, 450, -255, 240, 316, 255, 125, 434, -255, -268, 485, 85, -298, 208, -255, -466, 154, 299, -275 },
		{ -208, -255, -466, -103, 364, -235, -493, -255, -131, -318, 246, -35, -490, -255, 141, -250, 422, 59, -143, -255, 490, -126, 264, 276, 223, -255, 459, 146, 343, 253, 450, -255, 240, 315, 254, 125, 434, -255, -268, 484, 85, -298, 208, -255, -466, 153, 299, -273 },
		{ -208, -255, -466, -103, 363, -233, -493, -255, -131, -316, 246, -34, -490, -255, 141, -248, 421, 58, -143, -255, 490, -126, 263, 274, 223, -255, 459, 145, 342, 251, 450, -255, 240, 313, 254, 124, 434, -255, -268, 483, 85, -297, 208, -255, -466, 152, 298, -271 },
		{ -208, -255, -466, -102, 363, -232, -493, -255, -131, -315, 245, -34, -490, -255, 141, -247, 421, 58, -143, -255, 490, -126, 263, 273, 223, -255, 459, 144, 342, 250, 450, -255, 240, 312, 253, 123, 434, -255, -268, 482, 85, -296, 208, -255, -466, 152, 298, -270 },
		{ -208, -255, -466, -101, 362, -230, -493, -255, -131, -314, 245, -34, -490, -255, 141, -245, 420, 57, -143, -255, 490, -125, 263, 272, 223, -255, 459, 144, 341, 248, 450, -255, 240, 311, 253, 123, 434, -255, -268, 482, 86, -296, 208, -255, -466, 151, 297, -268 },
		{ -208, -255, -466, -101, 362, -229, -493, -255, -131, -312, 244, -33, -490, -255, 141, -243, 419, 57, -143, -255, 490, -125, 262, 271, 223, -255, 459, 143, 341, 247, 450, -255, 240, 309, 253, 122, 434, -255, -268, 481, 86, -295, 208, -255, -466, 150, 297, -267 },
		{ -208, -255, -466, -100, 361, -227, -493, -255, -131, -311, 244, -33, -490, -255, 141, -241, 418, 56, -143, -255, 490, -125, 262, 270, 223, -255, 459, 142, 340, 246, 450, -255, 240, 308, 252, 121, 434, -255, -268, 480, 86, -295, 208, -255, -466, 149, 296, -265 },
		{ -208, -255, -466, -99, 360, -226, -493, -255, -131, -309, 243, -33, -490, -255, 141, -239, 418, 56, -143, -255, 490, -124, 261, 269, 223, -255, 459, 142, 340, 244, 450, -255, 240, 307, 252, 121, 434, -255, -268, 479, 86, -294, 208, -255, -466, 149, 295, -263 },
		{ -208, -255, -466, -99, 360, -224, -493, -255, -131, -308, 243, -32, -490, -255, 141, -237, 417, 55, -143, -255, 490, -124, 261, 268, 223, -255, 459, 141, 339, 243, 450, -255, 240, 305, 251, 120, 434, -255, -268, 478, 86, -294, 208, -255, -466, 148, 295, -262 },
		{ -208, -255, -466, -98, 359, -223, -493, -255, -131, -307, 242, -32, -490, -255, 141, -235, 416, 55, -143, -255, 490, -124, 260, 267, 223, -255, 459, 140, 338, 241, 450, -255, 240, 304, 251, 119, 434, -255, -268, 477, 87, -293, 208, -255, -466, 147, 294, -260 },
		{ -208, -255, -466, -97, 359, -222, -493, -255, -131, -305, 242, -31, -490, -255, 141, -233, 416, 54, -143, -255, 490, -123, 260, 266, 223, -255, 459, 140, 338, 240, 450, -255, 240, 303, 250, 118, 434, -255, -268, 477, 87, -293, 208, -255, -466, 147, 294, -259 },
		{ -208, -255, -466, -97, 358, -221, -493, -255, -131, -304, 241, -31, -490, -255, 141, -231, 415, 54, -143, -255, 490, -123, 260, 265, 223, -255, 459, 139, 337, 239, 450, -255, 240, 301, 250, 118, 434, -255, -268, 476, 87, -292, 208, -255, -466, 146, 293, -257 },
		{ -208, -255, -466, -96, 358, -219, -493, -255, -131, -303, 240, -31, -490, -255, 141, -230, 414, 53, -143, -255, 490, -123, 259, 264, 223, -255, 459, 138, 337, 238, 450, -255, 240, 300, 249, 117, 434, -255, -268, 475, 87, -292, 208, -255, -466, 145, 292, -256 },
		{ -208, -255, -466, -96, 357, -218, -493, -255, -131, -301, 240, -30, -490, -255, 141, -228, 413, 53, -143, -255, 490, -123, 259, 263, 223, -255, 459, 138, 336, 236, 450, -255, 240, 299, 249, 116, 434, -255, -268, 474, 87, -292, 208, -255, -466, 145, 292, -254 },
		{ -208, -255, -466, -95, 356, -217, -493, -255, -131, -300, 239, -30, -490, -255, 141, -226, 413, 52, -143, -255, 490, -122, 259, 262, 223, -255, 459, 137, 336, 235, 450, -255, 240, 297, 248, 116, 434, -255, -268, 474, 88, -291, 208, -255, -466, 144, 291, -253 },
		{ -208, -255, -466, -95, 356, -216, -493, -255, -131, -299, 239, -30, -490, -255, 141, -224, 412, 52, -143, -255, 490, -122, 258, 261, 223, -255, 459, 136, 335, 234, 450, -255, 240, 296, 248, 115, 434, -255, -268, 473, 88, -291, 208, -255, -466, 143, 291, -252 },
	} },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.LeviathanBoxesLive', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: hitboxes on the bones that strike, for the bodies that live, read from LeviathanLiving by model/lowpoly/boxes_live.py (do not edit). Same form as LeviathanBoxes; read by LeviathanHitbox.
return {
	rate = 30,
	Lotan = { from = -0.3, till = 0.4, bones = { "Head", "Jaw", "S00", "S02", "S04" }, radius = { 140, 117, 140, 139, 160 }, reach = 1000, frames = {
		{ -47, 1026, -227, -25, 759, -427, -35, 966, -233, 46, 659, -174, -48, 1033, -224, -44, 1143, -121, -43, 1142, -121, -36, 1246, -13, -29, 1231, -2, -6, 1304, 128 },
		{ -43, 943, -294, -21, 672, -488, -30, 883, -299, 51, 577, -233, -44, 950, -291, -40, 1062, -190, -40, 1062, -190, -34, 1168, -85, -28, 1156, -75, -9, 1237, 50 },
		{ -36, 810, -401, -14, 532, -586, -23, 750, -404, 60, 447, -328, -37, 817, -399, -35, 931, -301, -35, 932, -301, -31, 1042, -200, -26, 1033, -191, -11, 1124, -73 },
		{ -33, 764, -438, -11, 484, -619, -21, 704, -440, 64, 403, -360, -34, 772, -436, -33, 887, -339, -33, 887, -339, -29, 999, -239, -24, 990, -231, -11, 1084, -114 },
		{ -29, 672, -512, -6, 388, -686, -16, 612, -513, 70, 314, -425, -30, 680, -510, -29, 797, -415, -29, 797, -415, -26, 911, -318, -22, 903, -310, -10, 1002, -198 },
		{ -22, 538, -620, 2, 247, -782, -8, 478, -619, 80, 184, -519, -23, 546, -618, -23, 665, -527, -23, 665, -527, -22, 782, -433, -18, 776, -426, -9, 880, -319 },
		{ -20, 495, -655, 5, 202, -813, -6, 435, -652, 83, 143, -549, -21, 503, -652, -21, 623, -563, -21, 623, -563, -20, 741, -470, -16, 735, -463, -8, 842, -358 },
		{ -15, 414, -720, 11, 117, -871, -2, 354, -716, 90, 65, -606, -16, 422, -718, -17, 544, -630, -17, 544, -630, -17, 663, -539, -14, 658, -534, -7, 768, -431 },
		{ -10, 306, -806, 18, 5, -948, 5, 247, -801, 98, -38, -682, -11, 314, -805, -13, 438, -721, -13, 438, -720, -13, 560, -633, -10, 556, -628, -4, 670, -530 },
		{ -8, 275, -832, 21, -28, -970, 6, 215, -825, 101, -68, -703, -9, 283, -830, -11, 407, -747, -11, 407, -747, -11, 530, -661, -9, 526, -656, -4, 641, -560 },
		{ -5, 218, -877, 25, -87, -1009, 10, 159, -869, 106, -121, -742, -6, 226, -875, -9, 353, -795, -9, 353, -794, -9, 477, -711, -7, 474, -706, -3, 591, -613 },
		{ -2, 152, -930, 30, -158, -1053, 13, 93, -921, 108, -193, -805, -4, 160, -929, -6, 288, -851, -6, 288, -851, -6, 415, -771, -4, 412, -767, -1, 532, -677 },
		{ -2, 133, -944, 30, -177, -1065, 13, 74, -935, 105, -219, -834, -3, 141, -943, -5, 270, -867, -5, 270, -866, -6, 397, -787, -4, 395, -784, -1, 516, -695 },
		{ -2, 101, -970, 31, -212, -1084, 13, 42, -959, 95, -264, -899, -3, 109, -968, -5, 239, -894, -4, 239, -893, -5, 367, -816, -3, 365, -813, 0, 488, -727 },
		{ -4, 61, -1000, 28, -254, -1107, 11, 2, -988, 71, -315, -1000, -5, 69, -999, -5, 199, -925, -5, 199, -925, -4, 329, -850, -3, 328, -848, 0, 452, -764 },
		{ -5, 49, -1009, 26, -267, -1114, 10, -9, -996, 60, -326, -1035, -7, 57, -1007, -5, 187, -934, -5, 187, -933, -4, 317, -859, -3, 316, -857, 0, 442, -774 },
		{ -8, 27, -1025, 22, -290, -1127, 7, -31, -1011, 44, -345, -1081, -9, 35, -1023, -6, 165, -950, -6, 165, -949, -4, 295, -875, -3, 295, -874, 0, 421, -792 },
		{ -13, -4, -1046, 14, -322, -1145, 2, -62, -1032, 29, -372, -1118, -14, 4, -1045, -9, 134, -970, -9, 134, -970, -4, 264, -896, -4, 264, -895, 0, 391, -815 },
		{ -15, -13, -1052, 11, -331, -1152, 0, -71, -1039, 25, -381, -1127, -16, -5, -1051, -10, 125, -976, -10, 125, -976, -4, 255, -901, -5, 255, -901, 0, 381, -821 },
		{ -18, -28, -1063, 5, -347, -1162, -4, -87, -1050, 17, -396, -1141, -19, -20, -1062, -12, 109, -986, -12, 109, -986, -5, 238, -911, -5, 238, -911, 0, 365, -831 },
		{ -23, -50, -1078, -4, -368, -1178, -9, -108, -1065, 7, -417, -1158, -23, -42, -1077, -14, 87, -1000, -15, 87, -1000, -6, 216, -923, -7, 215, -923, 0, 342, -842 },
		{ -24, -57, -1083, -7, -375, -1184, -11, -115, -1070, 4, -424, -1164, -25, -49, -1081, -15, 79, -1004, -15, 79, -1004, -6, 208, -927, -7, 208, -927, 1, 334, -846 },
	}, also = { -- her hinder part
	tail = { from = -0.3, till = 0.4, bones = { "S44", "S45", "S46", "S47", "S48", "S49", "S50", "S51" }, radius = { 34, 24, 19, 23, 20, 44, 56, 52 }, reach = 1000, frames = {
		{ 273, -195, -500, 242, -27, -557, 242, -27, -557, 197, 90, -639, 197, 90, -639, 155, 212, -716, 155, 212, -716, 123, 346, -775, 123, 346, -775, 106, 491, -807, 106, 491, -807, 107, 641, -804, 107, 641, -804, 131, 783, -761, 131, 783, -761, 175, 901, -679 },
		{ 273, -195, -500, 239, -30, -562, 239, -30, -562, 190, 80, -652, 190, 80, -652, 142, 191, -741, 142, 191, -741, 103, 317, -812, 103, 317, -812, 78, 458, -857, 78, 458, -857, 71, 607, -869, 71, 607, -869, 86, 754, -842, 86, 754, -842, 124, 882, -773 },
		{ 273, -195, -500, 235, -34, -570, 235, -34, -570, 179, 60, -673, 179, 60, -673, 122, 153, -776, 122, 153, -776, 74, 264, -865, 74, 264, -865, 37, 393, -932, 37, 393, -932, 17, 537, -969, 17, 537, -969, 18, 687, -967, 18, 687, -967, 42, 829, -923 },
		{ 273, -195, -500, 233, -36, -573, 233, -36, -573, 175, 53, -680, 175, 53, -680, 116, 139, -787, 116, 139, -787, 64, 243, -882, 64, 243, -882, 24, 367, -956, 24, 367, -956, -1, 508, -1001, -1, 508, -1001, -5, 658, -1008, -5, 658, -1008, 14, 803, -974 },
		{ 273, -195, -500, 230, -39, -579, 230, -39, -579, 168, 36, -693, 168, 36, -693, 104, 107, -809, 104, 107, -809, 47, 197, -914, 47, 197, -914, -1, 308, -1003, -1, 308, -1003, -35, 441, -1064, -35, 441, -1064, -49, 588, -1090, -49, 588, -1090, -41, 737, -1076 },
		{ 273, -195, -500, 225, -46, -588, 225, -46, -588, 158, 7, -711, 158, 7, -711, 89, 52, -837, 89, 52, -837, 24, 115, -956, 24, 115, -956, -35, 203, -1063, -35, 203, -1063, -81, 317, -1149, -81, 317, -1149, -112, 453, -1205, -112, 453, -1205, -122, 601, -1223 },
		{ 273, -195, -500, 223, -48, -591, 223, -48, -591, 155, -3, -717, 155, -3, -717, 85, 32, -845, 85, 32, -845, 18, 85, -968, 18, 85, -968, -44, 163, -1080, -44, 163, -1080, -95, 269, -1174, -95, 269, -1174, -131, 399, -1239, -131, 399, -1239, -147, 545, -1269 },
		{ 273, -195, -500, 221, -52, -596, 221, -52, -596, 150, -24, -725, 150, -24, -725, 79, -10, -856, 79, -10, -856, 8, 23, -985, 8, 23, -985, -58, 80, -1106, -58, 80, -1106, -117, 167, -1213, -117, 167, -1213, -163, 282, -1298, -163, 282, -1298, -192, 420, -1351 },
		{ 273, -195, -500, 221, -51, -595, 221, -51, -595, 150, -31, -725, 150, -31, -725, 78, -44, -857, 78, -44, -857, 6, -46, -988, 6, -46, -988, -65, -24, -1118, -65, -24, -1118, -132, 28, -1242, -132, 28, -1242, -191, 113, -1350, -191, 113, -1350, -238, 227, -1436 },
		{ 273, -195, -500, 221, -51, -595, 221, -51, -595, 150, -30, -725, 150, -30, -725, 78, -42, -856, 78, -42, -856, 7, -56, -988, 7, -56, -988, -65, -47, -1119, -65, -47, -1119, -134, -7, -1246, -134, -7, -1246, -197, 66, -1361, -197, 66, -1361, -250, 168, -1457 },
		{ 273, -195, -500, 221, -51, -595, 221, -51, -595, 150, -29, -725, 150, -29, -725, 79, -40, -856, 79, -40, -856, 7, -54, -987, 7, -54, -987, -65, -64, -1119, -65, -64, -1119, -136, -52, -1250, -136, -52, -1250, -205, -6, -1375, -205, -6, -1375, -267, 71, -1488 },
		{ 273, -195, -500, 222, -51, -595, 222, -51, -595, 151, -27, -724, 151, -27, -724, 79, -36, -856, 79, -36, -856, 7, -49, -987, 7, -49, -987, -65, -62, -1118, -65, -62, -1118, -136, -67, -1250, -136, -67, -1250, -208, -59, -1381, -208, -59, -1381, -279, -29, -1510 },
		{ 273, -195, -500, 222, -51, -594, 222, -51, -594, 151, -27, -724, 151, -27, -724, 79, -35, -856, 79, -35, -856, 7, -47, -987, 7, -47, -987, -64, -61, -1118, -64, -61, -1118, -136, -68, -1250, -136, -68, -1250, -208, -62, -1381, -208, -62, -1381, -280, -45, -1512 },
		{ 273, -195, -500, 222, -51, -594, 222, -51, -594, 151, -26, -724, 151, -26, -724, 79, -33, -856, 79, -33, -856, 7, -44, -987, 7, -44, -987, -65, -58, -1118, -65, -58, -1118, -136, -68, -1249, -136, -68, -1249, -208, -67, -1381, -208, -67, -1381, -280, -54, -1512 },
		{ 273, -195, -500, 221, -51, -595, 221, -51, -595, 151, -26, -724, 151, -26, -724, 79, -30, -856, 79, -30, -856, 7, -39, -987, 7, -39, -987, -65, -53, -1118, -65, -53, -1118, -136, -66, -1250, -136, -66, -1250, -208, -71, -1381, -208, -71, -1381, -280, -64, -1513 },
		{ 273, -195, -500, 221, -51, -595, 221, -51, -595, 151, -26, -724, 151, -26, -724, 79, -30, -856, 79, -30, -856, 7, -38, -987, 7, -38, -987, -65, -51, -1119, -65, -51, -1119, -136, -64, -1250, -136, -64, -1250, -208, -71, -1381, -208, -71, -1381, -280, -67, -1513 },
		{ 273, -195, -500, 221, -51, -595, 221, -51, -595, 151, -26, -724, 151, -26, -724, 79, -29, -856, 79, -29, -856, 7, -36, -988, 7, -36, -988, -65, -47, -1119, -65, -47, -1119, -137, -61, -1250, -137, -61, -1250, -208, -71, -1381, -208, -71, -1381, -280, -71, -1513 },
		{ 273, -195, -500, 221, -51, -595, 221, -51, -595, 150, -26, -725, 150, -26, -725, 78, -29, -856, 78, -29, -856, 7, -34, -988, 7, -34, -988, -65, -42, -1119, -65, -42, -1119, -137, -55, -1251, -137, -55, -1251, -209, -68, -1382, -209, -68, -1382, -280, -73, -1513 },
		{ 273, -195, -500, 221, -51, -595, 221, -51, -595, 150, -26, -725, 150, -26, -725, 78, -29, -856, 78, -29, -856, 7, -33, -988, 7, -33, -988, -65, -41, -1120, -65, -41, -1120, -137, -53, -1251, -137, -53, -1251, -209, -66, -1382, -209, -66, -1382, -280, -74, -1513 },
		{ 273, -195, -500, 221, -52, -595, 221, -52, -595, 150, -27, -725, 150, -27, -725, 78, -30, -857, 78, -30, -857, 6, -33, -988, 6, -33, -988, -65, -39, -1120, -65, -39, -1120, -137, -50, -1251, -137, -50, -1251, -209, -63, -1382, -209, -63, -1382, -281, -73, -1514 },
		{ 273, -195, -500, 221, -52, -595, 221, -52, -595, 150, -28, -725, 150, -28, -725, 78, -31, -857, 78, -31, -857, 6, -33, -988, 6, -33, -988, -66, -38, -1120, -66, -38, -1120, -137, -46, -1252, -137, -46, -1252, -209, -58, -1383, -209, -58, -1383, -281, -71, -1514 },
		{ 273, -195, -500, 221, -52, -595, 221, -52, -595, 150, -28, -725, 150, -28, -725, 78, -31, -857, 78, -31, -857, 6, -34, -988, 6, -34, -988, -66, -38, -1120, -66, -38, -1120, -137, -45, -1252, -137, -45, -1252, -209, -57, -1383, -209, -57, -1383, -281, -69, -1514 },
	} },
	coil = { from = -0.35, till = 0.6, along = true, bones = { "S35", "S36", "S37", "S38", "S39", "S40", "S42", "S43", "S44", "S45", "S46", "S47" }, radius = { 133, 128, 121, 114, 104, 99, 74, 66, 54, 43, 36, 41 }, reach = 0, frames = {
		{ -226, -200, -340, -226, -49, -273, -226, -49, -273, -226, 83, -175, -226, 83, -175, -225, 172, -39, -225, 172, -39, -224, 137, 117, -224, 137, 117, -224, 19, 230, -224, 19, 230, -223, -125, 309, -128, -221, 374, 34, -237, 387, 34, -237, 387, 187, -197, 354, 187, -197, 354, 222, -51, 272, 222, -51, 272, 222, 68, 182, 222, 68, 182, 221, 156, 61, 221, 156, 61, 220, 154, -85 },
		{ -221, -200, -340, -221, -50, -272, -221, -50, -272, -220, 81, -172, -220, 81, -172, -219, 166, -34, -219, 166, -34, -218, 128, 121, -218, 128, 121, -217, 9, 235, -217, 9, 235, -216, -136, 313, -112, -225, 378, 50, -235, 386, 50, -235, 386, 194, -183, 342, 194, -183, 342, 215, -32, 259, 215, -32, 259, 214, 82, 162, 214, 82, 162, 213, 157, 34, 213, 157, 34, 212, 134, -110 },
		{ -211, -200, -340, -211, -51, -270, -211, -51, -270, -209, 77, -166, -209, 77, -166, -208, 155, -24, -208, 155, -24, -206, 110, 130, -206, 110, 130, -205, -9, 243, -205, -9, 243, -203, -154, 320, -82, -231, 382, 81, -231, 383, 81, -231, 383, 201, -154, 320, 201, -154, 320, 201, 1, 230, 201, 1, 230, 199, 104, 122, 199, 104, 122, 198, 151, -18, 198, 151, -18, 196, 92, -153 },
		{ -207, -200, -340, -207, -51, -269, -207, -51, -269, -205, 76, -164, -205, 76, -164, -203, 151, -20, -203, 151, -20, -202, 103, 133, -202, 103, 133, -200, -16, 247, -200, -16, 247, -197, -161, 324, -70, -232, 383, 93, -229, 381, 93, -229, 381, 196, -138, 313, 196, -138, 313, 195, 13, 218, 195, 13, 218, 194, 111, 105, 194, 111, 105, 192, 143, -38, 192, 143, -38, 190, 75, -169 },
		{ -199, -200, -340, -198, -52, -267, -198, -52, -267, -196, 72, -159, -196, 72, -159, -194, 141, -12, -194, 141, -12, -191, 88, 140, -191, 88, 140, -190, -32, 253, -190, -32, 253, -177, -172, 333, -44, -235, 386, 115, -217, 371, 115, -217, 371, 184, -106, 297, 184, -106, 297, 183, 37, 189, 183, 37, 189, 181, 120, 65, 181, 120, 65, 178, 122, -81, 178, 122, -81, 176, 35, -202 },
		{ -184, -200, -340, -183, -54, -264, -183, -54, -264, -180, 64, -149, -180, 64, -149, -177, 121, 2, -177, 121, 2, -174, 61, 153, -174, 61, 153, -171, -58, 266, -171, -58, 266, -146, -192, 350, 1, -240, 390, 144, -189, 348, 144, -189, 348, 163, -55, 261, 163, -55, 261, 160, 68, 131, 160, 68, 131, 157, 116, -9, 157, 116, -9, 154, 68, -148, 154, 68, -148, 152, -37, -254 },
		{ -179, -200, -340, -177, -55, -262, -177, -55, -262, -174, 61, -145, -174, 61, -145, -171, 113, 7, -171, 113, 7, -167, 52, 157, -167, 52, 157, -164, -67, 271, -164, -67, 271, -135, -200, 356, 17, -238, 388, 147, -174, 335, 147, -174, 335, 155, -38, 246, 155, -38, 246, 152, 76, 108, 152, 76, 108, 148, 107, -36, 148, 107, -36, 145, 45, -170, 145, 45, -170, 143, -64, -272 },
		{ -167, -200, -340, -165, -57, -259, -165, -57, -259, -162, 54, -137, -162, 54, -137, -157, 97, 18, -157, 97, 18, -153, 32, 167, -153, 32, 167, -149, -86, 282, -149, -86, 282, -104, -210, 365, 51, -232, 383, 141, -136, 310, 141, -136, 310, 138, -8, 208, 138, -8, 208, 133, 84, 55, 133, 84, 55, 129, 78, -92, 129, 78, -92, 125, -6, -215, 125, -6, -215, 123, -126, -303 },
		{ -148, -200, -340, -145, -61, -253, -145, -61, -253, -140, 40, -124, -140, 40, -124, -134, 68, 36, -134, 68, 36, -129, -1, 184, -129, -1, 184, -124, -118, 298, -124, -118, 298, -55, -230, 381, 93, -203, 359, 113, -75, 263, 113, -75, 263, 108, 27, 134, 108, 27, 134, 101, 66, -38, 101, 66, -38, 96, 10, -176, 96, 10, -176, 92, -94, -283, 92, -94, -283, 92, -228, -350 },
		{ -141, -200, -340, -138, -62, -251, -138, -62, -251, -133, 34, -118, -133, 34, -118, -126, 57, 42, -126, 57, 42, -120, -12, 190, -120, -12, 190, -115, -129, 304, -115, -129, 304, -36, -233, 384, 95, -185, 344, 102, -58, 242, 102, -58, 242, 96, 33, 105, 96, 33, 105, 89, 51, -70, 89, 51, -70, 84, -16, -203, 84, -16, -203, 80, -128, -301, 80, -128, -301, 80, -262, -369 },
		{ -126, -200, -340, -123, -66, -246, -123, -66, -246, -116, 21, -107, -116, 21, -107, -108, 35, 54, -108, 35, 54, -101, -35, 202, -101, -35, 202, -95, -151, 317, -95, -151, 317, 2, -239, 390, 84, -143, 311, 79, -31, 192, 79, -31, 192, 72, 34, 42, 72, 34, 42, 63, 11, -134, 63, 11, -134, 58, -74, -256, 58, -74, -256, 58, -208, -324, 58, -208, -324, 58, -341, -391 },
		{ -118, -200, -340, -114, -68, -244, -114, -68, -244, -107, 14, -102, -107, 14, -102, -99, 23, 61, -99, 23, 61, -91, -46, 209, -91, -46, 209, -84, -162, 325, -84, -162, 325, 21, -234, 385, 73, -121, 294, 66, -21, 164, 66, -21, 164, 58, 28, 8, 58, 28, 8, 50, -12, -164, 50, -12, -164, 44, -104, -282, 44, -104, -282, 44, -238, -350, 44, -238, -350, 44, -372, -417 },
		{ -118, -199, -340, -114, -68, -244, -114, -68, -244, -107, 14, -102, -107, 14, -102, -99, 23, 61, -99, 23, 61, -91, -46, 209, -91, -46, 209, -84, -162, 325, -84, -162, 325, 22, -234, 385, 73, -121, 294, 66, -21, 164, 66, -21, 164, 58, 28, 8, 58, 28, 8, 50, -13, -164, 50, -13, -164, 44, -104, -282, 44, -104, -282, 44, -238, -350, 44, -238, -350, 44, -372, -417 },
		{ -118, -199, -340, -114, -68, -244, -114, -68, -244, -107, 14, -101, -107, 14, -101, -99, 22, 61, -99, 22, 61, -91, -47, 210, -91, -47, 210, -84, -162, 325, -84, -162, 325, 22, -234, 385, 73, -120, 294, 66, -20, 164, 66, -20, 164, 58, 29, 8, 58, 29, 8, 50, -13, -164, 50, -13, -164, 44, -104, -282, 44, -104, -282, 44, -238, -350, 44, -238, -350, 44, -372, -417 },
		{ -118, -199, -340, -114, -67, -243, -114, -67, -243, -107, 14, -101, -107, 14, -101, -99, 21, 61, -99, 21, 61, -91, -48, 210, -91, -48, 210, -84, -163, 326, -84, -163, 326, 23, -233, 385, 73, -119, 293, 66, -19, 164, 66, -19, 164, 58, 29, 8, 58, 29, 8, 50, -13, -164, 50, -13, -164, 44, -104, -282, 44, -104, -282, 44, -238, -350, 44, -238, -350, 44, -372, -417 },
		{ -118, -199, -340, -114, -67, -243, -114, -67, -243, -107, 14, -101, -107, 14, -101, -99, 21, 61, -99, 21, 61, -91, -48, 210, -91, -48, 210, -84, -163, 326, -84, -163, 326, 23, -233, 384, 73, -119, 293, 66, -19, 164, 66, -19, 164, 58, 29, 8, 58, 29, 8, 50, -13, -164, 50, -13, -164, 44, -105, -282, 44, -105, -282, 44, -239, -350, 44, -239, -350, 44, -373, -417 },
		{ -118, -199, -340, -114, -67, -243, -114, -67, -243, -107, 14, -101, -107, 14, -101, -99, 20, 61, -99, 20, 61, -91, -49, 210, -91, -49, 210, -84, -164, 326, -84, -164, 326, 24, -233, 384, 73, -119, 293, 66, -18, 163, 66, -18, 163, 58, 30, 7, 58, 30, 7, 50, -14, -165, 50, -14, -165, 44, -105, -282, 44, -105, -282, 44, -239, -350, 44, -239, -350, 44, -373, -417 },
		{ -118, -198, -339, -114, -66, -243, -114, -66, -243, -107, 14, -101, -107, 14, -101, -99, 19, 62, -99, 19, 62, -91, -49, 211, -91, -49, 211, -83, -164, 327, -83, -164, 327, 24, -233, 384, 73, -118, 293, 66, -18, 163, 66, -18, 163, 58, 30, 7, 58, 30, 7, 50, -14, -165, 50, -14, -165, 44, -106, -283, 44, -106, -283, 44, -239, -350, 44, -239, -350, 44, -373, -418 },
		{ -118, -198, -339, -114, -66, -243, -114, -66, -243, -107, 14, -101, -107, 14, -101, -99, 19, 62, -99, 19, 62, -91, -50, 211, -91, -50, 211, -83, -164, 327, -83, -164, 327, 25, -233, 384, 73, -118, 292, 66, -17, 163, 66, -17, 163, 58, 30, 7, 58, 30, 7, 50, -14, -165, 50, -14, -165, 44, -106, -283, 44, -106, -283, 44, -240, -350, 44, -240, -350, 44, -374, -418 },
		{ -118, -198, -339, -115, -66, -243, -115, -66, -243, -107, 15, -101, -107, 15, -101, -99, 19, 62, -99, 19, 62, -92, -50, 211, -92, -50, 211, -83, -165, 327, -83, -165, 327, 25, -233, 384, 73, -118, 292, 66, -17, 163, 66, -17, 163, 59, 31, 7, 59, 31, 7, 50, -14, -164, 50, -14, -164, 44, -105, -282, 44, -105, -282, 44, -239, -350, 44, -239, -350, 44, -373, -417 },
		{ -119, -198, -339, -116, -65, -243, -116, -65, -243, -108, 15, -101, -108, 15, -101, -100, 19, 62, -100, 19, 62, -93, -49, 211, -93, -49, 211, -85, -164, 327, -85, -164, 327, 24, -233, 384, 74, -119, 294, 68, -17, 166, 68, -17, 166, 60, 32, 11, 60, 32, 11, 51, -12, -161, 51, -12, -161, 45, -102, -280, 45, -102, -280, 45, -236, -348, 45, -236, -348, 45, -370, -415 },
		{ -120, -197, -339, -116, -65, -244, -116, -65, -244, -109, 16, -101, -109, 16, -101, -101, 20, 61, -101, 20, 61, -93, -49, 210, -93, -49, 210, -85, -164, 326, -85, -164, 326, 23, -234, 385, 75, -120, 295, 68, -17, 168, 68, -17, 168, 60, 33, 12, 60, 33, 12, 52, -11, -159, 52, -11, -159, 46, -100, -279, 46, -100, -279, 46, -234, -346, 46, -234, -346, 46, -368, -414 },
		{ -121, -197, -339, -118, -64, -244, -118, -64, -244, -110, 17, -102, -110, 17, -102, -102, 21, 61, -102, 21, 61, -95, -48, 210, -95, -48, 210, -87, -163, 326, -87, -163, 326, 21, -234, 385, 76, -123, 297, 70, -17, 172, 70, -17, 172, 62, 35, 17, 62, 35, 17, 53, -8, -155, 53, -8, -155, 47, -97, -276, 47, -97, -276, 47, -231, -343, 47, -231, -343, 47, -365, -411 },
		{ -123, -197, -339, -120, -63, -245, -120, -63, -245, -113, 19, -103, -113, 19, -103, -104, 23, 59, -104, 23, 59, -97, -46, 208, -97, -46, 208, -90, -161, 324, -90, -161, 324, 17, -235, 386, 79, -127, 300, 72, -18, 178, 72, -18, 178, 65, 37, 25, 65, 37, 25, 56, -3, -148, 56, -3, -148, 50, -90, -269, 50, -90, -269, 50, -224, -337, 50, -224, -337, 50, -358, -404 },
		{ -124, -197, -339, -121, -63, -245, -121, -63, -245, -114, 19, -103, -114, 19, -103, -105, 24, 59, -105, 24, 59, -98, -45, 208, -98, -45, 208, -91, -160, 324, -91, -160, 324, 15, -236, 387, 79, -129, 302, 73, -19, 180, 73, -19, 180, 66, 38, 27, 66, 38, 27, 57, 0, -145, 57, 0, -145, 51, -87, -267, 51, -87, -267, 51, -221, -334, 51, -221, -334, 51, -355, -402 },
		{ -126, -197, -338, -123, -62, -245, -123, -62, -245, -115, 21, -104, -115, 21, -104, -107, 26, 58, -107, 26, 58, -100, -43, 207, -100, -43, 207, -93, -159, 322, -93, -159, 322, 12, -237, 387, 81, -133, 305, 75, -20, 186, 75, -20, 186, 68, 39, 34, 68, 39, 34, 59, 4, -140, 59, 4, -140, 53, -82, -262, 53, -82, -262, 53, -216, -329, 53, -216, -329, 53, -350, -397 },
		{ -129, -196, -338, -125, -61, -246, -125, -61, -246, -118, 23, -106, -118, 23, -106, -110, 29, 57, -110, 29, 57, -103, -40, 205, -103, -40, 205, -96, -156, 320, -96, -156, 320, 7, -238, 389, 84, -138, 309, 79, -23, 193, 79, -23, 193, 71, 42, 43, 71, 42, 43, 62, 11, -131, 62, 11, -131, 56, -74, -254, 56, -74, -254, 56, -208, -321, 56, -208, -321, 56, -342, -389 },
		{ -130, -196, -338, -126, -61, -246, -126, -61, -246, -119, 24, -106, -119, 24, -106, -111, 30, 56, -111, 30, 56, -104, -39, 205, -104, -39, 205, -97, -155, 320, -97, -155, 320, 5, -239, 389, 85, -140, 310, 80, -24, 196, 80, -24, 196, 72, 42, 47, 72, 42, 47, 63, 13, -128, 63, 13, -128, 57, -71, -251, 57, -71, -251, 57, -205, -319, 57, -205, -319, 57, -339, -386 },
		{ -132, -196, -338, -128, -60, -247, -128, -60, -247, -121, 25, -107, -121, 25, -107, -113, 31, 55, -113, 31, 55, -105, -37, 204, -105, -37, 204, -99, -154, 319, -99, -154, 319, 2, -239, 390, 87, -144, 313, 82, -25, 201, 82, -25, 201, 74, 44, 53, 74, 44, 53, 66, 17, -122, 66, 17, -122, 59, -66, -246, 59, -66, -246, 59, -199, -314, 59, -199, -314, 59, -333, -381 },
	} },
	} },
	Shaqum = { from = -0.3, till = 0.4, bones = { "Head", "SickleBigL", "SickleBigR", "S00" }, radius = { 149, 169, 169, 131 }, reach = 1000, frames = {
		{ -8, 933, -62, 16, 1033, -165, -147, 963, -155, -414, 1078, -666, 131, 962, -156, 411, 1076, -663, -8, 933, -62, -6, 921, 77 },
		{ -11, 812, -188, 12, 902, -301, -151, 833, -283, -419, 899, -802, 127, 833, -285, 406, 896, -802, -11, 812, -188, -9, 821, -49 },
		{ -15, 612, -398, 8, 668, -530, -155, 607, -494, -424, 531, -1011, 123, 605, -497, 400, 527, -1013, -15, 612, -398, -11, 653, -265 },
		{ -16, 546, -466, 7, 587, -604, -155, 530, -561, -425, 396, -1066, 122, 528, -564, 400, 392, -1067, -16, 546, -466, -11, 598, -336 },
		{ -17, 428, -589, 6, 438, -733, -156, 391, -678, -425, 151, -1142, 121, 389, -681, 399, 148, -1143, -17, 428, -589, -12, 495, -467 },
		{ -18, 294, -728, 4, 273, -870, -157, 239, -807, -425, -96, -1209, 120, 237, -809, 400, -96, -1209, -18, 294, -728, -12, 377, -616 },
		{ -18, 266, -757, 4, 240, -899, -158, 207, -834, -426, -142, -1223, 119, 206, -836, 400, -141, -1224, -18, 266, -757, -12, 352, -648 },
		{ -19, 233, -791, 4, 202, -931, -158, 172, -865, -103, -203, -1253, 119, 170, -868, 75, -208, -1259, -19, 233, -791, -12, 322, -684 },
		{ -19, 218, -806, 3, 184, -946, -159, 156, -879, 191, -80, -1104, 118, 154, -882, -227, -90, -1114, -19, 218, -806, -13, 309, -700 },
		{ -19, 217, -807, 3, 183, -947, -159, 154, -880, 215, -52, -1073, 118, 153, -883, -252, -62, -1083, -19, 217, -807, -13, 308, -701 },
		{ -19, 216, -807, 3, 182, -947, -159, 153, -880, 231, -28, -1046, 118, 152, -883, -269, -38, -1056, -19, 216, -807, -13, 307, -701 },
		{ -20, 216, -806, 2, 182, -946, -160, 153, -880, 232, -24, -1041, 118, 152, -882, -272, -35, -1051, -20, 216, -806, -14, 307, -701 },
		{ -20, 216, -806, 2, 182, -946, -160, 153, -879, 232, -25, -1042, 117, 152, -882, -271, -36, -1052, -20, 216, -806, -14, 307, -700 },
		{ -20, 216, -806, 2, 182, -946, -160, 153, -879, 231, -26, -1043, 117, 152, -882, -271, -37, -1054, -20, 216, -806, -14, 307, -700 },
		{ -21, 215, -805, 2, 181, -945, -160, 152, -879, 230, -27, -1045, 117, 151, -881, -270, -39, -1055, -21, 215, -805, -15, 305, -699 },
		{ -21, 214, -805, 1, 181, -945, -160, 152, -879, 230, -28, -1045, 117, 150, -881, -270, -39, -1056, -21, 214, -805, -15, 305, -699 },
		{ -21, 213, -805, 1, 180, -945, -161, 151, -879, 229, -28, -1046, 117, 149, -881, -270, -39, -1057, -21, 213, -805, -15, 303, -698 },
		{ -21, 210, -804, 1, 179, -945, -161, 149, -879, 229, -29, -1047, 116, 148, -881, -270, -40, -1059, -21, 210, -804, -16, 300, -697 },
		{ -21, 210, -804, 1, 178, -945, -161, 148, -879, 229, -29, -1048, 116, 147, -881, -270, -40, -1059, -21, 210, -804, -16, 299, -697 },
		{ -21, 208, -804, 1, 177, -944, -161, 147, -879, 229, -29, -1049, 116, 145, -881, -270, -41, -1061, -21, 208, -804, -16, 296, -696 },
		{ -22, 204, -803, 1, 176, -944, -161, 145, -879, 229, -30, -1051, 116, 143, -882, -270, -41, -1064, -22, 204, -803, -16, 292, -695 },
		{ -22, 203, -803, 1, 175, -944, -161, 144, -879, 229, -30, -1052, 116, 142, -882, -270, -41, -1064, -22, 203, -803, -16, 291, -695 },
	}, also = { -- his other two blows
	breach = { from = -0.3, till = 0.4, bones = { "Head", "S00", "S02", "S04", "S06" }, radius = { 149, 134, 112, 136, 139 }, reach = 1000, frames = {
		{ 0, -185, -958, 24, -60, -887, 0, -185, -958, 0, -269, -847, 0, -269, -847, 0, -329, -721, 0, -329, -721, 0, -330, -583, 0, -330, -583, 0, -330, -443 },
		{ 0, -184, -959, 24, -60, -888, 0, -184, -959, 0, -269, -848, 0, -269, -848, 0, -329, -722, 0, -329, -722, 0, -330, -584, 0, -330, -584, 0, -330, -445 },
		{ 0, -183, -960, 24, -59, -889, 0, -183, -960, 0, -268, -849, 0, -268, -849, 0, -329, -723, 0, -329, -723, 0, -330, -585, 0, -330, -585, 0, -330, -446 },
		{ 0, -183, -961, 24, -58, -889, 0, -183, -961, 0, -267, -850, 0, -267, -850, 0, -328, -724, 0, -328, -724, 0, -330, -586, 0, -330, -586, 0, -330, -447 },
		{ 0, -183, -961, 24, -58, -890, 0, -183, -961, 0, -267, -851, 0, -267, -851, 0, -328, -724, 0, -328, -724, 0, -330, -587, 0, -330, -587, 0, -330, -448 },
		{ 0, -178, -965, 24, -54, -894, 0, -178, -965, 0, -264, -855, 0, -264, -855, 0, -328, -728, 0, -328, -728, 0, -330, -596, 0, -330, -596, 0, -330, -456 },
		{ 0, -173, -971, 24, -48, -900, 0, -173, -971, 0, -260, -861, 0, -260, -861, 0, -326, -735, 0, -326, -735, 0, -330, -604, 0, -330, -604, 0, -330, -463 },
		{ 0, -154, -987, 24, -29, -916, 0, -154, -987, 0, -246, -882, 0, -246, -882, 0, -319, -760, 0, -319, -760, 0, -330, -632, 0, -330, -632, 0, -330, -488 },
		{ 0, -87, -1000, 24, 37, -928, 0, -87, -1000, 0, -203, -938, 0, -203, -938, 0, -285, -822, 0, -285, -822, 0, -331, -703, 0, -331, -703, 0, -330, -554 },
		{ 0, -57, -1000, 24, 67, -928, 0, -57, -1000, 0, -184, -960, 0, -184, -960, 0, -268, -848, 0, -268, -848, 0, -327, -733, 0, -327, -733, 0, -330, -583 },
		{ 0, 9, -999, 24, 134, -927, 0, 9, -999, 0, -132, -1000, 0, -132, -1000, 0, -230, -904, 0, -230, -904, 0, -302, -796, 0, -302, -796, 0, -330, -646 },
		{ 0, 106, -996, 24, 230, -924, 0, 106, -996, 0, -35, -1000, 0, -35, -1000, 0, -164, -979, 0, -164, -979, 0, -249, -877, 0, -249, -877, 0, -326, -738 },
		{ 0, 132, -996, 24, 256, -923, 0, 132, -996, 0, -9, -999, 0, -9, -999, 0, -142, -995, 0, -142, -995, 0, -234, -898, 0, -234, -898, 0, -318, -762 },
		{ 0, 170, -995, 24, 294, -922, 0, 170, -995, 0, 29, -999, 0, 29, -999, 0, -105, -1000, 0, -105, -1000, 0, -213, -926, 0, -213, -926, 0, -303, -795 },
		{ 0, 223, -994, 23, 346, -921, 0, 223, -994, 1, 82, -997, 1, 82, -997, 0, -51, -1000, 0, -51, -1000, 0, -181, -963, 0, -181, -963, 0, -274, -839 },
		{ 0, 240, -994, 23, 364, -921, 0, 240, -994, 1, 99, -997, 1, 99, -997, 1, -33, -1000, 1, -33, -1000, 0, -169, -975, 0, -169, -975, 0, -264, -855 },
		{ -1, 275, -994, 22, 398, -921, -1, 275, -994, 2, 135, -996, 2, 135, -996, 2, 2, -999, 2, 2, -999, 0, -144, -994, 0, -144, -994, 0, -244, -885 },
		{ -4, 327, -995, 17, 451, -922, -4, 327, -995, 3, 188, -996, 3, 188, -996, 6, 54, -998, 6, 54, -998, 1, -98, -1000, 1, -98, -1000, 0, -208, -932 },
		{ -6, 345, -996, 14, 469, -923, -6, 345, -996, 3, 206, -996, 3, 206, -996, 7, 71, -998, 7, 71, -998, 2, -82, -1000, 2, -82, -1000, 0, -195, -948 },
		{ -11, 380, -997, 8, 505, -925, -11, 380, -997, 2, 243, -996, 2, 243, -996, 10, 106, -997, 10, 106, -997, 5, -47, -1000, 5, -47, -1000, 0, -166, -977 },
		{ -21, 434, -1000, -6, 561, -929, -21, 434, -1000, -3, 299, -998, -3, 299, -998, 14, 159, -996, 14, 159, -996, 13, 9, -999, 13, 9, -999, 0, -111, -1000 },
		{ -26, 453, -1001, -12, 579, -930, -26, 453, -1001, -6, 317, -999, -6, 317, -999, 14, 177, -996, 14, 177, -996, 17, 28, -998, 17, 28, -998, 3, -90, -1000 },
	} },
	feelers = { from = -0.3, till = 0.4, bones = { "Feel1_3", "Feel1_5", "Feel1_7", "Feel1_9", "Feel2_3", "Feel2_5", "Feel2_7", "Feel2_9", "Feel3_3", "Feel3_5", "Feel3_7", "Feel3_9", "Feel4_3", "Feel4_5", "Feel4_7", "Feel4_9", "Feel5_3", "Feel5_5", "Feel5_7", "Feel5_9" }, radius = { 41, 34, 30, 31, 42, 43, 43, 42, 39, 40, 36, 39, 46, 20, 47, 45, 35, 21, 30, 37 }, reach = 1000, frames = {
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 0, 123, -1140, 0, 123, -1140, -26, 258, -1123, -26, 258, -1123, -37, 305, -1118, -82, -48, -915, -100, 113, -890, -100, 113, -890, -51, 253, -950, -51, 253, -950, 23, 331, -1071, 23, 331, -1071, 51, 345, -1119, 79, -74, -921, 97, 56, -893, 97, 56, -893, 105, 191, -887, 105, 191, -887, 88, 306, -951, 88, 306, -951, 73, 336, -984, -117, -91, -1024, -141, 75, -1051, -141, 75, -1051, -117, 242, -1044, -117, 242, -1044, -9, 371, -1041, -9, 371, -1041, 38, 408, -1041, 117, -113, -1018, 132, 30, -1048, 132, 30, -1048, 154, 173, -1064, 154, 173, -1064, 139, 315, -1090, 139, 315, -1090, 114, 359, -1096 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 0, 123, -1140, 0, 123, -1140, -26, 257, -1122, -26, 257, -1122, -37, 305, -1117, -82, -48, -915, -99, 113, -892, -99, 113, -892, -31, 230, -971, -31, 230, -971, 62, 215, -1100, 62, 215, -1100, 89, 187, -1142, 79, -74, -921, 97, 56, -893, 97, 56, -893, 106, 191, -885, 106, 191, -885, 92, 309, -945, 92, 309, -945, 78, 340, -977, -117, -91, -1024, -142, 75, -1051, -142, 75, -1051, -120, 242, -1045, -120, 242, -1045, -18, 376, -1044, -18, 376, -1044, 27, 415, -1045, 117, -113, -1018, 132, 30, -1048, 132, 30, -1048, 154, 174, -1064, 154, 174, -1064, 139, 315, -1090, 139, 315, -1090, 115, 360, -1096 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 1, 123, -1140, 1, 123, -1140, -25, 257, -1121, -25, 257, -1121, -37, 304, -1115, -82, -48, -915, -99, 113, -893, -99, 113, -893, -16, 200, -985, -16, 200, -985, 43, 81, -1061, 43, 81, -1061, 37, 24, -1061, 79, -74, -921, 97, 56, -893, 97, 56, -893, 107, 190, -883, 107, 190, -883, 97, 311, -938, 97, 311, -938, 84, 345, -968, -117, -91, -1024, -144, 74, -1052, -144, 74, -1052, -117, 241, -1043, -117, 241, -1043, -19, 378, -1042, -19, 378, -1042, 22, 421, -1046, 117, -113, -1018, 132, 30, -1048, 132, 30, -1048, 154, 174, -1063, 154, 174, -1063, 140, 315, -1090, 140, 315, -1090, 116, 360, -1097 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 1, 123, -1140, 1, 123, -1140, -25, 257, -1120, -25, 257, -1120, -36, 304, -1114, -82, -48, -915, -99, 113, -893, -99, 113, -893, -15, 195, -986, -15, 195, -986, 29, 63, -1041, 29, 63, -1041, 13, 10, -1028, 79, -74, -921, 97, 56, -893, 97, 56, -893, 108, 190, -882, 108, 190, -882, 98, 312, -936, 98, 312, -936, 86, 346, -966, -117, -91, -1024, -145, 74, -1053, -145, 74, -1053, -113, 239, -1042, -113, 239, -1042, -8, 371, -1036, -8, 371, -1036, 33, 413, -1039, 117, -113, -1018, 132, 30, -1048, 132, 30, -1048, 154, 174, -1063, 154, 174, -1063, 140, 315, -1090, 140, 315, -1090, 117, 360, -1097 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 1, 123, -1140, 1, 123, -1140, -24, 257, -1119, -24, 257, -1119, -36, 304, -1113, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 9, 55, -1014, 9, 55, -1014, -19, 15, -984, 79, -74, -921, 97, 56, -893, 97, 56, -893, 108, 190, -881, 108, 190, -881, 101, 313, -932, 101, 313, -932, 89, 347, -962, -117, -91, -1024, -147, 73, -1054, -147, 73, -1054, -101, 233, -1036, -101, 233, -1036, 31, 335, -1015, 31, 335, -1015, 82, 366, -1013, 117, -113, -1018, 132, 30, -1048, 132, 30, -1048, 154, 174, -1063, 154, 174, -1063, 141, 315, -1090, 141, 315, -1090, 117, 360, -1098 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 2, 123, -1140, 2, 123, -1140, -22, 257, -1117, -22, 257, -1117, -35, 303, -1110, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 97, 56, -893, 97, 56, -893, 108, 190, -880, 108, 190, -880, 103, 314, -928, 103, 314, -928, 92, 349, -958, -117, -91, -1024, -149, 72, -1055, -149, 72, -1055, -80, 217, -1028, -80, 217, -1028, 80, 221, -983, 80, 221, -983, 136, 202, -974, 117, -112, -1018, 132, 30, -1048, 132, 30, -1048, 154, 174, -1063, 154, 174, -1063, 142, 315, -1090, 142, 315, -1090, 119, 360, -1098 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 2, 123, -1140, 2, 123, -1140, -22, 257, -1117, -22, 257, -1117, -35, 303, -1109, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 97, 56, -893, 97, 56, -893, 108, 190, -880, 108, 190, -880, 102, 314, -928, 102, 314, -928, 92, 350, -957, -117, -91, -1024, -150, 72, -1056, -150, 72, -1056, -74, 211, -1025, -74, 211, -1025, 80, 176, -979, 80, 176, -979, 126, 140, -972, 117, -112, -1018, 132, 30, -1048, 132, 30, -1048, 154, 174, -1062, 154, 174, -1062, 142, 315, -1090, 142, 315, -1090, 119, 360, -1099 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 2, 123, -1140, 2, 123, -1140, -21, 257, -1116, -21, 257, -1116, -34, 303, -1108, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 97, 56, -893, 97, 56, -893, 102, 191, -886, 102, 191, -886, 96, 315, -934, 96, 315, -934, 86, 351, -963, -117, -91, -1024, -150, 72, -1056, -150, 72, -1056, -65, 201, -1022, -65, 201, -1022, 54, 106, -982, 54, 106, -982, 68, 48, -984, 117, -112, -1018, 132, 30, -1048, 132, 30, -1048, 154, 174, -1062, 154, 174, -1062, 143, 315, -1090, 143, 315, -1090, 120, 361, -1099 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 3, 122, -1141, 3, 122, -1141, -19, 256, -1115, -19, 256, -1115, -32, 303, -1106, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 98, 56, -893, 98, 56, -893, 85, 189, -906, 85, 189, -906, 51, 296, -979, 51, 296, -979, 35, 325, -1013, -117, -91, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1020, -62, 196, -1020, 6, 69, -995, 6, 69, -995, -22, 19, -1010, 117, -112, -1018, 132, 30, -1048, 132, 30, -1048, 154, 174, -1062, 154, 174, -1062, 143, 315, -1091, 143, 315, -1091, 121, 361, -1100 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 3, 122, -1141, 3, 122, -1141, -19, 256, -1114, -19, 256, -1114, -32, 302, -1105, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 98, 56, -892, 98, 56, -892, 78, 186, -914, 78, 186, -914, 29, 276, -1000, 29, 276, -1000, 9, 296, -1037, -117, -91, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1020, -62, 196, -1020, -3, 68, -997, -3, 68, -997, -37, 23, -1014, 117, -112, -1018, 132, 30, -1048, 132, 30, -1048, 154, 174, -1062, 154, 174, -1062, 144, 315, -1091, 144, 315, -1091, 121, 361, -1100 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 3, 122, -1141, 3, 122, -1141, -17, 256, -1114, -17, 256, -1114, -31, 302, -1104, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 98, 56, -892, 98, 56, -892, 64, 177, -930, 64, 177, -930, -9, 213, -1034, -9, 213, -1034, -34, 207, -1073, -117, -91, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1020, -62, 196, -1020, -8, 69, -999, -8, 69, -999, -49, 30, -1017, 117, -112, -1018, 132, 30, -1048, 132, 30, -1048, 154, 174, -1061, 154, 174, -1061, 144, 315, -1091, 144, 315, -1091, 122, 361, -1100 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 4, 122, -1142, 4, 122, -1142, -15, 256, -1113, -15, 256, -1113, -29, 302, -1102, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 99, 56, -892, 99, 56, -892, 50, 161, -946, 50, 161, -946, -21, 106, -1036, -21, 106, -1036, -31, 64, -1053, -117, -91, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1020, -62, 196, -1020, -8, 69, -999, -8, 69, -999, -50, 31, -1018, 117, -112, -1018, 133, 30, -1048, 133, 30, -1048, 148, 175, -1059, 148, 175, -1059, 138, 317, -1087, 138, 317, -1087, 116, 362, -1097 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 4, 122, -1142, 4, 122, -1142, -15, 256, -1113, -15, 256, -1113, -28, 302, -1102, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 99, 56, -892, 99, 56, -892, 48, 157, -949, 48, 157, -949, -15, 83, -1026, -15, 83, -1026, -17, 36, -1032, -117, -91, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1020, -62, 196, -1020, -8, 69, -999, -8, 69, -999, -50, 31, -1018, 117, -112, -1018, 133, 30, -1048, 133, 30, -1048, 144, 175, -1057, 144, 175, -1057, 128, 317, -1083, 128, 317, -1083, 107, 363, -1093 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 5, 122, -1142, 5, 122, -1142, -13, 256, -1112, -13, 256, -1112, -26, 301, -1101, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 99, 56, -892, 99, 56, -892, 47, 154, -950, 47, 154, -950, 0, 58, -1005, 0, 58, -1005, 11, 14, -993, -117, -92, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1020, -62, 196, -1020, -8, 69, -999, -8, 69, -999, -50, 31, -1018, 117, -112, -1018, 134, 30, -1049, 134, 30, -1049, 131, 175, -1051, 131, 175, -1051, 86, 313, -1062, 86, 313, -1062, 58, 355, -1069 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 5, 122, -1143, 5, 122, -1143, -11, 255, -1112, -11, 255, -1112, -24, 301, -1099, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 99, 56, -892, 99, 56, -892, 47, 154, -950, 47, 154, -950, 9, 55, -992, 9, 55, -992, 29, 19, -968, -117, -92, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1020, -62, 196, -1020, -8, 69, -999, -8, 69, -999, -50, 31, -1018, 117, -112, -1018, 135, 30, -1049, 135, 30, -1049, 107, 169, -1040, 107, 169, -1040, -7, 253, -1014, -7, 253, -1014, -56, 266, -1009 },
		{ 0, -123, -1023, 0, -12, -1108, 0, -12, -1108, 5, 122, -1143, 5, 122, -1143, -10, 255, -1112, -10, 255, -1112, -23, 301, -1099, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 99, 56, -892, 99, 56, -892, 47, 154, -950, 47, 154, -950, 10, 55, -991, 10, 55, -991, 30, 20, -967, -117, -92, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1020, -62, 196, -1020, -8, 69, -999, -8, 69, -999, -50, 31, -1018, 117, -112, -1018, 135, 29, -1049, 135, 29, -1049, 100, 165, -1037, 100, 165, -1037, -29, 216, -1002, -29, 216, -1002, -80, 211, -994 },
		{ 0, -123, -1023, 0, -13, -1108, 0, -13, -1108, 5, 122, -1141, 5, 122, -1141, -9, 255, -1109, -9, 255, -1109, -21, 300, -1095, -82, -48, -915, -99, 113, -893, -99, 113, -893, -14, 193, -986, -14, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 99, 56, -892, 99, 56, -892, 47, 154, -950, 47, 154, -950, 10, 55, -991, 10, 55, -991, 30, 21, -966, -117, -92, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1020, -62, 196, -1020, -8, 69, -999, -8, 69, -999, -50, 31, -1018, 117, -112, -1018, 135, 29, -1049, 135, 29, -1049, 89, 158, -1031, 89, 158, -1031, -41, 137, -989, -41, 137, -989, -76, 99, -986 },
		{ 0, -123, -1023, 0, -13, -1108, 0, -13, -1108, 4, 122, -1134, 4, 122, -1134, -7, 248, -1079, -7, 248, -1079, -19, 291, -1060, -82, -48, -915, -99, 113, -893, -99, 113, -893, -15, 193, -986, -15, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 99, 56, -892, 99, 56, -892, 47, 154, -950, 47, 154, -950, 10, 55, -991, 10, 55, -991, 30, 21, -966, -117, -92, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1020, -62, 196, -1020, -8, 69, -999, -8, 69, -999, -50, 31, -1018, 117, -112, -1018, 135, 29, -1049, 135, 29, -1049, 82, 152, -1028, 82, 152, -1028, -9, 68, -994, -9, 68, -994, -1, 19, -1004 },
		{ 0, -123, -1023, 0, -13, -1108, 0, -13, -1108, 4, 122, -1131, 4, 122, -1131, -6, 238, -1058, -6, 238, -1058, -17, 278, -1033, -82, -48, -915, -99, 113, -893, -99, 113, -893, -15, 193, -986, -15, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 99, 56, -892, 99, 56, -892, 47, 154, -950, 47, 154, -950, 10, 55, -991, 10, 55, -991, 30, 21, -966, -117, -92, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1020, -62, 196, -1020, -8, 69, -999, -8, 69, -999, -50, 31, -1018, 117, -112, -1018, 135, 29, -1049, 135, 29, -1049, 82, 152, -1028, 82, 152, -1028, 2, 61, -997, 2, 61, -997, 20, 15, -1011 },
		{ 0, -123, -1023, 0, -13, -1108, 0, -13, -1108, 2, 120, -1124, 2, 120, -1124, -4, 203, -1015, -4, 203, -1015, -13, 225, -973, -82, -48, -915, -99, 113, -893, -99, 113, -893, -15, 193, -986, -15, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 99, 56, -892, 99, 56, -892, 47, 154, -950, 47, 154, -950, 10, 55, -991, 10, 55, -991, 30, 21, -966, -117, -92, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1020, -62, 196, -1020, -8, 69, -999, -8, 69, -999, -50, 31, -1018, 117, -112, -1018, 135, 29, -1049, 135, 29, -1049, 82, 152, -1028, 82, 152, -1028, 13, 58, -1001, 13, 58, -1001, 42, 19, -1017 },
		{ 0, -123, -1023, 0, -13, -1108, 0, -13, -1108, 1, 118, -1114, 1, 118, -1114, -2, 121, -985, -2, 121, -985, -7, 96, -944, -82, -48, -915, -99, 113, -893, -99, 113, -893, -15, 193, -986, -15, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 99, 56, -892, 99, 56, -892, 47, 154, -950, 47, 154, -950, 10, 55, -991, 10, 55, -991, 30, 21, -966, -117, -92, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1021, -62, 196, -1021, -8, 69, -999, -8, 69, -999, -50, 31, -1018, 117, -112, -1018, 135, 29, -1049, 135, 29, -1049, 82, 152, -1028, 82, 152, -1028, 14, 58, -1001, 14, 58, -1001, 46, 22, -1019 },
		{ 0, -123, -1023, 0, -13, -1109, 0, -13, -1109, 0, 117, -1112, 0, 117, -1112, -2, 97, -988, -2, 97, -988, -5, 60, -958, -82, -48, -915, -99, 113, -893, -99, 113, -893, -15, 193, -986, -15, 193, -986, 3, 57, -1005, 3, 57, -1005, -31, 28, -969, 79, -74, -921, 99, 56, -892, 99, 56, -892, 47, 154, -950, 47, 154, -950, 10, 55, -991, 10, 55, -991, 30, 21, -966, -117, -92, -1024, -150, 72, -1056, -150, 72, -1056, -62, 196, -1021, -62, 196, -1021, -8, 69, -999, -8, 69, -999, -50, 31, -1018, 117, -112, -1018, 135, 29, -1049, 135, 29, -1049, 82, 152, -1028, 82, 152, -1028, 14, 58, -1001, 14, 58, -1001, 46, 22, -1019 },
	} } } },
	Kishar = { from = -0.3, till = 0.4, bones = { "ArmLB", "ArmLC", "ArmLD" }, radius = { 140, 202, 132 }, reach = 1000, frames = {
		{ -755, 878, 465, -909, 1034, 121, -909, 1034, 121, -1143, 1724, -566, -900, 1417, -65, -690, 2064, -63 },
		{ -737, 858, 413, -860, 1003, 52, -860, 1003, 52, -1052, 1586, -740, -860, 1363, -176, -717, 2026, -224 },
		{ -699, 817, 322, -764, 938, -62, -764, 938, -62, -838, 1297, -994, -764, 1237, -366, -722, 1892, -546 },
		{ -684, 800, 290, -725, 913, -101, -725, 913, -101, -746, 1181, -1066, -719, 1183, -431, -706, 1816, -676 },
		{ -647, 763, 223, -637, 856, -175, -637, 856, -175, -532, 921, -1169, -610, 1053, -552, -624, 1589, -969 },
		{ -575, 701, 123, -478, 758, -270, -478, 758, -270, -179, 483, -1185, -399, 808, -686, -340, 1021, -1329 },
		{ -552, 677, 93, -430, 722, -294, -430, 722, -294, -86, 347, -1157, -338, 723, -711, -243, 817, -1377 },
		{ -524, 619, 39, -370, 645, -338, -370, 645, -338, 23, 131, -1103, -263, 571, -744, -121, 486, -1403 },
		{ -512, 514, -31, -341, 520, -402, -341, 520, -402, 88, -92, -1068, -227, 385, -789, -53, 162, -1408 },
		{ -513, 475, -53, -340, 476, -423, -340, 476, -423, 100, -153, -1067, -224, 328, -806, -44, 79, -1412 },
		{ -518, 390, -96, -345, 381, -465, -345, 381, -465, 116, -269, -1072, -226, 213, -839, -35, -72, -1426 },
		{ -531, 258, -121, -362, 237, -492, -362, 237, -492, 132, -424, -1059, -238, 51, -854, -35, -267, -1420 },
		{ -535, 224, -126, -368, 202, -498, -368, 202, -498, 136, -458, -1058, -242, 12, -858, -35, -310, -1420 },
		{ -541, 178, -135, -376, 156, -508, -376, 156, -508, 143, -496, -1064, -247, -35, -867, -35, -360, -1425 },
		{ -544, 158, -146, -381, 143, -520, -381, 143, -520, 151, -492, -1083, -250, -42, -881, -33, -359, -1442 },
		{ -544, 161, -148, -381, 149, -523, -381, 149, -523, 153, -480, -1090, -250, -33, -885, -32, -345, -1448 },
		{ -543, 178, -153, -380, 173, -527, -380, 173, -527, 155, -446, -1105, -248, -3, -892, -29, -305, -1460 },
		{ -540, 219, -157, -375, 223, -531, -375, 223, -531, 155, -387, -1122, -243, 56, -900, -24, -234, -1475 },
		{ -539, 235, -158, -373, 241, -531, -373, 241, -531, 155, -367, -1127, -241, 76, -901, -23, -210, -1478 },
		{ -535, 269, -160, -367, 278, -532, -367, 278, -532, 154, -330, -1134, -236, 116, -904, -20, -165, -1484 },
		{ -529, 319, -162, -357, 329, -532, -357, 329, -532, 151, -284, -1140, -228, 170, -906, -15, -108, -1488 },
		{ -526, 335, -162, -354, 345, -532, -354, 345, -532, 150, -271, -1141, -225, 186, -906, -13, -92, -1489 },
	}, also = { -- the foot
	stamp = { from = -0.3, till = 0.4, bones = { "LegL1C", "LegL1D" }, radius = { 83, 53 }, reach = 1000, frames = {
		{ -267, 1220, -165, -115, 1230, -961, -115, 1230, -961, -175, 710, -926 },
		{ -257, 1204, -182, -92, 1190, -975, -92, 1190, -975, -152, 670, -946 },
		{ -239, 1168, -212, -57, 1101, -999, -57, 1101, -999, -117, 580, -976 },
		{ -233, 1152, -224, -46, 1063, -1007, -46, 1063, -1007, -105, 542, -985 },
		{ -220, 1116, -249, -25, 975, -1023, -25, 975, -1023, -84, 454, -1003 },
		{ -199, 1048, -296, 1, 811, -1044, 1, 811, -1044, -59, 290, -1024 },
		{ -192, 1021, -315, 7, 748, -1051, 7, 748, -1051, -53, 227, -1028 },
		{ -176, 959, -357, 16, 608, -1062, 16, 608, -1062, -46, 88, -1034 },
		{ -171, 905, -357, -15, 368, -944, -15, 368, -944, -45, -148, -1035 },
		{ -168, 880, -362, -34, 265, -872, -34, 265, -872, -46, -234, -1034 },
		{ -171, 849, -333, -31, 267, -879, -31, 267, -879, -46, -234, -1034 },
		{ -178, 783, -275, -29, 268, -883, -29, 268, -883, -46, -234, -1033 },
		{ -179, 763, -260, -28, 268, -884, -28, 268, -884, -46, -234, -1033 },
		{ -179, 733, -240, -27, 269, -886, -27, 269, -886, -46, -234, -1033 },
		{ -177, 715, -230, -26, 270, -889, -26, 270, -889, -47, -234, -1033 },
		{ -176, 716, -230, -25, 270, -890, -25, 270, -890, -47, -234, -1033 },
		{ -174, 723, -237, -25, 270, -892, -25, 270, -892, -47, -234, -1033 },
		{ -172, 747, -255, -24, 271, -894, -24, 271, -894, -47, -234, -1033 },
		{ -171, 757, -263, -24, 271, -894, -24, 271, -894, -46, -235, -1033 },
		{ -168, 778, -280, -24, 271, -895, -24, 271, -895, -46, -235, -1033 },
		{ -164, 813, -311, -25, 271, -897, -25, 271, -897, -46, -235, -1033 },
		{ -163, 825, -321, -25, 271, -897, -25, 271, -897, -46, -235, -1033 },
	} } } },
	Nuru = { from = -0.3, till = 0.4, bones = { "Arm5_5", "Arm5_6", "Arm5_7", "Arm5_8", "Arm5_9", "Arm4_5", "Arm4_6", "Arm4_7", "Arm4_8", "Arm4_9", "Arm1_4", "Arm1_5", "Arm1_6", "Arm1_7", "Arm1_8", "Arm1_9" }, radius = { 83, 85, 84, 73, 47, 75, 78, 73, 65, 57, 87, 77, 75, 74, 68, 57 }, reach = 1000, frames = {
		{ 800, 297, -537, 835, 563, -652, 835, 563, -652, 705, 778, -821, 705, 778, -821, 491, 775, -1048, 491, 775, -1048, 302, 608, -1231, 302, 608, -1231, 157, 378, -1385, -702, 217, -466, -751, 446, -581, -751, 446, -581, -709, 682, -699, -709, 682, -699, -558, 816, -889, -558, 816, -889, -369, 756, -1081, -369, 756, -1081, -221, 582, -1217, 201, 68, -483, 228, 129, -713, 228, 129, -713, 238, 139, -964, 238, 139, -964, 248, 114, -1222, 248, 114, -1222, 257, 82, -1486, 257, 82, -1486, 107, 21, -1694, 107, 21, -1694, -120, -70, -1750 },
		{ 778, 287, -551, 811, 548, -677, 811, 548, -677, 675, 757, -850, 675, 757, -850, 454, 747, -1069, 454, 747, -1069, 259, 570, -1236, 259, 570, -1236, 112, 331, -1374, -685, 209, -477, -731, 434, -600, -731, 434, -600, -683, 665, -726, -683, 665, -726, -525, 790, -915, -525, 790, -915, -329, 721, -1098, -329, 721, -1098, -181, 540, -1224, 193, 97, -482, 216, 163, -711, 216, 163, -711, 222, 167, -963, 222, 167, -963, 228, 124, -1218, 228, 124, -1218, 233, 68, -1478, 233, 68, -1478, 90, -15, -1684, 90, -15, -1684, -127, -122, -1749 },
		{ 741, 267, -571, 767, 520, -715, 767, 520, -715, 622, 718, -892, 622, 718, -892, 390, 696, -1098, 390, 696, -1098, 188, 504, -1238, 188, 504, -1238, 41, 252, -1350, -654, 192, -493, -695, 411, -629, -695, 411, -629, -637, 633, -766, -637, 633, -766, -466, 745, -952, -466, 745, -952, -261, 660, -1118, -261, 660, -1118, -114, 468, -1228, 178, 143, -473, 195, 215, -701, 195, 215, -701, 195, 211, -952, 195, 211, -952, 193, 138, -1202, 193, 138, -1202, 191, 44, -1450, 191, 44, -1450, 64, -76, -1648, 64, -76, -1648, -132, -211, -1726 },
		{ 727, 259, -577, 750, 508, -727, 750, 508, -727, 602, 703, -905, 602, 703, -905, 366, 677, -1107, 366, 677, -1107, 162, 480, -1237, 162, 480, -1237, 16, 223, -1340, -642, 184, -498, -680, 401, -638, -680, 401, -638, -619, 620, -778, -619, 620, -778, -444, 727, -964, -444, 727, -964, -236, 637, -1123, -236, 637, -1123, -90, 441, -1227, 173, 158, -468, 188, 233, -696, 188, 233, -696, 184, 225, -947, 184, 225, -947, 180, 143, -1193, 180, 143, -1193, 176, 35, -1436, 176, 35, -1436, 55, -97, -1630, 55, -97, -1630, -131, -243, -1712 },
		{ 697, 240, -587, 711, 482, -749, 711, 482, -749, 557, 670, -930, 557, 670, -930, 315, 635, -1122, 315, 635, -1122, 109, 427, -1231, 109, 427, -1231, -33, 162, -1316, -618, 168, -506, -649, 380, -655, -649, 380, -655, -580, 592, -802, -580, 592, -802, -396, 688, -985, -396, 688, -985, -183, 587, -1130, -183, 587, -1130, -41, 383, -1222, 161, 188, -455, 171, 268, -680, 171, 268, -680, 162, 255, -931, 162, 255, -931, 153, 151, -1169, 153, 151, -1169, 145, 16, -1398, 145, 16, -1398, 38, -141, -1581, 38, -141, -1581, -127, -308, -1669 },
		{ 649, 200, -600, 648, 428, -782, 648, 428, -782, 481, 600, -967, 481, 600, -967, 226, 548, -1138, 226, 548, -1138, 22, 324, -1209, 22, 324, -1209, -108, 44, -1263, -579, 134, -515, -599, 335, -679, -599, 335, -679, -515, 533, -838, -515, 533, -838, -313, 608, -1013, -313, 608, -1013, -94, 487, -1130, -94, 487, -1130, 41, 270, -1200, 142, 229, -428, 145, 315, -651, 145, 315, -651, 127, 289, -901, 127, 289, -901, 110, 149, -1118, 110, 149, -1118, 96, -30, -1315, 96, -30, -1315, 15, -227, -1470, 15, -227, -1470, -112, -426, -1556 },
		{ 630, 189, -602, 622, 412, -788, 622, 412, -788, 453, 581, -975, 453, 581, -975, 195, 526, -1141, 195, 526, -1141, -6, 296, -1202, -6, 296, -1202, -132, 13, -1248, -563, 124, -516, -578, 322, -684, -578, 322, -684, -489, 516, -846, -489, 516, -846, -285, 587, -1018, -285, 587, -1018, -65, 460, -1128, -65, 460, -1128, 68, 239, -1193, 136, 244, -415, 135, 334, -637, 135, 334, -637, 114, 306, -886, 114, 306, -886, 96, 156, -1097, 96, 156, -1097, 80, -35, -1282, 80, -35, -1282, 7, -243, -1427, 7, -243, -1427, -105, -450, -1513 },
		{ 593, 166, -600, 571, 380, -796, 571, 380, -796, 397, 541, -985, 397, 541, -985, 134, 477, -1139, 134, 477, -1139, -61, 237, -1181, -61, 237, -1181, -174, -52, -1211, -531, 102, -514, -535, 296, -690, -535, 296, -690, -438, 481, -856, -438, 481, -856, -225, 540, -1024, -225, 540, -1024, -5, 402, -1118, -5, 402, -1118, 120, 174, -1172, 123, 270, -386, 117, 367, -606, 117, 367, -606, 90, 333, -853, 90, 333, -853, 67, 163, -1048, 67, 163, -1048, 50, -50, -1206, 50, -50, -1206, -5, -278, -1329, -5, -278, -1329, -88, -500, -1408 },
		{ 559, 128, -583, 514, 329, -790, 514, 329, -790, 331, 476, -981, 331, 476, -981, 61, 397, -1116, 61, 397, -1116, -118, 142, -1127, -118, 142, -1127, -207, -157, -1138, -498, 68, -499, -482, 252, -684, -482, 252, -684, -369, 421, -858, -369, 421, -858, -145, 460, -1015, -145, 460, -1015, 72, 304, -1084, 72, 304, -1084, 183, 66, -1121, 111, 275, -349, 98, 381, -564, 98, 381, -564, 61, 338, -809, 61, 338, -809, 35, 139, -973, 35, 139, -973, 19, -103, -1082, 19, -103, -1082, -10, -355, -1158, -10, -355, -1158, -49, -596, -1211 },
		{ 553, 115, -574, 503, 313, -783, 503, 313, -783, 317, 455, -975, 317, 455, -975, 46, 372, -1102, 46, 372, -1102, -126, 112, -1104, -126, 112, -1104, -206, -190, -1110, -491, 57, -491, -470, 237, -678, -470, 237, -678, -352, 401, -853, -352, 401, -853, -124, 433, -1007, -124, 433, -1007, 91, 270, -1066, 91, 270, -1066, 196, 28, -1098, 109, 270, -339, 94, 377, -553, 94, 377, -553, 55, 331, -797, 55, 331, -797, 29, 123, -950, 29, 123, -950, 14, -127, -1040, 14, -127, -1040, -6, -384, -1098, -6, -384, -1098, -33, -629, -1139 },
		{ 545, 89, -554, 490, 283, -765, 490, 283, -765, 301, 420, -958, 301, 420, -958, 27, 330, -1075, 27, 330, -1075, -131, 62, -1061, -131, 62, -1061, -189, -246, -1058, -484, 33, -471, -456, 209, -660, -456, 209, -660, -331, 365, -838, -331, 365, -838, -96, 384, -983, -96, 384, -983, 114, 209, -1025, 114, 209, -1025, 206, -40, -1046, 107, 252, -321, 90, 361, -535, 90, 361, -535, 48, 311, -777, 48, 311, -777, 22, 92, -913, 22, 92, -913, 11, -168, -968, 11, -168, -968, 6, -431, -987, 6, -431, -987, 1, -682, -996 },
		{ 538, 53, -519, 480, 246, -729, 480, 246, -729, 291, 383, -923, 291, 383, -923, 16, 289, -1036, 16, 289, -1036, -129, 14, -1014, -129, 14, -1014, -166, -296, -1009, -478, 0, -436, -446, 176, -626, -446, 176, -626, -317, 327, -804, -317, 327, -804, -79, 339, -945, -79, 339, -945, 123, 152, -973, 123, 152, -973, 197, -103, -984, 106, 222, -294, 88, 331, -508, 88, 331, -508, 44, 281, -750, 44, 281, -750, 18, 56, -877, 18, 56, -877, 12, -208, -907, 12, -208, -907, 16, -471, -890, 16, -471, -890, 27, -719, -856 },
		{ 536, 42, -507, 478, 235, -717, 478, 235, -717, 289, 371, -911, 289, 371, -911, 14, 277, -1024, 14, 277, -1024, -129, 1, -1001, -129, 1, -1001, -162, -310, -996, -477, -10, -424, -444, 165, -614, -444, 165, -614, -315, 317, -792, -315, 317, -792, -77, 327, -933, -77, 327, -933, 124, 138, -958, 124, 138, -958, 194, -118, -968, 105, 212, -286, 88, 320, -499, 88, 320, -499, 43, 271, -742, 43, 271, -742, 18, 45, -867, 18, 45, -867, 12, -219, -894, 12, -219, -894, 17, -482, -871, 17, -482, -871, 29, -729, -829 },
		{ 534, 20, -484, 475, 213, -694, 475, 213, -694, 286, 349, -888, 286, 349, -888, 11, 254, -1000, 11, 254, -1000, -130, -23, -976, -130, -23, -976, -159, -334, -971, -475, -30, -400, -442, 145, -590, -442, 145, -590, -312, 296, -769, -312, 296, -769, -73, 305, -909, -73, 305, -909, 125, 114, -932, 125, 114, -932, 192, -143, -940, 105, 192, -269, 87, 299, -483, 87, 299, -483, 43, 249, -726, 43, 249, -726, 17, 23, -850, 17, 23, -850, 12, -242, -873, 12, -242, -873, 19, -504, -844, 19, -504, -844, 31, -749, -793 },
		{ 530, -10, -450, 471, 183, -660, 471, 183, -660, 282, 319, -855, 282, 319, -855, 7, 224, -966, 7, 224, -966, -133, -54, -942, -133, -54, -942, -160, -365, -937, -473, -57, -366, -440, 119, -556, -440, 119, -556, -310, 269, -735, -310, 269, -735, -71, 277, -875, -71, 277, -875, 127, 85, -897, 127, 85, -897, 192, -172, -904, 105, 164, -246, 87, 269, -461, 87, 269, -461, 42, 219, -703, 42, 219, -703, 17, -8, -826, 17, -8, -826, 12, -272, -848, 12, -272, -848, 19, -534, -815, 19, -534, -815, 32, -778, -759 },
		{ 529, -19, -440, 470, 174, -650, 470, 174, -650, 281, 310, -844, 281, 310, -844, 6, 215, -956, 6, 215, -956, -134, -63, -931, -134, -63, -931, -160, -374, -926, -473, -65, -356, -439, 111, -546, -439, 111, -546, -309, 261, -725, -309, 261, -725, -70, 269, -864, -70, 269, -864, 128, 77, -886, 128, 77, -886, 192, -181, -893, 105, 156, -239, 87, 260, -454, 87, 260, -454, 42, 210, -696, 42, 210, -696, 16, -17, -819, 16, -17, -819, 12, -282, -841, 12, -282, -841, 19, -544, -807, 19, -544, -807, 32, -787, -750 },
		{ 527, -35, -421, 468, 158, -631, 468, 158, -631, 279, 294, -825, 279, 294, -825, 4, 198, -936, 4, 198, -936, -136, -79, -911, -136, -79, -911, -162, -391, -906, -472, -79, -336, -438, 96, -526, -438, 96, -526, -308, 246, -705, -308, 246, -705, -69, 254, -844, -69, 254, -844, 129, 62, -866, 129, 62, -866, 193, -195, -873, 104, 140, -225, 86, 243, -441, 86, 243, -441, 42, 193, -683, 42, 193, -683, 16, -34, -806, 16, -34, -806, 12, -299, -827, 12, -299, -827, 19, -561, -793, 19, -561, -793, 32, -804, -735 },
		{ 524, -55, -395, 465, 138, -605, 465, 138, -605, 276, 273, -800, 276, 273, -800, 1, 178, -910, 1, 178, -910, -139, -100, -885, -139, -100, -885, -165, -412, -880, -470, -97, -311, -436, 78, -501, -436, 78, -501, -306, 228, -680, -306, 228, -680, -67, 236, -819, -67, 236, -819, 131, 44, -840, 131, 44, -840, 195, -213, -847, 104, 121, -207, 86, 222, -424, 86, 222, -424, 42, 172, -667, 42, 172, -667, 16, -55, -789, 16, -55, -789, 12, -320, -810, 12, -320, -810, 19, -582, -776, 19, -582, -776, 32, -826, -718 },
		{ 524, -60, -388, 464, 132, -598, 464, 132, -598, 275, 267, -792, 275, 267, -792, 0, 172, -903, 0, 172, -903, -140, -106, -878, -140, -106, -878, -166, -417, -873, -470, -102, -303, -436, 73, -493, -436, 73, -493, -306, 223, -672, -306, 223, -672, -66, 231, -811, -66, 231, -811, 132, 39, -833, 132, 39, -833, 196, -218, -840, 104, 116, -202, 86, 216, -419, 86, 216, -419, 42, 166, -662, 42, 166, -662, 16, -62, -784, 16, -62, -784, 12, -327, -805, 12, -327, -805, 19, -588, -771, 19, -588, -771, 33, -832, -713 },
		{ 522, -70, -375, 462, 122, -585, 462, 122, -585, 273, 257, -779, 273, 257, -779, -2, 161, -889, -2, 161, -889, -142, -116, -864, -142, -116, -864, -169, -428, -859, -469, -111, -290, -435, 65, -480, -435, 65, -480, -304, 214, -659, -304, 214, -659, -65, 222, -798, -65, 222, -798, 133, 31, -819, 133, 31, -819, 197, -227, -827, 103, 107, -193, 86, 205, -411, 86, 205, -411, 42, 155, -653, 42, 155, -653, 16, -72, -775, 16, -72, -775, 12, -338, -796, 12, -338, -796, 19, -599, -762, 19, -599, -762, 33, -843, -704 },
		{ 520, -81, -359, 460, 111, -569, 460, 111, -569, 270, 246, -763, 270, 246, -763, -5, 149, -873, -5, 149, -873, -145, -129, -848, -145, -129, -848, -172, -440, -842, -468, -120, -274, -433, 55, -465, -433, 55, -465, -303, 204, -643, -303, 204, -643, -63, 212, -782, -63, 212, -782, 135, 21, -804, 135, 21, -804, 200, -236, -811, 103, 95, -182, 85, 193, -401, 85, 193, -401, 42, 142, -643, 42, 142, -643, 17, -86, -765, 17, -86, -765, 12, -351, -786, 12, -351, -786, 20, -613, -752, 20, -613, -752, 33, -856, -695 },
		{ 519, -84, -355, 459, 108, -565, 459, 108, -565, 269, 242, -759, 269, 242, -759, -6, 146, -868, -6, 146, -868, -146, -132, -843, -146, -132, -843, -173, -443, -838, -467, -123, -270, -433, 52, -461, -433, 52, -461, -302, 202, -639, -302, 202, -639, -63, 210, -778, -63, 210, -778, 136, 19, -800, 136, 19, -800, 200, -239, -807, 103, 93, -179, 85, 189, -398, 85, 189, -398, 42, 138, -640, 42, 138, -640, 17, -89, -762, 17, -89, -762, 13, -354, -783, 13, -354, -783, 20, -616, -750, 20, -616, -750, 33, -860, -693 },
	}, also = { -- the lantern
	lure = { from = -0.3, till = 0.4, bones = { "LampR5", "LampR6", "LampR7" }, radius = { 34, 37, 59 }, reach = 1000, frames = {
		{ -58, 1370, 6, -117, 1403, -189, -117, 1403, -189, -170, 1337, -360, -170, 1337, -360, -252, 1100, -668 },
		{ -90, 1323, -97, -148, 1339, -294, -148, 1339, -294, -201, 1263, -461, -201, 1263, -461, -280, 1008, -754 },
		{ -109, 1222, -258, -166, 1212, -456, -166, 1212, -456, -218, 1120, -616, -218, 1120, -616, -291, 839, -885 },
		{ -107, 1181, -313, -163, 1161, -510, -163, 1161, -510, -214, 1064, -667, -214, 1064, -667, -286, 774, -927 },
		{ -88, 1084, -418, -143, 1045, -613, -143, 1045, -613, -192, 938, -763, -192, 938, -763, -259, 631, -1005 },
		{ -24, 899, -562, -74, 828, -749, -74, 828, -749, -121, 704, -886, -121, 704, -886, -180, 367, -1088 },
		{ 7, 834, -598, -42, 755, -782, -42, 755, -782, -88, 626, -914, -88, 626, -914, -143, 283, -1106 },
		{ 63, 715, -640, 18, 617, -816, 18, 617, -816, -25, 479, -940, -25, 479, -940, -75, 123, -1109 },
		{ 109, 608, -650, 70, 486, -811, 70, 486, -811, 31, 334, -920, 31, 334, -920, -8, -39, -1049 },
		{ 115, 590, -647, 77, 462, -805, 77, 462, -805, 40, 308, -910, 40, 308, -910, 5, -70, -1026 },
		{ 120, 565, -640, 84, 432, -793, 84, 432, -793, 48, 274, -893, 48, 274, -893, 19, -109, -991 },
		{ 119, 548, -625, 83, 413, -777, 83, 413, -777, 48, 253, -875, 48, 253, -875, 22, -133, -963 },
		{ 117, 544, -620, 82, 409, -772, 82, 409, -772, 47, 249, -870, 47, 249, -870, 21, -137, -957 },
		{ 113, 538, -611, 78, 403, -762, 78, 403, -762, 43, 244, -861, 43, 244, -861, 17, -143, -947 },
		{ 106, 531, -596, 71, 396, -748, 71, 396, -748, 36, 236, -846, 36, 236, -846, 10, -150, -932 },
		{ 104, 529, -592, 68, 394, -744, 68, 394, -744, 34, 234, -842, 34, 234, -842, 7, -152, -928 },
		{ 99, 526, -584, 64, 391, -736, 64, 391, -736, 29, 231, -834, 29, 231, -834, 2, -155, -919 },
		{ 92, 523, -573, 57, 388, -725, 57, 388, -725, 23, 228, -823, 23, 228, -823, -4, -159, -908 },
		{ 90, 522, -570, 55, 387, -721, 55, 387, -721, 21, 227, -819, 21, 227, -819, -6, -159, -904 },
		{ 87, 521, -564, 52, 386, -715, 52, 386, -715, 17, 226, -814, 17, 226, -814, -10, -160, -898 },
		{ 82, 521, -557, 47, 386, -708, 47, 386, -708, 13, 226, -806, 13, 226, -806, -15, -161, -890 },
		{ 80, 521, -555, 45, 386, -706, 45, 386, -706, 11, 226, -804, 11, 226, -804, -16, -161, -888 },
	} } } },
	Labbu = { from = -0.3, till = 0.4, bones = { "Stone1", "Stone2", "Stone3", "Stone4", "Stone5", "Stone6", "Stone7", "Stone8" }, radius = { 179, 156, 206, 174, 173, 177, 131, 155 }, reach = 0, frames = {
		{ -208, -141, -466, -173, 552, -392, -493, -140, -131, -250, 353, -19, -490, -139, 141, -145, 523, 28, -143, -139, 490, -79, 303, 113, 223, -140, 459, 202, 514, 354, 450, -141, 240, 144, 281, 33, 434, -142, -268, 393, 213, -240, 208, -142, -466, 88, 351, -121 },
		{ -208, -140, -466, -144, 541, -326, -493, -139, -131, -226, 340, -12, -490, -138, 141, -113, 504, 19, -143, -138, 490, -71, 276, 84, 223, -139, 459, 165, 497, 281, 450, -140, 240, 118, 256, 20, 434, -141, -268, 372, 210, -227, 208, -141, -466, 75, 328, -93 },
		{ -208, -136, -466, -107, 518, -244, -493, -136, -131, -202, 327, -5, -490, -135, 141, -81, 486, 10, -143, -135, 490, -63, 248, 56, 223, -136, 459, 121, 462, 190, 450, -136, 240, 94, 229, 7, 434, -137, -268, 350, 207, -213, 208, -137, -466, 62, 304, -65 },
		{ -208, -135, -466, -98, 510, -222, -493, -134, -131, -197, 325, -4, -490, -134, 141, -73, 482, 8, -143, -134, 490, -61, 242, 50, 223, -134, 459, 109, 449, 166, 450, -135, 240, 88, 223, 4, 434, -135, -268, 345, 207, -210, 208, -135, -466, 60, 299, -58 },
		{ -208, -131, -466, -82, 496, -185, -493, -130, -131, -188, 322, -1, -490, -130, 141, -62, 477, 5, -143, -130, 490, -59, 234, 41, 223, -131, 459, 90, 428, 127, 450, -131, 240, 80, 216, 0, 434, -131, -268, 338, 208, -205, 208, -131, -466, 55, 292, -49 },
		{ -208, -124, -466, -65, 481, -147, -493, -124, -131, -181, 323, 1, -490, -123, 141, -52, 476, 2, -143, -124, 490, -56, 230, 33, 223, -124, 459, 70, 403, 87, 450, -124, 240, 72, 212, -4, 434, -124, -268, 331, 212, -201, 208, -124, -466, 51, 289, -40 },
		{ -208, -121, -466, -61, 478, -138, -493, -121, -131, -179, 325, 1, -490, -121, 141, -50, 477, 2, -143, -121, 490, -56, 230, 31, 223, -121, 459, 66, 398, 78, 450, -121, 240, 71, 212, -5, 434, -121, -268, 329, 214, -200, 208, -121, -466, 51, 290, -38 },
		{ -208, -115, -466, -55, 474, -124, -493, -115, -131, -177, 329, 2, -490, -115, 141, -47, 480, 1, -143, -115, 490, -55, 233, 29, 223, -115, 459, 58, 391, 63, 450, -115, 240, 69, 215, -6, 434, -116, -268, 327, 219, -199, 208, -115, -466, 49, 293, -36 },
		{ -208, -106, -466, -49, 474, -111, -493, -106, -131, -175, 337, 2, -490, -106, 141, -45, 488, 1, -143, -106, 490, -55, 240, 27, 223, -106, 459, 52, 387, 50, 450, -106, 240, 67, 222, -6, 434, -106, -268, 325, 228, -198, 208, -106, -466, 48, 300, -34 },
		{ -208, -102, -466, -48, 476, -108, -493, -102, -131, -175, 340, 3, -490, -102, 141, -45, 491, 0, -143, -102, 490, -55, 243, 26, 223, -102, 459, 50, 388, 47, 450, -102, 240, 67, 225, -7, 434, -102, -268, 325, 231, -198, 208, -102, -466, 48, 303, -33 },
		{ -208, -96, -466, -46, 479, -104, -493, -96, -131, -175, 346, 3, -490, -96, 141, -44, 497, 0, -143, -96, 490, -54, 249, 26, 223, -96, 459, 48, 390, 43, 450, -96, 240, 66, 231, -7, 434, -96, -268, 325, 238, -197, 208, -96, -466, 48, 309, -33 },
		{ -208, -86, -466, -41, 480, -93, -493, -86, -131, -168, 351, 5, -490, -86, 141, -35, 500, -2, -143, -86, 490, -53, 251, 21, 223, -86, 459, 43, 389, 33, 450, -86, 240, 62, 233, -9, 434, -86, -268, 320, 246, -194, 208, -86, -466, 45, 311, -27 },
		{ -208, -83, -466, -41, 482, -92, -493, -83, -131, -168, 353, 5, -490, -83, 141, -35, 502, -2, -143, -83, 490, -53, 254, 21, 223, -83, 459, 43, 391, 32, 450, -83, 240, 62, 236, -9, 434, -83, -268, 320, 249, -194, 208, -83, -466, 45, 314, -27 },
		{ -208, -77, -466, -45, 496, -101, -493, -77, -131, -176, 366, 2, -490, -77, 141, -46, 518, 1, -143, -77, 490, -55, 269, 27, 223, -77, 459, 47, 405, 39, 450, -77, 240, 67, 251, -6, 434, -77, -268, 326, 257, -198, 208, -77, -466, 49, 329, -34 },
		{ -208, -69, -466, -46, 504, -103, -493, -69, -131, -178, 375, 2, -490, -69, 141, -49, 527, 2, -143, -69, 490, -55, 279, 29, 223, -69, 459, 47, 414, 41, 450, -69, 240, 69, 261, -5, 434, -69, -268, 327, 265, -199, 208, -69, -466, 49, 339, -36 },
		{ -208, -67, -466, -43, 503, -98, -493, -67, -131, -174, 374, 3, -490, -67, 141, -43, 525, 0, -143, -67, 490, -54, 277, 26, 223, -67, 459, 45, 412, 37, 450, -67, 240, 66, 259, -7, 434, -67, -268, 324, 266, -197, 208, -67, -466, 48, 337, -33 },
		{ -208, -63, -466, -41, 503, -93, -493, -63, -131, -171, 375, 4, -490, -63, 141, -38, 525, -1, -143, -63, 490, -53, 277, 23, 223, -63, 459, 43, 412, 33, 450, -63, 240, 64, 259, -8, 434, -63, -268, 322, 269, -195, 208, -63, -466, 46, 337, -29 },
		{ -208, -58, -466, -45, 516, -103, -493, -58, -131, -178, 387, 2, -490, -58, 141, -49, 539, 2, -143, -58, 490, -55, 290, 29, 223, -58, 459, 47, 425, 41, 450, -58, 240, 69, 272, -5, 434, -58, -268, 327, 277, -199, 208, -58, -466, 50, 350, -36 },
		{ -208, -56, -466, -46, 518, -104, -493, -56, -131, -179, 389, 2, -490, -56, 141, -50, 541, 2, -143, -57, 490, -55, 293, 30, 223, -57, 459, 48, 428, 42, 450, -57, 240, 70, 275, -5, 434, -57, -268, 328, 278, -199, 208, -57, -466, 50, 353, -37 },
		{ -208, -54, -466, -44, 517, -99, -493, -54, -131, -175, 388, 3, -490, -54, 141, -44, 539, 1, -143, -54, 490, -54, 291, 27, 223, -55, 459, 46, 426, 38, 450, -55, 240, 67, 273, -6, 434, -54, -268, 325, 280, -197, 208, -54, -466, 49, 351, -33 },
		{ -208, -51, -466, -42, 518, -96, -493, -51, -131, -173, 389, 3, -490, -51, 141, -41, 540, 0, -143, -52, 490, -54, 291, 25, 223, -52, 459, 45, 427, 36, 450, -52, 240, 66, 274, -7, 434, -52, -268, 324, 281, -197, 208, -52, -466, 48, 352, -32 },
		{ -208, -50, -466, -43, 520, -99, -493, -50, -131, -175, 392, 3, -490, -50, 141, -44, 543, 1, -143, -51, 490, -54, 294, 27, 223, -51, 459, 46, 430, 38, 450, -52, 240, 67, 276, -6, 434, -51, -268, 326, 283, -197, 208, -51, -466, 49, 354, -33 },
	}, also = { -- the two legs
	feeler = { from = -0.3, till = 0.4, bones = { "Leg15B", "Leg15C", "Leg16B", "Leg16C" }, radius = { 17, 14, 17, 14 }, reach = 1000, frames = {
		{ -11, 115, -788, -51, 170, -856, -51, 170, -856, -113, 223, -903, 30, 116, -788, 74, 195, -821, 74, 195, -821, 134, 267, -830 },
		{ -3, 112, -787, -36, 153, -867, -36, 153, -867, -93, 197, -930, 20, 113, -790, 64, 181, -841, 64, 181, -841, 129, 244, -871 },
		{ 4, 107, -786, -17, 130, -878, -17, 130, -878, -64, 160, -954, 7, 108, -790, 44, 155, -866, 44, 155, -866, 104, 203, -922 },
		{ 6, 105, -786, -12, 122, -879, -12, 122, -879, -56, 148, -959, 4, 106, -790, 36, 146, -871, 36, 146, -871, 93, 189, -934 },
		{ 8, 100, -787, -3, 108, -882, -3, 108, -882, -43, 127, -966, -2, 101, -790, 23, 128, -879, 23, 128, -879, 73, 161, -953 },
		{ 11, 93, -789, 5, 89, -885, 5, 89, -885, -31, 99, -973, -7, 93, -791, 7, 103, -886, 7, 103, -886, 49, 124, -969 },
		{ 11, 90, -790, 6, 83, -886, 6, 83, -886, -28, 91, -974, -8, 90, -792, 3, 96, -887, 3, 96, -887, 43, 113, -972 },
		{ 12, 84, -792, 9, 72, -888, 9, 72, -888, -24, 77, -977, -10, 84, -793, -2, 82, -889, -2, 82, -889, 34, 93, -976 },
		{ 13, 75, -796, 10, 58, -890, 10, 58, -890, -21, 58, -980, -12, 75, -796, -8, 63, -892, -8, 63, -892, 26, 67, -981 },
		{ 13, 72, -797, 11, 53, -891, 11, 53, -891, -21, 52, -981, -12, 72, -797, -9, 58, -892, -9, 58, -892, 24, 60, -982 },
		{ 13, 65, -799, 11, 45, -893, 11, 45, -893, -20, 42, -983, -13, 66, -799, -10, 48, -894, -10, 48, -894, 22, 47, -983 },
		{ 13, 57, -802, 11, 33, -896, 11, 33, -896, -20, 28, -985, -13, 57, -802, -11, 35, -896, -11, 35, -896, 20, 31, -986 },
		{ 13, 54, -803, 11, 30, -896, 11, 30, -896, -20, 24, -986, -13, 54, -803, -11, 31, -897, -11, 31, -897, 20, 26, -986 },
		{ 13, 49, -805, 11, 23, -898, 11, 23, -898, -20, 17, -988, -13, 49, -805, -11, 24, -898, -11, 24, -898, 20, 18, -988 },
		{ 13, 42, -808, 11, 15, -900, 11, 15, -900, -21, 7, -989, -13, 42, -808, -11, 15, -900, -11, 15, -900, 20, 8, -989 },
		{ 13, 40, -808, 11, 13, -900, 11, 13, -900, -21, 5, -990, -13, 40, -808, -11, 13, -900, -11, 13, -900, 20, 5, -990 },
		{ 13, 36, -809, 11, 9, -901, 11, 9, -901, -21, 0, -991, -13, 36, -809, -11, 9, -901, -11, 9, -901, 20, 0, -991 },
		{ 13, 32, -811, 11, 3, -903, 11, 3, -903, -21, -6, -992, -13, 32, -811, -11, 3, -902, -11, 3, -902, 21, -6, -992 },
		{ 13, 31, -811, 11, 2, -903, 11, 2, -903, -21, -8, -992, -13, 31, -811, -11, 2, -903, -11, 2, -903, 21, -8, -992 },
		{ 13, 28, -812, 11, -1, -903, 11, -1, -903, -21, -11, -993, -13, 28, -812, -11, -1, -903, -11, -1, -903, 21, -11, -993 },
		{ 13, 25, -813, 11, -4, -904, 11, -4, -904, -21, -14, -993, -13, 25, -813, -10, -4, -904, -10, -4, -904, 21, -14, -993 },
		{ 13, 25, -813, 11, -5, -904, 11, -5, -904, -21, -15, -993, -13, 25, -813, -10, -5, -904, -10, -5, -904, 21, -15, -993 },
	} } } },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.LeviathanHitbox', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what a blow touches. Invisible shapes on the bones that strike, on only while the blow lands; pure geometry, no instances.
-- Dependencies: LeviathanBoxes (baked from the movements), LeviathanBoxesLive (from LeviathanLiving, used for the kinds in Hitbox.Live), LeviathanConfig.Contact.
-- Public: window(kind, id) -> from, till; solids(kind, blow, e) -> { Capsule }; ship(caps, ship, sea), body(caps, x, y, z) -> touched; water(kind, def, blow, x, y, z) -> share; solid(kind, id).
--
-- A capsule is a line with a thickness: { x1, y1, z1, x2, y2, z2, r }, y above the still sea. `e` = seconds after the told moment (negative: before).
-- Blows of her own body read the baked boxes; the rest are drawn here where the warning ring lies.

local Boxes = require("./LeviathanBoxes") :: any
local LiveBoxes = require("./LeviathanBoxesLive") :: any
local Config = require("./LeviathanConfig")
local C = Config.Contact
local sin, cos, sqrt, min, max, clamp, floor = math.sin, math.cos, math.sqrt, math.min, math.max, math.clamp, math.floor

export type Capsule = { number }
-- x, z = where it lands; ax, az = unit vector from her to that place; yaw = the ship's heading when the blow was told; hx, hz, turn = her own place and heading
export type Blow = { id: string, x: number, z: number, ax: number, az: number, yaw: number, hx: number, hz: number, turn: number }

local Hitbox = {}

-- blows given by the movement every player sees (the same list as in LeviathanMotion)
local OWN: { [string]: { [string]: boolean } } = {
	Kishar = { claw = true }, Lotan = { ram = true }, Shaqum = { sickles = true }, Nuru = { arms = true, lure = true }, Labbu = { stones = true },
}
Hitbox.Own = OWN
Hitbox.Live = {} :: { [string]: boolean } -- kinds whose meshes carry the living skeleton (LeviathanService looks once at the start)

local function boxes(kind: string, id: string): any
	local live = Hitbox.Live[kind] and LiveBoxes[kind]
	return live and live.also and live.also[id] or OWN[kind] and OWN[kind][id] and (live or Boxes[kind]) or nil
end

local function soft(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- two long backs or two rows of feelers that come up beside the hull and lean in over it
local function beside(b: Blow, e: number, half: number, from: number, to: number, r: number, high: number): { Capsule }
	local fx, fz = -sin(b.yaw), -cos(b.yaw)
	local k = soft((e + 0.3) / 0.6)
	local side, y = from + (to - from) * k, -r + (high + r) * k
	local out = {}
	for _, s in { -1, 1 } do
		local cx, cz = b.x - fz * side * s, b.z + fx * side * s
		table.insert(out, { cx - fx * half, y, cz - fz * half, cx + fx * half, y, cz + fz * half, r })
	end
	return out
end

-- a tail, a leg: held up over `foot`, falls along the ground line until it lies across the place
local function fall(b: Blow, e: number, back: number, long: number, r: number): { Capsule }
	local a = (1 - soft((e + 0.35) / 0.35) ^ 1.4) * 1.45
	local fx, fz = b.x - b.ax * back, b.z - b.az * back
	return { { fx, 0, fz, fx + b.ax * long * cos(a), long * sin(a), fz + b.az * long * cos(a), r } }
end

local SHAPES: { [string]: { [string]: (Blow, number) -> { Capsule } } } = {
	Kishar = {
		stamp = function(b, e) -- one foot, straight down
			local y = 260 * (1 - soft((e + 0.35) / 0.35))
			return { { b.x, y - 60, b.z, b.x, y + 420, b.z, 75 } }
		end,
	},
	Lotan = {
		bolt = function(b, e)
			return e >= 0 and { { b.x, -10, b.z, b.x, 600, b.z, 45 } } or {}
		end,
		coil = function(b, e)
			return beside(b, e, 190, 115, 55, 50, 26)
		end,
		tail = function(b, e)
			return fall(b, e, 210, 330, 55)
		end,
	},
	Shaqum = {
		breach = function(b, e) -- his front comes straight up through the ice
			local y = -260 + 620 * soft((e + 0.25) / 0.7)
			return { { b.x, y - 500, b.z, b.x, y, b.z, 120 } }
		end,
		feelers = function(b, e)
			return beside(b, e, 130, 95, 32, 28, 20)
		end,
	},
	Labbu = {
		drink = function(b, e) -- her open mouth: whatever has slid over the rim
			return e >= 0 and { { b.x, -200, b.z, b.x, -40, b.z, 372 } } or {}
		end,
		feeler = function(b, e)
			return fall(b, e, 260, 380, 50)
		end,
	},
}

-- seconds round the told moment in which the blow can touch
function Hitbox.window(kind: string, id: string): (number, number)
	local set = boxes(kind, id)
	if set then
		return set.from, set.till
	end
	return -0.35, id == "coil" and 0.6 or id == "drink" and 0.6 or 0.4
end

-- the solid shapes at `e` seconds, in the world; empty where the blow is only water
function Hitbox.solids(kind: string, b: Blow, e: number): { Capsule }
	local set = boxes(kind, b.id)
	if not set then
		local shape = SHAPES[kind] and SHAPES[kind][b.id]
		return shape and shape(b, e) or {}
	end
	local f = clamp((e - set.from) * Boxes.rate, 0, #set.frames - 1)
	local i = floor(f)
	local k = f - i
	local a, c = set.frames[i + 1], set.frames[min(i + 2, #set.frames)]
	-- the clip looks along -Z; she stands so that it lands on the told place, just as LeviathanMotion lays her
	local px, pz, fx, fz = b.x - b.ax * set.reach, b.z - b.az * set.reach, b.ax, b.az
	if set.along then -- laid along the ship
		px, pz, fx, fz = b.x, b.z, -sin(b.yaw), -cos(b.yaw)
	elseif set.reach == 0 then
		px, pz, fx, fz = b.hx, b.hz, -sin(b.turn), -cos(b.turn)
	end
	local out = {}
	for n, r in set.radius do
		local o = (n - 1) * 6
		local cap = table.create(7, 0)
		for q = 0, 3, 3 do
			local x = a[o + q + 1] + (c[o + q + 1] - a[o + q + 1]) * k
			local y = a[o + q + 2] + (c[o + q + 2] - a[o + q + 2]) * k
			local z = a[o + q + 3] + (c[o + q + 3] - a[o + q + 3]) * k
			cap[q + 1], cap[q + 2], cap[q + 3] = px - fz * x - fx * z, y, pz + fx * x - fz * z
		end
		cap[7] = r * C.Core
		table.insert(out, cap)
	end
	return out
end

-- nearest distance between two lines of finite length
local function apart(ax: number, ay: number, az: number, bx: number, by: number, bz: number, cx: number, cy: number, cz: number, dx: number, dy: number, dz: number): number
	local ux, uy, uz, vx, vy, vz, wx, wy, wz = bx - ax, by - ay, bz - az, dx - cx, dy - cy, dz - cz, ax - cx, ay - cy, az - cz
	local a, b, c, d, e = ux * ux + uy * uy + uz * uz, ux * vx + uy * vy + uz * vz, vx * vx + vy * vy + vz * vz, ux * wx + uy * wy + uz * wz, vx * wx + vy * wy + vz * wz
	local den = a * c - b * b
	local s = den > 1e-6 and clamp((b * e - c * d) / den, 0, 1) or 0
	local t = c > 1e-6 and (b * s + e) / c or 0
	if t < 0 then
		t, s = 0, a > 1e-6 and clamp(-d / a, 0, 1) or 0
	elseif t > 1 then
		t, s = 1, a > 1e-6 and clamp((b - d) / a, 0, 1) or 0
	end
	local x, y, z = wx + ux * s - vx * t, wy + uy * s - vy * t, wz + uz * s - vz * t
	return sqrt(x * x + y * y + z * z)
end

-- a hull is a line along her keel as thick as half her beam. The waves lift her, so `sea` is the height of the water there.
function Hitbox.ship(caps: { Capsule }, ship: any, sea: number): boolean
	local beam = (ship.beam or C.Beam) * 0.5
	local half = max((ship.length or C.Length) * 0.5 - beam, 0)
	local fx, fz = -sin(ship.yaw), -cos(ship.yaw)
	for _, c in caps do
		if apart(c[1], c[2], c[3], c[4], c[5], c[6], ship.x - fx * half, sea + 4, ship.z - fz * half, ship.x + fx * half, sea + 4, ship.z + fz * half) <= c[7] + beam then
			return true
		end
	end
	return false
end

-- somebody in the water: as tall and wide as a person
function Hitbox.body(caps: { Capsule }, x: number, y: number, z: number): boolean
	for _, c in caps do
		if apart(c[1], c[2], c[3], c[4], c[5], c[6], x, y - C.Person.Down, z, x, y + C.Person.Up, z) <= c[7] + C.Person.Radius then
			return true
		end
	end
	return false
end

-- has the blow a solid part at all, or is it only water?
function Hitbox.solid(kind: string, id: string): boolean
	return OWN[kind] ~= nil and OWN[kind][id] == true or SHAPES[kind] ~= nil and SHAPES[kind][id] ~= nil
end

-- Water thrown up by a blow: a flat round, only near the surface. Gives back how much of the blow is left there, nil outside.
function Hitbox.water(kind: string, def: any, b: Blow, x: number, y: number, z: number): number?
	if not (def.wave or def.splash) or def.id == "drink" then
		return nil
	end
	local d = sqrt((x - b.x) ^ 2 + (z - b.z) ^ 2)
	if d > def.reach or y > C.High or y < -C.Under then
		return nil
	end
	return (1 - Config.Hit.Edge * d / def.reach) * (Hitbox.solid(kind, def.id) and C.Water or 1)
end

return Hitbox
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.LeviathanHunt', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: one hunt from the hush to the last cut: stages, movement, question, blows, weak zones, tiredness, carcass. The rules, no instances.
-- Dependencies: LeviathanConfig, LeviathanData, LeviathanHitbox; the sea, the ships and an event sink come in as `ctx`.
-- Public: Hunt.new(ctx, kindId, ship, t, seed) with :step(t), :hit(zone, amount, kind), :pull(), :give(), :cut(who), :words(who), :heart(where), :lure(x, z, seconds), :zones(), :along(at, side, up), :force(stage).
--
-- LeviathanService is a thin shell round this file, so the offline tests play whole hunts on the code the server runs.
-- Yaw is the ships': forward is (-sin yaw, -cos yaw).

local Config = require("./LeviathanConfig")
local Data = require("./LeviathanData")
local Hitbox = require("./LeviathanHitbox")
local S: { [string]: number }, H, Shelf = Config.Stage :: any, Config.Hit, Config.Shelf
local Contact = Config.Contact
local sin, cos, sqrt, min, max, clamp = math.sin, math.cos, math.sqrt, math.min, math.max, math.clamp

export type Ship = { id: number, x: number, z: number, yaw: number, speed: number, noise: number }
export type Ctx = {
	realm: ((string, number, number) -> number)?, sovereign: ((number, number) -> number)?, height: (number, number, number) -> number, deepness: (number, number) -> number, tide: (number) -> string,
	ship: (number) -> (Ship?, string?), near: (number, number, number) -> { Ship },
	strike: (number, any) -> (), push: (number, number, number, number) -> (), hold: (number, any, number, number) -> (),
	-- swimmers near a place, a wound for one of them, the still water's height; `shapes` shows the invisible shapes to a tester
	bodies: ((number, number, number) -> { { key: any, x: number, y: number, z: number } })?, wound: ((any, number, number, number, number) -> ())?,
	level: ((number, number, number) -> number)?, shapes: (({ any }, number) -> ())?,
	disturb: (any) -> number?, calm: (number) -> (), emit: (string, any, ...any) -> (),
}
export type ZoneState = { def: any, hp: number, broken: boolean }
export type Hunt = any

local Hunt = {}
Hunt.__index = Hunt

local GAP = 24 -- studs between two points of the trail her body follows
local OLD = 190 -- the room the distances below were first drawn for: each grows with the leviathan's own `room`
local function burrows(self: any): any -- one who waits in holes and has the body for it
	return Hitbox.Live[self.kind.id] and self.kind.holes or nil
end
local function strides(self: any): any -- one who walks on the sea floor and has the body for it
	return Hitbox.Live[self.kind.id] and self.kind.strides or nil
end
local function ring(self: any): boolean -- one who lies still, goes down and comes up somewhere else, and has the body for it
	return Hitbox.Live[self.kind.id] and self.kind.body == "ring"
end
local function coils(self: any): boolean -- the serpent with the living body: every blow is given by it, so she has to be up and free for each
	return Hitbox.Live[self.kind.id] and Config.Living.Free[self.kind.id] ~= nil
end
local FOLLOW = { hush = false, mark = false, shadow = true, measure = true, hunt = true, slack = true }

function Hunt.new(ctx: Ctx, kindId: string, ship: Ship, t: number, seed: number): Hunt
	local kind = Data.Kinds[kindId]
	assert(kind, "no such leviathan: " .. tostring(kindId))
	local fx, fz = -sin(ship.yaw), -cos(ship.yaw)
	local big = kind.room / OLD
	local gap = kind.body == "ring" and 1.6 * kind.room or 3.2 * kind.room
	-- ahead if that is deep water, else the first deep side
	for turn = 0, 7 do
		local a = ship.yaw + turn * math.pi / 4
		if ctx.deepness(ship.x - sin(a) * gap, ship.z - cos(a) * gap) >= Shelf.Deep then
			fx, fz = -sin(a), -cos(a)
			break
		end
	end
	local self = setmetatable({
		ctx = ctx, kind = kind, ship = ship.id, seen = ship, t = t, stage = "", since = t, left = 0, rng = seed % 2147483647 + 1,
		big = big, low = 0, x = ship.x + fx * gap, z = ship.z + fz * gap, yaw = ship.yaw + math.pi, speed = 0, depth = kind.depth, wantDepth = kind.depth,
		trail = {}, zone = {} :: { [string]: ZoneState }, order = {}, broken = {} :: { [string]: number }, tired = 0, line = -10, slacks = 0,
		blow = nil :: any, contact = nil :: any, nextBlow = t, upAt = 0, last = "", asked = 0, given = false, anchor = nil :: any, decoy = nil :: any, shelf = nil :: any, waves = {},
		shares = Config.Carcass.Shares, cuts = 0, spoken = nil :: any, heartGone = nil :: string?, over = nil :: string?,
	}, Hunt)
	-- begun in her own waters: then its border is a way out too
	self.home = ctx.realm ~= nil and ctx.realm(kindId, ship.x, ship.z) > 0
	self.beyond, self.bowed = 0, 0
	for _, z in (burrows(self) or strides(self) or kind).zones do
		self.zone[z.id] = { def = z, hp = z.hp, broken = false }
		table.insert(self.order, z.id)
	end
	local bx, bz = -sin(self.yaw), -cos(self.yaw)
	for i = 0, math.ceil((kind.real or kind.length) / GAP) do
		table.insert(self.trail, { self.x - bx * i * GAP, self.z - bz * i * GAP })
	end
	self:force("hush")
	return self
end

local function roll(self: Hunt): number
	self.rng = self.rng * 16807 % 2147483647
	return self.rng / 2147483647
end

local function wave(self: Hunt, record: any, seconds: number, later: number?)
	record.t0 = self.t + (later or 0)
	record.t1 = record.t0 + seconds
	local id = self.ctx.disturb(record)
	if id then
		table.insert(self.waves, { id = id, till = record.t1 })
	end
end

-- the water bulges over his head, he breaks through it, and the wave of that runs out to the ship (the sea needs 2.5 s to lift a bulge)
local function bulge(self: Hunt, later: number)
	local L = Config.Living
	wave(self, { kind = "swell", x = self.x, z = self.z, radius = L.Bulge.radius, height = L.Bulge.height, dirX = 1, dirZ = 0, speed = 0 }, 6, max(0, later - 2.3))
	wave(self, { kind = "ring", x = self.x, z = self.z, radius = L.Wave.radius, height = L.Wave.height, speed = L.Wave.speed }, 7, later)
end

local function away(ax: number, az: number, bx: number, bz: number): number
	return sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

---------------------------------------------------------------------- stages

function Hunt.finish(self: Hunt, how: string)
	if self.over then
		return
	end
	self.over = how
	for _, w in self.waves do
		self.ctx.calm(w.id)
	end
	table.clear(self.waves)
	self.ctx.emit("ended", self, how)
end

-- Also the F2 menu's way to jump to a stage.
function Hunt.force(self: Hunt, stage: string)
	local kind, ship, big = self.kind, self.seen, self.big
	local under = self.stage ~= "measure" and self.stage ~= "hunt" and self.stage ~= "slack"
	local was = self.stage
	self.stage, self.since, self.left, self.blow, self.asked = stage, self.t, S[stage] or math.huge, nil, 0
	if stage == "measure" and Hitbox.Live[kind.id] then
		self.upAt = self.t + Config.Living.Up
	end
	local lights = strides(self) and kind.ask.kind == "away" -- of her only the lanterns stand over the water until the hunt begins, far ahead where the ship follows them
	if lights and was == "measure" and stage == "hunt" then
		self.upAt = self.t + Config.Living.Up
		bulge(self, 3.4)
	elseif under and FOLLOW[stage] and stage ~= "shadow" and strides(self) and not (lights and stage == "measure") then
		self:arrive()
		bulge(self, 3.4) -- the sea lifts over her face, and runs out as a ring when it breaks
	end
	self.contact = nil
	self.wantDepth, self.low = kind.depth, 0
	local fx, fz = -sin(ship.yaw), -cos(ship.yaw)
	if stage == "hush" then
		wave(self, { kind = "hush", x = ship.x, z = ship.z, radius = 1100 * max(1, big / 2), strength = 1 }, S.hush + S.mark + 8)
	elseif stage == "shadow" and kind.body == "ring" then
		self:place(ship.x + fx * 1.4 * kind.room, ship.z + fz * 1.4 * kind.room)
	elseif stage == "measure" then
		self.wantDepth, self.left = -kind.ride, kind.ask.time or S.measure
		if burrows(self) then
			self:burrow()
			self.upAt = self.t + Config.Living.Up
			self.ctx.emit("stage", self, stage, self.left)
			return
		end
		-- she rises where the captain has to do something about her: abeam, dead ahead for the lantern, ahead for the ring
		if kind.ask.kind == "away" then
			self.anchor = { ship.x + fx * 2.1 * kind.room, ship.z + fz * 2.1 * kind.room, fx, fz }
			self:place(self.anchor[1], self.anchor[2]) -- she is still far under; only her lights are at the surface
		elseif kind.body == "ring" then
			self:place(ship.x + fx * 0.9 * kind.room, ship.z + fz * 0.9 * kind.room)
		elseif kind.ask.kind == "headon" then
			self.anchor = { ship.x - fz * 420 * big + fx * 120 * big, ship.z + fx * 420 * big + fz * 120 * big }
		else
			self.anchor = nil
		end
	elseif stage == "hunt" then
		self.wantDepth, self.nextBlow = -kind.ride, self.t + 3
	elseif stage == "slack" then
		self.slacks += 1
		self.wantDepth = -kind.ride
		self.left = self.slacks > 1 and S.slackAgain or S.slack
	elseif stage == "carcass" then
		self.wantDepth = -kind.ride
	end
	if ring(self) and under and (stage == "measure" or stage == "hunt") then
		if stage == "hunt" then
			self:place(ship.x + fx * 0.9 * kind.room, ship.z + fz * 0.9 * kind.room)
			self.upAt = self.t + Config.Living.Up
		end
		bulge(self, 2.2) -- where her rocks break the sea
	end
	self.ctx.emit("stage", self, stage, self.left)
end

-- A ring has no way to swim after a ship: she goes down and comes up somewhere else.
function Hunt.place(self: Hunt, x: number, z: number)
	if self.ctx.deepness(x, z) >= Shelf.Deep then
		self.x, self.z = x, z
		self.depth = self.kind.depth
	end
end

-- she comes up the slope at the distance she keeps, on the first side of the ship that is deep and nobody else's
function Hunt.arrive(self: Hunt)
	local ship, walk = self.seen, strides(self)
	local from = math.atan2(self.z - ship.z, self.x - ship.x)
	for turn = 0, 7 do
		local a = from + turn * math.pi / 4
		local x, z = ship.x + cos(a) * walk.room, ship.z + sin(a) * walk.room
		if self.ctx.deepness(x, z) >= Shelf.Deep and not (self.ctx.sovereign and self.ctx.sovereign(x, z) > 0) then
			self:place(x, z)
			break
		end
	end
	self.yaw, self.speed, self.upAt = math.atan2(-(ship.x - self.x), -(ship.z - self.z)), 0, self.t + Config.Living.Up
	self.ctx.emit("moved", self)
end

local ANSWER = {}
-- Kishar: something of yours over the rail, before you touch anything of hers
function ANSWER.give(self: Hunt, _ask: any, _ship: Ship, _dt: number): boolean
	return self.given
end
-- Lotan: put the bow on her and do not flinch
function ANSWER.headon(self: Hunt, ask: any, ship: Ship, dt: number): boolean
	local dx, dz = self.x - ship.x, self.z - ship.z
	local d = max(1, sqrt(dx * dx + dz * dz))
	local facing = (dx * -sin(ship.yaw) + dz * -cos(ship.yaw)) / d
	self.asked = (facing > cos(math.rad(ask.angle)) and ship.speed > 8) and self.asked + dt or max(0, self.asked - dt * 2)
	return self.asked >= ask.need
end
-- Shaqum: nothing she can hear
function ANSWER.quiet(self: Hunt, ask: any, ship: Ship, dt: number): boolean
	self.asked = ship.noise <= ask.noise and self.asked + dt or 0
	return self.asked >= ask.need
end
-- Nuru: turn your back on the harbour lights
function ANSWER.away(self: Hunt, ask: any, ship: Ship, dt: number): boolean
	local dx, dz = self.anchor[1] - ship.x, self.anchor[2] - ship.z
	local d = max(1, sqrt(dx * dx + dz * dz))
	local facing = (dx * -sin(ship.yaw) + dz * -cos(ship.yaw)) / d
	self.asked = (facing < cos(math.rad(ask.angle)) and ship.speed > 8) and self.asked + dt or max(0, self.asked - dt)
	return self.asked >= ask.need
end
-- Labbu: be gone when she begins to drink
function ANSWER.leave(self: Hunt, ask: any, ship: Ship, _dt: number): boolean
	return self.left <= 0.2 and away(self.x, self.z, ship.x, ship.z) > ask.radius
end

-- Burning oil or a false harbour: for a while she takes it for the ship.
function Hunt.lure(self: Hunt, x: number, z: number, seconds: number)
	self.decoy = { id = 0, x = x, z = z, yaw = 0, speed = 0, noise = 1, till = self.t + seconds }
end

function Hunt.give(self: Hunt): boolean
	if self.over or self.stage == "carcass" or self.stage == "hunt" or self.stage == "slack" then
		return false
	end
	self.given = true
	return true
end

---------------------------------------------------------------------- body

-- the next hole: off to one side of where the ship will be, and he faces it
function Hunt.burrow(self: Hunt, x: number?, z: number?)
	local ship, holes = self.seen, burrows(self)
	local ahead = ship.speed * 5
	local sx, sz = ship.x - sin(ship.yaw) * ahead, ship.z - cos(ship.yaw) * ahead
	if x and z then
		self:place(x, z)
	else
		local a = roll(self) * 2 * math.pi
		for turn = 0, 7 do -- the first deep place round the ship that is not the Storm Sovereign's
			local b = a + turn * math.pi / 4
			local hx, hz = sx + cos(b) * holes.off, sz + sin(b) * holes.off
			if self.ctx.deepness(hx, hz) >= Shelf.Deep and not (self.ctx.sovereign and self.ctx.sovereign(hx, hz) > 0) then
				self:place(hx, hz)
				break
			end
		end
		self.upAt = self.t + Config.Living.Hole
		bulge(self, Config.Living.Burst)
	end
	self.yaw, self.speed, self.moveAt = math.atan2(-(sx - self.x), -(sz - self.z)), 0, nil
	for i, p in self.trail do
		p[1], p[2] = self.x + sin(self.yaw) * (i - 1) * GAP, self.z + cos(self.yaw) * (i - 1) * GAP
	end
	self.ctx.emit("moved", self)
end

-- up in his hole he only turns to the ship; too far from it, or after a blow, he changes holes
local function wait(self: Hunt, ship: Ship, dt: number)
	local turn = (math.atan2(-(ship.x - self.x), -(ship.z - self.z)) - self.yaw + math.pi) % (2 * math.pi) - math.pi
	self.yaw += clamp(turn, -0.75 * dt, 0.75 * dt)
	if not self.blow and not self.contact and (self.moveAt and self.t >= self.moveAt or self.t > self.upAt and away(self.x, self.z, ship.x, ship.z) > burrows(self).far) then
		self:burrow()
	end
end

-- one step over the sea floor towards a place, in any direction, while she turns to `yaw`; false where the water is not hers
local function stride(self: Hunt, x: number, z: number, yaw: number, speed: number, spin: number, dt: number): boolean
	local turn = (yaw - self.yaw + math.pi) % (2 * math.pi) - math.pi
	self.yaw += clamp(turn, -spin * dt, spin * dt)
	local gap = away(x, z, self.x, self.z)
	self.speed = min(speed, gap / max(dt, 1e-3))
	if gap < 1 then
		return true
	end
	local k = self.speed * dt / gap
	local nx, nz = self.x + (x - self.x) * k, self.z + (z - self.z) * k
	local his = self.ctx.sovereign
	if self.ctx.deepness(nx, nz) < Shelf.Deep and self.ctx.deepness(nx, nz) < self.ctx.deepness(self.x, self.z) or his and his(nx, nz) > 0 and his(nx, nz) > his(self.x, self.z) then
		self.speed = 0
		return false
	end
	self.x, self.z = nx, nz
	return true
end

-- she goes round the ship at her distance with her face to it
local function pace(self: Hunt, ship: Ship, dt: number)
	local walk = strides(self)
	self.way = self.way or 1
	local a = math.atan2(self.z - ship.z, self.x - ship.x) + self.way * walk.drift
	if not stride(self, ship.x + cos(a) * walk.room, ship.z + sin(a) * walk.room, math.atan2(-(ship.x - self.x), -(ship.z - self.z)), walk.speed, walk.spin, dt) then
		self.way = -self.way
	end
end

-- where she has to stand for a blow to come down on that place, and how she faces then (the same arithmetic as in LeviathanLivingKishar)
local function stand(self: Hunt, id: string, x: number, z: number): (number, number, number)
	local land = strides(self).land[id]
	if not land then
		return self.x, self.z, self.yaw
	end
	local yaw = math.atan2(-(x - self.x), -(z - self.z)) - math.atan2(land[2], land[1])
	return x + sin(yaw) * land[1] + cos(yaw) * land[2], z + cos(yaw) * land[1] - sin(yaw) * land[2], yaw
end

local function swim(self: Hunt, tx: number, tz: number, speed: number, dt: number)
	local kind = self.kind
	if kind.body == "ring" then
		return
	end
	local want = math.atan2(-(tx - self.x), -(tz - self.z))
	local turn = (want - self.yaw + math.pi) % (2 * math.pi) - math.pi
	local gap = away(tx, tz, self.x, self.z)
	self.speed += clamp(min(speed, gap * 0.8) - self.speed, -30 * self.big * dt, 22 * self.big * dt)
	self.yaw += clamp(turn, -kind.turn * dt, kind.turn * dt)
	local nx, nz = self.x - sin(self.yaw) * self.speed * dt, self.z - cos(self.yaw) * self.speed * dt
	if self.ctx.deepness(nx, nz) < Shelf.Deep and self.ctx.deepness(nx, nz) < self.ctx.deepness(self.x, self.z) then
		self.speed = 0 -- the shelf is not hers
		return
	end
	local his = self.ctx.sovereign
	if his and his(nx, nz) > 0 and his(nx, nz) > his(self.x, self.z) then
		self.speed = 0 -- nor is his water
		return
	end
	self.x, self.z = nx, nz
	local first = self.trail[1]
	if away(first[1], first[2], nx, nz) >= GAP then
		local last = table.remove(self.trail)
		last[1], last[2] = nx, nz
		table.insert(self.trail, 1, last)
	end
end

-- World place of a point on her: along the trail for a serpent, stiff for an island, round the middle for a ring.
function Hunt.along(self: Hunt, at: number, side: number, up: number): (number, number, number, number)
	local x, z, yaw = self.x, self.z, self.yaw
	if self.kind.body == "ring" then
		x, z = x + at, z + side
		return x, self.ctx.height(x, z, self.t) + up - self.depth, z, math.atan2(at, side)
	elseif self.kind.body == "serpent" and at > 0 then
		local n = at / GAP
		local i = min(#self.trail - 1, math.floor(n) + 1)
		local a, b = self.trail[i], self.trail[i + 1]
		local f = min(1, n - math.floor(n))
		x, z = a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f
		yaw = math.atan2(-(a[1] - b[1]), -(a[2] - b[2]))
	else
		x, z = x + sin(yaw) * at, z + cos(yaw) * at
	end
	x, z = x + cos(yaw) * side, z - sin(yaw) * side
	return x, self.ctx.height(x, z, self.t) + up - self.depth, z, yaw
end

function Hunt.where(self: Hunt, id: string): (number, number, number, number)
	local z = self.zone[id].def
	return self:along(z.at, z.side, self:height(z))
end

function Hunt.open(self: Hunt, id: string): boolean
	local s = self.zone[id]
	local z = s.def
	if s.broken or (z.after and (self.broken[z.after] or 0) < (z.needs or 1)) then
		return false
	end
	return z.open == "always" or (z.open == "slack" and self.stage == "slack") or (z.open == "strike" and (self.blow ~= nil or self.low > self.t or self.stage == "slack"))
end

-- Height of a zone now: up on her raised front, or down at the water for a while after a blow and while she is tired.
function Hunt.height(self: Hunt, z: any): number
	return z.down and (self.stage == "slack" or self.stage == "carcass" or self.low > self.t) and z.down or z.up
end

-- For the shell: every zone with its place and whether a blow counts there now.
function Hunt.zones(self: Hunt): { any }
	local out = {}
	for _, id in self.order do
		local x, y, z, yaw = self:where(id)
		table.insert(out, { id = id, x = x, y = y, z = z, yaw = yaw, open = self:open(id), broken = self.zone[id].broken, size = self.zone[id].def.size })
	end
	return out
end

---------------------------------------------------------------------- hurting her

function Hunt.hit(self: Hunt, zoneId: string, amount: number, kind: string): (number, string)
	local s = self.zone[zoneId]
	if self.over or not s or self.stage == "carcass" or amount ~= amount or amount <= 0 then
		return 0, "none"
	end
	if self.stage ~= "hunt" and self.stage ~= "slack" then
		self:force("hunt") -- fired first
	end
	amount = min(amount, H.Longest) * (s.def.weak and s.def.weak[kind] or 1)
	local result = "hit"
	if s.broken then
		amount, result = 0, "broken"
	elseif not self:open(zoneId) then
		amount, result = amount * H.Closed, "shut"
	end
	-- a shut heart can be worn down but never stopped from outside
	s.hp = max(result == "shut" and 1 or 0, s.hp - amount)
	if s.hp <= 0 and not s.broken then
		s.broken, result = true, "broke"
		self.broken[s.def.group] = (self.broken[s.def.group] or 0) + 1
		self.ctx.emit("broke", self, zoneId)
		if s.def.heart then
			self:force("carcass")
			self.ctx.emit("slain", self)
			return amount, "slain"
		end
		self.tired += H.TireBreak
		if self.blow and self.blow.def.group == s.def.group then
			self.blow, self.contact, self.nextBlow = nil, nil, self.t + 4 -- the limb she was lifting is gone
		end
	end
	return amount, result
end

function Hunt.pull(self: Hunt): number
	self.line = self.t
	return self.stage == "slack" and Config.Pull.slack or self.stage == "hunt" and Config.Pull.hunt or Config.Pull.other
end

---------------------------------------------------------------------- her blows

local function strength(self: Hunt, group: string?): number
	if not group then
		return 1
	end
	local n = 0
	for _, id in self.order do
		if self.zone[id].def.group == group then
			n += 1
		end
	end
	return n > 0 and 1 - (self.broken[group] or 0) / n or 1
end

local function choose(self: Hunt, ship: Ship): any
	local d = away(self.x, self.z, ship.x, ship.z)
	local fit, only = {}, nil
	for _, a in self.kind.attacks do
		local under = self.t < self.upAt and (burrows(self) or strides(self) or ring(self) or coils(self) or (Hitbox.Own :: any)[self.kind.id] and (Hitbox.Own :: any)[self.kind.id][a.id]) -- her own body can't strike before she is up again
		if d >= a.near and d <= (strides(self) and strides(self).far or a.far) and strength(self, a.group) > 0 and not under then
			if a.id == self.last then
				only = a
			else
				table.insert(fit, a)
			end
		end
	end
	return fit[1 + math.floor(roll(self) * #fit)] or only
end

local function rage(self: Hunt): number
	for _, id in self.order do
		local s = self.zone[id]
		if s.def.heart then
			for _, r in Config.Rage do
				if s.hp / s.def.hp <= r.left then
					return r.rest
				end
			end
		end
	end
	return 1
end

---------------------------------------------------------------------- what a blow touches

-- struck far from the middle of the blow is a glancing blow
local function glance(c: any, v: any): number
	return 1 - H.Edge * min(1, away(c.b.x, c.b.z, v.x, v.z) / c.def.reach)
end

-- splash: only the water a limb threw up. It shoves and wounds nobody (HITBOX-RULES.md); a blow that is a wave does wound.
local function hitShip(self: Hunt, c: any, ship: any, share: number, splash: boolean)
	local a, b = c.def, c.b
	if not splash then
		self.ctx.strike(ship.id, { amount = a.amount * c.k * share, kind = a.kind, x = b.x, z = b.z })
	end
	if a.push then
		local dx, dz = ship.x - b.x, ship.z - b.z
		local d = sqrt(dx * dx + dz * dz)
		if d < 1 then
			dx, dz, d = b.ax, b.az, 1
		end
		self.ctx.push(ship.id, dx / d * a.push * share, a.push * 0.2 * share, dz / d * a.push * share)
	end
	if a.hold and not splash then
		self.ctx.hold(ship.id, self, a.hold * c.k, 4)
	end
end

local function hitBody(self: Hunt, c: any, who: any, share: number, splash: boolean)
	local dx, dz = who.x - c.b.x, who.z - c.b.z
	local d = max(1, sqrt(dx * dx + dz * dz))
	local push = (c.def.push or 14) * Contact.Throw * share
	self.ctx.wound(who.key, splash and 0 or min(Contact.BodyMost, c.def.amount * Contact.Body * c.k * share), dx / d * push, push * 0.4, dz / d * push)
end

-- The invisible shapes of the blow, looked at in small steps since the last beat: once per blow for each ship and swimmer.
-- What no solid part touched gets the thrown water at the end.
local function touch(self: Hunt)
	local c = self.contact
	if not c then
		return
	end
	local ctx, b = self.ctx, c.b
	local e = self.t - c.at
	b.hx, b.hz, b.turn = self.x, self.z, self.yaw
	local r = c.def.reach + Contact.Wide
	local ships = ctx.near(b.x, b.z, r)
	local bodies = ctx.bodies and ctx.bodies(b.x, b.z, r) or {}
	local still = ctx.level and ctx.level(b.x, b.z, self.t) or 0
	local to = min(e, c.till)
	while c.from <= to do
		local caps = Hitbox.solids(self.kind.id, b, c.from)
		if #caps > 0 then
			for _, ship in ships do
				if not c.hit[ship.id] and Hitbox.ship(caps, ship, ctx.height(ship.x, ship.z, self.t) - still) then
					c.hit[ship.id] = true
					hitShip(self, c, ship, glance(c, ship), false)
				end
			end
			for _, who in bodies do
				if not c.hit[who.key] and Hitbox.body(caps, who.x, who.y - still, who.z) then
					c.hit[who.key] = true
					hitBody(self, c, who, glance(c, who), false)
				end
			end
		end
		c.from += Contact.Step
	end
	if ctx.shapes then
		ctx.shapes(Hitbox.solids(self.kind.id, b, to), still)
	end
	if e < c.till then
		return
	end
	local splash = Hitbox.solid(self.kind.id, c.def.id)
	for _, ship in ships do
		local share = not c.hit[ship.id] and Hitbox.water(self.kind.id, c.def, b, ship.x, 0, ship.z)
		if share then
			hitShip(self, c, ship, share, splash)
		end
	end
	for _, who in bodies do
		local share = not c.hit[who.key] and Hitbox.water(self.kind.id, c.def, b, who.x, who.y - still, who.z)
		if share then
			hitBody(self, c, who, share, splash)
		end
	end
	if c.def.id == "coil" and coils(self) then -- held: she squeezes again
		self.grip = { at = c.at, hit = c.hit, b = b, n = 1 }
	end
	self.contact = nil
	if ctx.shapes then
		ctx.shapes({}, still)
	end
end

-- each squeeze heels the ship over to the other side; she drops when the swell under her goes
local function squeeze(self: Hunt)
	local g = self.grip
	local beat = g and Config.Living.Squeeze[g.n]
	if not beat or self.t < g.at + beat[1] then
		return
	end
	g.n += 1
	for id in g.hit do
		if type(id) == "number" then
			self.ctx.push(id, cos(g.b.yaw) * beat[2], math.abs(beat[2]) * 0.3, -sin(g.b.yaw) * beat[2])
		end
	end
	if not Config.Living.Squeeze[g.n] then
		self.grip = nil
	end
end

local function land(self: Hunt)
	local a, x, z = self.blow.def, self.blow.x, self.blow.z
	self.blow, self.last, self.nextBlow = nil, a.id, self.t + a.rest * rage(self)
	self.low = self.t + Config.Low
	if burrows(self) then
		if a.id == "breach" then -- he stays where he came up
			self.upAt = self.t + Config.Low
		else
			self.moveAt = self.t + Config.Low
			self.upAt = self.moveAt + Config.Living.Hole
		end
	elseif coils(self) or not strides(self) and not ring(self) and Hitbox.Live[self.kind.id] and (Hitbox.Own :: any)[self.kind.id][a.id] then
		self.upAt = self.t + (coils(self) and Config.Living.Free[self.kind.id][a.id] or Config.Living.Back)
	end
	self.ctx.emit("blow", self, a.id, x, z)
	if ring(self) and Config.Living.Ring[a.id] then -- what the closing stones squeeze out, and the slow swell when the sea comes back
		local w = Config.Living.Ring[a.id]
		wave(self, { kind = "ring", x = x, z = z, radius = w.radius, height = w.height, speed = w.speed }, w.long, w.late)
	end
	if a.wave and a.id ~= "drink" then -- her whirlpool began with the warning
		wave(self, { kind = a.wave.kind, x = x, z = z, radius = a.wave.radius, height = a.wave.height, speed = a.wave.speed, spin = a.wave.spin }, 7)
	end
end

local function fight(self: Hunt, ship: Ship, dt: number)
	if self.blow then
		local holes = burrows(self)
		if holes then
			local b = self.blow
			if b.def.id ~= "sickles" and self.t > b.at - b.def.windup + Config.Living.Gone and not b.moved then
				self.depth = self.kind.depth -- he has let himself down; then he is under the told place
				if self.t > b.at - 0.5 then
					b.moved = true
					local back = b.def.id == "feelers" and holes.feelers or 0
					self:burrow(b.x - b.shape.ax * back, b.z - b.shape.az * back)
					self.depth = 0
				end
			end
		elseif strides(self) then
			local walk, b = strides(self), self.blow
			if self.t < b.at - walk.set * 0.5 then
				stride(self, b.sx, b.sz, b.syaw, walk.haste, 0.7, dt)
			end
		elseif self.blow.def.kind == "ram" then
			swim(self, self.blow.x, self.blow.z, self.kind.speed * 1.7, dt)
		end
		local early, late = Hitbox.window(self.kind.id, self.blow.def.id)
		if not self.contact and self.t >= self.blow.at + early then
			local b, a = self.blow, self.blow.def
			self.contact = { def = a, at = b.at, from = early, till = late, hit = {}, k = max(0.35, strength(self, a.group)), b = b.shape }
		end
		if self.t >= self.blow.at then
			land(self)
		end
		return
	end
	if burrows(self) then
		wait(self, ship, dt)
		if self.t < self.nextBlow or self.t < self.upAt then
			return
		end
	elseif strides(self) then
		if self.t > self.low and self.t > self.upAt then -- while the blow lies in the water she does not move
			pace(self, ship, dt)
		end
	else -- circles the ship, always a little ahead of where it goes
		local a, room, lead = self.t * 0.16 / self.big * 1.4, self.kind.room, 60 * self.big
		swim(self, ship.x + cos(a) * room - sin(ship.yaw) * lead, ship.z + sin(a) * room - cos(ship.yaw) * lead, self.kind.speed, dt)
	end
	if self.kind.body == "ring" and away(self.x, self.z, ship.x, ship.z) > (ring(self) and 1.25 or 1.8) * self.kind.room and self.t >= self.nextBlow then
		local was, wasZ = self.x, self.z
		self:place(ship.x - sin(ship.yaw) * self.kind.room, ship.z - cos(ship.yaw) * self.kind.room)
		self.nextBlow = self.t + 7
		if ring(self) and away(was, wasZ, self.x, self.z) < 1 then -- too shallow there: she stays, and waits for the ship to come back
			self.nextBlow = self.t + 1.5
			return
		elseif ring(self) then -- down here, and up again there
			self.upAt = self.t + Config.Living.Leap
			self.nextBlow = self.upAt
			bulge(self, 6.4)
		end
		self.ctx.emit("moved", self)
		return
	end
	if self.t < self.nextBlow then
		return
	end
	local def = choose(self, ship)
	if not def then
		self.nextBlow = self.t + 1
		return
	end
	-- the place is chosen now and does not move: a ship that turns or stops is not there any more
	local lead = def.id == "drink" and 0 or def.windup * 0.8 * ship.speed
	local x, z = ship.x - sin(ship.yaw) * lead, ship.z - cos(ship.yaw) * lead
	if def.id == "drink" or def.id == "stones" then
		x, z = self.x, self.z
	end
	local dx, dz, d = x - self.x, z - self.z, away(self.x, self.z, x, z)
	if d <= 1 then
		dx, dz, d = -sin(self.yaw), -cos(self.yaw), 1
	end
	if def.arm and ring(self) and (d < def.arm[1] or d > def.arm[2]) then
		self.nextBlow = self.t + 0.5 -- her legs don't come down there
		return
	end
	local sx, sz, syaw = 0, 0, 0
	if strides(self) then
		sx, sz, syaw = stand(self, def.id, x, z)
		if away(sx, sz, self.x, self.z) > strides(self).reach or self.ctx.deepness(sx, sz) < Shelf.Deep then
			self.nextBlow = self.t + 0.5 -- she could not be there in time
			return
		end
	end
	local shape = { id = def.id, x = x, z = z, ax = dx / d, az = dz / d, yaw = ship.yaw, hx = self.x, hz = self.z, turn = self.yaw }
	self.blow = { def = def, x = x, z = z, at = self.t + def.windup, shape = shape, sx = sx, sz = sz, syaw = syaw }
	if def.id == "drink" then
		wave(self, { kind = "hollow", x = x, z = z, radius = def.wave.radius, height = def.wave.height, spin = def.wave.spin }, def.windup + 5)
	end
	if coils(self) and Config.Living.Lift[def.id] then -- the sea lifts where her back or her tail comes up
		local w = Config.Living.Lift[def.id]
		wave(self, { kind = "swell", x = x, z = z, radius = w.radius, height = w.height, dirX = 1, dirZ = 0, speed = 0 }, w.long, w.late)
	end
	if burrows(self) and def.id == "feelers" then -- they draw her down a little while they hold her
		wave(self, { kind = "hollow", x = x, z = z, radius = Config.Living.Drag.radius, height = Config.Living.Drag.height }, 7, def.windup - 1.2)
	elseif burrows(self) and def.id == "breach" then
		wave(self, { kind = "swell", x = x, z = z, radius = Config.Living.Bulge.radius, height = Config.Living.Bulge.height, dirX = 1, dirZ = 0, speed = 0 }, 6, def.windup - 2.6)
	end
	self.ctx.emit("windup", self, def.id, x, z, def.windup, def.tell, def.reach, ship.yaw, (ship :: any).beam)
end

---------------------------------------------------------------------- the clock

function Hunt.step(self: Hunt, t: number)
	local dt = min(0.5, t - self.t)
	if dt <= 0 or self.over then
		return
	end
	self.t = t
	self.left -= dt
	for i = #self.waves, 1, -1 do
		if self.waves[i].till <= t then
			table.remove(self.waves, i)
		end
	end
	self.depth += clamp(self.wantDepth - self.depth, -26 * self.big * dt, 26 * self.big * dt)
	if self.stage == "carcass" then
		if self.left <= 0 or self.shares <= 0 and self.heartGone then
			self:finish("slain")
		end
		return
	end
	local ship, why = self.ctx.ship(self.ship)
	if not ship then
		self:finish(why == "sunk" and "taken" or "lost")
		return
	end
	self.seen = ship
	local prey = self.decoy and self.decoy.till > t and self.decoy or ship

	if FOLLOW[self.stage] then
		if self.ctx.deepness(ship.x, ship.z) < Shelf.Deep then
			local tide = self.ctx.tide(t)
			self.shelf = self.shelf or { at = t, tide = tide }
			if tide ~= self.shelf.tide or t - self.shelf.at > Shelf.Longest then
				self:finish("escaped")
				return
			end
		else
			self.shelf = nil
		end
		if self.ctx.sovereign then -- he stands above her: she lets go of a ship that reaches his water
			self.bowed = self.ctx.sovereign(ship.x, ship.z) > 0 and self.bowed + dt or 0
			if self.bowed > Config.Realm.Yield then
				self:finish("yielded")
				return
			end
		end
		if self.home then
			self.beyond = self.ctx.realm(self.kind.id, ship.x, ship.z) < -Config.Realm.Chase and self.beyond + dt or 0
			if self.beyond > Config.Realm.Turn then
				self:finish("escaped")
				return
			end
		end
	end

	if self.stage == "hush" then
		if self.left <= 0 then
			self:force("mark")
		end
	elseif self.stage == "mark" then
		if self.left <= 0 then
			self:force("shadow")
		end
	elseif self.stage == "shadow" then
		if ship.noise > Config.Notice.Loud then
			self.left -= dt * (Config.Notice.Quicken - 1)
		end
		local a, near = t * 0.12 / self.big, 110 * self.big
		swim(self, prey.x + cos(a) * near, prey.z + sin(a) * near, max(self.kind.speed * 0.7, prey.speed * 1.15), dt)
		if self.left <= 0 then
			self:force("measure")
		end
	elseif self.stage == "measure" then
		local abeam, ahead = 150 * self.big, 40 * self.big
		local ax, az = ship.x + cos(ship.yaw) * abeam - sin(ship.yaw) * ahead, ship.z - sin(ship.yaw) * abeam - cos(ship.yaw) * ahead
		if self.anchor then
			local a = self.anchor
			if a[3] then -- harbour lights keep their distance from whoever follows them
				a[1], a[2] = a[1] + a[3] * ship.speed * dt, a[2] + a[4] * ship.speed * dt
			end
			ax, az = a[1], a[2]
		end
		if burrows(self) then
			wait(self, ship, dt)
		elseif strides(self) and self.kind.ask.kind ~= "away" then
			if t > self.upAt then
				pace(self, ship, dt)
			end
		else
			swim(self, ax, az, max(self.kind.speed * 0.6, ship.speed * 1.1), dt)
		end
		if ANSWER[self.kind.ask.kind](self, self.kind.ask, ship, dt) then
			self:finish("letgo")
		elseif self.left <= 0 then
			self:force("hunt")
		end
	else
		local held = t - self.line < 1
		if self.stage == "slack" then
			self.speed = max(0, self.speed - 20 * dt)
			if self.left <= 0 then
				self.tired = 0
				self:force("hunt")
			end
		else
			self.tired = clamp(self.tired + (held and H.Tire or -H.Rest) * dt, 0, 2)
			if self.tired >= 1 and not self.blow and not self.contact then
				self:force("slack")
			else
				fight(self, prey, dt)
				touch(self)
				squeeze(self)
			end
		end
	end
end

---------------------------------------------------------------------- the rite

-- The words count only before the first cut.
function Hunt.words(self: Hunt, who: any): boolean
	if self.stage ~= "carcass" or self.over or self.cuts > 0 or self.spoken then
		return false
	end
	self.spoken = who
	return true
end

-- One of eight shares. Returns the number of the cut; from Free + 1 on it is waste.
function Hunt.cut(self: Hunt, _who: any): (number?, boolean?)
	if self.stage ~= "carcass" or self.over or self.shares <= 0 then
		return nil, nil
	end
	self.shares -= 1
	self.cuts += 1
	return self.cuts, self.cuts > Config.Carcass.Free
end

function Hunt.heart(self: Hunt, where: string): boolean
	if self.stage ~= "carcass" or self.over or self.heartGone or (where ~= "house" and where ~= "sea") then
		return false
	end
	self.heartGone = where
	return true
end

return Hunt
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.LeviathanBelow', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how each leviathan reads from the deck while she is still under water: an outline a little darker than the sea, and before a blow a row of small lights along her flank.
-- Dependencies: none (pure). The sea draws them: SeaRender.below(owner, spots), at most 16 for one owner.
-- Public: spots(kindId, back, zones, t, warn) -> { { x, y, z, radius, colour, strength, light?, lamp?, to? } }; back = her back from head to tail, zones = her hit parts by id,
--   warn 0..1 = how close the next blow is. The lights wake one after another from the head to the tail, the pale eye last: a crew can learn to read it. A spot with lamp = true is only a small shining body, the sea does not paint it.

type Place = { X: number, Y: number, Z: number }
export type Spot = { x: number, y: number, z: number, radius: number, colour: string, strength: number, light: boolean?, lamp: boolean?, to: { x: number, z: number, radius: number }? }

local MOST = 16
local DARK, PALE = "#05171F", "#6F8F98" -- they tint the water (the sea's own agreed dark blue-green, never black); every other colour here shines
local LIGHTS = { first = 0.12, last = 0.72, eye = 0.82, rise = 0.12, radius = 19, eyeRadius = 24, strength = 0.5 } -- shares of the warning
-- The two long ones: studs behind the nose, half width there, strength. Only their first 2,000 studs are drawn, sinking away into the dark: nobody sees where they end.
local LONG = {
	Lotan = {
		line = { { 0, 70, 1 }, { 230, 120, 1 }, { 470, 155, 0.97 }, { 710, 175, 0.92 }, { 950, 178, 0.84 }, { 1190, 176, 0.74 }, { 1430, 172, 0.62 }, { 1670, 168, 0.48 }, { 1910, 160, 0.3 } },
		snout = 88, sway = 130, wave = 0.0021, beat = 0.6,
	},
	Shaqum = {
		line = { { 0, 60, 0.9 }, { 230, 110, 1 }, { 470, 125, 1 }, { 710, 125, 0.94 }, { 950, 125, 0.86 }, { 1190, 125, 0.76 }, { 1430, 125, 0.64 }, { 1670, 125, 0.5 }, { 1910, 125, 0.32 } },
		snout = 60, sway = 170, wave = 0.0031, beat = 0.5,
	},
}
local SHINES = { first = 480, apart = 360, side = 80, radius = 70, strength = 0.2 } -- four soft gleams along Lotan's flank, so she is a body and not a stripe
local Below = {}

local function woken(warn: number, at: number): number
	return math.clamp((warn - at) / LIGHTS.rise, 0, 1)
end

local function row(add, places: { Place }, warn: number, colour: string, eye: Place?, lamps: boolean?, big: number?)
	local k = big or 1
	for i, p in places do
		local at = LIGHTS.first + (LIGHTS.last - LIGHTS.first) * (i - 1) / math.max(#places - 1, 1)
		add(p, k * LIGHTS.radius * (0.85 + 0.3 * math.sin(i * 2.4)), colour, LIGHTS.strength * woken(warn, at), nil, lamps)
	end
	if eye then
		add(eye, k * LIGHTS.eyeRadius, colour, 0.8 * woken(warn, LIGHTS.eye))
	end
end

-- the place `far` studs behind her nose, `side` studs out from the middle
local function along(back: { Place }, far: number, side: number): Place
	local seg, before = 1, 0
	local a, b, long
	repeat
		a, b = back[seg], back[seg + 1]
		long = math.max(math.sqrt((b.X - a.X) ^ 2 + (b.Z - a.Z) ^ 2), 0.01)
		local inside = far <= before + long or seg >= #back - 1
		if not inside then
			before += long
			seg += 1
		end
	until inside
	local k = (far - before) / long
	return { X = a.X + (b.X - a.X) * k - (b.Z - a.Z) / long * side, Y = a.Y + (b.Y - a.Y) * math.min(k, 1), Z = a.Z + (b.Z - a.Z) * k + (b.X - a.X) / long * side }
end

-- strongest in the middle and weak at both ends, so the rest of her sinks into the colour of the water
local function hill(add, back: { Place }, n: number, radius: number, strength: number)
	for i = 1, n do
		local u = (i - 1) / math.max(n - 1, 1)
		local p = back[math.clamp(math.floor((0.05 + 0.9 * u) * #back + 0.5), 1, math.max(#back, 1))]
		if p then
			add(p, radius * (0.8 + 0.4 * math.sin(math.pi * u)), DARK, strength * (0.35 + 0.65 * math.sin(math.pi * u)))
		end
	end
end

local function some(zones: { [string]: Place }, prefix: string, first: number, last: number, step: number): { Place }
	local list = {}
	for i = first, last, step do
		if zones[prefix .. i] then
			table.insert(list, zones[prefix .. i])
		end
	end
	return list
end

local draw: { [string]: (any, { Place }, { [string]: Place }, number, number) -> () } = {}

-- a true outline, eight strokes from the nose backwards with one slow bend running through it; gives back the places along it
local function outline(add, back: { Place }, who: any, t: number): (number, number) -> Place
	local function at(far: number, side: number): Place
		return along(back, far - who.snout, side + who.sway * (0.2 + 0.8 * math.min(far / 1500, 1)) * math.sin(t * who.beat - far * who.wave))
	end
	for i = 1, #who.line - 1 do
		local a, b = who.line[i], who.line[i + 1]
		local q = at(b[1], 0)
		add(at(a[1], 0), a[2], DARK, a[3], { x = q.X, z = q.Z, radius = b[2] })
	end
	return at
end

function draw.Lotan(add, back, _zones, t, warn)
	if #back < 2 then
		return
	end
	local at = outline(add, back, LONG.Lotan, t)
	for i = 0, 3 do
		add(at(SHINES.first + i * SHINES.apart, SHINES.side), SHINES.radius, PALE, SHINES.strength)
	end
	local flank = {}
	for i = 0, 4 do
		table.insert(flank, at(300 + i * 260, 110))
	end
	row(add, flank, warn, "#C9D2FF", at(150, 60), true, 2.6)
end

-- the sea goes dark over a whole hill, the edge of her back lights up
function draw.Kishar(add, back, _zones, _t, warn)
	hill(add, back, 5, 520, 0.8)
	if #back >= 2 then
		local shore = {}
		for i = 1, 7 do
			table.insert(shore, along(back, i * 190, 470))
		end
		row(add, shore, warn, "#BFE6DD", along(back, 20, 60), nil, 3)
	end
end

-- one dark line under the ice without an end; before a blow the five feelers show, pale, and then the place where the sickles are
function draw.Shaqum(add, back, zones, t, warn)
	if #back < 2 then
		return
	end
	outline(add, back, LONG.Shaqum, t)
	row(add, some(zones, "feeler", 1, 5, 1), warn, "#9FD8E8", back[1], nil, 2.4)
end

-- two lamps, as if a harbour lay down there. They go out first; then the arms show where they are.
function draw.Nuru(add, back, zones, t, warn)
	for i, id in { "lantern1L", "lantern1R" } do
		if zones[id] then
			add(zones[id], 95, "#7FE6D8", (0.42 + 0.06 * math.sin(t * 0.7 + i * 2)) * math.clamp(1.2 - warn * 4, 0, 1))
		end
	end
	hill(add, back, 4, 380, 0.35 + 0.55 * warn)
	local arms = {}
	for i = 1, 3 do
		for _, s in { "L", "R" } do
			table.insert(arms, zones["arm" .. i .. s])
		end
	end
	row(add, arms, warn, "#7FE6D8", nil, nil, 3)
end

-- the water darkens in a ring; every second stone lights up in turn, the throat last
function draw.Labbu(add, _back, zones, _t, warn)
	local waking = warn > LIGHTS.first
	for _, p in some(zones, "stone", 1, 8, waking and 2 or 1) do
		add(p, waking and 170 or 130, DARK, 0.75)
	end
	row(add, some(zones, "stone", 2, 8, 2), warn, "#C9F2E6", zones.throat, nil, 3.4)
end

function Below.spots(kindId: string, back: { any }, zones: { [string]: any }, t: number, warn: number): { Spot }
	local list: { Spot } = {}
	local drawn = 0
	local fn = draw[kindId]
	if fn then
		fn(function(p: Place, radius: number, colour: string, strength: number, to: any?, lamp: boolean?)
			if (lamp or drawn < MOST) and strength > 0.02 then
				drawn += lamp and 0 or 1
				table.insert(list, { x = p.X, y = p.Y, z = p.Z, radius = radius, colour = colour, strength = math.clamp(strength, 0, 1), light = colour ~= DARK and colour ~= PALE, lamp = lamp, to = to })
			end
		end, back, zones, t, warn)
	end
	return list
end

return Below
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.LeviathanRealms', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the waters each leviathan holds: where they lie, how they look on the chart, and the sign a sailor sees on crossing the border.
-- Dependencies: none, so the server, the client, the chart and the offline tests read the same places.
-- The sea around StormWall is the Storm Sovereign's. He stands above all five in the sea goddess's love (the owner, Dec 30), so none of them holds, hunts or follows there.
-- Public: Realms.Order, Realms.List[kindId], .inside(kindId, x, z) -> studs inside her border (below 0 = outside), .at(x, z) -> kindId?, studs, .heart(kindId, x, z) -> boolean, .Sovereign, .sovereign(x, z) -> studs inside his water,
--   .Passage, .passage(x, z) -> ice 0..1, veil 0..1, push 0..1, dirX, dirZ: the frozen end of the world in the north, for ships, swimmers, sky and sea alike.
--
-- A realm is a few stretches of water { x1, z1, x2, z2, r }: everything within r studs of the line between two places. Lanes of open sea lie between the realms.

export type Realm = { name: string, line: string, sign: string, hearts: { { number } }, waters: { { number } }, hold: { number } }

local Realms = {}
Realms.Order = { "Kishar", "Lotan", "Shaqum", "Nuru", "Labbu" }
Realms.List = {
	Kishar = { -- the smallest, and the closest to land: she walks to and fro before the Orchard
		name = "The Walking Shore", line = "A coast that is on no chart, and never in the same place twice.", sign = "A ring runs over the water. Then another, as slow as footsteps.",
		hearts = { { -17000, 1900 } }, waters = { { -19800, 2100, -17000, 1900, 1400 }, { -17000, 1900, -14300, 900, 1400 } }, hold = { -10800, 1000 },
	},
	Lotan = { -- one long bend round the south-western cape, as she lies in it, well clear of the Sovereign
		name = "The Thunder Road", line = "Thunder runs under the water here. It has a spine.", sign = "Lightning strikes the same place three times.",
		hearts = { { -25000, 10500 } }, waters = { { -23800, 4600, -25000, 8000, 1900 }, { -25000, 8000, -25000, 12600, 1900 }, { -25000, 12600, -23300, 16400, 1900 }, { -23300, 16400, -19800, 18100, 1900 } }, hold = { -20800, 11000 },
	},
	Shaqum = { -- a belt along the whole north coast: he is long enough to lie under all of it
		name = "The Shut Ice", line = "He lies under all of it at once.", sign = "The wind drops. There is no sound left but yours.",
		hearts = { { -2500, -19700 }, { 5700, -19550 } },
		waters = { { -11600, -18300, -7500, -19300, 1900 }, { -7500, -19300, -2500, -19700, 1900 }, { -2500, -19700, 3000, -19700, 1900 }, { 3000, -19700, 8500, -19400, 1900 }, { 8500, -19400, 13200, -18300, 1900 } }, hold = { -998, -14825 },
	},
	Nuru = { -- three roads of lights, and no harbour at the end of any
		name = "The False Roads", line = "Three harbours on a coast that has none.", sign = "Harbour lights ahead. The chart shows no harbour.",
		hearts = { { 7300, 18300 } }, waters = { { 1200, 18000, 7300, 18300, 1500 }, { 7300, 18300, 13400, 17800, 1500 }, { 7300, 18300, 7200, 16300, 1500 } }, hold = { 7077, 13775 },
	},
	Labbu = { -- five rings that stand apart; she is under one of them
		name = "The Five Rings", line = "Five rings of stone. Four are stone.", sign = "Standing stones break the water, in a ring too round to be rock.",
		hearts = { { 20500, -12000 }, { 23800, -7600 }, { 25600, -2400 }, { 25400, 3000 }, { 22600, 7600 } },
		waters = { { 20500, -12000, 20500, -12000, 1600 }, { 23800, -7600, 23800, -7600, 1600 }, { 25600, -2400, 25600, -2400, 1600 }, { 25400, 3000, 25400, 3000, 1600 }, { 22600, 7600, 22600, 7600, 1600 } }, hold = { 14420, -7180 },
	},
} :: { [string]: Realm }

-- What he does himself, and what he gives, is the owner's to say: here he only makes the leviathans yield.
Realms.Sovereign = {
	name = "The Sovereign's Water", line = "Whatever hunts in the rest of the sea does not hunt here.", sign = "Thunder overhead. Under the keel, nothing dares to follow.",
	waters = { { -17500, -5400, -23600, -4700, 3900 }, { -17800, -7500, -23200, -8200, 3900 } },
}

-- The owner, Dec 30: Shaqum's northern sea is a Drake Passage. Withered, full of ice, it throws ships and swimmers back to the ice on shore, and nobody sees what is outside.
-- The line runs west to east along the middle of his belt and on past both ends, so there is no way round. Studs north of the line: the ice is full at 0, the veil shut and the push whole well before the chart ends.
Realms.Passage = {
	name = "The Passage", line = "Every wind there blows home.", sign = "The ice closes ahead. The sea is carrying you back.",
	path = { { -11600, -18300 }, { -7500, -19300 }, { -2500, -19700 }, { 3000, -19700 }, { 8500, -19400 }, { 13200, -18300 } },
	Ice = { -1900, 0 }, Veil = { -600, 900 }, Push = { 200, 1500 },
	Over = 1.3, -- at push 1 the sea carries a ship back at 1.3 times the best speed that hull can make, a swimmer at 1.3 times theirs: no sail, oar or boon gets through
}

Realms.Heart = 700 -- this close to a heart of the realm she knows of you at once

local function within(waters: { { number } }, x: number, z: number): number
	local best = -math.huge
	for _, c in waters do
		local ax, az = c[3] - c[1], c[4] - c[2]
		local long = ax * ax + az * az
		local along = long > 0 and math.clamp(((x - c[1]) * ax + (z - c[2]) * az) / long, 0, 1) or 0
		best = math.max(best, c[5] - math.sqrt((x - c[1] - ax * along) ^ 2 + (z - c[2] - az * along) ^ 2))
	end
	return best
end

function Realms.inside(kindId: string, x: number, z: number): number
	local realm = Realms.List[kindId]
	return realm and within(realm.waters, x, z) or -math.huge
end

function Realms.sovereign(x: number, z: number): number
	return within(Realms.Sovereign.waters, x, z)
end

local function ramp(range: { number }, at: number): number
	local t = math.clamp((at - range[1]) / (range[2] - range[1]), 0, 1)
	return t * t * (3 - 2 * t)
end

function Realms.passage(x: number, z: number): (number, number, number, number, number)
	local path = Realms.Passage.path
	local a, b = path[1], path[2]
	for i = 2, #path - 1 do
		if x > path[i][1] then
			a, b = path[i], path[i + 1]
		end
	end
	local along = (x - a[1]) / (b[1] - a[1])
	local free = along < 0 or along > 1 -- past the ends the line runs straight on
	local slope = free and 0 or (b[2] - a[2]) / (b[1] - a[1])
	local level = math.sqrt(1 + slope * slope)
	local north = (a[2] + (b[2] - a[2]) * math.clamp(along, 0, 1) - z) / level
	return ramp(Realms.Passage.Ice, north), ramp(Realms.Passage.Veil, north), ramp(Realms.Passage.Push, north), -slope / level, 1 / level
end

function Realms.at(x: number, z: number): (string?, number)
	for _, id in Realms.Order do
		local studs = Realms.inside(id, x, z)
		if studs > 0 then
			return id, studs
		end
	end
	return nil, 0
end

function Realms.heart(kindId: string, x: number, z: number): boolean
	local realm = Realms.List[kindId]
	for _, h in realm and realm.hearts or {} do
		if (x - h[1]) ^ 2 + (z - h[2]) ^ 2 < Realms.Heart ^ 2 then
			return true
		end
	end
	return false
end

return Realms
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.GoddessStage', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: her blessing as pure motion: where every coil, eye, the swimmer and the light are at second t of the scene (0 to 14). Nothing here touches the game.
-- Dependencies: none. Same numbers as the film (project file leviathans/round-3, scene `blessing`); offline-tests/goddess_test.py holds both against each other.
-- Public: Seconds, Tilt; coils(t) -> { { mesh, near (no farther off than she is), places, aims, ups } }, eyes(t) -> { { near, at, back, size, yaw, pitch, open } }, head(t), swimmer(t), light(t) -> at, strength.
--   Space of the scene: the eye of the viewer at 0,0,0 looking along +z with y up, so the right of the picture is -x.

local Stage = { Seconds = 14, Tilt = 50 }
type V = vector
local vec, dot, cross = vector.create, vector.dot, vector.cross
local unit, long = vector.normalize, vector.magnitude

local TY = math.tan(math.rad(Stage.Tilt / 2))
local TX = TY * 16 / 9
local JOINTS = 24 -- bones of one coil
local THICK = 1.35 -- how much bigger than its model a coil is laid
local LENGTH = 1960 * THICK
local RADIUS = { L = 98 * THICK, M = 78 * THICK, S = 58 * THICK } -- the three thicknesses there are models of
local REACH = 33 -- how far an eye of size 1 pushes the coils apart

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (u * (u * 6 - 15) + 10)
end
local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end
-- a value that rests at each key and eases between them: { second, value, second, value, ... }
local function key(t: number, k: { number }): number
	if t <= k[1] then
		return k[2]
	end
	for i = 3, #k, 2 do
		if t < k[i] then
			return lerp(k[i - 1], k[i + 1], smooth((t - k[i - 2]) / (k[i] - k[i - 2])))
		end
	end
	return k[#k]
end
Stage.key = key

-- a place in the picture: right and up from -1 to 1, and how far off
local function at(right: number, up: number, far: number): V
	return vec(-right * far * TX, up * far * TY, far)
end

---------------------------------------------------------------------- paths

type Path = { p: { V }, s: { number }, long: number }

-- lengths along a row of points
local function measure(p: { V }): Path
	local s = table.create(#p, 0)
	for i = 2, #p do
		s[i] = s[i - 1] + long(p[i] - p[i - 1])
	end
	return { p = p, s = s, long = s[#p] }
end

-- a soft curve through a few points (centripetal, as in the film), cut into short pieces
local function curve(list: { V }): Path
	local out = { list[1] }
	for i = 1, #list - 1 do
		local b, c = list[i], list[i + 1]
		local a, d = list[i - 1] or (b * 2 - c), list[i + 2] or (c * 2 - b)
		local ab, bc, cd = math.sqrt(math.max(long(b - a), 1e-4)), math.sqrt(long(c - b)), math.sqrt(math.max(long(d - c), 1e-4))
		local m1 = ((b - a) / ab - (c - a) / (ab + bc) + (c - b) / bc) * bc
		local m2 = ((c - b) / bc - (d - b) / (bc + cd) + (d - c) / cd) * bc
		for k = 1, 40 do
			local u = k / 40
			local u2, u3 = u * u, u * u * u
			table.insert(out, b * (2 * u3 - 3 * u2 + 1) + m1 * (u3 - 2 * u2 + u) + c * (3 * u2 - 2 * u3) + m2 * (u3 - u2))
		end
	end
	return measure(out)
end

-- the point `s` studs along; past the ends it goes straight on. `from` = where the last search ended, so a walk along the path is cheap.
local function along(path: Path, s: number, from: number?): (V, number)
	local p, l = path.p, path.s
	local n = #p
	if s <= 0 then
		return p[1] + unit(p[2] - p[1]) * s, 1
	elseif s >= path.long then
		return p[n] + unit(p[n] - p[n - 1]) * (s - path.long), n - 1
	end
	local i = from or 1
	while l[i + 1] < s do
		i += 1
	end
	return p[i] + (p[i + 1] - p[i]) * ((s - l[i]) / (l[i + 1] - l[i])), i
end

---------------------------------------------------------------------- her body

-- Two coils lie against each other along `line`; where they part, an eye looks out: the coils are its lids. eyes: right, up, size, second it opens, second it blinks.
type Pair = { upper: string, lower: string, side: boolean?, near: boolean?, line: { V }, eyes: { { number } } }
local SEAMS: { Pair } = {
	{ upper = "L", lower = "L", line = { at(-1.75, 0.48, 1080), at(-1.22, 0.5, 1010), at(-0.72, 0.34, 1000), at(-0.4, -0.1, 1040), at(0, -0.62, 1100) }, eyes = { { -0.8, 0.4, 2.2, 4.3, 7.9 }, { -0.46, -0.02, 1.2, 6.3, 8.6 } } },
	{ upper = "M", lower = "S", line = { at(-1.6, 1.12, 1560), at(-1.05, 0.78, 1500), at(-0.52, 0.86, 1480), at(-0.05, 1.25, 1500) }, eyes = { { -0.8, 0.8, 1.7, 5, 8.2 }, { -0.22, 1, 1.1, 7, 9 } } },
	{ upper = "M", lower = "M", side = true, line = { at(1.3, 1.7, 980), at(1, 0.95, 960), at(0.8, 0.2, 950), at(0.86, -0.45, 960), at(1.1, -1.2, 980) }, eyes = { { 0.8, 0.16, 1.9, 4.9, 9.9 }, { 0.86, -0.46, 1.1, 6.7, 8.4 } } },
	{ upper = "L", lower = "M", near = true, line = { at(-1.7, -0.85, 820), at(-0.95, -0.62, 790), at(-0.25, -0.98, 780), at(0.5, -0.84, 780), at(1.15, -1.12, 800) }, eyes = { { -0.88, -0.62, 1.9, 5.6, 8.8 }, { 0.52, -0.84, 1.35, 5.2, 7.7 } } },
	{ upper = "S", lower = "S", line = { at(-0.05, 1.35, 1680), at(0.42, 0.8, 1640), at(0.98, 0.74, 1620), at(1.7, 0.46, 1650) }, eyes = { { 0.44, 0.79, 1.4, 5.9, 9.3 }, { 0.88, 0.74, 1.9, 6.1, 8.1 } } },
	{ upper = "S", lower = "S", line = { at(-1.5, -0.42, 2000), at(-0.55, -0.16, 1980), at(0.1, 0.1, 1960), at(0.68, 0.16, 1940), at(1.5, -0.16, 1960) }, eyes = { { 0.6, 0.15, 1.3, 6.5, 8.5 }, { -0.72, -0.2, 1.3, 7.2, 9.2 } } },
}
-- Single coils cross in front of them and behind: roll, studs it slides and from which second.
type Single = { mesh: string, near: boolean?, roll: number, slide: number, from: number, line: { V } }
local SINGLES: { Single } = {
	{ mesh = "M", near = true, roll = 2.2, slide = 90, from = 1, line = { at(-1.35, 1.5, 720), at(-1.13, 0.95, 700), at(-1.26, 0.35, 690), at(-1.75, -0.05, 680) } },
	{ mesh = "S", near = true, roll = -1.8, slide = -80, from = 2, line = { at(1.75, -0.22, 690), at(1.22, -0.62, 680), at(0.98, -1.02, 680), at(1.05, -1.6, 700) } },
	{ mesh = "L", roll = 1.7, slide = -110, from = 2.2, line = { at(1.75, 1.25, 1290), at(1.02, 0.62, 1260), at(0.58, 0.02, 1260), at(0.4, -0.45, 1270), at(0.75, -0.95, 1280), at(1.2, -1.5, 1290) } },
	{ mesh = "L", roll = 2, slide = 80, from = 0.6, line = { at(-0.8, -1.5, 1270), at(-0.42, -0.62, 1260), at(-0.6, 0.1, 1255), at(-0.98, 0.6, 1260), at(-1.15, 1.5, 1280) } },
	{ mesh = "L", roll = 1.6, slide = 100, from = 1.6, line = { at(-1.8, 0.55, 2350), at(-0.6, 0.4, 2300), at(0.22, 0.62, 2300), at(1.1, 0.22, 2300), at(1.8, 0.55, 2350) } },
	{ mesh = "M", roll = -2, slide = -90, from = 2.7, line = { at(-0.25, -1.5, 1720), at(0.02, -0.62, 1690), at(0.58, -0.32, 1680), at(1.22, -0.52, 1690), at(1.8, -0.3, 1700) } },
	{ mesh = "S", roll = 1.9, slide = -60, from = 3.6, line = { at(-1.8, -0.15, 1380), at(-1.15, -0.38, 1300), at(-0.72, -0.95, 1290), at(-0.3, -1.5, 1300) } },
	{ mesh = "S", roll = 2.1, slide = 60, from = 2, line = { at(-0.62, 1.6, 1950), at(-0.22, 0.72, 1950), at(0.12, 0.3, 2140), at(0.7, -0.1, 2180), at(1.05, -0.75, 2100), at(1.2, -1.5, 2000) } },
}
local LID = 1.45 -- roll of a coil that is a lid: its pale edge lies along the seam
local STEPS = 44

type Eye = { s0: number, size: number, wide: number, opens: number, blinks: number, n: number }
type Seam = { path: Path, s: { number }, c: { V }, n: { V }, eyes: { Eye }, sway: number, roll: number, turns: { number } }

local function framed(path: Path, s: number, side: boolean?): (V, V, V)
	local c = along(path, s)
	local d = unit(along(path, s + 6) - along(path, s - 6))
	local v = unit(c)
	local n = unit(cross(d, v))
	if side and n.x > 0 or not side and n.y < 0 then
		n = -n
	end
	return c, n, v
end

local seams: { Seam } = {}
for i, def in SEAMS do
	local path = curve(def.line)
	local seam: Seam = { path = path, s = {}, c = {}, n = {}, eyes = {}, turns = {}, sway = (i - 1) * 1.7, roll = LID + 0.12 * math.sin((i - 1) * 2.3) }
	for k = 0, STEPS do
		local s = path.long * (k / STEPS * 1.2 - 0.1)
		seam.s[k + 1] = s
		seam.c[k + 1], seam.n[k + 1] = framed(path, s, def.side)
	end
	for k, e in def.eyes do
		local best, s0 = math.huge, 0
		for j = 0, 200 do
			local c = along(path, path.long * j / 200)
			local off = (-c.x / c.z / TX - e[1]) ^ 2 + ((c.y / c.z / TY - e[2]) * 0.56) ^ 2
			if off < best then
				best, s0 = off, path.long * j / 200
			end
		end
		table.insert(seam.eyes, { s0 = s0, size = e[3], wide = math.max(80, 0.9 * math.sqrt(2 * e[3] * 42 * math.max(RADIUS[def.upper], RADIUS[def.lower]))), opens = e[4], blinks = e[5], n = (i - 1) * 2 + k - 1 })
	end
	table.insert(seams, seam)
end
local singles = {}
for i, def in SINGLES do
	singles[i] = curve(def.line)
end

-- The eye pushes its lids apart, slowly, stops half way, then all the way. Now and then they press shut for a moment.
local function opened(e: Eye, t: number): number
	local to, shut = e.opens, e.n % 3 == 0 and 1 or 0.12
	return key(t, { to - 0.5, 0, to + 0.5, 0.55, to + 0.9, 0.48, to + 1.7, 1, e.blinks, 1, e.blinks + 0.13, shut, e.blinks + 0.42, 1, 11.4 + e.n * 0.12, 1, 12.2 + e.n * 0.12, 0 })
end
-- An opening is as long as its lids need: bent tighter than a coil is thick, the skin would fold over itself.
local function gap(seam: Seam, s: number, open: { number }): number
	local g = -4
	for i, e in seam.eyes do
		if open[i] > 0 then
			g += open[i] * e.size * REACH * math.exp(-((s - e.s0) / e.wide) ^ 2)
		end
	end
	return g
end
local function wave(seam: Seam, s: number, t: number): number
	return 13 * math.sin(t * 0.6 - s * 0.0045 + seam.sway)
end

export type Coil = { mesh: string, near: boolean, places: { V }, aims: { V }, ups: { V } }

-- lays the bones along the path; every bone looks along it, and none is twisted against the one before
local function lay(mesh: string, near: boolean?, roll: number, place: (number) -> V): Coil
	local places: { V }, aims: { V }, ups: { V } = {}, {}, {}
	for i = 1, JOINTS do
		places[i] = place(((i - 1) / (JOINTS - 1) - 0.5) * LENGTH)
	end
	local u = vec(0, 1, 0)
	local c, s = math.cos(roll), math.sin(roll)
	for i = 1, JOINTS do
		local a = unit(places[math.min(i + 1, JOINTS)] - places[math.max(i - 1, 1)])
		u = unit(u - a * dot(u, a))
		aims[i] = a
		ups[i] = u * c - cross(u, a) * s
	end
	return { mesh = mesh, near = near == true, places = places, aims = aims, ups = ups }
end

function Stage.coils(t: number): { Coil }
	local list = {}
	for i, def in SINGLES do
		local path, slid, from = singles[i], key(t, { def.from, 0, def.from + 4.4, 1, def.from + 5.4, 0.97 }) * def.slide, 1
		table.insert(list, lay(def.mesh, def.near, def.roll, function(s)
			local p
			p, from = along(path, path.long * 0.5 + s + slid, from)
			return p + vec(0, 16 * math.sin(t * 0.55 - s * 0.004 + def.roll), 0)
		end))
	end
	for i, seam in seams do
		local def, open = SEAMS[i], {}
		for k, e in seam.eyes do
			open[k] = opened(e, t)
		end
		for lid = 1, 2 do
			local mesh, sign, wide = lid == 1 and def.upper or def.lower, lid == 1 and 1 or -1, lid == 1 and 1.28 or 0.72
			local r, pts: { V }, before = RADIUS[mesh] * 0.93, {}, 0
			for k = 1, STEPS + 1 do
				local s = seam.s[k]
				pts[k] = seam.c[k] + seam.n[k] * (wave(seam, s, t) + sign * (r + gap(seam, s, open) * wide))
				if k > 1 and s <= seam.eyes[1].s0 then
					before += long(pts[k] - pts[k - 1])
				end
			end
			-- one bone of the coil always lies right beside the first eye, so the lid bends where it should
			local path, step, from = measure(pts), LENGTH / (JOINTS - 1), 1
			local shift = before - path.long * 0.5 + step * 0.5
			seam.turns[lid] = seam.turns[lid] or math.floor(shift / step) -- counted once: counted anew, the skin would leap by a whole bone
			shift -= seam.turns[lid] * step
			table.insert(list, lay(mesh, def.near, sign * seam.roll, function(s)
				local p
				p, from = along(path, path.long * 0.5 + s + shift, from)
				return p
			end))
		end
	end
	return list
end

local LOOKED = at(0.4, -0.4, 430) -- where her eyes meet: a little before the swimmer

export type Look = { near: boolean, at: V, back: V, size: number, yaw: number, pitch: number, open: number }

-- The eyeballs lie behind the seams, the largest deeper, or its back would push through a lid. They open looking past the swimmer, wait, and find them a moment late, a little too far first.
function Stage.eyes(t: number): { Look }
	local list = {}
	for i, seam in seams do
		local def, open = SEAMS[i], {}
		for k, e in seam.eyes do
			open[k] = opened(e, t)
		end
		local thin = math.min(RADIUS[def.upper], RADIUS[def.lower])
		for k, e in seam.eyes do
			local c, n, v = framed(seam.path, e.s0, def.side)
			local size = e.size * 2.15
			local p = c + n * (wave(seam, e.s0, t) + gap(seam, e.s0, open) * 0.28) + v * (size * 30 + thin + math.max(0, e.size - 1.9) * 180)
			local back = -v
			local right = unit(cross(vec(0, 1, 0), back))
			local up = cross(back, right)
			local f = unit(LOOKED - p)
			local found = e.opens + 1.35 + (e.n * 0.61) % 1.1
			local k2 = key(t, { found, 0, found + 0.22, 1.12, found + 0.5, 1 })
			local past = (e.n % 2 == 1 and -1 or 1) * 0.42 + 0.05 * math.sin(t * 0.9 + e.n)
			table.insert(list, {
				near = def.near == true, at = p, back = back, size = size, open = open[k],
				yaw = math.clamp(lerp(past, math.atan2(dot(f, right), dot(f, back)), k2), -0.62, 0.62),
				pitch = math.clamp(lerp((e.n % 3 - 1) * 0.22, -math.asin(math.clamp(dot(f, up), -1, 1)), k2), -0.45, 0.45),
			})
		end
	end
	return list
end

function Stage.swimmer(t: number): (V, number, number)
	return at(0.4, -0.4, 96) + vec(0, key(t, { 0, -3, 4, 0, 9, 1.2 }), 0), key(t, { 0, 0.7, 5, 0.25 }), key(t, { 0, -1.15, 5.4, -0.62, 8, -0.7 })
end

-- the light she gives: it leaves her mouth and comes down to the swimmer
function Stage.light(t: number, mouth: V): (V, number)
	local to = Stage.swimmer(t)
	return mouth + (to - mouth) * key(t, { 5.6, 0.12, 9.2, 0.9 }), key(t, { 5.4, 0, 7.8, 1 })
end

return Stage
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.GoddessPose', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: her movement at a blessing, baked from the film by model/game/pose.py. Data only; do not edit by hand.
-- Dependencies: none. GoddessScene.lua plays it.
-- Public: Step, Keys, Size, Place (nine numbers of her turn, row by row), At (where she stands at every key), Joints { name, mean turn x y z, reach }, Steps (one byte per joint and axis, key after key, base64).

return {
	Step = 0.5,
	Keys = 29,
	Size = 2.15,
	Place = { -0.3515, -0.2767, -0.8944, 0, 0.9553, -0.2955, 0.9362, -0.1039, -0.3358 },
	At = { vector.create(477.40, -1032.17, 1084.88), vector.create(476.91, -1032.69, 1084.02), vector.create(470.15, -1040.69, 1071.39), vector.create(453.12, -1061.32, 1037.72), vector.create(429.26, -1091.45, 984.87), vector.create(405.43, -1123.66, 922.08), vector.create(387.18, -1150.86, 861.86), vector.create(376.28, -1169.19, 815.90), vector.create(371.48, -1178.25, 790.97), vector.create(370.43, -1180.39, 784.87), vector.create(370.45, -1180.43, 784.85), vector.create(370.47, -1180.45, 784.85), vector.create(370.48, -1180.47, 784.86), vector.create(370.49, -1180.48, 784.86), vector.create(370.49, -1180.47, 784.86), vector.create(370.48, -1180.47, 784.86), vector.create(370.48, -1180.47, 784.87), vector.create(370.48, -1180.47, 784.87), vector.create(370.46, -1180.45, 784.87), vector.create(370.44, -1180.43, 784.87), vector.create(370.42, -1180.40, 784.86), vector.create(370.40, -1180.39, 784.86), vector.create(370.39, -1180.37, 784.85), vector.create(370.39, -1180.37, 784.85), vector.create(370.40, -1180.38, 784.85), vector.create(370.40, -1180.38, 784.85), vector.create(370.40, -1180.38, 784.85), vector.create(370.41, -1180.40, 784.85), vector.create(370.44, -1180.43, 784.86) },
	Joints = {
	{ "spine0", 0.0001082, -3.941e-05, 0.000217, 0.001417 },
	{ "spine1", 0.02713, -0.0001001, 0.0005059, 0.003086 },
	{ "spine2", 0.04056, -0.0001104, 0.0005352, 0.003766 },
	{ "spine3", 0.0405, -0.0001163, 0.0005619, 0.004506 },
	{ "spine4", 0.03478, -0.0001474, 0.0005837, 0.02508 },
	{ "spine5", 0.007337, -0.000146, 0.0006122, 0.02555 },
	{ "spine6", -0.006424, 0.00581, 0.0007432, 0.02593 },
	{ "spine7", -0.03327, 0.005815, 0.0006723, 0.02585 },
	{ "spine8", 0.04243, 0.005764, 0.0009612, 0.0257 },
	{ "spine9", 0.04964, 0.005763, 0.0009895, 0.02544 },
	{ "spine10", 0.04986, 0.005783, 0.0009923, 0.02522 },
	{ "spine11", 0.05, 0.005798, 0.001007, 0.02493 },
	{ "spine12", 0.04676, 0.005814, 0.001008, 0.0246 },
	{ "spine13", 0.04367, 0.005845, 0.001003, 0.02411 },
	{ "spine14", 0.0329, 0.005865, 0.000931, 0.01631 },
	{ "spine15", 0.02938, 0.005871, 0.0009391, 0.01643 },
	{ "spine16", 0.02589, 0.005889, 0.00095, 0.01652 },
	{ "spine17", 0.02243, 0.005901, 0.0009643, 0.0166 },
	{ "spine18", 0.02241, 0.005892, 0.0009977, 0.01668 },
	{ "spine19", 0.02238, 0.005893, 0.001018, 0.01674 },
	{ "spine20", 0.02239, -0.0002142, 0.00104, 0.008607 },
	{ "spine21", 0.02244, -0.0002193, 0.001065, 0.008809 },
	{ "spine22", -0.03909, -0.0001907, 0.001098, 0.009047 },
	{ "spine23", -0.03912, -0.0001949, 0.001124, 0.009251 },
	{ "spine24", -0.03911, -0.0002027, 0.001164, 0.009455 },
	{ "spine25", -0.03907, -0.0002093, 0.001189, 0.009652 },
	{ "spine26", -0.03909, -0.0002134, 0.001214, 0.009871 },
	{ "spine27", -0.03912, -0.0002174, 0.00124, 0.01007 },
	{ "spine28", -0.03912, -0.0002212, 0.001266, 0.01027 },
	{ "spine29", 0.001288, -0.0002525, 0.001262, 0.01033 },
	{ "spine30", 0.001136, -0.0002487, 0.001238, 0.01037 },
	{ "spine31", 0.0009305, -0.0002567, 0.001275, 0.0104 },
	{ "spine32", 0.0007942, -0.0002643, 0.001314, 0.01047 },
	{ "spine33", 0.0008686, -0.0002675, 0.001329, 0.0107 },
	{ "back0L0", 0.04212, 0.0005728, -0.0002424, 0.07798 },
	{ "back0L1", 0.04032, 0.00204, -0.00104, 0.1367 },
	{ "back0L2", 0.02465, 0.002618, -0.003793, 0.16 },
	{ "back0L3", 0.004205, 0.003242, -0.01427, 0.1683 },
	{ "back0L4", -0.005665, 0.00456, -0.01826, 0.1538 },
	{ "back0R0", 0.0407, 7.043e-05, 0.001054, 0.07932 },
	{ "back0R1", 0.03507, 0.0006838, 0.004456, 0.1237 },
	{ "back0R2", 0.02026, 0.0009966, 0.006422, 0.1354 },
	{ "back0R3", -0.002083, 0.001759, 0.01799, 0.1362 },
	{ "back0R4", -0.001299, 0.001774, 0.02188, 0.1637 },
	{ "back1R0", 0.3527, 0.0001991, 0.0008913, 0.02366 },
	{ "back1R1", 0.3596, 0.0005873, 0.0009087, 0.06489 },
	{ "back1R2", 0.01917, 5.732e-05, -0.000413, 0.07191 },
	{ "back1R3", 0.02272, -0.001553, -0.0002758, 0.08477 },
	{ "back1R4", 0.02627, -0.001622, -0.0001686, 0.09743 },
	{ "back1R5", 0.01818, -0.00166, -0.0003352, 0.09836 },
	{ "back1R6", 0.006036, -0.001674, -0.0001779, 0.09634 },
	{ "back1L0", 0.3461, -0.001251, 0.002468, 0.0275 },
	{ "back1L1", 0.3383, -0.004599, 0.006414, 0.08089 },
	{ "back1L2", 0.008612, -0.004625, 0.008823, 0.09041 },
	{ "back1L3", 0.01761, -0.006017, 0.01048, 0.1083 },
	{ "back1L4", 0.02157, -0.003604, 0.004499, 0.1189 },
	{ "back1L5", 0.02484, -0.004489, 0.0079, 0.1393 },
	{ "back2R0", 0.001181, 0.0003712, -0.001854, 0.02566 },
	{ "back2R1", -0.003602, 0.0005647, -0.005024, 0.08234 },
	{ "back2R2", -0.005595, 0.0005313, -0.01112, 0.1042 },
	{ "back2R3", -0.006509, 0.0009436, -0.02946, 0.1249 },
	{ "back2R4", -0.002527, 0.0005994, -0.0341, 0.1508 },
	{ "back2R5", 0.003883, 9.775e-05, -0.03887, 0.1799 },
	{ "armL0", 0.01899, 0.347, 0.001593, 0.3221 },
	{ "armL1", 0.01188, -0.0003173, -0.004905, 0.2984 },
	{ "armL2", 0.03951, -0.00234, -0.002196, 0.3246 },
	{ "armL3", 0.02317, -0.00151, 0.003752, 0.1982 },
	{ "armL4", 0.0185, -0.002931, 0.0103, 0.2275 },
	{ "fL00", -0.05734, -0.001623, 0.001977, 0.1216 },
	{ "fL01", -0.03447, -0.00128, 0.005699, 0.3393 },
	{ "fL02", -0.04897, -0.001544, -0.02865, 0.4808 },
	{ "fL10", -0.04319, 0.000131, -8.718e-05, 0.0997 },
	{ "fL11", -0.04012, 0.003144, 0.01629, 0.2692 },
	{ "fL12", -0.04065, 0.009749, 0.03806, 0.3625 },
	{ "fL20", -0.05912, 0.001707, -0.005237, 0.1281 },
	{ "fL21", -0.07852, 0.0002297, -0.033, 0.3299 },
	{ "fL22", -0.1183, -0.001969, -0.05182, 0.3863 },
	{ "fL30", -0.02728, -0.001353, -0.002315, 0.08566 },
	{ "fL31", -0.06939, 0.002396, -0.02268, 0.2822 },
	{ "fL32", -0.0336, 0.008817, -0.03911, 0.3963 },
	{ "armR0", 0.02983, -0.3473, -0.00694, 0.3168 },
	{ "armR1", 0.04693, -0.0001962, -0.002084, 0.3465 },
	{ "armR2", 0.03719, -0.002763, 0.0001675, 0.3747 },
	{ "armR3", 0.003034, -0.003113, -0.008035, 0.2442 },
	{ "fR00", -0.05916, 0.001401, -0.008398, 0.1016 },
	{ "fR01", -0.03304, -0.006821, -0.04154, 0.2524 },
	{ "fR02", 0.05233, 0.01608, -0.05897, 0.3767 },
	{ "fR10", -0.03281, -0.0008537, 4.465e-05, 0.09617 },
	{ "fR11", -0.03997, 0.004603, 0.0005242, 0.2696 },
	{ "fR12", -0.01543, -0.00441, 0.0001271, 0.3625 },
	{ "fR20", -0.01787, -0.001738, 0.003076, 0.08265 },
	{ "fR21", -0.02893, 0.001337, 0.01989, 0.2702 },
	{ "fR22", 0.02413, 0.005236, 0.03016, 0.4281 },
	{ "fR30", -0.04513, 0.001692, 0.0003518, 0.1229 },
	{ "fR31", -0.002745, 0.004318, 0.005017, 0.325 },
	{ "fR32", 0.007296, 0.004856, 0.03151, 0.4453 },
	{ "hornL0", -2.041e-18, 4.494e-20, -1.015e-19, 1e-06 },
	{ "hornL1", -2.041e-18, 4.494e-20, -1.015e-19, 1e-06 },
	{ "hornL2", -2.041e-18, 4.494e-20, -1.015e-19, 1e-06 },
	{ "hornL3", -2.041e-18, 4.494e-20, -1.015e-19, 1e-06 },
	{ "mouthL00", -0.05262, -0.0006803, -0.0004358, 0.183 },
	{ "mouthL01", -0.0145, -0.003238, -0.003784, 0.1814 },
	{ "mouthL10", -0.04492, -0.0006752, -0.0004875, 0.1628 },
	{ "mouthL11", -0.008905, 0.001835, 0.00181, 0.132 },
	{ "mouthL12", -0.033, 0.001505, -0.01065, 0.1847 },
	{ "mouthL20", -0.05913, 0.0009331, 0.0003284, 0.1822 },
	{ "mouthL21", -0.01456, 0.005337, 0.0001556, 0.1408 },
	{ "mouthL22", -0.01128, 0.006728, -0.0006854, 0.1778 },
	{ "mouthL30", -0.04464, 0.0003017, -3.092e-05, 0.1609 },
	{ "mouthL31", -0.0003759, -0.007326, -0.009643, 0.1477 },
	{ "mouthL32", -0.008206, -0.007239, -0.007055, 0.1928 },
	{ "mouthL40", -0.03947, -0.0009724, -0.001541, 0.1677 },
	{ "mouthL41", -0.03319, -0.007718, -0.003652, 0.2371 },
	{ "mouthL50", -0.05593, -0.00055, 0.001601, 0.183 },
	{ "mouthL51", 0.007004, 0.01116, -0.006164, 0.1889 },
	{ "mouthL60", -0.05849, -0.002502, -0.0007523, 0.184 },
	{ "mouthL61", -0.04323, -0.01398, -0.01034, 0.2088 },
	{ "mouthL70", -0.05887, -0.0001979, 0.002299, 0.1803 },
	{ "mouthL71", -0.003324, 0.006387, -0.007594, 0.188 },
	{ "whipL00", 0.002255, 0.005, -6.712e-05, 0.025 },
	{ "whipL01", 0.004629, 0.007441, -0.0004193, 0.03173 },
	{ "whipL02", 0.004624, 0.01478, -0.001813, 0.07246 },
	{ "whipL03", 0.003437, 0.02054, 0.000976, 0.1256 },
	{ "whipL04", 0.001296, 0.01879, 0.0004668, 0.1485 },
	{ "whipL05", -0.003762, 0.01676, -0.008737, 0.17 },
	{ "whipL06", -0.009412, 0.01565, -0.009629, 0.1847 },
	{ "whipL07", -0.009732, 0.01633, -0.01041, 0.202 },
	{ "whipL10", 0.00225, 0.005, -6.75e-05, 0.025 },
	{ "whipL11", -0.0002396, 0.009238, -0.0001532, 0.02733 },
	{ "whipL12", 0.0003195, 0.0173, -0.001256, 0.05623 },
	{ "whipL13", 0.01258, 0.01934, -0.003742, 0.1132 },
	{ "whipL14", 0.01916, 0.01788, -0.004957, 0.1356 },
	{ "whipL15", 0.03207, 0.01741, -0.005638, 0.1619 },
	{ "whipL16", 0.04892, 0.0175, -0.007029, 0.1703 },
	{ "whipL17", 0.0441, 0.01823, -0.007297, 0.1953 },
	{ "hornR0", -2.041e-18, 4.494e-20, -1.015e-19, 1e-06 },
	{ "hornR1", -2.041e-18, 4.494e-20, -1.015e-19, 1e-06 },
	{ "hornR2", -2.041e-18, 4.494e-20, -1.015e-19, 1e-06 },
	{ "hornR3", -2.041e-18, 4.494e-20, -1.015e-19, 1e-06 },
	{ "mouthR00", -0.03645, 0.0005184, 0.002112, 0.1651 },
	{ "mouthR01", -0.01082, 0.002675, 0.007832, 0.2145 },
	{ "mouthR10", -0.05527, -0.002038, -0.001658, 0.1732 },
	{ "mouthR11", -0.03019, -0.00643, 0.004701, 0.1512 },
	{ "mouthR12", 0.001884, -0.007417, 0.006713, 0.1691 },
	{ "mouthR20", -0.04963, 0.00048, -0.002721, 0.1655 },
	{ "mouthR21", -0.01437, -0.001712, -0.006326, 0.1223 },
	{ "mouthR22", -0.03029, -0.007326, -0.006118, 0.1665 },
	{ "mouthR30", -0.04722, 0.0009705, 0.002034, 0.1673 },
	{ "mouthR31", -0.001951, 0.007693, 0.006655, 0.1446 },
	{ "mouthR32", -0.02418, 0.009873, 0.009824, 0.2006 },
	{ "mouthR40", -0.059, -0.001331, 0.00122, 0.1875 },
	{ "mouthR41", -0.002344, -0.0006253, 0.01201, 0.202 },
	{ "mouthR50", -0.03584, -0.002346, 0.001637, 0.1619 },
	{ "mouthR51", -0.016, 0.01089, 0.01201, 0.1793 },
	{ "mouthR60", -0.03752, -0.001023, 0.0009017, 0.1586 },
	{ "mouthR61", -0.01519, 0.009066, 0.0003682, 0.1824 },
	{ "mouthR70", -0.03021, 0.0008064, -0.0002167, 0.1664 },
	{ "mouthR71", 0.000167, 0.002468, 0.0006093, 0.2192 },
	{ "whipR00", 0.002255, -0.005, 6.712e-05, 0.025 },
	{ "whipR01", -0.0002268, -0.005142, -0.001184, 0.03259 },
	{ "whipR02", -0.004985, -0.006446, -0.005924, 0.06184 },
	{ "whipR03", 0.005126, -0.008895, -0.009675, 0.1048 },
	{ "whipR04", 0.01502, -0.01083, -0.009199, 0.1216 },
	{ "whipR05", 0.0298, -0.008948, -0.004667, 0.144 },
	{ "whipR06", 0.03334, -0.005089, -0.005826, 0.1596 },
	{ "whipR07", 0.03077, -0.002629, -0.006794, 0.1847 },
	{ "whipR10", 0.00225, -0.005, 6.75e-05, 0.025 },
	{ "whipR11", -0.0002142, -0.002935, 0.0002961, 0.02441 },
	{ "whipR12", -0.005028, -0.002504, 0.001309, 0.06537 },
	{ "whipR13", -0.006914, -0.006712, 0.002108, 0.1097 },
	{ "whipR14", -0.003336, -0.000775, 0.002101, 0.122 },
	{ "whipR15", 0.003837, -0.001443, 0.002188, 0.1402 },
	{ "whipR16", 0.005621, -0.002337, 0.002445, 0.1567 },
	{ "whipR17", 0.006359, -0.00408, 0.002777, 0.1719 },
	{ "tail0", -0.0004189, -0.0004876, 0.0004465, 0.01397 },
	{ "tail1", -0.00103, 3.427e-05, -1.433e-05, 0.03642 },
	{ "tail2", -0.001129, 0.0001156, -0.0002519, 0.04207 },
	{ "tail3", -0.001224, 0.001073, -0.001307, 0.04765 },
	{ "tail4", -0.001319, 0.002792, -0.003023, 0.05315 },
	{ "tail5", -0.003537, 0.003013, -0.003341, 0.06065 },
	{ "tail6", -0.003992, 0.003223, -0.004315, 0.06625 },
	{ "tail7", -0.00447, 0.003491, -0.00492, 0.0717 },
	{ "tail8", -0.004622, 0.003771, -0.005455, 0.07733 },
	{ "tail9", -0.004501, 0.003935, -0.005937, 0.08308 },
	{ "tail10", -0.004663, 0.003729, -0.006371, 0.08903 },
	{ "stalk0", 1.692e-17, 8.224e-18, -7.989e-18, 1e-06 },
	{ "stalk1", 1.692e-17, 8.224e-18, -7.989e-18, 1e-06 },
	{ "stalk2", 1.692e-17, 8.224e-18, -7.989e-18, 1e-06 },
	{ "stalk3", 1.692e-17, 8.224e-18, -7.989e-18, 1e-06 },
	{ "stalk4", 1.692e-17, 8.224e-18, -7.989e-18, 1e-06 },
	} :: { { any } },
	Steps = table.concat({
	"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",
	}),
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.GoddessScene', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: shows her blessing over the whole screen: her coils slide past in the dark, eyes open between them, her head comes down to the swimmer and gives the light.
-- Dependencies: GoddessStage (where everything is), GoddessPose (her own movement), CharacterPreview (copy of the swimmer), QualityService; models in ReplicatedStorage.SeaGoddess, filed by install_goddess_body.lua.
-- Public: ready() -> are her models here; play(seconds) -> shown?, stop().
--   It is a picture of its own (ViewportFrames), so no sea floor, weather or fog of the place can stand in her way and nothing in the place has to change.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Stage = require((script.Parent :: any):WaitForChild("GoddessStage")) :: any
local Pose = require((script.Parent :: any):WaitForChild("GoddessPose")) :: any
local Preview = require(ReplicatedStorage:WaitForChild("CharacterPreview")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local CFG = {
	Layer = 11, -- over the player's own bars, under the words of the sea
	Scale = 0.25, -- studs in the picture for one stud of the scene
	Water = Color3.fromHex("#04090B"),
	Ambient = Color3.fromHex("#3F555B"),
	Sun = Color3.fromHex("#B4D3D8"),
	SunFrom = Vector3.new(-0.25, 0.86, -0.42),
	Given = Color3.fromHex("#E4F8F9"), -- the light she gives
	Hers = Color3.fromHex("#E6F4F6"), -- her own paleness, as the light reaches her
	Haze = { Near = 520, Deep = 900, Bend = 1.25 }, -- the water swallows what is far
	Veil = { Color = Color3.fromHex("#1D3A3E"), Flat = 0.12 }, -- thin water between her and what lies behind her
	Halo = { -- the pale light in the water behind her head: across, down, radius in screen heights, strength
		Color = Color3.fromHex("#86AEB2"),
		At = { { 0.56, 0.3, 0.95, 0.5 }, { 0.66, 0.45, 0.42, 0.42 } },
	},
	Light = { { 36, 0.6 }, { 15, 0.85 }, { 7, 1 } }, -- the light she gives, soft pictures on each other: studs across, strength
	Lit = Color3.fromHex("#93B4B8"), -- how that light fills the shadows on the swimmer
	In = 1.1, Out = 1.3, Dark = 0.7, -- seconds: her picture comes, goes, and the dark before it
	Motes = 46,
	Parts = { "Goddess", "CoilL", "CoilM", "CoilS", "Eye" },
}

type Joint = { bone: Bone, rest: CFrame, turn: CFrame }
type Body = { mesh: MeshPart, skin: SurfaceAppearance?, joints: { Joint } }

local Scene = {}
local running: (() -> ())? = nil

local V3 = function(v: any): Vector3
	return Vector3.new(v.x, v.y, v.z)
end

function Scene.ready(): boolean
	local folder = ReplicatedStorage:FindFirstChild("SeaGoddess")
	if not (folder and folder:GetAttribute("Glow")) then
		return false
	end
	for _, name in CFG.Parts do
		if not folder:FindFirstChild(name) then
			return false
		end
	end
	return true
end

---------------------------------------------------------------------- models

-- A copy of a model with its bones in the order of `names`. rest: where a bone lies in the model, turn: how it is turned there.
local function body(name: string, names: { string }, world: Instance): Body
	local mesh = ((ReplicatedStorage :: any).SeaGoddess:FindFirstChild(name) :: MeshPart):Clone()
	mesh.Anchored, mesh.CastShadow = true, false
	local seat = mesh:GetAttribute("Rest") :: CFrame
	local bones: { [string]: Bone } = {}
	for _, d in mesh:GetDescendants() do
		if d:IsA("Bone") then
			bones[d.Name] = d
		end
	end
	local joints = {}
	for i, n in names do
		local bone = bones[n]
		local rest, up = bone.CFrame, bone.Parent
		while up ~= mesh do
			if up and up:IsA("Bone") then
				rest = up.CFrame * rest
			end
			up = up and up.Parent
		end
		rest = seat * rest
		joints[i] = { bone = bone, rest = rest, turn = rest.Rotation }
	end
	mesh.Parent = world
	return { mesh = mesh, skin = mesh:FindFirstChildOfClass("SurfaceAppearance"), joints = joints }
end

local function haze(far: number): number
	return math.exp(-((math.max(far - CFG.Haze.Near, 0) / CFG.Haze.Deep) ^ CFG.Haze.Bend))
end
local function tint(b: Body, color: Color3)
	if b.skin then
		b.skin.Color = color
	end
	b.mesh.Color = color
end

-- bones that hang on nothing but the root: each is put where the stage says
local function lay(b: Body, coil: any)
	local seat = b.mesh:GetAttribute("Rest") :: CFrame
	local middle = V3(coil.places[#coil.places // 2]) * CFG.Scale
	b.mesh.CFrame = CFrame.new(middle) * seat
	for i, j in b.joints do
		local up, aim = V3(coil.ups[i]), V3(coil.aims[i])
		local place = CFrame.fromMatrix(V3(coil.places[i]) * CFG.Scale - middle, up:Cross(aim), up, aim)
		j.bone.Transform = j.rest:Inverse() * place * j.turn
	end
end

---------------------------------------------------------------------- her own movement

local function decode(text: string): { number }
	local value: { [number]: number } = {}
	for i = 1, 64 do
		value[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i)] = i - 1
	end
	local out = table.create(#text * 3 // 4)
	for i = 1, #text, 4 do
		local a, b, c, d = string.byte(text, i, i + 3)
		local n = value[a] * 262144 + value[b] * 4096 + (value[c] or 0) * 64 + (value[d] or 0)
		table.insert(out, n // 65536)
		table.insert(out, n // 256 % 256)
		table.insert(out, n % 256)
	end
	return out
end

local function joints(): { string }
	local names = table.create(#Pose.Joints)
	for i, j in Pose.Joints do
		names[i] = j[1]
	end
	return names
end

-- turns of every joint at every key, already as each bone counts them
local function keys(b: Body): { { Vector3 } }
	local steps, out = decode(Pose.Steps), table.create(Pose.Keys)
	local n = 0
	for k = 1, Pose.Keys do
		local row = table.create(#b.joints)
		for i, j in b.joints do
			local def = Pose.Joints[i]
			local s = def[5] / 127
			local turn = Vector3.new(def[2] + (steps[n + 1] - 128) * s, def[3] + (steps[n + 2] - 128) * s, def[4] + (steps[n + 3] - 128) * s)
			row[i] = j.turn:VectorToObjectSpace(turn)
			n += 3
		end
		out[k] = row
	end
	return out
end

local function swim(b: Body, table_: { { Vector3 } }, t: number): CFrame
	local x = math.clamp(t / Pose.Step, 0, Pose.Keys - 1.001)
	local i = math.floor(x)
	local f = x - i
	local f2, f3 = f * f, f * f * f
	-- a soft line through four keys
	local wa, wb, wc, wd = (-f + 2 * f2 - f3) / 2, (2 - 5 * f2 + 3 * f3) / 2, (f + 4 * f2 - 3 * f3) / 2, (f3 - f2) / 2
	local ia, ib, ic, id = math.max(i, 1), i + 1, i + 2, math.min(i + 3, Pose.Keys)
	local A, B, C, D = table_[ia], table_[ib], table_[ic], table_[id]
	for n, j in b.joints do
		local turn = A[n] * wa + B[n] * wb + C[n] * wc + D[n] * wd
		local angle = turn.Magnitude
		j.bone.Transform = if angle > 1e-5 then CFrame.fromAxisAngle(turn / angle, angle) else CFrame.identity
	end
	local at = Pose.At
	local p = V3(at[ia] * wa + at[ib] * wb + at[ic] * wc + at[id] * wd) * CFG.Scale
	local r = Pose.Place
	return CFrame.new(p.X, p.Y, p.Z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
end

---------------------------------------------------------------------- the picture

local function window(parent: Instance, z: number): (ViewportFrame, WorldModel, Camera)
	local v = Instance.new("ViewportFrame")
	v.Size, v.BackgroundTransparency, v.ZIndex = UDim2.fromScale(1, 1), 1, z
	v.Ambient, v.LightColor, v.LightDirection = CFG.Ambient, CFG.Sun, -CFG.SunFrom.Unit
	v.ImageTransparency = 1
	local world = Instance.new("WorldModel")
	world.Parent = v
	local eye = Instance.new("Camera")
	eye.FieldOfView, eye.CFrame = Stage.Tilt, CFrame.lookAt(Vector3.zero, Vector3.zAxis)
	eye.Parent = v
	v.CurrentCamera = eye
	v.Parent = parent
	return v, world, eye
end

local function round(parent: Instance, color: Color3, size: UDim2, z: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Position, f.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), size
	f.BackgroundColor3, f.BorderSizePixel, f.ZIndex = color, 0, z
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = parent
	return f
end

-- a soft round light, sizes in screen heights
local function soft(parent: Instance, color: Color3, z: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Image = (ReplicatedStorage :: any).SeaGoddess:GetAttribute("Glow")
	i.ImageColor3, i.ImageTransparency, i.BackgroundTransparency, i.ZIndex = color, 1, 1, z
	i.AnchorPoint, i.SizeConstraint = Vector2.new(0.5, 0.5), Enum.SizeConstraint.RelativeYY
	i.Parent = parent
	return i
end

local HALF = math.tan(math.rad(Stage.Tilt / 2))
-- where a place of the scene falls on the screen: across and down, 0 to 1
local function seen(p: Vector3, wide: number): UDim2
	return UDim2.fromScale(0.5 - p.X / p.Z / HALF / wide / 2, 0.5 - p.Y / p.Z / HALF / 2)
end

local function swimmer(world: Instance): Model?
	local character = Players.LocalPlayer.Character
	local copy: Model? = character and Preview.cloneCharacter(character)
	if not copy then
		return nil
	end
	local human = copy:FindFirstChildOfClass("Humanoid")
	if human then
		human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		human.EvaluateStateMachine = false
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	copy.Parent = world
	return copy
end

function Scene.stop()
	if running then
		running()
	end
end

function Scene.play(seconds: number): boolean
	if not Scene.ready() then
		return false
	end
	Scene.stop()
	local plain = Quality.GetLevel() == 0

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.IgnoreGuiInset, gui.ResetOnSpawn = "SeaBlessing", CFG.Layer, true, false
	local water = Instance.new("Frame")
	water.Size, water.BackgroundColor3, water.BorderSizePixel, water.BackgroundTransparency = UDim2.fromScale(1, 1), CFG.Water, 0, 1
	water.Parent = gui

	-- three pictures behind each other, so pale water can lie between them
	local far, farWorld = window(water, 2)
	local veil = Instance.new("Frame")
	veil.Size, veil.BackgroundColor3, veil.BorderSizePixel, veil.BackgroundTransparency, veil.ZIndex = UDim2.fromScale(1, 1), CFG.Veil.Color, 0, 1, 3
	veil.Parent = water
	local halo: { ImageLabel } = {}
	for i, h in CFG.Halo.At do
		halo[i] = soft(water, CFG.Halo.Color, 3)
		halo[i].Position, halo[i].Size = UDim2.fromScale(h[1], h[2]), UDim2.fromScale(2 * h[3], 2 * h[3])
	end
	local mid, midWorld = window(water, 4) -- she, and the coils no farther off than she is
	local near, nearWorld = window(water, 8) -- the swimmer, in front of the light
	local her = body("Goddess", joints(), midWorld)
	local seat = her.mesh:GetAttribute("Rest") :: CFrame
	local moves = keys(her)
	local names = {}
	for i = 1, 24 do
		names[i] = "c" .. i - 1
	end
	local coils: { Body } = {}
	for i, coil in Stage.coils(0) do
		coils[i] = body("Coil" .. coil.mesh, names, if coil.near then midWorld else farWorld)
		local mid = V3(coil.places[12])
		tint(coils[i], Color3.new():Lerp(Color3.new(1, 1, 1), haze(mid.Magnitude)))
	end
	local eyes: { MeshPart } = {}
	local eyeSeat = ((ReplicatedStorage :: any).SeaGoddess.Eye:GetAttribute("Rest") :: CFrame).Position
	for i, look in Stage.eyes(0) do
		local mesh = ((ReplicatedStorage :: any).SeaGoddess.Eye :: MeshPart):Clone()
		mesh.Anchored, mesh.CastShadow = true, false
		mesh.Size *= look.size
		eyes[i] = mesh
	end
	local you = swimmer(nearWorld)

	local glow: { ImageLabel } = {}
	for i in CFG.Light do
		glow[i] = soft(water, CFG.Given, 7)
	end
	local motes: { { frame: Frame, at: Vector3, drift: number } } = {}
	local chance = Random.new(8)
	for i = 1, plain and 0 or CFG.Motes do
		local z = 60 + chance:NextNumber() ^ 1.6 * 500
		local size = 0.0016 + 0.0028 * chance:NextNumber()
		local f = round(water, CFG.Sun, UDim2.fromScale(size, size), 5)
		f.SizeConstraint = Enum.SizeConstraint.RelativeYY
		f.BackgroundTransparency = 1
		motes[i] = { frame = f, at = Vector3.new(chance:NextNumber(-1, 1) * z * HALF * 1.8, chance:NextNumber(-1, 1) * z * HALF, z), drift = chance:NextNumber(0.1, 0.9) }
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local began = os.clock()
	local beat: RBXScriptConnection
	local function finish()
		beat:Disconnect()
		gui:Destroy()
		running = nil
	end
	running = finish

	local function draw()
		local past = os.clock() - began
		if past >= seconds then
			finish()
			return
		end
		local t = past * Stage.Seconds / seconds
		local left = seconds - past
		-- first the dark, then she; at the end she goes and the dark lifts
		water.BackgroundTransparency = 1 - math.clamp(past / CFG.Dark, 0, 1) * math.clamp(left / CFG.Dark, 0, 1)
		local shown = math.clamp((past - CFG.Dark) / CFG.In, 0, 1) * math.clamp((left - CFG.Dark) / CFG.Out, 0, 1)
		far.ImageTransparency, mid.ImageTransparency, near.ImageTransparency = 1 - shown, 1 - shown, 1 - shown
		veil.BackgroundTransparency = 1 - CFG.Veil.Flat * shown
		if shown <= 0 then
			return
		end
		local screen = water.AbsoluteSize
		local wide = screen.X / math.max(screen.Y, 1)

		for i, coil in Stage.coils(t) do
			lay(coils[i], coil)
		end
		for i, look in Stage.eyes(t) do
			local mesh = eyes[i]
			if look.open < 0.01 then
				mesh.Parent = nil
				continue
			end
			local back = V3(look.back)
			local right = Vector3.yAxis:Cross(back).Unit
			mesh.CFrame = CFrame.fromMatrix(V3(look.at) * CFG.Scale, right, back:Cross(right), back) * CFrame.Angles(0, look.yaw, 0) * CFrame.Angles(look.pitch, 0, 0) * CFrame.new(eyeSeat * look.size)
			mesh.Parent = if look.near then midWorld else farWorld
		end
		local place = swim(her, moves, t)
		her.mesh.CFrame = place * seat
		local mouth = (place * her.joints[1].rest.Position) / CFG.Scale
		tint(her, Color3.new():Lerp(CFG.Hers, haze(mouth.Magnitude)))
		local at, strength = Stage.light(t, vector.create(mouth.X, mouth.Y, mouth.Z))
		local light = V3(at)
		for i, l in CFG.Light do
			local size = l[1] / light.Z / HALF / 2
			glow[i].Position, glow[i].Size = seen(light, wide), UDim2.fromScale(size, size)
			glow[i].ImageTransparency = 1 - l[2] * strength * shown
		end
		-- her light in the water grows as her head comes near and dies as she leaves
		local present = Stage.key(t, { 0.2, 0.25, 4.6, 1, 11.6, 1, 13.6, 0.2 }) * shown
		for i, h in CFG.Halo.At do
			halo[i].ImageTransparency = 1 - h[4] * present
		end
		if you then
			local p, yaw, pitch = Stage.swimmer(t)
			you:PivotTo(CFrame.new(V3(p)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-pitch, 0, 0)) -- a character looks along -z, the film's along +z
			local close = strength * math.clamp(1.15 - (light - V3(p)).Magnitude / 420, 0, 1)
			near.LightColor = CFG.Sun:Lerp(CFG.Given, close)
			-- it hangs behind the swimmer; shone from there it would leave the side we see dark, so it shines from this side
			local lamp = light * ((p.z - 10) / light.Z)
			near.LightDirection = (-CFG.SunFrom.Unit):Lerp((V3(p) - lamp).Unit, close)
			near.Ambient = CFG.Ambient:Lerp(CFG.Lit, close)
		end
		for _, m in motes do
			m.frame.Position = seen(m.at + Vector3.new(0, m.drift * t * m.at.Z * 0.003, 0), wide)
			m.frame.BackgroundTransparency = 1 - 0.3 * m.drift * shown
		end
	end
	beat = RunService.PreRender:Connect(draw)
	draw()
	return true
end

return Scene
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.SeaFavour', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the sea goddess's favour as plain rules: points, steps, boons, skills, gifts and the captain's mark. No instances.
-- Dependencies: LeviathanConfig.
-- Public: new, clean(saved), tier(state) -> index, tierInfo, deed(state, name) -> points, can(state, id), carry(state, id, on) -> ok, why,
--   owed(state) -> a blessing waits, bless(state) -> what it opened,
--   earn(state, kindId, how) -> name?, get(state, realm?) -> { [stat] = mult }, peace(state, region, now, seconds), pass(state, kind, now, seconds?) -> left, left(state, region, now), giveGift; Boons, Order.
local Config = require("./LeviathanConfig")
local F = Config.Favour
local CARRY: { [string]: number }, DEED: { [string]: number } = F.Carry :: any, F.Deed :: any

export type Boon = { id: string, name: string, kind: string, tier: number, text: string, stats: { [string]: number }?, skill: string?, wait: number?, gift: string?, whose: string?, by: string?, home: { [string]: number }? }
export type State = { v: number, p: number, on: { string }, g: { [string]: boolean }, s: { [string]: number }, m: string?, r: { [string]: number }, w: { [string]: number }, b: number, h: { [string]: boolean }, o: number, n: number?, nt: number? }

local Favour = {}

-- Stat keys are those of ShipConfig.Stats, the crew's `dread` and `stores`, a diver's `breath`, `cold` and `press` (how fast each one runs, so below 1 is better).
-- Skill key "light" belongs to the divers. Skill keys "gust" and "mend" belong to the ships, "calm" and "wave" to the sea.
Favour.List = {
	{ id = "read", name = "Read water", kind = "boon", tier = 4, text = "Currents and coming great waves show as faint lines." },
	{ id = "follow", name = "Following sea", kind = "boon", tier = 4, text = "Speed +6%.", stats = { speed = 1.06 } },
	{ id = "steady", name = "Steady hearts", kind = "boon", tier = 4, text = "The crew's dread rises 20% slower.", stats = { dread = 0.8 } },
	{ id = "lungs", name = "Long breath", kind = "boon", tier = 4, text = "Under water your breath lasts 25% longer.", stats = { breath = 0.8 } },
	{ id = "tight", name = "Tight seams", kind = "boon", tier = 4, text = "Leaks 20% slower.", stats = { flood = 0.8 } },
	{ id = "mend", name = "Barnacle mend", kind = "skill", tier = 4, text = "Leaks close by themselves for a while.", skill = "mend", wait = 90 },
	{ id = "climb", name = "Climbing heart", kind = "boon", tier = 5, text = "Loses 12% less speed uphill on a wave.", stats = { slopePull = 0.88 } },
	{ id = "table", name = "Her table", kind = "boon", tier = 5, text = "Fish come to your nets: food lasts 25% longer.", stats = { stores = 0.8 } },
	{ id = "salt", name = "Salt in the blood", kind = "boon", tier = 5, text = "Cold and depth press you 20% less.", stats = { cold = 0.8, press = 0.8 } },
	{ id = "light", name = "Drowning light", kind = "skill", tier = 5, text = "Under water her pale light shows finds and the way up.", skill = "light", wait = 90 },
	{ id = "berth", name = "Easy berth", kind = "boon", tier = 5, text = "Waves hurt the hull 15% less.", stats = { waveDamage = 0.85 } },
	{ id = "breath", name = "Breath of the deep", kind = "skill", tier = 5, text = "The sails fill at once.", skill = "gust", wait = 60 },
	{ id = "blue", name = "Blue fire", kind = "skill", tier = 5, text = "Your lanterns burn under water and show weak points.", skill = "reveal", wait = 75 },
	{ id = "quiet", name = "Quiet wake", kind = "boon", tier = 6, text = "Heard 20% less.", stats = { noise = 0.8 } },
	{ id = "hush", name = "Her hush", kind = "skill", tier = 6, text = "The sea around your ship falls flat.", skill = "calm", wait = 150 },
	{ id = "ninth", name = "The ninth wave", kind = "skill", tier = 6, text = "One great wave rises and runs where you point.", skill = "wave", wait = 180 },
	{ id = "carry", name = "Carry me back", kind = "skill", tier = 6, text = "Overboard, a wave returns you to your deck.", skill = "carry", wait = 1800 },
	{ id = "reef", name = "Standing reef", kind = "gift", tier = 6, text = "Rock rises behind your ship and stays for twenty seconds.", skill = "reef", wait = 120, gift = "Kishar", whose = "Kishar" },
	{ id = "thunder", name = "Borrowed thunder", kind = "gift", tier = 6, text = "Your next hit within ten seconds calls a bolt on that spot.", skill = "thunder", wait = 120, gift = "Lotan", whose = "Lotan" },
	{ id = "echo", name = "No echo", kind = "gift", tier = 6, text = "For twelve seconds nothing at sea can hear your ship.", skill = "echo", wait = 120, gift = "Shaqum", whose = "Shaqum" },
	{ id = "harbour", name = "False harbour", kind = "gift", tier = 6, text = "A lantern on the water that beasts and lookouts take for your ship.", skill = "harbour", wait = 120, gift = "Nuru", whose = "Nuru" },
	{ id = "ring", name = "The ring closes", kind = "gift", tier = 6, text = "A small whirlpool that drags at everything in it but you.", skill = "ring", wait = 120, gift = "Labbu", whose = "Labbu" },
} :: { Boon }
-- What each leviathan gives by itself, without the goddess: its leave to a captain it let go, and a trophy to whoever killed it.
-- Killing it ends its leave. `home` is worked in on top while the captain is in that leviathan's own waters.
local OWN: { Boon } = {
	{ id = "firm", name = "Firm ground", kind = "leave", tier = 1, whose = "Kishar", by = "letgo", text = "Waves hurt your hull 10% less, 30% less in her waters.", stats = { waveDamage = 0.9 }, home = { waveDamage = 0.78 } },
	{ id = "shoreback", name = "Shore on your back", kind = "trophy", tier = 1, whose = "Kishar", by = "slain", text = "Hull +12%.", stats = { hullHealth = 1.12 } },
	{ id = "runner", name = "Storm runner", kind = "leave", tier = 1, whose = "Lotan", by = "letgo", text = "Speed +4%, +12% in her waters.", stats = { speed = 1.04 }, home = { speed = 1.08 } },
	{ id = "hand", name = "Thunder hand", kind = "trophy", tier = 1, whose = "Lotan", by = "slain", text = "Your crew reloads 10% faster.", stats = { reload = 0.9 } },
	{ id = "held", name = "Held breath", kind = "leave", tier = 1, whose = "Shaqum", by = "letgo", text = "Heard 12% less, 35% less in his waters.", stats = { noise = 0.88 }, home = { noise = 0.74 } },
	{ id = "jaw", name = "The shut trap", kind = "trophy", tier = 1, whose = "Shaqum", by = "slain", text = "Ramming +20%.", stats = { ram = 1.2 } },
	{ id = "truelight", name = "True light", kind = "leave", tier = 1, whose = "Nuru", by = "letgo", text = "The crew's dread rises 15% slower, half as fast in her waters.", stats = { dread = 0.85 }, home = { dread = 0.6 } },
	{ id = "shell", name = "Shell lungs", kind = "trophy", tier = 1, whose = "Nuru", by = "slain", text = "Under water breath lasts longer and depth presses 15% less.", stats = { breath = 0.87, press = 0.85 } },
	{ id = "wayout", name = "The way out", kind = "leave", tier = 1, whose = "Labbu", by = "letgo", text = "Turns 6% better, 20% better in her waters.", stats = { turn = 1.06 }, home = { turn = 1.13 } },
	{ id = "teeth", name = "Stone teeth", kind = "trophy", tier = 1, whose = "Labbu", by = "slain", text = "Bolts and harpoons +8% damage.", stats = { damage = 1.08 } },
}
do -- the list shows the goddess's own first, then each leviathan's three together
	local gifts: { Boon } = {}
	for i = #Favour.List, 1, -1 do
		if Favour.List[i].gift then
			table.insert(gifts, 1, table.remove(Favour.List, i) :: Boon)
		end
	end
	for _, gift in gifts do
		for _, b in OWN do
			if b.whose == gift.whose then
				table.insert(Favour.List, b)
			end
		end
		table.insert(Favour.List, gift)
	end
end
Favour.Boons = {} :: { [string]: Boon }
for _, b in Favour.List do
	Favour.Boons[b.id] = b
end

function Favour.new(): State
	return { v = 1, p = 0, on = {}, g = {}, s = {}, m = nil, r = {}, w = {}, b = 0, h = {}, o = 0 }
end

function Favour.tier(state: State): number
	if state.p == 0 and next(state.r) == nil then
		return F.Unmet
	end
	local at = 1
	for i, t in F.Tiers do
		if state.p >= t.from then
			at = i
		end
	end
	return at
end

function Favour.tierInfo(state: State): (string, number?)
	local i = Favour.tier(state)
	local after = F.Tiers[i + 1]
	return F.Tiers[i].name, after and after.from or nil
end

function Favour.can(state: State, id: string): (boolean, string?)
	local b = Favour.Boons[id]
	if not b then
		return false, "She knows no such boon."
	elseif b.gift then
		-- the gift comes with the heart-bone, whatever the step: it was given back
		return state.g[id] == true, "Give that leviathan's heart-bone back to the sea, then go down to her."
	elseif b.by then
		return state.g[id] == true, b.by == "letgo" and ("Answer %s's question and be let go."):format(b.whose :: string) or ("Kill %s."):format(b.whose :: string)
	end
	if Favour.tier(state) < b.tier then
		return false, "Her favour does not reach that far yet."
	end
	return state.b >= b.tier, "She gives this herself. Go down to her in deep water."
end

-- She blesses once for every step that offers something new, and for every heart-bone that came back to her.
function Favour.owed(state: State): boolean
	local tier = Favour.tier(state)
	return next(state.h) ~= nil or (tier >= Favour.List[1].tier and tier > state.b)
end

-- The blessing itself: opens the boons of this step and the gifts of the hearts. Gives back their names.
function Favour.bless(state: State): { string }
	local was, names = state.b, {}
	state.b = math.max(was, Favour.tier(state))
	for _, b in Favour.List do
		if b.gift and state.h[b.id] then
			state.g[b.id] = true
			table.insert(names, b.name)
		elseif not b.whose and b.tier > was and b.tier <= state.b then
			table.insert(names, b.name)
		end
	end
	state.h = {}
	return names
end

function Favour.carry(state: State, id: string, on: boolean): (boolean, string?)
	local at = table.find(state.on, id)
	if not on then
		if at then
			table.remove(state.on, at)
		end
		return true, nil
	elseif at then
		return true, nil
	end
	local ok, why = Favour.can(state, id)
	if not ok then
		return false, why
	end
	local kind, n = Favour.Boons[id].kind, 0
	for _, other in state.on do
		if Favour.Boons[other].kind == kind then
			n += 1
		end
	end
	if n >= CARRY[kind] then
		return false, ("You carry %d of these already."):format(n)
	end
	table.insert(state.on, id)
	return true, nil
end

-- What falls out of reach is laid down, so a lost step never leaves a boon working.
local function settle(state: State)
	for i = #state.on, 1, -1 do
		if not Favour.can(state, state.on[i]) then
			table.remove(state.on, i)
		end
	end
end

function Favour.add(state: State, points: number): number
	local was = state.p
	state.p = math.clamp(state.p + points, F.Low, F.High)
	settle(state)
	return state.p - was
end

function Favour.deed(state: State, name: string, now: number?): number
	if name == "offering" then
		if (now or 0) - state.o < F.OfferingRest then
			return 0
		end
		state.o = now or 0
	end
	if name == "name_returned" then
		local t = now or 0
		if t - (state.nt or 0) >= F.Names.Rest then
			state.nt, state.n = t, 0
		end
		if (state.n or 0) >= F.Names.Most then
			return 0
		end
		state.n = (state.n or 0) + 1
	end
	return Favour.add(state, DEED[name])
end

-- A hunt has ended: its own boon for being let go or for the kill. A leviathan that was killed takes its leave back.
function Favour.earn(state: State, kindId: string, how: string): string?
	local name: string? = nil
	for _, b in OWN do
		if b.whose == kindId then
			if b.by == how then
				name = not state.g[b.id] and b.name or nil
				state.g[b.id] = true
			elseif how == "slain" then
				state.g[b.id] = nil
			end
		end
	end
	settle(state)
	return name
end

function Favour.giveGift(state: State, id: string)
	state.g[id] = true
end

-- realm = the leviathan in whose waters the captain is now.
function Favour.get(state: State, realm: string?): { [string]: number }
	local out: { [string]: number } = {}
	for _, id in state.on do
		for stat, k in Favour.Boons[id].stats or {} do
			out[stat] = (out[stat] or 1) * k
		end
		if realm and Favour.Boons[id].whose == realm then
			for stat, k in Favour.Boons[id].home or {} do
				out[stat] = (out[stat] or 1) * k
			end
		end
	end
	return out
end

function Favour.peace(state: State, region: string, now: number, seconds: number)
	state.s[region] = now + seconds
end

-- The leviathan's leave to dive at the place she holds, until a moment in real time. A shorter leave never cuts a longer one.
function Favour.pass(state: State, kind: string, now: number, seconds: number?): number
	if seconds and seconds > 0 then
		state.w[kind] = math.max(state.w[kind] or 0, now + seconds)
	end
	return math.max(0, (state.w[kind] or 0) - now)
end

function Favour.left(state: State, region: string, now: number): number
	return math.max(0, (state.s[region] or 0) - now)
end

-- Saved data comes from a store: every field is checked and unknown ones are dropped.
function Favour.clean(raw: any): State
	local s = Favour.new()
	if type(raw) ~= "table" then
		return s
	end
	local function num(v: any): number
		return (type(v) == "number" and v == v) and v or 0
	end
	s.p, s.o = math.clamp(num(raw.p), F.Low, F.High), num(raw.o)
	s.n, s.nt = num(raw.n), num(raw.nt)
	s.b = math.clamp(num(raw.b), 0, #F.Tiers)
	s.m = type(raw.m) == "string" and raw.m or nil
	for id in type(raw.g) == "table" and raw.g or {} do
		if Favour.Boons[id] and Favour.Boons[id].whose then
			s.g[id] = true
		end
	end
	for id in type(raw.h) == "table" and raw.h or {} do
		if Favour.Boons[id] and Favour.Boons[id].gift then
			s.h[id] = true
		end
	end
	for k, v in type(raw.s) == "table" and raw.s or {} do
		if type(k) == "string" and num(v) > 0 then
			s.s[k] = v
		end
	end
	for k, v in type(raw.w) == "table" and raw.w or {} do
		if type(k) == "string" and num(v) > 0 then
			s.w[k] = v
		end
	end
	for k, v in type(raw.r) == "table" and raw.r or {} do
		if type(k) == "string" and num(v) > 0 then
			s.r[k] = v
		end
	end
	for _, id in type(raw.on) == "table" and raw.on or {} do
		if type(id) == "string" then
			Favour.carry(s, id, true)
		end
	end
	return s
end

return Favour
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.LeviathanClient', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what a sailor sees and reads of a hunt: her shape under the water, her question, the warning and its place on the water, and the panel of the sea's favour.
-- Dependencies: ElysiumUI, ElysiumTheme, Sea, SeaRender (optional: paints what is below); LeviathanBelow, GoddessScene, SeaFavour (texts), LeviathanRealms and LeviathanData beside this module; ReplicatedStorage.LeviathanRemotes.
-- Public: start(), toggle() opens or closes the favour panel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local Favour = require((script.Parent :: any):WaitForChild("SeaFavour")) :: any
local Data = require((script.Parent :: any):WaitForChild("LeviathanData")) :: any
local Realms = require((script.Parent :: any):WaitForChild("LeviathanRealms")) :: any
local Below = require((script.Parent :: any):WaitForChild("LeviathanBelow")) :: any
local bodyModule = (script.Parent :: any):FindFirstChild("LeviathanBody") -- comes with the models, may be missing
local Body = bodyModule and require(bodyModule) :: any
local Goddess = require((script.Parent :: any):WaitForChild("GoddessScene")) :: any

local CFG = {
	Key = "U", -- printed letter, like the other menus
	Rings = 6, -- places on the water shown at once
	Strip = { Long = 34, Least = 14, Most = 48, Fill = 0.62, Wide = 0.016, Clear = 0.35, Faint = 0.75 }, -- a place is a broken line of foam that rides the waves: studs per strip, how many, share that is line, width per stud of reach, how clear at the blow and when it appears
	Cold = Color3.fromHex("#A9D6DE"), -- her light is cold and pale, never gold
	Fade = 0.6,
	Shadow = { Seen = 3500, Deep = 150, Size = Vector3.new(260, 60, 1500), Speed = 45, Clear = 0.35 }, -- her shape circling a place she holds
	Paint = 0.1, -- seconds between two pictures of her under the water
	Dark = { Tint = Color3.fromHex("#5E8790"), Brightness = -0.32, In = 2.5, Out = 3 }, -- the sea while she holds you
	Width = 400, Height = 620,
}
local LINES = {
	hush = "The wind dies. Something under the sea knows you are here, and is pleased.",
	mark = "You came further than most. She has marked you.",
	shadow = "The water under the ship goes dark.",
	slack = "She is tired. Now, across.",
	carcass = "It is over. Say the words before the first cut.",
}
local ENDS = {
	letgo = "She lets you go. That is not approval. It is the absence of refusal.",
	escaped = "The sea lets go of you, for now. It remembers that you ran.",
	yielded = "She stops at his border. This water is the Storm Sovereign's, and she knows it.",
	taken = "The sea has your ship.",
	slain = "The water closes over her.",
}

local Client = {}
local ask: RemoteEvent
local line: TextLabel, under: TextLabel, offer: TextButton
local lineTill = 0
type Ring = { parts: { BasePart }, high: { number }, frames: { CFrame }, x: number, z: number, reach: number, till: number, born: number }
local rings: { Ring } = {}
local spare: { BasePart } = {}
local beat: RBXScriptConnection? = nil

---------------------------------------------------------------------- places on the water

local function follow()
	local t = workspace:GetServerTimeNow()
	for i = #rings, 1, -1 do
		local r = rings[i]
		if t >= r.till then
			for _, p in r.parts do
				p.Parent = nil
				table.insert(spare, p)
			end
			table.remove(rings, i)
		else
			local S, n = CFG.Strip, #r.parts
			local shown = math.clamp((t - r.born) / CFG.Fade, 0, 1)
			local near = math.clamp((t - r.born) / math.max(r.till - r.born, 0.1), 0, 1) -- it hardens until the blow falls
			local clear = 1 - (1 - (S.Faint + (S.Clear - S.Faint) * near)) * shown
			local step = 2 * math.pi / n
			for k = 1, n do
				r.high[k] = Sea.height(r.x + math.cos(k * step) * r.reach, r.z + math.sin(k * step) * r.reach, t)
			end
			local arc = step * r.reach
			for k = 1, n do
				local rise = math.atan((r.high[k % n + 1] - r.high[(k - 2) % n + 1]) / (2 * arc))
				r.frames[k] = CFrame.new(r.x + math.cos(k * step) * r.reach, r.high[k] + 0.5, r.z + math.sin(k * step) * r.reach) * CFrame.Angles(0, -k * step, 0) * CFrame.Angles(-rise, 0, 0)
				r.parts[k].Transparency = clear
			end
			workspace:BulkMoveTo(r.parts, r.frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	if line.Visible and os.clock() > lineTill then
		line.Visible, under.Visible = false, false
	end
	if #rings == 0 and not line.Visible and beat then
		beat:Disconnect()
		beat = nil
	end
end
local function wake()
	beat = beat or RunService.Heartbeat:Connect(follow)
end

local function ring(x: number, z: number, radius: number, seconds: number)
	if #rings >= CFG.Rings then
		rings[1].till = 0
		follow()
	end
	local S = CFG.Strip
	local n = math.clamp(math.ceil(2 * math.pi * radius / S.Long), S.Least, S.Most)
	local long, wide = 2 * math.pi * radius / n * S.Fill, math.clamp(radius * S.Wide, 0.6, 5)
	local parts = table.create(n)
	for k = 1, n do
		local p = table.remove(spare) or Instance.new("Part")
		p.Name, p.Material, p.Color = "SeaMark", Enum.Material.SmoothPlastic, CFG.Cold
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Size, p.Transparency = Vector3.new(wide, 0.4, long * (0.7 + 0.3 * math.abs(math.sin(k * 2.4)))), 1 -- foam is never even
		p.Parent = workspace
		parts[k] = p
	end
	local t = workspace:GetServerTimeNow()
	table.insert(rings, { parts = parts, high = {}, frames = {}, x = x, z = z, reach = radius, born = t, till = t + seconds })
	wake()
end

---------------------------------------------------------------------- the shadow over a place she holds

local shadows: { [string]: BasePart } = {}
local circling: RBXScriptConnection? = nil

local function circle(world: Folder)
	local cam = workspace.CurrentCamera
	local t, any = workspace:GetServerTimeNow(), false
	for _, id in Data.Order do
		local at = world:GetAttribute("Guard" .. id) :: Vector3?
		any = any or at ~= nil
		local p = shadows[id]
		local seen = at and cam and (Vector3.new(at.X, 0, at.Z) - cam.CFrame.Position).Magnitude < CFG.Shadow.Seen + at.Y
		if not seen then
			if p then
				p:Destroy()
				shadows[id] = nil
			end
		else
			local place = at :: Vector3
			if not p then
				p = Instance.new("Part")
				p.Name, p.Material, p.Color = "SeaShadow", Enum.Material.SmoothPlastic, Color3.new(0, 0, 0)
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.Transparency = CFG.Shadow.Clear
				local mesh = Instance.new("SpecialMesh") -- a stretched sphere: long, soft, no edges
				mesh.MeshType, mesh.Parent = Enum.MeshType.Sphere, p
				p.Size, p.Parent = CFG.Shadow.Size, workspace
				shadows[id] = p
			end
			-- the server's clock places her, so every diver sees her in the same spot
			local a = t * CFG.Shadow.Speed / place.Y
			local x, z = place.X + math.cos(a) * place.Y, place.Z + math.sin(a) * place.Y;
			(p :: BasePart).CFrame = CFrame.new(x, Sea.height(x, z, t) - CFG.Shadow.Deep, z) * CFrame.Angles(0, -a, 0)
		end
	end
	if not any and circling then
		circling:Disconnect()
		circling = nil
	end
end

local function watchPlaces()
	local world = workspace:WaitForChild("Leviathans") :: Folder
	local function wakeShadows()
		circling = circling or RunService.Heartbeat:Connect(function()
			circle(world)
		end)
	end
	world.AttributeChanged:Connect(wakeShadows)
	wakeShadows()
end

---------------------------------------------------------------------- what the captain sees under the water

type Coming = { from: number, till: number }
local coming: { [number]: Coming } = {} -- leviathan id -> her next blow
local painted: { [string]: boolean } = {}

-- what shines gets a small Neon body just under the surface; the painter's light spot is only the glow round it
local LAMP_DEPTH, LAMP_SIZE = 20, 0.3 -- studs under the surface; share of the glow's radius
local lamps: { [string]: { BasePart } } = {}

local function shine(name: string, spots: { any }, t: number)
	local list, n = lamps[name] or {}, 0
	lamps[name] = list
	for _, s in spots do
		if s.light then
			n += 1
			local p = list[n]
			if not p then
				p = Instance.new("Part")
				p.Name, p.Shape, p.Material = "SeaLight", Enum.PartType.Ball, Enum.Material.Neon
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.Parent = workspace
				list[n] = p
			end
			local size = math.max(s.radius * LAMP_SIZE * math.min(s.strength / 0.5, 1), 0.05)
			p.Size, p.Color = Vector3.new(size, size, size), Color3.fromHex(s.colour)
			p.CFrame = CFrame.new(s.x, math.max(s.y, Sea.level(s.x, s.z, t) - LAMP_DEPTH), s.z)
		end
	end
	for i = #list, n + 1, -1 do
		list[i]:Destroy()
		list[i] = nil
	end
	if n == 0 then
		lamps[name] = nil
	end
end

local function paint(world: Folder, render: any)
	local t = workspace:GetServerTimeNow()
	local seen: { [string]: boolean } = {}
	for _, model in world:GetChildren() do
		local back: { any }, zones: { [string]: any }, id = {}, {}, nil
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then
				local n = string.match(p.Name, "^Back(%d+)$")
				if n then
					table.insert(back, { n = tonumber(n), at = p.Position })
				else
					zones[p.Name] = p.Position
				end
				id = p:GetAttribute("LeviathanId")
			end
		end
		table.sort(back, function(a, b)
			return a.n < b.n
		end)
		for i, b in back do
			back[i] = b.at
		end
		local blow = id and coming[id]
		local warn = blow and t < blow.till and math.clamp((t - blow.from) / math.max(blow.till - blow.from, 0.1), 0, 1) or 0
		local spots = Below.spots(string.match(model.Name, "^%a+") or "", back, zones, t, warn)
		if #spots > 0 then
			seen[model.Name], painted[model.Name] = true, true
			local water = {}
			for _, s in spots do
				if not s.lamp then
					table.insert(water, s)
				end
			end
			render.below(model.Name, water)
			shine(model.Name, spots, t)
		end
	end
	for name in painted do
		if not seen[name] then
			painted[name] = nil
			render.below(name, {})
			shine(name, {}, t)
		end
	end
end

local function watchBelow()
	local world = workspace:WaitForChild("Leviathans") :: Folder
	local module_ = Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("SeaRender", 30)
	local render = module_ and require(module_) :: any
	if not render or not render.below then
		return -- the clear water is not installed: only her real body shows
	end
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= CFG.Paint then
			since = 0
			if next(painted) or #world:GetChildren() > 0 then
				paint(world, render)
			end
		end
	end)
end

---------------------------------------------------------------------- words on the screen

local function say(text: string, small: string?, seconds: number)
	line.Text, under.Text = UI.styleText("Judgement", text), small or ""
	line.Visible, under.Visible = true, small ~= nil
	lineTill = os.clock() + seconds
	wake()
end

local on: { [string]: (...any) -> () } = {}
function on.stage(id, stage, kind, _ship, left, text)
	if Body then
		Body.stage(id, stage, kind)
	end
	local name = Data.Kinds[kind] and Data.Kinds[kind].name or ""
	offer.Visible = stage == "hush" or stage == "mark" or stage == "shadow" or stage == "measure"
	if stage == "measure" then
		say(text, name .. " is waiting for an answer.", math.min(left, 14))
	elseif stage == "hunt" then
		say(name, text, 5)
	else
		say(LINES[stage] or "", nil, 7)
	end
end
-- A border was crossed: the sign first, the name under it.
function on.realm(_id, kindId)
	local realm = kindId and Realms.List[kindId]
	if kindId == "Sovereign" then
		say(Realms.Sovereign.sign, Realms.Sovereign.name .. ". No leviathan hunts here.", 9)
	elseif realm then
		say(realm.sign, realm.name .. ". " .. Data.Kinds[kindId].name .. " holds these waters.", 9)
	end
end
-- The sea has begun to carry this one back from the end of the world.
function on.passage()
	say(Realms.Passage.sign, Realms.Passage.name .. ". " .. Realms.Passage.line, 9)
end
function on.windup(id, what, x, z, seconds, text, reach, ship, beam)
	if Body then
		Body.windup(id, what, x, z, seconds, ship, beam)
	end
	local t = workspace:GetServerTimeNow()
	coming[id] = { from = t, till = t + seconds }
	ring(x, z, reach, seconds)
	say(text, nil, seconds)
end
-- struck while swimming: the server took the blood, the body is ours to throw
function on.thrown(_id, x, y, z)
	local body = Players.LocalPlayer.Character
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.AssemblyLinearVelocity += Vector3.new(x, y, z)
	end
end
function on.broke(_id, zone)
	if zone ~= "heart" and zone ~= "throat" then
		UI.toast("leviathan", "Broken", "She is weaker there.", nil, 2)
	end
end
function on.words(_id, who)
	say("The words are spoken", who, 5)
end
function on.slain(_id, witnesses)
	if witnesses then
		say("Written in the Rolls of the Cradle", "Witnessed by " .. table.concat(witnesses, ", "), 8)
	end
end
function on.thunder(_id, x, _y, z)
	ring(x, z, 14, 0.8)
end
function on.reef(_id, x, z, seconds)
	ring(x, z, 45, seconds)
end
function on.ended(id, how)
	if Body then
		Body.ended(id)
	end
	coming[id] = nil
	offer.Visible = false
	if ENDS[how] then
		say(ENDS[how], nil, 7)
	end
end
-- Her blessing. Without her models in the place the sea goes dark and cold round the swimmer and the words carry it.
function on.blessing(_id, seconds, names)
	if Goddess.play(seconds) then
		task.delay(seconds * 0.62, function() -- when the light has reached you
			say("She gives you her leave.", #names > 0 and table.concat(names, ", ") or nil, seconds * 0.3)
		end)
		return
	end
	local dark = Instance.new("ColorCorrectionEffect")
	dark.Name, dark.TintColor, dark.Brightness = "SeaBlessing", Color3.new(1, 1, 1), 0
	dark.Parent = Lighting
	TweenService:Create(dark, TweenInfo.new(CFG.Dark.In), { TintColor = CFG.Dark.Tint, Brightness = CFG.Dark.Brightness }):Play()
	say("She has come to see who you are.", nil, seconds / 2)
	task.delay(seconds / 2, function()
		say("She gives you her leave.", #names > 0 and table.concat(names, ", ") or nil, seconds / 2)
	end)
	task.delay(seconds - CFG.Dark.Out, function()
		TweenService:Create(dark, TweenInfo.new(CFG.Dark.Out), { TintColor = Color3.new(1, 1, 1), Brightness = 0 }):Play()
	end)
	task.delay(seconds, function()
		dark:Destroy()
	end)
end
-- Blue fire: open places glow for a while. Parts carry `Open` from the server.
function on.reveal(_id, seconds)
	local marks = {}
	for _, p in game:GetService("CollectionService"):GetTagged("LeviathanZone") do
		if p:GetAttribute("Open") and #marks < 12 then
			local h = Instance.new("Highlight")
			h.FillColor, h.OutlineColor, h.FillTransparency, h.Adornee = CFG.Cold, CFG.Cold, 0.55, p
			h.Parent = p
			table.insert(marks, h)
		end
	end
	task.delay(seconds, function()
		for _, h in marks do
			h:Destroy()
		end
	end)
end

---------------------------------------------------------------------- the panel

local panel: Frame, step: TextLabel, points: TextLabel, dock: any
local rows: { [string]: { mark: TextLabel, button: any, use: any, on: boolean } } = {}
local open = false

function on.favour(_id, info, show)
	if not info then
		UI.setOverlay("Favour", open)
		return
	end
	step.Text = UI.styleText("Judgement", info.step)
	points.Text = info.owed and "She is waiting for you in deep water." or info.after and ("%d, the next step at %d"):format(info.points, info.after) or tostring(info.points)
	for _, b in info.list do
		local r = rows[b.id]
		r.on = b.on
		r.mark.Text = b.on and "Carried" or b.can and "Offered" or "Not yet"
		r.button.Visible = b.can
		if r.use then
			r.use.Visible = b.on
		end
	end
	if show and not open then
		open = true
		dock.show()
	end
end

local function build()
	local root = UI.screen("LeviathanUI", 12)
	line = UI.text("Judgement", "", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.14, 0), Size = UDim2.new(0.7, 0, 0, 40), TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Visible = false, Parent = root })
	under = UI.text("Lede", "", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.14, 48), Size = UDim2.new(0.6, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Center, Visible = false, Parent = root })
	UI.halo(line)
	UI.halo(under)
	offer = UI.button("Give something to the sea", function()
		ask:FireServer("offer")
	end, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.8, 0), Size = UDim2.fromOffset(260, 38), Visible = false, Parent = root })

	panel = UI.panel({ Name = "Favour", Visible = false, Parent = root }, { frieze = true })
	UI.padding(panel, 20)
	dock = UI.dock(panel, "right", CFG.Width, CFG.Height)
	UI.text("Eyebrow", "The sea's favour", { Position = UDim2.fromOffset(0, 8), Parent = panel })
	step = UI.text("Judgement", "Unmet", { Position = UDim2.fromOffset(0, 26), Parent = panel })
	points = UI.text("Small", "", { Position = UDim2.fromOffset(0, 64), Parent = panel })
	UI.button("Give to the sea", function()
		ask:FireServer("offer")
	end, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 26), Size = UDim2.fromOffset(150, 34), Parent = panel })
	local list = UI.new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 96), Size = UDim2.new(1, 0, 1, -96), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = panel,
	})
	UI.list(list, 6)
	local whose: string? = nil
	for i, b in Favour.List do
		if b.whose and b.whose ~= whose then -- a heading over each leviathan's three
			whose = b.whose
			local head = UI.new("Frame", { Size = UDim2.new(1, -8, 0, 60), BackgroundTransparency = 1, LayoutOrder = i * 2 - 1, Parent = list })
			UI.text("Eyebrow", Realms.List[b.whose].name, { Position = UDim2.fromOffset(0, 14), Parent = head })
			UI.text("CardTitle", b.whose, { Position = UDim2.fromOffset(0, 30), Parent = head })
		end
		local row = UI.new("Frame", { Size = UDim2.new(1, -8, 0, 78), BackgroundTransparency = 1, LayoutOrder = i * 2, Parent = list })
		UI.text("CardTitle", b.name, { Size = UDim2.new(1, -170, 0, 22), Parent = row })
		UI.text("Small", b.text, { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, -170, 0, 38), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = row })
		local mark = UI.text("Eyebrow", "Not yet", { Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, -170, 0, 14), Parent = row })
		local r: any = { mark = mark, on = false }
		r.button = UI.button("Carry", function()
			ask:FireServer("carry", b.id, not r.on)
		end, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(78, 32), Visible = false, Parent = row })
		if b.skill then
			r.use = UI.button("Use", function()
				ask:FireServer("use", b.id)
			end, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -84, 0, 0), Size = UDim2.fromOffset(78, 32), Visible = false, Parent = row })
		end
		rows[b.id] = r
	end
end

function Client.toggle()
	if open then
		open = false
		UI.setOverlay("Favour", false)
		dock.hide()
	elseif not UI.anyOverlay("Favour") then
		UI.setOverlay("Favour", true)
		ask:FireServer("panel") -- the panel opens with the answer
	end
end

function Client.start()
	local remotes = ReplicatedStorage:WaitForChild("LeviathanRemotes")
	ask = remotes:WaitForChild("Ask") :: RemoteEvent
	build()
	task.spawn(watchPlaces)
	task.spawn(watchBelow);
	(remotes:WaitForChild("Event") :: RemoteEvent).OnClientEvent:Connect(function(name: string, ...)
		local fn = on[name]
		if fn then
			fn(...)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, taken)
		if taken then
			return
		end
		if UI.keyIs(input, CFG.Key) or (open and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB)) then
			Client.toggle()
		end
	end)
	-- F2 has a button for it too
	local g = _G :: any
	g.SeaFavourUI = Client
end

return Client
]=] })
table.insert(NEW, { path = 'ServerScriptService.SeaFavourService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: owns each character's favour with the sea goddess on the server: deeds, boons, skills, saving (field `sea` of the character).
-- Dependencies: ReplicatedStorage.Leviathans (SeaFavour, LeviathanConfig); SeaService and ShipService for skills; LeviathanService hands in its share.
-- Public: init({ current, notify }), state(player), deed(player, name), get(player) -> { [stat] = mult }, carry(player, id, on), use(player, id) -> ok, why,
--   bless(player) -> names, blessing[player] = server time until which she holds them,
--   earn(player, kindId, how), realm[player] = the leviathan in whose waters they are (LeviathanService keeps it),
--   pass(player, kindId, seconds?) -> seconds left, offer(player) -> ok, why, describe(player), setTier(player, i), onSkill[key] = fn(player, shipRecord) -> boolean, signal Skill (player, key, shipId), signal Changed (player).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")

local folder = ReplicatedStorage:WaitForChild("Leviathans")
local Config = require(folder:WaitForChild("LeviathanConfig")) :: any
local Favour = require(folder:WaitForChild("SeaFavour")) :: any

local Service = {}
local skill, changed = Instance.new("BindableEvent"), Instance.new("BindableEvent")
Service.Skill = skill.Event -- the ships listen for "gust" and "mend"
Service.Changed = changed.Event

local game_: { current: (Player) -> any, notify: (Player, string) -> () }? = nil
local cleaned: { [Player]: any } = {} -- the character table whose `sea` was checked, so a loaded save is cleaned once
Service.blessing = {} :: { [Player]: number }
Service.realm = {} :: { [Player]: string }
local ready: { [Player]: { [string]: number } } = {}

function Service.init(host: any)
	game_ = host
end

function Service.state(player: Player): any
	local c = game_ and game_.current(player)
	if not c then
		return nil
	end
	if cleaned[player] ~= c then
		c.sea = Favour.clean(c.sea)
		cleaned[player], ready[player] = c, nil
	end
	return c.sea
end

local function say(player: Player, text: string)
	if game_ then
		game_.notify(player, text)
	end
end
Service.say = say

local function stepName(state: any): string
	return (Favour.tierInfo(state))
end

function Service.deed(player: Player, name: string): number
	local state = Service.state(player)
	if not state then
		return 0
	end
	local was = Favour.tier(state)
	local got = Favour.deed(state, name, os.time())
	local now = Favour.tier(state)
	if now ~= was then
		say(player, (now > was and "The sea thinks better of you: %s." or "The sea thinks less of you: %s."):format(stepName(state)))
	end
	if now > was and Favour.owed(state) then
		say(player, "She wants to see you. Dive in deep water, away from every hunt.")
	end
	changed:Fire(player)
	return got
end

-- What a leviathan gives by itself when a hunt ends "letgo" or "slain".
function Service.earn(player: Player, kindId: string, how: string)
	local state = Service.state(player)
	local name = state and Favour.earn(state, kindId, how)
	if name then
		say(player, ("%s: %s. Carry it from the sea's favour."):format(kindId, name))
	end
	if state then
		changed:Fire(player)
	end
end

function Service.get(player: Player): { [string]: number }
	local state = Service.state(player)
	local got = state and Favour.get(state, Service.realm[player]) or {}
	if (Service.blessing[player] or 0) > workspace:GetServerTimeNow() then
		got.breath, got.cold, got.press = 0, 0, 0 -- in her keeping nobody drowns
	end
	return got
end

function Service.owed(player: Player): boolean
	local state = Service.state(player)
	return state ~= nil and Favour.owed(state)
end

-- What she is about to give, for the words on the screen.
function Service.preview(player: Player): { string }
	local state = Service.state(player)
	return state and Favour.bless(Favour.clean(state)) or {}
end

function Service.touch(player: Player)
	changed:Fire(player)
end

function Service.bless(player: Player): { string }
	local state = Service.state(player)
	local names = state and Favour.bless(state) or {}
	changed:Fire(player)
	return names
end

-- Her leave to dive at the place that leviathan holds. With seconds it is given, without it is only read.
function Service.pass(player: Player, kindId: string, seconds: number?): number
	local state = Service.state(player)
	return state and Favour.pass(state, string.lower(kindId), os.time(), seconds) or 0
end

function Service.carry(player: Player, id: string, on: boolean): (boolean, string?)
	local state = Service.state(player)
	if not state then
		return false, "Play a character first."
	end
	local ok, why = Favour.carry(state, id, on)
	if ok then
		changed:Fire(player)
	end
	return ok, why
end

function Service.offer(player: Player): (boolean, string?)
	local take = ServerStorage:FindFirstChild("TakeItem") :: BindableFunction?
	if not take or not Service.state(player) then
		return false, "Play a character first."
	end
	for _, id in Config.Offerings do
		if take:Invoke(player, id, 1) == 1 then
			local got = Service.deed(player, "offering")
			say(player, got > 0 and "The water closes over it without a ring." or "She has had enough from you for now.")
			return true, nil
		end
	end
	return false, "You carry nothing the sea would want: a coin, bread or oil."
end

---------------------------------------------------------------------- skills

-- The ship whose wheel the player holds, or the one they own when nobody steers.
local function shipOf(player: Player): any
	local m = ServerScriptService:FindFirstChild("ShipService")
	if not m then
		return nil
	end
	local ships = (require(m) :: any)
	local id = ships.riderAt(player)
	if not id then
		return nil
	end
	for _, s in ships.near(0, 0, 1e6) do
		if s.id == id then
			return s
		end
	end
	return nil
end

local function sea(): any
	local m = ServerScriptService:FindFirstChild("SeaService")
	return m and require(m) or nil
end

local function disturb(record: any, seconds: number): boolean
	local s = sea()
	record.t0 = workspace:GetServerTimeNow()
	record.t1 = record.t0 + seconds
	return s ~= nil and s.disturb(record) ~= nil
end

Service.onSkill = {
	calm = function(_player, ship)
		return disturb({ kind = "hush", x = ship.x, z = ship.z, radius = 260, strength = 1 }, 22)
	end,
	wave = function(_player, ship)
		local fx, fz = -math.sin(ship.yaw), -math.cos(ship.yaw)
		return disturb({ kind = "rogue", x = ship.x + fx * 110, z = ship.z + fz * 110, radius = 45, height = 26, dirX = fx, dirZ = fz, speed = 62, span = 260 }, 14)
	end,
	ring = function(_player, ship)
		local bx, bz = math.sin(ship.yaw), math.cos(ship.yaw)
		return disturb({ kind = "hollow", x = ship.x + bx * 210, z = ship.z + bz * 210, radius = 120, height = 18, spin = 1.6 }, 14)
	end,
} :: { [string]: (Player, any) -> boolean }

function Service.use(player: Player, id: string): (boolean, string?)
	local state = Service.state(player)
	local boon = Favour.Boons[id]
	if not state or not boon or not boon.skill or not table.find(state.on, id) then
		return false, "You do not carry that."
	end
	local mine = ready[player] or {}
	ready[player] = mine
	local now = os.clock()
	if (mine[id] or 0) > now then
		return false, ("Not yet: %d seconds."):format(math.ceil(mine[id] - now))
	end
	local ship = shipOf(player)
	if not ship and boon.skill ~= "carry" and boon.skill ~= "light" then -- both are for someone in the water
		return false, "Stand on your ship."
	end
	local fn = Service.onSkill[boon.skill]
	if fn and not fn(player, ship) then
		return false, "The sea does not answer here."
	end
	mine[id] = now + boon.wait
	skill:Fire(player, boon.skill, ship and ship.id)
	return true, nil
end

---------------------------------------------------------------------- for the panel and F2

function Service.describe(player: Player): any
	local state = Service.state(player)
	if not state then
		return nil
	end
	local name, after = Favour.tierInfo(state)
	local list, now = {}, os.clock()
	for _, b in Favour.List do
		local ok, why = Favour.can(state, b.id)
		table.insert(list, { id = b.id, can = ok, why = why, on = table.find(state.on, b.id) ~= nil, wait = math.max(0, ((ready[player] or {})[b.id] or 0) - now) })
	end
	return { step = name, owed = Favour.owed(state), points = state.p, after = after, list = list, mark = state.m, slain = state.r }
end

function Service.setTier(player: Player, i: number): boolean
	local state = Service.state(player)
	local t = Config.Favour.Tiers[i]
	if not state or not t then
		return false
	end
	state.b = math.max(state.b, i) -- the F2 menu gives the step with its boons; the blessing has its own button
	Favour.add(state, (i == 1 and Config.Favour.Low or i == Config.Favour.Unmet and 1 or t.from + 1) - state.p)
	changed:Fire(player)
	return true
end

Players.PlayerRemoving:Connect(function(player)
	cleaned[player], ready[player], Service.blessing[player], Service.realm[player] = nil, nil, nil, nil
end)

return Service
]=] })
table.insert(NEW, { path = 'ServerScriptService.LeviathanService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: leviathans in the world: finds captains who sailed too far out, runs each hunt on one clock, moves the hit parts, pays out carcass and favour.
-- Dependencies: ReplicatedStorage.Leviathans (LeviathanHunt, Data, Config, Items, Realms), Sea, SeaService, ShipService, SeaFavourService; optional ReputationService; hook GiveItem.
-- Public: start(), hit(id, zone, amount, kind, shipId?, player?) -> taken, pull(id) -> 0..1, begin(kindId, ship, player?) -> id?, near, lure, guard(kindId, x?, z?, radius?), realm(x, z) -> kindId?, studs inside,
--   signals Ended(kind, how, player, x, z, aboard), Slain(record), Stage(kind, stage, player, shipId, x, z).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local folder = ReplicatedStorage:WaitForChild("Leviathans")
local Config = require(folder:WaitForChild("LeviathanConfig")) :: any
local Data = require(folder:WaitForChild("LeviathanData")) :: any
local Items = require(folder:WaitForChild("LeviathanItems")) :: any
local Hitbox = require(folder:WaitForChild("LeviathanHitbox")) :: any
local Hunt = require(folder:WaitForChild("LeviathanHunt")) :: any
local Realms = require(folder:WaitForChild("LeviathanRealms")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local SeaService = require(ServerScriptService:WaitForChild("SeaService")) :: any
local Ships = require(ServerScriptService:WaitForChild("ShipService")) :: any
local Favour = require(ServerScriptService:WaitForChild("SeaFavourService")) :: any

local EVERYWHERE = 1e6 -- radius that takes in the whole sea
local SEGMENTS = 30 -- stand-in parts at most for one back
local CLOUD = 2600 -- studs over the sea from where her lightning comes
local BOLT = 420 -- borrowed thunder

local Service = {}
local ended, slain, staged = Instance.new("BindableEvent"), Instance.new("BindableEvent"), Instance.new("BindableEvent")
Service.Ended, Service.Slain, Service.Stage = ended.Event, slain.Event, staged.Event

type Live = { id: number, hunt: any, player: Player?, model: Folder, parts: { [string]: BasePart }, back: { BasePart }, helpers: { [Player]: boolean }, prompts: { ProximityPrompt }, climb: boolean, step: number, back0: number }
local live: { [number]: Live } = {}
local nextId = 0
local ships: { [number]: any } = {}
local sunk: { [number]: boolean } = {}
local out: { [Player]: number } = {} -- how far she has come to noticing a captain, 0..1
local quiet: { [number]: number } = {} -- ship id -> unheard until (No echo)
local thunder: { [Player]: number } = {} -- Borrowed thunder until
local asks: { [Player]: { left: number, at: number } } = {}
local event: RemoteEvent
local world: Folder
local guards: { [string]: Vector3 } = {} -- kind -> x, radius, z of the dive site she holds

local function now(): number
	return workspace:GetServerTimeNow()
end

local function captainOf(ship: any): Player?
	local owner = ship.owner
	if owner and owner.Parent then
		return owner -- the captain stays the captain, whoever stands at the wheel
	end
	return ship.helm
end

local function hear(ship: any): any
	return { id = ship.id, x = ship.x, z = ship.z, yaw = ship.yaw, speed = ship.speed, noise = (quiet[ship.id] or 0) > now() and 0 or ship.noise }
end

---------------------------------------------------------------------- telling clients

local function eachNear(l: Live, fn: (Player) -> ())
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and ((root.Position.X - l.hunt.x) ^ 2 + (root.Position.Z - l.hunt.z) ^ 2) < Config.Net.Interest ^ 2 then
			fn(player)
		end
	end
end
local function tell(l: Live, name: string, ...)
	local args = table.pack(...)
	eachNear(l, function(player)
		event:FireClient(player, name, l.id, table.unpack(args, 1, args.n))
	end)
end

---------------------------------------------------------------------- her body as parts

local PALE, HIDE = Color3.fromHex("#86A0AA"), Color3.fromHex("#39422F")
local function part(l: Live, name: string, size: Vector3, zone: string, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = name, size, color
	p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow = true, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	-- with a finished body in place these parts only catch bolts
	p.Transparency = ReplicatedStorage:FindFirstChild("LeviathanMeshes") and 1 or 0
	p:SetAttribute("LeviathanId", l.id)
	p:SetAttribute("Zone", zone)
	p.Parent = l.model
	CollectionService:AddTag(p, "LeviathanZone")
	return p
end

local function build(l: Live)
	local kind = l.hunt.kind
	local alive = Hitbox.Live[kind.id] and (kind.holes or kind.strides)
	for _, z in (alive or kind).zones do
		l.parts[z.id] = part(l, z.id, Vector3.new(z.size[1], z.size[2], z.size[3]), z.id, PALE)
	end
	if kind.girth > 0 then
		local long = alive and alive.long or kind.real or kind.length
		l.back0 = alive and alive.back or 0
		local n = math.clamp(math.floor(long / (kind.girth * 0.5)), 4, SEGMENTS)
		l.step = long / n
		for i = 1, n do
			table.insert(l.back, part(l, "Back" .. i, Vector3.new(kind.girth * 0.8, kind.girth * 0.5, l.step * 1.08), "hide", HIDE))
		end
	end
end

local function move(l: Live)
	l.model:SetAttribute("At", Vector3.new(l.hunt.x, l.hunt.yaw, l.hunt.z)) -- her body on the clients follows this
	l.model:SetAttribute("Prey", Vector3.new(l.hunt.seen.x, 0, l.hunt.seen.z)) -- and looks there
	local list, frames = {}, {}
	for _, z in l.hunt:zones() do
		local p = l.parts[z.id]
		if z.broken then
			p.CanQuery, p.Transparency = false, 1
		end
		p:SetAttribute("Open", z.open)
		table.insert(list, p)
		table.insert(frames, CFrame.new(z.x, z.y, z.z) * CFrame.Angles(0, z.yaw, 0))
	end
	for i, p in l.back do
		local x, y, z, yaw = l.hunt:along(l.back0 + (i - 0.5) * l.step, 0, -0.18 * l.hunt.kind.girth)
		table.insert(list, p)
		table.insert(frames, CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0))
	end
	workspace:BulkMoveTo(list, frames, Enum.BulkMoveMode.FireCFrameChanged)
	-- feet hold on her only while she lies still
	local climb = l.hunt.stage == "slack" or l.hunt.stage == "carcass"
	if climb ~= l.climb then
		l.climb = climb
		for _, p in list do
			(p :: BasePart).CanCollide = climb and (p :: BasePart).CanQuery
		end
	end
end

---------------------------------------------------------------------- favour and standing

local function give(player: Player, id: string, n: number)
	local hook = ServerStorage:FindFirstChild("GiveItem") :: BindableFunction?
	if hook then
		local ok, why = pcall(hook.Invoke, hook, player, id, n)
		if not ok then
			warn("LeviathanService: salvage not given:", why)
		end
	end
end

local function standing(player: Player, faction: string, points: number)
	local m = ServerScriptService:FindFirstChild("ReputationService")
	if m then
		local ok, why = pcall(function()
			(require(m) :: any).add(player, faction, points)
		end)
		if not ok then
			warn("LeviathanService: standing not changed:", why)
		end
	end
end

-- Everyone on the hunted ship and its captain: they share how it ended.
local function aboard(l: Live): { Player }
	local list = {}
	local ship = ships[l.hunt.ship]
	for who in ship and ship.crew or {} do
		table.insert(list, who)
	end
	if l.player and not table.find(list, l.player) then
		table.insert(list, l.player)
	end
	return list
end

-- She circles the place she holds while nobody is hunted by her. Clients draw the shadow from this attribute.
local function showGuard(kindId: string)
	if not world then
		return -- the divers may name their places before this service starts; Service.start shows them
	end
	local at: Vector3? = guards[kindId]
	for _, l in live do
		if l.hunt.kind.id == kindId then
			at = nil
		end
	end
	world:SetAttribute("Guard" .. kindId, at)
end

-- The rite: the master of another house has to see it.
local function witnesses(l: Live): { Player }
	local list = {}
	local mine = l.player and l.player:GetAttribute("House")
	for _, ship in ships do
		local who = captainOf(ship)
		if who and who ~= l.player and not l.helpers[who] and (ship.x - l.hunt.x) ^ 2 + (ship.z - l.hunt.z) ^ 2 < Config.Mark.Reach ^ 2 then
			local house = who:GetAttribute("House")
			if house and house ~= mine then
				table.insert(list, who)
			end
		end
	end
	return list
end

local function close(player: Player?, how: string, region: string)
	local state = player and Favour.state(player)
	if not state then
		return
	end
	if how ~= "lost" then
		state.m = nil
	end
	if how == "letgo" then
		state.s[region] = os.time() + Config.Favour.LetGoPeace
	elseif how == "slain" then
		state.s[region] = os.time() + Config.Favour.SlainPeace
	elseif how == "escaped" or how == "yielded" then
		state.s[region] = os.time() + Config.Shelf.Forget
	end
end

---------------------------------------------------------------------- the carcass

local function near(l: Live, player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local heart = l.parts.heart or l.parts.throat
	return root ~= nil and (root.Position - heart.Position).Magnitude < Config.Carcass.Reach + heart.Size.Magnitude / 2
end

local function prompts(l: Live)
	local heart = l.parts.heart or l.parts.throat
	heart.CanQuery = true
	local function prompt(name: string, key: Enum.KeyCode, pad: Enum.KeyCode, hold: number, row: number, fn: (Player) -> boolean)
		local p = Instance.new("ProximityPrompt")
		p.ActionText, p.ObjectText, p.KeyboardKeyCode, p.GamepadKeyCode, p.HoldDuration = name, l.hunt.kind.name, key, pad, hold
		p.MaxActivationDistance, p.RequiresLineOfSight, p.Exclusivity = Config.Rail.Reach, false, Enum.ProximityPromptExclusivity.AlwaysShow
		p.UIOffset = Vector2.new(0, row * 74)
		p.Parent = heart
		table.insert(l.prompts, p)
		p.Triggered:Connect(function(player)
			if near(l, player) and fn(player) then
				p:Destroy()
			end
		end)
	end
	prompt("Speak the words", Enum.KeyCode.T, Enum.KeyCode.ButtonY, 1.5, -1, function(player)
		if l.hunt:words(player) then
			Favour.deed(player, "words")
			tell(l, "words", player.DisplayName)
		end
		return true
	end)
	prompt("Cut a share", Enum.KeyCode.E, Enum.KeyCode.ButtonX, Config.Rail.Hold, 0, function(player)
		local n, waste = l.hunt:cut(player)
		if n then
			for _, s in Items.share(l.hunt.kind, n) do
				give(player, s.id, s.count)
			end
			if waste then
				Favour.deed(player, "waste")
				Favour.say(player, "That was more than was given.")
			end
		end
		return l.hunt.shares <= 0
	end)
	local function choice(where: string)
		return function(player: Player): boolean
			-- with the captain gone the crew decides, or a heart would lie there for nobody
			if l.player and player ~= l.player or not l.player and not table.find(aboard(l), player) then
				Favour.say(player, "The heart-bone is the captain's to give.")
				return false
			end
			if not l.hunt:heart(where) then
				return true
			end
			local kind = l.hunt.kind
			if where == "sea" then
				Favour.deed(player, "heart")
				local state = Favour.state(player)
				if state then
					state.h[kind.gift] = true
				end
				Favour.say(player, "It sinks without a sound. Follow it down: she wants to see who gave it back.")
			else
				give(player, kind.bone, 1)
				standing(player, "bloc:sirens_end", Config.Standing.heart)
				standing(player, "h_pristane", Config.Standing.pristane)
				Favour.say(player, "Siren's End will hear of this before you are home.")
			end
			tell(l, "heart", where)
			for _, p in l.prompts do
				if string.find(p.ActionText, "Heart-bone", 1, true) then
					p:Destroy() -- one heart, one choice
				end
			end
			return false
		end
	end
	prompt("Heart-bone: give it back to the sea", Enum.KeyCode.Y, Enum.KeyCode.DPadUp, 2.5, 1, choice("sea"))
	prompt("Heart-bone: carry it to Siren's End", Enum.KeyCode.G, Enum.KeyCode.DPadDown, 2.5, 2, choice("house"))
end

---------------------------------------------------------------------- what a hunt tells us

local ctx = {
	realm = Realms.inside, sovereign = Realms.sovereign,
	height = Sea.height, deepness = Sea.deepness,
	tide = function(t: number): string
		local _, _, state = Sea.tide(t)
		return state
	end,
	ship = function(id: number): (any, string?)
		if sunk[id] then
			return nil, "sunk"
		end
		local s = ships[id]
		return s and hear(s) or nil, "gone"
	end,
	near = function(x: number, z: number, r: number): { any }
		return Ships.near(x, z, r)
	end,
	strike = function(id: number, hit: any)
		Ships.damage(id, hit)
	end,
	push = function(id: number, x: number, y: number, z: number)
		Ships.push(id, x, y, z)
	end,
	hold = function(id: number, holder: any, slow: number, seconds: number)
		Ships.hold(id, holder, slow, seconds)
	end,
	disturb = SeaService.disturb, calm = SeaService.calm,
	level = Sea.level,
	-- whoever is in the water near a blow; on a deck the hull takes it
	bodies = function(x: number, z: number, r: number): { any }
		local found = {}
		for _, player in Players:GetPlayers() do
			local body = player.Character
			local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
			local human = body and body:FindFirstChildOfClass("Humanoid")
			if root and human and human.Health > 0 and not Ships.riderAt(player) then
				local p = root.Position
				if (p.X - x) ^ 2 + (p.Z - z) ^ 2 <= r * r then
					table.insert(found, { key = player, x = p.X, y = p.Y, z = p.Z })
				end
			end
		end
		return found
	end,
	wound = function(player: any, amount: number, x: number, y: number, z: number)
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if human then
			if amount > 0 then -- thrown water only shoves
				human:TakeDamage(amount)
			end
			event:FireClient(player, "thrown", 0, x, y, z) -- a body is moved by its own player's machine
		end
	end,
} :: any

-- F2 only: the invisible shapes of a blow, made visible while it lands
local showing = false
local function shapes(l: Live): (({ any }, number) -> ())?
	if not showing then
		return nil
	end
	local shown: { Part } = {}
	return function(caps, still)
		for i = #caps + 1, #shown do
			shown[i]:Destroy()
			shown[i] = nil
		end
		for i, c in caps do
			local p = shown[i]
			if not p then
				p = Instance.new("Part")
				p.Name, p.Shape, p.Material, p.Color, p.Transparency = "Hitbox", Enum.PartType.Cylinder, Enum.Material.Neon, Color3.new(1, 0.25, 0.2), 0.6
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.Parent = l.model
				shown[i] = p
			end
			local a, b = Vector3.new(c[1], c[2] + still, c[3]), Vector3.new(c[4], c[5] + still, c[6])
			local axis = (b - a).Magnitude > 0.1 and (b - a).Unit or Vector3.yAxis
			local up = math.abs(axis.Y) > 0.95 and Vector3.xAxis or Vector3.yAxis
			p.Size = Vector3.new(math.min(2048, (b - a).Magnitude + c[7]), c[7] * 2, c[7] * 2)
			p.CFrame = CFrame.lookAt((a + b) / 2, b + axis, up) * CFrame.Angles(0, math.pi / 2, 0)
		end
	end
end

local function lightning(x: number, z: number)
	local remotes = ReplicatedStorage:FindFirstChild("WorldRemotes")
	local sky = remotes and remotes:FindFirstChild("Lightning")
	if sky then
		sky:FireAllClients(Vector3.new(x, Sea.level(x, z, now()), z), math.random(1, 2 ^ 30), CLOUD)
	end
end

local on: { [string]: (Live, ...any) -> () } = {}
function on.stage(l, stage, left)
	local kind = l.hunt.kind
	local text = stage == "measure" and kind.question or stage == "hunt" and kind.title or nil
	tell(l, "stage", stage, kind.id, l.hunt.ship, left, text)
	if stage == "mark" and l.player then
		local state = Favour.state(l.player)
		if state then
			state.m = kind.region
		end
	elseif stage == "carcass" then
		prompts(l)
	end
	staged:Fire(kind.id, stage, l.player, l.hunt.ship, l.hunt.x, l.hunt.z)
end
function on.windup(l, id, x, z, seconds, text, reach, ship, beam)
	tell(l, "windup", id, x, z, seconds, text, reach, ship, beam)

end
function on.blow(l, id, x, z)
	if id == "bolt" then
		lightning(x, z) -- drawn by WeatherFX
	end
	tell(l, "blow", id, x, z)
end
function on.broke(l, zone)
	tell(l, "broke", zone)
end
function on.slain(l)
	local seen = witnesses(l)
	local names = {}
	for _, who in seen do
		table.insert(names, who.Name)
	end
	if l.player then
		l.helpers[l.player] = true
	end
	for player in l.helpers do
		Favour.deed(player, "slain")
		Favour.earn(player, l.hunt.kind.id, "slain")
		local state = Favour.state(player)
		if state and #seen > 0 then
			state.r[l.hunt.kind.id] = (state.r[l.hunt.kind.id] or 0) + 1 -- the Rolls of the Cradle
			standing(player, "bloc:sirens_end", Config.Standing.witnessed)
		end
	end
	slain:Fire({ kind = l.hunt.kind.id, captain = l.player, witnesses = seen, at = os.time() })
	tell(l, "slain", #seen > 0 and names or nil)
end
function on.ended(l, how)
	local kind = l.hunt.kind
	if how == "slain" and not l.hunt.spoken and l.player then
		Favour.deed(l.player, "silent")
	elseif how == "letgo" and l.player then
		Favour.deed(l.player, "letgo")
		Favour.earn(l.player, kind.id, "letgo")
	end
	close(l.player, how, kind.region)
	tell(l, "ended", how, kind.id)
	ended:Fire(kind.id, how, l.player, l.hunt.x, l.hunt.z, aboard(l))
	live[l.id] = nil
	showGuard(kind.id)
	l.model:Destroy() -- parts, tags and prompts go with it
end

---------------------------------------------------------------------- for ships and other systems

function Service.begin(kindId: string, ship: any, player: Player?): number?
	if not Data.Kinds[kindId] then
		return nil
	end
	nextId += 1
	local id = nextId
	local model = Instance.new("Folder")
	model.Name = kindId .. id
	model.Parent = world
	local l: any = { id = id, player = player, model = model, parts = {}, back = {}, helpers = {}, prompts = {}, climb = false, step = 0 }
	local c = table.clone(ctx)
	c.emit = function(name: string, hunt: any, ...)
		l.hunt = hunt
		local fn = on[name]
		if fn then
			fn(l, ...)
		end
	end
	c.shapes = shapes(l)
	l.hunt = Hunt.new(c, kindId, hear(ship), now(), math.random(1, 2 ^ 30))
	live[id] = l
	showGuard(kindId)
	build(l)
	move(l)
	return id
end

function Service.hit(id: number, zone: string, amount: number, kind: string, _shipId: number?, player: Player?): number
	local l = live[id]
	if not l or type(amount) ~= "number" then
		return 0
	end
	if player then
		l.helpers[player] = true
		if (thunder[player] or 0) > now() and l.hunt.zone[zone] then
			thunder[player] = nil
			amount += BOLT
			local p = l.parts[zone].Position
			tell(l, "thunder", p.X, p.Y, p.Z)
		end
	end
	local taken, how = l.hunt:hit(zone, amount, kind)
	if live[id] and taken > 0 then
		tell(l, "hit", zone, how)
	end
	return taken
end

local function lureAll(x: number, z: number, seconds: number, reach: number)
	for _, l in live do
		if (l.hunt.x - x) ^ 2 + (l.hunt.z - z) ^ 2 < reach * reach then
			l.hunt:lure(x, z, seconds)
		end
	end
end

-- A light or a sound that draws the hunting beasts within reach (default Config.Lure).
function Service.lure(x: number, z: number, seconds: number, reach: number?)
	lureAll(x, z, seconds, reach or Config.Lure)
end

-- The place a leviathan holds, once per site: her shadow circles there while she hunts nobody. Without a place she leaves it.
function Service.guard(kindId: string, x: number?, z: number?, radius: number?)
	for _, id in Data.Order do -- small letters are welcome: the divers name them so
		if string.lower(id) == string.lower(kindId) then
			if x and z and Realms.sovereign(x, z) > 0 then
				x = nil -- none of them keeps anything in his water
			end
			guards[id] = (x and z) and Vector3.new(x, radius or 900, z) or nil :: any
			showGuard(id)
		end
	end
end

-- Beasts within radius of a place, for a crew's dread and for lookouts. up = she shows above the water.
function Service.near(x: number, z: number, radius: number): { { id: number, kind: string, stage: string, up: boolean, x: number, z: number } }
	local out = {}
	for id, l in live do
		local h = l.hunt
		if (h.x - x) ^ 2 + (h.z - z) ^ 2 <= radius * radius then
			table.insert(out, { id = id, kind = h.kind.id, stage = h.stage, up = h.stage == "measure" or h.stage == "hunt" or h.stage == "slack", x = h.x, z = h.z })
		end
	end
	return out
end

function Service.pull(id: number): number
	local l = live[id]
	return l and l.hunt:pull() or 0
end

---------------------------------------------------------------------- skills that need a leviathan or a ship

local function skills()
	local S = Favour.onSkill
	function S.echo(_player, ship)
		quiet[ship.id] = now() + 12
		return true
	end
	function S.thunder(player)
		thunder[player] = now() + 10
		return true
	end
	function S.harbour(_player, ship)
		lureAll(ship.x + math.sin(ship.yaw) * 160, ship.z + math.cos(ship.yaw) * 160, 20, Config.Net.Interest)
		return true
	end
	function S.reveal(player)
		event:FireClient(player, "reveal", 0, 15)
		return true
	end
	-- the rock is a place ships run onto, not terrain: whoever comes near it is held
	function S.reef(_player, ship)
		local x, z = ship.x + math.sin(ship.yaw) * 90, ship.z + math.cos(ship.yaw) * 90
		event:FireAllClients("reef", 0, x, z, 20)
		task.spawn(function()
			for _ = 1, 20 do
				for _, other in Ships.near(x, z, 45) do
					if other.id ~= ship.id then
						Ships.hold(other.id, S, 0.85, 1.2)
						Ships.damage(other.id, { amount = 14, kind = "ram", x = x, z = z })
					end
				end
				task.wait(1)
			end
		end)
		return true
	end
	function S.carry(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or Ships.riderAt(player) then
			return false
		end
		for _, ship in ships do
			if ship.owner == player or ship.crew[player] then
				local _, y = Ships.pose(ship.id)
				root.CFrame = CFrame.new(ship.x, (y or 0) + 16, ship.z)
				return true
			end
		end
		return false
	end
end

---------------------------------------------------------------------- the clock

local function look()
	table.clear(ships)
	for _, s in Ships.near(0, 0, EVERYWHERE) do
		ships[s.id] = s
	end
end

local function hunted(player: Player): boolean
	for _, l in live do
		if l.player == player then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------- her blessing

-- She shows herself only here. The swimmer hangs still in her keeping; the client darkens the sea and shows her.
local function bless(player: Player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or Favour.blessing[player] then
		return
	end
	local held = root.Anchored
	local shield = Instance.new("ForceField")
	shield.Visible, shield.Parent = false, player.Character
	root.Anchored = true
	Favour.blessing[player] = now() + Config.Bless.Seconds
	Favour.touch(player) -- breath and cold stop now
	event:FireClient(player, "blessing", 0, Config.Bless.Seconds, Favour.preview(player))
	task.delay(Config.Bless.Seconds, function()
		shield:Destroy()
		if root.Parent then
			root.Anchored = held
		end
		if Favour.blessing[player] then -- still here, so it counts
			Favour.blessing[player] = nil
			Favour.bless(player)
			event:FireClient(player, "favour", 0, Favour.describe(player), false)
		end
	end)
end

local function called()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and not Favour.blessing[player] and Favour.owed(player) then
			local p = root.Position
			if Sea.deepness(p.X, p.Z) >= Config.Bless.Deep and p.Y < Sea.height(p.X, p.Z, now()) - Config.Bless.Under and #Service.near(p.X, p.Z, Config.Bless.Clear) == 0 then
				bless(player)
			end
		end
	end
end

-- A captain who lost the line is captain again on return, as long as she still hunts the ship.
local function returned()
	for _, l in live do
		local ship = not l.player and ships[l.hunt.ship]
		local owner = ship and ship.owner
		if owner and owner.Parent then
			l.player = owner
		end
	end
end

-- Whose waters is this? For charts, crews, the sea and the music. "Sovereign" is no leviathan: it is the sea around StormWall.
function Service.realm(x: number, z: number): (string?, number)
	local his = Realms.sovereign(x, z)
	if his > 0 then
		return "Sovereign", his
	end
	return Realms.at(x, z)
end

-- Crossing a border: the sign is told once, and boons that are stronger at home start or stop.
local north: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- who has been told that the sea turns them back
local function borders()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local x, z, was = root.Position.X, root.Position.Z, Favour.realm[player]
			local _, _, push = Realms.passage(x, z)
			if push > 0 and not north[player] then
				north[player] = true
				event:FireClient(player, "passage", 0)
			elseif push == 0 and Realms.inside("Shaqum", x, z) < 0 then
				north[player] = nil
			end
			local out = was and (if was == "Sovereign" then Realms.sovereign(x, z) else Realms.inside(was, x, z)) or -math.huge
			if out < -Config.Realm.Border then
				local is = if Realms.sovereign(x, z) > 0 then "Sovereign" else Realms.at(x, z)
				if is ~= was then
					Favour.realm[player] = is
					Favour.touch(player)
					event:FireClient(player, "realm", 0, is)
				end
			end
		end
	end
end

-- Who has sailed too far out?
local function watch(dt: number)
	local n, taken = 0, {}
	for _, l in live do
		n += 1
		taken[l.hunt.ship] = true
	end
	for _, ship in ships do
		local player = captainOf(ship)
		if player and not taken[ship.id] and not hunted(player) then
			local own, his = Realms.at(ship.x, ship.z), Realms.sovereign(ship.x, ship.z) > 0
			local kind = if his then nil elseif own then Data.Kinds[own] else Data.ofRegion(Sea.region(ship.x, ship.z))
			local region = kind and kind.region or ""
			local state = kind and Favour.state(player)
			if state and Sea.deepness(ship.x, ship.z) >= (own and Config.Mark.Own or Config.Mark.Deep) and (state.s[region] or 0) < os.time() then
				local need = (state.m == region or state.p < 0 or own and Realms.heart(own, ship.x, ship.z)) and Config.Mark.Quick or own and Config.Mark.Need or Config.Mark.Far
				out[player] = (out[player] or 0) + dt / need -- a share, so that crossing a border keeps what she already knows
				if out[player] >= 1 and n < Config.MaxHunts then
					out[player] = nil
					n += 1
					Service.begin(kind.id, ship, player)
				end
			else
				out[player] = nil
			end
		end
	end
end

local sinceTick, sinceWatch = 0, 0
local function beat(dt: number)
	sinceTick += dt
	sinceWatch += dt
	if sinceTick < Config.Tick then
		return
	end
	sinceTick = 0
	local watching = sinceWatch >= 2
	if next(live) or watching then
		look()
	end
	if watching then
		returned()
		borders()
		watch(sinceWatch)
		called()
		sinceWatch = 0
	end
	local t = now()
	for id, l in table.clone(live) do
		l.hunt:step(t)
		if live[id] then
			move(l)
		end
	end
end

---------------------------------------------------------------------- what clients ask

local ask: { [string]: (Player, ...any) -> (boolean, string?) } = {}
function ask.offer(player)
	local ok, why = Favour.offer(player)
	if ok then
		for _, l in live do
			if l.player == player then
				l.hunt:give()
			end
		end
	end
	return ok, why
end
function ask.carry(player, id, on_)
	if type(id) ~= "string" then
		return false, nil
	end
	return Favour.carry(player, id, on_ == true)
end
function ask.use(player, id)
	if type(id) ~= "string" then
		return false, nil
	end
	return Favour.use(player, id)
end
function ask.panel()
	return true, nil
end

local function onAsk(player: Player, what: any, ...)
	local fn = type(what) == "string" and ask[what]
	local b = asks[player] or { left = Config.Net.Asks, at = os.clock() }
	asks[player] = b
	b.left, b.at = math.min(Config.Net.Asks, b.left + (os.clock() - b.at) * 2), os.clock()
	if not fn or b.left < 1 then
		return
	end
	b.left -= 1
	local ok, why = fn(player, ...)
	if not ok and why then
		Favour.say(player, why)
	end
	event:FireClient(player, "favour", 0, Favour.describe(player), what == "panel")
end

---------------------------------------------------------------------- F2

local function admin(op: string, player: Player, args: any): any
	local a = type(args) == "table" and args or {}
	local mine: any
	for _, l in live do
		if l.player == player then
			mine = l
		end
	end
	if op == "favour" then
		return { ok = Favour.setTier(player, a.tier), msg = "The sea has changed its mind about you." }
	elseif op == "gifts" then
		local state = Favour.state(player)
		if not state then
			return { ok = false, msg = "Play a character first." }
		end
		for _, b in require(folder.SeaFavour).List do
			if b.whose and (not a.kind or b.whose == a.kind) then
				state.g[b.id] = true
			end
		end
		Favour.touch(player)
		return { ok = true, msg = a.kind and ("Everything " .. a.kind .. " gives is yours.") or "All that the five give is yours." }
	elseif op == "bless" then
		if not Favour.state(player) then
			return { ok = false, msg = "Play a character first." }
		end
		bless(player)
		return { ok = true, msg = "She has come for you." }
	elseif op == "boxes" then
		showing = not showing
		for _, l in live do
			l.hunt.contact = nil
			for _, p in l.model:GetChildren() do
				if p.Name == "Hitbox" then
					p:Destroy()
				end
			end
			l.hunt.ctx.shapes = shapes(l)
		end
		return { ok = true, msg = showing and "You see what her blows touch." or "The shapes are hidden again." }
	elseif op == "clear" then
		for _, l in table.clone(live) do
			l.hunt:finish("lost")
		end
		return { ok = true, msg = "The sea is empty." }
	elseif op == "call" then
		look()
		local shipId = Ships.riderAt(player)
		local ship = shipId and ships[shipId]
		if not ship then
			return { ok = false, msg = "Stand on a ship first." }
		end
		if mine then
			mine.hunt:finish("lost")
		end
		local id = Service.begin(a.kind, ship, player)
		if id and a.stage then
			live[id].hunt:force(a.stage)
		end
		return { ok = id ~= nil, msg = id and (Data.Kinds[a.kind].name .. " has noticed you.") or "No such leviathan." }
	elseif not mine then
		return { ok = false, msg = "Nothing is hunting you." }
	elseif op == "stage" then
		local order = { "hush", "mark", "shadow", "measure", "hunt", "slack", "carcass" }
		local i = table.find(order, mine.hunt.stage) or 1
		mine.hunt:force(order[math.min(#order, i + 1)])
		return { ok = true, msg = "Now: " .. mine.hunt.stage }
	elseif op == "break" then
		for _, id in mine.hunt.order do
			if mine.hunt:open(id) then
				mine.hunt:hit(id, mine.hunt.zone[id].hp + 1, "bolt")
				return { ok = true, msg = id .. " is broken." }
			end
		end
		return { ok = false, msg = "Nothing is open now." }
	end
	return { ok = false, msg = "Unknown leviathan tool." }
end

function Service.start()
	if world then
		return
	end
	world = Instance.new("Folder")
	world.Name = "Leviathans"
	world.Parent = workspace
	local meshes = ReplicatedStorage:FindFirstChild("LeviathanMeshes")
	for _, kind in meshes and meshes:GetChildren() or {} do
		Hitbox.Live[kind.Name] = kind:GetAttribute("Living") == true -- meshes with the finer skeleton move by LeviathanLiving, and strike so
	end
	for id in guards do
		showGuard(id)
	end
	local remotes = Instance.new("Folder")
	remotes.Name = "LeviathanRemotes"
	event = Instance.new("RemoteEvent")
	event.Name = "Event"
	event.Parent = remotes
	local askRemote = Instance.new("RemoteEvent")
	askRemote.Name = "Ask"
	askRemote.Parent = remotes
	askRemote.OnServerEvent:Connect(onAsk)
	remotes.Parent = ReplicatedStorage
	Ships.Sunk:Connect(function(id)
		sunk[id] = true
		task.delay(60, function()
			sunk[id] = nil -- the ship is long gone from the list by then
		end)
	end)
	Ships.OilDropped:Connect(function(x, z, _depth, seconds)
		lureAll(x, z, seconds, Config.Lure)
	end)
	Players.PlayerRemoving:Connect(function(player)
		out[player], thunder[player], asks[player] = nil, nil, nil
		for _, l in live do
			l.helpers[player] = nil
			if l.player == player then
				l.player = nil -- the mark is saved with the captain; the beast stays with the ship
			end
		end
	end)
	local hook = Instance.new("BindableFunction")
	hook.Name = "LeviathanAdmin"
	hook.OnInvoke = admin
	hook.Parent = ServerStorage
	skills()
	RunService.Heartbeat:Connect(beat)
end

return Service
]=] })
table.insert(NEW, { path = 'ServerScriptService.LeviathanServer', class = 'Script', source = [=[
--!strict
-- Purpose: starts the leviathans on the server.
-- Dependencies: ServerScriptService.LeviathanService (which waits for the sea, the ships and the favour).
-- Public: none.
require(game:GetService("ServerScriptService"):WaitForChild("LeviathanService")).start()
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.LeviathanBoot', class = 'LocalScript', source = [=[
--!strict
-- Purpose: starts the leviathans' client side.
-- Dependencies: ReplicatedStorage.Leviathans.LeviathanClient.
-- Public: none.
require(game:GetService("ReplicatedStorage"):WaitForChild("Leviathans"):WaitForChild("LeviathanClient")).start()
]=] })
table.insert(PATCHES, { path = 'ReplicatedStorage.ItemData', hunks = { { [=[

-- What a new Ringbearer starts with.]=], [=[

-- [ElysiumLeviathans] salvage, heart-bones and great ship parts (ReplicatedStorage.Leviathans.LeviathanItems)
do
	local set = script.Parent:WaitForChild("Leviathans", 5)
	local m = set and set:FindFirstChild("LeviathanItems")
	if m then
		local ok, L = pcall(require, m)
		if ok and type(L) == "table" then
			for id, def in pairs(L.Items) do Items[id] = def end
		end
	end
end -- [ElysiumLeviathans] end

-- What a new Ringbearer starts with.]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
"Menu, then Journal" } }, -- [ElysiumLore]
]=], [=[
"Menu, then Journal" } }, -- [ElysiumLore]
		{ text = "The sea's favour: boons and skills", kb = { "=U" } }, -- [ElysiumLeviathans]
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
pm = c.lore.pm } or c.lore, -- [ElysiumLore]
]=], [=[
pm = c.lore.pm } or c.lore, -- [ElysiumLore]
				sea = c.sea, -- [ElysiumLeviathans] the sea goddess's favour (SeaFavourService)
]=] }, { [=[
quests, flags, standing (QuestService)
]=], [=[
quests, flags, standing (QuestService)
				sea = type(c.sea) == "table" and c.sea or nil, -- [ElysiumLeviathans] cleaned by SeaFavour.clean on first use
]=] }, { [=[
WaitForChild("StyleService")).init({ current = current, notify = notify })
]=], [=[
WaitForChild("StyleService")).init({ current = current, notify = notify })
require(game:GetService("ServerScriptService"):WaitForChild("SeaFavourService")).init({ current = current, notify = notify }) -- [ElysiumLeviathans]
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
-- Test hook: ServerStorage.AdminDebug]=], [=[
-- [ElysiumLeviathans] call one of the five to your ship, step the hunt, set the sea's favour
handlers.Leviathan = function(player, op, args)
	local hook = ServerStorage:FindFirstChild("LeviathanAdmin")
	if not hook then return { ok = false, msg = "Leviathans are not installed." } end
	if type(op) ~= "string" then return { ok = false, msg = "Unknown leviathan tool." } end
	return hook:Invoke(op, player, args)
end -- [ElysiumLeviathans] end

-- Test hook: ServerStorage.AdminDebug]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
	end -- [ElysiumLore] end
]=], [=[
	end -- [ElysiumLore] end
	-- [ElysiumLeviathans] every leviathan in LeviathanData and every step of favour is listed here by itself
	local okSea, sea = pcall(function()
		local set = game:GetService("ReplicatedStorage"):FindFirstChild("Leviathans")
		return { data = require(set.LeviathanData), realms = require(set.LeviathanRealms), config = require(set.LeviathanConfig) }
	end)
	if okSea then
		local lt = addTab("Sea", 10)
		local ll = scroller(lt, { Size = UDim2.fromScale(1, 1) })
		for i, id in ipairs(sea.data.Order) do
			local k = sea.data.Kinds[id]
			row(ll, "Leviathan: " .. k.name, nil, string.upper(sea.realms.List[id].name) .. " · STAND ON A SHIP", {
				{ text = "Mark me", variant = "primary", width = 96, onClick = function() call("Leviathan", "call", { kind = id }) end },
				{ text = "Hunt", width = 70, onClick = function() call("Leviathan", "call", { kind = id, stage = "hunt" }) end },
				{ text = "Dead", width = 70, onClick = function() call("Leviathan", "call", { kind = id, stage = "carcass" }) end },
				{ text = "Boons", width = 76, onClick = function() call("Leviathan", "gifts", { kind = id }) end },
			}, i)
		end
		row(ll, "The hunt", nil, "NEXT STAGE, BREAK WHAT IS OPEN, OR SEND HER AWAY", {
			{ text = "Next", width = 70, onClick = function() call("Leviathan", "stage") end },
			{ text = "Break", width = 80, onClick = function() call("Leviathan", "break") end },
			{ text = "Clear", width = 80, onClick = function() call("Leviathan", "clear") end },
			{ text = "Boxes", width = 80, onClick = function() call("Leviathan", "boxes") end },
		}, 20)
		for i, t in ipairs(sea.config.Favour.Tiers) do
			row(ll, "Favour: " .. t.name, nil, "THE SEA GODDESS'S STANDING WITH THIS CHARACTER", {
				{ text = "Set", onClick = function() call("Leviathan", "favour", { tier = i }) end },
			}, 30 + i)
		end
		row(ll, "Her blessing", nil, "SHE SHOWS HERSELF ONLY FOR THIS. BEST UNDER WATER", {
			{ text = "Receive", width = 90, onClick = function() call("Leviathan", "bless") end },
		}, 39)
		row(ll, "All fifteen boons", nil, "EVERY LEAVE, TROPHY AND GIFT OF THE FIVE", {
			{ text = "Give", width = 80, onClick = function() call("Leviathan", "gifts") end },
			{ text = "Panel", width = 80, onClick = function() if _G.SeaFavourUI then _G.SeaFavourUI.toggle() end end },
		}, 40)
	end -- [ElysiumLeviathans] end
]=] } } })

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
			local last = "-- " .. RENEW .. " end\n"
			if string.find(r, last, 1, true) then -- an older block of ours goes first, or it would stand there twice
				local from = string.find(src, "-- " .. RENEW, 1, true)
				local _, to = string.find(src, last, 1, true)
				if from and to and from < to then
					while from > 1 and string.sub(src, from - 1, from - 1) ~= "\n" do from -= 1 end
					src = string.sub(src, 1, from - 1) .. string.sub(src, to + 1)
				end
			end
			local at = string.find(src, a, 1, true)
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
local backup = ServerStorage:FindFirstChild("LeviathansInstallBackup") or Instance.new("Folder")
backup.Name = "LeviathansInstallBackup"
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
local rv = ServerStorage:FindFirstChild("LeviathansInstallReport") or Instance.new("StringValue")
rv.Name = "LeviathansInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[LeviathansInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


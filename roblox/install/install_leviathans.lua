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
	Need = 40, -- seconds out there before the hush begins
	Quick = 18, -- the same for a captain she has refused, or one who is already marked
	Reach = 700, -- ships this close belong to the same hunt as onlookers and witnesses
}
C.Stage = { hush = 16, mark = 12, shadow = 45, measure = 34, slack = 28, slackAgain = 40, carcass = 480 }
C.Shelf = { Deep = 0.12, Longest = 240, Forget = 900 } -- hold the shelf until the tide turns, at most Longest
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
	Carry = { boon = 3, skill = 2, gift = 1 },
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
C.Net = { Asks = 4, Interest = 1600 }

return C
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.LeviathanData', class = 'ModuleScript', source = [=[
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
part("SilentTusk", "Silent Tusk", "Shaqum", "ram", { ram = 1.35 }, "#E7EEF0", "It goes in without a sound. Ramming +35%.")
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
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.LeviathanHunt', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: one hunt from the hush to the last cut: stages, movement, question, blows, weak zones, tiredness, carcass. The rules, no instances.
-- Dependencies: LeviathanConfig, LeviathanData; the sea, the ships and an event sink come in as `ctx`.
-- Public: Hunt.new(ctx, kindId, ship, t, seed) with :step(t), :hit(zone, amount, kind), :pull(), :give(), :cut(who), :words(who), :heart(where), :lure(x, z, seconds), :zones(), :along(at, side, up), :force(stage).
--
-- LeviathanService is a thin shell round this file, so the offline tests play whole hunts on the code the server runs.
-- Yaw is the ships': forward is (-sin yaw, -cos yaw).

local Config = require("./LeviathanConfig")
local Data = require("./LeviathanData")
local S: { [string]: number }, H, Shelf = Config.Stage :: any, Config.Hit, Config.Shelf
local sin, cos, sqrt, min, max, clamp = math.sin, math.cos, math.sqrt, math.min, math.max, math.clamp

export type Ship = { id: number, x: number, z: number, yaw: number, speed: number, noise: number }
export type Ctx = {
	height: (number, number, number) -> number, deepness: (number, number) -> number, tide: (number) -> string,
	ship: (number) -> (Ship?, string?), near: (number, number, number) -> { Ship },
	strike: (number, any) -> (), push: (number, number, number, number) -> (), hold: (number, any, number, number) -> (),
	disturb: (any) -> number?, calm: (number) -> (), emit: (string, any, ...any) -> (),
}
export type ZoneState = { def: any, hp: number, broken: boolean }
export type Hunt = any

local Hunt = {}
Hunt.__index = Hunt

local GAP = 12 -- studs between two points of the trail her body follows
local FOLLOW = { hush = false, mark = false, shadow = true, measure = true, hunt = true, slack = true }

function Hunt.new(ctx: Ctx, kindId: string, ship: Ship, t: number, seed: number): Hunt
	local kind = Data.Kinds[kindId]
	assert(kind, "no such leviathan: " .. tostring(kindId))
	local fx, fz = -sin(ship.yaw), -cos(ship.yaw)
	local gap = kind.body == "ring" and 300 or 620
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
		x = ship.x + fx * gap, z = ship.z + fz * gap, yaw = ship.yaw + math.pi, speed = 0, depth = kind.depth, wantDepth = kind.depth,
		trail = {}, zone = {} :: { [string]: ZoneState }, order = {}, broken = {} :: { [string]: number }, tired = 0, line = -10, slacks = 0,
		blow = nil :: any, nextBlow = t, last = "", asked = 0, given = false, anchor = nil :: any, decoy = nil :: any, shelf = nil :: any, waves = {},
		shares = Config.Carcass.Shares, cuts = 0, spoken = nil :: any, heartGone = nil :: string?, over = nil :: string?,
	}, Hunt)
	for _, z in kind.zones do
		self.zone[z.id] = { def = z, hp = z.hp, broken = false }
		table.insert(self.order, z.id)
	end
	local bx, bz = -sin(self.yaw), -cos(self.yaw)
	for i = 0, math.ceil(kind.length / GAP) do
		table.insert(self.trail, { self.x - bx * i * GAP, self.z - bz * i * GAP })
	end
	self:force("hush")
	return self
end

local function roll(self: Hunt): number
	self.rng = self.rng * 16807 % 2147483647
	return self.rng / 2147483647
end

local function wave(self: Hunt, record: any, seconds: number)
	record.t0, record.t1 = self.t, self.t + seconds
	local id = self.ctx.disturb(record)
	if id then
		table.insert(self.waves, { id = id, till = record.t1 })
	end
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
	local kind, ship = self.kind, self.seen
	self.stage, self.since, self.left, self.blow, self.asked = stage, self.t, S[stage] or math.huge, nil, 0
	self.wantDepth = kind.depth
	local fx, fz = -sin(ship.yaw), -cos(ship.yaw)
	if stage == "hush" then
		wave(self, { kind = "hush", x = ship.x, z = ship.z, radius = 1100, strength = 1 }, S.hush + S.mark + 8)
	elseif stage == "shadow" and kind.body == "ring" then
		self:place(ship.x + fx * 420, ship.z + fz * 420)
	elseif stage == "measure" then
		self.wantDepth, self.left = -kind.ride, kind.ask.time or S.measure
		-- she rises where the captain has to do something about her: abeam, dead ahead for the lantern, ahead for the ring
		if kind.ask.kind == "away" then
			self.anchor = { ship.x + fx * 460, ship.z + fz * 460, fx, fz }
			self:place(self.anchor[1], self.anchor[2]) -- she is still far under; only her lights are at the surface
		elseif kind.body == "ring" then
			self:place(ship.x + fx * 260, ship.z + fz * 260)
		elseif kind.ask.kind == "headon" then
			self.anchor = { ship.x - fz * 420 + fx * 120, ship.z + fx * 420 + fz * 120 }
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
	self.ctx.emit("stage", self, stage, self.left)
end

-- A ring has no way to swim after a ship: she goes down and comes up somewhere else.
function Hunt.place(self: Hunt, x: number, z: number)
	if self.ctx.deepness(x, z) >= Shelf.Deep then
		self.x, self.z = x, z
		self.depth = self.kind.depth
	end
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

local function swim(self: Hunt, tx: number, tz: number, speed: number, dt: number)
	local kind = self.kind
	if kind.body == "ring" then
		return
	end
	local want = math.atan2(-(tx - self.x), -(tz - self.z))
	local turn = (want - self.yaw + math.pi) % (2 * math.pi) - math.pi
	local gap = away(tx, tz, self.x, self.z)
	self.speed += clamp(min(speed, gap * 0.8) - self.speed, -30 * dt, 22 * dt)
	self.yaw += clamp(turn, -kind.turn * dt, kind.turn * dt)
	local nx, nz = self.x - sin(self.yaw) * self.speed * dt, self.z - cos(self.yaw) * self.speed * dt
	if self.ctx.deepness(nx, nz) < Shelf.Deep and self.ctx.deepness(nx, nz) < self.ctx.deepness(self.x, self.z) then
		self.speed = 0 -- the shelf is not hers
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
	return self:along(z.at, z.side, z.up)
end

function Hunt.open(self: Hunt, id: string): boolean
	local s = self.zone[id]
	local z = s.def
	if s.broken or (z.after and (self.broken[z.after] or 0) < (z.needs or 1)) then
		return false
	end
	return z.open == "always" or (z.open == "slack" and self.stage == "slack") or (z.open == "strike" and (self.blow ~= nil or self.stage == "slack"))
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
			self.blow, self.nextBlow = nil, self.t + 4 -- the limb she was lifting is gone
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
		if d >= a.near and d <= a.far and strength(self, a.group) > 0 then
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

local function land(self: Hunt)
	local a, x, z = self.blow.def, self.blow.x, self.blow.z
	local k = max(0.35, strength(self, a.group))
	self.blow, self.last, self.nextBlow = nil, a.id, self.t + a.rest * rage(self)
	self.ctx.emit("blow", self, a.id, x, z)
	if a.wave and a.id ~= "drink" then -- her whirlpool began with the warning
		wave(self, { kind = a.wave.kind, x = x, z = z, radius = a.wave.radius, height = a.wave.height, speed = a.wave.speed, spin = a.wave.spin }, 7)
	end
	for _, ship in self.ctx.near(x, z, a.reach) do
		local d = away(x, z, ship.x, ship.z)
		self.ctx.strike(ship.id, { amount = a.amount * k * (1 - H.Edge * d / a.reach), kind = a.kind, x = x, z = z })
		if a.push then
			local dx, dz = ship.x - x, ship.z - z
			if d < 1 then
				dx, dz, d = -sin(self.yaw), -cos(self.yaw), 1
			end
			self.ctx.push(ship.id, dx / d * a.push, a.push * 0.2, dz / d * a.push)
		end
		if a.hold then
			self.ctx.hold(ship.id, self, a.hold * k, 4)
		end
	end
end

local function fight(self: Hunt, ship: Ship, dt: number)
	if self.blow then
		if self.blow.def.kind == "ram" then
			swim(self, self.blow.x, self.blow.z, self.kind.speed * 1.7, dt)
		end
		if self.t >= self.blow.at then
			land(self)
		end
		return
	end
	-- circles the ship, always a little ahead of where it goes
	local a = self.t * 0.16
	swim(self, ship.x + cos(a) * 190 - sin(ship.yaw) * 60, ship.z + sin(a) * 190 - cos(ship.yaw) * 60, self.kind.speed, dt)
	if self.kind.body == "ring" and away(self.x, self.z, ship.x, ship.z) > 700 and self.t >= self.nextBlow then
		self:place(ship.x - sin(ship.yaw) * 380, ship.z - cos(ship.yaw) * 380)
		self.nextBlow = self.t + 7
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
	self.blow = { def = def, x = x, z = z, at = self.t + def.windup }
	if def.id == "drink" then
		wave(self, { kind = "hollow", x = x, z = z, radius = def.wave.radius, height = def.wave.height, spin = def.wave.spin }, def.windup + 5)
	end
	self.ctx.emit("windup", self, def.id, x, z, def.windup, def.tell, def.reach)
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
	self.depth += clamp(self.wantDepth - self.depth, -26 * dt, 26 * dt)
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
		local a = t * 0.12
		swim(self, prey.x + cos(a) * 110, prey.z + sin(a) * 110, max(self.kind.speed * 0.7, prey.speed * 1.15), dt)
		if self.left <= 0 then
			self:force("measure")
		end
	elseif self.stage == "measure" then
		local ax, az = ship.x + cos(ship.yaw) * 150 - sin(ship.yaw) * 40, ship.z - sin(ship.yaw) * 150 - cos(ship.yaw) * 40
		if self.anchor then
			local a = self.anchor
			if a[3] then -- harbour lights keep their distance from whoever follows them
				a[1], a[2] = a[1] + a[3] * ship.speed * dt, a[2] + a[4] * ship.speed * dt
			end
			ax, az = a[1], a[2]
		end
		swim(self, ax, az, max(self.kind.speed * 0.6, ship.speed * 1.1), dt)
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
			if self.tired >= 1 and not self.blow then
				self:force("slack")
			else
				fight(self, prey, dt)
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
-- Lotan's outline: studs behind the nose, half width there, strength. Measured on the sculpt from straight above (project file leviathans/models/lotan-from-above).
local LOTAN = {
	line = { { 0, 12, 1 }, { 90, 19, 1 }, { 190, 24, 0.97 }, { 300, 30, 0.92 }, { 440, 28, 0.86 }, { 580, 24, 0.78 }, { 740, 18, 0.7 }, { 900, 11, 0.62 }, { 1080, 3, 0.55 } },
	snout = 30, -- the first piece of her back lies this far behind her nose; without it the head swims ahead of its own dark
	shines = { first = 190, apart = 170, side = 15, radius = 26, strength = 0.2 }, -- four soft gleams along one flank, so she is a body and not a stripe
	sway = 62, wave = 0.0062, beat = 0.785, -- one bend about as long as she is, eight seconds from head to tail
	lights = 5, first = 70, apart = 130, eye = 34,
}
local Below = {}

local function woken(warn: number, at: number): number
	return math.clamp((warn - at) / LIGHTS.rise, 0, 1)
end

local function row(add, places: { Place }, warn: number, colour: string, eye: Place?, lamps: boolean?)
	for i, p in places do
		local at = LIGHTS.first + (LIGHTS.last - LIGHTS.first) * (i - 1) / math.max(#places - 1, 1)
		add(p, LIGHTS.radius * (0.85 + 0.3 * math.sin(i * 2.4)), colour, LIGHTS.strength * woken(warn, at), nil, lamps)
	end
	if eye then
		add(eye, LIGHTS.eyeRadius, colour, 0.8 * woken(warn, LIGHTS.eye))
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

-- her true outline, eight strokes from the nose to the tail and four gleams on her flank, with one slow bend running through it
function draw.Lotan(add, back, _zones, t, warn)
	if #back < 2 then
		return
	end
	local function at(far: number, side: number): Place
		return along(back, far - LOTAN.snout, side + LOTAN.sway * (0.25 + 0.75 * math.min(far / 1000, 1)) * math.sin(t * LOTAN.beat - far * LOTAN.wave))
	end
	for i = 1, #LOTAN.line - 1 do
		local a, b = LOTAN.line[i], LOTAN.line[i + 1]
		local q = at(b[1], 0)
		add(at(a[1], 0), a[2], DARK, a[3], { x = q.X, z = q.Z, radius = b[2] })
	end
	local gleam = LOTAN.shines
	for i = 0, 3 do
		add(at(gleam.first + i * gleam.apart, gleam.side), gleam.radius, PALE, gleam.strength)
	end
	local flank = {}
	for i = 0, LOTAN.lights - 1 do
		table.insert(flank, at(LOTAN.first + i * LOTAN.apart, 20))
	end
	row(add, flank, warn, "#C9D2FF", at(LOTAN.eye, 9), true)
end

-- the sea goes dark over a whole hill, its shore lights up
function draw.Kishar(add, back, _zones, _t, warn)
	hill(add, back, 5, 150, 0.8)
	if #back >= 2 then
		local shore = {}
		for i = 1, 7 do
			table.insert(shore, along(back, i * 40, 95))
		end
		row(add, shore, warn, "#BFE6DD", along(back, 6, 20))
	end
end

-- a paler patch straight below that grows; a ring of lights closes round it
function draw.Shaqum(add, back, zones, _t, warn)
	local dish = zones.dish or back[1]
	if dish then
		add(dish, 105, DARK, 0.6)
		add(dish, 50 + 30 * warn, PALE, 0.25 + 0.25 * warn)
		local ring = {}
		for i = 1, 10 do
			local a = i / 10 * 2 * math.pi
			table.insert(ring, { X = dish.X + math.cos(a) * 62, Y = dish.Y, Z = dish.Z + math.sin(a) * 62 })
		end
		row(add, ring, warn, "#9FD8E8", dish)
	end
end

-- two lamps, as if a harbour lay down there. They go out first; then the arms show where they are.
function draw.Nuru(add, back, zones, t, warn)
	for i, id in { "lantern1L", "lantern1R" } do
		if zones[id] then
			add(zones[id], 28, "#7FE6D8", (0.42 + 0.06 * math.sin(t * 0.7 + i * 2)) * math.clamp(1.2 - warn * 4, 0, 1))
		end
	end
	hill(add, back, 4, 80, 0.35 + 0.55 * warn)
	local arms = {}
	for i = 1, #back, math.max(1, math.floor(#back / 7)) do
		if #arms < 7 then
			table.insert(arms, back[i])
		end
	end
	row(add, arms, warn, "#7FE6D8", nil)
end

-- the water darkens in a ring round the ship; every second stone lights up in turn, the throat last
function draw.Labbu(add, _back, zones, _t, warn)
	local waking = warn > LIGHTS.first
	for _, p in some(zones, "stone", 1, 13, waking and 2 or 1) do
		add(p, waking and 44 or 34, DARK, 0.75)
	end
	row(add, some(zones, "stone", 2, 13, 2), warn, "#C9F2E6", zones.throat)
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
table.insert(NEW, { path = 'ReplicatedStorage.Leviathans.SeaFavour', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the sea goddess's favour as plain rules: points, steps, boons, skills, gifts and the captain's mark. No instances.
-- Dependencies: LeviathanConfig.
-- Public: new, clean(saved), tier(state) -> index, tierInfo, deed(state, name) -> points, can(state, id), carry(state, id, on) -> ok, why,
--   owed(state) -> a blessing waits, bless(state) -> what it opened,
--   get(state) -> { [stat] = mult }, peace(state, region, now, seconds), pass(state, kind, now, seconds?) -> left, left(state, region, now), giveGift; Boons, Order.
local Config = require("./LeviathanConfig")
local F = Config.Favour
local CARRY: { [string]: number }, DEED: { [string]: number } = F.Carry :: any, F.Deed :: any

export type Boon = { id: string, name: string, kind: string, tier: number, text: string, stats: { [string]: number }?, skill: string?, wait: number?, gift: string? }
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
	{ id = "reef", name = "Standing reef", kind = "gift", tier = 6, text = "Rock rises behind your ship and stays for twenty seconds.", skill = "reef", wait = 120, gift = "Kishar" },
	{ id = "thunder", name = "Borrowed thunder", kind = "gift", tier = 6, text = "Your next hit within ten seconds calls a bolt on that spot.", skill = "thunder", wait = 120, gift = "Lotan" },
	{ id = "echo", name = "No echo", kind = "gift", tier = 6, text = "For twelve seconds nothing at sea can hear your ship.", skill = "echo", wait = 120, gift = "Shaqum" },
	{ id = "harbour", name = "False harbour", kind = "gift", tier = 6, text = "A lantern on the water that beasts and lookouts take for your ship.", skill = "harbour", wait = 120, gift = "Nuru" },
	{ id = "ring", name = "The ring closes", kind = "gift", tier = 6, text = "A small whirlpool that drags at everything in it but you.", skill = "ring", wait = 120, gift = "Labbu" },
} :: { Boon }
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
		elseif not b.gift and b.tier > was and b.tier <= state.b then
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

function Favour.giveGift(state: State, id: string)
	state.g[id] = true
end

function Favour.get(state: State): { [string]: number }
	local out: { [string]: number } = {}
	for _, id in state.on do
		for stat, k in Favour.Boons[id].stats or {} do
			out[stat] = (out[stat] or 1) * k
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
		if Favour.Boons[id] and Favour.Boons[id].gift then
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
-- Dependencies: ElysiumUI, ElysiumTheme, Sea, SeaRender (optional: paints what is below); LeviathanBelow, SeaFavour (texts) and LeviathanData beside this module; ReplicatedStorage.LeviathanRemotes.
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
local Below = require((script.Parent :: any):WaitForChild("LeviathanBelow")) :: any

local CFG = {
	Key = "U", -- printed letter, like the other menus
	Rings = 6, -- places on the water shown at once
	Cold = Color3.fromHex("#A9D6DE"), -- her light is cold and pale, never gold
	Fade = 0.6,
	Shadow = { Seen = 900, Deep = 34, Size = Vector3.new(46, 14, 250), Speed = 16, Clear = 0.35 }, -- her shape circling a place she holds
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
	escaped = "The tide turns, and she with it. She remembers that you ran.",
	taken = "The sea has your ship.",
	slain = "The water closes over her.",
}

local Client = {}
local ask: RemoteEvent
local line: TextLabel, under: TextLabel, offer: TextButton
local lineTill = 0
type Ring = { part: BasePart, x: number, z: number, till: number, born: number }
local rings: { Ring } = {}
local spare: { BasePart } = {}
local beat: RBXScriptConnection? = nil

---------------------------------------------------------------------- places on the water

local function follow()
	local t = workspace:GetServerTimeNow()
	for i = #rings, 1, -1 do
		local r = rings[i]
		if t >= r.till then
			r.part.Parent = nil
			table.insert(spare, r.part)
			table.remove(rings, i)
		else
			local k = math.clamp((t - r.born) / CFG.Fade, 0, 1)
			r.part.Transparency = 1 - 0.38 * k
			r.part.CFrame = CFrame.new(r.x, Sea.height(r.x, r.z, t) + 0.6, r.z) * CFrame.Angles(0, 0, math.rad(90))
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
	local p = table.remove(spare) or Instance.new("Part")
	p.Name, p.Shape, p.Material, p.Color = "SeaMark", Enum.PartType.Cylinder, Enum.Material.Neon, CFG.Cold
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.Transparency = Vector3.new(0.6, radius * 2, radius * 2), 1
	p.Parent = workspace
	local t = workspace:GetServerTimeNow()
	table.insert(rings, { part = p, x = x, z = z, born = t, till = t + seconds })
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
function on.stage(_id, stage, kind, _ship, left, text)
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
function on.windup(id, _what, x, z, seconds, text, reach)
	local t = workspace:GetServerTimeNow()
	coming[id] = { from = t, till = t + seconds }
	ring(x, z, reach, seconds)
	say(text, nil, seconds)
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
	coming[id] = nil
	offer.Visible = false
	if ENDS[how] then
		say(ENDS[how], nil, 7)
	end
end
-- Her blessing. Until her body is built the sea goes dark and cold round the swimmer and the words carry it.
function on.blessing(_id, seconds, names)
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
	for i, b in Favour.List do
		local row = UI.new("Frame", { Size = UDim2.new(1, -8, 0, 78), BackgroundTransparency = 1, LayoutOrder = i, Parent = list })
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

function Service.get(player: Player): { [string]: number }
	local state = Service.state(player)
	local got = state and Favour.get(state) or {}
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
	cleaned[player], ready[player], Service.blessing[player] = nil, nil, nil
end)

return Service
]=] })
table.insert(NEW, { path = 'ServerScriptService.LeviathanService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: leviathans in the world: finds captains who sailed too far out, runs each hunt on one clock, moves the hit parts, pays out carcass and favour.
-- Dependencies: ReplicatedStorage.Leviathans (LeviathanHunt, Data, Config, Items), Sea, SeaService, ShipService, SeaFavourService; optional ReputationService; hook GiveItem.
-- Public: start(), hit(id, zone, amount, kind, shipId?, player?) -> taken, pull(id) -> 0..1, begin(kindId, ship, player?) -> id?, near, lure, guard(kindId, x?, z?, radius?),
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
local Hunt = require(folder:WaitForChild("LeviathanHunt")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local SeaService = require(ServerScriptService:WaitForChild("SeaService")) :: any
local Ships = require(ServerScriptService:WaitForChild("ShipService")) :: any
local Favour = require(ServerScriptService:WaitForChild("SeaFavourService")) :: any

local EVERYWHERE = 1e6 -- radius that takes in the whole sea
local SEGMENT = 60 -- studs of back per stand-in part
local BOLT = 420 -- borrowed thunder

local Service = {}
local ended, slain, staged = Instance.new("BindableEvent"), Instance.new("BindableEvent"), Instance.new("BindableEvent")
Service.Ended, Service.Slain, Service.Stage = ended.Event, slain.Event, staged.Event

type Live = { id: number, hunt: any, player: Player?, model: Folder, parts: { [string]: BasePart }, back: { BasePart }, helpers: { [Player]: boolean }, prompts: { ProximityPrompt }, climb: boolean }
local live: { [number]: Live } = {}
local nextId = 0
local ships: { [number]: any } = {}
local sunk: { [number]: boolean } = {}
local out: { [Player]: number } = {} -- seconds a captain has been in her open ocean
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
	for _, z in kind.zones do
		l.parts[z.id] = part(l, z.id, Vector3.new(z.size[1], z.size[2], z.size[3]), z.id, PALE)
	end
	if kind.girth > 0 then
		for i = 1, math.floor(kind.length / SEGMENT) do
			table.insert(l.back, part(l, "Back" .. i, Vector3.new(kind.girth, 40, SEGMENT + 6), "hide", HIDE))
		end
	end
end

local function move(l: Live)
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
		local x, y, z, yaw = l.hunt:along((i - 0.5) * SEGMENT, 0, -10)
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
	elseif how == "escaped" then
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
} :: any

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
function on.windup(l, id, x, z, seconds, text, reach)
	tell(l, "windup", id, x, z, seconds, text, reach)
end
function on.blow(l, id, x, z)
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
	local l: any = { id = id, player = player, model = model, parts = {}, back = {}, helpers = {}, prompts = {}, climb = false }
	local c = table.clone(ctx)
	c.emit = function(name: string, hunt: any, ...)
		l.hunt = hunt
		local fn = on[name]
		if fn then
			fn(l, ...)
		end
	end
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

-- A light or a sound that draws the hunting beasts within reach (default 700 studs).
function Service.lure(x: number, z: number, seconds: number, reach: number?)
	lureAll(x, z, seconds, reach or 700)
end

-- The place a leviathan holds, once per site: her shadow circles there while she hunts nobody. Without a place she leaves it.
function Service.guard(kindId: string, x: number?, z: number?, radius: number?)
	for _, id in Data.Order do -- small letters are welcome: the divers name them so
		if string.lower(id) == string.lower(kindId) then
			guards[id] = (x and z) and Vector3.new(x, radius or 160, z) or nil :: any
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
			local region = Sea.region(ship.x, ship.z)
			local kind = Data.ofRegion(region)
			local state = kind and Favour.state(player)
			if state and Sea.deepness(ship.x, ship.z) >= Config.Mark.Deep and (state.s[region] or 0) < os.time() then
				out[player] = (out[player] or 0) + dt
				local need = (state.m == region or state.p < 0) and Config.Mark.Quick or Config.Mark.Need
				if out[player] >= need and n < Config.MaxHunts then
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
		for _, id in Data.Order do
			state.g[Data.Kinds[id].gift] = true
		end
		return { ok = true, msg = "All five gifts are yours." }
	elseif op == "bless" then
		if not Favour.state(player) then
			return { ok = false, msg = "Play a character first." }
		end
		bless(player)
		return { ok = true, msg = "She has come for you." }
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
		lureAll(x, z, seconds, 700)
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
		return { data = require(set.LeviathanData), config = require(set.LeviathanConfig) }
	end)
	if okSea then
		local lt = addTab("Sea", 10)
		local ll = scroller(lt, { Size = UDim2.fromScale(1, 1) })
		for i, id in ipairs(sea.data.Order) do
			local k = sea.data.Kinds[id]
			row(ll, "Leviathan: " .. k.name, nil, string.upper(k.title) .. " · STAND ON A SHIP", {
				{ text = "Mark me", variant = "primary", width = 96, onClick = function() call("Leviathan", "call", { kind = id }) end },
				{ text = "Hunt", width = 70, onClick = function() call("Leviathan", "call", { kind = id, stage = "hunt" }) end },
				{ text = "Dead", width = 70, onClick = function() call("Leviathan", "call", { kind = id, stage = "carcass" }) end },
			}, i)
		end
		row(ll, "The hunt", nil, "NEXT STAGE, BREAK WHAT IS OPEN, OR SEND HER AWAY", {
			{ text = "Next", width = 70, onClick = function() call("Leviathan", "stage") end },
			{ text = "Break", width = 80, onClick = function() call("Leviathan", "break") end },
			{ text = "Clear", width = 80, onClick = function() call("Leviathan", "clear") end },
		}, 20)
		for i, t in ipairs(sea.config.Favour.Tiers) do
			row(ll, "Favour: " .. t.name, nil, "THE SEA GODDESS'S STANDING WITH THIS CHARACTER", {
				{ text = "Set", onClick = function() call("Leviathan", "favour", { tier = i }) end },
			}, 30 + i)
		end
		row(ll, "Her blessing", nil, "SHE SHOWS HERSELF ONLY FOR THIS. BEST UNDER WATER", {
			{ text = "Receive", width = 90, onClick = function() call("Leviathan", "bless") end },
		}, 39)
		row(ll, "The five gifts", nil, "AS IF EVERY HEART-BONE WENT BACK TO THE SEA", {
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


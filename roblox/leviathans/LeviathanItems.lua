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

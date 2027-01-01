-- Elysium: installer of the twelve carved weapons (items, recipes, F2 menu, fighting data, models for hand and pictures) and the camp set.
-- Built by roblox/models/items/build_install.py: do not edit. Runs in Edit mode, uploads nothing, can be run again.
-- First bring in twelve-weapons.glb and camp-set.glb through the Import window; both stand in the workspace or in ServerStorage then. Goes AFTER install_weapon_styles.lua.
--   MODE "check"    changes nothing: says whether every place fits and every piece is there
--   MODE "install"  only if all fits; keeps what it replaces in ServerStorage.CarvedWeaponsBackup
--   MODE "undo"     takes exactly these changes out again
local MODE = "check"

local PATCHES = {}
table.insert(PATCHES, { path = "ReplicatedStorage.Craft.CraftConfig", hunks = {
{ [=[
Battleaxe = { name = "Battleaxe", station = "Anvil"]=], [=[
Battleaxe = { name = "Dane Axe", station = "Anvil"]=] },
{ [=[
		Arrowheads = { name = "Arrowheads", station = "Anvil", bars = 1, comps = {}, lvl = 1, hits = 3, kind = "material", out = 15, stack = 100,
]=], [=[
		-- The carved weapons: each exists in the one metal it is modelled in. own: its name stands without a metal. (All numbers proposed.)
		Rapier = { name = "Rapier", station = "Anvil", bars = 1, comps = { WoodenHandle = 1, LeatherStrap = 1 }, lvl = 6, hits = 8, kind = "weapon", weapon = "Rapier",
			metals = { "Steel" }, base = { Damage = 11, Weight = 3 } },
		Sabre = { name = "Cavalry Sabre", station = "Anvil", bars = 2, comps = { WoodenHandle = 1, LeatherStrap = 1 }, lvl = 5, hits = 7, kind = "weapon", weapon = "Sabre",
			metals = { "Steel" }, base = { Damage = 13, Weight = 4 } },
		Longsword = { name = "Longsword", station = "Anvil", bars = 3, comps = { WoodenHandle = 1, LeatherStrap = 1 }, lvl = 6, hits = 8, kind = "weapon", weapon = "Longsword",
			metals = { "Steel" }, base = { Damage = 16, Weight = 6 } },
		Katana = { name = "Katana", station = "Anvil", bars = 2, comps = { WoodenHandle = 1, ClothWrap = 2 }, lvl = 8, hits = 10, kind = "weapon", weapon = "Katana",
			metals = { "Steel" }, base = { Damage = 14, Weight = 4 } },
		Greatsword = { name = "Greatsword", station = "Anvil", bars = 4, comps = { WoodenHandle = 1, LeatherStrap = 2 }, lvl = 8, hits = 9, kind = "weapon", weapon = "Greatsword",
			metals = { "Steel" }, base = { Damage = 20, Weight = 11 } },
		Waraxe = { name = "Battleaxe", station = "Anvil", bars = 3, comps = { WoodenShaft = 1, LeatherStrap = 1 }, lvl = 7, hits = 8, kind = "weapon", weapon = "Battleaxe",
			metals = { "Steel" }, base = { Damage = 20, Weight = 12 } },
		Ribcleaver = { name = "Ribcleaver", station = "Anvil", bars = 4, comps = { WoodenHandle = 1, LeatherStrap = 2 }, lvl = 20, hits = 9, kind = "weapon", weapon = "Ribcleaver",
			metals = { "Iron" }, base = { Damage = 22, Weight = 12 }, own = true, note = "A spine of old bone, held together by iron straps and patience." },
		Bellbreaker = { name = "Bellbreaker", station = "Anvil", bars = 5, comps = { WoodenShaft = 1, LeatherStrap = 2 }, lvl = 22, hits = 9, kind = "weapon", weapon = "Bellbreaker",
			metals = { "Iron" }, base = { Damage = 24, Weight = 15 }, own = true, note = "It still rings when it lands." },
		GraveScythe = { name = "Grave Scythe", station = "Anvil", bars = 3, comps = { WoodenShaft = 1, LeatherStrap = 1 }, lvl = 24, hits = 9, kind = "weapon", weapon = "GraveScythe",
			metals = { "Iron" }, base = { Damage = 18, Weight = 9 }, own = true, note = "A mower's blade, set for other work." },
		Gatekey = { name = "Gatekey", station = "Anvil", bars = 3, comps = { WoodenShaft = 1, LeatherStrap = 1 }, lvl = 18, hits = 9, kind = "weapon", weapon = "Gatekey",
			metals = { "Steel" }, base = { Damage = 15, Weight = 8 }, own = true, note = "A warden's spear. The bit has worn to fit one lock." },
		Drakespine = { name = "Drakespine", station = "Anvil", bars = 3, comps = { WoodenHandle = 1, LeatherStrap = 2 }, lvl = 20, hits = 10, kind = "weapon", weapon = "Drakespine",
			metals = { "Steel" }, base = { Damage = 19, Weight = 7 }, own = true, note = "Graded scales run down to the point." },
		Doubletide = { name = "Doubletide", station = "Anvil", bars = 4, comps = { WoodenHandle = 1, ClothWrap = 2 }, lvl = 22, hits = 11, kind = "weapon", weapon = "Doubletide",
			metals = { "Steel" }, base = { Damage = 16, Weight = 7 }, own = true, note = "Two blades, one wave, each end breaking the other way." },
		Arrowheads = { name = "Arrowheads", station = "Anvil", bars = 1, comps = {}, lvl = 1, hits = 3, kind = "material", out = 15, stack = 100,
]=] },
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Craft.CraftData", hunks = {
{ [=[
local name = gradeName .. M.name .. " " .. T.name ..]=], [=[
local name = gradeName .. (if T.own then "" else M.name .. " ") .. T.name ..]=] },
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Craft.Recipes", hunks = {
{ [=[
Spear = "Weapons", Battleaxe = "Weapons",
]=], [=[
Spear = "Weapons", Battleaxe = "Weapons",
	Rapier = "Weapons", Sabre = "Weapons", Longsword = "Weapons", Katana = "Weapons", Greatsword = "Weapons", Waraxe = "Weapons", Bellbreaker = "Weapons", Ribcleaver = "Weapons", Drakespine = "Weapons", GraveScythe = "Weapons", Doubletide = "Weapons", Gatekey = "Weapons",
]=] },
} })
table.insert(PATCHES, { path = "StarterPlayer.StarterPlayerScripts.ForgeClient", hunks = {
{ [=[
{ "Dagger", "Sword", "Mace", "Spear", "Battleaxe" } }]=], [=[
{ "Dagger", "Sword", "Mace", "Spear", "Battleaxe", "Rapier", "Sabre", "Longsword", "Katana", "Greatsword", "Waraxe" } },
		{ "Masterworks", { "Gatekey", "Ribcleaver", "Drakespine", "Bellbreaker", "Doubletide", "GraveScythe" } }]=] },
{ [=[
(C.Materials[matId].name .. " " .. T.name ..]=], [=[
((if T.own then "" else C.Materials[matId].name .. " ") .. T.name ..]=] },
{ [=[
(C.Materials[e.matId].name .. " " .. e.T.name)]=], [=[
((if e.T.own then "" else C.Materials[e.matId].name .. " ") .. e.T.name)]=] },
} })
table.insert(PATCHES, { path = "ReplicatedStorage.ItemModels", hunks = {
{ [=[
Spear = "Spear", Battleaxe = "Greataxe", Arrowheads = "Arrowheads", Helm = "PaladinHelm", Cuirass = "PaladinTorso",
]=], [=[
Spear = "Spear", Battleaxe = "Greataxe", Arrowheads = "Arrowheads", Helm = "PaladinHelm", Cuirass = "PaladinTorso",
		Rapier = "Rapier", Sabre = "Sabre", Longsword = "Longsword", Katana = "Katana", Greatsword = "Greatsword", Waraxe = "Battleaxe", Bellbreaker = "Bellbreaker", Ribcleaver = "Ribcleaver", Drakespine = "Drakespine", GraveScythe = "GraveScythe", Doubletide = "Doubletide", Gatekey = "Gatekey",
]=] },
} })
table.insert(PATCHES, { path = "ReplicatedStorage.ItemModelData", hunks = {
{ [=[
	Rapier = { meshes = { "Rapier", "Rapier_Tint" }, triangles = 518 },
]=], [=[
	Rapier = { meshes = { "Rapier" }, triangles = 4139 },
]=] },
{ [=[
	Sabre = { meshes = { "Sabre", "Sabre_Tint" }, triangles = 316 },
]=], [=[
	Sabre = { meshes = { "Sabre" }, triangles = 2859 },
]=] },
{ [=[
	Longsword = { meshes = { "Longsword", "Longsword_Tint" }, triangles = 270 },
]=], [=[
	Longsword = { meshes = { "Longsword" }, triangles = 2539 },
]=] },
{ [=[
	Katana = { meshes = { "Katana", "Katana_Tint" }, triangles = 252 },
]=], [=[
	Katana = { meshes = { "Katana" }, triangles = 2640 },
]=] },
{ [=[
	Greatsword = { meshes = { "Greatsword", "Greatsword_Tint" }, triangles = 478 },
]=], [=[
	Greatsword = { meshes = { "Greatsword" }, triangles = 5169 },
]=] },
{ [=[
	Bar = { meshes = { "Bar_Tint" }, triangles = 14 },
]=], [=[
	Bar = { meshes = { "Bar_Tint" }, triangles = 14 },
	Bellbreaker = { meshes = { "Bellbreaker" }, triangles = 4580 },
	Ribcleaver = { meshes = { "Ribcleaver" }, triangles = 4238 },
	Drakespine = { meshes = { "Drakespine" }, triangles = 3618 },
	GraveScythe = { meshes = { "GraveScythe" }, triangles = 4006 },
	Doubletide = { meshes = { "Doubletide" }, triangles = 3177 },
	Gatekey = { meshes = { "Gatekey" }, triangles = 3474 },
	Battleaxe = { meshes = { "Battleaxe" }, triangles = 3600 },
]=] },
} })
table.insert(PATCHES, { path = "ReplicatedStorage.WeaponData", hunks = {
{ [=[
Class = "greataxe", Carry = "greatsword", Moveset = "Berserker", Model = "Greataxe",]=], [=[
Class = "greataxe", Carry = "greatsword", Moveset = "Berserker", Model = "Battleaxe",]=] },
{ [=[
"Twinsun", "Moonglaive" },]=], [=[
"Twinsun", "Moonglaive", "Bellbreaker", "Ribcleaver", "Drakespine", "GraveScythe", "Doubletide", "Gatekey" },]=] },
{ [=[
	-- Bare hands. Only characters proficient in the fist style can holster
]=], [=[
	-- The dark ones. They fight with the blows of the nearest weapon (Moveset; HitboxData gives them its rhythm) until they have their own. (Numbers: those of that weapon.)
	Bellbreaker = { Name = "Bellbreaker", Class = "greathammer", Carry = "greatsword", Moveset = "Berserker", Model = "Bellbreaker",
		TwoHanded = true, LeftHand = { -1.4, -0.6 },
		Reach = 5.6, Butt = 1.8, StrikeFrom = 0.55, EdgeMode = "blunt", Edge = X, GripRoll = 90, WalkSpeed = 12, ParryBonus = -2,
		Damage = 14, Poise = 28, HeavyDamage = 30, HeavyPoise = 70, HeavyCost = 20, FinisherPoise = 38, Stun = 0.75, Tag = { STR = 100 } },
	Ribcleaver = { Name = "Ribcleaver", Class = "greatsword", Carry = "greatsword", Moveset = "Greatsword", Model = "Ribcleaver",
		TwoHanded = true, LeftHand = { -1.15, -0.45 },
		Reach = 5.6, Butt = 1.35, EdgeMode = "single", Edge = X, GripRoll = 90, WalkSpeed = 12.5, ParryBonus = -2,
		Damage = 14, Poise = 26, HeavyDamage = 30, HeavyPoise = 68, HeavyCost = 20, FinisherPoise = 36, Stun = 0.75, Tag = { STR = 100 } },
	Drakespine = { Name = "Drakespine", Class = "greatsword", Carry = "greatsword", Moveset = "Longsword", Model = "Drakespine",
		TwoHanded = true, LeftHand = { -1.2, -0.5 },
		Reach = 5, Butt = 1.65, EdgeMode = "single", Edge = X, GripRoll = 90, WalkSpeed = 15, ParryBonus = 0,
		Damage = 10, Poise = 15, HeavyDamage = 22, HeavyPoise = 48, HeavyCost = 17, FinisherPoise = 24, Stun = 0.65, Tag = { STR = 50, DEX = 50 } },
	GraveScythe = { Name = "Grave Scythe", Class = "spear", Carry = "spear", Moveset = "Moonglaive", Model = "GraveScythe",
		TwoHanded = true, LeftHand = { 0.7, 1.7 },
		Reach = 4.9, Butt = 2.55, StrikeFrom = 0.6, EdgeMode = "single", Edge = X, GripRoll = 90, WalkSpeed = 15, ParryBonus = 0,
		Damage = 11, Poise = 16, HeavyDamage = 24, HeavyPoise = 50, HeavyCost = 18, FinisherPoise = 26, Stun = 0.65, Tag = { STR = 40, DEX = 60 } },
	Doubletide = { Name = "Doubletide", Class = "staff", Carry = "staff", Moveset = "Bo", Model = "Doubletide",
		TwoHanded = true, LeftHand = { 0.5, 0.8 },
		Reach = 4.4, Butt = 4.4, StrikeFrom = 0.3, EdgeMode = "double", Edge = X, GripRoll = 90, WalkSpeed = 16, ParryBonus = 1,
		Damage = 8, Poise = 11, HeavyDamage = 18, HeavyPoise = 36, HeavyCost = 15, FinisherPoise = 20, Stun = 0.65, Tag = { DEX = 100 } },
	Gatekey = { Name = "Gatekey", Class = "spear", Carry = "spear", Moveset = "Qiang", Model = "Gatekey",
		TwoHanded = true, LeftHand = { 0.6, 2.6 },
		Reach = 5.8, Butt = 3.2, StrikeFrom = 0.3, EdgeMode = "point", Edge = X, GripRoll = 90, WalkSpeed = 16, ParryBonus = 0,
		Damage = 8, Poise = 10, HeavyDamage = 18, HeavyPoise = 35, HeavyCost = 15, FinisherPoise = 20, Stun = 0.65, Tag = { DEX = 100 } },

	-- Bare hands. Only characters proficient in the fist style can holster
]=] },
} })
table.insert(PATCHES, { path = "ReplicatedStorage.HitboxData", hunks = {
{ [=[
local HEADS: { [string]: number } = { Mace = 0.35, Fists = 0 }
]=], [=[
local HEADS: { [string]: number } = { Mace = 0.35, Fists = 0 }
-- Weapons that still fight with another one's blows: its chain and its contact frames, their own width.
local LIKE: { [string]: { as: string, radius: number } } = {
	Bellbreaker = { as = "Battleaxe", radius = 0.45 },
	Ribcleaver = { as = "Greatsword", radius = 0.3 },
	Drakespine = { as = "Longsword", radius = 0.15 },
	GraveScythe = { as = "Moonglaive", radius = 0.35 },
	Doubletide = { as = "Bo", radius = 0.2 },
	Gatekey = { as = "Qiang", radius = 0.2 },
}
for id, like in LIKE do
	local own = HitboxData.Weapons[like.as]
	HEADS[id] = like.radius
	HitboxData.Strings[id] = HitboxData.Strings[like.as]
	if own then HitboxData.Weapons[id] = { radius = like.radius, light = own.light, heavy = own.heavy, crit = own.crit } end
end
]=] },
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Kinematics", hunks = {
{ [=[
K.GUARD = { Sword = 0.27, Sabre = 0.24, Rapier = 0.14,]=], [=[
K.GUARD = { Sword = 0.27, Sabre = 0.5, Rapier = 0.5,]=] },
} })
table.insert(PATCHES, { path = "ReplicatedStorage.LimbData", hunks = {
{ [=[
mace = "blunt", staff]=], [=[
mace = "blunt", greathammer = "blunt", staff]=] },
} })
table.insert(PATCHES, { path = "ReplicatedStorage.GrassReactions", hunks = {
{ [=[
greataxe = 1.3, spear]=], [=[
greataxe = 1.3, greathammer = 1.3, spear]=] },
} })
table.insert(PATCHES, { path = "ReplicatedStorage.AnimConfig", hunks = {
{ [=[
greataxe = { 0.9, 1.4 }, staff]=], [=[
greataxe = { 0.9, 1.4 }, greathammer = { 0.9, 1.5 }, staff]=] },
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Skills.SkillConfig", hunks = {
{ [=[
Greatsword = "Heavy", Greataxe = "Heavy", Battleaxe = "Heavy", Twinsun = "Heavy",
]=], [=[
Greatsword = "Heavy", Greataxe = "Heavy", Battleaxe = "Heavy", Twinsun = "Heavy",
		Bellbreaker = "Heavy", Ribcleaver = "Heavy", Drakespine = "Medium", GraveScythe = "Medium", Doubletide = "Medium", Gatekey = "Medium", -- (proposed)
]=] },
{ [=[
Twinsun = { STR = 70, MAG = 30 }, Moonglaive = { DEX = 60, MAG = 40 }, -- iconic placeholders (proposed)
]=], [=[
Twinsun = { STR = 70, MAG = 30 }, Moonglaive = { DEX = 60, MAG = 40 }, -- iconic placeholders (proposed)
		Bellbreaker = { STR = 100 }, Ribcleaver = { STR = 100 }, Drakespine = { STR = 50, DEX = 50 }, GraveScythe = { STR = 40, DEX = 60 },
		Doubletide = { DEX = 100 }, Gatekey = { DEX = 100 }, -- (proposed)
]=] },
} })
-- where the middle of each piece lies from its own origin, and its size, in studs
local WEAPONS = {
	Bellbreaker = { at = Vector3.new(0.2117, 1.9217, -0.2974), size = Vector3.new(1.8612, 7.4429, 0.9538) },
	Ribcleaver = { at = Vector3.new(-0.0152, 2.1610, -0.0047), size = Vector3.new(1.4707, 7.0563, 0.4012) },
	Drakespine = { at = Vector3.new(-0.0758, 1.6860, -0.0045), size = Vector3.new(1.2112, 6.7589, 0.2517) },
	GraveScythe = { at = Vector3.new(0.9098, 1.1649, 0.0001), size = Vector3.new(3.4202, 7.5097, 0.5481) },
	Doubletide = { at = Vector3.new(0.0004, -0.0016, 0.0038), size = Vector3.new(1.0546, 8.7791, 0.3215) },
	Gatekey = { at = Vector3.new(0.1342, 1.2882, 0.0057), size = Vector3.new(0.8775, 9.0619, 0.2757) },
	Battleaxe = { at = Vector3.new(0.1597, 0.6726, 0.0006), size = Vector3.new(1.9034, 5.6256, 0.3145) },
	Rapier = { at = Vector3.new(-0.2705, 1.5850, 0.0005), size = Vector3.new(1.6787, 4.9299, 0.9912) },
	Sabre = { at = Vector3.new(-0.0369, 1.3944, 0.0003), size = Vector3.new(1.1956, 4.1514, 0.2470) },
	Katana = { at = Vector3.new(-0.0707, 1.4581, -0.0008), size = Vector3.new(0.7099, 4.4439, 0.5254) },
	Longsword = { at = Vector3.new(-0.0005, 1.4756, -0.0001), size = Vector3.new(1.9252, 5.7888, 0.2521) },
	Greatsword = { at = Vector3.new(0.0007, 1.7508, -0.0007), size = Vector3.new(2.1835, 6.7785, 0.9328) },
}
local CAMP = {
	Campfire = { at = Vector3.new(0.0719, 0.2926, 0.0377), size = Vector3.new(3.5577, 0.7765, 3.5864) },
	PotRack = { at = Vector3.new(-0.3657, 2.6758, 0.1441), size = Vector3.new(3.5173, 5.6549, 3.7610) },
	Spit = { at = Vector3.new(0.1525, 1.3649, 0.0121), size = Vector3.new(5.0207, 3.0519, 0.7923) },
	Stew = { at = Vector3.new(0.0005, 0.0283, -0.0016), size = Vector3.new(1.5982, 0.1657, 1.5976) },
	Bowl = { at = Vector3.new(-0.0024, -0.0591, 0.0011), size = Vector3.new(0.8521, 0.4473, 0.8537) },
	Ladle = { at = Vector3.new(0.0074, 0.6961, -0.0013), size = Vector3.new(0.4102, 1.7156, 0.4023) },
	TrophyPost = { at = Vector3.new(0.9531, 2.2581, -0.0337), size = Vector3.new(3.2550, 4.8714, 0.9758) },
	Pelt = { at = Vector3.new(1.3275, 2.9476, 0.2143), size = Vector3.new(2.0102, 3.5024, 0.5620) },
	Heart = { at = Vector3.new(1.4365, 3.5080, 0.1304), size = Vector3.new(1.2172, 2.4076, 0.8722) },
	Banner = { at = Vector3.new(-0.0079, 4.5479, 0.0100), size = Vector3.new(2.6843, 9.4145, 0.8899) },
	BannerCloth = { at = Vector3.new(-0.0017, 6.1087, 0.2595), size = Vector3.new(2.2977, 4.6593, 0.6327) },
}
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local BACKUP = "CarvedWeaponsBackup"
local HALF = CFrame.Angles(0, math.pi, 0) -- the Import window turns a glb half round: its x and z come negated
local report, wrong = {}, 0
local function log(line) table.insert(report, line) print("[Carved] " .. line) end
local function bad(line) wrong += 1 log(line) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local function times(src, piece)
	local at = string.find(src, piece, 1, true)
	if not at then return 0 end
	return string.find(src, piece, at + 1, true) and 2 or 1, at
end
local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end
local function count(t) local n = 0 for _ in pairs(t) do n += 1 end return n end

assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
assert(not RunService:IsRunning(), "Stop the play test first: this changes the place itself")
local back = MODE == "undo"

-- 1. the places in the scripts
local planned, there, todo = {}, 0, 0
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	if not (s and s:IsA("LuaSourceContainer")) then
		bad("MISSING script " .. p.path)
		continue
	end
	local src, done = string.gsub(s.Source, "\r\n", "\n"), 0
	for i = 1, #p.hunks do
		local h = p.hunks[back and #p.hunks + 1 - i or i]
		local old, new = h[1], h[2]
		local has, at = times(src, new)
		if has == 1 then -- (asked first: an added line keeps the old one inside it)
			if back then
				src = string.sub(src, 1, at - 1) .. old .. string.sub(src, at + #new)
				done += 1
			else
				there += 1
			end
			continue
		end
		local n, from = times(src, old)
		if n == 1 and has == 0 then
			if back then
				there += 1
			else
				src = string.sub(src, 1, from - 1) .. new .. string.sub(src, from + #old)
				done += 1
			end
		else
			bad(("DOES NOT FIT: %s, place %d (old %d, new %d): %s"):format(p.path, i, n, has, string.sub(old, 1, 140)))
		end
	end
	todo += done
	if done > 0 then table.insert(planned, { script = s, source = src, path = p.path, places = done }) end
end

-- 2. the pieces: a set as it came out of the Import window (one thing in the workspace or ServerStorage that holds them all), or already filed
local meshes = ReplicatedStorage:FindFirstChild("ItemMeshes")
local weapons = ReplicatedStorage:FindFirstChild("Weapons")
if not (meshes and weapons) then bad("MISSING ReplicatedStorage.ItemMeshes or ReplicatedStorage.Weapons") end
local function pieces(from, want)
	local got = {}
	for _, d in ipairs(from:GetDescendants()) do
		if d:IsA("MeshPart") and want[d.Name] and not got[d.Name] then got[d.Name] = d end
	end
	return got
end
local function imported(want, what)
	local best, most = nil, 0
	local places = workspace:GetChildren()
	for _, child in ipairs(ServerStorage:GetChildren()) do -- (brought in on an earlier turn and parked here)
		if child.Name ~= "CampSet" and child.Name ~= BACKUP then table.insert(places, child) end
	end
	local kept = ServerStorage:FindFirstChild(BACKUP)
	kept = kept and kept:FindFirstChild("Carved") -- (taken out with "undo" before)
	if kept then table.insert(places, kept) end
	for _, child in ipairs(places) do
		if child:IsA("Model") or child:IsA("Folder") then
			local n = count(pieces(child, want))
			if n > most then best, most = child, n end
		end
	end
	if most < count(want) then
		if most * 2 >= count(want) then
			local got = pieces(best, want)
			for name in pairs(want) do if not got[name] then log(("%s: no %s in %s"):format(what, name, best:GetFullName())) end end
		end
		return nil
	end
	return best, pieces(best, want)
end
-- a piece carries its pictures and has the proportions it was carved with (a wrong axis shows here)
local function inspect(part, m, what)
	local look = part:FindFirstChildOfClass("SurfaceAppearance")
	if not look then
		bad(what .. ": no SurfaceAppearance (pictures not brought in?)")
	elseif look.ColorMap == "" or look.NormalMap == "" then
		bad(what .. ": a picture is missing in its SurfaceAppearance")
	end
	local s = part.Size
	local k = m.size.Y / s.Y
	if math.abs(s.X * k - m.size.X) > 0.03 * m.size.Y or math.abs(s.Z * k - m.size.Z) > 0.03 * m.size.Y then
		bad(("%s: other proportions than carved (%.2f %.2f %.2f)"):format(what, s.X, s.Y, s.Z))
	end
end
local camp = ServerStorage:FindFirstChild("CampSet")
local filed = { weapons = true, camp = true }
for name in pairs(WEAPONS) do
	local part = meshes and meshes:FindFirstChild(name)
	if not (part and part:GetAttribute("Carved")) then filed.weapons = false end
end
for name in pairs(CAMP) do if not (camp and camp:FindFirstChild(name)) then filed.camp = false end end
local sets = {}
if not back then
	for _, set in ipairs({ { id = "weapons", want = WEAPONS, name = "twelve-weapons.glb" }, { id = "camp", want = CAMP, name = "camp-set.glb" } }) do
		local model, got = imported(set.want, set.name)
		if model then
			for name, part in pairs(got) do inspect(part, set.want[name], name) end
			sets[set.id] = { model = model, got = got }
			log(("%s stands in %s"):format(set.name, model:GetFullName()))
		elseif filed[set.id] then
			log(set.name .. " is already in its place")
		else
			bad(set.name .. " is neither in the workspace nor in ServerStorage: bring it in through the Import window first")
		end
	end
end
log(("%s: %d places to change in %d scripts, %d already done, %d wrong"):format(MODE, todo, #planned, there, wrong))
if MODE == "check" or wrong > 0 then
	log(wrong > 0 and "STOPPED, nothing was changed" or "everything fits, nothing was changed")
	return table.concat(report, "\n")
end

-- 3. scripts
local backup = folder(ServerStorage, BACKUP)
local oldScripts, oldMeshes, oldWeapons = folder(backup, "Scripts"), folder(backup, "ItemMeshes"), folder(backup, "Weapons")
for _, p in ipairs(planned) do
	if not back and not oldScripts:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = oldScripts
	end
	p.script.Source = p.source
	assert(p.script.Source == p.source, "not written whole: " .. p.path)
	log(("%s: %d places"):format(p.path, p.places))
end

-- 4. pieces
local function still(part)
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.Massless = true
	pcall(function() part.CollisionFidelity = Enum.CollisionFidelity.Box end)
	pcall(function() part.RenderFidelity = Enum.RenderFidelity.Automatic end)
end
-- the model a hand holds: a Grip at the origin, the mesh welded to it
local function inHand(mesh)
	local model, grip = Instance.new("Model"), Instance.new("Part")
	model.Name = mesh.Name
	grip.Name, grip.Size, grip.Transparency = "Grip", Vector3.new(0.2, 0.2, 0.2), 1
	grip.CanCollide, grip.CanQuery, grip.CanTouch, grip.Massless = false, false, false, true
	grip.CFrame = CFrame.new()
	grip.Parent = model
	model.PrimaryPart = grip
	local copy = mesh:Clone()
	copy.CFrame = mesh:GetAttribute("Rel")
	copy.Anchored = false
	copy.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = grip, copy
	weld.Parent = copy
	model:SetAttribute("MeshBuilt", true)
	return model
end
if back then
	for name in pairs(WEAPONS) do
		for _, place in ipairs({ meshes, weapons }) do
			local part = place:FindFirstChild(name)
			if part and part:GetAttribute("Carved") then part.Parent = folder(backup, place == meshes and "Carved" or "CarvedModels") end
		end
	end
	for _, pair in ipairs({ { oldMeshes, meshes }, { oldWeapons, weapons } }) do
		for _, d in ipairs(pair[1]:GetChildren()) do d.Parent = pair[2] end
	end
	log("the older models are back; the carved ones wait in " .. backup:GetFullName() .. ". ServerStorage.CampSet stays: nothing asks for it without the camp's own code")
	return table.concat(report, "\n")
end
if sets.weapons then
	for name, m in pairs(WEAPONS) do
		for _, old in ipairs({ name, name .. "_Tint" }) do
			local d = meshes:FindFirstChild(old)
			if d and not d:GetAttribute("Carved") and not oldMeshes:FindFirstChild(old) then d.Parent = oldMeshes elseif d then d:Destroy() end
		end
		local d = weapons:FindFirstChild(name)
		if d and not d:GetAttribute("Carved") and not oldWeapons:FindFirstChild(name) then d.Parent = oldWeapons elseif d then d:Destroy() end
		local part = sets.weapons.got[name]
		still(part)
		part.Size = m.size
		local rel = CFrame.new(m.at) * HALF
		part.CFrame = rel
		part:SetAttribute("Rel", rel)
		part:SetAttribute("Carved", true)
		part.Parent = meshes
		local model = inHand(part)
		model:SetAttribute("Carved", true)
		model.Parent = weapons
	end
	sets.weapons.model:Destroy()
	log(count(WEAPONS) .. " weapons filed in ItemMeshes and built in Weapons")
end
if sets.camp then
	camp = folder(ServerStorage, "CampSet")
	camp:ClearAllChildren()
	for name, m in pairs(CAMP) do
		local part = sets.camp.got[name]
		still(part)
		part.Massless = false
		part.Size = m.size
		part.CFrame = CFrame.new(m.at) -- (camp-set.glb lies half round in its file already, so the import brings it out right)
		part.Parent = camp
	end
	sets.camp.model:Destroy()
	log(count(CAMP) .. " pieces of the camp filed in ServerStorage.CampSet")
end
log("installed; play it before you save")
return table.concat(report, "\n")

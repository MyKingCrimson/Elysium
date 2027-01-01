"""Cooking at the campfire, on top of everything of install_field.lua (it holds all of it). Takes the place of install_field.lua as the LAST of the progression installers, and runs once more whenever another of them runs again."""
import importlib.util, pathlib
_s = importlib.util.spec_from_file_location('patches_field', pathlib.Path(__file__).resolve().parent / 'patches_field.py'); F = importlib.util.module_from_spec(_s); _s.loader.exec_module(F)
NAME, OUT = 'Cooking', 'install_cook.lua'
MARK = '[Elysium'  # other threads write between our line and its neighbour (the weapons do, in CombatClient); a second run must not add it twice
P, SSS, RS, SPS, FOLDER = F.P, F.SSS, F.RS, F.SPS, F.FOLDER
K = ' -- [ElysiumCook]'
NEW = [
    (FOLDER + 'CookConfig', 'ModuleScript', P + 'shared/CookConfig.lua'),
    (SSS + 'CampSet', 'ModuleScript', P + 'server/CampSet.lua'),
    (SSS + 'CookModels', 'ModuleScript', P + 'server/CookModels.lua'),
    (SSS + 'CookService', 'ModuleScript', P + 'server/CookService.lua'),
    (FOLDER + 'CookScene', 'ModuleScript', P + 'shared/CookScene.lua'),
    (SPS + 'CookClient', 'LocalScript', P + 'client/CookClient.client.lua'),
    (SSS + 'JobPerkService', 'ModuleScript', P + 'server/JobPerkService.lua'),
    (FOLDER + 'JobPerks', 'ModuleScript', P + 'shared/JobPerks.lua'),
] + F.NEW
SHAPES = '''-- [ElysiumCook] meals. Each animal has its own roast: a leg of hare, a whole grouse, a rack of venison, a tied ham of boar, wolf on a stick, a thick rib of bear; the other ways show that roast in their own dish
local CLAY, BONE, CRUMB = hex("#8A6A50"), hex("#E3D8C0"), hex("#C9A36A")
local ROOT, HERB, BLACK, PETAL = hex("#C07B3E"), hex("#7E9150"), Color3.new(0, 0, 0), UI.Rarity.rare
local function egg(m, size, cf, color) -- a ball part is always round; the mesh lets it be long or flat
	local p = mk(m, size, cf, color)
	local s = Instance.new("SpecialMesh")
	s.MeshType = Enum.MeshType.Sphere
	s.Parent = p
	return p
end
local function bone(m, at, long, thick)
	mk(m, V3(long, thick, thick), at, BONE, Enum.Material.SmoothPlastic, "Cylinder")
	for _, z in ipairs({ -1, 1 }) do egg(m, V3(thick * 1.5, thick * 1.5, thick * 1.3), at * CF(long / 2, 0, z * thick * 0.5), BONE) end
end
local function sprig(m, at, n, s)
	for i = 1, n do egg(m, V3(0.34 * s, 0.07 * s, 0.15 * s), at * CF(0.16 * s * i, 0, 0) * ANG(0, rad(i % 2 == 0 and 48 or -48), rad(12)) * CF(0.13 * s, 0, 0), HERB:Lerp(BONE, 0.12 * (i % 3))) end
	mk(m, V3(0.18 * s * n, 0.05 * s, 0.05 * s), at * CF(0.09 * s * n, 0, 0), HERB:Lerp(BLACK, 0.3), nil, "Cylinder")
end
-- at: the middle; s: how large; c: the browned skin
local ROASTS = {}
function ROASTS.hare(m, at, s, c) -- a hind leg, torn off: thick above, thin below, the bone out
	egg(m, V3(1.15, 0.8, 0.72) * s, at * CF(-0.32 * s, 0, 0) * ANG(0, 0, rad(-14)), c)
	egg(m, V3(0.8, 0.5, 0.48) * s, at * CF(0.28 * s, 0.1 * s, 0) * ANG(0, 0, rad(16)), c:Lerp(BLACK, 0.1))
	egg(m, V3(0.34, 0.56, 0.5) * s, at * CF(-0.84 * s, -0.1 * s, 0) * ANG(0, 0, rad(-14)), c:Lerp(BONE, 0.45)) -- where it was torn: pale
	for i = -1, 1 do egg(m, V3(0.12, 0.05, 0.62) * s, at * CF((-0.34 + i * 0.25) * s, (0.37 - 0.04 * i * i) * s, 0.02 * s) * ANG(0, rad(18), rad(-14)), c:Lerp(BLACK, 0.4)) end
	bone(m, at * CF(0.82 * s, 0.27 * s, 0) * ANG(0, 0, rad(18)), 0.55 * s, 0.13 * s)
end
function ROASTS.grouse(m, at, s, c) -- the whole bird on its back, the legs up, a wing at each side
	egg(m, V3(1.25, 0.86, 1.02) * s, at, c)
	egg(m, V3(0.9, 0.5, 0.78) * s, at * CF(-0.24 * s, 0.22 * s, 0) * ANG(0, 0, rad(12)), c:Lerp(BONE, 0.1))
	for _, z in ipairs({ -1, 1 }) do
		egg(m, V3(0.66, 0.4, 0.36) * s, at * CF(0.42 * s, 0.18 * s, z * 0.4 * s) * ANG(0, rad(z * 14), rad(38)), c:Lerp(BLACK, 0.12))
		bone(m, at * CF(0.76 * s, 0.47 * s, z * 0.46 * s) * ANG(0, rad(z * 14), rad(38)), 0.4 * s, 0.1 * s)
		egg(m, V3(0.56, 0.17, 0.28) * s, at * CF(-0.24 * s, 0, z * 0.53 * s) * ANG(rad(z * 24), rad(z * -14), 0), c:Lerp(BLACK, 0.26))
	end
end
function ROASTS.deer(m, at, s, c) -- a rack: five ribs, the crust dark on the back of it
	for i = -2, 2 do
		local r = at * ANG(0, rad(i * 7), 0) * CF(i * 0.3 * s, 0, 0)
		egg(m, V3(0.44, 0.74, 0.66) * s, r * CF(0, -0.14 * s, 0), c:Lerp(BLACK, 0.06 * (i % 2)))
		egg(m, V3(0.4, 0.3, 0.6) * s, r * CF(0, 0.1 * s, -0.1 * s), c:Lerp(BLACK, 0.36))
		bone(m, r * CF(0, 0.52 * s, 0.13 * s) * ANG(rad(16), 0, rad(90)), 0.66 * s, 0.1 * s)
	end
	egg(m, V3(0.1, 0.44, 0.42) * s, at * ANG(0, rad(-14), 0) * CF(-0.82 * s, -0.14 * s, 0), c:Lerp(BONE, 0.4))
end
function ROASTS.boar(m, at, s, c) -- a ham, scored crosswise, tied
	egg(m, V3(1.35, 0.98, 1) * s, at * CF(-0.15 * s, 0, 0), c)
	egg(m, V3(0.66, 0.62, 0.62) * s, at * CF(0.55 * s, 0.05 * s, 0), c:Lerp(BLACK, 0.1))
	for i = -2, 2 do egg(m, V3(0.06, 1.01 - 0.07 * i * i, 1.03 - 0.07 * i * i) * s, at * CF((-0.15 + i * 0.24) * s, 0.01 * s, 0) * ANG(0, 0, rad(14)), (i == 0 or i == 2) and BONE or c:Lerp(BLACK, 0.42)) end
	egg(m, V3(1.3, 1, 0.06) * s, at * CF(-0.15 * s, 0.015 * s, 0.13 * s), c:Lerp(BLACK, 0.42))
	bone(m, at * CF(0.98 * s, 0.1 * s, 0) * ANG(0, 0, rad(6)), 0.46 * s, 0.17 * s)
end
function ROASTS.wolf(m, at, s, c) -- rough pieces on a green stick, a slice of root between
	local r = at * ANG(0, 0, rad(16))
	mk(m, V3(2.3, 0.09, 0.09) * s, r, HERB:Lerp(TIMBER, 0.6), WOODM, "Cylinder")
	for i, x in ipairs({ -0.72, -0.16, 0.42 }) do egg(m, V3(0.5, 0.56 + 0.06 * (i % 2), 0.5) * s, r * CF(x * s, 0, 0) * ANG(rad(i * 50), 0, rad(i * 9)), c:Lerp(BLACK, 0.14 * (i % 2))) egg(m, V3(0.3, 0.2, 0.36) * s, r * CF(x * s, 0.19 * s, 0.05 * s), c:Lerp(BLACK, 0.42)) end
	for _, x in ipairs({ -0.44, 0.14, 0.72 }) do mk(m, V3(0.12, 0.44, 0.44) * s, r * CF(x * s, 0, 0), ROOT, nil, "Cylinder") end
end
function ROASTS.bear(m, at, s, c) -- one rib as thick as a fist, its bone long and bent
	local r = at * ANG(rad(-20), 0, rad(-12))
	mk(m, V3(0.42, 1.12, 1.12) * s, r * CF(-0.42 * s, 0, 0) * ANG(0, rad(90), 0), c:Lerp(BLACK, 0.3), nil, "Cylinder")
	egg(m, V3(1.06, 1.06, 0.5) * s, r * CF(-0.42 * s, 0, 0), c)
	egg(m, V3(0.3, 0.44, 0.56) * s, r * CF(-0.3 * s, 0.05 * s, 0.01 * s), c:Lerp(BONE, 0.3))
	for i = -1, 1 do mk(m, V3(0.78, 0.07, 0.06) * s, r * CF((-0.42 + i * 0.05) * s, i * 0.26 * s, 0.235 * s) * ANG(0, 0, rad(35)), c:Lerp(BLACK, 0.5)) end
	local last = V3(-0.02, 0.12, 0)
	for i = 1, 6 do
		local to = V3(-0.02 + i * 0.22, 0.12 + i * 0.05 + i * i * 0.011, 0)
		mk(m, V3((to - last).Magnitude + 0.05, 0.17, 0.17) * s, r * CF((to + last) / 2 * s) * ANG(0, 0, math.atan2(to.Y - last.Y, to.X - last.X)), BONE, nil, "Cylinder")
		last = to
	end
	for _, z in ipairs({ -1, 1 }) do egg(m, V3(0.26, 0.26, 0.2) * s, r * CF(last * s) * CF(0, 0, z * 0.07 * s), BONE) end
end
local function vessel(m, radius, high, color, broth)
	for i, w in ipairs({ 1.2, 1.55, 1.8 }) do mk(m, V3(high * 0.3, radius * w, radius * w), CF(0, high * (0.27 * i - 0.72), 0) * ANG(0, 0, rad(90)), color:Lerp(BLACK, 0.3 - 0.08 * i), STONE, "Cylinder") end
	band(m, radius * 0.94, 0.13, CF(0, high * 0.26, 0), color:Lerp(Color3.new(1, 1, 1), 0.14), STONE, 18)
	mk(m, V3(0.06, radius * 1.82, radius * 1.82), CF(0, high * 0.24, 0) * ANG(0, 0, rad(90)), broth, Enum.Material.SmoothPlastic, "Cylinder")
end
-- slices of root, lumps of meat and green, spread without rows
local function swims(m, c, radius, y, n)
	for i = 1, n do
		local a, r = i * 2.4, radius * 0.86 * math.sqrt((i - 0.3) / n)
		local at = CF(math.cos(a) * r, y, math.sin(a) * r) * ANG(rad(12 * (i % 3 - 1)), a, rad(8))
		if i % 3 == 0 then mk(m, V3(0.1, 0.27, 0.27), at * ANG(0, 0, rad(78)), ROOT:Lerp(BONE, 0.1 * (i % 2)), nil, "Cylinder")
		elseif i % 3 == 1 then egg(m, V3(0.32, 0.05, 0.14), at, HERB)
		else egg(m, V3(0.32, 0.22, 0.26), at, c:Lerp(BONE, 0.2)) end
	end
end
local function blossom(m, at, s)
	for i = 1, 5 do egg(m, V3(0.34, 0.06, 0.2) * s, at * ANG(0, i / 5 * math.pi * 2, 0) * CF(0.2 * s, 0, 0) * ANG(0, 0, rad(24)), PETAL) end
	egg(m, V3(0.15, 0.12, 0.15) * s, at * CF(0, 0.05 * s, 0), ROOT)
end
local function oatcake(m, at, s)
	mk(m, V3(0.13, 0.72, 0.72) * s, at * ANG(0, 0, rad(90)), CRUMB, Enum.Material.Sand, "Cylinder")
	for i = 1, 4 do egg(m, V3(0.1, 0.03, 0.08) * s, at * CF(math.cos(i * 2.4) * 0.2 * s, 0.07 * s, math.sin(i * 2.4) * 0.2 * s), CRUMB:Lerp(BLACK, 0.35)) end
end
local function plate(m, wide, deep, color)
	local p = egg(m, V3(wide, 0.24, deep), CF(0, -0.52, 0), color:Lerp(BLACK, 0.2))
	egg(m, V3(wide * 0.9, 0.2, deep * 0.88), CF(0, -0.46, 0), color)
	return p
end
function SHAPE.broth(m, c)
	vessel(m, 0.95, 0.95, CLAY, c)
	bone(m, CF(0.1, 0.34, 0) * ANG(0, rad(35), rad(20)), 0.9, 0.17)
	for i = 1, 5 do egg(m, V3(0.3, 0.05, 0.13), CF(math.cos(i * 2.4) * 0.6, 0.27, math.sin(i * 2.4) * 0.6) * ANG(0, i, 0), HERB) end
end
for kind, roast in pairs(ROASTS) do
	SHAPE["roast_" .. kind] = function(m, c)
		roast(m, CF(0, 0, 0), 1, c)
		sprig(m, CF(-0.75, -0.44, 0.5) * ANG(0, rad(10), 0), 5, 1)
	end
	SHAPE["stew_" .. kind] = function(m, c)
		vessel(m, 0.95, 0.95, CLAY, c:Lerp(BLACK, 0.15))
		swims(m, c, 0.95, 0.27, 9)
		roast(m, CF(0.06, 0.5, -0.18) * ANG(0, rad(-12), rad(12)), 0.56, c)
	end
	SHAPE["pot_" .. kind] = function(m, c)
		vessel(m, 1.05, 1.5, IRON:Lerp(BLACK, 0.35), c:Lerp(BLACK, 0.15))
		swims(m, c, 1.05, 0.42, 14)
		roast(m, CF(0.05, 0.66, -0.2) * ANG(0, rad(-12), rad(14)), 0.62, c)
		for _, x in ipairs({ -1, 1 }) do band(m, 0.2, 0.08, CF(x * 1.12, 0.3, 0) * ANG(rad(90), 0, 0), IRON, METAL, 8) end
	end
	SHAPE["blooms_" .. kind] = function(m, c)
		plate(m, 2.3, 1.7, CLAY)
		roast(m, CF(0, 0, -0.2), 0.82, c)
		for _, p in ipairs({ { -0.78, 0.35 }, { -0.28, 0.56 }, { 0.3, 0.56 }, { 0.8, 0.32 } }) do blossom(m, CF(p[1], -0.3, p[2]) * ANG(rad(16), 0, 0), 0.9) end
	end
	SHAPE["feast_" .. kind] = function(m, c)
		plate(m, 3, 2.1, IRON:Lerp(BONE, 0.2))
		roast(m, CF(-0.1, 0.16, -0.32), 1.1, c)
		for i, p in ipairs({ { 0.95, 0.42, 20 }, { 0.72, 0.56, -8 }, { 0.5, 0.62, 12 } }) do oatcake(m, CF(p[1], -0.4 + 0.1 * i, p[2]) * ANG(rad(18), 0, rad(p[3])), 0.8) end
		for i = 0, 2 do egg(m, V3(0.62, 0.24, 0.24), CF(-0.95 + i * 0.2, -0.3 + 0.03 * i, 0.5 + 0.12 * i) * ANG(0, rad(-25 - i * 12), 0), ROOT:Lerp(BONE, 0.08 * i)) end
		blossom(m, CF(-0.05, -0.28, 0.76) * ANG(rad(16), 0, 0), 0.8)
		sprig(m, CF(-1.3, -0.34, 0.1) * ANG(0, rad(60), 0), 4, 0.8)
	end
end
'''
PATCHES = F.PATCHES + [
    (RS + 'Skills.SkillConfig', [
        ('	Order = { "Hunting", "Alchemy", "Sailing" },', '	Order = { "Hunting", "Alchemy", "Sailing", "Cooking" },'),
        ('Sailing = "Sailing" },', 'Sailing = "Sailing", Cooking = "Cooking" },'),
        ('Hunting = 1.3, Alchemy = 1.3 },', 'Hunting = 1.3, Alchemy = 1.3, Cooking = 1.3 },'),
    ]),
    (RS + 'Skills.SkillData', [
        ('	for id, def in pairs(Items) do rawset(itemTable, id, def) end\n', '	for id, def in pairs(Items) do rawset(itemTable, id, def) end\n	local COOK = require(Skills.Parent:WaitForChild("Progression"):WaitForChild("CookConfig"))' + K + '\n	COOK.install(itemTable)' + K + '\n'),
        ("				CD.Items[id] = CD.Items[id] or Items[id]\n			end\n", "				CD.Items[id] = CD.Items[id] or Items[id]\n			end\n			COOK.install(CD.Items, CD.C.ByProducts)" + K + "\n"),
    ]),
    (RS + 'ElysiumUI', [
        ('function SHAPE.bar(m, c)\n', SHAPES + 'function SHAPE.bar(m, c)\n'),
        ('	loaf = { 25, 30, 0 }, roll', '	broth = { 34, 20, 0 }, loaf = { 25, 30, 0 }, roll'),
        ('\n-- A Model of the item, or nil when nothing can be shown.', '''for kind in pairs(ROASTS) do -- [ElysiumCook]
	POSE["roast_" .. kind], POSE["stew_" .. kind], POSE["pot_" .. kind] = { 20, 24, 0 }, { 36, 20, 0 }, { 34, 24, 0 }
	POSE["blooms_" .. kind], POSE["feast_" .. kind] = { 30, 18, 0 }, { 30, 20, 0 }
end

-- A Model of the item, or nil when nothing can be shown.'''),
    ]),
    (SSS + 'GameServer', [
        ('	if DIVE.handles(def) then DIVE.use(player, list, i) return end -- [ElysiumDiving]\n', '	if DIVE.handles(def) then DIVE.use(player, list, i) return end -- [ElysiumDiving]\n	if def.meal then' + K + ' sit down and eat\n		local words = require(game:GetService("ServerScriptService"):WaitForChild("CookService")).use(player, s.id)\n		if words then notify(player, words) end\n		return\n	end\n'),
    ]),
]

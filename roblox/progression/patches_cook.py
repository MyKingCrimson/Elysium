"""Cooking at the campfire, on top of everything of install_field.lua (it holds all of it). Takes the place of install_field.lua as the LAST of the progression installers, and runs once more whenever another of them runs again."""
import importlib.util, pathlib
_s = importlib.util.spec_from_file_location('patches_field', pathlib.Path(__file__).resolve().parent / 'patches_field.py'); F = importlib.util.module_from_spec(_s); _s.loader.exec_module(F)
NAME, OUT = 'Cooking', 'install_cook.lua'
P, SSS, RS, SPS, FOLDER = F.P, F.SSS, F.RS, F.SPS, F.FOLDER
K = ' -- [ElysiumCook]'
NEW = [
    (FOLDER + 'CookConfig', 'ModuleScript', P + 'shared/CookConfig.lua'),
    (SSS + 'CookService', 'ModuleScript', P + 'server/CookService.lua'),
    (SPS + 'CookClient', 'LocalScript', P + 'client/CookClient.client.lua'),
    (SSS + 'JobPerkService', 'ModuleScript', P + 'server/JobPerkService.lua'),
    (FOLDER + 'JobPerks', 'ModuleScript', P + 'shared/JobPerks.lua'),
] + F.NEW
SHAPES = '''-- [ElysiumCook] meals: a roast on its board, a bowl, the great pot, a dish with blooms, a laid platter
local CLAY = hex("#7A6250")
local BONE = hex("#DDD2BC")
function SHAPE.roast(m, c)
	mk(m, V3(1.9, 0.14, 1.2), CF(0, -0.42, 0), TIMBER, WOODM)
	mk(m, V3(1.05, 0.8, 0.85), CF(-0.15, 0, 0), c, Enum.Material.SmoothPlastic, "Ball")
	mk(m, V3(0.95, 0.72, 0.72), CF(0.2, -0.04, 0), c:Lerp(Color3.new(0, 0, 0), 0.12), Enum.Material.SmoothPlastic, "Ball")
	mk(m, V3(0.85, 0.15, 0.15), CF(0.75, 0.1, 0) * ANG(0, 0, rad(18)), BONE, Enum.Material.SmoothPlastic, "Cylinder")
	mk(m, V3(0.24, 0.24, 0.24), CF(1.14, 0.25, 0), BONE, Enum.Material.SmoothPlastic, "Ball")
end
local function vessel(m, radius, high, color, broth)
	mk(m, V3(high * 0.45, radius * 1.3, radius * 1.3), CF(0, -high * 0.4, 0) * ANG(0, 0, rad(90)), color:Lerp(Color3.new(0, 0, 0), 0.25), STONE, "Cylinder")
	mk(m, V3(high * 0.7, radius * 1.85, radius * 1.85), CF(0, 0, 0) * ANG(0, 0, rad(90)), color, STONE, "Cylinder")
	band(m, radius, 0.16, CF(0, high * 0.36, 0), color:Lerp(Color3.new(1, 1, 1), 0.12), STONE, 14)
	mk(m, V3(0.06, radius * 1.84, radius * 1.84), CF(0, high * 0.38, 0) * ANG(0, 0, rad(90)), broth, Enum.Material.SmoothPlastic, "Cylinder")
end
local function chunks(m, c, radius, y, n)
	for i = 1, n do
		local a = i * 2.4
		local r = radius * (0.25 + 0.5 * ((i * 0.37) % 1))
		mk(m, V3(0.3, 0.22, 0.26), CF(math.cos(a) * r, y, math.sin(a) * r) * ANG(0, a, 0.2), c:Lerp(Color3.new(1, 1, 1), 0.16 * (i % 2)), Enum.Material.SmoothPlastic)
	end
end
function SHAPE.bowl(m, c)
	vessel(m, 0.85, 0.8, CLAY, c:Lerp(Color3.new(0, 0, 0), 0.2))
	chunks(m, c:Lerp(BONE, 0.25), 0.85, 0.34, 5)
end
function SHAPE.pot(m, c)
	vessel(m, 0.95, 1.3, IRON, c:Lerp(Color3.new(0, 0, 0), 0.2))
	chunks(m, c:Lerp(BONE, 0.25), 0.95, 0.52, 7)
	for _, side in ipairs({ -1, 1 }) do mk(m, V3(0.3, 0.14, 0.5), CF(side * 1.08, 0.25, 0), IRON, METAL) end
end
local function petals(m, x, y, z)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		mk(m, V3(0.28, 0.06, 0.16), CF(x, y, z) * ANG(0, a, 0) * CF(0.16, 0, 0) * ANG(0, 0, rad(25)), UI.Rarity.rare, Enum.Material.SmoothPlastic)
	end
	mk(m, V3(0.12, 0.12, 0.12), CF(x, y + 0.03, z), BONE, Enum.Material.SmoothPlastic, "Ball")
end
function SHAPE.blooms(m, c)
	mk(m, V3(0.12, 2, 2), CF(0, -0.35, 0) * ANG(0, 0, rad(90)), CLAY, STONE, "Cylinder")
	for i = -1, 1 do mk(m, V3(0.75, 0.75, 0.75), CF(i * 0.4, 0, -0.2 + 0.1 * i), c:Lerp(Color3.new(0, 0, 0), 0.08 * (i + 1)), Enum.Material.SmoothPlastic, "Ball") end
	petals(m, -0.45, -0.22, 0.55)
	petals(m, 0.35, -0.2, 0.6)
end
function SHAPE.feast(m, c)
	mk(m, V3(2.5, 0.12, 1.5), CF(0, -0.45, 0), TIMBER, WOODM)
	mk(m, V3(1.3, 0.95, 0.95), CF(-0.35, 0.02, -0.15), c, Enum.Material.SmoothPlastic, "Ball")
	mk(m, V3(0.7, 0.14, 0.14), CF(0.4, 0.2, -0.15) * ANG(0, 0, rad(20)), BONE, Enum.Material.SmoothPlastic, "Cylinder")
	mk(m, V3(0.6, 0.34, 0.34), CF(0.75, -0.22, -0.3), c:Lerp(BONE, 0.5), Enum.Material.Sand, "Cylinder")
	petals(m, 0.35, -0.28, 0.45)
	petals(m, -0.75, -0.28, 0.5)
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
        ('	loaf = { 25, 30, 0 }, roll', '	roast = { 24, 28, 0 }, bowl = { 32, 20, 0 }, pot = { 28, 25, 0 }, blooms = { 34, 20, 0 }, feast = { 26, 24, 0 }, loaf = { 25, 30, 0 }, roll'),
    ]),
    (SSS + 'GameServer', [
        ('	if DIVE.handles(def) then DIVE.use(player, list, i) return end -- [ElysiumDiving]\n', '	if DIVE.handles(def) then DIVE.use(player, list, i) return end -- [ElysiumDiving]\n	if def.meal then' + K + ' sit down and eat\n		local words = require(game:GetService("ServerScriptService"):WaitForChild("CookService")).use(player, s.id)\n		if words then notify(player, words) end\n		return\n	end\n'),
    ]),
]

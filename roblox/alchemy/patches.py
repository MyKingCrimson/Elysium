"""Alchemy patches onto the live scripts of Elysium Remake.rbxl (anchors read from the place, Dec 17).
Build: python3 roblox/alchemy/build_install.py  (dry run: --dry <folder from rbxl_scripts.py>)."""
NAME = 'Alchemy'
OUT = 'install_alchemy.lua'

NEW = [
    ('ReplicatedStorage.Alchemy.AlchemyFlowers', 'ModuleScript', 'roblox/alchemy/AlchemyFlowers.lua'),
    ('ReplicatedStorage.Alchemy.AlchemyData', 'ModuleScript', 'roblox/alchemy/AlchemyData.lua'),
    ('ReplicatedStorage.Alchemy.AlchemyVFX', 'ModuleScript', 'roblox/alchemy/AlchemyVFX.lua'),
    ('ServerScriptService.AlchemyServer', 'Script', 'roblox/alchemy/AlchemyServer.server.lua'),
    ('StarterPlayer.StarterPlayerScripts.AlchemyClient', 'LocalScript', 'roblox/alchemy/AlchemyClient.client.lua'),
]

SKILL_CONFIG = [
('''	Order = { "Strength", "Dexterity", "Magic", "Hunting" },
	Names = { Strength = "Strength", Dexterity = "Dexterity", Magic = "Magic Attunement", Hunting = "Hunting" },''',
'''	Order = { "Strength", "Dexterity", "Magic", "Hunting", "Alchemy" }, -- [ElysiumAlchemy]
	Names = { Strength = "Strength", Dexterity = "Dexterity", Magic = "Magic Attunement", Hunting = "Hunting", Alchemy = "Alchemy" },'''),
('''	Speed = { Hunting = 1.3 },''',
'''	Speed = { Hunting = 1.3, Alchemy = 1.3 }, -- [ElysiumAlchemy] picking levels early, like Hunting'''),
('''	Hunting = {
		Yield = { Max = 1.0, Exp = 1 }, -- extra part rolls on a skin (adds up to +1 roll at 99)
		Rare = { Max = 1.5, Exp = 1 }, -- rare part chance x (1 + bonus)
	},
}''',
'''	Hunting = {
		Yield = { Max = 1.0, Exp = 1 }, -- extra part rolls on a skin (adds up to +1 roll at 99)
		Rare = { Max = 1.5, Exp = 1 }, -- rare part chance x (1 + bonus)
	},
	-- [ElysiumAlchemy] shown in the Skills window; the numbers used are AlchemyData.CFG.Yield / Double
	Alchemy = {
		Yield = { Max = 1.0, Exp = 1 }, -- extra flowers per pick (adds up to +1 at 99)
		Double = { Max = 0.16, Exp = 1 }, -- "fine bloom" (double pick) chance on top of 4 %
	},
}'''),
]

SKILL_DATA = [
('''	Hunting = {
		{ "Yield", "Extra parts per skin +%.2f" }, { "Rare", "Rare part chance +%d%%" },
	},
}''',
'''	Hunting = {
		{ "Yield", "Extra parts per skin +%.2f" }, { "Rare", "Rare part chance +%d%%" },
	},
	Alchemy = { -- [ElysiumAlchemy]
		{ "Yield", "Extra flowers per pick +%.2f" }, { "Double", "Fine bloom (double pick) chance +%d%%" },
	},
}'''),
]

ITEM_DATA = [
('''	if data then require(data).install(Items) end
end

return {''',
'''	if data then require(data).install(Items) end
end

-- [ElysiumAlchemy] flowers picked for Alchemy (AlchemyFlowers roster)
do
	local alchemy = script.Parent:FindFirstChild("Alchemy")
	local data = alchemy and alchemy:FindFirstChild("AlchemyData")
	if data then require(data).install(Items) end
end

return {'''),
]

ELYSIUM_UI = [
('''function buildItemModel(def)
	local RS = game:GetService("ReplicatedStorage")
''',
'''function buildItemModel(def)
	local RS = game:GetService("ReplicatedStorage")
	-- [ElysiumAlchemy] a flower item shows its own plant
	if def.flower then
		local alchemy = RS:FindFirstChild("Alchemy")
		local okF, plant = pcall(function() return alchemy and require(alchemy.AlchemyData).buildFlower(def.flower, 1) end)
		if okF and plant then
			plant:PivotTo(ANG(rad(12), rad(28), 0))
			return plant
		end
	end
'''),
]

LAYERS = [
('''	local a = s.add[key]
	if a and (a[1] ~= 0 or a[2] ~= 0 or a[3] ~= 0) then''',
'''	-- [ElysiumAlchemy] kneel-and-pick pose (AlchemyClient): s.pick[key], s.pickW, s.pickDrop
	local pp = s.pick and s.pick[key]
	local pw = s.pickW
	if pp and pw and pw > 0.001 then
		cf = cf:Lerp(ANIM.toJoint(joint, pp), math.min(pw, 1))
	end
	if key == "R" and s.pickDrop and s.pickDrop ~= 0 then
		cf = ANIM.offset(joint, Vector3.new(0, -s.pickDrop, 0)) * cf
	end
	local a = s.add[key]
	if a and (a[1] ~= 0 or a[2] ~= 0 or a[3] ~= 0) then'''),
]

ADMIN_SERVER = [
('''
local lastCall = {}
local function invoke(player, action, a, b)''',
'''
-- [ElysiumAlchemy] set the Alchemy level, grow one site of every flower around you
handlers.Alchemy = function(player, op, n)
	local hook = ServerStorage:FindFirstChild("AlchemyAdmin")
	if not hook then return { ok = false, msg = "Alchemy is not installed." } end
	if op == "level" then
		local ok, msg = hook:Invoke("level", player, n)
		return { ok = ok, msg = msg }
	elseif op == "grow" then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root then return { ok = false, msg = "You have no character." } end
		local ok, msg = hook:Invoke("grow", player, root.Position)
		return { ok = ok, msg = msg }
	end
	return { ok = false, msg = "Unknown request." }
end

local lastCall = {}
local function invoke(player, action, a, b)'''),
]

ADMIN_CLIENT = [
('''	row(tl, "Loot bag", nil, "A BAG OF RANDOM ITEMS AHEAD OF YOU", { { text = "Spawn", onClick = function() call("LootBag") end } }, 33)
''',
'''	row(tl, "Loot bag", nil, "A BAG OF RANDOM ITEMS AHEAD OF YOU", { { text = "Spawn", onClick = function() call("LootBag") end } }, 33)
	-- [ElysiumAlchemy] flowers to pick around you, and the level to pick them (flower items: Items tab, Alchemy)
	row(tl, "Grow flowers", nil, "EVERY ALCHEMY FLOWER AROUND YOU (RARE BLOOMS SHOW AT THEIR LEVEL)", { { text = "Grow", onClick = function() call("Alchemy", "grow") end } }, 34)
	row(tl, "Alchemy level", nil, "SET YOUR ALCHEMY LEVEL", {
		{ text = "1", width = 44, onClick = function() call("Alchemy", "level", 1) end },
		{ text = "25", width = 44, onClick = function() call("Alchemy", "level", 25) end },
		{ text = "50", width = 44, onClick = function() call("Alchemy", "level", 50) end },
		{ text = "99", width = 44, onClick = function() call("Alchemy", "level", 99) end },
	}, 35)
'''),
]

PATCHES = [
    ('ReplicatedStorage.Skills.SkillConfig', SKILL_CONFIG),
    ('ReplicatedStorage.Skills.SkillData', SKILL_DATA),
    ('ReplicatedStorage.ItemData', ITEM_DATA),
    ('ReplicatedStorage.ElysiumUI', ELYSIUM_UI),
    ('ReplicatedStorage.CharacterLayers', LAYERS),
    ('ServerScriptService.AdminServer', ADMIN_SERVER),
    ('StarterPlayer.StarterPlayerScripts.AdminClient', ADMIN_CLIENT),
]

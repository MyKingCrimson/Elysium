"""Where Amaria's corrupted live: five places, one stage a night, the patch that must be burned, keepsakes, lined cloth and wishes. No uploads.
Installer: python3 roblox/loot/build_install.py --set amaria-life. Run it after install_amaria.lua. A place begins once the map has its marker (AmariaLife.Places); F2 can begin one anywhere."""
NAME = 'AmariaLife'
OUT = 'install_amaria_life.lua'
NEW = [('ReplicatedStorage.AmariaLife', 'ModuleScript', 'roblox/src/shared/AmariaLife.lua'),
	('ServerScriptService.AmariaPlaces', 'ModuleScript', 'roblox/src/server/AmariaPlaces.lua'),
	('StarterPlayer.StarterPlayerScripts.AmariaPatches', 'LocalScript', 'roblox/src/client/AmariaPatches.client.lua'),
	('StarterPlayer.StarterPlayerScripts.AmariaCloak', 'LocalScript', 'roblox/src/client/AmariaCloak.client.lua')]
SERVICE = [('''	MINDS.start(World)
''', '''	MINDS.start(World)
	;(require(script.Parent:WaitForChild("AmariaPlaces")) :: any).start(World, MINDS.Hunter) -- [ElysiumAmariaLife]
''')]
ITEMS = [('''-- [ElysiumLore] quest items (ReplicatedStorage.Lore.LoreItems)
''', '''-- [ElysiumAmariaLife] what Amaria's corrupted leave behind
do
	local m = script.Parent:WaitForChild("AmariaLife", 5)
	local ok, L = pcall(require, m)
	if ok and type(L) == "table" then
		for id, def in pairs(L.Items) do Items[id] = def end
	end
end

-- [ElysiumLore] quest items (ReplicatedStorage.Lore.LoreItems)
''')]
ADMIN = [ # F2, Entities
('''	local DATA = require(data)
	for _, kind in ipairs(DATA.Order) do
''', '''	local DATA = require(data)
	if ServerStorage:FindFirstChild("AmariaPlaces") then -- [ElysiumAmariaLife]
		local LIFE = require(ReplicatedStorage:WaitForChild("AmariaLife"))
		table.insert(list, { id = "amaria:night", name = "Amaria: a night passes", desc = "Every place of hers goes one night on, before your eyes." })
		table.insert(list, { id = "amaria:state", name = "Amaria: how they are", desc = "The stage of each place." })
		for _, place in ipairs(LIFE.Places) do
			local wish = LIFE.Items[LIFE.Wish[place.id]].name
			table.insert(list, { id = "amaria:here:" .. place.id, name = wish .. ": begin here", desc = "Somebody wishes, 30 studs ahead of you." })
			table.insert(list, { id = "amaria:go:" .. place.id, name = wish .. ": go there", desc = place.name })
		end
	end
	for _, kind in ipairs(DATA.Order) do
'''),
('''	if type(kind) == "string" and string.sub(kind, 1, 9) == "creature:" then return spawnCreatures(player, kind, n) end -- [ElysiumCreatures]
''', '''	if type(kind) == "string" and string.sub(kind, 1, 9) == "creature:" then return spawnCreatures(player, kind, n) end -- [ElysiumCreatures]
	if type(kind) == "string" and string.sub(kind, 1, 7) == "amaria:" then -- [ElysiumAmariaLife]
		local hook = ServerStorage:FindFirstChild("AmariaPlaces")
		if not hook then return { ok = false, msg = "Amaria's corrupted have no places here." } end
		return hook:Invoke(string.sub(kind, 8), player)
	end
'''),
]
CLOTH = [('local ClothSim = {}\n', 'local ClothSim = {}\nClothSim.After = {} :: { () -> () } -- [ElysiumAmariaLife] called each frame once every cloth is laid: for what lies on a cloth\n'),
('\t\t\tsimulated += 1\n\t\tend\n\tend\nend\n', '\t\t\tsimulated += 1\n\t\tend\n\tend\n\tfor _, after in ClothSim.After do after() end -- [ElysiumAmariaLife]\nend\n')]
PACK = [('''	tintHeld(player) -- [ItemModels]
	local load, capacity = carry(c)
''', '''	tintHeld(player) -- [ItemModels]
	do -- [ElysiumAmariaLife] who carries one of Amaria's wishes: AmariaCloak draws her lines on their cloak
		local wish = nil
		for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
			for _, s in ipairs(list) do
				local def = s and DEF[s.id]
				if def and def.wishOf then wish = def.wishOf end
			end
		end
		if player:GetAttribute("AmariaWish") ~= wish then player:SetAttribute("AmariaWish", wish) end
	end
	local load, capacity = carry(c)
''')] # so that everybody sees it
PATCHES = [('ServerScriptService.CreatureService', SERVICE), ('ReplicatedStorage.ItemData', ITEMS), ('ServerScriptService.AdminServer', ADMIN), ('ServerScriptService.GameServer', PACK), ('ReplicatedStorage.ClothSim', CLOTH)]

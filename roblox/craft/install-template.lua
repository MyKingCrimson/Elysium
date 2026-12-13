-- Elysium mining, smithing and Trade Ledger installer. Run in Studio (Edit mode).
-- Writes:
--   ReplicatedStorage.Craft: CraftConfig, CraftData, PickaxeModels, CraftAnim (ModuleScripts)
--   ServerScriptService: CraftService, CraftWorld, MiningService, SmithingService,
--     MarketService, CraftTests (ModuleScripts), CraftServer (Script)
--   StarterPlayerScripts: CraftClient, ForgeClient, MarketClient (LocalScripts)
-- Crafting framework (recipe book, discovery, single craft, bulk craft, rhythm minigame):
--   ReplicatedStorage.Craft: RecipeConfig, Recipes, RhythmMap, ItemPreview, RhythmGame
--   ServerScriptService: RecipeService, CraftFramework, BulkService (ModuleScripts)
--   StarterPlayerScripts: CraftBookClient (LocalScript)
--   Patches marked [ElysiumRecipe]: ItemData (recipe scrolls, graded crafted items),
--   GameServer (reading scrolls, component discovery after inventory changes)
-- Patches (each once, marked [ElysiumCraft]; all-or-nothing per script):
--   ItemData        crafting items + forged ids (and forged armor in EquipmentData)
--   GameServer      craft save data, tool wear in saves, session-locked load/save
--                   with a per-player save queue, market replay on Play, lock
--                   release on leave and shutdown, CraftService hookup
--   CharacterLayers the mining / smithing pose layer
--   ElysiumUI       icons for ore, bars, gems, components, tools, arrowheads
-- Safe to rerun: modules are rewritten, patches are skipped when present.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local report = {}

local function put(parent, class, name, source)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= class then s:Destroy() s = nil end
	if not s then
		s = Instance.new(class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = source
	table.insert(report, "wrote " .. s:GetFullName() .. " (" .. #source .. ")")
end

local craft = RS:FindFirstChild("Craft")
if craft and not craft:IsA("Folder") then craft:Destroy() craft = nil end
if not craft then
	craft = Instance.new("Folder")
	craft.Name = "Craft"
	craft.Parent = RS
end
put(craft, "ModuleScript", "CraftConfig", [==========[__CraftConfig__]==========])
put(craft, "ModuleScript", "CraftData", [==========[__CraftData__]==========])
put(craft, "ModuleScript", "PickaxeModels", [==========[__PickaxeModels__]==========])
put(craft, "ModuleScript", "CraftAnim", [==========[__CraftAnim__]==========])
put(craft, "ModuleScript", "RecipeConfig", [==========[__RecipeConfig__]==========])
put(craft, "ModuleScript", "Recipes", [==========[__Recipes__]==========])
put(craft, "ModuleScript", "RhythmMap", [==========[__RhythmMap__]==========])
put(craft, "ModuleScript", "ItemPreview", [==========[__ItemPreview__]==========])
put(craft, "ModuleScript", "RhythmGame", [==========[__RhythmGame__]==========])
put(SSS, "ModuleScript", "CraftService", [==========[__CraftService__]==========])
put(SSS, "ModuleScript", "CraftWorld", [==========[__CraftWorld__]==========])
put(SSS, "ModuleScript", "MiningService", [==========[__MiningService__]==========])
put(SSS, "ModuleScript", "SmithingService", [==========[__SmithingService__]==========])
put(SSS, "ModuleScript", "MarketService", [==========[__MarketService__]==========])
put(SSS, "ModuleScript", "CraftTests", [==========[__CraftTests__]==========])
put(SSS, "ModuleScript", "RecipeService", [==========[__RecipeService__]==========])
put(SSS, "ModuleScript", "CraftFramework", [==========[__CraftFramework__]==========])
put(SSS, "ModuleScript", "BulkService", [==========[__BulkService__]==========])
put(SSS, "Script", "CraftServer", [==========[__CraftServer__]==========])
put(SPS, "LocalScript", "CraftClient", [==========[__CraftClient__]==========])
put(SPS, "LocalScript", "ForgeClient", [==========[__ForgeClient__]==========])
put(SPS, "LocalScript", "MarketClient", [==========[__MarketClient__]==========])
put(SPS, "LocalScript", "CraftBookClient", [==========[__CraftBookClient__]==========])

---------------------------------------------------------------------------
-- Patches
---------------------------------------------------------------------------
local MARK = "[ElysiumCraft]"

local function patch(script, label, edits, append, mark)
	mark = mark or MARK
	if not script then
		table.insert(report, label .. " missing: NOT patched")
		return false
	end
	if script.Source:find(mark, 1, true) then
		table.insert(report, label .. " already patched")
		return true
	end
	local src = script.Source:gsub("\r\n", "\n")
	for i, e in ipairs(edits) do
		local s, f = src:find(e[1], 1, true)
		if not s then
			table.insert(report, label .. " patch " .. i .. " did not match: NOT patched")
			return false
		end
		if src:find(e[1], f + 1, true) then
			table.insert(report, label .. " patch " .. i .. " matched twice: NOT patched")
			return false
		end
		src = src:sub(1, s - 1) .. e[2] .. src:sub(f + 1)
	end
	if append then src ..= append end
	script.Source = src
	table.insert(report, "patched " .. label .. " (" .. #src .. ")")
	return true
end

-- ItemData
patch(RS:FindFirstChild("ItemData"), "ItemData", {
	{ "\nreturn {\n\tItems = Items,", [[

-- [ElysiumCraft] ores, bars, gems, components; forged ids resolve on demand
do
	local craftFolder = script.Parent:FindFirstChild("Craft")
	local data = craftFolder and craftFolder:FindFirstChild("CraftData")
	if data then
		local okE, EQ = pcall(function() return require(script.Parent:WaitForChild("EquipmentData", 10)) end)
		require(data).install(Items, okE and EQ and EQ.Items or nil)
	end
end

return {
	Items = Items,]] },
})

-- GameServer
patch(SSS:FindFirstChild("GameServer"), "GameServer", {
	{
		'local EQUIP = require(game:GetService("ServerScriptService"):WaitForChild("EquipmentService"))\n',
		'local EQUIP = require(game:GetService("ServerScriptService"):WaitForChild("EquipmentService"))\n'
			.. '-- [ElysiumCraft] skills, gold, market journal, session locks\n'
			.. 'local CRAFT = require(game:GetService("ServerScriptService"):WaitForChild("CraftService"))\n',
	},
	{
		"for i, s in ipairs(list) do out[i] = s and { id = s.id, count = s.count } or 0 end",
		"for i, s in ipairs(list) do out[i] = s and { id = s.id, count = s.count, dur = s.dur } or 0 end -- [ElysiumCraft] tool wear",
	},
	{
		"out[i] = (type(s) == \"table\" and DEF[s.id]) and { id = s.id, count = s.count } or false",
		"out[i] = (type(s) == \"table\" and DEF[s.id]) and { id = s.id, count = s.count, dur = tonumber(s.dur) } or false -- [ElysiumCraft]",
	},
	{
		"styles = c.styles, -- [ElysiumFight]\n",
		"styles = c.styles, -- [ElysiumFight]\n\t\t\t\tcraft = CRAFT.pack(c), -- [ElysiumCraft]\n",
	},
	{
		"EQUIP.unpackInto(profile.slots[i], c) -- [ElysiumEquip]\n",
		"EQUIP.unpackInto(profile.slots[i], c) -- [ElysiumEquip]\n\t\t\tCRAFT.unpackInto(profile.slots[i], c) -- [ElysiumCraft]\n",
	},
	{
		[[local function loadProfile(player)
	local entry = { data = deserialize(nil), saving = false }
	if store then
		local ok, raw = pcall(function() return store:GetAsync(key(player)) end)
		if ok then
			entry.data = deserialize(raw)
			entry.saving = true
		else
			warn("GameServer: could not load " .. player.Name .. ": " .. tostring(raw))
		end
	end
	return entry
end

local function saveProfile(player)
	local entry = profiles[player]
	if not (entry and entry.saving and store) then return end
	local data = serialize(entry.data)
	local ok, err = pcall(function()
		store:UpdateAsync(key(player), function() return data end)
	end)
	if not ok then warn("GameServer: could not save " .. player.Name .. ": " .. tostring(err)) end
end]],
		[[-- [ElysiumCraft] session-locked saves: one server owns a save at a time (a
-- second server waits, or the player is told to rejoin), saves for one player
-- never overlap or land out of order, and a server that lost its lock stops
-- writing. With the market journal this keeps items and gold from doubling.
local function loadProfile(player)
	local entry = { data = deserialize(nil), saving = false }
	if store then
		local ok, raw = CRAFT.lockedLoad(store, key(player))
		if ok then
			entry.data = deserialize(raw)
			entry.saving = true
		else
			warn("GameServer: could not load " .. player.Name .. ": " .. tostring(raw))
			entry.blocked = tostring(raw)
		end
	end
	return entry
end

-- returns true when the save is on disk (or this server runs without saving)
local function saveProfile(player, release)
	local entry = profiles[player]
	if not entry then return false end
	if not store then return true end
	if not entry.saving then return false end
	while entry.busy do task.wait(0.05) end
	if not entry.saving then return false end
	entry.busy = true
	local data = serialize(entry.data) -- taken after the queue: the newest state wins
	local ok, lost = CRAFT.lockedSave(store, key(player), data, release)
	entry.busy = false
	if release and ok then entry.saving = false end
	if lost then
		entry.saving = false
		warn("GameServer: " .. player.Name .. "'s save was taken by another server")
		if player.Parent then player:Kick("Your save was opened on another server. Rejoin to continue.") end
	end
	return ok
end]],
	},
	{
		"\tentry.slot = slot\n",
		"\tentry.slot = slot\n\tCRAFT.onPlay(player, c) -- [ElysiumCraft] gold, skills, unfinished market steps\n",
	},
	{
		"if s and math.random() < ITEMS.DeathLoss.Chance then",
		"if s and not s.dur and math.random() < ITEMS.DeathLoss.Chance then -- [ElysiumCraft] worn tools are not dropped",
	},
	{
		"\tprofiles[player] = loadProfile(player)\n",
		"\tprofiles[player] = loadProfile(player)\n"
			.. "\tif profiles[player].blocked then player:Kick(profiles[player].blocked) return end -- [ElysiumCraft]\n",
	},
	{
		"Players.PlayerRemoving:Connect(function(player)\n\tsaveProfile(player)\n",
		"Players.PlayerRemoving:Connect(function(player)\n\tsaveProfile(player, true) -- [ElysiumCraft] and release the lock\n",
	},
	{
		"game:BindToClose(function()\n\tfor _, p in ipairs(Players:GetPlayers()) do saveProfile(p) end\nend)",
		[[game:BindToClose(function()
	-- [ElysiumCraft] everyone at once, releasing the locks, within the shutdown window
	local left = 0
	for _, p in ipairs(Players:GetPlayers()) do
		left += 1
		task.spawn(function()
			pcall(saveProfile, p, true)
			left -= 1
		end)
	end
	local t0 = os.clock()
	while left > 0 and os.clock() - t0 < 25 do task.wait(0.1) end
end)]],
	},
}, [[

-- [ElysiumCraft] hand the crafting core the profile functions
CRAFT.init({ current = current, sync = sync, notify = notify, addItem = addItem, save = saveProfile })
]])

-- CharacterLayers
-- WaterSystem: no wading shelf underground (it read caves under high ground as
-- open sea and pushed players up out of them)
patch(RS:FindFirstChild("WaterSystem"), "WaterSystem", {
	{
		"\tlocal p = root.Position\n\tlocal S = Q.Spacing\n",
		"\tlocal p = root.Position\n\tif plr:GetAttribute(\"InCave\") or p.Y < CFG.SeaLevel - 60 then -- [ElysiumCraft] underground: no sea here\n\t\tif shelf then\n\t\t\tshelf.Parent = nil\n\t\tend\n\t\treturn\n\tend\n\tlocal S = Q.Spacing\n",
	},
})

-- WeatherFX: no rain inside caves (drops spawned in the rock above and fell through)
patch(RS:FindFirstChild("WeatherFX"), "WeatherFX", {
	{
		"local function step(dt)\n\tlocal w = WeatherData.current()\n",
		"local function step(dt)\n\tlocal w = WeatherData.current()\n\tlocal lp = Players.LocalPlayer\n\tif lp and lp:GetAttribute(\"InCave\") then -- [ElysiumCraft] no weather underground\n\t\tw = table.clone(w)\n\t\tw.Rain = 0\n\tend\n",
	},
})

patch(RS:FindFirstChild("CharacterLayers"), "CharacterLayers", {
	{
		"\tif o and w and w > 0.001 then\n\t\tcf = cf:Lerp(ANIM.toJoint(joint, o), math.min(w, 1))\n\tend\n",
		[[	if o and w and w > 0.001 then
		cf = cf:Lerp(ANIM.toJoint(joint, o), math.min(w, 1))
	end
	-- [ElysiumCraft] mining / smithing pose (CraftAnim): s.craft[key] = {x, y, z}, s.craftW = weight
	local cp = s.craft and s.craft[key]
	local cw = s.craftW
	if cp and cw and cw > 0.001 then
		cf = cf:Lerp(ANIM.toJoint(joint, cp), math.min(cw, 1))
	end
]],
	},
})

-- ElysiumUI icons
patch(RS:FindFirstChild("ElysiumUI"), "ElysiumUI", {
	{
		'\telseif shape == "loaf" then\n',
		[[	elseif shape == "ore" then -- [ElysiumCraft] crafting icons
		part(Vector2.new(0.5, 0.57), Vector2.new(0.52, 0.38), UI.Color.Muted, 12, 6)
		part(Vector2.new(0.43, 0.48), Vector2.new(0.3, 0.3), UI.Color.Muted, -20, 4)
		for _, p in ipairs({ { 0.4, 0.5 }, { 0.56, 0.6 }, { 0.62, 0.47 }, { 0.47, 0.64 } }) do
			local f = part(Vector2.new(p[1], p[2]), Vector2.new(0.09, 0.09), c, 45)
			UI.new("UIAspectRatioConstraint", { Parent = f })
		end
	elseif shape == "bar" then
		part(Vector2.new(0.5, 0.6), Vector2.new(0.64, 0.22), c, 0, 3)
		part(Vector2.new(0.5, 0.46), Vector2.new(0.5, 0.1), c:Lerp(Color3.new(1, 1, 1), 0.3), 0, 2)
	elseif shape == "gem" then
		local g = part(Vector2.new(0.5, 0.52), Vector2.new(0.36, 0.36), c, 45, def.rough and 6 or nil)
		UI.new("UIAspectRatioConstraint", { Parent = g })
		if not def.rough then UI.stroke(g, c:Lerp(Color3.new(1, 1, 1), 0.5), 1) end
		local shine = part(Vector2.new(0.45, 0.45), Vector2.new(0.08, 0.08), Color3.new(1, 1, 1), 45)
		shine.BackgroundTransparency = 0.4
	elseif shape == "strap" then
		part(Vector2.new(0.5, 0.5), Vector2.new(0.7, 0.12), c, -35, 3)
		part(Vector2.new(0.36, 0.6), Vector2.new(0.12, 0.12), UI.Color.Accent, -35, 2)
	elseif shape == "pick" or shape == "hammer" or shape == "hatchet" or shape == "mace" then
		part(Vector2.new(0.5, 0.56), Vector2.new(0.07, 0.62), UI.Color.Muted, 35, 2)
		if shape == "pick" then
			part(Vector2.new(0.68, 0.31), Vector2.new(0.58, 0.08), c, 35, 3)
		elseif shape == "hammer" then
			part(Vector2.new(0.68, 0.31), Vector2.new(0.32, 0.16), c, 35, 2)
		elseif shape == "hatchet" then
			part(Vector2.new(0.74, 0.37), Vector2.new(0.24, 0.2), c, 35, 4)
		else
			local h = part(Vector2.new(0.68, 0.31), Vector2.new(0.24, 0.24), c, 0, 99)
			UI.new("UIAspectRatioConstraint", { Parent = h })
		end
	elseif shape == "arrowheads" then
		for i = 0, 2 do
			local f = part(Vector2.new(0.3 + i * 0.2, 0.5 + (i == 1 and -0.08 or 0.04)), Vector2.new(0.14, 0.14), c, 45)
			UI.new("UIAspectRatioConstraint", { Parent = f })
		end
	elseif shape == "loaf" then
]],
	},
})

---------------------------------------------------------------------------
-- Crafting framework patches (marked [ElysiumRecipe]; independent of the ones above)
---------------------------------------------------------------------------
local RMARK = "[ElysiumRecipe]"
patch(RS:FindFirstChild("ItemData"), "ItemData (recipes)", {
	{
		"require(data).install(Items, okE and EQ and EQ.Items or nil)",
		"require(data).install(Items, okE and EQ and EQ.Items or nil)\n"
			.. "\t\t-- [ElysiumRecipe] recipe scrolls and graded crafted items (WayfarerHood@Fine)\n"
			.. "\t\tlocal rec = craftFolder:FindFirstChild(\"Recipes\")\n"
			.. "\t\tif rec then require(rec).install(Items) end",
	},
}, nil, RMARK)
patch(SSS:FindFirstChild("GameServer"), "GameServer (recipes)", {
	{
		'local CRAFT = require(game:GetService("ServerScriptService"):WaitForChild("CraftService"))\n',
		'local CRAFT = require(game:GetService("ServerScriptService"):WaitForChild("CraftService"))\n'
			.. '-- [ElysiumRecipe] recipe book: scrolls, component discovery\n'
			.. 'local RECIPES = require(game:GetService("ServerScriptService"):WaitForChild("RecipeService"))\n',
	},
	{
		"\tapplyCarry(player)\nend\n\nlocal function notify(",
		"\tapplyCarry(player)\n\tRECIPES.onInventory(player, c) -- [ElysiumRecipe] first time an item is obtained\nend\n\nlocal function notify(",
	},
	{
		"\tif EQUIP.handles(def) then EQUIP.use(player, list, i) return end -- [ElysiumEquip]\n",
		"\tif EQUIP.handles(def) then EQUIP.use(player, list, i) return end -- [ElysiumEquip]\n"
			.. "\tif def.scroll then RECIPES.useScroll(player, list, i) return end -- [ElysiumRecipe] read a recipe scroll\n",
	},
}, nil, RMARK)

return table.concat(report, "\n")

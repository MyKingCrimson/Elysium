"""Single pieces of gear: who made them, their own name, how worn they are; what metal, grade and armour do in a fight; mending, melting. Goes on top of install_card_deeds.lua.
Build install_card_deeds.lua again only from commit 554a9d16 or together with this set: the two share ProgressionConfig, which now names these cards as working."""
NAME, OUT = 'Gear', 'install_gear.lua'
P = 'roblox/progression/'
SSS, RS, SPS = 'ServerScriptService.', 'ReplicatedStorage.', 'StarterPlayer.StarterPlayerScripts.'
FOLDER = RS + 'Progression.'
T = ' -- [ElysiumGear]'
NEW = [
    (FOLDER + 'GearConfig', 'ModuleScript', P + 'shared/GearConfig.lua'),
    (SSS + 'GearService', 'ModuleScript', P + 'server/GearService.lua'),
    (SSS + 'GearCards', 'ModuleScript', P + 'server/GearCards.lua'),
    (SPS + 'GearClient', 'LocalScript', P + 'client/GearClient.client.lua'),
    (SSS + 'AbilityService', 'ModuleScript', P + 'server/AbilityService.lua'),
    (SSS + 'ProgressionService', 'ModuleScript', P + 'server/ProgressionService.lua'),
    (FOLDER + 'ProgressionConfig', 'ModuleScript', P + 'shared/ProgressionConfig.lua'),
    (FOLDER + 'ProgressionAdmin', 'ModuleScript', P + 'shared/ProgressionAdmin.lua'),
]
CFG = 'require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("GearConfig")) :: any' + T + '\n'
LUA = CFG.replace(' :: any', '')  # for scripts without types
GEAR = 'local GEAR = require(game:GetService("ServerScriptService"):WaitForChild("GearService"))' + T + '\n'
PATCHES = [
    (SSS + 'GameServer', [
        ('local function packList(list)\n', 'local PIECE = ' + LUA + 'local function packList(list)\n'),
        ('out[i] = s and { id = s.id, count = s.count, dur = s.dur } or 0 end -- [ElysiumCraft] tool wear', 'out[i] = s and PIECE.copy(s) or 0 end -- [ElysiumCraft] tool wear [ElysiumGear]'),
        ('and { id = s.id, count = s.count, dur = tonumber(s.dur) } or false -- [ElysiumCraft]', 'and PIECE.copy(s) or false -- [ElysiumCraft] [ElysiumGear]'),
        ('local function carry(c, player)\n', GEAR + 'local function carry(c, player)\n	local lighter = GEAR.lighter(player)' + T + '\n'),
        ('* share(s.id, def) -- [ElysiumJobPerks]\n', '* share(s.id, def) * lighter(s, def) -- [ElysiumJobPerks] [ElysiumGear]\n'),
        ('	load += EQUIP.load(c) -- [ElysiumEquip] worn gear\n', '	load += EQUIP.load(c, GEAR.wornLighter(player, c)) -- [ElysiumEquip] worn gear [ElysiumGear]\n'),
        ('	local load, capacity = carry(c)\n', '	GEAR.publish(player)' + T + '\n	local load, capacity = carry(c, player)\n'),
        ('		if s and not s.dur and math.random() < ITEMS.DeathLoss.Chance then', '		if s and not s.dur and not GEAR.pocketed(player, c, s) and math.random() < ITEMS.DeathLoss.Chance then'),
        ('			table.insert(lost, { id = s.id, count = s.count })\n', '			table.insert(lost, PIECE.copy(s))' + T + '\n'),
        ('EQUIP.init({ current = current, sync = sync, notify = notify })\n', 'EQUIP.init({ current = current, sync = sync, notify = notify })\nGEAR.init({ current = current, sync = sync, notify = notify, refresh = EQUIP.refresh })' + T + '\n'),
        ('			if left > 0 and s and s.id == id then\n', '			if left > 0 and s and s.id == id and not PIECE.named(s) then' + T + ' a piece with its own name is never used up\n'),
        ('			if s and s.id == id then total += s.count end\n', '			if s and s.id == id and not PIECE.named(s) then total += s.count end' + T + '\n'),
    ]),
    (SSS + 'LootService', [
        ('local LootService = {}\n', 'local PIECE = ' + CFG + 'local LootService = {}\n'),
        ('type Slot = { id: string, count: number, dur: number? }', 'type Slot = { id: string, count: number, dur: number?, mk: any?, wear: number? } -- [ElysiumGear]'),
        ('list[i] = { id = s.id, count = s.count, dur = s.dur } end\n', 'list[i] = PIECE.copy(s) end' + T + '\n'),
        ('inv.bag[i] = { id = s.id, count = n, dur = s.dur }\n', 'inv.bag[i] = { id = s.id, count = n, dur = s.dur, mk = s.mk, wear = s.wear }' + T + '\n'),
        ('table.insert(clean, { id = s.id, count = math.floor(s.count), dur = s.dur })\n', 'table.insert(clean, { id = s.id, count = math.floor(s.count), dur = s.dur, mk = s.mk, wear = s.wear })' + T + '\n'),
        ('	local entry: Slot = { id = s.id, count = n, dur = s.dur }\n', '	local entry: Slot = { id = s.id, count = n, dur = s.dur, mk = s.mk, wear = s.wear }' + T + '\n'),
        ('			list[index] = { id = entry.id, count = n, dur = entry.dur }\n', '			list[index] = { id = entry.id, count = n, dur = entry.dur, mk = entry.mk, wear = entry.wear }' + T + '\n'),
    ]),
    (SSS + 'EquipmentService', [
        ('function S.load(c)\n', 'function S.load(c, lighter)' + T + ' lighter: what some worn pieces weigh less on their owner\n'),
        ('	return EQ.weight(c.equipment) * CFG.WornWeightFactor\n', '	return (EQ.weight(c.equipment) - (lighter or 0)) * CFG.WornWeightFactor\n'),
        ('local function changed(player)\n	applyToCharacter(player)\n	api.sync(player) -- inventory (pack and carry weight)\n	S.sync(player)\nend\n', 'local function changed(player)\n	applyToCharacter(player)\n	api.sync(player) -- inventory (pack and carry weight)\n	S.sync(player)\nend\nfunction S.refresh(player)' + T + ' a worn piece changed, not its look: nothing is dressed anew\n	local c, char = api.current(player), player.Character\n	if not c then return end\n	ensure(c)\n	if char then for k, v in pairs(totals(c)) do char:SetAttribute("Gear" .. k, v) end end\n	api.sync(player)\n	S.sync(player)\nend\n'),
        ('	c.equipment[target] = { id = s.id }\n	list[i] = old and { id = old.id, count = 1 } or false\n', '	c.equipment[target] = { id = s.id, mk = s.mk, wear = s.wear }' + T + '\n	list[i] = old and { id = old.id, count = 1, mk = old.mk, wear = old.wear } or false\n'),
        ('				list[i] = { id = e.id, count = 1 }\n', '				list[i] = { id = e.id, count = 1, mk = e.mk, wear = e.wear }' + T + '\n'),
    ]),
    (RS + 'EquipmentData', [
        ('function E.totals(equipment)\n', 'local PIECE = ' + LUA + 'function E.totals(equipment)\n'),
        ('		if def and def.stats then\n			for k, v in pairs(def.stats) do t[k] = (t[k] or 0) + v end\n', '		if def and def.stats then\n			local left = PIECE.strength(worn and worn.wear)' + T + ' worn gear gives less\n			for k, v in pairs(def.stats) do t[k] = (t[k] or 0) + (v > 0 and v * left or v) end\n'),
        ('and { id = e.id, dur = e.dur } or 0 -- [Wardrobe] dur: underarmour wear', 'and PIECE.copy(e) or 0 -- [Wardrobe] dur: underarmour wear [ElysiumGear]'),
        ('and { id = e.id, dur = type(e.dur) == "number" and e.dur or nil } or false -- [Wardrobe]', 'and PIECE.copy(e) or false -- [Wardrobe] [ElysiumGear]'),
    ]),
    (SSS + 'Wardrobe', [
        ('type Piece = { id: string, dur: number }\n', 'type Piece = { id: string, dur: number, mk: any? }\nlocal PIECE = ' + CFG),
        ('table.insert(out, { id = p.id, dur = p.dur }) end\n', 'table.insert(out, { id = p.id, dur = p.dur, mk = PIECE.clean(p.mk) }) end' + T + '\n'),
        ('function Wardrobe.pack(c: Char): { { id: string, dur: number } }\n', 'function Wardrobe.pack(c: Char): { Piece }\n'),
        ('	local out = {}\n	for _, p in ipairs(ensure(c))', '	local out: { Piece } = {}\n	for _, p in ipairs(ensure(c))'),
        ('				table.insert(list, { id = p.id, dur = clampDur(p.dur) })\n', '				table.insert(list, { id = p.id, dur = clampDur(p.dur), mk = PIECE.clean(p.mk) })' + T + '\n'),
        ('math.max(0, before - damage * CFG.WearPerDamage)\n', 'math.max(0, before - damage * CFG.WearPerDamage / PIECE.lasts(worn))' + T + '\n'),
        ('	c.equipment[CFG.Slot] = { id = piece.id, dur = piece.dur }\n', '	c.equipment[CFG.Slot] = { id = piece.id, dur = piece.dur, mk = piece.mk }' + T + '\n'),
        ('list[index] = { id = worn.id, dur = worn.dur or CFG.MaxDurability } else', 'list[index] = { id = worn.id, dur = worn.dur or CFG.MaxDurability, mk = worn.mk } else'),
    ]),
    (SSS + 'CraftService', [
        ('local function lists(c) return { c.inv.bar, c.inv.bag } end\n', 'local function lists(c) return { c.inv.bar, c.inv.bag } end\nlocal PIECE = ' + LUA),
        ('			if s and s.id == id then n += s.count end\n', '			if s and s.id == id and not PIECE.named(s) then n += s.count end' + T + ' a piece with its own name is no material\n'),
        ('			if s and s.id == id then\n				local take = math.min(left, s.count)\n', '			if s and s.id == id and not PIECE.named(s) then' + T + '\n				local take = math.min(left, s.count)\n'),
        ('math.max(0, (slotTable.dur or max) - amount)\n', 'math.max(0, (slotTable.dur or max) - amount / PIECE.lasts(slotTable))' + T + '\n'),
    ]),
    (SSS + 'MarketService', [
        ('local function tradeCount(player, id)\n', 'local PIECE = ' + LUA + 'local function tradeCount(player, id)\n'),
        ('if s and s.id == id and (not s.dur or not (def and D.pickaxeOf(def))) then n += s.count end\n', 'if s and s.id == id and PIECE.sellable(s) and (not s.dur or not (def and D.pickaxeOf(def))) then n += s.count end' + T + '\n'),
        ('			if s and s.id == id and not s.dur then\n', '			if s and s.id == id and not s.dur and PIECE.sellable(s) then' + T + '\n'),
    ]),
    (SSS + 'SmithingService', [
        ('function M.repairQuote(player)\n', GEAR + 'function M.repairQuote(player)\n'),
        ('	return total, list\nend\n\nfunction M.repair(', '	total += GEAR.quote(player, list)' + T + ' weapons and armour\n	return total, list\nend\n\nfunction M.repair('),
        ('	for _, e in ipairs(list) do e.slot.dur = nil end\n	S.sync(player)\n', '	for _, e in ipairs(list) do if e.slot.wear then e.slot.wear = nil else e.slot.dur = nil end end' + T + '\n	GEAR.mended(player)\n'),
    ]),
    (SSS + 'CraftFramework', [
        ('	local boxed = RS.giveOrBox(player, c, run.kind, outId, rec.outputQty)\n', '	local boxed = GEAR.made(player, c, run.kind, rec, outId, rec.outputQty, function() return RS.giveOrBox(player, c, run.kind, outId, rec.outputQty) end)' + T + '\n'),
        ('local active = {} -- [player] = run\n', GEAR + 'local active = {} -- [player] = run\n'),
    ]),
    (SSS + 'BulkService', [
        ('		local boxed = RS.giveOrBox(player, q.c, q.station, outId, rec.outputQty)\n', '		local boxed = GEAR.made(player, q.c, q.station, rec, outId, rec.outputQty, function() return RS.giveOrBox(player, q.c, q.station, outId, rec.outputQty) end)' + T + '\n'),
        ('local queues = {} -- [player] = queue\n', GEAR + 'local queues = {} -- [player] = queue\n'),
    ]),
    (SPS + 'InventoryClient', [
        ('local function tooltipFor(s, container, anchor)\n', 'local PIECE = ' + LUA + 'local function tooltipFor(s, container, anchor)\n'),
        ('	if def.stack > 1 then\n		table.insert(stats, { "Carried"', '	for _, r in ipairs(PIECE.rows(def, s)) do table.insert(stats, r) end' + T + '\n	if def.stack > 1 then\n		table.insert(stats, { "Carried"'),
        ('	UI.showTooltip({\n		title = def.name,\n', '	UI.showTooltip({\n		title = PIECE.title(def, s),' + T + '\n'),
        ('	if id == lastHeldId then return end\n	lastHeldId = id\n', '	local shown = id and id .. "/" .. PIECE.title(def, s) or nil' + T + '\n	if shown == lastHeldId then return end\n	lastHeldId = shown\n'),
        ('	heldTitle.Text = def.name\n', '	heldTitle.Text = PIECE.title(def, s)' + T + '\n'),
        ('heldName.Text = string.upper(def.name)\n', 'heldName.Text = string.upper(PIECE.title(def, s))' + T + '\n'),
        ('local cancelButton = UI.button("Cancel", nil, { LayoutOrder = 4,', 'local lookButton = UI.button("Look closer", nil, { LayoutOrder = 4, Size = UDim2.fromOffset(132, 32), Parent = actions }, "ghost")' + T + '\nUI.selectable(lookButton)\nlocal cancelButton = UI.button("Cancel", nil, { LayoutOrder = 5,'),
        ('		pickedLabel.Text = def and string.upper(def.name) or ""\n', '		pickedLabel.Text = def and string.upper(PIECE.title(def, s)) or ""' + T + '\n'),
        ('		actions.Visible = true\n', '		actions.Visible = true\n		foot.Visible = false' + T + ' the buttons need its place\n'),
        ('		actions.Visible = false\n', '		actions.Visible = false\n		foot.Visible = true' + T + '\n'),
        ('local droppedAt = 0 -- [ElysiumLoot]', 'lookButton.Activated:Connect(function()' + T + '\n	local e = picked\n	if not (e and slotData(e) and _G.GearUI) then return end\n	setOpen(false)\n	_G.GearUI.open(e.container, e.index)\nend)\n\nlocal droppedAt = 0 -- [ElysiumLoot]'),
    ]),
    (SPS + 'EquipmentClient', [
        ('	table.insert(stats, { "Weight", ("%g"):format(def.weight or 0) })\n', '	table.insert(stats, { "Weight", ("%g"):format(def.weight or 0) })\n	local own = equipped and slotId and shownEquipment()[slotId] or nil' + T + '\n	for _, r in ipairs(own and PIECE.rows(def, own) or {}) do table.insert(stats, r) end\n'),
        ('local function tooltipFor(def, anchor, slotId, equipped)\n', 'local PIECE = ' + LUA + 'local function tooltipFor(def, anchor, slotId, equipped)\n'),
    ]),
    (SPS + 'LootClient', [
        ('local function render()\n	clearRows()\n', 'local PIECE = ' + LUA.replace('\n', '\n') + 'local function render()\n	clearRows()\n'),
        ('		frame.ItemName.Text = def and def.name or s.id\n', '		frame.ItemName.Text = def and PIECE.title(def, s) or s.id' + T + '\n'),
    ]),
    (SPS + 'MenuMouse', [
        ('	"ElysiumGroup",', '	"ElysiumGear", "ElysiumGroup",'),
    ]),
    (RS + 'ControlsData', [
        ('		{ text = "Your group: ask people in, leave",', '		{ text = "One piece of gear: mend it, name it, melt it", kb = { "Inventory, pick it, Look closer" }, pad = { "Inventory, pick it, Look closer" } },' + T + '\n		{ text = "Your group: ask people in, leave",'),
    ]),
]

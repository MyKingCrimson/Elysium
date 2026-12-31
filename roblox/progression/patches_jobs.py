"""What job perks change in the live scripts: one small question to JobPerkService at each place. Installed together with cards and abilities (patches_abilities.py).
MiningService fits both the playtest file and the new mining minigame (PR 80)."""
P = 'roblox/progression/'
SSS, SPS = 'ServerScriptService.', 'StarterPlayer.StarterPlayerScripts.'
A = ' -- [ElysiumJobPerks]'
REQ = 'local JOBS = require(game:GetService("ServerScriptService"):WaitForChild("JobPerkService"))' + A + '\n'
NEW = [
    (SSS + 'JobPerkService', 'ModuleScript', P + 'server/JobPerkService.lua'),
    (SPS + 'JobPerkClient', 'LocalScript', P + 'client/JobPerkClient.client.lua'),
]
PATCHES = [
    (SSS + 'GameServer', [
        ('local function carry(c)\n	local load, bagBonus = 0, 0\n', REQ + 'local function carry(c, player)\n	local share = JOBS.weights(player)' + A + ' ore, hides and meat\n	local load, bagBonus = 0, 0\n'),
        ('				load += (def.weight or 0) * s.count\n', '				load += (def.weight or 0) * s.count * share(s.id, def)' + A + '\n'),
        ('	local load, capacity = carry(c)\n	local slow = 0\n', '	local load, capacity = carry(c, player)\n	local slow = 0\n'),
        ('	local load, capacity = carry(c)\n', '	local load, capacity = carry(c, player)\n'),
    ]),
    (SSS + 'MiningService', [
        ('local M = {}\nlocal S, D, C, W\n', 'local M = {}\nlocal S, D, C, W\n' + REQ),
        ('	S.fire(player, "VeinState", vein, "crumble", 3, respawn)\n', '	S.fire(player, "VeinState", vein, "crumble", 3, respawn)\n	JOBS.veinGone(player, vein, function(other) return isDepleted(player, other:GetAttribute("VeinId")) end)' + A + '\n'),
    ]),
    (SSS + 'CraftFramework', [
        ('local F = {}\nlocal S, D, C, RS, SMITH\n', 'local F = {}\nlocal S, D, C, RS, SMITH\n' + REQ),
        ('	return rec, Recipes.inputs(rec, gemId), lvl\n', '	local need = Recipes.inputs(rec, gemId)\n	if JOBS.free(player, rec, F.maxCraftable(player, need) > 0) then' + A + ' Never Empty hands over the materials once a day\n'
         '		local _, c = S.data(player)\n		for id, n in pairs(need) do RS.giveOrBox(player, c, kind, id, n) end\n		S.notify(player, "Never Empty: this one needs no materials.")\n	end\n	return rec, need, lvl\n'),
        ('		score, parts = SMITH.scoreInputs(player, run.plan, inputs)\n', '		score, parts = SMITH.scoreInputs(player, run.plan, JOBS.beats(player, run.plan, inputs))' + A + '\n'),
        ('Random.new():NextNumber() * 2 - 1)\n	end\n', 'Random.new():NextNumber() * 2 - 1)\n		grade = JOBS.grade(player, k.book, rec, grade, C.Smithing.Grades.Order)' + A + '\n	end\n	local used = k.reserved.inputs\n'),
        ('	local boxed = RS.giveOrBox(player, c, run.kind, outId, rec.outputQty)\n', '	local boxed = RS.giveOrBox(player, c, run.kind, outId, rec.outputQty)\n	local coal = JOBS.coal(player, rec, used)' + A + '\n	if coal > 0 then RS.giveOrBox(player, c, run.kind, "Ore_Coal", coal) end\n'),
    ]),
    (SSS + 'BulkService', [
        ('local S, D, C, RS, F\n', 'local S, D, C, RS, F\n' + REQ),
        ('dur = rec.baseCraftTime }', 'dur = rec.baseCraftTime * JOBS.time(player, rec) }' + A),
        ('		local boxed = RS.giveOrBox(player, q.c, q.station, outId, rec.outputQty)\n', '		local boxed = RS.giveOrBox(player, q.c, q.station, outId, rec.outputQty)\n		local coal = JOBS.coal(player, rec, inputs)' + A + '\n		if coal > 0 then RS.giveOrBox(player, q.c, q.station, "Ore_Coal", coal) end\n'),
    ]),
    (SSS + 'HuntingService', [
        ('local function fits(player, adds)\n', REQ + 'local function fits(player, adds)\n'),
        ('	local loot = H.roll(c.id, lvl, knife, c.scorched)\n', '	local loot = JOBS.skin(player, H.roll(c.id, lvl, knife, c.scorched))' + A + '\n'),
    ]),
    (SSS + 'AlchemyServer', [
        ('local function pick(player, siteId)\n', REQ + 'local function pick(player, siteId)\n'),
        ('	mine[site.id] = now() + f.regrow * CFG.Regrow.Mult\n', '	mine[site.id] = now() + JOBS.regrow(player, site.id, f.regrow * CFG.Regrow.Mult)' + A + '\n'
         '	local bloom = JOBS.bloom(player, F, lvl)\n	if bloom and give(player, bloom, 1) == 0 then notify(player, ("Garden of One: a %s grew beside it."):format(F[bloom].name)) end\n'),
    ]),
    (SPS + 'CraftBookClient', [
        ('	elseif missing then why = "You\'re missing materials." end\n', '	elseif missing and not (player:GetAttribute("NeverEmpty") and (rec.category == "Bandages" or rec.category == "Bags")) then why = "You\'re missing materials." end' + A + '\n'),
    ]),
]
_ROOM = '	local room = S.space(player, "Ore_" .. oreId)\n'
EITHER = [(SSS + 'MiningService', [
    ('	local n = 0\n	for _, l in ipairs(lines) do n += l[2] end\n', '	local n = 0\n	for _, l in ipairs(JOBS.vein(player, base + luck, A, s.crits)) do table.insert(lines, l) end' + A + '\n	for _, l in ipairs(lines) do n += l[2] end\n'),
    ('		end\n	end\n' + _ROOM, '		end\n	end\n	for _, l in ipairs(JOBS.vein(player, n, A, s.crits)) do n += l[2] end' + A + '\n' + _ROOM),
])]

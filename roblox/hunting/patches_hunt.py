"""The hunting rework on top of the live scripts. python3 roblox/loot/build_install.py --set hunting:patches_hunt [--dry <folder of live scripts>]
Needs the installer builder of PR 74/81 (UNDO). Every added line carries the mark [ElysiumHunt]."""
NAME, OUT, UNDO, MARK = 'Hunt', 'install_hunt.lua', 'undo_hunt.lua', '[ElysiumHunt]'
RS, SSS, SPS = 'ReplicatedStorage.', 'ServerScriptService.', 'StarterPlayer.StarterPlayerScripts.'
H = ' -- [ElysiumHunt]'
REQ = 'local HUNT = require(script.Parent:WaitForChild("HuntService"))' + H + '\n'
CFG = 'require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("%s"))'
NEW = [('ReplicatedStorage.Hunting', 'Folder', None)] + [(RS + 'Hunting.' + m, 'ModuleScript', 'roblox/hunting/%s/%s.lua' % (d, m)) for d, m in
       [('shared', 'HuntConfig'), ('shared', 'HuntRules'), ('shared', 'BeastMotion'), ('shared', 'BirdMotion'), ('animals', 'DeerRig'), ('animals', 'BoarRig'), ('animals', 'WolfRig'), ('animals', 'HareRig'), ('animals', 'GrouseRig'), ('animals', 'BearRig'), ('client', 'HuntJuice'), ('client', 'HuntView'), ('client', 'HuntHud'), ('client', 'BeastView')]] + [
    (SSS + 'HuntService', 'ModuleScript', 'roblox/hunting/server/HuntService.lua'),
    (SPS + 'HuntClient', 'LocalScript', 'roblox/hunting/client/HuntClient.client.lua')]
NEW = [n for n in NEW if n[2]]
PATCHES = [
    (SSS + 'HuntingService', [
        ('local H = {}\nlocal S -- SkillService\n', REQ + 'local H = {}\nlocal S -- SkillService\n'),
        ('function H.spawn(id, position, zone)\n', 'function H.spawn(id, position, zone, quarry)' + H + '\n	quarry = HUNT.quarry(quarry)\n'),
        ('	local model = MODELS.build(id, def)\n', '	local model = MODELS.build(id, HUNT.dress(id, def, quarry))' + H + ' its own size, coat and age\n'),
        ('	creatures[model] = st\n', '	creatures[model] = st\n	HUNT.born(st, quarry)' + H + '\n'),
        ('	local pos = root.Position\n	local fromHome =', '	if HUNT.minds(st) then return end' + H + ' stalked: it feeds and listens\n	local pos = root.Position\n	local fromHome ='),
        ('			local reach = math.max(3, (def.attack and def.attack.Range or 4) - 1)\n', '			local reach = math.max(3, (def.attack and def.attack.Range or 4) - 1)\n			if HUNT.temper(st, target, dist, reach, t) then return end' + H + ' the boar warns, the wolf circles\n'),
        ('	if not st then return end\n	local r = attacker.char', '	if not st then return end\n	HUNT.hurt(st)' + H + '\n	local r = attacker.char'),
        ('	corpses[model] = c\n', '	corpses[model] = c\n	HUNT.fell(st, c)' + H + '\n'),
        ('	if not fits(player, loot) then\n', '	if not fits(player, HUNT.most(c, loot)) then' + H + ' with what good work may add\n'),
        ('	sessions[player] = s\n	char:SetAttribute', '	sessions[player] = s\n	dur = HUNT.seam(player, s, c)' + H + '\n	char:SetAttribute'),
        ('	S.fire(player, "SkinStart", dur, c.def.name)\n', '	S.fire(player, "SkinStart", dur, c.def.name, HUNT.seamView(s))' + H + '\n'),
        ('				local got = {}\n', '				HUNT.finish(player, cc, s)' + H + ' the count, before the loot is handed over\n				local got = {}\n'),
        ('function H.zones() return zones end\n', 'function H.zones() return zones end\nH.dropTo, H.pick, H.combat, H.playerRoots, H.despawn, H.step = dropTo, pickCreature, combat, playerRoots, despawn, stepCreature' + H + '\nfunction H.session(player) return sessions[player] end' + H + '\n'),
        ('	S.onCreatureDamaged(', '	HUNT.init(H, S)' + H + '\n	S.onCreatureDamaged('),
    ]),
    (SSS + 'SkillServer', [
        ('	elseif action == "cast" then\n', '	elseif action == "hunt" then' + H + ' draw, loose, cut, journal\n		return require(SSS:WaitForChild("HuntService")).request(player, a, b)\n	elseif action == "cast" then\n'),
    ]),
    (SSS + 'SkillService', [
        ('function S.unpackInto(slot, raw)\n', 'do' + H + ' the journal is saved with the skills\n	local pack = S.pack\n	function S.pack(c)\n		local out = pack(c)\n		out.hunt = c.skills and c.skills.hunt\n		return out\n	end\nend\nfunction S.unpackInto(slot, raw)\n'),
        ('	slot.skills = defaults(raw and raw.skills)\n', '	slot.skills = defaults(raw and raw.skills)\n	slot.skills.hunt = ' + CFG % 'HuntRules' + '.book(raw and raw.skills and raw.skills.hunt)' + H + '\n'),
    ]),
    (SSS + 'GameServer', [
        ('	local use = def.use\n	if not use then\n		if s.id == "PathCoin" then\n',
         '	if def.bow then require(script.Parent:WaitForChild("HuntService")).raise(player, def) return end' + H + '\n'
         '	if def.huntBook then require(script.Parent:WaitForChild("HuntService")).openBook(player) return end' + H + '\n'
         '	local use = def.use\n	if not use then\n		if s.id == "PathCoin" then\n'),
    ]),
    (SSS + 'AdminServer', [
        ('	return list\nend\n-- [ElysiumLore] end\n', '''	local hunt = ''' + CFG % 'HuntConfig' + H + ''' a trail before your feet, with any coat
	local animals = require(game:GetService("ReplicatedStorage"):WaitForChild("Skills"):WaitForChild("SkillData")).K
	for _, id in ipairs(animals.CreatureOrder) do
		local sp = hunt.Species[id]
		if sp then
			local name = animals.Creatures[id].name
			table.insert(list, { id = "animal:" .. id, name = name, desc = "A wild animal, standing here." })
			table.insert(list, { id = "hunt:" .. id, name = "Trail: " .. name, desc = "Fresh prints ahead of you, whatever the hour and your level." })
			for i, c in ipairs(sp.coats) do table.insert(list, { id = ("hunt:%s:%d"):format(id, i), name = ("Trail: %s %s"):format(c[2], name), desc = "The same, with this coat at its end." }) end
		end
	end
	return list
end
-- [ElysiumLore] end
'''),
        ('	local kind = opts.kind\n	local n = count(opts.count)\n', '''	local kind = opts.kind
	local n = count(opts.count)
	local hunted = type(kind) == "string" and string.split(kind, ":") or {}''' + H + '''
	if hunted[1] == "hunt" then
		local ok = require(script.Parent:WaitForChild("HuntService")).admin(player, hunted[2], tonumber(hunted[3]))
		return { ok = ok, msg = ok and "Prints lie ahead of you." or "No room for a trail here." }
	elseif hunted[1] == "animal" then
		local made, hook = 0, ServerStorage:FindFirstChild("SkillDebug")
		for i = 1, n do
			local pos = spotFor(player, i, n, 12)
			if pos and hook and hook:Invoke("spawn", hunted[2], pos) then made += 1 end
		end
		return { ok = made > 0, msg = ("Spawned %d."):format(made) }
	end
'''),
    ]),
    (RS + 'Skills.SkillData', [
        ('local D = { K = K }\n', 'local HUNT = ' + CFG % 'HuntConfig' + H + '\nHUNT.extend(K)\nlocal D = { K = K }\n'),
        ('local installed = false\nfunction D.install(itemTable)\n', 'for id, def in pairs(HUNT.items(hex)) do Items[id] = def end' + H + ' bows and the journal\n\nlocal installed = false\nfunction D.install(itemTable)\n'),
    ]),
    (RS + 'Skills.CreatureModels', [
        ('function M.animate(model, state, dt)\n', 'function M.animate(model, state, dt)\n	if require(game:GetService("ReplicatedStorage"):WaitForChild("Hunting"):WaitForChild("BeastView")).animate(model, state, dt) then return end' + H + ' its sculpted body, where one is filed\n'),
        ('				m.Transform = CFrame.Angles(dead and 0.6 or math.sin(state.phase * 2) * 0.06 * (0.3 + amp), 0, 0)\n',
         '''				local mood, view = model:GetAttribute("Mood"), ''' + CFG % 'HuntConfig' + '''.View''' + H + ''' head down to feed, up to listen
				local to = mood == "feed" and view.NeckFeed or mood and view.NeckListen or 0
				state.neck = (state.neck or 0) + (to - (state.neck or 0)) * (1 - math.exp(-view.NeckRate * dt))
				m.Transform = CFrame.Angles(dead and 0.6 or state.neck + math.sin(state.phase * 2) * 0.06 * (0.3 + amp), 0, 0)
'''),
    ]),
    (RS + 'Craft.RecipeConfig', [
        ('R.SmithingCategoryOrder = {', 'for _, row in ipairs(' + CFG % 'HuntConfig' + '.Recipes) do table.insert(R.Crafting, row) end' + H + '\ntable.insert(R.CraftingCategoryOrder, "Hunting")\nR.SmithingCategoryOrder = {'),
    ]),
    (RS + 'ControlsData', [
        ('	{\n		name = "Riding",\n', '''	{
		name = "Hunting",''' + H + '''
		{ text = "Raise or lower the bow: its hotbar key", kb = { "1–9" }, pad = { "Use in the inventory" } },
		{ text = "Draw: hold; let go as the ring closes", kb = { "LMB" }, pad = { K.ButtonR2 } },
		{ text = "Ease the string without a shot", kb = { "RMB" }, pad = { K.ButtonL2 } },
		{ text = "Follow the seam while skinning: press on each point", kb = { "LMB", K.E }, pad = { K.ButtonR2, K.ButtonX } },
	},
	{
		name = "Riding",
'''),
    ]),
    (SPS + 'CombatClient', [
        ('		if p and p.clip.free then wantIK = false end -- the technique gives this hand its own job\n', '		if p and p.clip.free then wantIK = false end -- the technique gives this hand its own job\n		if char:GetAttribute("HuntBow") then wantIK = false end' + H + ' the left hand holds the bow\n'),
    ]),
]

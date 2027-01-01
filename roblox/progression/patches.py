"""Everything the progression system changes in the live scripts: Combat Rating, stats, cards, abilities, job perks and their screens.
Built by roblox/progression/build_install.py. Anchors are checked against the scripts of the playtest file (Dec 31)."""
NAME = 'Progression'
OUT = 'install_progression.lua'
P = 'roblox/progression/'
SSS, RS, SPS = 'ServerScriptService.', 'ReplicatedStorage.', 'StarterPlayer.StarterPlayerScripts.'
FOLDER = RS + 'Progression.'

SHARED = ['ProgressionConfig', 'ProgressionRules', 'ProgressionBuild', 'PerkDeck', 'AbilityDeck', 'JobPerks', 'ProgressionAdmin']
CLIENT = ['ProgressionArt', 'ProgressionKit', 'ProgressionPages', 'ProgressionDraw']
NEW = [(FOLDER + n, 'ModuleScript', P + 'shared/%s.lua' % n) for n in SHARED]
NEW += [(FOLDER + n, 'ModuleScript', P + 'client/%s.lua' % n) for n in CLIENT]
NEW += [
    (SSS + 'ProgressionService', 'ModuleScript', P + 'server/ProgressionService.lua'),
    (SPS + 'ProgressionClient', 'LocalScript', P + 'client/ProgressionClient.client.lua'),
    # taken from the live scripts of Dec 31 and changed as a whole
    (SSS + 'SkillService', 'ModuleScript', 'roblox/skills/SkillService.lua'),
    (SSS + 'SkillTests', 'ModuleScript', 'roblox/skills/SkillTests.lua'),
    (SPS + 'SkillsClient', 'LocalScript', 'roblox/skills/SkillsClient.lua'),
]

TAG = ' -- [ElysiumProgression]'
PATCHES = [
    (SSS + 'GameServer', [
        ('local SKILLS = require(game:GetService("ServerScriptService"):WaitForChild("SkillService"))',
         'local SKILLS = require(game:GetService("ServerScriptService"):WaitForChild("SkillService"))\n'
         'local PROG = SKILLS.PROG -- [ElysiumProgression] ProgressionService: stats, cards, abilities, shared jobs'),
        ('local STORE_NAME = "ElysiumProfiles_v1"',
         '-- [ElysiumProgression] this file saves apart from the main game: see Save in ProgressionConfig before changing it\n'
         'local STORE_NAME = require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("ProgressionConfig")).Save.Store'),
        ('	local out = { version = 1, slots = {} }',
         '	-- [ElysiumProgression] version 2: jobs lie in account (shared by the slots), the fighting build in each slot\n'
         '	local out = { version = 2, slots = {}, account = PROG.packAccount(profile) }'),
        ('				skills = SKILLS.pack(c), -- [ElysiumSkills]',
         '				skills = SKILLS.pack(c), -- [ElysiumSkills]\n				build = c.build,' + TAG),
        ('''			profile.slots[i] = false
		end
	end
	return profile''', '''			profile.slots[i] = false
		end
	end
	PROG.load(profile, raw) -- [ElysiumProgression] moves a version 1 save over
	return profile'''),
        ('''			entry.data = deserialize(raw)
			entry.saving = true''', '''			entry.data = deserialize(raw)
			entry.saving = true
			-- [ElysiumProgression] the save as it was before version 2 is kept once, untouched
			if type(raw) == "table" and (raw.version or 1) < 2 then
				local kept, err = pcall(function()
					store:UpdateAsync(key(player) .. "_v1", function(old) return old == nil and raw or nil end)
				end)
				if not kept then warn("GameServer: no copy of the old save of " .. player.Name .. ": " .. tostring(err)) end
			end'''),
        ('	capacity *= SKILLS.carryMul(c) -- [ElysiumSkills] Strength skill',
         '	local strong, cards = SKILLS.carryMul(c) -- [ElysiumSkills] Strength; [ElysiumProgression] what cards add\n'
         '	capacity = capacity * strong + cards'),
        ('''		c.shattered = true
		c.cracks = 5
''', '''		c.shattered = true
		c.cracks = 5
		PROG.onLost(player, c)''' + TAG + '\n'),
        ('SKILLS.init({ current = current, sync = sync, notify = notify })',
         'SKILLS.init({ current = current, sync = sync, notify = notify,\n'
         '	account = function(player) local e = profiles[player] return e and e.data.account end }) -- [ElysiumProgression]'),
    ]),
    (SSS + 'CraftService', [
        ('''	local before = D.levelForXp(k.xp[skill] or 0)
	k.xp[skill] = math.min(''', '''	local PROG = require(game:GetService("ServerScriptService"):WaitForChild("ProgressionService"))''' + TAG + '''
	amount *= PROG.jobBonus(player, skill)
	local before = D.levelForXp(k.xp[skill] or 0)
	k.xp[skill] = math.min('''),
        ('''	if after > before then
		S.notify(player, ("%s level %d."):format(skill, after))''', '''	if after > before then
		PROG.jobChanged(player)
		S.notify(player, ("%s level %d."):format(skill, after))'''),
    ]),
    (SSS + 'CombatServer', [
        ('	char:SetAttribute("MaxResolve", CFG.MaxResolve)',
         '	if not char:GetAttribute("MaxResolve") then char:SetAttribute("MaxResolve", CFG.MaxResolve) end -- [ElysiumProgression] Endurance may have set it\n'
         '	f.resolve = char:GetAttribute("MaxResolve")\n'
         '	local born = now()\n'
         '	char:GetAttributeChangedSignal("MaxResolve"):Once(function() -- set just after the spawn: start full\n'
         '		if now() - born < 3 and f.state == "idle" then f.resolve = math.max(f.resolve, char:GetAttribute("MaxResolve")) end\n'
         '	end)'),
        ('				f.resolve = math.min(CFG.MaxResolve, f.resolve +',
         '				f.resolve = math.min(char:GetAttribute("MaxResolve") or CFG.MaxResolve, f.resolve +'),
        ('''	local t = now()
	cancelSwing(f, "hit")
	f.chain = 0''', '''	local t = now()
	-- [ElysiumProgression] Willpower shortens being staggered, never the opening a parry earns, nor the flinch that links a string of light blows
	if reaction and reaction ~= "parried" and reaction ~= "flinch" then duration *= f.char:GetAttribute("SkillStunMul") or 1 end
	cancelSwing(f, "hit")
	f.chain = 0'''),
        ('''		send("Dodged", target.char, attacker.char)
''', '''		send("Dodged", target.char, attacker.char)
		if SKILLS.use then skillsCall(SKILLS.use, nil, target, "dodge", attacker) end''' + TAG + '\n'),
        ('''		target.resolve = math.max(0, target.resolve - atk.Poise * B.StaminaPerPoise)
''', '''		target.resolve = math.max(0, target.resolve - atk.Poise * B.StaminaPerPoise)
		if SKILLS.use then skillsCall(SKILLS.use, nil, target, "block", attacker, atk.Poise * B.StaminaPerPoise) end''' + TAG + '\n'),
        ('''			stun(target, B.GuardBreakStun, "Stunned", "guardbreak", dir)
			send("GuardBreak", target.char)
''', '''			stun(target, B.GuardBreakStun, "Stunned", "guardbreak", dir)
			send("GuardBreak", target.char)
			if SKILLS.use then skillsCall(SKILLS.use, nil, attacker, "guard", target) end''' + TAG + '\n'),
    ]),
    (SSS + 'SpellService', [
        ('math.min(mx, m + K.Mana.Regen * step)', 'math.min(mx, m + K.Mana.Regen * (char:GetAttribute("SkillManaReturn") or 1) * step)'),
    ]),
    (SSS + 'SkillServer', [
        ('	if action == "snapshot" then\n		return snapshot(player)',
         '	if S.PROG.handles(action) then return S.PROG.request(player, action, a) -- [ElysiumProgression] stats, cards, abilities, job perks\n'
         '	elseif action == "snapshot" then\n		return snapshot(player)'),
        ('S.setEvent(skillEvent)', 'S.setEvent(skillEvent)\nS.PROG.setPush(S.fire)' + TAG),
    ]),
    (RS + 'Skills.SkillConfig', [
        ('-- Levels 1-99 on the same XP curve as Mining and Smithing (CraftConfig.Skills.Curve).',
         '-- [ElysiumProgression] fighting skills are stats now (Progression.ProgressionConfig); what is left here: the jobs\n'
         '-- Hunting and Alchemy, 1-100 on the curve of Mining and Smithing (CraftConfig.Skills.Curve), weapon levels, combat XP.'),
        ('	Order = { "Strength", "Dexterity", "Magic", "Hunting", "Alchemy" }, -- [ElysiumAlchemy]', '	Order = { "Hunting", "Alchemy" }, -- [ElysiumAlchemy] [ElysiumProgression]'),
        ('	Weapons = { "Light", "Medium", "Heavy" },', '	Weapons = {},'),
        ('	Names = { Light = "Light Weapons",', '	Names = { Combat = "Combat XP", Light = "Light Weapons",'),
        ('	MaxLevel = 99,', '	MaxLevel = 100,'),
        ('	ForgedArmour = { Copper = 1, Iron = 10, Silver = 15, Steel = 20, ColdIron = 30, Gold = 35, Obsidian = 40, CrimsonSteel = 45, Platinum = 50, Mithral = 55, Adamantine = 70 },',
         '	-- [ElysiumProgression] armour is locked by nothing (owner, Dec 31): anyone wears anything, weight is what it costs\n	ForgedArmour = {},'),
        ('''		plate = { skill = "Strength", lvl = 20 }, -- heavy
		mail = { skill = "Strength", lvl = 10 }, -- medium
		leather = { skill = "Dexterity", lvl = 1 }, -- light (tier 1 is ungated; leatherworking tiers raise it)
		robe = { skill = "Magic", lvl = 10 }, -- robes (none exist yet)
''', '		-- none: see ForgedArmour\n'),
    ]),
    (RS + 'ElysiumTheme', [
        ('	Number = { font = "LabelBold", size = 13, color = "Ink" },\n}', '''	Number = { font = "LabelBold", size = 13, color = "Ink" },
	-- [ElysiumProgression] the character window: drawn at 1600 x 900; phone = the size at 844 x 390
	PageTitle = { font = "DisplayBold", size = 24, phone = 18, caps = true, color = "Ink" },
	PageNumber = { font = "LabelBold", size = 46, phone = 24, color = "Ink" },
	LevelNumber = { font = "DisplayBold", size = 76, phone = 46, color = "Ink" },
	ThingName = { font = "Display", size = 30, phone = 21, color = "Ink" },
	ThingNumber = { font = "LabelBold", size = 34, phone = 22, color = "Ink" },
	Points = { font = "DisplayBold", size = 34, phone = 24, color = "Ink" },
	CardName = { font = "Display", size = 26, phone = 17, color = "Ink" },
	StatName = { font = "Display", size = 18, phone = 15, color = "Ink" },
	StatValue = { font = "LabelBold", size = 20, phone = 17, color = "Ink" },
	TileTitle = { font = "Display", size = 17, phone = 14, color = "Ink" },
	TileName = { font = "Display", size = 14, phone = 12, color = "Ink" },
	Fact = { font = "LabelBold", size = 26, phone = 19, color = "Ink" },
	Figure = { font = "LabelBold", size = 18, phone = 14, color = "Ink" },
	Reading = { font = "Body", size = 17, phone = 13, color = "Ink" },
	Soft = { font = "Body", size = 15, phone = 12, color = "InkSoft" },
	Key = { font = "LabelBold", size = 12, phone = 10, caps = true, track = true, color = "InkSoft" },
	Mark = { font = "Label", size = 9, phone = 8, color = "InkFaint" },
}'''),
    ]),
    (RS + 'Craft.CraftConfig', [('	MaxLevel = 99,', '	MaxLevel = 100,' + TAG)]),
    (SPS + 'CraftClient', [('frac = l >= 99 and 1 or', 'frac = l >= C.Skills.MaxLevel and 1 or')]),
    (RS + 'ControlsData', [('{ text = "Skills", kb = { "=J" } }', '{ text = "Character", kb = { "=J" } }')]),
    (SSS + 'AdminServer', [
        ('	level = math.clamp(math.floor(level), 1, 99)\n	local S = service("SkillService")',
         '	level = math.clamp(math.floor(level), 1, 100)\n	local S = service("SkillService")'),
        ('		return hook:Invoke("level", player, id, level) == level\n',
         '		local set = hook:Invoke("level", player, id, level) == level\n		if set and S then S.PROG.jobChanged(player) end' + TAG + '\n		return set\n'),
        ('msg = "Type a level from 1 to 99." }', 'msg = "Type a level from 1 to 100." }'),
        ('format(a.id, math.clamp(math.floor(level), 1, 99)) }\n	elseif op == "vigor" then',
         'format(a.id, math.clamp(math.floor(level), 1, 100)) }\n'
         '	elseif op == "fighter" then -- [ElysiumProgression] rating, stats, cards, abilities (ProgressionService.admin)\n'
         '		local ok, msg = S.PROG.admin(player, tostring(a.op), a.a)\n'
         '		return { ok = ok, msg = msg }\n'
         '	elseif op == "vigor" then'),
        ('''		local hook, n = ServerStorage:FindFirstChild("SetAttributePoints"), tonumber(a.level)
		if not hook or not n or n ~= n then return { ok = false, msg = "That can't be set." } end
		n = math.clamp(math.floor(n), 0, 99)
		return { ok = hook:Invoke(player, "Vigor", n) == true, msg = ("Vigor is %d."):format(n) }''',
         '''		local ok, msg = S.PROG.admin(player, "stat", { id = "Vigor", level = a.level })''' + TAG + '''
		return { ok = ok, msg = msg }'''),
        ('		local level = a.max == true and 99 or 1\n', '		local level = a.max == true and 100 or 1\n'),
        ('		handlers.Stats(player, "vigor", { level = a.max == true and 99 or 0 })\n', '		S.PROG.admin(player, "all", { max = a.max == true })' + TAG + '\n'),
        ('"Every skill is level 99."', '"Every skill is level 100."'),
    ]),
    (SPS + 'AdminClient', [
        ('row(sl, "All skills", nil, "SKILLS, WEAPONS, CRAFTS AND VIGOR AT ONCE", {', 'row(sl, "Everything", nil, "RATING, STATS, WEAPONS AND JOBS AT ONCE", {'),
        ('set(math.clamp(now() + step, 1, 99))', 'set(math.clamp(now() + step, 1, 100))'),
        ('"LEVEL 1 TO 99, TYPE OR STEP"', '"LEVEL 1 TO 100, TYPE OR STEP"'),
        ('		heading("Skills")\n', '		heading("Jobs, shared by all your characters")\n'),
        ('''		local vigor = {}
		for _, n in ipairs({ 0, 25, 50, 99 }) do table.insert(vigor, { text = tostring(n), width = 48, onClick = function() call("Stats", "vigor", { level = n }) end }) end
		row(sl, "Vigor", nil, "CARRY WEIGHT AND BREATH UNDER WATER", vigor, nextO())
		heading("Crafts")
''', '		-- crafts are jobs like the rest\n'),
        ('''		heading("Weapon classes")
		for _, id in ipairs(K.Skills.Weapons) do levelRow("skill", id, K.Skills.Names[id] or id, id .. "Level", same) end
''', '		-- the weapon classes are stats now: tab Fighter\n'),
        ('''	end -- [ElysiumStats] end
	showTab("Items")''', '''	end -- [ElysiumStats] end
	-- [ElysiumProgression] rating, stats, hands and every card and ability of the decks, by themselves
	local progression = game:GetService("ReplicatedStorage"):FindFirstChild("Progression")
	if progression then
		local fl = scroller(addTab("Fighter", 2), { Size = UDim2.fromScale(1, 1) })
		require(progression:WaitForChild("ProgressionAdmin")).build({
			player = player, list = fl, row = row, textBox = textBox, call = call,
			heading = function(text, at) label(string.upper(text), 13, C.WineOnSurface, UI.Font.LabelBold, fl, { LayoutOrder = at, Size = UDim2.new(1, 0, 0, 24) }) end,
		})
	end
	showTab("Items")'''),
    ]),
]

"""What using abilities changes in the live scripts, on top of patches_cards.py. AbilityService answers through the same card(...) calls as the cards."""
import importlib.util, pathlib
_s = importlib.util.spec_from_file_location('cards', pathlib.Path(__file__).with_name('patches_cards.py')); K = importlib.util.module_from_spec(_s); _s.loader.exec_module(K)
SSS, RS, SPS, P = K.SSS, K.RS, K.SPS, K.P
T = ' -- [ElysiumAbilities]'
COMBAT = [
    ('''	if ok and res then CARDS = res elseif not ok then warn("[ElysiumCards] " .. tostring(res)) end
end
local function card(name, fallback, ...)
	if not CARDS then return fallback end
	return skillsCall(CARDS[name], fallback, ...)
end
''', '''	if ok and res then CARDS = res elseif not ok then warn("[ElysiumCards] " .. tostring(res)) end
end
-- [ElysiumAbilities] AbilityService stands before the cards: every question below is answered by both
local ABILITIES
do
	local mod = CARDS and ServerScriptService:FindFirstChild("AbilityService")
	local ok, res = pcall(function() return mod and require(mod) end)
	if ok and res then ABILITIES = res elseif not ok then warn("[ElysiumAbilities] " .. tostring(res)) end
end
local asked = ABILITIES and ABILITIES.over(CARDS) or CARDS
local function card(name, fallback, ...)
	local fn = asked and asked[name]
	if not fn then return fallback end
	return skillsCall(fn, fallback, ...)
end
'''),
    # a light hit sets a charging spell back, it does not break it
    ('	duration = card("stunFor", duration, f, duration, reaction)', '	if f.state == "casting" and reaction == "flinch" and card("setBack", false, f) then return end' + T + '\n	duration = card("stunFor", duration, f, duration, reaction)'),
    # one hit
    ('	local P, B = ACFG.Parry, ACFG.Block\n	local tdef = WEAPONS[target.weapon] or {}\n	-- PARRY', '	if card("caught", false, target, attacker, a) then return end' + T + ' someone stood ready for this blow\n	local P, B = ACFG.Parry, ACFG.Block\n	local tdef = WEAPONS[target.weapon] or {}\n	-- PARRY'),
    ('	if target.parryAt and not target.customWeapon then\n', '	if target.parryAt and not target.customWeapon and not a.dodgeOnly then' + T + '\n'),
    ('			if damagePoise(attacker, P.PoiseDamage) then\n', '			if a.done then a.done(target, "parried") end' + T + '\n			if a.parried and a.parried(target) then return end -- thrown from afar: nobody is left open\n			if damagePoise(attacker, P.PoiseDamage) then\n'),
    ('		card("blocked", nil, target, attacker)\n', '		card("blocked", nil, target, attacker)\n		if a.done then a.done(target, "blocked") end' + T + '\n'),
    ('		if a.creature then struck:Fire(attacker.char, target.char, a.creature, "dodged") end\n', '		if a.creature then struck:Fire(attacker.char, target.char, a.creature, "dodged") end\n		if a.done then a.done(target, "dodged") end' + T + '\n'),
    ('	if a.creature then struck:Fire(attacker.char, target.char, a.creature, "hit") end\n', '	if a.creature then struck:Fire(attacker.char, target.char, a.creature, "hit") end\n	if a.done then a.done(target, "hit") end' + T + '\n'),
    ('			reaction = "armor"\n		elseif move and move.knockdown and not target.noKnockdown and card(', '			reaction = "armor"\n		elseif a.react then' + T + ' an ability says itself what it does to a body\n			reaction = a.react(target, dir)\n		elseif move and move.knockdown and not target.noKnockdown and card('),
    # block, parry, dodge and feint give up a spell that is still charging
    ('	elseif action == "Feint" then\n		feint(f)\n', '	elseif action == "Feint" then\n		if not card("drop", false, f) then feint(f) end' + T + '\n'),
    ('		f.blockHeld = true\n		blockStart(f)\n', '		f.blockHeld = true\n		card("drop", false, f)' + T + '\n		blockStart(f)\n'),
    ('	elseif action == "Dodge" then\n		dodge(f, arg, arg2)\n', '	elseif action == "Dodge" then\n		card("drop", false, f)' + T + '\n		dodge(f, arg, arg2)\n'),
    ('''---------------------------------------------------------------------------
-- The frame loop
---------------------------------------------------------------------------
''', '''-- [ElysiumAbilities] what AbilityService may do here
if ABILITIES then
	ABILITIES.bind({
		now = now, foe = canHit, push = push, damagePoise = damagePoise, speed = updateSpeed, idle = toIdle, airborne = airborne, knockdown = knockdown,
		of = function(char) return fighters[char] end,
		each = function(fn) for _, f in pairs(fighters) do if f.char.Parent and f.state ~= "dead" then fn(f) end end end,
		hit = function(f, g, a) queueHit(f, g, a, 0) end,
		stun = function(f, seconds, reaction, dir) stun(f, seconds, "Stunned", reaction, dir.Magnitude > 0.1 and dir.Unit or nil) end,
		hurt = function(f, amount, by, atk) if f.char.Parent and f.state ~= "dead" and f.state ~= "downed" then applyDamage(f, amount, by, atk) end end,
		raise = function(f, health)
			if f.state ~= "downed" then return end
			f.stateUntil, f.stateNext = nil, nil
			f.hum.Health, f.poise, f.state = health, CFG.MaxPoise, "knockdown"
			getUp(f)
		end,
		-- a fighter busy with an ability: no swing, no guard, no dodge until idle
		state = function(f, name)
			cancelSwing(f, "cast")
			f.chain, f.buffered, f.stateUntil, f.stateNext = 0, nil, nil, nil
			setState(f, name)
			updateSpeed(f)
		end,
		-- the body shows a swing of the weapon in hand, timed so that it strikes when the sign ends
		motion = function(f, slot, seconds)
			local set, wdef = movesetOf(f), styledWeapon(f)
			local move = set and wdef and MOVESETS.move(set, slot, 1)
			if not move then return end
			local clip = MOVESETS.clip(f.weapon, wdef, set, move)
			local rate = clip.startup / FPS / seconds
			setTell(f, legacyKind(move.kind), seconds)
			send("Swing", f.char, f.weapon, legacyKind(move.kind), 1, seconds, clip.recovery / FPS / rate, { set = set.id, move = move.id, rate = rate, slot = slot, ability = true })
		end,
		say = function(f, words) if f.player and SKILLS.notify then SKILLS.notify(f.player, words) end end,
	})
	ABILITIES.start()
end

---------------------------------------------------------------------------
-- The frame loop
---------------------------------------------------------------------------
'''),
]
# places that differ between the playtest file and PR 53
COMBAT_EITHER = [
    [('				stun(attacker, P.Stagger, "Stunned", "parried", -dir)\n', '				stun(attacker, P.Stagger + (a.longer or 0), "Stunned", "parried", -dir)' + T + '\n'),
     ('				stun(attacker, math.max(P.Stagger, own), "Stunned", "parried", -dir)\n', '				stun(attacker, math.max(P.Stagger, own) + (a.longer or 0), "Stunned", "parried", -dir)' + T + '\n')],
    [('	if target.blocking and th >= target.blockFrom and facing(target, attacker, B.Arc) then\n', '	if target.blocking and th >= target.blockFrom and not a.unblockable and (facing(target, attacker, B.Arc) or card("wideGuard", false, target)) then' + T + '\n'),
     ('	if target.blocking and th >= (target.parryAt or target.blockFrom) and facing(target, attacker, B.Arc) then\n', '	if target.blocking and th >= (target.parryAt or target.blockFrom) and not a.unblockable and (facing(target, attacker, B.Arc) or card("wideGuard", false, target)) then' + T + '\n')],
    # an ability can make a dodge shorter
    [("CLIPS.track(ACFG.Dash.Curve, u0)) * def.dist\n", "CLIPS.track(ACFG.Dash.Curve, u0)) * def.dist * (f.char:GetAttribute(\"Heavier\") and 0.75 or 1)" + T + "\n"),
     ("CLIPS.track(ACFG.Dash.Curve, u0)) * def.dist * (f.char:GetAttribute(\"DashMul\") or 1)\n", "CLIPS.track(ACFG.Dash.Curve, u0)) * def.dist * (f.char:GetAttribute(\"DashMul\") or 1) * (f.char:GetAttribute(\"Heavier\") and 0.75 or 1)" + T + "\n")],
    # the parry window of a spell
    [('card("parryFrames", P.Window, target, P.Window + ', 'card("parryFrames", P.Window, target, (a.frames or P.Window) + '),
     ('card("parryFrames", P.Window, target, (target.parryFrames or P.Window) + ', 'card("parryFrames", P.Window, target, (a.frames or target.parryFrames or P.Window) + ')],
]

A = ' -- [ElysiumAbilities]'
CC, CD = SPS + 'CombatClient', RS + 'ControlsData'
OTHERS = [
    (CC, [
        # an ability can make a dodge shorter; the server moves the same share
        ('		local def = d.def\n		local frame = (t - d.t0) * FPS\n', '		local def = d.def\n		local reach = def.dist * (char:GetAttribute("Heavier") and 0.75 or 1)' + A + '\n		local frame = (t - d.t0) * FPS\n'),
        ('			add += d.dir * ((s - d.last) * def.dist)\n', '			add += d.dir * ((s - d.last) * reach)\n'),
        # a blow that a card lets wait: the key is told to the server, and everyone sees the weapon stop
        ('		act("Light")\n	elseif input.UserInputType == Enum.UserInputType.MouseButton2', '		act("Light", true)' + A + '\n	elseif input.UserInputType == Enum.UserInputType.MouseButton2'),
        ('UserInputService.InputEnded:Connect(function(input)\n	if input.KeyCode == Enum.KeyCode.F then\n', 'UserInputService.InputEnded:Connect(function(input)\n	if input.UserInputType == Enum.UserInputType.MouseButton1 then remote:FireServer("LightRelease") end' + A + '\n	if input.KeyCode == Enum.KeyCode.F then\n'),
        ('	if action == "Light" or action == "Skill" then\n		act(action)\n', '	if action == "Light" or action == "Skill" then\n		act(action)\n	elseif action == "LightHold" then' + A + '\n		act("Light", true)\n	elseif action == "LightRelease" then\n		remote:FireServer("LightRelease")\n'),
        ('handlers.Charge = function(char, holding)\n', 'handlers.Charge = function(char, holding, _, at)' + A + ' at: the frame a card holds the blow at\n'),
        ('	if not (p and p.kind == "attack" and p.clip.marks.ChargeAt) or char == player.Character then return end\n	local t = clock()\n	if holding then\n		p.holdAt = p.clip.marks.ChargeAt\n',
         '	if not (p and p.kind == "attack") then return end\n	if not (at or p.cardHold) and (not p.clip.marks.ChargeAt or char == player.Character) then return end\n	local t = clock()\n	if holding then\n		p.holdAt = at and math.max(at, math.min(frameOf(p, t), p.clip.marks.HitStart - 1)) or p.clip.marks.ChargeAt\n		p.cardHold = at ~= nil\n'),
        ('phase == "idle" or phase == "dash")\n', '(phase == "idle" or phase == "dash") and not char:GetAttribute("NoJump"))' + A + '\n'),
    ]),
    # notices and the bar of a used item stood over the ability slots: they go above them and above the waiting card
    (SPS + 'HUDClient', [
        ('	Name = "Notice",\n	AnchorPoint = Vector2.new(0.5, 1),\n	Position = UDim2.new(0.5, 0, 1, -128),\n', '	Name = "Notice",\n	AnchorPoint = Vector2.new(0.5, 1),\n	Position = UDim2.new(0.5, 0, 1, -256),' + T + ' above the ability slots and the waiting card\n'),
        ('	Position = UDim2.new(0.5, 0, 1, -170),\n', '	Position = UDim2.new(0.5, 0, 1, -296),' + T + '\n'),
    ]),
    (SPS + 'ControlsClient', [
        ('touchButton("Strike", 140, Vector2.new(-360, -150), function() act("Light") end, nil, true)\n', 'touchButton("Strike", 140, Vector2.new(-360, -150), function() act("LightHold") end, function() act("LightRelease") end, true)' + A + '\n'),
        ('	if k == K.ButtonR1 then\n		act("Light")\n', '	if k == K.ButtonR1 then\n		act("LightHold")' + A + '\n'),
        ('-- X is also the prompt button:', 'UserInputService.InputEnded:Connect(function(input) if input.KeyCode == K.ButtonR1 then act("LightRelease") end end)' + A + '\n-- X is also the prompt button:'),
    ]),
    (SSS + 'LimbService', [
        ('t - st.lastHit >= LIMB.CFG.RegenDelay\n', 't - st.lastHit >= LIMB.CFG.RegenDelay * (char:GetAttribute("WoundCloseMul") or 1)' + A + '\n'),
    ]),
    (SSS + 'GameServer', [
        ('	elseif load > capacity then\n		slow = ITEMS.Carry.Slow\n', '	elseif load > capacity * (char:GetAttribute("CarryGrace") or 1) then' + A + '\n		slow = ITEMS.Carry.Slow\n'),
    ]),
    (SSS + 'EquipmentService', [
        ('	for k, v in pairs(totals(c)) do char:SetAttribute("Gear" .. k, v) end\n', '''	for k, v in pairs(totals(c)) do char:SetAttribute("Gear" .. k, v) end
	local plate = 0''' + A + ''' what the poise cards count
	for slot, worn in pairs(c.equipment) do
		local def = worn and DEF[worn.id]
		if def and def.look and def.look.style == "plate" and slot ~= "Underarmor" then plate += 1 end
	end
	char:SetAttribute("WornPlate", plate)
	char:SetAttribute("BareChest", not c.equipment.Chest and true or nil)
'''),
    ]),
    (RS + 'Diving.DiveRules', [
        ('	squeezed: number, -- studs too deep\n}\n', '	squeezed: number, -- studs too deep\n	lungs: number?,' + A + ' a card makes the breath last longer\n}\n'),
        ('	local most = math.min(B.Most, B.Full + s.vigor * B.PerVigor)\n', '	local most = math.min(B.Most, B.Full + s.vigor * B.PerVigor) * (s.lungs or 1)' + A + '\n'),
    ]),
    (SSS + 'DiveService', [
        ('	divers[player] = made\n', '	made.rules.lungs = char:GetAttribute("LungsMul")' + A + '\n	made.rules.breath = Rules.full(made.rules)\n	divers[player] = made\n'),
        ('		local s = d.rules\n		remote:FireClient(player, "state", {\n', '		local s = d.rules\n		s.lungs = d.char:GetAttribute("LungsMul")' + A + '\n		remote:FireClient(player, "state", {\n			lungs = s.lungs,\n'),
    ]),
    (RS + 'Diving.DiveClient', [
        ('a.breath, a.cold, a.greased, a.wort, a.vigor\n', 'a.breath, a.cold, a.greased, a.wort, a.vigor\n		rules.lungs = a.lungs' + A + '\n'),
    ]),
    (SPS + 'ParkourClient', [
        ('	if not climbed then\n		local hit = ray(pos, look * CFG.Climb.Reach)\n', '	if not climbed and not (char and char:GetAttribute("Heavier")) then' + A + '\n		local hit = ray(pos, look * CFG.Climb.Reach)\n'),
    ]),
    (SPS + 'MagicClient', [
        ('	if UI.anyOverlay() or player:GetAttribute("CharacterName") == nil then return false end\n', '	if UI.anyOverlay() or player:GetAttribute("CharacterName") == nil then return false end\n	if player:GetAttribute("SupportSlot") ~= nil then return false end' + A + ' the key belongs to the ability in the support slot\n'),
    ]),
    (CD, [
        ('		{ text = "Ember Bolt", kb = { spellKey("EmberBolt") or K.Z } },\n', '		{ text = "Abilities in your slots 1 to 4 and 6: hold a spell to charge it, let go to cast (gamepad: with LT)", kb = { K.Z, K.V, K.G, K.LeftAlt, K.U }, pad = { K.ButtonX, K.ButtonB, K.ButtonR1, K.ButtonA, K.ButtonL1 }, hud = "Abilities" },' + A + '\n'),
        ('		{ text = "Mend: close wounds and set broken limbs (you or the ally you face)"', '		{ text = "The ability in your support slot; while it is empty, Mend: close wounds and set broken limbs (you or the ally you face)"'),
        ('		{ text = "Aegis (shield)", kb = { spellKey("Aegis") or "=V" } },\n', ''),
        ('[K.LeftControl] = "Ctrl",', '[K.LeftControl] = "Ctrl", [K.LeftAlt] = "Alt",'),
    ]),
    (SSS + 'SpellService', [
        ('(char:GetAttribute("SkillManaReturn") or 1) * step)', '(char:GetAttribute("SkillManaReturn") or 1) * (tonumber(char:GetAttribute("ManaSlow")) or 1) * step)'),
    ]),
    (SSS + 'SkillServer', [
        ('		if type(a) ~= "string" then return false end\n', '		if type(a) ~= "string" or not table.find(K.Spells.Order, a) then return false end' + A + ' the old test spells are abilities now\n'),
    ]),
    (RS + 'Skills.SkillConfig', [
        ('	Order = { "EmberBolt", "Mend", "Aegis" },', '	Order = { "Mend" },' + A + ' Ember Bolt and Aegis below are only for the self-tests; players draw abilities'),
    ]),
]
# one installer for cards, abilities and job perks
NAME, OUT = 'Abilities', 'install_abilities.lua'
def _merge(*sets):
    out = {}
    for ps in sets:
        for path, hunks in ps: out.setdefault(path, []).extend(hunks)
    return list(out.items())
_j = importlib.util.spec_from_file_location('jobs', pathlib.Path(__file__).with_name('patches_jobs.py')); J = importlib.util.module_from_spec(_j); _j.loader.exec_module(J)
_w = importlib.util.spec_from_file_location('world', pathlib.Path(__file__).with_name('patches_world.py')); W = importlib.util.module_from_spec(_w); _w.loader.exec_module(W)
PATCHES = _merge(K.PATCHES, W.PATCHES, [(SSS + 'CombatServer', COMBAT)], OTHERS, J.PATCHES)
EITHER = K.EITHER + [(SSS + 'CombatServer', alts) for alts in COMBAT_EITHER] + J.EITHER
NEW = K.NEW + W.NEW + J.NEW + [
    (K.FOLDER + 'ProgressionBuild', 'ModuleScript', P + 'shared/ProgressionBuild.lua'),
    (SSS + 'AbilityService', 'ModuleScript', P + 'server/AbilityService.lua'),
    (SSS + 'AbilityDeeds', 'ModuleScript', P + 'server/AbilityDeeds.lua'),
    (K.FOLDER + 'AbilityFX', 'ModuleScript', P + 'client/AbilityFX.lua'),
    (K.FOLDER + 'ProgressionKit', 'ModuleScript', P + 'client/ProgressionKit.lua'),
    (K.FOLDER + 'ProgressionPages', 'ModuleScript', P + 'client/ProgressionPages.lua'),
    (K.FOLDER + 'PerkDeck', 'ModuleScript', P + 'shared/PerkDeck.lua'),
    (SPS + 'AbilityClient', 'LocalScript', P + 'client/AbilityClient.client.lua'),
    (SPS + 'SkillsClient', 'LocalScript', 'roblox/skills/SkillsClient.lua'),
]

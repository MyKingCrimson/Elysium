"""The perk cards you use yourself, and the capstones, mixed cards and weapon cards that were still missing (CardDeeds). Goes on top of install_abilities.lua,
which is in the playtest file since Jan 1. Every anchor fits both that file and the combat thread's joined scripts (PR 53), in either order."""
NAME, OUT = 'Card deeds', 'install_card_deeds.lua'
P = 'roblox/progression/'
SSS, RS, SPS = 'ServerScriptService.', 'ReplicatedStorage.', 'StarterPlayer.StarterPlayerScripts.'
FOLDER = RS + 'Progression.'
T = ' -- [ElysiumDeeds]'
NEW = [
    (SSS + 'CardDeeds', 'ModuleScript', P + 'server/CardDeeds.lua'),
    (SSS + 'CardEffects', 'ModuleScript', P + 'server/CardEffects.lua'),
    (SSS + 'AbilityService', 'ModuleScript', P + 'server/AbilityService.lua'),
    (SSS + 'ProgressionService', 'ModuleScript', P + 'server/ProgressionService.lua'),
    (SSS + 'SkillService', 'ModuleScript', 'roblox/skills/SkillService.lua'),
    (FOLDER + 'ProgressionConfig', 'ModuleScript', P + 'shared/ProgressionConfig.lua'),
    (FOLDER + 'ProgressionBuild', 'ModuleScript', P + 'shared/ProgressionBuild.lua'),
    (FOLDER + 'AbilityFX', 'ModuleScript', P + 'client/AbilityFX.lua'),
    (SPS + 'AbilityClient', 'LocalScript', P + 'client/AbilityClient.client.lua'),
    (SPS + 'CardClient', 'LocalScript', P + 'client/CardClient.client.lua'),
    (SPS + 'CardKeyClient', 'LocalScript', P + 'client/CardKeyClient.client.lua'),
]
def _bandage(what):
    return ('hum.Health = math.min(hum.MaxHealth, hum.Health + %s)\n' % what,
            'if not CARDS.medicine(char, %s, function(n) if hum.Health > 0 then hum.Health = math.min(hum.MaxHealth, hum.Health + n) end end) then hum.Health = math.min(hum.MaxHealth, hum.Health + %s) end%s\n' % (what, what, T))
PATCHES = [
    (SSS + 'CombatServer', [
        # Quicker Still
        ('	if not a or f.state ~= "windup" or a.kind ~= "light" or a.simple then return end\n', '	if not a or f.state ~= "windup" or a.kind ~= "light" and not card("feintable", false, f, a) or a.simple then return end' + T + '\n'),
        # Past the Limit
        ('		if f.heavyHeld and (t - a.chargeT0) * FPS < a.move.charge.max then return end\n', '		if f.heavyHeld and (t - a.chargeT0) * FPS < a.move.charge.max + card("chargeMore", 0, f) then return end' + T + '\n'),
        # Turn With It, Full Load
        ('	if t < f.dodgeReadyAt or not card("canDodge", true, f) then return false end -- [ElysiumCards]\n', '	if t < f.dodgeReadyAt or not card("canDodge", true, f) then return false end -- [ElysiumCards]\n'
         '	if f.atk and f.atk.charging and card("turnWith", false, f, f.root.CFrame.LookVector * fwd + f.root.CFrame.RightVector * side, ACFG.Dash.Kinds.roll.cost) then' + T + ' the raised blow stays raised\n		f.dodgeReadyAt = t + ACFG.Dash.Cooldown\n		return true\n	end\n'),
        ('	local kind = dashKind(f, fwd, side)\n', '	local kind = dashKind(f, fwd, side)\n	kind = card("dashKind", kind, f, kind)' + T + '\n'),
        ('	f.dash = { kind = kind, def = def, t0 = t, dir = dir, from = f.root.Position, bumped = {} }\n', '	f.dash = { kind = kind, def = def, t0 = t, dir = dir, from = f.root.Position, bumped = {} }\n	card("dashed", nil, f)' + T + '\n'),
        # Pommel Strike, Belt Grab
        ('		card("drop", false, f) -- [ElysiumAbilities]\n		blockStart(f)\n', '		card("drop", false, f) -- [ElysiumAbilities]\n		if card("guardKey", false, f) then return end' + T + ' the key struck with the hilt\n		blockStart(f)\n'),
        # Come Back Here: a thrown weapon can't be drawn
        ('	if f.weapon == name then return true end\n', '	if f.weapon == name then return true end\n	if not card("canHold", true, f, name) then return false end' + T + '\n'),
        # what the cards may do here
        ('		of = function(char) return fighters[char] end,\n', '''		of = function(char) return fighters[char] end,
		-- [ElysiumDeeds] a weapon in the hand, a shield gone for a while, the numbers of the heavy blow
		hold = function(f, name) equip(f, name) end,
		shield = function(f, on)
			local off = f.char:FindFirstChild("OffHandWeapon")
			if on then giveWeapon(f.char, f.weapon) elseif off then off:Destroy() end
		end,
		heavy = function(f)
			local set, wdef = movesetOf(f), styledWeapon(f)
			local move = set and wdef and MOVESETS.move(set, "Heavy", 1)
			return move and MOVESETS.attackOf(wdef, move)
		end,
'''),
    ]),
    (SPS + 'CombatClient', [
        ('(t - p.holdT0) * FPS >= clip.charge.max) then\n', '(t - p.holdT0) * FPS >= clip.charge.max + (r.char:GetAttribute("ChargeMore") or 0)) then' + T + '\n'),
    ]),
    (SSS + 'GameServer', [
        ('	if char:GetAttribute("CarrySlow") ~= slow then char:SetAttribute("CarrySlow", slow) end\n', '	if char:GetAttribute("CarrySlow") ~= slow then char:SetAttribute("CarrySlow", slow) end\n	char:SetAttribute("Load", math.floor(load / math.max(1, capacity) * 100) / 100)' + T + '\n'),
        _bandage('use.heal'), _bandage('per'),
    ]),
    (RS + 'ControlsData', [
        ('		{ text = "The ability in your support slot; while it is empty,', '		{ text = "The cards you use yourself: tap for the chosen one, hold for the next (gamepad: with LT)", kb = { K.Tab }, pad = { K.ButtonY, K.DPadRight } },' + T + '\n		{ text = "The ability in your support slot; while it is empty,'),
    ]),
]
EITHER = []

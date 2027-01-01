"""DELIVERED as it stands: do not build it again, its scripts now ask for those of patches_field.py. Camps with a fire and the cards that need one, on top of everything of install_body.lua (it holds that whole piece, so either of them may run first). Goes LAST of the progression installers, and once more whenever another of them runs again."""
NAME, OUT = 'Camp', 'install_camp.lua'
P = 'roblox/progression/'
SSS, RS, SPS = 'ServerScriptService.', 'ReplicatedStorage.', 'StarterPlayer.StarterPlayerScripts.'
FOLDER = RS + 'Progression.'
T = ' -- [ElysiumBody]'
NEW = [
    (FOLDER + 'BodyConfig', 'ModuleScript', P + 'shared/BodyConfig.lua'),
    (FOLDER + 'StancePoses', 'ModuleScript', P + 'shared/StancePoses.lua'),
    (SSS + 'StanceService', 'ModuleScript', P + 'server/StanceService.lua'),
    (SSS + 'FearService', 'ModuleScript', P + 'server/FearService.lua'),
    (SSS + 'StaminaService', 'ModuleScript', P + 'server/StaminaService.lua'),
    (FOLDER + 'CampConfig', 'ModuleScript', P + 'shared/CampConfig.lua'),
    (SSS + 'CampModels', 'ModuleScript', P + 'server/CampModels.lua'),
    (SSS + 'CampService', 'ModuleScript', P + 'server/CampService.lua'),
    (SSS + 'GearService', 'ModuleScript', P + 'server/GearService.lua'),
    (FOLDER + 'ProgressionBuild', 'ModuleScript', P + 'shared/ProgressionBuild.lua'),
    (SPS + 'BodyClient', 'LocalScript', P + 'client/BodyClient.client.lua'),
    (SSS + 'AbilityService', 'ModuleScript', P + 'server/AbilityService.lua'),
    (SSS + 'CardEffects', 'ModuleScript', P + 'server/CardEffects.lua'),
    (SSS + 'ProgressionService', 'ModuleScript', P + 'server/ProgressionService.lua'),
    (SPS + 'AbilityClient', 'LocalScript', P + 'client/AbilityClient.client.lua'),
    (FOLDER + 'PerkDeck', 'ModuleScript', P + 'shared/PerkDeck.lua'),
    (FOLDER + 'ProgressionConfig', 'ModuleScript', P + 'shared/ProgressionConfig.lua'),
    (FOLDER + 'ProgressionAdmin', 'ModuleScript', P + 'shared/ProgressionAdmin.lua'),
]
PATCHES = [
    (SSS + 'CombatServer', [
        ('		f.hum.WalkSpeed = 0\n	elseif f.blocking then\n', '		f.hum.WalkSpeed = s == "downed" and card("crawl", 0, f) or 0' + T + '\n	elseif f.blocking then\n'),
        ('	send("React", f.char, "downed", CFG.DownedTime)\n	after(f, CFG.DownedTime, function()\n', '	local lies = card("downTime", CFG.DownedTime, f, CFG.DownedTime)' + T + '\n	send("React", f.char, "downed", lies)\n	after(f, lies, function()\n'),
    ]),
    (SSS + 'CreatureService', [
        ('		if far < least then best, least = player.Character, far end\n', '		local seen = far / (player.Character and tonumber(player.Character:GetAttribute("Notice")) or 1)' + T + ' who crouches is noticed later\n		if far < least and seen < within then best, least = player.Character, far end\n'),
    ]),
    (SSS + 'HuntingService', [
        ('		if d < radius and (not bd or d < bd) and not (st and cowed(st, r)) then best, bd = r, d end\n', '		local char = r.root.Parent' + T + ' who crouches is noticed later\n		local seen = d / (char and tonumber(char:GetAttribute("NoticeWild")) or 1)\n		if seen < radius and (not bd or d < bd) and not (st and cowed(st, r)) then best, bd = r, d end\n'),
    ]),
    (SPS + 'CombatClient', [
        ('		shown, roll, yaw, cdrop = CLIPS.blendApply(r, src, roll, yaw, cdrop, t)\n', '		shown, roll, yaw, cdrop = CLIPS.blendApply(r, src, roll, yaw, cdrop, t)\n		cdrop += STANCES.sink(char, dt, root and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude or 0)' + T + '\n'),
        ('			joint.Transform = LAYERS.apply(char, key, joint, result) -- [ElysiumFight]\n', '			joint.Transform = LAYERS.apply(char, key, joint, STANCES.apply(char, key, joint, result)) -- [ElysiumFight] [ElysiumBody]\n'),
        ('RunService.PreSimulation:Connect(function(dt)\n	local t = clock()\n	for char, r in pairs(rigs) do\n', 'local STANCES = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("StancePoses"))' + T + '\nRunService.PreSimulation:Connect(function(dt)\n	local t = clock()\n	for char, r in pairs(rigs) do\n'),
    ]),
    (SPS + 'MenuMouse', [
    ]),
    (RS + 'ControlsData', [
        ('		{ text = "Vault: sprint at a low edge",', '		{ text = "Crouch: tap while you stand or walk. Sit down: hold. (Gamepad: with LT)", kb = { K.C }, pad = { K.DPadLeft } },' + T + '\n		{ text = "Vault: sprint at a low edge",'),
    ]),
]
PATCHES = [p for p in PATCHES if p[1]]

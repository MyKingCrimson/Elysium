"""Raising and carrying the fallen, weaknesses of creatures and the lamp at the belt, on top of everything of install_body.lua and install_camp.lua (it holds both, so either may run first or be left out). Goes LAST of the progression installers, and once more whenever another of them runs again."""
NAME, OUT = 'Field', 'install_field.lua'
P = 'roblox/progression/'
SSS, RS, SPS = 'ServerScriptService.', 'ReplicatedStorage.', 'StarterPlayer.StarterPlayerScripts.'
FOLDER = RS + 'Progression.'
T = ' -- [ElysiumBody]'
CROUCH = '		{ text = "Crouch: tap while you stand or walk. Sit down: hold. (Gamepad: with LT)", kb = { K.C }, pad = { K.DPadLeft } },' + T + '\n'
NEW = [
    (FOLDER + 'BodyConfig', 'ModuleScript', P + 'shared/BodyConfig.lua'),
    (FOLDER + 'StancePoses', 'ModuleScript', P + 'shared/StancePoses.lua'),
    (SSS + 'StanceService', 'ModuleScript', P + 'server/StanceService.lua'),
    (SSS + 'FearService', 'ModuleScript', P + 'server/FearService.lua'),
    (SSS + 'StaminaService', 'ModuleScript', P + 'server/StaminaService.lua'),
    (FOLDER + 'CampConfig', 'ModuleScript', P + 'shared/CampConfig.lua'),
    (SSS + 'CampModels', 'ModuleScript', P + 'server/CampModels.lua'),
    (SSS + 'CampService', 'ModuleScript', P + 'server/CampService.lua'),
    (SSS + 'RescueService', 'ModuleScript', P + 'server/RescueService.lua'),
    (SSS + 'FootworkCards', 'ModuleScript', P + 'server/FootworkCards.lua'),
    (FOLDER + 'BeastLore', 'ModuleScript', P + 'shared/BeastLore.lua'),
    (SSS + 'BeastService', 'ModuleScript', P + 'server/BeastService.lua'),
    (SSS + 'LampService', 'ModuleScript', P + 'server/LampService.lua'),
    (SPS + 'CardClient', 'LocalScript', P + 'client/CardClient.client.lua'),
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
    (SSS + 'MountServer', [
        ('		if hp < last and hp > 0 and stats.guard > 0 then\n			local back = (last - hp) * stats.guard\n', '		local guard = stats.guard + (player:GetAttribute("CardLoyalHorse") and 0.25 or 0)' + T + ' Loyal Horse\n		if hp < last and hp > 0 and guard > 0 then\n			local back = (last - hp) * math.min(0.8, guard)\n'),
        ('		resting[h.id] = os.clock() + 45\n		stableEvent:FireClient(player, "Notice", ("%s is down. It needs 45 seconds of rest."):format(h.name))\n', '		local rest = player:GetAttribute("CardLoyalHorse") and 22.5 or 45' + T + '\n		resting[h.id] = os.clock() + rest\n		stableEvent:FireClient(player, "Notice", ("%s is down. It needs %d seconds of rest."):format(h.name, math.ceil(rest)))\n'),
    ]),
    (SPS + 'MenuClient', [
        ('	elseif input.KeyCode == Enum.KeyCode.DPadDown then\n		togglePause()', '	elseif input.KeyCode == Enum.KeyCode.DPadDown and not UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2) then' + T + ' with LT it is the lamp\n		togglePause()'),
    ]),
    (SPS + 'MineView', [
        ('local function handLamp(on: boolean)\n', '''local BODY = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any''' + T + ''' others see the lamp too, and the server knows who has light
local lampAsk = 0
local function tellLamp(lit: boolean)
	local char = player.Character
	if not char or BODY.value("LampOn") ~= 1 or os.clock() < lampAsk or (char:GetAttribute("Lamp") == true) == lit or char:GetAttribute("Swim") then return end
	lampAsk = os.clock() + 0.7
	task.spawn(pcall, function() (ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction):InvokeServer("stance", { want = lit and "lampOn" or "lampOff" }) end)
end
local function handLamp(on: boolean)
'''),
        ('		local h = hand :: PointLight\n', '		local h = hand :: PointLight\n		h.Range = G.Light.Hand.range * (player:GetAttribute("CardLongerLight") and BODY.Lamp.longer or 1)' + T + ' Longer Light\n		tellLamp(not lampOut)\n'),
    ]),
    (RS + 'ControlsData', [
        ('		{ text = "Vault: sprint at a low edge",', CROUCH + '		{ text = "Vault: sprint at a low edge",'),
        (CROUCH, '		{ text = "Light your lamp or put it out, in the dark. (Gamepad: with LT)", kb = { K.L }, pad = { K.DPadDown } },' + T + '\n'
            + '		{ text = "Raise the fallen of your group: hold. Or carry them; crouch puts them down", kb = { K.E, K.G }, pad = { K.ButtonX, K.ButtonY } },' + T + '\n'
            + CROUCH),
    ]),
]
PATCHES = [p for p in PATCHES if p[1]]

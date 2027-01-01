"""The werewolves' wolf form in the game: its rows, movements and what it strikes with, plugged into the creature base after the kobolds. (Its bodies: install_wolf_form.lua.)
Built into install/install_werewolves.lua by install/build_install_werewolves.py."""
SHARED = ['WolfRig', 'WolfData', 'WolfTextHis', 'WolfTextHers', 'WolfClips', 'WolfPoses']
NEEDS = ['ReplicatedStorage.CreatureClips', 'ReplicatedStorage.KoboldData']
NEW = [('ReplicatedStorage.' + n, 'ModuleScript', 'src/shared/%s.lua' % n) for n in SHARED] + [('ServerScriptService.WolfReach', 'ModuleScript', 'src/server/WolfReach.lua')]
PATCHES = [
('ReplicatedStorage.CreatureData', [('''
return CreatureData
''', '''
local WOLVES = require(game:GetService("ReplicatedStorage"):WaitForChild("WolfData")) :: any -- [ElysiumWolfForm]
for _, kind in WOLVES.Order do
	CreatureData.Kinds[kind] = WOLVES.Kinds[kind]
	table.insert(CreatureData.Order, kind)
end

return CreatureData
''')]),
('ReplicatedStorage.CreaturePoses', [('''
return CreaturePoses
''', '''
local WOLVES = require(ReplicatedStorage:WaitForChild("WolfPoses")) :: any -- [ElysiumWolfForm]
for _, kind in (require(ReplicatedStorage:WaitForChild("WolfData")) :: any).Order do CreaturePoses[kind] = WOLVES.of(kind) end

return CreaturePoses
''')]),
('ServerScriptService.CreatureStrikes', [('''local PERSON = {''', '''for kind, who in (require(ReplicatedStorage:WaitForChild("WolfData")) :: any).Who do -- [ElysiumWolfForm]
	REACH[kind], THICK[kind] = (require(script.Parent:WaitForChild("WolfReach")) :: any)[who], 0.45
end
local PERSON = {''')]),
]

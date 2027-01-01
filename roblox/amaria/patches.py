"""Amaria's corrupted people in the game: sixteen rows (four wishes, four stages), their movements, looks and what they strike with, plugged into the creature base. (Their bodies come with install_amaria_bodies.lua.)
Installer: python3 roblox/loot/build_install.py --set amaria. Run it after install_creature_life.lua; before or after the kobolds, the crabs and the Drake makes no difference."""
import importlib.util, pathlib
_s = importlib.util.spec_from_file_location('kobold_patches', pathlib.Path(__file__).resolve().parents[1] / 'kobolds/patches.py'); _k = importlib.util.module_from_spec(_s); _s.loader.exec_module(_k)
NAME = 'Amaria'
OUT = 'install_amaria.lua'
WHO = [w + str(s) for w in ('Known', 'Seen', 'Back', 'Held') for s in (1, 2, 3, 4)]
SHARED = ['CreatureClips', 'AmariaData', 'AmariaRig', 'AmariaClips'] + ['AmariaText' + w for w in WHO] + ['AmariaMist', 'AmariaStrands', 'AmariaPoses']
NEW = [('ReplicatedStorage.' + n, 'ModuleScript', 'roblox/src/shared/%s.lua' % n) for n in SHARED] + [('ServerScriptService.AmariaReach', 'ModuleScript', 'roblox/src/server/AmariaReach.lua')]
DATA = [
(r'''
return CreatureData
''',
r'''
local AMARIA = require(game:GetService("ReplicatedStorage"):WaitForChild("AmariaData")) :: any -- [ElysiumAmaria]
for _, kind in AMARIA.Order do
	CreatureData.Kinds[kind] = AMARIA.Kinds[kind]
	table.insert(CreatureData.Order, kind)
end

return CreatureData
'''),
]
POSES = [
(r'''
return CreaturePoses
''',
r'''
local AMARIA = require(ReplicatedStorage:WaitForChild("AmariaPoses")) :: any -- [ElysiumAmaria]
for _, kind in (require(ReplicatedStorage:WaitForChild("AmariaData")) :: any).Order do CreaturePoses[kind] = AMARIA.of(kind) end

return CreaturePoses
'''),
]
STRIKES = [
(r'''local PERSON = {''',
r'''for kind, who in (require(ReplicatedStorage:WaitForChild("AmariaData")) :: any).Who do -- [ElysiumAmaria]
	local reach = (require(script.Parent:WaitForChild("AmariaReach")) :: any)[who]
	REACH[kind], THICK[kind] = { Strike = reach.Strike }, reach.thick
end
local PERSON = {'''),
] + [h for h in _k.STRIKES if 'hitAt' in h[1]]    # the same words as the kobolds', so that whichever comes second finds them in place
SERVICE = [ # one kind, several people: each new one is the next of them
(r'''	local ok, err = pcall(VISUALS.attach, model, def.body)
''',
r'''	local ok, err = pcall(function() -- [ElysiumAmaria] one kind may be several people; clients find the body under the name of the kind
		local people = def.people
		local worn = VISUALS.attach(model, if people then def.body .. "_" .. people[(seeds - 1) % #people + 1] else def.body)
		worn.Name = def.body
	end)
	if def.steady then model:SetAttribute("Steady", true) end
'''),
]
COMBAT = [ # whoever parries the long arm saves themselves; it stays stuck in the ground as it would have, so she is not thrown about by it
(r'''			if damagePoise(attacker, P.PoiseDamage) then
''',
r'''			if attacker.char:GetAttribute("Steady") then
				-- [ElysiumAmaria] nothing more: her arm lies where it struck, and that is its own pause
			elseif damagePoise(attacker, P.PoiseDamage) then
'''),
]
PATCHES = [('ReplicatedStorage.CreatureData', DATA), ('ReplicatedStorage.CreaturePoses', POSES), ('ServerScriptService.CreatureStrikes', STRIKES), ('ServerScriptService.CreatureMinds', _k.MINDS),
	('ServerScriptService.CreatureService', SERVICE), ('ServerScriptService.CombatServer', COMBAT)]

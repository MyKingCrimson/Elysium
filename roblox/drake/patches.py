"""The feral Drake in the game: his row, his clips, how he thinks, strikes and looks, plugged into the creature base. (His body comes with install_drake_body.lua.)
Installer: python3 roblox/loot/build_install.py --set drake. Run it after install_creature_life.lua."""
NAME = 'Drake'
OUT = 'install_drake.lua'
TEXTS = 7  # DrakeClips1..n, written by tools/drake/mklua.py
SHARED = ['CreatureClips', 'DrakeData', 'DrakeRig', 'DrakeClips'] + ['DrakeClips%d' % (i + 1) for i in range(TEXTS)] + ['DrakeLiving', 'DrakePoses']
NEW = [('ReplicatedStorage.' + n, 'ModuleScript', 'roblox/src/shared/%s.lua' % n) for n in SHARED] + [
	('ServerScriptService.DrakeReach', 'ModuleScript', 'roblox/src/server/DrakeReach.lua'),
	('ServerScriptService.DrakeMind', 'ModuleScript', 'roblox/src/server/DrakeMind.lua'),
]
DATA = [
(r'''CreatureData.Order = { "Clinger", "Keeper", "Stooper", "Cradle", "ElderRest", "ElderMind" }
''',
r'''CreatureData.Order = { "Clinger", "Keeper", "Stooper", "Cradle", "ElderRest", "ElderMind" }
CreatureData.Kinds.Drake = (require(game:GetService("ReplicatedStorage"):WaitForChild("DrakeData")) :: any).Kind -- [ElysiumDrake]
table.insert(CreatureData.Order, "Drake")
'''),
]
POSES = [
(r'''CreaturePoses.ElderRest = Nest
''',
r'''CreaturePoses.ElderRest = Nest
CreaturePoses.Drake = require(ReplicatedStorage:WaitForChild("DrakePoses")) :: any -- [ElysiumDrake]
'''),
]
CLIENT = [
(r'''		if dist > VIEW.Far ''', # a very large one is seen from further off; what follows on that line differs from file to file
r'''		if dist > math.max(VIEW.Far, 3 * body.wide) '''),
(r'''		if body.waited < 1 / (if dist < VIEW.Near then nearHz else VIEW.FarHz) - 0.004 then continue end
''',
r'''		if body.waited < 1 / (if dist < math.max(VIEW.Near, body.wide) then nearHz else VIEW.FarHz) - 0.004 then continue end -- [ElysiumDrake]
'''),
]
# the newest file rests whatever is behind the camera; what his blow sends out reaches into view from there
MAYBE = [('StarterPlayer.StarterPlayerScripts.CreatureClient', [
(r'''or (dist > math.max(VIEW.Behind''',
r'''or (body.model:GetAttribute("Mode") ~= "strike" and dist > math.max(VIEW.Behind'''),
])]
STRIKES = [
(r'''local REACH = require(script.Parent:WaitForChild("CreatureReach")).Kinds :: any
''',
r'''local REACH = require(script.Parent:WaitForChild("CreatureReach")).Kinds :: any
REACH.Drake = require(script.Parent:WaitForChild("DrakeReach")) -- [ElysiumDrake]
'''),
(r'''local THICK = { Clinger = 0.35, ''',
r'''local THICK = { Drake = 1.4, Clinger = 0.35, '''),
]
MINDS = [
(r'''function CreatureMinds.start(world: any)
	World = world
''',
r'''CreatureMinds.Drake = require(script.Parent:WaitForChild("DrakeMind")) :: any -- [ElysiumDrake]

function CreatureMinds.start(world: any)
	World = world
	CreatureMinds.Drake.start(world)
'''),
]
PATCHES = [('ReplicatedStorage.CreatureData', DATA), ('ReplicatedStorage.CreaturePoses', POSES), ('StarterPlayer.StarterPlayerScripts.CreatureClient', CLIENT),
	('ServerScriptService.CreatureStrikes', STRIKES), ('ServerScriptService.CreatureMinds', MINDS)]

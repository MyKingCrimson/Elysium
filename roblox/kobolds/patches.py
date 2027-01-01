"""The six kobolds in the game: their rows, movements, looks and what they strike with, plugged into the creature base. (Their bodies come with install_kobold_bodies.lua.)
Installer: python3 roblox/loot/build_install.py --set kobolds. Run it after install_creature_life.lua; before or after install_drake.lua makes no difference."""
NAME = 'Kobolds'
OUT = 'install_kobolds.lua'
MARK = '[ElysiumKobolds]'
SHARED = ['CreatureClips', 'KoboldData', 'KoboldRig', 'KoboldClips'] + ['KoboldText' + n for n in ('Claw', 'Horn', 'Scale', 'Tail', 'Elder', 'Young')] + ['KoboldLiving', 'KoboldTasks', 'KoboldPoses']
NEW = [('ReplicatedStorage.' + n, 'ModuleScript', 'roblox/src/shared/%s.lua' % n) for n in SHARED] + [('ServerScriptService.KoboldReach', 'ModuleScript', 'roblox/src/server/KoboldReach.lua')]
DATA = [
(r'''
return CreatureData
''',
r'''
local KOBOLDS = require(game:GetService("ReplicatedStorage"):WaitForChild("KoboldData")) :: any -- [ElysiumKobolds]
for _, kind in KOBOLDS.Order do
	CreatureData.Kinds[kind] = KOBOLDS.Kinds[kind]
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
local KOBOLDS = require(ReplicatedStorage:WaitForChild("KoboldPoses")) :: any -- [ElysiumKobolds]
for _, kind in (require(ReplicatedStorage:WaitForChild("KoboldData")) :: any).Order do CreaturePoses[kind] = KOBOLDS.of(kind) end

return CreaturePoses
'''),
]
MESHES = [ # a light that only the nearest detail has does not hold the lighter bodies back
(r'''local function shows(view: View, name: string): boolean
''',
r'''-- [ElysiumKobolds] how many meshes a set needs to be whole: lights do not count, a body may wear them only close by
local function bodies(set: Set): number
	local n = 0
	for _, piece in set.pieces do
		if not piece:GetAttribute("Glows") then n += 1 end
	end
	return n
end

local function shows(view: View, name: string): boolean
'''),
(r'''		for _, set in shape.sets do all = math.max(all, #set.pieces) end
		while wanted > 1 and #shape.sets[DETAILS[wanted]].pieces < all do wanted -= 1 end
		while wanted < 3 and #shape.sets[DETAILS[wanted]].pieces < all do wanted += 1 end
''',
r'''		for _, set in shape.sets do all = math.max(all, bodies(set)) end
		while wanted > 1 and bodies(shape.sets[DETAILS[wanted]]) < all do wanted -= 1 end
		while wanted < 3 and bodies(shape.sets[DETAILS[wanted]]) < all do wanted += 1 end
'''),
]
STRIKES = [
(r'''local PERSON = {''',
r'''for kind, who in (require(ReplicatedStorage:WaitForChild("KoboldData")) :: any).Who do -- [ElysiumKobolds]
	REACH[kind], THICK[kind] = (require(script.Parent:WaitForChild("KoboldReach")) :: any)[who], 0.4
end
local PERSON = {'''),
]
MINDS = [ # one that knows a single attack uses it again
(r'''	table.sort(ids)
	return ids[math.random(#ids)]
''',
r'''	if #ids == 0 then return b.own.last end -- [ElysiumKobolds] it only knows one
	table.sort(ids)
	return ids[math.random(#ids)]
'''),
(r'''	b.own.locksAt = now + (REACH.Kinds[b.kind][id].hit[1] - LOCKS) / 60
''',
r'''	b.own.locksAt = now + (STRIKES.hitAt(b.kind, id) - LOCKS) / 60 -- [ElysiumKobolds]
'''),
]
STRIKES.append((r'''function CreatureStrikes.reaches(''',
r'''-- [ElysiumKobolds] the first frame of an attack that wounds
function CreatureStrikes.hitAt(kind: string, id: string): number
	return REACH[kind][id].hit[1]
end

function CreatureStrikes.reaches('''))
PATCHES = [('ReplicatedStorage.CreatureData', DATA), ('ReplicatedStorage.CreaturePoses', POSES), ('ReplicatedStorage.CreatureMeshes', MESHES),
	('ServerScriptService.CreatureStrikes', STRIKES), ('ServerScriptService.CreatureMinds', MINDS)]

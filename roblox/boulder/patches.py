"""The six boulder crabs in the game: their rows, places, movements, lives and tracks, plugged into the creature base. (Their bodies come with install_boulder_bodies.lua, their pits with install_boulder_ground.lua.)
Installer: python3 roblox/loot/build_install.py --set boulder. Run it after install_creature_life.lua; before or after install_drake.lua and install_kobolds.lua makes no difference."""
NAME = 'Boulder'
OUT = 'install_boulder.lua'
SHARED = ['CreatureClips', 'BoulderData', 'BoulderSites', 'BoulderRig', 'BoulderClips'] + ['BoulderText' + n for n in ('Meadow', 'Shore', 'Moor', 'Forest', 'Basalt', 'Young')] + ['BoulderWay', 'BoulderFeet', 'BoulderLiving', 'BoulderDust', 'BoulderPoses']
NEW = [('ReplicatedStorage.' + n, 'ModuleScript', 'roblox/src/shared/%s.lua' % n) for n in SHARED] + [
	('ServerScriptService.BoulderReach', 'ModuleScript', 'roblox/src/server/BoulderReach.lua'),
	('ServerScriptService.BoulderHits', 'ModuleScript', 'roblox/src/server/BoulderHits.lua'),
	('ServerScriptService.BoulderMind', 'ModuleScript', 'roblox/src/server/BoulderMind.lua'),
	('StarterPlayer.StarterPlayerScripts.BoulderTracks', 'LocalScript', 'roblox/src/client/BoulderTracks.client.lua'),
]
DATA = [
(r'''local CreatureData = {}
''',
r'''local CreatureData = {}
local BOULDERS = require(game:GetService("ReplicatedStorage"):WaitForChild("BoulderData")) :: any -- [ElysiumBoulder]
'''),
(r'''-- The ring a stamp sends out over the ground,''',
r'''for _, kind in BOULDERS.Order do -- [ElysiumBoulder]
	CreatureData.Kinds[kind] = BOULDERS.Kinds[kind]
	table.insert(CreatureData.Order, kind)
end

-- The ring a stamp sends out over the ground,'''),
]
POSES = [
(r'''CreaturePoses.ElderMind = ''',
r'''for _, kind in (require(ReplicatedStorage:WaitForChild("BoulderData")) :: any).Order do -- [ElysiumBoulder]
	CreaturePoses[kind] = (require(ReplicatedStorage:WaitForChild("BoulderPoses")) :: any).of(kind)
end
CreaturePoses.ElderMind = '''),
]
CLIENT = [
(r'''local function add(inst: Instance)
''',
r'''-- [ElysiumBoulder] a creature that lies far off streams in when the player comes near, and not before: it is waited for as long as it is there.
local function arrived(inst: Instance, name: string): Instance?
	local found = inst:FindFirstChild(name)
	while not found and inst:IsDescendantOf(workspace) do found = inst:WaitForChild(name, 20) end
	return found
end

local function add(inst: Instance)
'''),
(r'''	local root = inst:WaitForChild("HumanoidRootPart", 20)
	local hum = inst:WaitForChild("Humanoid", 20)
	local skin = inst:WaitForChild(def.body, 20)
''',
r'''	local root = arrived(inst, "HumanoidRootPart")
	local hum = arrived(inst, "Humanoid")
	local skin = arrived(inst, def.body)
'''),
(r'''		local at = body.root.Position
''',
r'''		if body.root.Parent ~= body.model then -- [ElysiumBoulder] it streamed out; what comes back may be another part
			local root = body.model:FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart")) then continue end
			body.root = root
		end
		local at = body.root.Position
'''),
(r'''		local dist = (at - eye.Position).Magnitude
''',
r'''		local dist = (at - eye.Position).Magnitude
		if body.looks.wait then -- [ElysiumBoulder] as large as a hill: it says itself how far it is seen, and how often it moves
			local every = body.looks.wait(body, dist, (at - eye.Position):Dot(eye.LookVector))
			if every and body.waited >= every - 0.004 then
				local passed = math.min(body.waited, 0.25)
				body.waited = 0
				MESHES.choose(body.meshes, dist)
				update(body, passed, now, dist)
			end
			continue
		end
'''),
]
MINDS = [
(r'''
return CreatureMinds
''',
r'''
CreatureMinds.Boulder = require(script.Parent:WaitForChild("BoulderMind")) :: any -- [ElysiumBoulder]
local startAll = CreatureMinds.start
function CreatureMinds.start(world: any)
	startAll(world)
	CreatureMinds.Boulder.start(world)
end

return CreatureMinds
'''),
]
PATCHES = [('ReplicatedStorage.CreatureData', DATA), ('ReplicatedStorage.CreaturePoses', POSES), ('StarterPlayer.StarterPlayerScripts.CreatureClient', CLIENT), ('ServerScriptService.CreatureMinds', MINDS)]

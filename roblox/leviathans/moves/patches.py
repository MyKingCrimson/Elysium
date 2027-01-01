"""The leviathans' bodies on screen: python3 roblox/loot/build_install.py --set leviathans/moves. Needs install_leviathans.lua first; without the meshes it does nothing."""
import glob, os
NAME, OUT, PATCHES = 'LeviathanMoves', 'install_leviathan_moves.lua', []
# her lightning comes down from a cloud far above the usual one; WeatherFX takes the height as a third value
PATCHES += [('ReplicatedStorage.WeatherFX', [
	('local function bolt(groundPos, seed)\n',
	 'local function bolt(groundPos, seed, high) -- high: from a cloud farther up than usual (a leviathan calls it), thicker to match\n\tlocal tall = (high or CFG.BoltHeight) / CFG.BoltHeight\n'),
	('CFG.BoltHeight, r:NextNumber(-80, 80))',
	 'high or CFG.BoltHeight, r:NextNumber(-80, 80))'),
	('* 40 * (1 - k * 0.6)',
	 '* 40 * tall * (1 - k * 0.6)'),
	('Vector3.new(2.2, 2.2, len)',
	 'Vector3.new(2.2 * tall, 2.2 * tall, len)'),
	('onLightning(pos, seed)',
	 'onLightning(pos, seed, high)'),
	('cam.Y - 20, pos.Z), seed)',
	 'cam.Y - 20, pos.Z), seed, high)'),
])]
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AT = 'ReplicatedStorage.Leviathans.'
NEW = [(AT + n, 'ModuleScript', 'roblox/leviathans/%s.lua' % n) for n in ('LeviathanMotion', 'LeviathanLiving', 'LeviathanRigLotan', 'LeviathanLivingShaqum', 'LeviathanRigShaqum', 'LeviathanLivingKishar', 'LeviathanRigKishar', 'LeviathanLivingNuru', 'LeviathanRigNuru', 'LeviathanLivingLabbu', 'LeviathanRigLabbu', 'LeviathanBody')] + [(AT + 'Clips', 'ModuleScript', 'roblox/leviathans/clips/Clips.lua')]
NEW += [(AT + 'Clips.' + os.path.basename(f)[:-4], 'ModuleScript', 'roblox/leviathans/clips/' + os.path.basename(f)) for f in sorted(glob.glob(os.path.join(ROOT, 'clips', 'Clip?*.lua'))) if not f.endswith('Clips.lua')]

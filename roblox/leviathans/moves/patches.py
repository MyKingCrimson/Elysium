"""The leviathans' bodies on screen: python3 roblox/loot/build_install.py --set leviathans/moves. Needs install_leviathans.lua first; without the meshes it does nothing."""
import glob, os
NAME, OUT, PATCHES = 'LeviathanMoves', 'install_leviathan_moves.lua', []
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AT = 'ReplicatedStorage.Leviathans.'
NEW = [(AT + n, 'ModuleScript', 'roblox/leviathans/%s.lua' % n) for n in ('LeviathanMotion', 'LeviathanLiving', 'LeviathanRigLotan', 'LeviathanLivingShaqum', 'LeviathanRigShaqum', 'LeviathanLivingKishar', 'LeviathanRigKishar', 'LeviathanLivingNuru', 'LeviathanRigNuru', 'LeviathanLivingLabbu', 'LeviathanRigLabbu', 'LeviathanBody')] + [(AT + 'Clips', 'ModuleScript', 'roblox/leviathans/clips/Clips.lua')]
NEW += [(AT + 'Clips.' + os.path.basename(f)[:-4], 'ModuleScript', 'roblox/leviathans/clips/' + os.path.basename(f)) for f in sorted(glob.glob(os.path.join(ROOT, 'clips', 'Clip?*.lua'))) if not f.endswith('Clips.lua')]

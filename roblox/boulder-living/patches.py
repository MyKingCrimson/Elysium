"""The boulder crabs stand and walk with their weight (BoulderLiving), for a file that has install_boulder.lua already. Five scripts, no uploads.
Installer: python3 roblox/loot/build_install.py --set boulder-living."""
NAME = 'BoulderLiving'
OUT = 'install_boulder_living.lua'
NEW = [('ReplicatedStorage.' + n, 'ModuleScript', 'roblox/src/shared/%s.lua' % n) for n in ('BoulderData', 'BoulderDust', 'BoulderLiving', 'BoulderFeet', 'BoulderPoses')]
PATCHES = []

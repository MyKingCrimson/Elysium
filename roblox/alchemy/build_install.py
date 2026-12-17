"""Build roblox/install/install_alchemy.lua from roblox/alchemy/patches.py with the loot builder,
plus the ReplicatedStorage.Alchemy folder (and its empty FlowerParts folder for the meshes).
Usage: python3 roblox/alchemy/build_install.py [--dry <folder of scripts from rbxl_scripts.py>]"""
import os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))
builder = os.path.join(REPO, 'roblox', 'loot', 'build_install.py')
args = [sys.executable, builder, '--set', 'alchemy'] + sys.argv[1:]
r = subprocess.run(args, capture_output=True, text=True)
print(r.stdout + r.stderr, end='')
if '--dry' in sys.argv or r.returncode: sys.exit(r.returncode)
dst = os.path.join(REPO, 'roblox', 'install', 'install_alchemy.lua')
src = open(dst, encoding='utf-8').read()
pre = '''local RS0 = game:GetService("ReplicatedStorage")
local alchemyFolder = RS0:FindFirstChild("Alchemy") or Instance.new("Folder")
alchemyFolder.Name = "Alchemy"
alchemyFolder.Parent = RS0
if not alchemyFolder:FindFirstChild("FlowerParts") then
	local fp = Instance.new("Folder")
	fp.Name = "FlowerParts"
	fp.Parent = alchemyFolder
end
'''
marker = 'local NEW = {}'
assert src.count(marker) == 1
src = src.replace(marker, pre + marker)
open(dst, 'w', encoding='utf-8', newline='\n').write(src)
print('added Alchemy folder;', os.path.getsize(dst), 'bytes')

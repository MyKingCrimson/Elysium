"""Build roblox/install/install_progression.lua from roblox/progression/patches.py with the loot builder,
plus the ReplicatedStorage.Progression folder and a guard: SkillService, SkillTests and SkillsClient are replaced as a whole,
so the installer stops when one of them is no longer the version this work started from.
Usage: python3 roblox/progression/build_install.py [--dry <folder of scripts from rbxl_scripts.py>]
With --dry the guard's marks are read from that folder too (roblox/progression/base.json)."""
import json, os, subprocess, sys, zlib
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))
BASE = os.path.join(HERE, 'base.json')
WHOLE = ['ServerScriptService.SkillService', 'ServerScriptService.SkillTests', 'StarterPlayer.StarterPlayerScripts.SkillsClient']
r = subprocess.run([sys.executable, os.path.join(REPO, 'roblox', 'loot', 'build_install.py'), '--set', 'progression'] + sys.argv[1:], capture_output=True, text=True)
print(r.stdout + r.stderr, end='')
if '--dry' in sys.argv:
    folder = sys.argv[sys.argv.index('--dry') + 1]
    base = {p: len(open(os.path.join(folder, p + '.lua'), encoding='utf-8', newline='').read().replace('\r\n', '\n').rstrip().encode()) for p in WHOLE}
    json.dump(base, open(BASE, 'w'), indent=1)
    sys.exit(1 if 'ANCHOR' in r.stdout else r.returncode)
if r.returncode: sys.exit(r.returncode)
dst = os.path.join(REPO, 'roblox', 'install', 'install_progression.lua')
src = open(dst, encoding='utf-8').read()
pre = '''-- replaced as a whole: only over the version they were made from (length without trailing space), or over themselves
for path, bytes in pairs({ %s }) do
	local s = find(path)
	assert(s, "missing script " .. path)
	local was = s.Source:gsub("\\r\\n", "\\n"):gsub("%%s+$", "")
	assert(#was == bytes or was:find("ElysiumProgression", 1, true), path .. " has changed since this installer was made: " .. #was .. " bytes, expected " .. bytes)
end
local kept = game:GetService("ServerStorage"):FindFirstChild("ProgressionInstallBackup") or Instance.new("Folder")
kept.Name = "ProgressionInstallBackup"
kept.Parent = game:GetService("ServerStorage")
for _, path in ipairs({ %s }) do
	if not kept:FindFirstChild(path) then
		local copy = find(path):Clone()
		copy.Name = path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = kept
	end
end
local folder = game:GetService("ReplicatedStorage"):FindFirstChild("Progression") or Instance.new("Folder")
folder.Name = "Progression"
folder.Parent = game:GetService("ReplicatedStorage")
''' % (', '.join('[%s] = %d' % (json.dumps(p), n) for p, n in json.load(open(BASE)).items()), ', '.join(json.dumps(p) for p in WHOLE))
marker = 'local NEW = {}'
assert src.count(marker) == 1
open(dst, 'w', encoding='utf-8', newline='\n').write(src.replace(marker, pre + marker))
print('guard and folder added;', os.path.getsize(dst), 'bytes')

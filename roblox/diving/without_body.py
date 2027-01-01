"""The diving installer WITHOUT the diver's new body and the sack on a rope (commits 4b113803 and ac110ca7), for as long as the owner has not said yes to them.
Usage: python3 roblox/diving/without_body.py <empty folder>   (a full copy of the sources is made there, without the two; its installer is copied to roblox/install/install_diving_repairs.lua)
Test it there: python3 <folder>/roblox/diving/offline-tests/run.py ..."""
import os, re, shutil, subprocess, sys
REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')); TO = os.path.abspath(sys.argv[1])
OLD, NEW = '2f756539', 'ac110ca7'
for d in ('roblox/diving', 'roblox/loot', 'roblox/src', 'roblox/craft'): shutil.copytree(os.path.join(REPO, d), os.path.join(TO, d), ignore=shutil.ignore_patterns('__pycache__', '*.glb', '*.png', '*.jpg'))
os.makedirs(os.path.join(TO, 'roblox/install'))
show = lambda c, f: subprocess.run(['git', '-C', REPO, 'show', c + ':' + f], capture_output=True, text=True, check=True).stdout
def put(p, s): open(p, 'w', encoding='utf-8').write(s)
T = 'roblox/diving/offline-tests/'
for f in ['roblox/diving/%s.lua' % n for n in ('DiveClient', 'DiveFilm', 'SwimPose', 'DiveConfig')] + [T + 'game_test.luau']:
    a, b = os.path.join(TO, 'a'), os.path.join(TO, 'b'); drop = lambda s: re.sub(r'"(DiveSack|InnerWater)", ', '', s)
    mine = open(os.path.join(TO, f), encoding='utf-8').read()
    put(a, show(NEW, f)); put(b, show(OLD, f))
    if f.endswith('.luau'): # the list of modules changed on both sides: compared without the two names, one of them put back after
        put(a, drop(open(a).read())); put(os.path.join(TO, f), drop(mine))
    r = subprocess.run(['git', 'merge-file', os.path.join(TO, f), a, b]); assert r.returncode == 0, 'does not merge: ' + f
    if f.endswith('.luau'): s = open(os.path.join(TO, f)).read(); put(os.path.join(TO, f), s.replace('"DiveFilm", ', '"DiveFilm", "InnerWater", ', 1))
os.remove(os.path.join(TO, 'roblox/diving/DiveSack.lua')); os.remove(a); os.remove(b)
for f in ['roblox/diving/patches.py', T + 'alone_test.luau', T + 'mines_test.luau', T + 'rules_test.luau']:
    p = os.path.join(TO, f); put(p, open(p, encoding='utf-8').read().replace('"DiveSack", ', ''))
left = subprocess.run(['grep', '-rln', 'DiveSack\\|Config.Sack', os.path.join(TO, 'roblox/diving'), '--include=*.lua', '--include=patches.py'], capture_output=True, text=True).stdout
assert not left, left
subprocess.run([sys.executable, os.path.join(TO, 'roblox/loot/build_install.py'), '--set', 'diving'], check=True)
shutil.copy(os.path.join(TO, 'roblox/install/install_diving.lua'), os.path.join(REPO, 'roblox/install/install_diving_repairs.lua'))

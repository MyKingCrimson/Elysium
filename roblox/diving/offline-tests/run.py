"""Runs diving outside Roblox: the rules, then one server and one client against stand-ins on the sea's real water.
Usage: python3 roblox/diving/offline-tests/run.py <luau> <folder with the sea's shared modules (roblox/sea/src/shared)>"""
import os, re, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); SET = os.path.dirname(HERE)
LUAU, SEA = sys.argv[1], sys.argv[2]
read = lambda p: open(p, encoding='utf-8').read().replace('--!strict\n', '\n')
def module(name, path): return 'MODS["%s"] = function(script, require)\n%s\nend\n' % (name, read(path))
own = [n for n in sorted(os.listdir(SET)) if re.fullmatch(r"(Dive\w+|SwimPose|InnerWater|SeaAnimal\w*)\.lua", n)]
out = 'MODS = {}\n' + read(os.path.join(HERE, 'stubs.luau'))
out += ''.join(module(n[:-4], os.path.join(SET, n)) for n in own)
out += ''.join(module(os.path.splitext(n)[0], os.path.join(SEA, n)) for n in sorted(os.listdir(SEA)) if re.fullmatch(r'Sea(Config|Field|BedData|ShoreData|Clear|Whirl|Beast|Churn|Water|)\.luau?', n))
out += module('WaterEdge', os.path.join(SET, '..', 'src', 'shared', 'WaterEdge.lua'))
out += 'function THEME(UI, hex)\n%s\nend\n' % read(os.path.join(SET, 'theme_dive.lua.txt'))
out += 'FIXTURE = (function()\n%s\nend)()\n' % read(os.path.join(HERE, 'motion_fixture.luau'))
out += 'WAYS = (function()\n%s\nend)()\n' % read(os.path.join(HERE, 'ways_fixture.luau'))
runs = []
for test in sys.argv[3:] or ('rules_test', 'game_test', 'places_test', 'alone_test', 'mines_test', 'living_test', 'below_test', 'water_test', 'ground_test'): # each stands alone, so they run at the same time
    with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False, encoding='utf-8') as f:
        if test in ('game_test', 'places_test'): # one file, two halves with the same beginning: they run side by side
            start, rest = read(os.path.join(HERE, 'game_test.luau')).split('--@ the two halves begin alike up to here\n'); first, second = rest.split('--@ second half: places_test\n'); text = start + (first if test == 'game_test' else second)
        else: text = read(os.path.join(HERE, test + '.luau'))
        f.write(out + '\ndo\n' + text + '\nend\nprint("%s ok, " .. CHECKS .. " checks")\n' % test)
    runs.append((f.name, subprocess.Popen([LUAU, f.name])))
code = 0
for name, r in runs:
    code |= r.wait(); os.unlink(name)
sys.exit(code)

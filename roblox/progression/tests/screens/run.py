#!/usr/bin/env python3
"""Runs the real screens of the progression system without Roblox and draws them.
python3 roblox/progression/tests/screens/run.py <folder of live scripts> <pictures: folder with art/ and fonts/> <out> [pc|phone|both] [screens|abilities|groups|gear|body|cook]
Needs /opt/luau/luau and the preinstalled Chromium. Checks: errors, unknown properties, text that does not fit, targets under 44 px."""
import importlib.util, json, pathlib, re, shutil, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parents[1]
live, art, out = map(pathlib.Path, sys.argv[1:4]); which = sys.argv[4] if len(sys.argv) > 4 else 'both'; scene = sys.argv[5] if len(sys.argv) > 5 else 'screens'
out.mkdir(parents=True, exist_ok=True)
spec = importlib.util.spec_from_file_location('patches', root / 'patches.py'); P = importlib.util.module_from_spec(spec); spec.loader.exec_module(P)
patches = dict(P.PATCHES)
def patched(path):
    s = (live / (path + '.lua')).read_text().replace('\r\n', '\n')
    for a, r in patches.get(path, []): s = s.replace(a, r)
    return s
mods = {p.stem: p.read_text() for p in (root / 'shared').glob('*.lua')}
mods.update({p.stem: p.read_text() for p in (root / 'client').glob('Progression*.lua') if not p.name.endswith('.client.lua')})
mods['AbilityFX'] = (root / 'client/AbilityFX.lua').read_text(); mods['AbilityClient'] = (root / 'client/AbilityClient.client.lua').read_text()
mods['CardKeyClient'] = (root / 'client/CardKeyClient.client.lua').read_text(); mods['CardClient'] = (root / 'client/CardClient.client.lua').read_text()
mods['ProgressionClient'] = (root / 'client/ProgressionClient.client.lua').read_text()
mods['ProgressionService'] = (root / 'server/ProgressionService.lua').read_text()
mods['GearConfig'] = (root / 'shared/GearConfig.lua').read_text(); mods['GearClient'] = (root / 'client/GearClient.client.lua').read_text()
mods['CampConfig'] = (root / 'shared/CampConfig.lua').read_text(); mods['BodyConfig'] = (root / 'shared/BodyConfig.lua').read_text(); mods['BodyClient'] = (root / 'client/BodyClient.client.lua').read_text()
mods['CookClient'] = (root / 'client/CookClient.client.lua').read_text()
mods['GroupService'] = (root / 'server/GroupService.lua').read_text(); mods['GroupClient'] = (root / 'client/GroupClient.client.lua').read_text()
for m in ['ElysiumTheme', 'ElysiumUI']: mods[m] = patched('ReplicatedStorage.' + m)
for m in ['SkillConfig', 'SkillData']: mods[m] = patched('ReplicatedStorage.Skills.' + m)
mods['ProgressionArt'] = re.sub(r'(\w+) = "(?:rbxassetid://\d+)?"', r'\1 = "\1"', mods['ProgressionArt'])
def luau(w, h, phone):
    s = 'local VIEW, PHONE, live0\n' + (here / 'mock.luau').read_text().replace('local MODS, CACHE', f'PHONE = {str(phone).lower()}\nlocal MODS, CACHE', 1).replace('---------------------------------------------------------------- time', f'VIEW = Vector2.new({w}, {h})\n', 1)
    for m, src in mods.items():
        s += '\nMODS["%s"] = function(script)\n%s\nend\n' % (m, re.sub(r'^export type', 'type', src.replace('--!strict', ''), flags=re.M))
    s += '\nlocal function root_children() local n = {} for _, d in ipairs(PlayerGui.kids) do if d.p.Name == "ElysiumSkills" then for _, k in ipairs(d.kids[1].kids) do if k.p.Name == "Stage" then table.insert(n, k) end end end end return n end\n'
    s += (here / (scene + '.luau')).read_text()
    if scene == 'abilities': s = s.replace('return POOLSRC', '\n' + (live / 'ReplicatedStorage.ObjectPool.lua').read_text().replace('--!strict', '').replace('export type', 'type'))
    f = pathlib.Path(tempfile.mkdtemp()) / 'run.luau'; f.write_text(s)
    r = subprocess.run(['/opt/luau/luau', str(f)], capture_output=True, text=True)
    if r.returncode: print('STOPPED', r.stderr[-1500:], f)
    return r.stdout.splitlines()
web = pathlib.Path(tempfile.mkdtemp()); shutil.copy(here / 'page.html', web / 'page.html'); shutil.copytree(art / 'fonts', web / 'F'); shutil.copytree(art / 'art', web / 'art')
for w in art.glob('world*.jpg'): shutil.copy(w, web / 'world.jpg')
names = {p.stem: 'art/' + p.name for p in (art / 'art').glob('*.jpg')}
runs = []
for tag, w, h, phone in [('pc', 1600, 900, False), ('phone', 844, 390, True)]:
    if which not in ('both', tag): continue
    shots = []
    for line in luau(w, h, phone):
        if line.startswith('SHOT'):
            _, name, _, _, data = line.split('\t', 4); shots.append({'name': name, 'guis': json.loads(data)})
        else: print(tag, line)
    runs.append({'tag': tag, 'w': w, 'h': h, 'shots': shots})
(web / 'data.json').write_text(json.dumps({'art': names, 'runs': runs}))
sys.exit(subprocess.call(['node', str(here / 'shots.js'), str(web), str(web / 'data.json'), str(out)]))

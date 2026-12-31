#!/usr/bin/env python3
"""Offline tests of the progression system (no Studio): python3 roblox/progression/tests/run.py [shared|cards|abilities|jobs|server] [folder of live scripts]
server also needs SkillConfig and SkillData of the place (rbxl_scripts.py), patched as the installer will patch them;
jobs needs the place's craft and alchemy scripts and patches them itself."""
import importlib.util, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent; roblox = root.parent
want = sys.argv[1] if len(sys.argv) > 1 else 'shared'
SHARED = ['ProgressionConfig', 'PerkDeck', 'AbilityDeck', 'JobPerks', 'ProgressionRules', 'ProgressionBuild']
mods = {m: (root / 'shared' / (m + '.lua')).read_text() for m in SHARED}
if want == 'abilities': mods.update({m: (root / 'server' / (m + '.lua')).read_text() for m in ['AbilityService', 'AbilityDeeds']})
if want == 'cards': mods['CardEffects'] = (root / 'server/CardEffects.lua').read_text()
if want == 'jobs':
    live = pathlib.Path(sys.argv[2])
    spec = importlib.util.spec_from_file_location('patches_jobs', root / 'patches_jobs.py'); P = importlib.util.module_from_spec(spec); spec.loader.exec_module(P)
    patches = dict(P.PATCHES)
    for path in ['ReplicatedStorage.Craft.' + m for m in ['CraftConfig', 'CraftData', 'RecipeConfig', 'Recipes', 'RhythmMap']] + ['ReplicatedStorage.Alchemy.AlchemyFlowers', 'ServerScriptService.CraftFramework', 'ServerScriptService.BulkService']:
        src = (live / (path + '.lua')).read_text().replace('\r\n', '\n')
        for a, r in patches.get(path, []):
            assert src.count(a) == 1, path + ': ' + a[:60]
            src = src.replace(a, r)
        mods[path.split('.')[-1]] = src
    mods['JobPerkService'] = (root / 'server/JobPerkService.lua').read_text()
if want == 'server':
    live = pathlib.Path(sys.argv[2])
    spec = importlib.util.spec_from_file_location('patches', root / 'patches.py'); P = importlib.util.module_from_spec(spec); spec.loader.exec_module(P)
    patches = dict(P.PATCHES)
    for m in ['SkillConfig', 'SkillData']:
        path = 'ReplicatedStorage.Skills.' + m
        src = (live / (path + '.lua')).read_text().replace('\r\n', '\n')
        for a, r in patches.get(path, []): src = src.replace(a, r)
        mods[m] = src
    game = (live / 'ServerScriptService.GameServer.lua').read_text().replace('\r\n', '\n')
    for a, r in patches['ServerScriptService.GameServer']:
        assert game.count(a) == 1, 'GameServer: ' + a[:60]
        game = game.replace(a, r)
    # the stores the patched GameServer opens, seen by running its own lines
    lines = [l for l in game.split('\n') if l.startswith('local STORE_NAME') or 'GetDataStore(' in l]
    assert len(lines) == 2 and '"ElysiumProfiles_v1"' not in game, lines
    mods['StoreProbe'] = '\n'.join(lines).replace('DataStoreService:', '({ GetDataStore = function(_, n) return n end }):') + '\nreturn result'
    mods['ProgressionService'] = (root / 'server/ProgressionService.lua').read_text()
    mods['SkillService'] = (roblox / 'skills/SkillService.lua').read_text()
s = (roblox / 'craft/offline-tests/shim.luau').read_text()
for m, src in mods.items():
    s += '\nMODS["%s"] = function(script)\n%s\nend\n' % (m, src.replace('--!strict', '').replace('export type', 'type'))
s += '\n' + (here / (want + '.test.luau')).read_text()
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(s)
sys.exit(subprocess.call(['/opt/luau/luau', f.name]))

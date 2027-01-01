#!/usr/bin/env python3
"""Offline tests of the progression system (no Studio): python3 roblox/progression/tests/run.py [shared|cards|abilities|deeds|groups|gearcards|body|camp|rescue|beasts|lamp|footwork|cook|gear|jobs|sailing|server] [folder of live scripts]
server also needs SkillConfig and SkillData of the place (rbxl_scripts.py), patched as the installer will patch them;
jobs needs the place's craft and alchemy scripts and patches them itself; sailing needs the scripts as the dry run of patches_deeds writes them (--out), on top of a folder of live ones: sailing <live> <out>."""
import importlib.util, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent; roblox = root.parent
want = sys.argv[1] if len(sys.argv) > 1 else 'shared'
SHARED = ['CookConfig', 'ProgressionConfig', 'PerkDeck', 'AbilityDeck', 'JobPerks', 'ProgressionRules', 'ProgressionBuild']
mods = {m: (root / 'shared' / (m + '.lua')).read_text() for m in SHARED}
if want == 'abilities': mods.update({m: (root / 'server' / (m + '.lua')).read_text() for m in ['AbilityService', 'AbilityDeeds', 'CardDeeds']})
if want in ('deeds', 'groups', 'gearcards', 'body', 'camp', 'rescue', 'beasts', 'lamp', 'footwork', 'cook'): mods.update({m: (root / 'server' / (m + '.lua')).read_text() for m in ['AbilityService', 'AbilityDeeds', 'CardDeeds', 'CardEffects']})
if want in ('abilities', 'deeds', 'groups', 'gearcards', 'body', 'camp', 'rescue', 'beasts', 'lamp', 'footwork', 'cook'):
    mods['GroupCards'] = (root / 'server/GroupCards.lua').read_text()
    mods['GearCards'] = (root / 'server/GearCards.lua').read_text(); mods['GearConfig'] = (root / 'shared/GearConfig.lua').read_text()
    mods['GearService'] = 'return { held = function(p) return p.held end, key = function(p) return p end, wearHeld = function(p, n) p.blade = (p.blade or 0) + n end, wearWorn = function(p, n, m) p.suit = (p.suit or 0) + n * m end, patch = function(p) return p.torn == true end }'
    mods['GroupService'] = (root / 'server/GroupService.lua').read_text() if want == 'groups' else 'return { mates = function() return false end, size = function() return 0 end, share = function() return 1 end, step = function() end }'
    mods['LimbData'] = 'return { CFG = {} }'
    mods['BodyConfig'] = (root / 'shared/BodyConfig.lua').read_text()
    mods.update({m: (root / 'server' / (m + '.lua')).read_text() for m in ['StanceService', 'FearService', 'StaminaService', 'CampService', 'RescueService', 'BeastService', 'LampService', 'FootworkCards', 'CookService']})
    mods['BeastLore'] = (root / 'shared/BeastLore.lua').read_text(); mods['CreatureData'] = 'return { Kinds = { BoulderYoung = { name = "Young Boulder Crab", wide = 28 } } }'
    mods['CampConfig'] = (root / 'shared/CampConfig.lua').read_text()
    mods['CampModels'] = 'local function m(kind) return { kind = kind, Destroy = function(s) s.gone = true end } end return { fire = function(at, t) return m(t and "truce" or "fire") end, post = function(c) c.post = true end, pot = function(c, at, id) c.pot = id end, lamp = function() LAMP = m("lamp") LAMP.light = { Range = 0 } return LAMP, LAMP.light end, meadow = function() return m("meadow") end, banner = function() return m("banner") end }'
if want in ('deeds', 'groups', 'gearcards', 'body', 'camp', 'rescue', 'beasts', 'lamp', 'footwork', 'cook', 'abilities'): mods['CookModels'] = '''local M = { made = {}, bowls = {}, seasoned = {} }
function M.kitchen(camp, at, toward, dish) local k = { dish = dish, toward = toward, at = at, attrs = {}, SetAttribute = function(s, n, v) s.attrs[n] = v end, Destroy = function(s) s.gone = true end } table.insert(M.made, k) return k end
function M.season(k, dish, n, of) assert(n <= of) k.good = n end function M.burnt(k) k.burnt = true end function M.served(k) k.served = true end
function M.bowl(char, torso, dish) local b = { dish = dish, Destroy = function(s) s.gone = true char.bowl = nil end } char.bowl = b table.insert(M.bowls, b) return b end
return M'''
if want == 'cook': mods['JobPerkService'] = (root / 'server/JobPerkService.lua').read_text()
if want == 'cards': mods['CardEffects'] = (root / 'server/CardEffects.lua').read_text()
if want == 'jobs':
    live = pathlib.Path(sys.argv[2])
    spec = importlib.util.spec_from_file_location('patches_jobs', root / 'patches_jobs.py'); P = importlib.util.module_from_spec(spec); spec.loader.exec_module(P)
    patches = dict(P.PATCHES)
    for path in ['ReplicatedStorage.Craft.' + m for m in ['CraftConfig', 'CraftData', 'RecipeConfig', 'Recipes', 'RhythmMap']] + ['ReplicatedStorage.Alchemy.AlchemyFlowers', 'ServerScriptService.CraftFramework', 'ServerScriptService.BulkService']:
        src = (live / (path + '.lua')).read_text().replace('\r\n', '\n')
        for a, r in patches.get(path, []):
            if r and r in src: continue  # already installed in these scripts
            assert src.count(a) == 1, path + ': ' + a[:60]
            src = src.replace(a, r)
        mods[path.split('.')[-1]] = src
    mods['JobPerkService'] = (root / 'server/JobPerkService.lua').read_text()
if want == 'sailing':
    live, out = pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3])
    for path in ['Diving.' + m for m in ['DiveConfig', 'DivePlaces', 'DivePlaceFinds', 'DiveSites', 'DiveItems', 'DiveRules']] + ['Ships.' + m for m in ['ShipConfig', 'ShipSim', 'ShipDeck']] + ['Skills.SkillConfig']:
        f = 'ReplicatedStorage.%s.lua' % path
        mods[path.split('.')[-1]] = ((out if (out / f).exists() else live) / f).read_text()
    mods['SailingJob'] = (root / 'server/SailingJob.lua').read_text()
if want == 'gear':  # the scripts as the dry run of patches_gear writes them, on top of the folder they were made from: gear <live> <out>
    live, out = pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3])
    def script(f): return ((out if (out / (f + '.lua')).exists() else live) / (f + '.lua')).read_text().replace('\r\n', '\n')
    for path in ['Craft.CraftConfig', 'Craft.CraftData', 'Craft.RecipeConfig', 'Craft.Recipes', 'EquipmentData', 'WardrobeConfig']: mods[path.split('.')[-1]] = script('ReplicatedStorage.' + path)
    for m in ['CraftService', 'SmithingService', 'Wardrobe']: mods[m] = script('ServerScriptService.' + m)
    mods['GearConfig'] = (root / 'shared/GearConfig.lua').read_text(); mods['GearService'] = (root / 'server/GearService.lua').read_text()
    gs = script('ServerScriptService.GameServer'); a = gs.index('local PIECE = '); b = gs.index('\nend\n', gs.index('local function unpackList')) + 5
    mods['PackLists'] = 'local DEF = require({ __mod = "ItemData" }).Items\nlocal ITEMS = { BagSlots = 28, BarSlots = 8 }\n' + gs[a:b] + '\nreturn { packList, unpackList }'
    c = gs.index('local function carry(c, player)'); d = gs.index('\nend\n', c) + 5
    mk = script('ServerScriptService.MarketService'); e = mk.index('local PIECE = '); g = mk.index('local function buyLimitLeft')
    mods['MarketPart'] = 'return function(S, D)\nlocal M = {}\n' + mk[e:g] + '\nreturn { tradeCount, removeTradeable }\nend'
if want == 'server':
    live = pathlib.Path(sys.argv[2])
    spec = importlib.util.spec_from_file_location('patches', root / 'patches.py'); P = importlib.util.module_from_spec(spec); spec.loader.exec_module(P)
    patches = dict(P.PATCHES)
    for m in ['SkillConfig', 'SkillData']:
        path = 'ReplicatedStorage.Skills.' + m
        src = (live / (path + '.lua')).read_text().replace('\r\n', '\n')
        for a, r in patches.get(path, []): src = src if r and r in src else src.replace(a, r)
        mods[m] = src
    game = (live / 'ServerScriptService.GameServer.lua').read_text().replace('\r\n', '\n')
    for a, r in patches['ServerScriptService.GameServer']:
        if r and r in game: continue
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
text = (here / (want + '.test.luau')).read_text()
if want in ('deeds', 'groups', 'gearcards', 'body', 'camp', 'rescue', 'beasts', 'lamp', 'footwork', 'cook'):
    # the same stand-in fight as the abilities, but with the real CardEffects behind it
    stage = (here / 'abilities.test.luau').read_text().split('---------------------------------------------------------------- the rules of casting')[0]
    a, b = stage.index('MODS.CardEffects = function()'), stage.index('local A = require({ __mod = "AbilityService" })')
    text = stage[:a] + stage[b:] + text
s += '\n' + text
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(s)
sys.exit(subprocess.call(['/opt/luau/luau', f.name]))

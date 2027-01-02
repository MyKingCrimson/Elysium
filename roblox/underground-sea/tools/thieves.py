#!/usr/bin/env python3
"""Builds install/13_lamp_thieves.lua out of lamp-thieves/. Usage: thieves.py <Stalk.json> <Snuffer.json>"""
import json, re, sys
from pathlib import Path
HERE = Path(__file__).resolve().parent.parent
SRC = HERE / 'lamp-thieves'
def source(name):
    s = (SRC / name).read_text()
    assert ']=====]' not in s
    return re.sub(r'require\("\./(\w+)"\)', r'require(script.Parent.\1)', s)
meshes = []
for kind, path in zip(('Stalk', 'Snuffer'), sys.argv[1:3]):
    for p in json.loads(Path(path).read_text())[kind.lower()]['pieces']:
        meshes.append('\t%s = { kind = "%s", piece = "%s", detail = "%s", size = { %s } },\n' % (p['mesh'], kind, p['piece'], p['detail'], ', '.join(map(str, p['size']))))
scripts = [('', n, 'ModuleScript', n + '.lua') for n in ('LivePose', 'StalkRig', 'StalkMotion', 'SnufferRig', 'SnufferMotion', 'LampThiefData', 'LampThiefRoad', 'LampThiefMind')]
scripts += [('ServerScriptService', 'LampThiefService', 'ModuleScript', 'LampThiefService.lua'), ('ServerScriptService', 'LampThiefServer', 'Script', 'LampThiefServer.server.lua'),
            ('StarterPlayer.StarterPlayerScripts', 'LampThiefClient', 'LocalScript', 'LampThiefClient.client.lua')]
text = (HERE / 'tools/thieves.lua').read_text()
base = (HERE / 'tools/base.lua').read_text()
text = text.replace('--@BASE\n', base).replace('@MESHES', ''.join(meshes))
text = text.replace('@SCRIPTS', ''.join('\t{ "%s", "%s", "%s", [=====[%s]=====] },\n' % (a, b, c, source(f)) for a, b, c, f in scripts))
(HERE / 'install/13_lamp_thieves.lua').write_text(text)
print(len(meshes), 'meshes,', len(scripts), 'scripts,', len(text), 'bytes')

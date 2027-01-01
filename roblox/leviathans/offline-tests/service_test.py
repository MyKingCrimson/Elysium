"""Runs the real server glue (LeviathanService, SeaFavourService) and client against stand-ins for Roblox, the sea and the ships.
Usage: python3 roblox/leviathans/offline-tests/service_test.py <path to luau>"""
import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); SET = os.path.dirname(HERE)
LUAU = sys.argv[1] if len(sys.argv) > 1 else 'luau'
MODS = ["LeviathanConfig", "LeviathanData", "LeviathanItems", "LeviathanBoxes", "LeviathanBoxesLive", "LeviathanHitbox", "LeviathanHunt", "LeviathanBelow", "LeviathanRealms", "SeaFavour", "LeviathanClient", "SeaFavourService", "LeviathanService"]
def src(n):
    s = open(os.path.join(SET, n + '.lua'), encoding='utf-8').read().replace('--!strict\n', '\n')
    return 'MODS["%s"] = function(script, game, workspace, require)\n%s\nend\n' % (n, s)
out = open(os.path.join(HERE, 'service_stubs.luau'), encoding='utf-8').read() + '\n' + ''.join(map(src, MODS)) + open(os.path.join(HERE, 'service_test.luau'), encoding='utf-8').read()
with tempfile.TemporaryDirectory() as d:
    p = os.path.join(d, 'all.luau'); open(p, 'w', encoding='utf-8').write(out)
    sys.exit(subprocess.run([LUAU, p]).returncode)

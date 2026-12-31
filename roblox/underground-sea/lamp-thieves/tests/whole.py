#!/usr/bin/env python3
"""Installs 13_lamp_thieves.lua into a pretended Studio and plays visits: the server's service and one client on the same ship.
Usage: whole.py <luau> [kind hull guard hurt]   (tools/thieves.py first)"""
import subprocess, sys, tempfile, os
from pathlib import Path
HERE = Path(__file__).resolve().parent
SEA = HERE.parent.parent
mock = (SEA / 'tools/mock.luau').read_text().replace('os.date=nil', '')
game_ = (HERE / 'whole.luau').read_text()
inst = (SEA / 'install/13_lamp_thieves.lua').read_text()
def lit(s): return '[======[\n' + s + ']======]'
args = (sys.argv[2:] + ['Stalk', 'Jaeger', '0', '0'][len(sys.argv) - 2:]) if len(sys.argv) < 6 else sys.argv[2:6]
head = 'KIND,HULL,GUARD,HURT="%s","%s",%s,%s\n' % tuple(args)
text = '\n'.join([mock, head, 'INSTALL=' + lit(inst), 'BELOW=' + lit((SEA / 'Below.lua').read_text()), game_])
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(text)
r = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True, timeout=100)
print((r.stdout + r.stderr)[-6000:]); (None if "-k" in os.environ.get("KEEP","") else os.unlink(f.name))

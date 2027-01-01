"""Runs OilService and OilView against a small stand-in for the engine: spill, replicate, draw, burn, put out.
Usage: python3 roblox/oilfire/test/game_test.py <luau>"""
import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'src')
MODULES = {'OilConfig': 'shared', 'OilField': 'shared', 'OilStore': 'shared', 'OilLook': 'shared', 'OilSheet': 'shared', 'OilWater': 'shared', 'OilView': 'client', 'OilService': 'server'}
out = [open(os.path.join(HERE, 'stand_in.luau'), encoding='utf-8').read()]
for name, where in MODULES.items():
    parent = 'ServerScriptService' if where == 'server' else 'OilFire'
    src = open(os.path.join(SRC, where, name + '.lua'), encoding='utf-8').read().replace('--!strict', '')
    out.append(f'module({parent}, "{name}", function(script)\n{src}\nend)')
out.append(open(os.path.join(HERE, 'game_case.luau'), encoding='utf-8').read())
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False, encoding='utf-8') as f:
    f.write('\n'.join(out))
run = subprocess.run([sys.argv[1], '--codegen', f.name])
os.unlink(f.name)
sys.exit(run.returncode)

"""Runs the roof of ash against the stand-in of roblox/oilfire/test.  Usage: python3 roblox/ashroof/test/test.py <luau>"""
import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
def read(*p):
    return open(os.path.join(HERE, *p), encoding='utf-8').read()
out = [read('..', '..', 'oilfire', 'test', 'stand_in.luau')]
case = read('case.luau').split('local AshRoof, View = require')
out.append(case[0])
for name, where in (('AshRoof', 'shared'), ('AshStain', 'shared'), ('AshStainView', 'client'), ('AshNear', 'client'), ('AshRoofView', 'client')):
    body = read("..", "src", where, name + ".lua").replace("--!strict", "")
    out.append(f'module(ReplicatedStorage, "{name}", function()\nlocal script = {{ Parent = ReplicatedStorage }}\n{body}\nend)')
out.append('local AshRoof, View = require' + case[1])
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False, encoding='utf-8') as f:
    f.write('\n'.join(out))
run = subprocess.run([sys.argv[1], '--codegen', f.name])
os.unlink(f.name)
sys.exit(run.returncode)

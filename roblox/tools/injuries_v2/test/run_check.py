"""Runs check_anatomy.luau against a SpellData (default roblox/src/shared/SpellData.lua, or the path given) with the Luau CLI (path in LUAU, default luau)."""
import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..'))
DATA = sys.argv[1] if len(sys.argv) > 1 else os.path.join(REPO, 'roblox', 'src', 'shared', 'SpellData.lua')
data = open(DATA, encoding='utf-8').read().replace('--!strict', '')
test = open(os.path.join(HERE, 'check_anatomy.luau'), encoding='utf-8').read().replace('\n--@DATA\n', '\n' + data + '\n')
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f:
    f.write(test)
sys.exit(subprocess.call([os.environ.get('LUAU', 'luau'), f.name]))

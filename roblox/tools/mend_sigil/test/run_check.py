"""Plays SigilFX against stubs in the Luau CLI: every quality level, casts that land, break, get lost or lose their
target; checks strokes, cleanup and pooling, then the casting arm of SpellFX. Usage: LUAU=/path/to/luau python3 run_check.py"""
import os, re, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
SHARED = os.path.abspath(os.path.join(HERE, '..', '..', '..', 'src', 'shared'))
def module(name):
    src = open(os.path.join(SHARED, name + '.lua'), encoding='utf-8').read().replace('--!strict', '')
    src = re.sub(r'^local ReplicatedStorage = .*$', '', src, flags=re.M)
    src = re.sub(r'\(?require(?: :: any\))?\(ReplicatedStorage:WaitForChild\("(\w+)"\)\)', r'\1', src)
    src = re.sub(r'^export type', 'type', src, flags=re.M)
    return 'local %s = (function()\n%s\nend)()\n' % (name, src)
colours = dict(re.findall(r'^\t\t?(\w+) = hex\("#(\w{6})"\)', open(os.path.join(SHARED, 'ElysiumTheme.lua'), encoding='utf-8').read().split('\n}\n')[0], flags=re.M))
theme = 'local ElysiumTheme = { Color = {' + ', '.join('%s = Color3.fromRGB(%d, %d, %d)' % (k, int(v[:2], 16), int(v[2:4], 16), int(v[4:], 16)) for k, v in colours.items()) + '} }\n'
read = lambda f: open(os.path.join(HERE, f), encoding='utf-8').read()
code = read('stubs.luau') + theme + module('ObjectPool') + module('SpellData') + module('SigilFX') + read('check_sigil.luau')
spell = open(os.path.join(SHARED, 'SpellFX.lua'), encoding='utf-8').read()
arm = spell[spell.index('-- The arm a caster holds the sigil on'):spell.index('-- The front of the body part a region sits on')]
good = True
for name, text in (('sigil', code), ('arm', read('check_arm.luau').replace('--@DATA', theme + module('SpellData') + module('MendBody')).replace('--@ARM', arm))):
    with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f:
        f.write(text)
    out = subprocess.run([os.environ.get('LUAU', 'luau'), f.name], capture_output=True, text=True)
    print(out.stdout + out.stderr)
    good = good and ' 0 failures' in out.stdout
sys.exit(0 if good else 1)

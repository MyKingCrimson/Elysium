"""Tries an installer of place_patch.py on the scripts before it: check, install, again, undo. Usage: place_patch_test.py <luau> <installer> <old commit> file=path ... """
import subprocess, sys, tempfile
luau, inst, old = sys.argv[1:4]; t = open(inst, encoding='utf-8').read(); q = lambda s: '[=====[\n' + s + ']=====]'
src = 'local S={}\n'
for p in sys.argv[4:]:
    f, path = p.split('='); src += 'S["%s"]={Source=%s}\n' % (path, q(subprocess.run(['git', 'show', f'{old}:{f}'], capture_output=True, text=True, check=True).stdout))
src += '''local first={} for k,v in S do first[k]=v.Source end
local function node(path) return setmetatable({FindFirstChild=function(_,n) local p=if path=="" then n else path.."."..n return S[p] or node(p) end},{}) end
local game={GetService=function(_,n) return node(n) end}
'''
run = lambda m, n: 'local function %s()\n%s\nend\n' % (n, t.replace('local MODE = "check"', 'local MODE = "%s"' % m, 1).replace('node = node and (if node == game', 'node = node and (if node == game'))
src += run('check', 'C') + run('install', 'I') + run('undo', 'U')
src += 'print(C()) print(I()) local a={} for k,v in S do a[k]=v.Source end print(I()) for k,v in S do assert(a[k]==v.Source) end\n'
for p in sys.argv[4:]:
    f, path = p.split('='); src += 'assert(S["%s"].Source==%s,"not the new file: %s")\n' % (path, q(open(f, encoding='utf-8').read()), path)
src += 'print(U()) for k,v in S do assert(first[k]==v.Source,"undo") end print("patch test ok")\n'
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False, encoding='utf-8') as f: f.write(src)
sys.exit(subprocess.run([luau, f.name]).returncode)

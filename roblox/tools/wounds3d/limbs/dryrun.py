"""python3 dryrun.py LUAU SCRIPTS OUT_DIR   runs the installer on a pretend place: check changes nothing, install gives OUT_DIR/after, a second time changes
nothing, undo gives every script back letter by letter, and a place where one line is missing stays whole."""
import pathlib, subprocess, sys, tempfile
from patches import PATCHES
luau, place, out = sys.argv[1], pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3])
paths = sorted({p for p, _, _ in PATCHES})
code = (out / 'install_limb_wounds.lua').read_text(encoding='utf8')
def q(s): return '"' + ''.join('\\%03d' % c for c in s.encode()) + '"'
read = lambda d, p: (d / (p + '.lua')).read_text(encoding='utf8').replace('\r', '')
s = 'local A, B = {}, {}\n' + ''.join(f'A["{p}"]={q(read(place, p))}\nB["{p}"]={q(read(out / "after", p))}\n' for p in paths) + '''
local live = table.clone(A)
local function node(path) return setmetatable({ FindFirstChild = function(_, name)
	local at = if path == "" then name else path .. "." .. name
	for p in live do if p == at or string.sub(p, 1, #at + 1) == at .. "." then return node(at) end end
	return nil end }, { __index = function(_, k) return if k == "Source" then live[path] else nil end, __newindex = function(_, k, v) assert(k == "Source") live[path] = v end }) end
game = node("")
local function same(want, why) for p, text in want do assert(live[p] == text, why .. ": " .. p) end end
local function run(MODE) ''' + code.split('\n', 1)[1].replace('return table.concat(lines, "\\n")\n', '') + '''
end
run("check") same(A, "check") run("install") same(B, "install") run("install") same(B, "twice") run("check") same(B, "check after") run("undo") same(A, "undo") run("undo") same(A, "undo twice")
live["ReplicatedStorage.KoboldData"] = "nothing" run("install")
for p in A do if p ~= "ReplicatedStorage.KoboldData" then assert(live[p] == A[p], "must stay whole") end end
print("dry run: all ok")
'''
s = s.replace('local function node(', 'local node\nfunction node(', 1)
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(s)
r = subprocess.run([luau, f.name], capture_output=True, text=True); print((r.stdout + r.stderr)[-2500:]); sys.exit('all ok' not in r.stdout)

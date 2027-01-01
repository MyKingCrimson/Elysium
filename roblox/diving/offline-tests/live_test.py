"""Runs the built install_diving.lua over the scripts of a real place file and says what it changes there.
Usage: python3 roblox/diving/offline-tests/live_test.py <luau> <folder with ALL exported scripts of the place, named <path>.lua>
Other threads' marks ([Elysium...]) in the scripts it touches must all still stand afterwards."""
import os, re, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); ROBLOX = os.path.dirname(os.path.dirname(HERE))
luau, folder = sys.argv[1], sys.argv[2]
sys.argv = [sys.argv[0], '--set', 'diving']; sys.path.insert(0, os.path.join(ROBLOX, 'loot'))
import build_install as B
text = open(os.path.join(HERE, 'install_test.py'), encoding='utf-8').read()
code = text[text.index("code = r'''") + 11:text.index('local function same(')].replace('local print = function() end\n', '')
wanted = {p for p, _ in B.PATCHES}
start = {}
for f in os.listdir(folder):
    p = f[:-4]
    if f.endswith('.lua') and (p in wanted or p.startswith(('ReplicatedStorage.Diving.', 'ServerScriptService.Dive')) or 'DivingInstallBackup' in p):
        start[p] = open(os.path.join(folder, f), encoding='utf-8').read().replace('\r\n', '\n')
missing = wanted - set(start)
lines = ['local START = {}'] + ['START["%s"] = %s' % (p, B.long(s)) for p, s in start.items()]
kept = tuple(B.KEPT)
pieces = [(p, r[len(a):] if r.startswith(a) else r[:-len(a)] if r.endswith(a) else r) for p, ps in B.PATCHES for a, r in ps]
lines += ['local PIECES = { %s }' % ', '.join('{ "%s", %s }' % (p, B.long(x.split('\n')[0] if x.startswith(kept) else x)) for p, x in pieces)]
lines += ['local function INSTALL()\n%s\nend' % B.build()]
code = code.replace('if path:find("Server$") then "Script"', 'if path:find("Server$") then "Script" elseif path:find("InstallBackup$") then "Folder"')
code += '''
local function marks(s) local t = {} for m in s:gmatch("%[Elysium%w+%]") do t[m] = (t[m] or 0) + 1 end return t end
INSTALL() local now, same, new = snap(), 0, 0
for path, src in START do
	local got = now["." .. path]
	if path:find("InstallBackup") then continue end
	assert(got, path .. " is gone")
	for m, n in marks(src) do
		if m == "[ElysiumDiving]" then continue end
		local left = marks(got)[m] or 0
		if left < n then print("FEWER MARKS", path, m, n, left) new += 1 end
	end
	if got:sub(-#src) == src then same += 1 else print("changed", path) end
end
print(("live_test: %d scripts as they were, %d lost marks"):format(same, new))
assert(new == 0)
for _, p in PIECES do -- each piece exactly once, whatever earlier installs left
	local s, n, at = now["." .. p[1]], 0, 1
	while true do local i = s:find(p[2], at, true) if not i then break end n += 1 at = i + #p[2] end
	assert(n == 1, ("%s holds a piece %d times: %s"):format(p[1], n, p[2]:sub(1, 90)))
end
INSTALL() for k, v in snap() do assert(now[k] == v, "a second run changes " .. k) end
print("every piece stands once, a second run changes nothing")
'''
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False, encoding='utf-8') as f:
    f.write('local game, Instance\n' + '\n'.join(lines) + '\ndo\n' + code.replace('local game = ', 'game = ').replace('local Instance = ', 'Instance = ') + '\nend\n')
if missing: print('not in the folder:', sorted(missing))
r = subprocess.run([luau, f.name]); os.unlink(f.name); sys.exit(r.returncode)

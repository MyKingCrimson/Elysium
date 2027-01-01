"""Writes the undo script of an installer, and tries install, second install and undo on the scripts of a place.
Usage: python3 roblox/oilfire/make_undo.py [--set oilfire|ashroof] [<folder from rbxl_scripts.py> <luau>]"""
import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
SET = 'oilfire'
if sys.argv[1:2] == ['--set']:
    SET = sys.argv[2]
    del sys.argv[1:3]
sys.path.insert(0, os.path.join(HERE, '..', SET))
import patches as q
INSTALL = os.path.join(HERE, '..', 'install', q.OUT)
UNDO = os.path.join(HERE, '..', 'install', q.OUT.replace('install_', 'undo_'))


def long(s):
    n = 1
    while ('[' + '=' * n + '[') in s or (']' + '=' * n + ']') in s:
        n += 1
    return '[' + '=' * n + '[\n' + s + ']' + '=' * n + ']'


def undo():
    out = ['-- Takes ' + q.OUT + ''' back out. Run in Edit mode. Only what that installer put in is removed; later changes of others stay.
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local PATCHES = {}''']
    for path, hunks in q.PATCHES:
        out.append('table.insert(PATCHES, { path = "%s", hunks = { %s } })' % (path, ', '.join('{ %s, %s }' % (long(a), long(r)) for a, r in hunks)))
    out.append('local NEW = { %s }' % ', '.join('"%s"' % n[0] for n in reversed(q.NEW)))
    out.append('''local planned = {}
for _, p in PATCHES do
	local s = find(p.path)
	assert(s, "missing script " .. p.path)
	local src = s.Source:gsub("\\r\\n", "\\n")
	for i, h in p.hunks do
		local at = string.find(src, h[2], 1, true)
		if at then
			src = src:sub(1, at - 1) .. h[1] .. src:sub(at + #h[2])
		else
			print(("[__NAME__Undo] piece %d of %s is not there as installed: left alone"):format(i, p.path))
		end
	end
	table.insert(planned, { s, src })
end
for _, p in planned do
	p[1].Source = p[2]
end
for _, path in NEW do
	local s = find(path)
	if s then
		s.Parent = nil
	end
end
print("[__NAME__Undo] done")''')
    return ('\n'.join(out) + '\n').replace('__NAME__', q.NAME)


TREE = '''local function new(c, n)
	local t = { ClassName = c, Name = n, kids = {}, Source = "", Value = "" }
	function t:IsA(k) return k == c or (k == "LuaSourceContainer" and c:find("Script") ~= nil) or (k == "BaseScript" and c ~= "ModuleScript" and c:find("Script") ~= nil) end
	function t:FindFirstChild(k) for _, x in t.kids do if x.Name == k then return x end end end
	function t:Clone() local x = new(c, t.Name) x.Source = t.Source return x end
	return setmetatable({}, { __index = function(_, k) return t[k] end, __newindex = function(s, k, v)
		if k == "Parent" then
			if t.P then table.remove(t.P.kids, table.find(t.P.kids, s)) end
			t.P = v
			if v then table.insert(v.kids, s) end
		elseif k ~= "Disabled" then t[k] = v end
	end })
end
local game = { all = {} }
function game:GetService(n) game.all[n] = game.all[n] or new("Service", n) return game.all[n] end
local Instance = { new = function(c) return new(c, c) end }
local was = {}
local function put(path, src)
	local a, b = path:match("^(.*)%.([^%.]+)$")
	local node
	for part in a:gmatch("[^%.]+") do
		if not node then node = game:GetService(part) else
			local x = node:FindFirstChild(part) or new("Folder", part)
			if not x.P then x.Parent = node end
			node = x
		end
	end
	local s = new("ModuleScript", b)
	s.Source, s.Parent = src, node
	was[path] = { s, src }
end
'''

if __name__ == '__main__':
    open(UNDO, 'w', encoding='utf-8', newline='\n').write(undo())
    print('wrote', UNDO)
    if len(sys.argv) > 2:
        inst, back = open(INSTALL, encoding='utf-8').read(), undo()
        run = [TREE] + ['put("%s", %s)' % (p, long(open(os.path.join(sys.argv[1], p + '.lua'), encoding='utf-8').read().replace('\r\n', '\n'))) for p, _ in q.PATCHES]
        run.append('local sp = game:GetService("StarterPlayer") if not sp:FindFirstChild("StarterPlayerScripts") then new("Folder", "StarterPlayerScripts").Parent = sp end')
        run += ['do', inst, 'end for p, w in was do assert(w[1].Source ~= w[2], "unchanged " .. p) w[3] = w[1].Source end',
                'do', inst, 'end for p, w in was do assert(w[1].Source == w[3], "the second run changed " .. p) end',
                'do', back, 'end for p, w in was do assert(w[1].Source == w[2], "not restored " .. p) end',
                'print("install, second install and undo: all right")']
        with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f:
            f.write('\n'.join(run))
        sys.exit(subprocess.run([sys.argv[2], f.name]).returncode)

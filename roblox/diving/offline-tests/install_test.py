"""Installs diving into a stand-in place and takes it out again: every script must come back letter for letter.
Usage: python3 roblox/diving/offline-tests/install_test.py <luau> [folder with exported scripts, named <path>.lua [an earlier install_diving.lua, to test the way up from it]]
Without the folder the repo's own sources are used, with diving's lines taken out."""
import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); ROBLOX = os.path.dirname(os.path.dirname(HERE))
sys.argv, luau, folder, earlier = [sys.argv[0], '--set', 'diving'], sys.argv[1], (sys.argv[2:] or [None])[0], (sys.argv[3:] or [None])[0]
sys.path.insert(0, os.path.join(ROBLOX, 'loot'))
import build_install as B
def source(path):
    if folder: return open(os.path.join(folder, path + '.lua'), encoding='utf-8').read().replace('\r\n', '\n')
    name = path.split('.')[-1]
    for root, _, files in os.walk(ROBLOX):
        if 'diving' in root or 'install' in root: continue
        for f in files:
            if f in (name + '.lua', name + '.server.lua', name + '.client.lua'):
                s = open(os.path.join(root, f), encoding='utf-8').read()
                if B.MARK in s: return s
    raise SystemExit('no source for ' + path)
start = {}
for path, ps in B.PATCHES:
    s = source(path)
    for a, r in reversed(ps): s = s.replace(r, a)
    if path.endswith('ElysiumTheme') and B.MARK in s:  # the repo keeps this block elsewhere in the file
        s = s.replace(ps[0][1][:-len(ps[0][0])], '')
    assert B.MARK not in s, path
    start[path] = s
start['StarterPlayer.StarterPlayerScripts.SeaSwim'] = "return 'the sea thread'"
lines = ['local START = {}'] + ['START["%s"] = %s' % (p, B.long(s)) for p, s in start.items()]
lines += ['local function INSTALL()\n%s\nend' % B.build(), 'local function UNDO()\n%s\nend' % B.undo(), 'local function FORCED()\n%s\nend' % B.undo().replace('FORCE = false', 'FORCE = true')]
lines += ['local function EARLIER()\n%s\nend' % (open(earlier, encoding='utf-8').read() if earlier else 'INSTALL()')]
lines += ['local function KEEP(MODE)\n%s\nend' % open(os.path.join(ROBLOX, 'diving/open-sea/keep_scripts.lua'), encoding='utf-8').read()]
code = r'''
local print = function() end
local M = {}
M.__index = M
function M:FindFirstChild(n) for _, c in self.kids do if c.Name == n then return c end end return nil end
function M:IsA(k) return k == self.ClassName or (k == "LuaSourceContainer" and self.Source ~= nil) or (k == "BaseScript" and self.ClassName ~= "ModuleScript" and self.Source ~= nil) end
function M:GetService(n) return self:FindFirstChild(n) end
function M:Destroy() self.Parent = nil end
M.__newindex = function(s, k, v)
	if k ~= "Parent" then rawset(s, k, v) return end
	local old = s.up
	if old then table.remove(old.kids, table.find(old.kids, s)) end
	rawset(s, "up", v) if v then table.insert(v.kids, s) end
end
local Instance = { new = function(class) return setmetatable({ ClassName = class, Name = class, kids = {}, Source = if class:find("Script") then "" else nil }, M) end }
function M:Clone() local c = Instance.new(self.ClassName) c.Name = self.Name c.Source = self.Source for _, k in self.kids do k:Clone().Parent = c end return c end
local game = Instance.new("Game")
local function put(path, class, src)
	local node, parts = game, path:split(".")
	for i, part in parts do
		local c = node:FindFirstChild(part)
		if not c then c = Instance.new(if i == #parts then class else "Folder") c.Name = part c.Parent = node end
		node = c
	end
	node.Source = src
end
for _, s in { "ServerStorage", "ReplicatedStorage", "ServerScriptService" } do local f = Instance.new("Folder") f.Name = s f.Parent = game end
for path, src in START do put(path, if path:find("Server$") then "Script" else "ModuleScript", src) end
local function snap() local t = {} local function walk(n, at) for _, c in n.kids do local p = at .. "." .. c.Name if c.Name ~= "DivingInstallReport" then t[p] = c.ClassName .. (c.Source or "") walk(c, p) end end end walk(game, "") return t end
local function same(a, b, what) for k, v in a do assert(b[k] == v, what .. ": " .. k) end for k in b do assert(a[k], what .. ": left over " .. k) end end
local before = snap()
INSTALL() local installed = snap() INSTALL() same(installed, snap(), "a second install changes nothing")
UNDO() same(before, snap(), "undo") assert(not pcall(UNDO), "nothing left to undo")
INSTALL() same(installed, snap(), "in again")
-- over an earlier version: the same as a fresh install, and it still comes out whole
UNDO() EARLIER() INSTALL() local up = snap() for k, v in installed do if not k:find("InstallBackup") then assert(up[k] == v, "from the earlier version: " .. k) end end
UNDO() same(before, snap(), "undo after the earlier version") INSTALL()
-- another thread wrote into one of diving's pieces: the undo stops before it touches anything, FORCE goes back to the backup
local cs = game:GetService("ServerScriptService"):FindFirstChild("CombatServer") cs.Source = cs.Source:gsub('local swim = f.char', 'local swim = --[[x]] f.char', 1)
local changed = snap() local ok, why = pcall(UNDO) assert(not ok and tostring(why):find("CombatServer"), why) same(changed, snap(), "all or nothing")
FORCED() same(before, snap(), "forced")
-- another thread wrote elsewhere in the same script: its lines stay
INSTALL() cs.Source ..= "\n-- later work" UNDO() assert(cs.Source == START["ServerScriptService.CombatServer"] .. "\n-- later work", "later work stays")
-- and lines between an anchor and its piece: nothing is written twice, and it still comes out
local gs = game:GetService("ServerScriptService"):FindFirstChild("GameServer")
INSTALL() local i = gs.Source:find("-- [ElysiumDiving] swimming", 1, true) gs.Source = gs.Source:sub(1, i - 1) .. "-- a neighbour\n" .. gs.Source:sub(i)
local once = gs.Source INSTALL() assert(gs.Source == once, "written twice") UNDO() assert(gs.Source:gsub("%-%- a neighbour\n", "") == START["ServerScriptService.GameServer"], "out again round a neighbour")
-- one step back: from the earlier version up, and down to it again
EARLIER() local was = snap() KEEP("keep") assert(not pcall(KEEP, "keep"), "kept twice") INSTALL() KEEP("undo") same(was, snap(), "one step back")
'''
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False, encoding='utf-8') as f:
    f.write('local game, Instance, print\n' + '\n'.join(lines) + '\ndo\n' + code.replace('local game = ', 'game = ').replace('local Instance = ', 'Instance = ').replace('local print = ', 'print = ') + '\nend\n')
r = subprocess.run([luau, f.name]); os.unlink(f.name)
if r.returncode == 0: print('install_test ok: in, twice, out, in, blocked, forced, later work kept, one step back')
sys.exit(r.returncode)

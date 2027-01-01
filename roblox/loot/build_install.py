"""Build an installer from a patch set: roblox/<set>/patches.py -> roblox/install/<OUT>.
Usage: python3 roblox/loot/build_install.py [--set loot|controls] [--dry <folder of scripts from rbxl_scripts.py>]
Default set: loot (roblox/install/install_loot.lua).
The installer adds LootConfig, LootService, LootClient and patches GameServer, InventoryClient,
AdminServer, AdminClient in place (anchors, all-or-nothing, backups in ServerStorage.LootInstallBackup)."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))
import importlib.util
SET = 'loot'
if '--set' in sys.argv:
    i = sys.argv.index('--set'); SET = sys.argv[i + 1]; del sys.argv[i:i + 2]
# --set progression:patches_cards reads roblox/progression/patches_cards.py
FOLDER, _, FILE = SET.partition(':')
_spec = importlib.util.spec_from_file_location('patches', os.path.join(REPO, 'roblox', FOLDER, (FILE or 'patches') + '.py'))
_mod = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(_mod)
PATCHES, NEW = _mod.PATCHES, _mod.NEW
NAME = getattr(_mod, 'NAME', 'Loot')
OUT = getattr(_mod, 'OUT', 'install_loot.lua')
# places that differ between two versions of a script: (path, [(anchor, text), (anchor, text)]), exactly one anchor fits
EITHER = getattr(_mod, 'EITHER', [])
UNDO = getattr(_mod, 'UNDO', None)  # a file name: also write a script that takes the set out again
MARK = getattr(_mod, 'MARK', None)
WAS = getattr(_mod, 'WAS', [])  # (path, was, now): pieces of an earlier install of this set, brought up to date before the hunks are looked for

def long(s):
    n = 1
    while ('[' + '=' * n + '[') in s or (']' + '=' * n + ']') in s: n += 1
    return '[' + '=' * n + '[\n' + s + ']' + '=' * n + ']'

def own(a, r):  # the same as the installer's own(): a piece is known by itself, not by its neighbour
    piece = r[len(a):] if len(r) > len(a) and r.startswith(a) else r[:-len(a)] if len(r) > len(a) and r.endswith(a) else r
    return piece if MARK and MARK in piece else r

def dry(folder):
    ok = True
    for path, ps in PATCHES:
        src = open(os.path.join(folder, path + '.lua'), encoding='utf-8').read().replace('\r\n', '\n')
        for a, r in ps:
            if own(a, r) in src: continue  # in place already, as the installer sees it
            n = src.count(a)
            if n != 1: print('ANCHOR', n, path, a[:60].replace('\n', ' ')); ok = False
            src = src.replace(a, r)
        for _, alts in [e for e in EITHER if e[0] == path]:
            if any(r in src for _, r in alts): continue
            fits = [(a, r) for a, r in alts if src.count(a) == 1]
            if len(fits) != 1: print('EITHER', len(fits), path, alts[0][0][:60].replace('\n', ' ')); ok = False; continue
            src = src.replace(*fits[0])
        if '--out' in sys.argv: open(os.path.join(sys.argv[sys.argv.index('--out') + 1], path + '.lua'), 'w', encoding='utf-8', newline='\n').write(src)
    return ok

KEEP = r'''
local first = not ServerStorage:FindFirstChild("__NAME__InstallBackup")'''
KEEP_NEW = r'''
if first then -- what stood in the place of a new script comes back with the undo
	for _, n in ipairs(NEW) do
		local was = find(n.path)
		if was then
			local copy = was:Clone()
			copy.Name = n.path
			if copy:IsA("BaseScript") then copy.Disabled = true end
			copy.Parent = backup
		end
	end
end'''

def build():
    out = ['-- Elysium: %s installer.' % NAME,
           '-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.',
                      'local report = {}',
           'local function log(s) table.insert(report, s) print("[%sInstall] " .. s) end' % NAME,
           'local function find(path)',
           '\tlocal node = game',
           '\tfor part in string.gmatch(path, "[^%.]+") do',
           '\t\tnode = node and (node == game and game:GetService(part) or node:FindFirstChild(part))',
           '\tend',
           '\treturn node',
           'end',
           'local NEW = {}', 'local PATCHES = {}']
    for path, cls, f in NEW:
        src = open(os.path.join(REPO, f), encoding='utf-8').read()
        out.append('table.insert(NEW, { path = %r, class = %r, source = %s })' % (path, cls, long(src)))
    for path, ps in PATCHES:
        items = ', '.join('{ %s, %s }' % (long(a), long(r)) for a, r in ps)
        either = ', '.join('{ %s }' % ', '.join('{ %s, %s }' % (long(a), long(r)) for a, r in alts) for q, alts in EITHER if q == path)
        out.append('table.insert(PATCHES, { path = %r, hunks = { %s }, either = { %s } })' % (path, items, either))
    out.append('local WAS = { %s }' % ', '.join('{ %r, %s, %s }' % (p, long(a), long(b)) for p, a, b in WAS))
    out.append(r'''
-- What a hunk adds beside its anchor. Other threads write between the two, so a piece is known by itself and not by its neighbour.
local MARK = "__MARK__"
local function own(a, r)
	local piece = r
	if #r > #a and r:sub(1, #a) == a then piece = r:sub(#a + 1) elseif #r > #a and r:sub(-#a) == a then piece = r:sub(1, #r - #a) end
	return string.find(piece, MARK, 1, true) and piece or r
end
-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for _, w in ipairs(WAS) do -- an earlier install of this set: its old lines first
		local at = w[1] == p.path and not string.find(src, w[3], 1, true) and string.find(src, w[2], 1, true)
		if at then
			src = src:sub(1, at - 1) .. w[3] .. src:sub(at + #w[2])
			applied += 1
		end
	end
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		local piece = own(a, r)
		local there = string.find(src, piece, 1, true)
		while there do -- earlier installs wrote the same piece again when another thread's lines had come between: one stays
			local again = string.find(src, piece, there + #piece, true)
			if not again then break end
			src = src:sub(1, again - 1) .. src:sub(again + #piece)
			applied += 1
		end
		if not there then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	for i, alts in ipairs(p.either) do
		local there, fits = false, nil
		for _, h in ipairs(alts) do
			if string.find(src, h[2], 1, true) then there = true end
			if string.find(src, h[1], 1, true) then fits = fits or h end
		end
		if not there then
			assert(fits, ("choice %d not found in %s"):format(i, p.path))
			local at = string.find(src, fits[1], 1, true)
			src = src:sub(1, at - 1) .. fits[2] .. src:sub(at + #fits[1])
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("__NAME__InstallBackup") or Instance.new("Folder")
backup.Name = "__NAME__InstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("__NAME__InstallReport") or Instance.new("StringValue")
rv.Name = "__NAME__InstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[__NAME__Install] done: " .. #planned .. " patched, " .. #NEW .. " written")
''')
    if UNDO:
        text = out[-1]
        a, b = 'local ServerStorage = game:GetService("ServerStorage")\n', '-- 3. new scripts'
        assert text.count(a) == 1 and text.count('\n' + b) == 1
        text = text.replace(a, a.rstrip('\n') + KEEP + '\n').replace('\n' + b, KEEP_NEW + '\n' + b)
        out[-1] = text
    return ('\n'.join(out) + '\n').replace('__NAME__', NAME).replace('__MARK__', MARK or 'this set has no mark')

def undo():
    """the way back: every hunk out again, new scripts away, replaced ones back; nothing is touched unless all of it can be"""
    out = ['-- Elysium: takes the %s set out again. Built by roblox/loot/build_install.py.' % NAME,
           '-- Run in Edit mode from the command bar. Safe to run twice. Imported models stay where they are.',
           'local FORCE = false -- true: scripts whose lines were changed since go back to their backup whole (loses what others added after the install)',
           'local NEW, PATCHES = {}, {}']
    for path, _, _ in NEW:
        out.append('table.insert(NEW, %r)' % path)
    for path, ps in PATCHES:
        out.append('table.insert(PATCHES, { path = %r, hunks = { %s } })' % (path, ', '.join('{ %s, %s }' % (long(a), long(r)) for a, r in ps)))
    out.append(r'''local MARK = "__MARK__"
local ServerStorage = game:GetService("ServerStorage")
local report = {}
local function log(s) table.insert(report, s) print("[__NAME__Undo] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local backup = ServerStorage:FindFirstChild("__NAME__InstallBackup")
assert(backup, "no __NAME__InstallBackup: this set is not installed here")
-- What a hunk adds beside its anchor. Other threads write between the two, so a piece is known by itself and not by its neighbour.
local function own(a, r)
	local piece = r
	if #r > #a and r:sub(1, #a) == a then piece = r:sub(#a + 1) elseif #r > #a and r:sub(-#a) == a then piece = r:sub(1, #r - #a) end
	return string.find(piece, MARK, 1, true) and piece or r
end
-- 1. work out every source first
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	if s then
		local src = s.Source:gsub("\r\n", "\n")
		for i = #p.hunks, 1, -1 do
			local a, r = p.hunks[i][1], p.hunks[i][2]
			local at = string.find(src, r, 1, true)
			if at then
				src = src:sub(1, at - 1) .. a .. src:sub(at + #r)
			else -- another thread's lines stand between the anchor and the piece
				local piece = own(a, r)
				at = piece ~= r and string.find(src, piece, 1, true)
				if at then src = src:sub(1, at - 1) .. src:sub(at + #piece) end
			end
		end
		if string.find(src, MARK, 1, true) then
			local was = backup:FindFirstChild(p.path)
			assert(FORCE and was, "changed since the install, nothing touched: " .. p.path .. " (set FORCE to put its backup back)")
			src = was.Source
			log("backup put back whole: " .. p.path)
		end
		table.insert(planned, { script = s, source = src, path = p.path })
	end
end
-- 2. patched scripts back
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log("cleaned " .. p.path)
end
-- 3. new scripts away, or back to what stood there. Children first, so a parent takes nothing along
for i = #NEW, 1, -1 do
	local path = NEW[i]
	local s, was = find(path), backup:FindFirstChild(path)
	if s and was and was.ClassName == s.ClassName then
		s.Source = was.Source
		log("put back " .. path)
	elseif s then
		s:Destroy()
		log("removed " .. path)
	end
end
backup:Destroy()
local rv = ServerStorage:FindFirstChild("__NAME__InstallReport") or Instance.new("StringValue")
rv.Name = "__NAME__InstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. " undone\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[__NAME__Undo] done")
''')
    return ('\n'.join(out) + '\n').replace('__NAME__', NAME).replace('__MARK__', MARK)

if __name__ == '__main__':
    if len(sys.argv) > 2 and sys.argv[1] == '--dry':
        print('dry run ok' if dry(sys.argv[2]) else 'DRY RUN FAILED'); sys.exit(0)
    dst = os.path.join(REPO, 'roblox', 'install', OUT)
    open(dst, 'w', encoding='utf-8', newline='\n').write(build())
    print('wrote', dst, os.path.getsize(dst))
    if UNDO:
        dst = os.path.join(REPO, 'roblox', 'install', UNDO)
        open(dst, 'w', encoding='utf-8', newline='\n').write(undo())
        print('wrote', dst, os.path.getsize(dst))

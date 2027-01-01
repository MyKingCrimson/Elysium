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
_spec = importlib.util.spec_from_file_location('patches', os.path.join(REPO, 'roblox', SET, 'patches.py'))
_mod = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(_mod)
PATCHES, NEW = _mod.PATCHES, _mod.NEW
NAME = getattr(_mod, 'NAME', 'Loot')
OUT = getattr(_mod, 'OUT', 'install_loot.lua')

RENEW = getattr(_mod, 'RENEW', None)  # a mark such as '[ElysiumX]': an older block from '-- [ElysiumX]' to '-- [ElysiumX] end' is taken out first

def long(s):
    n = 1
    while ('[' + '=' * n + '[') in s or (']' + '=' * n + ']') in s: n += 1
    return '[' + '=' * n + '[\n' + s + ']' + '=' * n + ']'

def dry(folder):
    ok = True
    for path, ps in PATCHES:
        src = open(os.path.join(folder, path + '.lua'), encoding='utf-8').read().replace('\r\n', '\n')
        for a, r in ps:
            if r in src: continue
            n = src.count(a)
            if n != 1: print('ANCHOR', n, path, a[:60].replace('\n', ' ')); ok = False
            src = src.replace(a, r)
    return ok

OLDER = '''\t\t\tlocal last = "-- " .. RENEW .. " end\\n"
\t\t\tif string.find(r, last, 1, true) then -- an older block of ours goes first, or it would stand there twice
\t\t\t\tlocal from = string.find(src, "-- " .. RENEW, 1, true)
\t\t\t\tlocal _, to = string.find(src, last, 1, true)
\t\t\t\tif from and to and from < to then
\t\t\t\t\twhile from > 1 and string.sub(src, from - 1, from - 1) ~= "\\n" do from -= 1 end
\t\t\t\t\tsrc = string.sub(src, 1, from - 1) .. string.sub(src, to + 1)
\t\t\t\tend
\t\t\tend
'''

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
           'local NEW = {}', 'local PATCHES = {}'] + (['local RENEW = %r' % RENEW] if RENEW else [])
    for path, cls, f in NEW:
        src = open(os.path.join(REPO, f), encoding='utf-8').read()
        out.append('table.insert(NEW, { path = %r, class = %r, source = %s })' % (path, cls, long(src)))
    for path, ps in PATCHES:
        items = ', '.join('{ %s, %s }' % (long(a), long(r)) for a, r in ps)
        out.append('table.insert(PATCHES, { path = %r, hunks = { %s } })' % (path, items))
    out.append(r'''
-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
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
    text = '\n'.join(out) + '\n'
    if RENEW:
        at = '\t\tif not string.find(src, r, 1, true) then\n'
        assert text.count(at) == 1
        text = text.replace(at, at + OLDER)
    return text.replace('__NAME__', NAME)

if __name__ == '__main__':
    if len(sys.argv) > 2 and sys.argv[1] == '--dry':
        print('dry run ok' if dry(sys.argv[2]) else 'DRY RUN FAILED'); sys.exit(0)
    dst = os.path.join(REPO, 'roblox', 'install', OUT)
    open(dst, 'w', encoding='utf-8', newline='\n').write(build())
    print('wrote', dst, os.path.getsize(dst))

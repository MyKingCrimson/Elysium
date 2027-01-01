"""Writes one Studio installer for the wound scripts: python3 build.py SCRIPTS_OF_THE_PLACE OUT_DIR
SCRIPTS_OF_THE_PLACE is what tools/rbxl_scripts.py read from the place. A script that differs in the place from what it was
when this was built is left alone and reported, so another thread's newer change is never overwritten. The replaced scripts
go to ServerStorage.WoundsSurfaceInstallBackup; undo_wounds_surface.lua puts them back."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); SRC = os.path.join(HERE, '../../../src/shared')
place, out = sys.argv[1:3]
WHOLE = ['InjuryFX', 'LimbMend', 'ObjectPool', 'SpellData', 'SpellFX', 'WoundPieceData', 'WoundPieces']
NEW = ['BuildQueue', 'ArmourSurface', 'ArmourSurfaceData', 'ArmourSurfaceData1', 'ArmourSurfaceData2', 'ArmourSurfaceData3', 'ArmourPaintData']
SMALL = [
    ('ServerScriptService.AdminServer', '\tif heal then heal:Invoke(player.Character) end -- start from a whole body so the result is the same every time\n', '\tlocal hurt = false\n\tfor region in pairs(INJURY_MIX) do hurt = hurt or (player.Character:GetAttribute("Limb_" .. region) or 100) < 100 end\n\tif heal then heal:Invoke(player.Character) end -- start from a whole body so the result is the same every time\n\tif heal and hurt then -- the old marks close first; healed and hurt in one step is no change for the players\' screens\n\t\ttask.wait(2.4)\n\t\tif not player.Character then return { ok = false, msg = "You have no character." } end\n\tend\n'),
    ('ServerScriptService.AdminServer', 'local INJURY_CAUSES = { cut = true, pierce = true, blunt = true }', 'local INJURY_CAUSES = { cut = true, pierce = true, blunt = true, claw = true, bite = true }'),
    ('StarterPlayer.StarterPlayerScripts.AdminClient', '{ "blunt", "Blunt" } }) do', '{ "blunt", "Blunt" }, { "claw", "Claw" }, { "bite", "Bite" } }) do'),
]
def read(p): return open(p, encoding='utf8').read().replace('\r', '')
def total(s):
    h = 5381
    for b in s.encode(): h = (h * 33 + b) % 4294967296
    return h
def quote(s):
    n = 1
    while ']' + '=' * n + ']' in s or s.endswith(']' + '=' * n): n += 1
    return '[' + '=' * n + '[\n' + s + ']' + '=' * n + ']'
jobs = []
for name in WHOLE + ['LimbService']:
    old = read(os.path.join(place, ('ServerScriptService.' if name == 'LimbService' else 'ReplicatedStorage.') + name + '.lua'))
    src = read(os.path.join(SRC, '../server' if name == 'LimbService' else '.', name + '.lua'))
    jobs.append('{%r,%d,%d,%s}' % (('ServerScriptService.' if name == 'LimbService' else 'ReplicatedStorage.') + name, len(old.encode()), total(old), quote(src)))
for name in NEW: jobs.append('{%r,0,0,%s}' % ('ReplicatedStorage.' + name, quote(read(os.path.join(SRC, name + '.lua')))))
for path, a, b in SMALL:
    assert read(os.path.join(place, path + '.lua')).count(a) == 1, path
RUN = '''
local function find(path)
	local at: any = game
	for _, name in string.split(path, ".") do at = at and at:FindFirstChild(name) end
	return at
end
local function total(s)
	local h = 5381
	for i = 1, #s do h = (h * 33 + string.byte(s, i)) % 4294967296 end
	return h
end
local lines, ready = {}, {}
local fresh: { [string]: string } = {}
for _, job in jobs do
	local at = find(job[1])
	local now = at and (string.gsub(at.Source, "\\r", ""))
	local new = (string.gsub(job[4], "\\r", ""))
	if now == new then table.insert(lines, "already new " .. job[1])
	elseif job[2] == 0 and at == nil or now and #now == job[2] and total(now) == job[3] then table.insert(ready, { job[1], at, new })
	else table.insert(lines, "CHANGED IN THE PLACE " .. job[1]) end
end
for _, job in small do
	local at = find(job[1])
	local now = fresh[job[1]] or at and (string.gsub(at.Source, "\\r", "")) or "" -- a script can have several patches
	local from, to = string.find(now, job[2], 1, true)
	if string.find(now, job[3], 1, true) then table.insert(lines, "already new " .. job[1])
	elseif from and not string.find(now, job[2], to + 1, true) then
		fresh[job[1]] = string.sub(now, 1, from - 1) .. job[3] .. string.sub(now, to + 1)
		table.insert(ready, { job[1], at, fresh[job[1]] })
	else table.insert(lines, "CHANGED IN THE PLACE " .. job[1]) end
end
local bad = false
for _, line in lines do bad = bad or string.find(line, "CHANGED") ~= nil end
if bad then
	table.insert(lines, 1, "NOTHING INSTALLED")
else
	local store = game:GetService("ServerStorage")
	local before = store:FindFirstChild("WoundsSurfaceInstallBackup") or Instance.new("Folder")
	before.Name = "WoundsSurfaceInstallBackup"
	before.Parent = store
	for _, job in ready do
		local path, at, new = job[1], job[2], job[3]
		if at then
			if not before:FindFirstChild(path) then
				local copy = Instance.new("StringValue")
				copy.Name, copy.Value = path, at.Source
				copy.Parent = before
			end
			at.Source = new
		else
			local made = Instance.new("ModuleScript")
			made.Name, made.Source = string.match(path, "[^.]+$"), new
			made.Parent = game:GetService("ReplicatedStorage")
			local mark = Instance.new("StringValue")
			mark.Name, mark.Value = path, "NEW"
			mark.Parent = before
		end
		table.insert(lines, "installed " .. path)
	end
end
game:GetService("Selection"):Set({})
print(table.concat(lines, "\\n"))
return table.concat(lines, "\\n")
'''
os.makedirs(out, exist_ok=True)
text = 'local jobs = {\n' + ',\n'.join(jobs) + '}\nlocal small = {\n' + ',\n'.join('{%r,%s,%s}' % (p, quote(a), quote(b)) for p, a, b in SMALL) + '}\n' + RUN
open(os.path.join(out, 'install_wounds_surface.lua'), 'w', newline='\n').write(text)
open(os.path.join(out, 'undo_wounds_surface.lua'), 'w', newline='\n').write('''local before = assert(game:GetService("ServerStorage"):FindFirstChild("WoundsSurfaceInstallBackup"), "nothing to undo")
for _, kept in before:GetChildren() do
	local at: any = game
	for _, name in string.split(kept.Name, ".") do at = at and at:FindFirstChild(name) end
	if at and kept.Value == "NEW" then at.Parent = nil elseif at then at.Source = kept.Value end
end
before.Parent = nil
return "undone"
''')
print(len(text), 'characters')

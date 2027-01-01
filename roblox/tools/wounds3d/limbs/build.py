"""python3 build.py SCRIPTS OUT_DIR   SCRIPTS: the place's scripts as install_weapon_styles.lua (PR 53) leaves them (tools/rbxl_scripts.py reads them from a place).
Writes install_limb_wounds.lua (MODE check | install | undo) and, in OUT_DIR/after, the scripts as they are afterwards. It changes marked lines, never whole scripts."""
import pathlib, sys
from patches import PATCHES
place, out = map(pathlib.Path, sys.argv[1:3])
def quote(s):
    n = 1
    while ']' + '=' * n + ']' in s or s.endswith(']' + '=' * n): n += 1
    return '[' + '=' * n + '[\n' + s + ']' + '=' * n + ']'
after = {}
for path, a, b in PATCHES:
    s = after.get(path) or (place / (path + '.lua')).read_text(encoding='utf8').replace('\r', '')
    assert s.count(a) == 1, (path, a)
    after[path] = s.replace(a, b); assert after[path].count(b) == 1, (path, b)
(out / 'after').mkdir(parents=True, exist_ok=True)
for path, s in after.items(): (out / 'after' / (path + '.lua')).write_text(s, encoding='utf8', newline='\n')
text = '''local MODE = "check" -- "check" changes nothing; "install"; "undo" takes exactly these lines out again
-- Limb wounds and the marks players see: a creature's claws and teeth name their own mark, a thrust leaves another than a cut, a mark is not redrawn by a later bruise.
-- Comes after install_weapon_styles.lua. No uploads. Edit mode only.
local patches = {
''' + ',\n'.join('{%s,%s,%s}' % ('"' + p + '"', quote(a), quote(b)) for p, a, b in PATCHES) + '''}
local function find(path)
	local at: any = game
	for _, name in string.split(path, ".") do at = at and at:FindFirstChild(name) end
	return at
end
local function count(text, what)
	local n, at = 0, 1
	while true do
		local from, to = string.find(text, what, at, true)
		if not from then return n end
		n += 1
		at = to + 1
	end
end
local lines, order, was, now = {}, {}, {}, {}
local bad, already = 0, 0
for i = 1, #patches do
	local p = patches[if MODE == "undo" then #patches + 1 - i else i]
	local path, old, new = p[1], p[2], p[3]
	if MODE == "undo" then old, new = new, old end
	local at = find(path)
	if at and not now[path] then
		was[path] = at.Source
		now[path] = (string.gsub(at.Source, "\\r", ""))
		table.insert(order, path)
	end
	local text = now[path] or ""
	local longer, shorter = p[3], p[2]
	local has = count(text, longer) -- the new lines can hold the old ones, so look for the new first
	if MODE ~= "undo" and has == 1 then already += 1
	elseif MODE == "undo" and has == 0 and count(text, shorter) == 1 then already += 1
	elseif count(text, old) == 1 then
		local from, to = string.find(text, old, 1, true)
		now[path] = string.sub(text, 1, from - 1) .. new .. string.sub(text, to + 1)
	else
		bad += 1
		table.insert(lines, "DOES NOT FIT " .. path .. ": " .. string.sub(string.gsub(old, "%s+", " "), 1, 70))
	end
end
if bad > 0 then
	table.insert(lines, 1, "NOTHING CHANGED, " .. bad .. " places do not fit (is install_weapon_styles.lua in?)")
elseif MODE == "check" then
	table.insert(lines, "everything fits: " .. #patches .. " places in " .. #order .. " scripts, " .. already .. " already done")
else
	local n = 0
	for _, path in order do
		if now[path] ~= (string.gsub(was[path], "\\r", "")) then
			local at = find(path)
			at.Source = now[path]
			assert((string.gsub(at.Source, "\\r", "")) == now[path], path)
			n += 1
		end
	end
	table.insert(lines, MODE .. ": " .. n .. " scripts changed, " .. already .. " places already done")
end
print(table.concat(lines, "\\n"))
return table.concat(lines, "\\n")
'''
(out / 'install_limb_wounds.lua').write_text(text, encoding='utf8', newline='\n')
print(len(text), 'characters,', len(after), 'scripts')

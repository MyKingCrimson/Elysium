"""Makes a small installer out of what changed between two commits: text for text, so that lines other installers have put in stay where they are.
Usage: python3 roblox/tools/place_patch.py OLD NEW OUT.lua TITLE file=Path.In.The.Game ...   (MODE in the file: check, install, undo)"""
import difflib, subprocess, sys
old, new, out, title, pairs = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], [p.split('=') for p in sys.argv[5:]]
def read(c, f):
    return open(f, encoding='utf-8').read() if c == '.' else subprocess.run(['git', 'show', f'{c}:{f}'], capture_output=True, text=True, check=True).stdout
places = []
for f, path in pairs:
    a, b = read(old, f).split('\n'), read(new, f).split('\n'); A, B = '\n'.join(a), '\n'.join(b)
    hunks = [[i1, i2, j1, j2] for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes() if tag != 'equal']
    k = 0
    while k < len(hunks):
        i1, i2, j1, j2 = hunks[k]
        x, y = '\n'.join(a[i1:i2]), '\n'.join(b[j1:j2])
        while i1 == i2 or A.count(x) != 1 or B.count(y) != 1 or not y.strip():
            if k + 1 < len(hunks) and i2 >= hunks[k + 1][0]: # grown into the next change: one place of both
                _, i2, _, j2 = hunks.pop(k + 1)
            elif i1 > 0 and (k == 0 or i1 > hunks[k - 1][1]) and (i2 - i1) % 2 == 0: i1 -= 1; j1 -= 1
            else: i2 += 1; j2 += 1
            x, y = '\n'.join(a[i1:i2]), '\n'.join(b[j1:j2])
        hunks[k] = [i1, i2, j1, j2]; places.append((path, x, y)); k += 1
q = lambda t: '[==[\n' + t + ']==]'
body = '-- ' + title + '\nlocal MODE = "check" -- "check" changes nothing; "install"; "undo" takes exactly these places out again\nlocal PLACES = {\n'
body += ''.join('\t{ "%s", %s, %s },\n' % (p, q(x), q(y)) for p, x, y in places) + '}\n'
body += '''local function find(path: string): any
	local node: any = game
	for part in string.gmatch(path, "[^%.]+") do node = node and (if node == game then game:GetService(part :: any) else node:FindFirstChild(part)) end
	return node
end
local function count(text: string, what: string): number
	local n, at = 0, 1
	while true do
		local a, b = string.find(text, what, at, true)
		if not a then return n end
		n, at = n + 1, (b :: number) + 1
	end
end
local text, order, todo, done, wrong = {} :: { [string]: string }, {} :: { string }, 0, 0, {} :: { string }
local undo = MODE == "undo"
for k = 1, #PLACES do
	local place = PLACES[if undo then #PLACES + 1 - k else k]
	local path, old, new = place[1], if undo then place[3] else place[2], if undo then place[2] else place[3]
	local script = find(path)
	if not script then table.insert(wrong, path .. " is missing") continue end
	if not text[path] then text[path] = script.Source table.insert(order, path) end
	local is, has = count(text[path], old), count(text[path], new)
	local inside = string.find(new, old, 1, true) ~= nil
	if has == 1 and (inside or is == 0) then
		done += 1
	elseif is == 1 then
		local from, to = string.find(text[path], old, 1, true)
		text[path] = string.sub(text[path], 1, (from :: number) - 1) .. new .. string.sub(text[path], (to :: number) + 1)
		todo += 1
	else
		table.insert(wrong, path .. ": found " .. is .. " times: " .. string.sub(old, 1, 90))
	end
end
local say = ("%s: %d places to change, %d already done, %d don't fit"):format(MODE, todo, done, #wrong)
if #wrong > 0 then return say .. "\\nDOES NOT FIT, nothing was changed:\\n" .. table.concat(wrong, "\\n") end
if MODE ~= "install" and not undo then return say .. "\\neverything fits, nothing was changed" end
for _, path in order do find(path).Source = text[path] end
for _, path in order do if find(path).Source ~= text[path] then return say .. "\\nSTOPPED: " .. path .. " does not read back" end end
return say .. "\\n" .. (if undo then "taken out" else "installed") .. " and read back"
'''
open(out, 'w', encoding='utf-8').write(body); print(len(places), 'places')

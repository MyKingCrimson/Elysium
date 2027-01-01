"""Refits install_creature_update.lua (Dec 24) to a file whose creature scripts other installers changed since.
Line numbers become pieces of text that must stand there exactly once; a piece already there is left alone.
  python3 refit_update.py OLD_INSTALLER BASE_DIR OUT SCRIPTS_DIR [SCRIPTS_DIR ...]
BASE_DIR holds the scripts as the old installer expects them (their backups); every SCRIPTS_DIR is a state it has to fit."""
import os, re, sys

old, base_dir, out, *states = sys.argv[1:]
rd = lambda f: open(f, newline="").read().replace("\r\n", "\n")
text = rd(old)
STRIKE_LINE = "\t\tif dist > VIEW.Far or (dist > math.max(VIEW.Behind, body.wide) and (at - eye.Position):Dot(eye.LookVector) < -body.wide) then continue end"
STRIKE_NEW = "\t\tif dist > VIEW.Far or (body.model:GetAttribute(\"Mode\") ~= \"strike\" and dist > math.max(VIEW.Behind, body.wide) and (at - eye.Position):Dot(eye.LookVector) < -body.wide) then continue end -- what a blow sends out reaches into view"

def pieces(path, hunks):
    lines = rd(f"{base_dir}/{path}.lua").split("\n")
    seen = [rd(f"{d}/{path}.lua") for d in states]
    for a, n, new in hunks:
        was = lines[a - 1:a - 1 + n]
        if was and was[0].strip().startswith("if dist > VIEW.Far or (dist >"):  # the drake's installer writes the same exception itself
            assert was[0] == STRIKE_LINE and n == 1
            yield STRIKE_LINE, STRIKE_NEW, 'body.model:GetAttribute("Mode") ~= "strike"'
            continue
        for up, down in ((0, 0), (1, 0), (0, 1), (1, 1), (2, 1), (1, 2), (2, 2), (3, 3)):
            if n == 0 and up + down == 0: continue
            top, end = lines[a - 1 - up:a - 1], lines[a - 1 + n:a - 1 + n + down]
            find = "\n".join(top + was + end)
            if all(("\n" + s + "\n").count("\n" + find + "\n") == 1 for s in seen): break
        else:
            sys.exit(f"{path} line {a}: no piece of text stands there once in every state")
        yield find, "\n".join(top + new + end), None

head, *blocks = re.split(r"(?=table\.insert\(CHANGES, )", text)
last, tail = re.split(r"(?=\n-- 1\. work everything out first)", blocks.pop())
made, count = [], 0
for block in blocks + [last]:
    path = re.search(r"path = '([^']+)'", block)[1]
    if os.path.exists(f"{base_dir}/{path}.lua"):
        hunks = [(int(m[1] or m[4]), int(m[2] or m[5]), m[3].split("\n") if m[3] is not None else [])
                 for m in re.finditer(r"\{ (\d+), (\d+), \[=\[\n(.*?)\]=\] \}|\{ (\d+), (\d+) \}", block, re.S)]
        rows = []
        for find, new, has in pieces(path, hunks):
            count += 1
            rows.append("\t{ [=[\n%s]=], [=[\n%s]=]%s },\n" % (find, new, ", [=[%s]=]" % has if has else ""))
        block = "table.insert(CHANGES, { path = '%s', places = {\n%s} })\n" % (path, "".join(rows))
    made.append(block)

def swap(s, a, b):
    assert s.count(a) == 1, a
    return s.replace(a, b)
tail = swap(tail, "\tlocal sum = total(text)\n", """\tif c.places then -- other installers write in this one too: each place is found by its text, the rest stays as it is
		local done = 0
		for i, p in c.places do
			if string.find(text, p[3] or p[2], 1, true) then done += 1 continue end
			local a, b = string.find(text, p[1], 1, true)
			assert(a and not string.find(text, p[1], b :: number + 1, true), ("%s: place %d is not there, or twice; nothing has been changed"):format(c.path, i))
			text = string.sub(text, 1, a - 1) .. p[2] .. string.sub(text, b :: number + 1)
		end
		if done == #c.places then table.insert(report, "already up to date: " .. c.path) else table.insert(planned, { script = at, source = text, path = c.path }) end
		continue
	end
	local sum = total(text)
""".replace("b :: number + 1", "b + 1"))
if 'return table.concat(report, "\\n")' in tail:
    tail = swap(tail, "-- 2. keep a copy, then write\n", """if MODE ~= "install" then
	for _, p in planned do table.insert(report, "fits: " .. p.path) end
	return "CHECK ONLY, nothing changed\\n" .. table.concat(report, "\\n")
end
-- 2. keep a copy, then write
""")
head = 'local MODE = "check" -- "check" only looks, "install" writes\n' + head
head = head.replace("Safe to run again.", "Safe to run again. Refitted by refit_update.py: goes before or after the kobolds' home, drake, wolves and Amaria.")
tail = swap(tail, 'return table.concat(report, "\\n")' + tail.split('return table.concat(report, "\\n")')[-1], 'print(table.concat(report, "\\n"))\nreturn table.concat(report, "\\n")\n')
open(out, "w", newline="").write(head + "".join(made) + tail)
print(len(head + "".join(made) + tail), "bytes,", count, "places")

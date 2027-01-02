"""A small step for a game that already has diving: only the places that changed since a commit, text for text, with MODE check / install / undo.
Usage: python3 roblox/diving/small_step.py COMMIT OUT.lua "first line of comment" Name [Name ...]   (modules of ReplicatedStorage.Diving; the tail is the one of steady swimming's installer)"""
import difflib, os, subprocess, sys
base, out, say, names = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
HERE = os.path.dirname(os.path.abspath(__file__))
tail = open(os.path.join(HERE, 'small_step_tail.lua.txt'), encoding='utf-8').read(); rows, texts = [], {}
for name in names:
    old = subprocess.run(['git', 'show', '%s:./%s.lua' % (base, name)], cwd=HERE, capture_output=True, text=True, check=True).stdout.replace('\r\n', '\n')
    new = open(os.path.join(HERE, name + '.lua'), encoding='utf-8').read(); a, b = old.splitlines(True), new.splitlines(True)
    now = old
    for tag, i, k, m, n in [x for x in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes() if x[0] != 'equal']:
        up, down = 0, 0
        while True: # wide enough to stand alone, before the step and after it
            was, then = ''.join(a[i - up:k + down]), ''.join(b[m - up:n + down])
            if was.strip() and old.count(was) == 1 and then.strip() and new.count(then) == 1: break
            if up <= down and i - up > 0: up += 1
            else: down += 1
        assert now.count(was) == 1, (name, was[:80]); now = now.replace(was, then); rows.append((name, was, then))
    assert now == new, name
    texts[name] = (old, new)
q = lambda s: '[==[\n%s]==]' % s
with open(out, 'w', encoding='utf-8') as f:
    f.write('-- %s\nlocal MODE = "check" -- "check" changes nothing; "install"; "undo" takes exactly these places out again\nlocal PLACES = {\n' % say)
    for name, was, then in rows: assert ']==]' not in was + then; f.write('\t{ "ReplicatedStorage.Diving.%s", %s, %s },\n' % (name, q(was), q(then)))
    f.write('}\n' + tail)
print(len(rows), 'places in', ', '.join(names))
# try it: in, twice, out, twice
luau = os.environ.get('LUAU', '/tmp/luau/bin/luau'); body = open(out, encoding='utf-8').read().replace('local MODE = "check"', 'local MODE: string = ...', 1)
L = lambda s: '[====[\n%s]====]' % s
test = 'local all = {}\nlocal node = {} function node.FindFirstChild(_, n) return all[n] or (n == "Diving" and node or nil) end\nlocal game = setmetatable({ GetService = function() return node end }, {})\n'
test += ''.join('all.%s = { Source = %s }\n' % (n, L(t[0])) for n, t in texts.items()) + 'local new = { %s }\nlocal old = { %s }\n' % (', '.join('%s = %s' % (n, L(t[1])) for n, t in texts.items()), ', '.join('%s = %s' % (n, L(t[0])) for n, t in texts.items()))
test += 'local function STEP(...)\n%s\nend\nlocal function same(t, w) for n, s in t do assert(all[n].Source == s, w .. " " .. n) end end\n' % body
test += 'print(STEP("check")) same(old, "check") print(STEP("install")) same(new, "install") print(STEP("install")) same(new, "twice") print(STEP("undo")) same(old, "undo") print(STEP("undo")) same(old, "undo twice") all.%s.Source = "x" print(string.sub(STEP("install"), 1, 120)) print("small step ok")' % names[0]
p = '/tmp/small_step_test.luau'; open(p, 'w', encoding='utf-8').write(test); sys.exit(subprocess.run([luau, p]).returncode)

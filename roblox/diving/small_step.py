"""A small step for a game that already has diving: only the places that changed since a commit, text for text, with MODE check / install / undo.
Usage: python3 roblox/diving/small_step.py COMMIT OUT.lua "first line of comment" Name [Name ...]   (modules of ReplicatedStorage.Diving, or ElysiumTheme with patches.py's WAS lines; COMMIT may also be a folder of the live scripts, as tools/rbxl_scripts.py writes them; the tail is the one of steady swimming's installer)"""
import difflib, os, subprocess, sys
base, out, say, names = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
HERE = os.path.dirname(os.path.abspath(__file__))
tail = open(os.path.join(HERE, 'small_step_tail.lua.txt'), encoding='utf-8').read(); rows, texts, paths = [], {}, {}
for name in names:
    path = 'ReplicatedStorage.' + ('' if name == 'ElysiumTheme' else 'Diving.') + name; paths[name] = path
    if os.path.isdir(base): old = open(os.path.join(base, path + '.lua'), encoding='utf-8').read().replace('\r\n', '\n')
    else: old = subprocess.run(['git', 'show', '%s:./%s.lua' % (base, name)], cwd=HERE, capture_output=True, text=True, check=True).stdout.replace('\r\n', '\n')
    if name == 'ElysiumTheme':
        import patches; new = old
        for p, was, now in patches.WAS:
            if p == path and new.count(was) == 1 and now not in new: new = new.replace(was, now)
    else: new = open(os.path.join(HERE, name + '.lua'), encoding='utf-8').read()
    a, b = old.splitlines(True), new.splitlines(True)
    for near in (0, 2, 5, 10, 25): # changes that lie close together become one place, until no place stands in another's way
        ops = []
        for tag, i, k, m, n in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
            if tag == 'equal': continue
            if ops and i - ops[-1][1] <= near: ops[-1][1], ops[-1][3] = k, n
            else: ops.append([i, k, m, n])
        now, own = old, []
        for i, k, m, n in ops:
            up, down = 0, 0
            while True: # wide enough to stand alone, before the step and after it, and to tell which of the two is there
                was, then = ''.join(a[max(i - up, 0):k + down]), ''.join(b[max(m - up, 0):n + down])
                if was.strip() and old.count(was) == 1 and then.strip() and new.count(then) == 1 and (was in then or new.count(was) == 0) and (then in was or old.count(then) == 0): break
                if up <= down and i - up > 0: up += 1
                else: down += 1
            if now.count(was) != 1: break
            now = now.replace(was, then); own.append((name, was, then))
        if now == new: break
    assert now == new, name
    rows += own
    texts[name] = (old, new)
q = lambda s: '[==[\n%s]==]' % s
with open(out, 'w', encoding='utf-8') as f:
    f.write('-- %s\nlocal MODE = "check" -- "check" changes nothing; "install"; "undo" takes exactly these places out again\nlocal PLACES = {\n' % say)
    for name, was, then in rows: assert ']==]' not in was + then; f.write('\t{ "%s", %s, %s },\n' % (paths[name], q(was), q(then)))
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

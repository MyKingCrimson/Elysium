"""Finds likely causes of stutter and flicker in Luau scripts, outside Studio. Standard library only.
Usage: python3 code_check.py FILE_OR_FOLDER... [--changed BASE] [--all]
Exit code 1 when a finding of level FIX is left. A finding is a likely cause, not a measurement."""
import argparse, os, re, subprocess, sys

FRAME = {'RenderStepped', 'Heartbeat', 'Stepped', 'PreRender', 'PreSimulation', 'PostSimulation', 'PreAnimation'}
WORLD = {'workspace', 'Workspace', 'game', 'ElysiumMap', 'map', 'Map'}
DEPTH = 4            # how many calls deep the work of a frame is followed inside one file
OK = 'smooth: ok'    # a comment "-- smooth: ok <reason>" on the line, or the line above, accepts a finding
SKIP = re.compile(r'(offline-tests|/tests?/|/film/|/ui-lab/|/tools/|/install|Tests?\.|_stub|undo)')
RULES = {
    'frame-scan': ('FIX', 'searches through many objects every frame; keep a list from Added/Removed signals'),
    'frame-tags': ('LOOK', 'asks for all tagged objects every frame; fine for a handful, else keep a list'),
    'frame-space': ('LOOK', 'searches the space around something every frame; a few times a second is mostly enough'),
    'frame-create': ('FIX', 'makes objects every frame; take them from a pool'),
    'frame-remote': ('FIX', 'sends a remote every frame; send changes only, a few times a second'),
    'frame-destroy': ('LOOK', 'destroys objects on a frame; hand them back to a pool'),
    'frame-find': ('LOOK', 'looks objects up by name, deep in a tree, every frame; look once and keep the result'),
    'world-listen': ('LOOK', 'runs for every single object that loads; listen to a CollectionService tag or one folder'),
    'world-scan': ('LOOK', 'walks the whole world at once; use a tag, or pause every few thousand objects'),
    'poll-scan': ('LOOK', 'goes through all tagged objects several times a second; check it stays small, or use a grid'),
    'old-wait': ('FIX', 'old wait/spawn/delay; use task.wait/spawn/delay'),
    'lost-loop': ('LOOK', 'a frame loop started inside a function and never kept, so it can never be stopped'),
    'edge': ('LOOK', 'switched on and off at one single distance; use two distances or it flickers on the edge'),
}
TOK = re.compile(r'''--\[(=*)\[.*?\]\1\]|--[^\n]*|\[(=*)\[.*?\]\2\]|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|`(?:\\.|[^`\\])*`|[A-Za-z_]\w*|\d[\w.]*|\n|==|~=|<=|>=|\.\.\.?|::|->|[-+*/%^.]=|.''', re.S)

def lex(src):
    out, line = [], 1
    for m in TOK.finditer(src):
        t = m.group()
        if not t.isspace() and not t.startswith('--'): out.append((t, line))
        line += t.count('\n')
    return out

class File:
    def __init__(self, path, src):
        self.path, self.lines = path, src.split('\n')
        self.t = lex(src); self.fn = []       # functions: name, first token, last token
        self.end = {}; self.blocks()
    def blocks(self):
        """Matches every block opener with its end. An `if` used as an expression has no end."""
        stack, t = [], self.t; prev = ''
        for i, (w, _) in enumerate(t):
            if prev in ('.', ':') and re.match(r'[A-Za-z_]', w): prev = w; continue
            if w == 'function' and not (prev == 'export' or prev == 'type'): stack.append(['function', i])
            elif w == 'if':
                expr = prev in ('=', '(', ',', 'return', '{', '+', '-', '*', '/', '%', '^', '..', 'and', 'or', 'not', '==', '~=', '<', '>', '<=', '>=', '[', 'then_x', 'else_x', '+=', '-=', '*=', '/=', '..=', 'in')
                if not expr: stack.append(['if', i])
                else: self.end[i] = i
            elif w in ('while', 'for'): stack.append([w, i])
            elif w == 'do':
                if stack and stack[-1][0] in ('while', 'for'): stack[-1][0] = 'loop'
                else: stack.append(['do', i])
            elif w == 'repeat': stack.append(['repeat', i])
            elif w in ('end', 'until') and stack:
                kind, at = stack.pop(); self.end[at] = i
                if kind == 'function': self.fn.append((self.title(at), at, i))
            prev = w
        self.fn.sort(key=lambda f: f[1])
        self.by = {}
        for f in self.fn:
            if f[0]: self.by.setdefault(f[0], f)
    def title(self, i):
        t = self.t
        if i + 1 < len(t) and re.match(r'[A-Za-z_]', t[i+1][0]):
            j, name = i + 1, t[i+1][0]
            while j + 2 < len(t) and t[j+1][0] in '.:': j += 2; name = t[j][0]
            return name
        if i >= 2 and t[i-1][0] == '=': return t[i-2][0]
        return None
    def inside(self, i):
        got = None
        for f in self.fn:
            if f[1] < i < f[2]: got = f
        return got
    def accepted(self, line):
        return any(OK in self.lines[k] for k in (line - 1, line - 2) if 0 <= k < len(self.lines))
    def words(self, a, b): return [w for w, _ in self.t[a:b]]

def frame_entries(f):
    """Functions the engine calls every frame, as (function, line, event, token)."""
    t = f.t
    for i, (w, line) in enumerate(t):
        at = None
        if w in FRAME and i + 4 < len(t) and t[i+1][0] == ':' and t[i+2][0] == 'Connect' and t[i+3][0] == '(': at = i + 4
        elif w == 'BindToRenderStep':
            depth, k = 0, i + 1
            while k < len(t):
                if t[k][0] in '({[': depth += 1
                elif t[k][0] in ')}]':
                    depth -= 1
                    if depth == 0: break
                elif t[k][0] == ',' and depth == 1: at = k + 1
                k += 1
        if at is None: continue
        if t[at][0] == 'function': fn = next((x for x in f.fn if x[1] == at), None)
        else: fn = f.by.get(t[at][0])
        yield fn, line, w, i

GUARD = re.compile(r'(acc|since|next|last|wait|timer|elapsed|clock|due|beat|scan|refresh|left|tick|until|now)', re.I)
def paced(f, a, i):
    """True when a timer decides whether token i is reached: an early return above it, or an if around it."""
    t = f.t
    for k in range(a, i):
        if t[k][0] != 'if': continue
        e = f.end.get(k, k)
        j = k
        while j < e and t[j][0] != 'then': j += 1
        cond = ' '.join(f.words(k + 1, j))
        if not re.search(r'[<>]', cond) or not GUARD.search(cond): continue
        if e > i or 'return' in f.words(j, min(e, j + 14)): return True
    return False

def in_branch(f, a, i):
    k = i                                     # `old or make()` only makes what is missing
    while k > a and f.t[k-1][1] == f.t[i][1]:
        k -= 1
        if f.t[k][0] in ('or', 'and'): return True
    return any(f.t[k][0] == 'if' and f.end.get(k, k) > i for k in range(a, i))

def check(f):
    out, t = [], f.t
    def add(rule, line, extra=''):
        if not f.accepted(line): out.append((RULES[rule][0], rule, line, extra))
    seen = set()
    def walk(fn, depth, chain, sure):
        # sure: nothing on the way here asked an `if`, so this really happens every frame
        name, a, b = fn
        if (a, sure) in seen or (a, True) in seen: return
        seen.add((a, sure))
        nested = [x for x in f.fn if a < x[1] and x[2] < b]
        for i in range(a + 1, b):
            w, line = t[i]
            if any(x[1] < i < x[2] for x in nested): continue
            nxt = t[i+1][0] if i + 1 < len(t) else ''
            prev = t[i-1][0]
            if nxt not in ('(', '{') and not (nxt and nxt[0] in '"\''): continue
            if paced(f, a, i): continue
            how = ' > '.join(chain)
            branch = not sure or in_branch(f, a, i)
            if w in ('GetDescendants', 'GetTagged', 'GetPartBoundsInRadius', 'GetPartBoundsInBox') and prev == ':':
                if w == 'GetDescendants' and not branch: add('frame-scan', line, f'in {how}')
                elif w == 'GetTagged': add('frame-tags', line, f'in {how}')
                elif not branch: add('frame-space', line, f'{w} in {how}')
            elif (w == 'new' and t[i-2][0] == 'Instance') or (w == 'Clone' and prev == ':'):
                if not branch: add('frame-create', line, f'in {how}')
            elif w in ('FireServer', 'FireAllClients', 'FireClient') and not branch: add('frame-remote', line, f'in {how}')
            elif w == 'Destroy' and prev == ':' and not branch: add('frame-destroy', line, f'in {how}')
            elif w == 'FindFirstChild' and i + 4 < len(t) and 'true' in f.words(i, i + 6) and not branch: add('frame-find', line, f'in {how}')
            elif depth < DEPTH and prev not in ('.', ':', 'function') and w in f.by: walk(f.by[w], depth + 1, chain + [w], not branch)
    for fn, line, ev, i in frame_entries(f):
        if fn: walk(fn, 0, [fn[0] or ev], True)
        host = f.inside(i)
        k = i
        while k > 0 and t[k-1][1] == t[i][1]: k -= 1
        lead = f.words(k, i)
        if host and ev != 'BindToRenderStep' and '=' not in lead and 'insert' not in lead and '(' not in ''.join(lead[-8:-1]).replace('GetService(', ''):
            add('lost-loop', line, ev)
    server = '.server.' in f.path or 'ServerScriptService' in f.path or '/server/' in f.path
    for i, (w, line) in enumerate(t):
        prev = t[i-1][0] if i else ''
        nxt = t[i+1][0] if i + 1 < len(t) else ''
        if w == 'DescendantAdded' and nxt == ':' and i > 1 and t[i-2][0] in WORLD and not server: add('world-listen', line)
        if w == 'GetDescendants' and prev == ':' and i > 1 and t[i-2][0] in WORLD:
            loop = f.words(i, i + 260)
            if not ('%' in loop and 'wait' in loop): add('world-scan', line)
        if w in ('wait', 'spawn', 'delay') and nxt == '(' and prev not in ('.', ':', 'function') and w not in f.by: add('old-wait', line)
        if w == 'while':
            b = f.end.get(i, i); body = f.words(i, b)
            if 'GetTagged' in body and 'wait' in body: add('poll-scan', line, 'GetTagged')
        if w in ('Enabled', 'Visible', 'LocalTransparencyModifier', 'Transparency') and nxt == '=' and prev == '.':
            rest = [x for x, l in t[i+2:i+24] if l == line]
            s = ' '.join(rest)
            if re.search(r'\b(d|dist|distance|gap|away|Magnitude) (<|>|<=|>=) ', s) and 'clamp' not in s: add('edge', line)
    return sorted(set(out), key=lambda r: (r[0] != 'FIX', r[2]))

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('paths', nargs='*'); ap.add_argument('--changed', metavar='BASE', help='only .lua files changed since this branch')
    ap.add_argument('--all', action='store_true', help='also read tests, films, tools and installers')
    a = ap.parse_args(); files = []
    if a.changed:
        top = subprocess.run(['git', 'rev-parse', '--show-toplevel'], capture_output=True, text=True, check=True).stdout.strip()
        got = subprocess.run(['git', 'diff', '--name-only', '--diff-filter=d', a.changed + '...HEAD'], capture_output=True, text=True, check=True, cwd=top)
        files += [os.path.join(top, x) for x in got.stdout.split('\n') if x]
    for p in a.paths:
        if os.path.isdir(p): files += [os.path.join(d, x) for d, _, fs in os.walk(p) for x in fs]
        elif os.path.exists(p): files.append(p)
        else: ap.error(f'no such file: {p}')
    files = sorted({x for x in files if x.endswith(('.lua', '.luau')) and (a.all or not SKIP.search(x))})
    if not files: ap.error('no Luau files to read')
    n = {'FIX': 0, 'LOOK': 0}
    for x in files:
        for level, rule, line, extra in check(File(x, open(x, encoding='utf-8', errors='replace').read())):
            n[level] += 1; print(f'{level:4} {os.path.relpath(x)}:{line}  {rule}: {RULES[rule][1]}' + (f'  [{extra}]' if extra else ''))
    print(f"{len(files)} files read: {n['FIX']} to fix, {n['LOOK']} to look at")
    return 1 if n['FIX'] else 0

if __name__ == '__main__': sys.exit(main())

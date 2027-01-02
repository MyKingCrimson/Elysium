#!/usr/bin/env python3
"""python3 build.py LIVE_DIR OUT.lua [JOINED_DIR] [--set DIR]   (DIR: movement/rigging, the default, or movement/climbing)
Makes the one installer of climbing, boarding, deck legs and wading for the scripts in LIVE_DIR (one file per script, named by its path): small marked places
(places.py), what this branch's own movement modules have more than the game's, and the new modules. JOINED_DIR gets the scripts as they will be afterwards."""
import difflib, pathlib, sys
import runpy
here = pathlib.Path(__file__).resolve().parent
which = here
if "--set" in sys.argv: i = sys.argv.index("--set"); which = pathlib.Path(sys.argv[i + 1]).resolve(); del sys.argv[i:i + 2]
P = runpy.run_path(str(which / "places.py"))
PLACES, NEW, SHARED, KEEP, LIMBS = (P[k] for k in ("PLACES", "NEW", "SHARED", "KEEP", "LIMBS"))
repo = here.parent.parent
over = None # --over DIR: the scripts as an earlier version of this installer left them; the new one then runs on top of it too
if "--over" in sys.argv: i = sys.argv.index("--over"); over = pathlib.Path(sys.argv[i + 1]); del sys.argv[i:i + 2]
live, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
joined = pathlib.Path(sys.argv[3]) if len(sys.argv) > 3 else None
read = lambda p: p.read_bytes().decode().replace("\r\n", "\n")


def hunks(a, b):
    """(old, new) pieces with lines around them; each old one is in the script once when its turn comes, each new one once at the end"""
    A, B = a.splitlines(True), b.splitlines(True)
    todo = [[i1, i2, j1, j2, 1, 1] for t, i1, i2, j1, j2 in difflib.SequenceMatcher(None, A, B, False).get_opcodes() if t != "equal"]
    while todo:
        merged = [todo[0]]
        for h in todo[1:]:
            last = merged[-1]
            if h[0] - h[4] < last[1] + last[5]: merged[-1] = [last[0], h[1], last[2], h[3], last[4], h[5]]
            else: merged.append(h)
        todo, src, res, short = merged, a, [], None
        for h in todo:
            i1, i2, j1, j2, up, down = h
            old = "".join(A[max(0, i1 - up):i2 + down]); new = "".join(A[max(0, i1 - up):i1]) + "".join(B[j1:j2]) + "".join(A[i2:i2 + down])
            if src.count(old) != 1 or old in new or b.count(new) != 1: short = h; break
            src = src.replace(old, new); res.append((old, new))
        if short is None: break
        if short[5] <= short[4] and short[1] + short[5] < len(A): short[5] += 1
        elif short[0] - short[4] > 0: short[4] += 1
        else: short[5] += 1
    assert src == b
    return res


def keeping(a, b):
    """b, but with the pieces of a that carry a KEEP mark left in"""
    A, B, r = a.splitlines(True), b.splitlines(True), []
    for t, i1, i2, j1, j2 in difflib.SequenceMatcher(None, A, B, False).get_opcodes():
        gone = "".join(A[i1:i2])
        if t != "equal" and any(k in gone for k in KEEP): r += A[i1:i2]
        else: r += B[j1:j2]
    return "".join(r)


def quote(s):
    n = 1
    while f"]{'=' * n}]" in s or s.endswith("]" + "=" * n): n += 1
    return f"[{'=' * n}[\n{s}]{'=' * n}]"


todo = {k: list(v) for k, v in PLACES.items()}
for path, mine in SHARED.items():
    a = read(live / (path + ".lua")); todo[path] = hunks(a, keeping(a, read(repo / mine)))
    if over:
        was = dict(hunks(a, read(over / (path + ".lua"))))
        missing = set(was) - {o for o, _ in todo[path]}
        assert not missing, f"{path}: the earlier version cut its places differently: {[m[:60] for m in missing]}"
        todo[path] = [(o, n, was[o], n) if o in was and was[o] != n else (o, n) for o, n in todo[path]]
if LIMBS:
    a, m = read(live / (LIMBS[0] + ".lua")), read(repo / LIMBS[1])
    if "function A.armTo" not in a:
        mark = "-- Two-bone IK: returns the LeftShoulder and LeftElbow Transforms that put the\n"
        new = m[m.index("-- Two-bone IK: the shoulder and elbow Transforms"):m.index(mark)]
        assert a.count(mark) == 1
        todo[LIMBS[0]] = hunks(a, a.replace(mark, new + mark))

parts, count, bad = [], 0, 0
for path in sorted(todo):
    src = read(live / (path + ".lua"))
    for i, (old, new, *other) in enumerate(todo[path]):
        if other and src.count(old) == 0: old, new = other # the form another installer leaves behind
        if src.count(old) != 1: bad += 1; print(f"DOES NOT FIT ({src.count(old)}x) {path} {i + 1}: {old[:110]!r}"); continue
        src = src.replace(old, new)
    for i, (old, new, *other) in enumerate(todo[path]):
        if src.count(new) != 1 and not (other and src.count(other[1]) == 1): bad += 1; print(f"NEW TEXT NOT ONCE ({src.count(new)}x) {path} {i + 1}")
    if joined: joined.mkdir(parents=True, exist_ok=True); (joined / (path + ".lua")).write_text(src)
    count += len(todo[path]); print(f"{path}: {len(todo[path])} places")
    parts.append(f'table.insert(PATCHES, {{ path = "{path}", hunks = {{\n' + ",\n".join("{ " + ", ".join(quote(x) for x in h) + " }" for h in todo[path]) + "\n} })\n")
for n in NEW:
    s = read(repo / "src/shared" / (n + ".lua"))
    if joined: (joined / f"ReplicatedStorage.{n}.lua").write_text(s)
    parts.append(f'table.insert(NEW, {{ path = "ReplicatedStorage.{n}", source = {quote(s)} }})\n')
if bad: sys.exit(f"{bad} problems, nothing written")
t = (here / "install.luau").read_text().replace("--PARTS--\n", "".join(parts))
for x, y in P.get("TEXT", []): assert t.count(x) >= 1, x; t = t.replace(x, y)
out.write_text(t)
print(f"{out.name}: {out.stat().st_size} bytes, {count} places in {len(todo)} scripts, {len(NEW)} new modules")

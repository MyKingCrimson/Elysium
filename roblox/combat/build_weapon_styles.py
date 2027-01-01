#!/usr/bin/env python3
"""python3 build_weapon_styles.py LIVE_DIR JOINED_DIR NEW_LIST OUT.lua [BACKUP_NAME [TITLE]]
Makes the installer that lays the weapons' own styles over the live combat scripts: small anchored replacements (never a whole script), new modules, a check
without writing and a way back. LIVE_DIR: the game's scripts as loot/rbxl_scripts writes them; JOINED_DIR: the same scripts with this work in them."""
import difflib, json, pathlib, re, sys

live_dir, joined_dir, new_list, out = map(pathlib.Path, sys.argv[1:5])
backup = sys.argv[5] if len(sys.argv) > 5 else "WeaponStylesInstallBackup"  # every installer keeps its own copies
title = sys.argv[6] if len(sys.argv) > 6 else None  # first line of the installer
read = lambda p: p.read_bytes().decode().replace("\r\n", "\n")
new = new_list.read_text().split()


def hunks(a, b):
    """[old, new] pieces with lines around them, each old one once in the script at the moment it is replaced"""
    A, B = a.splitlines(True), b.splitlines(True)
    ops = [o for o in difflib.SequenceMatcher(None, A, B, False).get_opcodes() if o[0] != "equal"]
    todo = [[i1, i2, j1, j2, 1, 1] for _, i1, i2, j1, j2 in ops]
    while True:
        # pieces that share lines become one
        merged = [todo[0]]
        for h in todo[1:]:
            last = merged[-1]
            if h[0] - h[4] < last[1] + last[5]: merged[-1] = [last[0], h[1], last[2], h[3], last[4], h[5]]
            else: merged.append(h)
        todo, src, res, short = merged, a, [], None
        for h in todo:
            i1, i2, j1, j2, up, down = h
            old = "".join(A[max(0, i1 - up):i2 + down]); fresh = "".join(A[max(0, i1 - up):i1]) + "".join(B[j1:j2]) + "".join(A[i2:i2 + down])
            if src.count(old) != 1 or old in fresh or b.count(fresh) != 1: short = h; break
            src = src.replace(old, fresh); res.append((old, fresh))
        if short is None: break
        if short[5] <= short[4] and short[1] + short[5] < len(A): short[5] += 1
        elif short[0] - short[4] > 0: short[4] += 1
        else: short[5] += 1
    assert src == b
    return res


def quote(s):
    n = 1
    while f"]{'=' * n}]" in s or s.endswith("]" + "=" * n): n += 1
    return f"[{'=' * n}[\n{s}]{'=' * n}]"


def standing(script, old, fresh):
    """the same place as another installer leaves it: `form` counts as done and stays; `here` stands as `there` after another order of installers and is changed all the same"""
    for f in FORMS:
        if f["script"] != script: continue
        if "mark" in f and f["mark"] in fresh: return [f["form"], f["form"]]
        if "here" in f and f["here"] in old: return [t.replace(f["here"], f["there"]) for t in (old, fresh)]
    return []


FORMS = json.loads((pathlib.Path(__file__).resolve().parent / "weapon_styles_forms.json").read_text())
parts, count = [], 0
for p in sorted(joined_dir.glob("*.lua")):
    if p.stem in new: continue
    hs = hunks(read(live_dir / p.name), read(p)); count += len(hs)
    parts.append(f"table.insert(PATCHES, {{ path = \"{p.stem}\", hunks = {{\n" + ",\n".join("{ " + ", ".join(map(quote, [x, y, *standing(p.stem, x, y)])) + " }" for x, y in hs) + "\n} })\n")
    print(f"{p.stem}: {len(hs)} places")
for n in sorted(new, key=lambda n: n.count(".")): parts.append(f"table.insert(NEW, {{ path = \"{n}\", source = {quote(read(joined_dir / (n + '.lua')))} }})\n")
frame = (pathlib.Path(__file__).resolve().parent / "weapon_styles_install.luau").read_text()
out.write_text(frame.replace("the weapons' own fighting styles (eleven weapons), hitboxes that follow the blade, strings with a parry pause, limb wounds by an earned roll.", title or "the weapons' own fighting styles (eleven weapons), hitboxes that follow the blade, strings with a parry pause, limb wounds by an earned roll.").replace("WeaponStylesInstallBackup", backup).replace("--PARTS--\n", "".join(parts)))
print(f"{out.name}: {out.stat().st_size} bytes, {count} places in {len(parts) - len(new)} scripts, {len(new)} new modules")

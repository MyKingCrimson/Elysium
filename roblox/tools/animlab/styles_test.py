#!/usr/bin/env python3
"""python3 styles_test.py LUAU RECORDS_DIR [Weapon...]   Does the game show the approved films? Point, edge, hands, feet and head of every blow of
WeaponStyles against the film it was cut from, in every frame, and half a frame later between two of them."""
import pathlib, subprocess, sys
import numpy as np
import styles_bake as S

here = pathlib.Path(__file__).resolve().parent
source = (S.root / "combat/HitboxData.lua").read_text()
rows, names = S.table(source, "Weapons"), ["point", "edge", "left hand", "right foot", "left foot", "head"]
bad = False
for weapon in sys.argv[3:] or S.SETS:
    r = subprocess.run([sys.executable, here / "run.py", sys.argv[1], S.root, "styles_test.luau", weapon], capture_output=True, text=True)
    if "@" not in r.stdout: sys.exit(r.stdout[-800:] + r.stderr[-800:])
    moves, cur = {}, None
    for line in r.stdout.splitlines():
        if line.startswith("PROBLEM"): print(line); bad = True
        elif line[:1] == "@": cur = moves[line[1:].split()[0]] = []
        elif cur is not None: cur.append([float(x) for x in line.split()])
    reach = float(__import__("re").search(rf"^\t{weapon} = .*?Reach = ([\d.]+)", (S.root / "src/shared/WeaponData.lua").read_text(), 8 | 16)[1])
    for scene, part in (("chain", "light"), ("heavy", None), ("crit", "crit")):
        blows = rows[weapon][part] if part else [rows[weapon]["heavy"]]
        F, start, _, _, _ = S.film(pathlib.Path(sys.argv[2]) / f"{weapon}-{scene}.json", blows)
        for i, row in enumerate(blows if scene != "crit" else blows[:1]):
            name = weapon + S.pascal(row["id"].lstrip("0123456789 "))
            g = np.array(moves[name])
            def spot(fr):
                R = lambda k: S.matrix(fr[S.KEYS.index(k) * 7 + 3:S.KEYS.index(k) * 7 + 7])
                W = S.matrix(fr[108:112])
                at = lambda k: fr[S.KEYS.index(k) * 7:S.KEYS.index(k) * 7 + 3]
                return np.array([fr[105:108] + W @ [0, reach, 0], fr[105:108] + W @ [0.5, 0, 0], at("LW"), at("RA"), at("LA"), at("N")])
            a = start[i]
            hip = F[a][:3] + S.matrix(F[a][3:7]) @ [0, -0.2, 0]
            n = int(g[-1, 0])
            film = np.array([spot(F[a + q]) for q in range(n + 1)]) - [hip[0], 3, hip[2]]
            game = g[:, 1:].reshape(len(g), 6, 3)
            whole = np.linalg.norm(game[::2] - film, axis=2)
            film2 = film.copy()
            mid = np.linalg.norm(game[1::2] - (film[:-1] + film[1:]) / 2, axis=2) - np.linalg.norm(film[1:] - film[:-1], axis=2) * 0.13 # (an arc runs a little outside the straight line)
            w, m = whole.max(0), mid.max(0)
            ok = w.max() < 0.12 and m[0] < 1 and m[1:].max() < 0.35  # (half a frame late, 1/120 s, a wrist that whips may have the point a little off its line)
            bad |= not ok
            print(("ok   " if ok else "OFF  ") + f"{name:28s} frames " + " ".join(f"{x:.2f}" for x in w) + "  between " + " ".join(f"{x:.2f}" for x in m) + f"   worst at {whole.max(1).argmax()} / {mid.max(1).argmax()}.5 of {n}")
print("FAILED" if bad else "styles: the game shows the films")
sys.exit(bad)

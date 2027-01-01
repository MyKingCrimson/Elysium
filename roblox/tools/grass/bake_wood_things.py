"""What stands on the floors of the five woods: walls, stones, stumps, beds and built things, baked into GrassWoodPlaces.lua.
  python3 bake_wood_things.py PLACE.rbxl TREES_STUDIO RBX_DIR
    PLACE = a saved playtest file, TREES_STUDIO = world-surfaces/trees-v3/studio, RBX_DIR = folder of rbx.py (roblox/tools/smooth, PR 77)
Needed because these pieces have CanCollide and CanQuery off in the map: no ray and no box query in the game ever finds them.
The planting of trees-v3 takes walls away and puts its own in. Both states are baked; the game looks which one it is in
(ElysiumMap.<Wood>Wood5). Also adds the cells where that planting stands. Run it after bake_wood_places.py, and again when
either changes. Safe to repeat."""
import math, os, re, sys
PLACE, STUDIO, RBX = sys.argv[1:4]; sys.path.insert(0, RBX)
import rbx
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../src/shared/GrassWoodPlaces.lua")
WOODS = dict(Vine="2-vine-wood", Hollow="3-hollow-wood", Elven="4-elven-wood", Golden="5-golden-wood", Working="6-working-wood")
GROUPS = [("S", r"^(MossRock|Warm\d|WhiteStone|Boulder|BankStone)"), ("W", r"^MossWall"), ("U", r"^Stump\d"), ("D", r"^SleepDeer"),
          ("B", r"Hut|^(SummerHouse|LogStack|Woodpile$|Charcoal|ColdTent|CoalSacks|Bench|Hives|Wagon|FallenLog|Press|Burnt\d)")]
src = open(OUT).read(); C = int(re.search(r"Cell = (\d+)", src).group(1)); cells = {}
for name, text in re.findall(r'^\t\t(\w+) = "([-\d:,;+]+)"', src, re.M):
    for row in text.split(";"):
        x, runs = row.split(":")
        for q in runs.split(","):
            z, n = re.match(r"(-?\d+)\+?(\d*)$", q).groups()
            for i in range(int(n or 0) + 1): cells[int(x), int(z) + i] = name
cell = lambda x, z: (int(x // C), int(z // C))
thing = lambda g, x, z, a, b, turn: f"{g}{x:.1f},{z:.1f},{a:.1f},{b:.1f},{math.degrees(turn) % 180:.0f}"
both, before, after, cleared = ({w: [] for w in WOODS} for _ in range(4))
for w, f in WOODS.items():  # the planting, in the order of its own rows
    t = open(f"{STUDIO}/{f}.lua").read(); rows = [l.split(",") for l in t.split("\n") if re.match(r"[TWBURHDM],", l)]
    if "walls = true" in t: cleared[w] = [float(v) for v in re.search(r"at = Vector3\.new\(([-\d.]+), 0, ([-\d.]+)\)", t).groups()]
    great = next(([float(v) for v in q[2:5]] for q in rows if q[0] == "M"), None)
    for q in rows:
        k, v = q[0], [float(n) if re.match(r"-?[\d.]+$", n) else n for n in q[1:]]
        x, z = {"T": (1, 2), "M": (1, 3), "W": (0, 2), "B": (0, 2), "U": (0, 1), "R": (0, 1), "H": (1, 2), "D": (0, 1)}[k]
        x, z = v[x], v[z]; c = cell(x, z)
        if c not in cells: cells[c] = w
        if cells[c] != w: continue
        if k == "W": after[w].append(thing("W", x, z, v[4] / 2, 1.65, v[3]))  # the seen wall is 3.3 thick
        elif k == "B" and v[1] - (abs(math.cos(v[4])) * v[6] + abs(math.sin(v[4])) * v[7]) / 2 < great[1] + 3: after[w].append(thing("B", x, z, v[5] / 2, (abs(math.cos(v[4])) * v[7] + abs(math.sin(v[4])) * v[6]) / 2, v[3]))
        elif k == "U": after[w].append(thing("U", x, z, v[2] * 0.33, v[2] * 0.33, v[4]))
        elif k == "R": after[w].append(thing("S", x, z, v[2] / 2, v[4] / 2, v[5]))
        elif k == "H": after[w].append(thing("B", x, z, v[3] * 0.4, v[3] * 0.4, v[5]))
        elif k == "D": after[w].append(thing("B", (v[0] + v[2]) / 2, (v[1] + v[3]) / 2, math.hypot(v[2] - v[0], v[3] - v[1]) / 2, v[4] / 2, math.atan2(-(v[3] - v[1]), v[2] - v[0])))
p = rbx.Place(PLACE)
for cn in ("MeshPart", "Part"):
    size = p.arr(cn, "size"); size = p.arr(cn, "Size") if size is None else size; R, P = p.arr(cn, "CFrame")
    for i, r in enumerate(p.refs[cn].tolist()):
        g = next((g for g, like in GROUPS if re.search(like, p.name[r])), None); x, y, z = map(float, P[i]); w = cells.get(cell(x, z))
        if not g or not w or ".ElysiumMap." not in p.path(r): continue
        rx, rz, lx, lz = float(R[i][0][0]), float(R[i][2][0]), -float(R[i][0][2]), -float(R[i][2][2]); flat = math.hypot(rx, rz)
        if flat > 0.3: c, s = rx / flat, rz / flat
        else: f = max(math.hypot(lx, lz), 1e-3); c, s = -lz / f, lx / f
        a, b = float(size[i][0]) / 2, float(size[i][2]) / 2
        if p.name[r].startswith("Burnt"): a = b = min(3, max(0.5, float(size[i][1]) * 0.022))  # a dead tree: its block holds the limbs too
        if g == "U": a, b = a * 0.66, b * 0.66  # the foot is wider than the wood
        gone = g == "W" and cleared[w] and math.hypot(x - cleared[w][0], z - cleared[w][1]) < 420
        (before if gone else both)[w].append(thing(g, x, z, a, b, math.atan2(-s, c)))
S = {}
for (a, b), w in cells.items(): S.setdefault(w, {}).setdefault(a, []).append(b)
def runs(l):
    l = sorted(l); out, s, q = [], l[0], l[0]
    for v in l[1:] + [None]:
        if v != q + 1: out.append(f"{s}" if s == q else f"{s}+{q - s}"); s = v
        q = v
    return ",".join(out)
text = "".join(f'\t\t{w} = "' + ";".join(f"{a}:{runs(r[a])}" for a in sorted(r)) + '",\n' for w, r in sorted(S.items()))
src = re.sub(r"(\tCells = \{\n).*?(\t\},\n)", lambda m: m[1] + text + m[2], src, count=1, flags=re.S)
src = re.sub(r"\t-- GENERATED by bake_wood_things.*?\n\t\},\n", "", src, flags=re.S)
block = "\t-- GENERATED by bake_wood_things.py: what no ray finds. Kind, middle x, z, half long, half wide, turn in degrees.\n\t-- S stone, W wall, U stump, D sleeping deer, B built. Before / After = without / with the trees of trees-v3.\n\tThings = {\n" + "".join(
    f'\t\t{w} = {{ Both = "{";".join(sorted(both[w]))}", Before = "{";".join(sorted(before[w]))}", After = "{";".join(sorted(after[w]))}" }},\n' for w in sorted(WOODS)) + "\t},\n"
src = src.rstrip()[:-1] + block + "}\n"
open(OUT, "w").write(src)
for w in sorted(WOODS): print(w, "cells", sum(v == w for v in cells.values()), "both", len(both[w]), "before", len(before[w]), "after", len(after[w]))

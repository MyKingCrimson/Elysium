#!/usr/bin/env python3
"""python3 styles_bake.py RECORDS_DIR [--running] [Weapon...]   Turns the approved film records (fights.luau) into the moves of the game.

RECORDS_DIR/<Weapon>-chain.json, -heavy.json, -crit.json, and where they exist -run.json, -air.json (LUAU=path of luau). Writes roblox/combat/weaponstyles/<Moveset>.lua, which Movesets lays over the
old light chain, heavy and critical of that weapon. Every blow is cut out of its film as it was shown, without the stops at the hits:
the joints, the twist of the upper arms (RT, LT), the weapon's turn in the fist, and the way of the body ahead and to the side."""
import json, os, pathlib, re, subprocess, sys
import numpy as np

here = pathlib.Path(__file__).resolve().parent
root = here.parents[1]
SETS = {"Sword": "Liechtenauer", "Dagger": "KnifeFighting", "Katana": "Katana", "Greatsword": "Greatsword", "Spear": "InfantrySpear", "Rapier": "Rapier", "Longsword": "Longsword", "Mace": "Mace", "Sabre": "Sabre", "Greataxe": "DaneAxe", "Bo": "Bo", "Battleaxe": "Berserker", "Qiang": "Qiang", "Moonglaive": "Moonglaive"}
PLAIN = {"Karambit": "Silat", "Gladius": "Gladius", "Hoplite": "Hoplite", "VikingAxe": "VikingAxe", "Kali": "Kali", "TwinBlades": "TwinBlades", "Twinsun": "Twinsun"}  # first styles: only --running makes something for them
LANDING = 2  # a blow out of a jump still wounds so many frames longer: he comes down with it, and a short blade is over their head until he lands
RECOVERY = {w: {"sprint": a, "air": b} for w, a, b in (("Sword", 20, 20), ("Dagger", 18, 18), ("Katana", 20, 20), ("Greatsword", 27, 25), ("Spear", 22, 22), ("Rapier", 22, 19), ("Longsword", 22, 22),
    ("Mace", 23, 22), ("Sabre", 20, 20), ("Greataxe", 26, 24), ("Bo", 20, 22), ("Battleaxe", 27, 25), ("Qiang", 20, 22), ("Moonglaive", 25, 24),
    ("Karambit", 18, 18), ("Gladius", 22, 19), ("Hoplite", 22, 22), ("VikingAxe", 22, 22), ("Kali", 19, 19), ("TwinBlades", 20, 20), ("Twinsun", 26, 26))}  # frames after the blow, as the old ones had
KEYS = "R W N RS RE RW LS LE LW RH RK RA LH LK LA".split()
PARENT = dict(W="R", N="W", RS="W", RE="RS", RW="RE", LS="W", LE="LS", LW="LE", RH="R", RK="RH", RA="RK", LH="R", LK="LH", LA="LK")
THRUST = re.compile("thrust|stab|lunge|salute|stick|pin|slip|over the rim|from above|under the guard|out of the ring|dragon|back turned|nine suns", re.I)
ALPHABET = "!#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[]^_`abcdefghijklmnopqrstuvwxyz{|}~"
HALF = 4200
SETTLE = 24  # frames in which the body finds its guard again after a blow that nothing follows
D = np.degrees
LOOSE, CALM = 0.004, np.array([0, 0.1, 1, 1])  # how much an arm would rather be told without its sideways angle and its twist


def X(a): c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def Y(a): c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def Z(a): c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def matrix(q):
    w, x, y, z = np.array(q) / np.linalg.norm(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)], [2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)], [2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)]])


def near(a, b): return b + (a - b + np.pi) % (2 * np.pi) - np.pi


def euler(m, was):
    """X(x) Y(y) Z(z), the way round that lies nearest to the frame before"""
    y = np.arcsin(np.clip(m[0, 2], -1, 1))
    if abs(m[0, 2]) > 0.99999:  # one axis lost: keep z
        z = was[2]
        e = np.array([np.arctan2(m[2, 1], m[1, 1]) - z * np.sign(m[0, 2]), y, z])
        return near(e, was)
    one = np.array([np.arctan2(-m[1, 2], m[2, 2]), y, np.arctan2(-m[0, 1], m[0, 0])])
    two = np.array([one[0] + np.pi, np.pi - y, one[2] + np.pi])
    one, two = near(one, was), near(two, was)
    return one if np.abs(one - was).sum() <= np.abs(two - was).sum() else two


def shoulder(p):
    """Kinematics.rotation of a shoulder, then the twist about the arm itself"""
    x, y, z, t = p
    s = np.clip(np.sin(x), 0, 1)
    return Y(y - z * s) @ X(x) @ Z(z * (1 - s)) @ Y(t)


def off(a, b):
    """the turn from a to b as a vector"""
    m = a.T @ b
    c = np.clip((np.trace(m) - 1) / 2, -1, 1)
    v = np.array([m[2, 1] - m[1, 2], m[0, 2] - m[2, 0], m[1, 0] - m[0, 1]]) / 2
    n = np.linalg.norm(v)
    return v * (np.arctan2(n, c) / n if n > 1e-9 else 1)


def jacobian(p):
    base, out = shoulder(p), np.zeros((3, 4))
    for i in range(4):
        q = p.copy(); q[i] += 1e-4
        out[:, i] = off(base, shoulder(q)) / 1e-4
    return out


def settle(p, m, pull=0.0, rounds=40):
    """the nearest angles to p that give the turn m"""
    for _ in range(rounds):
        e, J = off(shoulder(p), m), jacobian(p)
        P = np.linalg.pinv(J, rcond=1e-3)
        step = P @ e
        if pull: step += (np.eye(4) - P @ J) @ (-pull * p * np.array([0.1, 0.3, 1, 1]))
        n = np.abs(step).max()
        p = p + step * min(1, 0.5 / max(n, 1e-9))
        if np.abs(e).max() < 1e-6 and not pull: break
    return p


def arm(turns):
    """The four angles of an upper arm over a whole film. Any turn can be told in many ways: the smoothest run from the guard back to the guard is taken."""
    best = None
    for x0 in (-0.5, 0.3, 1.0, 1.8):
        p = settle(settle(np.array([x0, 0, 0, 0.0]), turns[0], 0.15, 80), turns[0])
        if np.abs(off(shoulder(p), turns[0])).max() < 1e-4 and (best is None or np.abs(p).sum() < np.abs(best).sum()): best = p
    run = [best]
    for m in turns[1:]: run.append(settle(run[-1].copy(), m))
    run = np.array(run)
    n = len(run)
    same = near(run[-1], best)
    if np.abs(off(shoulder(same), turns[-1])).max() < 0.02 or np.abs(off(turns[0], turns[-1])).max() < 0.02:
        end = settle(best.copy(), turns[-1])
    else: end = run[-1]
    free = run.copy()
    run[-1] = end
    run = even(run, turns)
    # some runs cannot come back to the guard's own way of telling: then the end stays where the arm got to, and the game settles from there
    if np.abs(run[-1] - run[-2]).max() < 0.4: return run, None
    run = even(free, turns, best)
    d = best - run[-1]
    d[[0, 1, 3]] = near(d[[0, 1, 3]], 0)
    way = [shoulder(run[-1] + u * d) for u in np.linspace(0, 1, 25)]
    if sum(np.linalg.norm(off(a, b)) for a, b in zip(way, way[1:])) < np.linalg.norm(off(turns[-1], turns[0])) + 1: return run, None
    # an arm that would go home the long way round: its angles change to the guard's way in one slow frame of the recovery, and the game does not draw a line across it
    j = min(range(n - 20, n - 8), key=lambda i: np.linalg.norm(off(turns[i], turns[i + 1])))
    back = [end]
    for m in turns[-2:j:-1]: back.append(settle(back[-1].copy(), m))
    return np.concatenate([run[:j + 1], even(np.array(back[::-1]), turns[j + 1:], back[-1])]), j


def even(run, turns, home=None):
    n = len(run)
    for _ in range(60):  # slide every frame along its free direction until the whole run is as even as it can be
        N = np.zeros((n, 4))
        for i in range(1, n - (home is None)): N[i] = np.linalg.svd(jacobian(run[i]))[2][-1]
        for i in range(2, n):
            if N[i] @ N[i - 1] < 0: N[i] *= -1
        A, b = np.zeros((n, n)), np.zeros(n)
        A[0, 0] = A[-1, -1] = 1
        for i in range(1, n - 1):
            A[i, i], A[i, i - 1], A[i, i + 1] = 2 + LOOSE * N[i] @ (CALM * N[i]), -N[i] @ N[i - 1], -N[i] @ N[i + 1]
            b[i] = N[i] @ (run[i - 1] + run[i + 1] - 2 * run[i] - LOOSE * CALM * run[i])
        if home is not None:
            A[-1, -1], A[-1, -2], b[-1] = 1.05, -N[-1] @ N[-2], N[-1] @ (run[-2] - run[-1] + 0.05 * (home - run[-1]))
        a = np.clip(np.linalg.solve(A, b), -0.25, 0.25)
        if np.abs(a).max() < 1e-3: break
        for i in range(1, n - (home is None)): run[i] = settle(run[i] + a[i] * N[i], turns[i], rounds=8)
    return run


def pack(v, scale):
    q = np.round(np.asarray(v) / scale).astype(int)
    if (q == q[0]).all(): return str(q[0])
    assert np.abs(q).max() < HALF, f"out of range: {np.abs(q).max() * scale}"
    return '"' + "".join(ALPHABET[(i + HALF) // len(ALPHABET)] + ALPHABET[(i + HALF) % len(ALPHABET)] for i in q) + '"'


def whole(run, key, c):
    """full turns to take off so that a channel fits: the game does not turn back through them when it goes over to the next clip (not from the sideways angle of a shoulder, where they would count)"""
    return 0 if key in ("RS", "LS") and c == 2 else 360 * np.round((run[0] if np.ptp(run) < 300 else (run.max() + run.min()) / 2) / 360)


RUNNING = {"run": "sprint", "air": "air"}  # a blow out of a run or a jump: the slot it takes
PRESS, UP, FALL = 8, 50 / 60, 98.1 / 3600  # a jump's film: the button comes 8 frames after the take-off; its height is the game's own


def running(weapon):
    """rows of the scenes run and air (fights.luau), with today's recovery: when somebody may act again does not change"""
    lines = subprocess.run([sys.executable, here / "run.py", os.environ.get("LUAU", "luau"), root, "fights.luau", weapon, "rows"], capture_output=True, text=True, check=True).stdout.split("\n")
    return {k: {"id": i, "travel": float(t), "pause": float(h), "active": float(a), "recovery": float(r), "at": float(at), "type": kind or None} for k, i, t, h, a, r, at, kind in (l.split("|") for l in lines if "|" in l)}


def film(path, rows, stops_kept=False):
    j = json.load(open(path))
    F = np.array(j["frames"], float)
    marks = [(f, n) for f, n in j["marks"] if not n.startswith("MISSED")]
    assert [n for _, n in marks] == [r["id"] for r in rows], (path, marks)
    keep = [i for i in range(len(F)) if i == 0 or np.abs(F[i] - F[i - 1]).max() > 1e-6 or not any(0 < i - f < 200 for f, _ in marks)]
    place = {f: k for k, f in enumerate(keep)}
    start = [next(place[g] for g in range(f, len(j["frames"])) if g in place) for f, _ in marks]
    foe = np.array(j["foe"]["frames"], float)
    return F[keep], start, foe[keep], [None if c is None else place.get(int(c), None) for c in j["server"]], j


def solve(F, grip_roll):
    """channels of a whole film: pose[key] = frames x 3 (degrees), roll, yaw, drop, place (x, z)"""
    n = len(F)
    R = {k: np.array([matrix(r[i * 7 + 3:i * 7 + 7]) for r in F]) for i, k in enumerate(KEYS)}
    hip = np.array([r[:3] + R["R"][i] @ [0, -0.2, 0] for i, r in enumerate(F)])
    cut = None
    pose, heading = {}, np.unwrap([np.arctan2(m[0, 2], m[2, 2]) for m in R["R"]])
    turning = np.abs(D(heading)).max() > 80
    for k in KEYS:
        if k in ("RS", "LS"):
            p, j = arm([R["W"][i].T @ R[k][i] for i in range(n)])
            p, cut = D(p), cut if j is None else j
            pose[k], t = p[:, :3], p[:, 3]
            pose[k[0] + "T"] = np.stack([t, 0 * t, 0 * t], 1)
            continue
        out, was = np.zeros((n, 3)), np.zeros(3)
        for i in range(n):
            m = R[PARENT[k]][i].T @ R[k][i] if k in PARENT else (Y(heading[i]).T @ R[k][i] if turning else R[k][i])
            out[i] = was = euler(m, was)
        pose[k] = D(out)
    roll, was = np.zeros(n), 0.0
    rw = KEYS.index("RW")
    fist = X(-np.pi / 2) @ Y(np.radians(grip_roll))
    for i, r in enumerate(F):
        m = fist.T @ R["RW"][i].T @ matrix(r[108:112])
        roll[i] = was = near(np.arctan2(m[0, 2], m[0, 0]), was)
    return pose, D(roll), D(heading) if turning else np.zeros(n), 2 - hip[:, 1], hip[:, [0, 2]], cut


def carried(F, roll, grip_roll):
    """six channels each (studs, degrees): how the weapon lies in the fist, and its scabbard at the belt, away from where the game hangs them"""
    def frame(r, i): m = np.eye(4); m[:3, :3] = matrix(r[i * 7 + 3:i * 7 + 7]); m[:3, 3] = r[i * 7:i * 7 + 3]; return m
    def six(ms):
        out, was = [], np.zeros(3)
        for m in ms: was = euler(m[:3, :3], was); out.append(np.concatenate([m[:3, 3], D(was)]))
        return np.array(out)
    rw, hold = KEYS.index("RW"), np.eye(4)
    hold[:3, 3] = (np.linalg.inv(frame(F[0], rw)) @ frame(F[0], 15))[:3, 3]
    def turn(a): m = hold.copy(); m[:3, :3] = X(-np.pi / 2) @ Y(np.radians(grip_roll + a)); return m
    slip = six([np.linalg.inv(frame(r, rw) @ turn(a)) @ frame(r, 15) for r, a in zip(F, roll)])
    if F.shape[1] < 119: return slip, None
    sheath = np.eye(4); sheath[:3, :3] = X(np.radians(121)) @ Z(np.radians(17)); sheath[:3, 3] = [-0.8, 0.15, -0.72]  # CombatServer's SHEATH_C0
    return slip, six([np.linalg.inv(frame(r, 0) @ sheath) @ frame(r, 16) for r in F])


def knots_of(chan, n, keep):
    """frames that are needed: between two of them a straight line leaves no channel further off than its share (degrees, studs)"""
    need, a = [0], 0
    while a < n:
        b = min(a + 4, n)
        while b > a + 1:
            inner = np.arange(a + 1, b)
            u = ((inner - a) / (b - a))[:, None]
            if not any(a < q < b for q in keep) and (np.abs(chan[a] * (1 - u) + chan[b] * u - chan[inner]) < 1).all(): break
            b -= 1
        need.append(b); a = b
    return need


def num(v): return f"{v:.3f}".rstrip("0").rstrip(".").replace("-0", "0") if abs(v) < 0.0005 else f"{v:.3f}".rstrip("0").rstrip(".")


def pascal(s): return "".join(w[:1].upper() + w[1:] for w in re.findall(r"[A-Za-z]+", s))


def bake(weapon, folder, H, grip_roll, added=False):
    w, out, guard, report = H["Weapons"].get(weapon), [], None, []
    scenes = [] if added else [("chain", w["light"], [[i] for i in range(len(w["light"]))]), ("heavy", [w["heavy"]], [[0]]), ("crit", w["crit"], [list(range(len(w["crit"])))])]
    was = RECOVERY[weapon]
    for scene, row in running(weapon).items():
        if (folder / f"{weapon}-{scene}.json").exists(): scenes.append((scene, [row], [[0]]))
    for scene, rows, moves in scenes:
        F, start, foe, _, _ = film(folder / f"{weapon}-{scene}.json", rows)
        first = start[0]
        last = start[-1] + int(round(rows[-1]["travel"] + rows[-1]["pause"] + rows[-1]["active"] + rows[-1]["recovery"]))
        last = min(last, len(F) - 1)
        F, foe = F[first:last + 1], foe[first:last + 1]
        start = [s - first for s in start]
        if scene == "air":  # from the button on, without the height of the jump
            t = np.arange(len(F)); up = np.maximum(0, t * UP - t * t * FALL)
            F = F.copy(); F[:, 1:119 if F.shape[1] >= 119 else 112:7] -= up[:, None]
            F, foe, rows = F[PRESS:], foe[PRESS:], [dict(rows[0], travel=rows[0]["travel"] - PRESS)]
        pose, roll, yaw, drop, way, cut = solve(F, grip_roll)
        slip, sheath = carried(F, roll, grip_roll)
        if guard is None: guard = ({k: v[0] for k, v in pose.items()}, roll[0])
        for parts in moves:
            r = [rows[i] for i in parts]
            a = start[parts[0]]
            su = int(round(r[0]["travel"] + r[0]["pause"]))
            windows, late = [], LANDING if scene == "air" else 0
            for i in parts:
                s = start[i] - a + rows[i]["travel"] + rows[i]["pause"]
                windows.append((int(round(s)), int(round(s + rows[i]["active"])) + late))
            ac = windows[-1][1] - su
            re_ = int(round(r[-1]["recovery"])) if scene not in RUNNING else was[RUNNING[scene]] - late
            n = su + ac + re_
            n = min(n, len(F) - 1 - a); re_ = n - su - ac
            s = slice(a, a + n + 1)
            ahead, side = -(way[s, 1] - way[a, 1]), way[s, 0] - way[a, 0]
            if scene == "air": ahead, side = 0 * ahead, 0 * side  # a jump flies by itself
            cols = [np.concatenate([pose[k][s] / 0.5 for k in pose], 1), roll[s][:, None] / 1.0, yaw[s][:, None] / 0.5, drop[s][:, None] / 0.01, ahead[:, None] / 0.01, side[:, None] / 0.01]
            held = {k: v[s] for k, v in (("slip", slip), ("sheath", sheath)) if v is not None and (np.abs(v[s]) > [0.1] * 3 + [6] * 3).any() and weapon == "Katana"}  # only the katana's scabbard moves
            cols += [v / ([0.02] * 3 + [1] * 3) for v in held.values()]
            keep = [q for x, y in windows for q in range(x - 2, y + 3)]
            at = None if cut is None or not a <= cut < a + n else cut - a
            if at is not None: keep += [at, at + 1]
            knots = knots_of(np.concatenate(cols, 1), n, keep)
            x = np.array(knots) + a
            name = weapon + pascal(re.sub(r"^\d+ ", "", r[0]["id"]))
            kind = {"chain": "light", "heavy": "heavy", "crit": "skill", **RUNNING}[scene]
            turns = 360 * np.round((roll[s].max() + roll[s].min()) / 720)
            sight = r[0]["pause"] + r[0]["active"] * (r[0].get("at") or 0.5)
            thrust = r[0]["type"] == "thrust" if scene in RUNNING else bool(THRUST.search(r[0]["id"]))
            src = r[0].get("src") if len({q.get("src") for q in r}) < 2 else "Both"  # one end of the staff, then the other
            contact = [q + (row["active"] * (row.get("at") or 0.5)) for (q, _), row in zip(windows, r)]
            fast = 1.15 if scene in RUNNING else max(1, sight / 18) if scene != "chain" or opens(H, weapon, parts[0]) else 1.15
            gap = np.hypot(way[s, 0] - foe[s, 0], way[s, 1] - foe[s, 2])[: windows[-1][1] + 1].min()
            move = {"id": name, "kind": kind, "type": "strike" if src and src != "Both" else "thrust" if thrust else "blunt" if weapon in ("Mace", "Bo") else "slash", "src": src, "f": (su, ac, re_),
                    "pause": int(round(r[0]["pause"])), "gap": min(4 if scene == "run" else 3, H["Reach"] + 2, round(float(gap) - 0.1, 2)), "lunge": round(float(ahead[int(contact[-1])]), 2), "fastest": fast, "windows": [(x0 - su, x1 - su) for x0, x1 in windows] if len(windows) > 1 else None,
                    "rehit": max(windows[0][1] - windows[0][0] + 0.5, windows[1][0] - windows[0][1]) if len(windows) > 1 else None}
            tip = blade(F[a + int(round(contact[-1]))], weapon, H, r[-1].get("src"))
            move["zone"] = zone(tip, foe[a + int(round(contact[-1]))])
            lines = [f"free = true, settle = {SETTLE}, {"" if at is None else f"cut = {at}, "}knots = {{{','.join(map(str, knots))}}},"]
            p = []
            for k in KEYS + ["RT", "LT"]:
                ch = [pack(pose[k][x, c] - whole(pose[k][s, c], k, c), 0.1) for c in range(3)]
                if ch != ["0", "0", "0"]: p.append(f"{k} = {{ {', '.join(ch)} }}")
            lines.append("pose = { " + ", ".join(p) + " },")
            lines.append(f"roll = {pack(roll[x] - turns, 0.1)}, drop = {pack(drop[x], 0.001)}, ahead = {pack(ahead[np.array(knots)], 0.005)}, side = {pack(side[np.array(knots)], 0.005)}, yaw = {pack(yaw[x] - 360 * np.round(yaw[a] / 360), 0.2)},")
            for k, v in held.items(): lines.append(f"{k} = {{ " + ", ".join(pack(v[np.array(knots), c], 0.01 if c < 3 else 0.1) for c in range(6)) + " },")
            out.append((move, lines))
            jump = {k: np.abs(np.diff(pose[k][s], axis=0)).max() for k in pose}
            report.append((name, n, len(knots), max(jump, key=jump.get), round(max(jump.values()))))
    return out, guard, report


def opens(H, weapon, i):
    first = 0
    for n in H["Strings"][weapon]:
        if i == first: return True
        first += n
    return False


def blade(frame, weapon, H, src):
    """the line that strikes, in the film's own space"""
    if src and src != "Butt": i = KEYS.index("RA") * 7; return frame[i:i + 3], frame[i:i + 3]
    g, up = frame[105:108], matrix(frame[108:112])[:, 1]
    return (g, g - up * H["Butt"]) if src else (g, g + up * H["Reach"])


def zone(line, foe):
    """how high on the other body it lands"""
    a, b = line
    best = min((np.hypot(*(a + (b - a) * u - foe[:3])[[0, 2]]), (a + (b - a) * u)[1]) for u in np.linspace(0, 1, 21))[1] - 3
    return "head" if best > 1.1 else "high" if best > 0.3 else "mid" if best > -1.1 else "low"


def table(luau_text, name):
    """a table of HitboxData as Python: rows and numbers only"""
    i = luau_text.index(f"HitboxData.{name} = {{") + len(f"HitboxData.{name} = ")
    depth, j = 0, i
    while True:
        depth += {"{": 1, "}": -1}.get(luau_text[j], 0); j += 1
        if not depth: break
    t = re.sub(r"--[^\n]*", "", luau_text[i:j])
    def val(k):
        while t[k].isspace() or t[k] == ",": k += 1
        if t[k] == "{":
            k += 1; obj, arr = {}, []
            while True:
                while t[k].isspace() or t[k] == ",": k += 1
                if t[k] == "}": return (arr if arr else obj), k + 1
                m = re.match(r"(\w+)\s*=\s*", t[k:])
                if m: obj[m[1]], k = val(k + m.end())
                else: v, k = val(k); arr.append(v)
        m = re.match(r'"([^"]*)"|(-?[\d.]+)', t[k:])
        return (m[1] if m[1] is not None else float(m[2])), k + m.end()
    return val(0)[0]


def lua(v):
    if isinstance(v, bool): return str(v).lower()
    if isinstance(v, str): return f'"{v}"'
    if isinstance(v, (list, tuple)): return "{ " + ", ".join(lua(x) for x in v) + " }"
    return f"{v:.3f}".rstrip("0").rstrip(".") if isinstance(v, float) else str(v)


def write(weapon, moves, guard, added=False):
    fields = ("id", "type", "src", "f", "pause", "zone", "lunge", "gap", "fastest", "windows", "rehit")
    def one(m, lines):
        head = ", ".join(f"{k} = {lua(m[k])}" for k in fields if m.get(k) is not None)
        return "{ " + head + ",\n\t\tmotion = { " + "\n\t\t\t".join(lines) + " } }"
    g = ", ".join(f"{k} = {{ {', '.join(lua(round(float(x), 1)) for x in v)} }}" for k, v in guard.items() if np.abs(v).max() > 0.05)
    light = ",\n\t\t".join(one(m, l) for m, l in moves if m["kind"] == "light")
    rest = [f"\t{slot} = {one(m, l)},\n" for slot, kind in (("heavy", "heavy"), ("skill", "skill"), ("sprint", "sprint"), ("air", "air")) for m, l in moves if m["kind"] == kind]
    at = root / "combat/weaponstyles" / f"{(SETS | PLAIN)[weapon]}.lua"
    if added and weapon in PLAIN:
        text = (f"-- Elysium: the {weapon}'s blows out of a run and out of a jump; the rest of its style is still in the moveset of the same name.\n"
                "-- Made by tools/animlab/styles_bake.py --running: do not edit.\n" + "return {\n" + "".join(rest) + "}\n")
        at.write_text(text)
        return len(text)
    if added:  # the rest of the style stays as it is
        text = re.split(r"^\t(?:sprint|air) = ", at.read_text(), flags=re.M)[0].removesuffix("}\n") + "".join(rest) + "}\n"
        at.write_text(text)
        return len(text)
    text = (f"-- Elysium: the {weapon}'s own way to fight (light chain, heavy, critical), cut out of the approved films.\n"
            "-- Made by tools/animlab/styles_bake.py: do not edit. Movesets lays it over the moveset of the same name.\n"
            f"return {{\n\tguard = {{ {g} }},\n\tlight = {{\n\t\t{light},\n\t}},\n{''.join(rest)}}}\n")
    at.write_text(text)
    return len(text)


if __name__ == "__main__":
    added = "--running" in sys.argv  # only the blows out of a run and out of a jump, added to the style that is there
    if added: sys.argv.remove("--running")
    folder = pathlib.Path(sys.argv[1])
    source = (root / "combat/HitboxData.lua").read_text()
    H = {"Weapons": table(source, "Weapons"), "Strings": {w: [int(x) for x in n.split(",")] for w, n in re.findall(r"(\w+) = chain\(\{([\d, ]+)\}", source)}}
    weapons = (root / "src/shared/WeaponData.lua").read_text()
    (root / "combat/weaponstyles").mkdir(exist_ok=True)
    for weapon in sys.argv[2:] or SETS:
        entry = re.search(rf"^\t{weapon} = \{{.*?\}} \}},?$", weapons, re.M | re.S)[0]
        for k in ("Reach", "Butt"): H[k] = float(re.search(rf"{k} = (-?[\d.]+)", entry)[1])
        g = re.search(r"GripRoll = (-?\d+)", entry)
        moves, guard, report = bake(weapon, folder, H, float(g[1]) if g else 0, added)
        print(weapon, write(weapon, moves, guard[0], added), "characters, guard roll", round(guard[1], 1), *report, sep="\n  ")

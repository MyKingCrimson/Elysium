#!/usr/bin/env python3
"""compare.py OLD.tsv NEW.tsv: what changed between two audits (see audit.luau)."""
import sys
C = "weapon move kind type cover edge thrust reach pop popat through dip skate float hits look".split()
def load(p): return {(r[0], r[1]): dict(zip(C, r)) for r in (l.rstrip("\n").split("\t") for l in open(p)) if len(r) >= 14}
a, b = load(sys.argv[1]), load(sys.argv[2])
H = lambda r, c="look": {int(x.split(":")[0]): float(x.split(":")[1]) for x in r.get(c, "").split(",") if x}
new = sorted(k[1] for k in b if k not in a); b = {k: v for k, v in b.items() if k in a} # moves that did not exist before
if new: print("NEW MOVES:", *new)
same = [k for k in b if H(a[k], "hits").keys() == H(b[k], "hits").keys()]; late = max(abs(H(a[k], "hits")[i] - v) for k in b for i, v in H(b[k], "hits").items() if i in H(a[k], "hits"))
diff = sum(len(H(a[k], "hits").keys() ^ H(b[k], "hits").keys()) for k in b); print(f"SERVER HITS: {len(same)} of {len(b)} moves hit exactly the same spots; {diff} of {sum(len(H(a[k],chr(104)+chr(105)+chr(116)+chr(115))) for k in b)} spots differ; largest timing change {late:.3f} frames")
tot = {}
flags = []
for k in b:
    o, n = a[k], b[k]
    ho, hn = H(o), H(n)
    lost = [i for i in ho if i not in hn]; both = [i for i in ho if i in hn]
    dt = sum(hn[i] - ho[i] for i in both) / max(1, len(both))
    front = [i for i in range(1, 217) if (i - 1) % 9 == 4]
    fl = max([(i - 1) // 9 * .5 + 1.5 for i in front if i in ho] or [0]); fn = max([(i - 1) // 9 * .5 + 1.5 for i in front if i in hn] or [0])
    for m in ("edge", "thrust", "pop", "through", "dip", "skate", "float"):
        t = tot.setdefault(m, [0, 0, 0, 0]); x, y = float(o[m]), float(n[m]); t[0] += x; t[1] += y; t[2] = max(t[2], x); t[3] = max(t[3], y)
    t = tot.setdefault("cover", [0, 0, 0, 0]); t[0] += len(ho); t[1] += len(hn)
    t = tot.setdefault("frame of contact shift", [0, 0, 0, 0]); t[1] += dt; t[3] = max(t[3], abs(dt))
    w = []
    if len(hn) < len(ho) * .85 or abs(fn - fl) > .5: w.append(f"cover {len(ho)}->{len(hn)} front {fl}->{fn}")
    if len(hn) > len(ho) * 1.25: w.append(f"MORE cover {len(ho)}->{len(hn)} front {fl}->{fn}")
    if abs(dt) > 1: w.append(f"contact {dt:+.1f}f")
    if float(n["edge"]) > max(15, float(o["edge"])): w.append(f"edge {o['edge']}->{n['edge']}")
    if float(n["thrust"]) > max(12, float(o["thrust"]) + 1): w.append(f"thrust {o['thrust']}->{n['thrust']}")
    if int(n["through"]) > int(o["through"]): w.append(f"through body {o['through']}->{n['through']}")
    if float(n["dip"]) > .15: w.append(f"dip {o['dip']}->{n['dip']}")
    if float(n["pop"]) > 60: w.append(f"pop {o['pop']}->{n['pop']}@{n['popat']}")
    if w: flags.append(f"{k[0]:10} {k[1]:15} {n['kind']:8} " + "; ".join(w))
for m, t in tot.items(): print(f"{m:24} mean {t[0]/len(b):7.2f} -> {t[1]/len(b):7.2f}   worst {t[2]:7.2f} -> {t[3]:7.2f}")
print(len(flags), "of", len(b), "moves flagged"); print("\n".join(flags))

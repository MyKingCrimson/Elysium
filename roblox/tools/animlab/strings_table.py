#!/usr/bin/env python3
"""python3 strings_table.py OUTDIR   Every weapon's light chain as a picture page (t.html, to be photographed) and as a table for HITBOX-RULES.md (t.md), from combat/HitboxData.lua."""
import pathlib, re, sys
lab = pathlib.Path(__file__).resolve().parent; out = pathlib.Path(sys.argv[1])
D = {w: ([int(x) for x in st.split(",")], int(q), int(p), int(e)) for w, st, q, p, e in
     re.findall(r"(?<!local )\b(\w+) = chain\(\{ ([\d, ]+) \}, (\d+), (\d+), (\d+)\)", (lab.parent.parent / "combat/HitboxData.lua").read_text())}
T = [("Daggers", "Many quick, light blows", [("Dagger", "three stabs, then a long stab from a deep crouch and a kick"), ("Karambit", "two hooks to open, three to finish")]),
     ("Swords", "The basic pattern, two and two", [("Sword", "plain and even: the one to learn on"), ("Katana", "a long first cut that comes back like lightning"), ("Gladius", "as the sword, but tighter and closer"),
      ("Sabre", "one bait, then three flowing cuts"), ("Rapier", "three quick thrusts, then the long lunge")]),
     ("Longsword", "A hand and a half: between the swords and the greatswords", [("Longsword", "two, two, and a parting blow")]),
     ("Greatswords", "Few blows, slow and heavy", [("Greatsword", "one sweep, then return and overhead fall"), ("Twinsun", "two and two, on the greatsword's slow beat")]),
     ("Spears and staffs", "Reach first, then the finish", [("Spear", "two long, slow thrusts, then the shove"), ("Qiang", "two and two, whipping"), ("Hoplite", "one thrust over the shield, then three"),
      ("Moonglaive", "three turning cuts, then the great one"), ("Bo", "three taps, then two sweeps")]),
     ("Axes and mace", "Long waits, one blow hurts", [("VikingAxe", "two and two"), ("Battleaxe", "one threat, then a frenzy of three"), ("Greataxe", "one, one, then two: the most warning of all"), ("Mace", "one, two, then the crown blow")]),
     ("Pairs and fists", "The longest strings", [("Kali", "a drum roll of four, then the spin"), ("TwinBlades", "two to open, then four, left and right"), ("Fists", "three punches, then the big one")])]
NAMES = {"VikingAxe": "Viking axe", "TwinBlades": "Twin blades", "Bo": "Bo staff"}
assert sorted(n for t in T for n, _ in t[2]) == sorted(D), "every weapon stands in the table once"
K = 560 / max(sum((n - 1) * q for n in st) + (len(st) - 1) * p + e for st, q, p, e in D.values())
rows, md = "", ["| Weapon | Strings | Inside a string | Pause | End | Its own turn |", "|---|---|---|---|---|---|"]
for kind, line, weapons in T:
    rows += f"<tr class=t><td colspan=6><b>{kind}</b> <i>{line}</i></td></tr>"
    for w, own in weapons:
        st, q, p, e = D[w]; x, g, n, pat = 0, "", 1, []
        for i, k in enumerate(st):
            if i: g += f'<u style="left:{x*K+9}px;width:{p*K-9}px"></u>'; x += p
            pat.append("-".join(str(n + j) for j in range(k)))
            g += f'<s style="left:{x*K}px;width:{(k-1)*q*K+9}px"></s>' + "".join(f'<b style="left:{(x+j*q)*K}px"></b>' for j in range(k))
            n += k; x += (k - 1) * q
        g += f'<em style="left:{x*K+9}px;width:{e*K-9}px"></em>'
        film = " <small>film</small>" if w in ("Dagger", "Katana", "Greatsword") else ""
        rows += f'<tr><td class=w>{NAMES.get(w, w)}{film}</td><td class=p>{" <q>pause</q> ".join(pat)}</td><td><div class=l>{g}</div></td><td class=n>{p/60:.2f} s</td><td class=n>{e/60:.2f} s</td><td class=d>{own}</td></tr>'
        md.append(f"| {NAMES.get(w, w)} | {', pause, '.join(pat)} | {q} | {p} ({p/60:.2f} s) | {e} ({e/60:.2f} s) | {own} |")
HEAD = """<meta charset=utf8><style>body{margin:0;background:#17130f;color:#eae2d2;font:19px/1.3 "DejaVu Serif",serif;padding:34px 40px;width:1660px}h1{font-size:34px;margin:0 0 6px;font-weight:600}p{margin:0 0 18px;color:#b9ae9a}table{border-collapse:collapse;width:100%}td{padding:7px 14px 7px 0;border-bottom:1px solid #2d261f;white-space:nowrap}.t td{padding-top:18px;color:#d9b45c;border-bottom:1px solid #5b4a2a}.t i{color:#a1957f;font-size:17px;margin-left:10px}.w{font-weight:600}.w small{color:#17130f;background:#d9b45c;border-radius:3px;padding:0 6px;font-size:14px;font-weight:600}q{quotes:none;color:#d9b45c;font-size:15px}.l{position:relative;width:580px;height:22px}.l>*{position:absolute;top:0}.l b{width:9px;height:22px;background:#eae2d2;border-radius:2px}.l s{top:9px;height:4px;background:#8d8371}.l u{top:3px;height:16px;background:#d9b45c;border-radius:2px;margin-left:3px;transform:scaleX(.97)}.l em{top:9px;height:4px;background:#4a4036}.n{text-align:right;font-variant-numeric:tabular-nums}.d{color:#b9ae9a;font-size:17px}.k{display:inline-block;vertical-align:middle;margin:0 6px 0 18px}</style><h1>Light attack strings, a proposal for every weapon</h1><p><span class=k style="margin-left:0;width:9px;height:20px;background:#eae2d2"></span>a blow lands<span class=k style="width:46px;height:14px;background:#d9b45c"></span>the pause: time to see the next blow and parry it<span class=k style="width:46px;height:4px;background:#4a4036"></span>the chain is over, a new one cannot start sooner. All bars at the same scale.</p><table><tr style="color:#a1957f;font-size:16px"><td>Weapon<td>Strings<td>In time<td class=n>Pause<td class=n>End<td>Its own turn</tr>"""
(out / "t.md").write_text("\n".join(md)); (out / "t.html").write_text(HEAD + rows + "</table>")

"""The code of the ship parts and the small works as small patches for the PLAYTEST file: python3 build_install.py <out.lua>
The scripts there were written by install_ship_crews.lua (commit BASE) and other installers have put lines of their own between ours, so nothing is replaced whole:
every change is a piece of old text that must stand there exactly once. Both ways are in the one file (MODE "install" and "undo")."""
import difflib, importlib.util, os, subprocess, sys
BASE = "69d4df53"  # what install_ship_crews.lua was built from
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, "..", "..", "..")
_s = importlib.util.spec_from_file_location("ships", os.path.join(HERE, "..", "patches.py")); _m = importlib.util.module_from_spec(_s); _s.loader.exec_module(_m)
shared = lambda n: ("ReplicatedStorage.Ships." + n, f"roblox/ships/{n}.lua")
FILES = [shared(n) for n in ("Company", "CompanyClient", "CompanyData", "DeckWash", "ShipClient", "ShipConfig", "ShipDamage", "ShipSpray", "ShipView", "ShipWorld")]
FILES += [("ServerScriptService." + n, f"roblox/ships/{n}.lua") for n in ("CompanyService", "ShipService")] + [("StarterPlayer.StarterPlayerScripts.AdminClient", "roblox/src/client/AdminClient.client.lua")]


def pieces(old, new):
    """[(old text, new text)], each with just enough untouched lines round it to stand once in the old and once in the new script"""
    a, b, out = old.splitlines(True), new.splitlines(True), []
    for tag, i0, i1, j0, j1 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag == "equal": continue
        up = 1 if i0 else 0; down = 0
        while True:
            x, y = "".join(a[i0 - up:i1 + down]), "".join(b[j0 - up:j1 + down])
            told = old.count(y) == 0 if len(y) >= len(x) else new.count(x) == 0  # the longer text tells whether a piece is in
            if x.strip() and y.strip() and old.count(x) == 1 and new.count(y) == 1 and told: break
            assert up < 12, (tag, a[i0 - 1:i1 + 1])
            if up <= down and i0 - up > 0: up += 1
            else: down += 1
        out.append((x, y))
    return out


def quote(s):
    n = 1
    while "]" + "=" * n + "]" in s or s.endswith("]" + "=" * n): n += 1
    return "[" + "=" * n + "[\n" + s + "]" + "=" * n + "]"


rows = []
for path, f in FILES:
    old = _m.INSTALLED(subprocess.check_output(["git", "-C", ROOT, "show", f"{BASE}:{f}"], text=True)); new = _m.INSTALLED(open(os.path.join(ROOT, f), encoding="utf-8").read())
    P = pieces(old, new); t = old
    for x, y in P: t = t.replace(x, y, 1)
    assert t == new, path  # the pieces make the script, whole
    rows.append('\t{ "%s", {\n%s\n\t} },' % (path, "\n".join("\t\t{ %s, %s }," % (quote(x), quote(y)) for x, y in P))); print(path, len(P))
lua = open(os.path.join(HERE, "install.lua"), encoding="utf-8").read().replace("\t--PATCHES--", "\n".join(rows))
open(sys.argv[1], "w", encoding="utf-8").write(lua); print(len(lua), "characters")

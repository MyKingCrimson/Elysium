"""The code of the ship parts and the small works, and that of the water round the ships, as small patches for the PLAYTEST file: python3 build_install.py parts|water <out.lua>
The scripts there were written by install_ship_crews.lua (commit BASE) and other installers have put lines of their own between ours, so nothing is replaced whole:
every change is a piece of old text that must stand there exactly once. Both ways are in the one file (MODE "install" and "undo"). The two can go in in either order, both after the crews."""
import difflib, importlib.util, os, subprocess, sys
BASE = "69d4df53"  # what install_ship_crews.lua was built from
PARTS = "8d85d0fd"  # the parts and small works, finished
WHAT = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, "..", "..", "..")
_s = importlib.util.spec_from_file_location("ships", os.path.join(HERE, "..", "patches.py")); _m = importlib.util.module_from_spec(_s); _s.loader.exec_module(_m)
shared = lambda n: ("ReplicatedStorage.Ships." + n, f"roblox/ships/{n}.lua")
FILES = [shared(n) for n in ("Company", "CompanyClient", "CompanyData", "DeckWash", "ShipClient", "ShipConfig", "ShipDamage", "ShipView", "ShipWorld")]
FILES += [("ServerScriptService." + n, f"roblox/ships/{n}.lua") for n in ("CompanyService", "ShipService")] + [("StarterPlayer.StarterPlayerScripts.AdminClient", "roblox/src/client/AdminClient.client.lua")]
if WHAT == "water": FILES = [shared(n) for n in ("ShipConfig", "DeckWash", "ShipSpray")]
NEW = [n for n in ("HullWater", "WaveShapes", "WaterPictures")] if WHAT == "water" else []
HEAD = {"parts": """-- Elysium: the code of the ship parts and the small works for the PLAYTEST file. Edit mode, command bar. Safe to run twice.
-- After install_ship_crews.lua and 1_setup_ship_parts.lua.""", "water": """-- Elysium: the water round the ships, made cheap, for the PLAYTEST file. Edit mode, command bar. Safe to run twice. No uploads.
-- After install_ship_crews.lua; before or after the ship parts. It wakes by itself once the new sea (SeaFixed) is in."""}[WHAT] + """ MODE "check" changes nothing; "install" writes; "undo" puts every line back.
-- Built by roblox/ships/fits/build_install.py. Small patches only: lines of other installers stay. Either every piece fits or nothing is written."""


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


def at(commit, f): return _m.INSTALLED(subprocess.check_output(["git", "-C", ROOT, "show", f"{commit}:{f}"], text=True))
def here(f): return _m.INSTALLED(open(os.path.join(ROOT, f), encoding="utf-8").read())


rows = []
for path, f in FILES:
    old, new = (at(BASE, f), at(PARTS, f)) if WHAT == "parts" else (at(PARTS, f), here(f))
    if path.endswith("ShipSpray"): old = at(BASE, f); P = [(old, new)]  # written anew
    else: P = pieces(old, new)
    t = old
    for x, y in P: t = t.replace(x, y, 1)
    assert t == new, path  # the pieces make the script, whole
    if WHAT == "water" and not path.endswith("ShipSpray"):
        for x, y in P: assert at(BASE, f).count(x) == 1, (path, x)  # they fit without the ship parts too
    rows.append('\t{ "%s", {\n%s\n\t} },' % (path, "\n".join("\t\t{ %s, %s }," % (quote(x), quote(y)) for x, y in P))); print(path, len(P))
added = ['\t{ "ReplicatedStorage.Ships", "%s", %s },' % (n, quote(here(f"roblox/ships/{n}.lua"))) for n in NEW]
lua = open(os.path.join(HERE, "install.lua"), encoding="utf-8").read().replace("--HEAD--", HEAD, 1).replace("\t--PATCHES--", "\n".join(rows), 1).replace("\t--NEW--\n", "\n".join(added) + ("\n" if added else ""), 1).replace("ShipPartsInstall", "ShipWaterInstall" if WHAT == "water" else "ShipPartsInstall")
open(sys.argv[2], "w", encoding="utf-8").write(lua); print(len(lua), "characters")

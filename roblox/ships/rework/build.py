"""The rewritten ships for the PLAYTEST file, as one step after 3-07: python3 build.py <folder with the scripts as they are after 3-07> <out folder> [folder to write the result to]
Writes 3-08a_install_ship_rework.check.lua, 3-08b_...install.lua and undo_ship_rework.lua. What is ours alone is written whole (only over the very text it was made against);
where other installers have lines of their own, small patches: the difference between BASE and now, laid over the real text with diff3."""
import importlib.util, os, re, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); SHIPS = os.path.dirname(HERE)
BASE = "d0d45052"  # the last commit before the rewrite: what 3-02 was built from, with the parts and the water
_s = importlib.util.spec_from_file_location("ships", os.path.join(SHIPS, "patches.py")); _m = importlib.util.module_from_spec(_s); _s.loader.exec_module(_m)
def installed(t):
    t = re.sub(r'require\("\./(\w+)"\)', r'require(script.Parent:WaitForChild("\1")) :: any', t)
    return t.replace('WaitForChild("Sea"))', 'WaitForChild("HarbourSea"))')
src = open(os.path.join(SHIPS, "fits", "build_install.py"), encoding="utf-8").read()
ns = {"difflib": __import__("difflib")}; exec(src[src.index("def pieces("):src.index("def at(")], ns); pieces, quote = ns["pieces"], ns["quote"]
real, out = sys.argv[1], sys.argv[2]; result = sys.argv[3] if len(sys.argv) > 3 else None
NEW = ["ShipGuard", "ShipBody", "ShipLoad", "ShipControls", "ShipFleet", "ShipFooting", "ShipHelm", "ShipHud", "ShipEvents", "ShipRopes"]
OVER = ["ShipFigures", "ShipCrew", "ShipStation", "ShipClient"]
PATCHED = [("ReplicatedStorage.Ships.ShipDeck", "ShipDeck.lua"), ("ReplicatedStorage.Ships.ShipView", "ShipView.lua"), ("ReplicatedStorage.Ships.ShipWorld", "ShipWorld.lua"), ("ServerScriptService.ShipService", "ShipService.lua"), ("ServerScriptService.MusterService", "MusterService.lua"), ("StarterPlayer.StarterPlayerScripts.ShipBoot", "ShipBoot.client.lua")]
read = lambda p: open(p, encoding="utf-8").read()
def check(t):
    h = 7
    for b in t.encode(): h = (h * 31 + b) % 4294967296
    return h
def put(path, t):
    if result: open(os.path.join(result, path + ".lua"), "w", encoding="utf-8").write(t)
whole, rows = [], []
for n in NEW + OVER:
    t = installed(read(f"{SHIPS}/{n}.lua")); old = None if n in NEW else read(f"{real}/ReplicatedStorage.Ships.{n}.lua")
    whole.append('\t{ "%s", %d, %d, %s },' % (n, len(old.encode()) if old else 0, check(old) if old else 0, quote(t))); put("ReplicatedStorage.Ships." + n, t)
for path, f in PATCHED:
    old = read(f"{real}/{path}.lua"); d = tempfile.mkdtemp()
    open(d + "/a", "w").write(installed(subprocess.check_output(["git", "-C", SHIPS, "show", f"{BASE}:roblox/ships/{f}"], text=True))); open(d + "/b", "w").write(installed(read(f"{SHIPS}/{f}"))); open(d + "/r", "w").write(old)
    r = subprocess.run(["diff3", "-m", d + "/r", d + "/a", d + "/b"], capture_output=True, text=True); assert r.returncode == 0, (path, r.stdout[-400:])
    P = pieces(old, r.stdout); t = old
    for x, y in P: t = t.replace(x, y, 1)
    assert t == r.stdout, path
    rows.append('\t{ "%s", {\n%s\n\t} },' % (path, "\n".join("\t\t{ %s, %s }," % (quote(x), quote(y)) for x, y in P))); put(path, t); print(path, len(P), "pieces")
# two scripts of others: a joined deck still counts as fixed world for strike effects and the hook (found by the smoothness check)
d = tempfile.mkdtemp(); others = re.findall(r"^--- a/(\S+)\.lua$", read(HERE + "/joined_deck.diff"), re.M)
for path in others: open(f"{d}/{path}.lua", "w", encoding="utf-8").write(read(f"{real}/{path}.lua"))
subprocess.run(["patch", "-s", "-F0", "-p1", "-d", d, "-i", HERE + "/joined_deck.diff"], check=True)
for path in others:
    old, new = read(f"{real}/{path}.lua"), read(f"{d}/{path}.lua"); P = pieces(old, new); t = old
    for x, y in P:
        assert old.count(x) == 1, path; t = t.replace(x, y, 1)
    assert t == new, path
    rows.append('\t{ "%s", {\n%s\n\t} },' % (path, "\n".join("\t\t{ %s, %s }," % (quote(x), quote(y)) for x, y in P))); put(path, t); print(path, len(P), "pieces")
HEAD = """-- Elysium: the ships' and crews' code, rewritten, for the PLAYTEST file. Edit mode, command bar. No uploads, no models, can be run again.
-- After 3-02 to 3-07 (crews, great ships, parts, water, rigging). Any of those again only after this one's undo.
--   MODE "check"    changes nothing, says what fits
--   MODE "install"  only if everything fits; the old texts are kept in ServerStorage.ShipReworkBackup
--   MODE "undo"     puts every line back and takes the new modules out
-- Built by roblox/ships/rework/build.py: do not edit."""
lua = read(HERE + "/install.lua").replace("--HEAD--", HEAD, 1).replace("\t--WHOLE--", "\n".join(whole), 1).replace("\t--PATCHES--", "\n".join(rows), 1)
for mode, name in (("check", "3-08a_install_ship_rework.check.lua"), ("install", "3-08b_install_ship_rework.install.lua"), ("undo", "undo_ship_rework.lua")):
    t = lua.replace('local MODE = "check"', 'local MODE = "%s"' % mode, 1); open(os.path.join(out, name), "w", encoding="utf-8").write(t); print(name, len(t.encode()))

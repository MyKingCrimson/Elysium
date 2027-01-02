"""Step 3-09 for the PLAYTEST file, on top of 3-08 as it was saved there: python3 build_next.py <folder with the scripts as they are after 3-08> <out folder> [folder to write the result to]
Only small patches, laid over the real text with diff3, so lines of other installers stay. Writes 3-09a (check), 3-09b (install) and undo_ship_lighter.lua. 3-08's own undo needs this one's undo first."""
import os, re, shutil, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); SHIPS = os.path.dirname(HERE)
BASE = "2cc363e4"  # what 3-08 was built from
S, SS = "ReplicatedStorage.Ships.", "ServerScriptService."
LIST = [S + n for n in ("ShipPredict", "ShipFleet", "ShipCrew", "SailorPose", "ShipClient", "ShipFooting", "ShipView", "ShipBody")] + [SS + "ShipService", SS + "CompanyService"]
read = lambda p: open(p, encoding="utf-8").read()
def installed(t):
    t = re.sub(r'require\("\./(\w+)"\)', r'require(script.Parent:WaitForChild("\1")) :: any', t)
    return t.replace('WaitForChild("Sea"))', 'WaitForChild("HarbourSea"))')
src = read(SHIPS + "/fits/build_install.py"); ns = {"difflib": __import__("difflib")}; exec(src[src.index("def pieces("):src.index("def at(")], ns); pieces, quote = ns["pieces"], ns["quote"]
real, out = sys.argv[1], sys.argv[2]; result = sys.argv[3] if len(sys.argv) > 3 else None
if result: shutil.copytree(real, result, dirs_exist_ok=True)
rows = []
for path in LIST:
    f = path.split(".")[-1] + ".lua"; old = read(f"{real}/{path}.lua"); d = tempfile.mkdtemp()
    base, now = installed(subprocess.check_output(["git", "-C", SHIPS, "show", f"{BASE}:roblox/ships/{f}"], text=True)), installed(read(f"{SHIPS}/{f}"))
    if base == now: continue
    for n, t in (("a", base), ("b", now), ("r", old)): open(f"{d}/{n}", "w", encoding="utf-8").write(t)
    r = subprocess.run(["diff3", "-m", d + "/r", d + "/a", d + "/b"], capture_output=True, text=True); assert r.returncode == 0, (path, r.stdout[-400:])
    P = pieces(old, r.stdout); t = old
    for x, y in P:
        assert t.count(x) == 1, path; t = t.replace(x, y, 1)
    assert t == r.stdout, path
    rows.append('\t{ "%s", {\n%s\n\t} },' % (path, "\n".join("\t\t{ %s, %s }," % (quote(x), quote(y)) for x, y in P))); print(path, len(P), "pieces")
    if result: open(f"{result}/{path}.lua", "w", encoding="utf-8").write(t)
HEAD = """-- Elysium: the ships, lighter, and one ship per captain, for the PLAYTEST file. Edit mode, command bar. No uploads, no models, can be run again.
-- After 3-08. The undo of 3-08 needs this one's undo first.
--   MODE "check"    changes nothing, says what fits
--   MODE "install"  only if everything fits
--   MODE "undo"     puts every line back
-- Built by roblox/ships/rework/build_next.py: do not edit."""
lua = read(HERE + "/install.lua").replace("--HEAD--", HEAD, 1).replace("\t--WHOLE--\n", "", 1).replace("\t--PATCHES--", "\n".join(rows), 1).replace("ShipReworkBackup", "ShipLighterBackup").replace("[ShipRework]", "[ShipLighter]")
for mode, name in (("check", "3-09a_install_ship_lighter.check.lua"), ("install", "3-09b_install_ship_lighter.install.lua"), ("undo", "undo_ship_lighter.lua")):
    t = lua.replace('local MODE = "check"', 'local MODE = "%s"' % mode, 1); open(os.path.join(out, name), "w", encoding="utf-8").write(t); print(name, len(t.encode()))

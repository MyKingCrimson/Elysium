"""Step 3-10 for the PLAYTEST file, on top of 3-09 as it was saved there: python3 build_harbours.py <folder with the scripts as they are after 3-09> <out folder> [folder to write the result to]
A ship for every captain at every harbour, above and below. Three new modules, and small patches laid over the real text with diff3, so lines of other installers stay. Undo this one before 3-09."""
import os, re, shutil, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); SHIPS = os.path.dirname(HERE)
BASE = "2c376c85"  # what 3-09 was built from
S, SS, R = "ReplicatedStorage.Ships.", "ServerScriptService.", "ReplicatedStorage."
NEW = ["BelowRocks", "ShipWaters", "HarbourBerths"]
LIST = [S + n for n in ("CompanyData", "ShipConfig", "ShipSim", "ShipWorld", "ShipCaptain", "ShipFleet", "ShipHud", "ShipView", "ShipClient", "ShipHelm", "ShipStation", "CompanyClient")] + [SS + n for n in ("ShipService", "MusterService", "CompanyService")]
# lines that are not in these sources: other steps or other threads wrote them. Each must stand there once.
SEA = 'local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any\n'
RAW = {
    SS + "ShipService": [("Vector3.new(x, 0, z), ship.state.yaw)", "Vector3.new(x, ship.state.y, z), ship.state.yaw)")],
    SS + "CompanyService": [(SEA, ""), ("SAILING.launched(ship, place.harbour)", "SAILING.launched(ship, pier.id)"), ("SAILING.moored(ship, place.harbour)", "SAILING.moored(ship, place.pier)")],
    R + "HarbourSea": [
        ("local OX, OZ, LEVEL, BED = Data.ox, Data.oz, Data.level, Data.bed\n", "local OX, OZ, LEVEL, BED = Data.ox, Data.oz, Data.level, 68 -- Data.bed, the floor as it is drawn (82), lies unseen under dark water; a great hull draws 17\n-- Siren's End: the sea's map has its basin as land (one bed height in 100 studs); the ground there really lies 30 studs deep.\nlocal QUAY = { x0 = 4684, x1 = 5300, z0 = -3940, z1 = -2900, bed = -30 }\n"),
        ("local inside = H2.inside\n", "local inside = H2.inside\nlocal function dredged(x: number, z: number): boolean\n\treturn x > QUAY.x0 and x < QUAY.x1 and z > QUAY.z0 and z < QUAY.z1\nend\n"),
        ("\treturn Sea.depth(x, z, t)\n", "\treturn if dredged(x, z) then Sea.level(x, z, t) - min(Sea.bed(x, z), QUAY.bed) else Sea.depth(x, z, t)\n"),
        ("\treturn if inside(x, z) then BED else Sea.bed(x, z)\n", "\treturn if inside(x, z) then BED elseif dredged(x, z) then min(Sea.bed(x, z), QUAY.bed) else Sea.bed(x, z)\n"),
        ("\treturn if inside(x, z) then wall(x, z) > 0 else Sea.covers(x, z)\n", "\treturn if inside(x, z) then wall(x, z) > 0 else dredged(x, z) or Sea.covers(x, z)\n"),
    ],
    SS + "SeaFocus": [ # the middle of what is loaded lay at height 0, also for who sails 3,000 studs under it
        ("type Ship = { x: number, z: number,", "type Ship = { x: number, y: number, z: number,"),
        ("local now: Ship = { x = x, z = z,", "local now: Ship = { x = x, y = ship.state.y < -1000 and ship.state.y or 0, z = z,"),
        ("make(player, Vector3.new(ship.x, 0, ship.z))", "make(player, Vector3.new(ship.x, ship.y, ship.z))"),
        ("Vector3.new(ship.x + focus.x, 0, ship.z + focus.z)", "Vector3.new(ship.x + focus.x, ship.y, ship.z + focus.z)"),
    ],
    SS + "DiveService": [("#ships.near(p.X, p.Z, NET.NearShip) > 0", "#ships.near(p.X, p.Z, NET.NearShip, p.Y) > 0"), ("in ships.near(p.X, p.Z, 160) do", "in ships.near(p.X, p.Z, 160, p.Y) do")],
}
read = lambda p: open(p, encoding="utf-8").read()
def installed(t):
    t = re.sub(r'require\("\./(\w+)"\)', r'require(script.Parent:WaitForChild("\1")) :: any', t).replace(" :: any :: any", " :: any")
    t = t.replace("if Sea.inside and Sea.inside(", "if Sea.inside(") # a guard for the offline tests, never in the game
    return t.replace('WaitForChild("Sea"))', 'WaitForChild("HarbourSea"))')
src = read(SHIPS + "/fits/build_install.py"); ns = {"difflib": __import__("difflib")}; exec(src[src.index("def pieces("):src.index("def at(")], ns); pieces, quote = ns["pieces"], ns["quote"]
def joined(old, new, gap=7):
    """like pieces, but changes that stand close together are one piece, so that no piece needs a line another one has changed"""
    import difflib
    a, b, runs = old.splitlines(True), new.splitlines(True), []
    for tag, i0, i1, j0, j1 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag == "equal": continue
        if runs and i0 - runs[-1][1] < gap: runs[-1][1], runs[-1][3] = i1, j1
        else: runs.append([i0, i1, j0, j1])
    out = []
    for i0, i1, j0, j1 in runs:
        up, down = (1 if i0 else 0), 0
        while True:
            x, y = "".join(a[i0 - up:i1 + down]), "".join(b[j0 - up:j1 + down])
            told = old.count(y) == 0 if len(y) >= len(x) else new.count(x) == 0
            if x.strip() and y.strip() and old.count(x) == 1 and new.count(y) == 1 and told: break
            assert up + down < 14, a[i0 - 1:i1 + 1]
            if up <= down and i0 - up > 0: up += 1
            else: down += 1
        out.append((x, y))
    return out
real, out = sys.argv[1], sys.argv[2]; result = sys.argv[3] if len(sys.argv) > 3 else None
if result: shutil.copytree(real, result, dirs_exist_ok=True)
rows, whole = [], []
for n in NEW:
    t = installed(read(f"{SHIPS}/{n}.lua")); whole.append('\t{ "%s", 0, 0, %s },' % (n, quote(t)))
    if result: open(f"{result}/{S}{n}.lua", "w", encoding="utf-8").write(t)
for path in LIST + [p for p in RAW if p not in LIST]:
    f = path.split(".")[-1] + ".lua"; old = new = read(f"{real}/{path}.lua")
    if path in LIST:
        d = tempfile.mkdtemp()
        base, now = installed(subprocess.check_output(["git", "-C", SHIPS, "show", f"{BASE}:roblox/ships/{f}"], text=True)), installed(read(f"{SHIPS}/{f}"))
        if f == "CompanyService.lua": base = base.replace(SEA, "") # another step's line stands against it: taken out below
        for n, t in (("a", base), ("b", now), ("r", old)): open(f"{d}/{n}", "w", encoding="utf-8").write(t)
        r = subprocess.run(["diff3", "-m", d + "/r", d + "/a", d + "/b"], capture_output=True, text=True); assert r.returncode == 0, (path, re.findall(r"<<<<<<<.*?>>>>>>>", r.stdout, re.S)[:2]); new = r.stdout
    for x, y in RAW.get(path, []):
        assert new.count(x) == 1, (path, new.count(x), x); new = new.replace(x, y)
    P = joined(old, new); t = old
    for x, y in P:
        assert t.count(x) == 1, (path, t.count(x), x[:300]); t = t.replace(x, y, 1)
    assert t == new, path
    for x, y in reversed(P):
        assert t.count(y) == 1, (path, "undo", y[:200]); t = t.replace(y, x, 1)
    assert t == old, path
    rows.append('\t{ "%s", {\n%s\n\t} },' % (path, "\n".join("\t\t{ %s, %s }," % (quote(x), quote(y)) for x, y in P))); print(path, len(P), "pieces")
    if result: open(f"{result}/{path}.lua", "w", encoding="utf-8").write(new)
HEAD = """-- Elysium: a ship at every harbour and landing, above and below, for the PLAYTEST file. Edit mode, command bar. No uploads, no models, can be run again.
-- After 3-09. The undo of 3-09 needs this one's undo first.
--   MODE "check"    changes nothing, says what fits
--   MODE "install"  only if everything fits
--   MODE "undo"     puts every line back and takes the new modules out
-- Built by roblox/ships/rework/build_harbours.py: do not edit."""
lua = read(HERE + "/install.lua").replace("--HEAD--", HEAD, 1).replace("\t--WHOLE--", "\n".join(whole), 1).replace("\t--PATCHES--", "\n".join(rows), 1).replace("ShipReworkBackup", "ShipHarboursBackup").replace("[ShipRework]", "[ShipHarbours]")
for mode, name in (("check", "3-10a_install_ship_harbours.check.lua"), ("install", "3-10b_install_ship_harbours.install.lua"), ("undo", "undo_ship_harbours.lua")):
    t = lua.replace('local MODE = "check"', 'local MODE = "%s"' % mode, 1); open(os.path.join(out, name), "w", encoding="utf-8").write(t); print(name, len(t.encode()))

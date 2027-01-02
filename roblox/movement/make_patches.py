"""python3 make_patches.py LIVE: works out how the live scripts (a folder from tools/rbxl_scripts.py) become the ones in the repo.
Writes patches.json (read by patches.py) and checks that applying it the installer's way gives exactly the wanted text."""
import difflib, json, pathlib, re, sys
here = pathlib.Path(__file__).resolve().parent; root = here.parent; live = pathlib.Path(sys.argv[1])
FILES = {
    "ReplicatedStorage.Locomotion": "src/shared/Locomotion.lua",
    "ReplicatedStorage.MoveBank": "src/shared/MoveBank.lua",
    "ReplicatedStorage.AnimConfig": "combat/AnimConfig.lua",
    "ReplicatedStorage.Kinematics": "combat/Kinematics.lua", # the grip in the fist (PR 53): always together with CombatServer below
    "ReplicatedStorage.Parkour": "parkour/Parkour.lua",
    "StarterPlayer.StarterPlayerScripts.MountClient": "stable/MountClient.lua", # its gallop widening goes through TravelCam
    "StarterPlayer.StarterPlayerScripts.ParkourClient": "parkour/ParkourClient.client.lua",
    "StarterPlayer.StarterPlayerScripts.CombatClient": "src/client/CombatClient.client.lua",
    "ReplicatedStorage.ClothSim": "cloth/ClothSim.lua", # these two and ClothData below: the animation thread's, from PR 53, only as a set
    "ReplicatedStorage.ClothSolver": "cloth/ClothSolver.lua",
}
# lines the repo has ahead of the game that belong to other work: they stay out of this install, as long as the game lacks them
KEEP = {"StarterPlayer.StarterPlayerScripts.CombatClient": [(
    "	if not (char and char.Parent and info) or info.creature then return end -- [ElysiumCreatures] creatures move by KeeperClient and CreatureClient\n",
    "	if not (char and char.Parent and info) then return end\n")]}
# Modules where the game is ahead of this branch (ClothData holds every armour's hems): only the named lines of the repo go in, after the line before them, and what over_any_skirt changes.
LINES = {"ReplicatedStorage.ClothData": ("cloth/ClothData.lua", [["	GroundGap = ", "	GroundTumble = "],
    ["	-- Under water ", "	Water = ", "	WaterAttribute = ", "	WaterHold = ", "	WaterLean = ", "	WaterSway = "]])} # (cloth in water sleeps until a character has SeaSwim)

SWAPS = {"ServerScriptService.CombatServer": ("src/server/CombatServer.server.lua", [
    ("-\nlocal GRIP_OFFSET = KIN.GRIP\n", "-\n"), ("	local c0 = GRIP_OFFSET * ", "	local c0 = KIN.shown(def, hand.Size.Z) * ")])}
# Hit-stop shows the weapon in the target (PR 53, a1fd13e): the server tells the frame of the touch.
TOUCHED = [("heavy, ACFG.Feel.HitStop.block)", "heavy, ACFG.Feel.HitStop.block, a.hits[target])"),
    ("stop = stop, charge = a.charge or 0 })", "stop = stop, charge = a.charge or 0, frame = a.hits[target] })")]
MENU_AT = """	UI.choice("Menu camera", { { "Drift", true }, { "Still", false } }, UI.Settings.MenuMotion, function(v)
		UI.setSetting("MenuMotion", v)
	end, { LayoutOrder = 12, Parent = side })
"""
MENU_ROW = """	-- read by TravelCam: the view opens up while you roam, never in a fight
	if game:GetService("Lighting"):GetAttribute("TravelCam") == 1 then
		UI.choice("Roaming camera", { { "Wide", true }, { "Close", false } }, UI.Settings.TravelCamera ~= false, function(v)
			UI.setSetting("TravelCamera", v)
		end, { LayoutOrder = 12, Parent = side })
	end
"""
# The menu's switch for the wide view (TravelCam); the game's menu is ahead of this branch, so only the row goes in, after "Menu camera".
MENU = ("StarterPlayer.StarterPlayerScripts.MenuClient", MENU_AT, MENU_AT + MENU_ROW)
# The hit check of running attacks: the function `sweep` and the two before it go in as they stand in the repo.
SWEEP = ("ServerScriptService.CombatServer", "src/server/CombatServer.server.lua", "-- An attack out of a run: the attacker's own body")
# An attack from a jump: the attacker's word starts the air move, the blow counts once the server has seen the body in the air.
AIR = [('''	return f.hum.FloorMaterial == Enum.Material.Air
end
''', '''	return f.hum.FloorMaterial == Enum.Material.Air or f.root.AssemblyLinearVelocity.Y > 20 -- (a jump, before the floor is known to be gone)
end
'''),
    ('''	local t = now()
	if f.state ~= "idle" or f.blocking then
		-- an input made''', '''	local t = now()
	-- whether they are in the air is the attacker's word, their body gets here later; the blow counts only once it was seen in the air
	local inAir = f.saysAir
	f.saysAir = nil
	if inAir == nil then inAir = airborne(f) end
	if f.state ~= "idle" or f.blocking then
		-- an input made'''),
    ('''		if airborne(f) and set.Air then
			slot = "Air"''', '''		if inAir and set.Air then
			slot = "Air"'''),
    ('''		if airborne(f) and set.Air then slot = "Air" end
''', '''		if inAir and set.Air then slot = "Air" end
'''),
    ('''		canCharge = move.charge ~= nil and clip.marks.ChargeAt ~= nil,
''', '''		canCharge = move.charge ~= nil and clip.marks.ChargeAt ~= nil,
		unseen = slot == "Air" and not airborne(f) or nil,
'''),
    ('''	local frame = (t - a.t0) * FPS * a.rate
	local marks = clip.marks
''', '''	local frame = (t - a.t0) * FPS * a.rate
	local marks = clip.marks
	if a.unseen and airborne(f) then a.unseen = nil end
'''),
    ('''		else
			sweep(f, a, a.lastFrame''', '''		elseif not a.unseen then
			sweep(f, a, a.lastFrame'''),
    ('''		if action == "Heavy" then f.heavyHeld = arg == true end
''', '''		if action == "Heavy" then f.heavyHeld = arg == true end
		if type(arg2) == "boolean" then f.saysAir = arg2 end
''')]

# The three repaired kicks of the animation thread (PR 53, 1af3ade). Each stored clip is tied to its pose data, so they are an installer of their own: roblox/kicks.
BANK = "ReplicatedStorage.ClipBank."
KICKS = {"ReplicatedStorage.WeaponAnims": "src/shared/WeaponAnims.lua", "ReplicatedStorage.Movesets.Fists": "combat/movesets/Fists.lua",
    "ReplicatedStorage.Movesets.Starters": "combat/movesets/Starters.lua"} | {
    f"{BANK}{n}{g.title()}": f"combat/clipbank/{g + '/' if g else ''}{n}.lua" for n in ("Silat", "EightLimbs") for g in ("", "adept", "master")} | {
    # blows whose shown swing passed in front of the opponent now reach the body they wound (PR 53, b44b4c9)
    f"{BANK}{n}{g.title()}": f"combat/clipbank/{g + '/' if g else ''}{n}.lua" for g, names in {
        "": "Bo DaneAxe Kali Katana KnifeFighting Moonglaive Pugilism", "adept": "Katana KnifeFighting Moonglaive Pugilism Twinsun",
        "master": "Bo DaneAxe Kali Katana KnifeFighting Moonglaive Pugilism Twinsun"}.items() for n in names.split()}

# Cloaks and tabards lie over whatever skirt is worn (PR 53, 76fe2e4). ClothSim and ClothSolver need it in every kind the game has, also in those this branch lacks.
def over_any_skirt(old):
    out = [(m[0], m[1] + "true") for m in re.finditer(r'(\w+ = \{ Mesh = "[^\n]*Over = )"\w+"', old)]
    for kind in ("Tabard", "BackTabard", "FoldedTabard"):
        head = re.search(rf'\t{kind} = \{{ Mesh = [^\n]*Thin = true,', old)[0]
        out.append((head, head + " Over = true,"))
    rows = (root / "cloth/ClothData.lua").read_text(encoding="utf-8").splitlines()
    note = next(i for i, r in enumerate(rows) if "-- Over: it is worn" in r)
    row = lambda text, among: next(r for r in among if text in r)
    game = old.splitlines()
    return out + [('LadyGown = { Mesh = "LadyGown", Hold = 90,', 'LadyGown = { Mesh = "LadyGown", Hold = 90, Thick = 0.25,'), ("Over: string?", "Over: boolean?, Thick: number?"),
        (row("-- Over: ", game), "\n".join(rows[note:note + 2])), (row("	OverRadius = ", game), row("	OverGap = ", rows))]

def hunks(old, new, around=3):
    a, b = old.splitlines(True), new.splitlines(True)
    out = []
    for group in difflib.SequenceMatcher(None, a, b, autojunk=False).get_grouped_opcodes(around):
        i0, i1, j0, j1 = group[0][1], group[-1][2], group[0][3], group[-1][4]
        while old.count("".join(a[i0:i1])) > 1: # more lines until the place is certain
            i0, j0, i1, j1 = i0 - 1, j0 - 1, i1 + 1, j1 + 1
        while "".join(b[j0:j1]) in old and i1 < len(a): # something taken away: more lines, or the shorter text is found before the patch ran
            i1, j1 = i1 + 1, j1 + 1
        out.append(("".join(a[i0:i1]), "".join(b[j0:j1])))
    return out

patches = []
for path, file in FILES.items():
    old = (live / f"{path}.lua").read_text(encoding="utf-8").replace("\r\n", "\n"); new = (root / file).read_text(encoding="utf-8")
    for ours, theirs in KEEP.get(path, []):
        if ours in old: continue
        assert new.count(ours) == 1, path
        new = new.replace(ours, theirs)
    hs = hunks(old, new, 1 if path.endswith("CombatClient") else 3); got = old # (CombatClient is patched by the strikes installer too: small hunks, so either may go first)
    for x, y in hs:
        if y not in got:
            assert got.count(x) == 1, (path, x[:80])
            got = got.replace(x, y)
    assert got.rstrip("\n") == new.rstrip("\n"), f"{path}: applying the hunks does not give the wanted text"
    patches.append([path, hs]); print(path, len(hs), "hunks")
for path, (file, groups) in LINES.items():
    old = (live / f"{path}.lua").read_text(encoding="utf-8").replace("\r\n", "\n"); rows = (root / file).read_text(encoding="utf-8").splitlines(True)
    hs = over_any_skirt(old)
    for starts in groups:
        at = [next(i for i, r in enumerate(rows) if r.startswith(s)) for s in starts]
        assert at == list(range(at[0], at[0] + len(at))), path
        new = "".join(rows[i] for i in at); before = rows[at[0] - 1]
        assert not any(s in old for s in starts), path
        hs.append((before, before + new))
    assert all(old.count(a) == 1 and b not in old for a, b in hs), path
    patches.append([path, hs]); print(path, len(groups), "groups of lines,", len(hs) - len(groups), "kinds")
for path, (file, swaps) in SWAPS.items():
    old = (live / f"{path}.lua").read_text(encoding="utf-8").replace("\r\n", "\n"); new = (root / file).read_text(encoding="utf-8")
    assert all(old.count(a) == 1 and a not in new and b in new for a, b in swaps), path
    tail = lambda a: old[old.index(a) + len(a):].split(" ", 2)[:2] # the first words after it, so that the new text is told from the old
    patches.append([path, [(a + " ".join(tail(a)), b + " ".join(tail(a))) for a, b in swaps]]); print(path, len(swaps), "lines")
    patches[-1][1] += TOUCHED
    assert all(old.count(a) == 1 and b in new for a, b in TOUCHED), path
    assert not any(b in old for a, b in patches[-1][1]), path
path, file, start = SWEEP
old = (live / f"{path}.lua").read_text(encoding="utf-8").replace("\r\n", "\n"); new = (root / file).read_text(encoding="utf-8")
sweep = lambda text, a: text[text.index(a):text.index("\nend\n", text.index("local function sweep(")) + 5]
for x, y in hunks(sweep(old, "local function sweep("), sweep(new, start)):
    assert old.count(x) == 1 and y not in old, path
    old = old.replace(x, y); patches[-1][1].append((x, y))
assert sweep(old, start) == sweep(new, start), path
for x, y in AIR:
    assert old.count(x) == 1 and y not in old and new.count(y) == 1, x
    old = old.replace(x, y); patches[-1][1].append((x, y))
path, x, y = MENU
old = (live / f"{path}.lua").read_text(encoding="utf-8").replace("\r\n", "\n")
assert old.count(x) == 1 and y not in old, path
patches.append([path, [(x, y)]])
# The two rules of the sea (F2 menu, Tools) and the speed they change: the pieces marked [ElysiumDeep], as they stand in the repo, before the line that follows them there.
def marked(file):
    rows = (root / file).read_text(encoding="utf-8").splitlines(True); out, i = [], 0
    while i < len(rows):
        if "[ElysiumDeep]" not in rows[i]: i += 1; continue
        j = i + 1
        if rows[i].lstrip().startswith("--"): # a whole piece: up to the next remark that begins at the same depth
            deep = rows[i][:len(rows[i]) - len(rows[i].lstrip())]
            while not rows[j].startswith(deep + "--"): j += 1
        out.append((rows[j], "".join(rows[i:j + 1]))); i = j
    return out
for path, file in {"ServerScriptService.CombatServer": "src/server/CombatServer.server.lua", "ServerScriptService.AdminServer": "src/server/AdminServer.server.lua",
        "StarterPlayer.StarterPlayerScripts.AdminClient": "src/client/AdminClient.client.lua"}.items():
    old = (live / f"{path}.lua").read_text(encoding="utf-8").replace("\r\n", "\n"); hs = marked(file)
    assert hs and all(old.count(a) == 1 and b not in old for a, b in hs), (path, [old.count(a) for a, _ in hs])
    row = next((p for p in patches if p[0] == path), None)
    if row: row[1] += hs
    else: patches.append([path, hs])
    print(path, len(hs), "pieces for the rules of the sea")
(here / "patches.json").write_text(json.dumps(patches, indent=0), encoding="utf-8")

kicks = []
for path, file in KICKS.items():
    old = (live / f"{path}.lua").read_text(encoding="utf-8").replace("\r\n", "\n"); new = (root / file).read_text(encoding="utf-8")
    def fits(hs):
        got = old
        for x, y in hs:
            if got.count(x) != 1 or y in got: return False
            got = got.replace(x, y)
        return got == new
    hs = next(h for h in (hunks(old, new, n) for n in range(4)) if fits(h)); got = old # (as few lines around as make each place certain)
    for x, y in hs:
        assert got.count(x) == 1 and y not in got, path
        got = got.replace(x, y)
    assert got == new, path
    kicks.append([path, hs]); print(path, len(hs), "hunks")
(root / "kicks/patches.json").write_text(json.dumps(kicks, indent=0), encoding="utf-8")

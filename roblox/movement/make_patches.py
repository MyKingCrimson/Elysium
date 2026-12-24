"""python3 make_patches.py LIVE: works out how the live scripts (a folder from tools/rbxl_scripts.py) become the ones in the repo.
Writes patches.json (read by patches.py) and checks that applying it the installer's way gives exactly the wanted text."""
import difflib, json, pathlib, sys
here = pathlib.Path(__file__).resolve().parent; root = here.parent; live = pathlib.Path(sys.argv[1])
FILES = {
    "ReplicatedStorage.Locomotion": "src/shared/Locomotion.lua",
    "ReplicatedStorage.MoveBank": "src/shared/MoveBank.lua",
    "ReplicatedStorage.AnimConfig": "combat/AnimConfig.lua",
    "ReplicatedStorage.Parkour": "parkour/Parkour.lua",
    "StarterPlayer.StarterPlayerScripts.ParkourClient": "parkour/ParkourClient.client.lua",
    "StarterPlayer.StarterPlayerScripts.CombatClient": "src/client/CombatClient.client.lua",
    "ReplicatedStorage.ClothSim": "cloth/ClothSim.lua",
}
# lines the repo has ahead of the game that belong to other work: they stay out of this install, as long as the game lacks them
KEEP = {"StarterPlayer.StarterPlayerScripts.CombatClient": [(
    "	if not (char and char.Parent and info) or info.creature then return end -- [ElysiumCreatures] creatures move by KeeperClient and CreatureClient\n",
    "	if not (char and char.Parent and info) then return end\n")]}

def hunks(old, new):
    a, b = old.splitlines(True), new.splitlines(True)
    out = []
    for group in difflib.SequenceMatcher(None, a, b, autojunk=False).get_grouped_opcodes(3):
        i0, i1, j0, j1 = group[0][1], group[-1][2], group[0][3], group[-1][4]
        while old.count("".join(a[i0:i1])) > 1: # more lines until the place is certain
            i0, j0, i1, j1 = i0 - 1, j0 - 1, i1 + 1, j1 + 1
        out.append(("".join(a[i0:i1]), "".join(b[j0:j1])))
    return out

patches = []
for path, file in FILES.items():
    old = (live / f"{path}.lua").read_text(encoding="utf-8").replace("\r\n", "\n"); new = (root / file).read_text(encoding="utf-8")
    for ours, theirs in KEEP.get(path, []):
        if ours in old: continue
        assert new.count(ours) == 1, path
        new = new.replace(ours, theirs)
    hs = hunks(old, new); got = old
    for x, y in hs:
        if y not in got:
            assert got.count(x) == 1, (path, x[:80])
            got = got.replace(x, y)
    assert got.rstrip("\n") == new.rstrip("\n"), f"{path}: applying the hunks does not give the wanted text"
    patches.append([path, hs]); print(path, len(hs), "hunks")
(here / "patches.json").write_text(json.dumps(patches, indent=0), encoding="utf-8")

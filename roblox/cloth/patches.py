"""The cloth that stays with a rolling body: hunks for the three live cloth modules, so other work on them is kept.
Installer: python3 roblox/loot/build_install.py --set cloth
The hunks are the difference between BASE (what is live since Dec 16) and the files here."""
import difflib, pathlib, subprocess
NAME = 'ClothRoll'
OUT = 'install_cloth_roll.lua'
BASE = 'a7dccd3'
NEW = []
_here = pathlib.Path(__file__).resolve().parent


def _hunks(name):
    old = subprocess.run(['git', 'show', f'{BASE}:roblox/cloth/{name}.lua'], cwd=_here, capture_output=True, text=True, check=True).stdout
    a, b = old.splitlines(True), (_here / f'{name}.lua').read_text().splitlines(True)
    ops = [o[1:] for o in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes() if o[0] != 'equal']
    out = []
    for i1, i2, j1, j2 in ops:
        # take in lines above until the old text stands in the file once and the new text not at all (the installer skips what it finds)
        while i1 > 0 and (i1 == i2 or old.count(''.join(a[i1:i2])) != 1 or ''.join(b[j1:j2]) in old):
            i1, j1 = i1 - 1, j1 - 1
            if out and i1 < out[-1][1]:  # ran into the hunk before: one hunk
                i1, j1 = out[-1][0], out[-1][2]
                out.pop()
        out.append((i1, i2, j1, j2))
    return [(''.join(a[i1:i2]), ''.join(b[j1:j2])) for i1, i2, j1, j2 in out]


PATCHES = [(f'ReplicatedStorage.{n}', _hunks(n)) for n in ('ClothData', 'ClothSolver', 'ClothSim')]

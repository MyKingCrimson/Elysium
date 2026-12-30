"""Packs every armour FBX again from the manifests of the last round, a few at a time.

Purpose: one command after a change to plate.py or to a model file; which pieces go in which pack stays as it was.
Dependencies: models/items/pack.py and the *.manifest.json files it wrote.
Usage: python roblox/tools/repack_armour.py <dir with manifests> <out dir> [jobs] [pack ...]
"""
from __future__ import annotations

import json
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ITEMS = Path(__file__).resolve().parents[1] / "models" / "items"
RAISED = ("Copper", "Iron", "ColdIron", "CrimsonSteel", "Adamantine", "Silver", "Gold", "Platinum", "Obsidian")
PLAIN = ("armour_smith", "armour_irons", "armour_cast", "armour_noble")  # their nine males are packed from armour_raised
OWN = {"Mithral": "armour_mithral", **dict.fromkeys(RAISED, "armour_raised")}  # the module that holds a metal's great suit now


def specs(manifest: dict, metal: str) -> list[str]:
    out = []
    for module, models in manifest.items():
        names = list(models)  # a "...L" in here is a left piece with its own shape; mirrored twins are never listed
        if module in PLAIN and metal in OWN:
            out.append(f"{OWN[metal]}:" + ",".join(names))
        else:
            out.append(f"{module}:{','.join(names)}")
    return out


def pack(source: Path, out: Path) -> str:
    name = source.name.removesuffix(".manifest.json")
    log = out / f"{name}.log"
    args = [sys.executable, str(ITEMS / "pack.py"), str(out / f"{name}.fbx"), str(out / "work" / name), *specs(json.loads(source.read_text()), name.removeprefix("pack_armour_"))]
    with log.open("w") as f:
        code = subprocess.run(args, cwd=ITEMS, stdout=f, stderr=subprocess.STDOUT).returncode
    if code != 0:
        return f"{name}: FAILED, see {log}"
    pieces = lambda path: {n for models in json.loads(path.read_text()).values() for n in models}
    lost = sorted(pieces(source) - pieces(out / source.name))
    return f"{name}: {'MISSING ' + ', '.join(lost) if lost else 'ok'}"


if __name__ == "__main__":
    wanted = sys.argv[4:]
    found = [p for p in sorted(Path(sys.argv[1]).glob("*.manifest.json")) if not wanted or p.name.removesuffix(".manifest.json").removeprefix("pack_armour_") in wanted]
    target = Path(sys.argv[2])
    target.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(int(sys.argv[3]) if len(sys.argv) > 3 else 3) as pool:
        for line in pool.map(lambda p: pack(p, target), found):
            print(line, flush=True)

"""Bundles the creator for the Luau CLI: the options alone, and the whole screen over Roblox stand-ins.

Usage: python3 roblox/creator/offline-tests/bundle.py <out.luau>  then:  luau <out.luau>  and  luau <out.luau>.screen.luau
"""
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "hair" / "offline-tests"))
OUT = sys.argv[1]
sys.argv[1] = OUT + ".hair"
import bundle as hair  # noqa: E402  the hair bundle's stand-ins and modules (its own output is dropped)

pathlib.Path(OUT + ".hair").unlink()
text = "\n".join(line[len("export "):] if line.startswith("export type ") else line for line in (HERE.parent / "CreatorOptions.lua").read_text().splitlines())
parts = hair.parts[:-1] + ["typeof = type", f'MODS["CreatorOptions"] = function()\n{text}\nend', (HERE / "options_test.luau").read_text()]
pathlib.Path(OUT).write_text("\n".join(parts))

ROOT = HERE.parents[1]
FILES = {n: f"src/shared/{n}.lua" for n in ("ElysiumTheme", "ElysiumUI", "QualityConfig", "QualityService", "BodyData", "EquipmentData", "ArmorVisuals", "RaceData", "CharacterPreview")}
FILES |= {n: hair.FILES[n] for n in hair.FILES if n in ("RaceTorsoData", "HairShapes", "HairData", "HairCaps", "HairVisuals", "HairSway", "FaceItemShapes", "FaceItems", "FaceItemVisuals", "RaceLookData", "RaceAssetIds", "RaceBodies")}
FILES |= {n: f"creator/{n}.lua" for n in ("CreatorOptions", "CreatorStage", "CharacterCreator")}
screen = [(HERE / "roblox_stub.luau").read_text()]
for name, rel in FILES.items():
    text = "\n".join(line[len("export "):] if line.startswith("export type ") else line for line in hair.source(rel).read_text().splitlines())
    screen.append(f'MODS["{name}"] = function()\n{text}\nend')
screen.append((HERE / "screen_test.luau").read_text())
pathlib.Path(OUT + ".screen.luau").write_text("\n".join(screen))

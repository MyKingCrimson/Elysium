"""Bundles the face item modules with RaceBodies, ArmorVisuals and the equipment panel over Roblox stand-ins, for the Luau CLI.

Usage: python3 roblox/face/offline-tests/bundle.py <out.luau>  then:  luau <out.luau>
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SHARED = ("ElysiumTheme", "ElysiumUI", "QualityConfig", "QualityService", "BodyData", "EquipmentData", "ArmorVisuals", "RaceLookData", "RaceAssetIds", "RaceBodies")
FILES = {n: f"src/shared/{n}.lua" for n in SHARED}
FILES |= {n: f"hair/{n}.lua" for n in ("HairShapes", "HairData", "HairCaps", "HairVisuals")}
FILES |= {n: f"face/{n}.lua" for n in ("FaceItemShapes", "FaceItems", "FaceItemVisuals", "FaceItemPanel")}
FILES |= {"NpcWorld": "lore/NpcWorld.lua", "LoreConfig": "lore/LoreConfig.lua"}
parts = [(ROOT / "creator/offline-tests/roblox_stub.luau").read_text()]
for name, rel in FILES.items():
    text = "\n".join(line[len("export "):] if line.startswith("export type ") else line for line in (ROOT / rel).read_text().splitlines())
    parts.append(f'MODS["{name}"] = function()\n{text}\nend')
parts.append((pathlib.Path(__file__).parent / "face_test.luau").read_text())
pathlib.Path(sys.argv[1]).write_text("\n".join(parts))

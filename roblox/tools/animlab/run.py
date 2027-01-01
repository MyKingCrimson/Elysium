#!/usr/bin/env python3
"""Runs the game's own animation modules offline and writes what each frame looks like.

  python3 run.py LUAU SRC_ROOT SCRIPT.luau [args...]   > out

SRC_ROOT is a `roblox` folder (a git worktree of an older commit gives the "before").
"""
import json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent
warm = None
if "--warm" in sys.argv: i = sys.argv.index("--warm"); warm = json.load(open(sys.argv[i + 1]))["x"]; del sys.argv[i:i + 2]  # fights.luau: go on from the arms of an earlier record
luau, root, script = sys.argv[1], pathlib.Path(sys.argv[2]).resolve(), sys.argv[3]
sys.dont_write_bytecode = True
mods = {n: f"combat/{n}.lua" for n in ("AnimConfig", "Kinematics", "Clips", "Tech", "SheetPoses", "Movesets", "Reactions", "WeaponModels", "OrientationAudit")}
mods |= {n: f"src/shared/{n}.lua" for n in ("WeaponAnims", "WeaponData", "Locomotion", "HitReactions", "CharacterLayers", "FightingStyles")}
if (root / "src/shared/Footwork.lua").exists(): mods["Footwork"] = "src/shared/Footwork.lua"
if (root / "src/shared/DeckLegs.lua").exists(): mods["DeckLegs"] = "src/shared/DeckLegs.lua"
if (root / "src/shared/WaterEdge.lua").exists(): mods["WaterEdge"] = "src/shared/WaterEdge.lua"
if (root / "src/shared/DeckStand.lua").exists(): mods["DeckStand"] = "src/shared/DeckStand.lua"
for n in ("RigClimb", "BoardLeap"):
    if (root / f"src/shared/{n}.lua").exists(): mods[n] = f"src/shared/{n}.lua"
if (root / "parkour/TravelCam.lua").exists(): mods["TravelCam"] = "parkour/TravelCam.lua"
if (root / "combat/HitboxData.lua").exists(): mods |= {n: f"combat/{n}.lua" for n in ("HitboxData", "Hitbox") if (root / f"combat/{n}.lua").exists()}
if (root / "combat/LowStances.lua").exists(): mods["LowStances"] = "combat/LowStances.lua"
if (root / "combat/Motion.lua").exists(): mods["Motion"] = "combat/Motion.lua"
if (root / "stable/RidingAnim.lua").exists(): mods |= {n: f"stable/{n}.lua" for n in ("RidingAnim", "RideStyles", "HorseGait", "HorseData")}
if (root / "combat/StancePoses.lua").exists() and pathlib.Path(script).name != "stances.luau": mods["StancePoses"] = "combat/StancePoses.lua"
if (root / "src/shared/MoveBank.lua").exists(): mods["MoveBank"] = "src/shared/MoveBank.lua"
bank = root / "combat/clipbank"
if bank.exists():
    mods["ClipBank"] = None
    mods |= {f"ClipBank.{p.stem}": f"combat/clipbank/{p.name}" for p in bank.glob("*.lua")}
    mods |= {f"ClipBank.{p.stem}{g.title()}": f"combat/clipbank/{g}/{p.name}" for g in ("adept", "master") for p in bank.glob(g + "/*.lua")}
styles = root / "combat/weaponstyles"
if styles.exists():
    mods["WeaponStyles"] = None
    mods |= {f"WeaponStyles.{p.stem}": f"combat/weaponstyles/{p.name}" for p in styles.glob("*.lua")}
kids = sorted(p.stem for p in (root / "combat/movesets").glob("*.lua"))
mods |= {n: f"combat/movesets/{n}.lua" for n in kids}
s = (here / "shim.luau").read_text()
for n, p in mods.items():
    if p is None: s += f'\nMODS["{n}"] = function() return true end\n'; continue
    s += f'\nMODS["{n}"] = function(script)\n{(root / p).read_text(encoding="utf-8-sig")}\nend\n'
s += "\nCHILDREN.Movesets = {" + ",".join(f'"{k}"' for k in kids) + "}\n"
s += "\nARGS = {" + ",".join(repr(a) for a in sys.argv[4:]) + "}\n"
if warm: s += "\nWARM = {" + ",".join("{" + ",".join(map(str, x)) + "}" for x in warm) + "}\n"
p = pathlib.Path(script)
if p.name in ("audit.luau", "animate.luau"): s += (here / "score.luau").read_text()
s += (here / "body.luau").read_text() if (here / "body.luau").exists() else ""
if p.name in ("animate.luau", "stances.luau"): s += "\n" + (here / "unclip.luau").read_text() + "\n" + (here / "master.luau").read_text() + "\n" + (here / "techniques.luau").read_text()
if p.name == "fights.luau": s += "\n" + (here / "choreo.luau").read_text()
if p.name == "moves_author.luau": s += "\n" + (here / "moveplan.luau").read_text()
s += "\n" + (p if p.exists() else here / script).read_text()
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f: f.write(s)
sys.exit(subprocess.call([luau, "-O2", "--codegen", f.name]))

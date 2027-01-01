"""Turns solved work (town-people/source/tim_game.py, as_game.py, hand_game.py, wood_game.py, flower_game.py, brew_game.py, ax_game.py and lu_game.py -> json) into roblox/lore/shared/LifeCraft.lua and, for the other
files, LifeCraftTwo.lua, LifeCraftThree.lua and LifeCraftFour.lua, which LifeCraft reads in: Roblox refuses a script of 200,000 characters or more.

python3 roblox/tools/build_life_craft.py <tim_game.json> <as_game.json> <hand_game.json> <wood_game.json> <flower_game.json> <brew_game.json> <ax_game.json> <lu_game.json>
Keys that lie on the straight line between their neighbours are left out: what is lost stays under TOL.
"""
import json
import pathlib
import sys

TOL = {"pose": 2.0, "arm": 14.0, "go": 0.03, "hand": 0.03, "tool": 0.03, "more": 0.6}  # degrees, degrees (LifeHands closes the arm by itself), studs, studs, studs or shares, degrees
JOINTS = (("W", 3), ("N", 3), ("RS", 2), ("RE", 1), ("LS", 2), ("LE", 1), ("RH", 3), ("RK", 1), ("RA", 1), ("LH", 3), ("LK", 1), ("LA", 1))
NAMES = {"PropCrossSaw": "cross_saw", "PropBarkIron": "bark_iron", "PropHookPole": "hook_pole", "PropRaftPole": "raft_pole",
         "PropMarkHammer": "mark_hammer", "PropCampLadle": "camp_ladle", "PropCampBowl": "camp_bowl",
         "PropScaleGrip": "scale_grip", "PropScaleBeam": "scale_beam", "PropScalePanW": "scale_pan_w", "PropScalePanO": "scale_pan_o", "PropScaleWeight": "scale_weight",
         "PropShoulderPlate": "shoulder_plate", "PropMeasureRibbon": "measure_ribbon", "PropTicketBoard": "ticket_board", "PropLiftTicket": "lift_ticket",
         "PropScrubBrush": "scrub_brush", "PropSudsPail": "suds_pail", "PropHandBell": "hand_bell", "PropClothRod": "cloth_rod", "PropClothPiece": "cloth_piece",
         "PropHammer": "hammer", "PropIron": "iron", "PropMallet": "mallet", "PropBroom": "broom", "PropRake": "rake", "PropCoin": "coin", "PropTrowel": "trowel",
         "PropClothRoll": "cloth_bolt", "PropRingStaff": "ring_staff", "PropSquareGlass": "square_glass", "PropGlassPost": "glass_post",
         "PropWoodStick": "wood_stick", "PropWoodRagsA": "wood_rags_a", "PropWoodRagsB": "wood_rags_b", "PropCrook": "crook", "PropSheaf": "sheaf", "PropBillets": "billets", "PropTurf": "turf", "PropCoalRake": "coal_rake", "PropSmokePot": "smoke_pot",
         "PropFlowerBasket": "flower_basket", "PropEmptyBasket": "empty_basket", "PropPosy": "posy", "PropSpearRibbon": "spear_ribbon",
         "PropDrawknife": "drawknife", "PropTarPaddle": "tar_paddle", "PropSeedling": "seedling",
         "PropLongChisel": "long_chisel", "PropStoneMallet": "stone_mallet", "PropLongBrush": "long_brush", "PropPaintCup": "paint_cup", "PropLimeHoe": "lime_hoe", "PropAshHook": "ash_hook",
         "PropWheel": "cart_wheel", "PropBellRope": "bell_rope", "PropMortar": "mortar", "PropPestle": "pestle",
         "BoxPaddleShaft": "paddle_shaft", "BoxPaddleBlade": "paddle_blade", "BoxShovelShaft": "shovel_shaft", "BoxShovelBlade": "shovel_blade", "BoxGrain": "grain"}
LAST = ("PropSquareGlass", "PropGlassPost")  # these stay standing when nobody is there (LifeWork stay): behind what is in the hands
MORE = {"peel": "turn", "roll": "roll"}  # what else runs on the act's clock: degrees the trunk has turned
BACK = {"roll": 4.5}  # studs from the solver's zero (the trunk) back to where they stand
SAW = (4.25, 3.0)  # half the way between the two sawyers, height of the blade

parts = [json.loads(pathlib.Path(path).read_text()) for path in sys.argv[1:5]]
parts[3] |= json.loads(pathlib.Path(sys.argv[5]).read_text())  # she belongs to the woods too
parts[2] |= json.loads(pathlib.Path(sys.argv[6]).read_text())  # the brewers' vat and grain
parts[2] |= json.loads(pathlib.Path(sys.argv[7]).read_text())  # Axholm's yard and garden
parts[2] |= json.loads(pathlib.Path(sys.argv[8]).read_text())  # Lumengard's masons, wheel, names and bell


def flat(act: str, key: dict, tools: list[str]) -> list[tuple[str, float]]:
    back = BACK.get(act, 0)
    arms = {j for side in key["hand"] for j in (f"{side}S", f"{side}E")}
    row = [("arm" if joint in arms else "pose", v) for joint, n in JOINTS for v in key["pose"][joint][:n]]
    row += [("go", key["go"][0]), ("go", key["go"][1] - back)]
    for side in "RL":
        x, y, z = key["hand"].get(side, (0, 0, back))
        row += [("hand", x), ("hand", y), ("hand", z - back)]
    for name in tools:
        t = [0, SAW[1], -SAW[0] - key["s"], 0, 0, -1, 0, 1, 0] if name == "PropCrossSaw" else key["tool"][name]
        row += [("tool", v - (back if i == 2 else 0)) for i, v in enumerate(t[:9])]  # its middle, its x and its y; z follows
    if act in MORE:
        row.append(("more", key[MORE[act]]))
    return row


def thin(times: list[float], rows: list[list[tuple[str, float]]]) -> list[int]:
    keep, a = [0], 0
    while a < len(rows) - 1:
        b = a + 1
        while b + 1 < len(rows) and all(
                abs(p + (q - p) * (times[i] - times[a]) / (times[b + 1] - times[a]) - v) <= TOL[kind]
                for i in range(a + 1, b + 1)
                for (kind, v), (_, p), (_, q) in zip(rows[i], rows[a], rows[b + 1])):
            b += 1
        keep.append(b)
        a = b
    return keep


num = lambda v, kind: f"{round(v, 1 if kind in ('pose', 'arm', 'more') else 2) + 0:g}"
HEAD = """--!strict
-- Purpose: work with tools as it was solved ({what}): where the body, the hands and the tool are at every moment. Made by
--   tools/build_life_craft.py: never edit by hand. In four modules, because Roblox refuses a script of 200,000 characters or more.
-- Dependencies: {needs}. LifeActs unfolds it into keys. Studs and degrees, x right, y up from the ground, z back, from the spot they stand on.
-- Public API: {name}[act] = {{ every, tools, free = hands that hold nothing (R, L)?, keys = {{ {{ at, W 3, N 3, RS 2, RE, LS 2, LE, RH 3, RK, RA, LH 3, LK, LA,
--   go x z, right hand 3, left hand 3, per tool: middle 3, its x 3, its y 3, trunk turned? }} }} }}.
"""
FILES = (("LifeCraft", "the timber river; Astorre's square comes from LifeCraftTwo, everyday tools from LifeCraftThree, woods and fields from LifeCraftFour", "LifeCraftTwo, LifeCraftThree, LifeCraftFour (pure data, as this is)"),
         ("LifeCraftTwo", "Astorre's square", "none (pure data); read it through LifeCraft"),
         ("LifeCraftThree", "hammer, mallet, broom, rake, coin and trowel, in every town; the brewers' vat and grain; Axholm's yard and garden; Lumengard", "none (pure data); read it through LifeCraft"),
         ("LifeCraftFour", "the people of the woods and fields", "none (pure data); read it through LifeCraft"))
LIMIT = 190_000


def rows_of(data: dict) -> list[str]:
    out = []
    for act, a in data.items():
        tools = ["PropCrossSaw"] if act == "saw_a" else sorted(a["keys"][0].get("tool", {}), key=lambda t: (t in LAST, t))
        rows = [flat(act, k, tools) for k in a["keys"]]
        times = [k["t"] for k in a["keys"]]
        kept = thin(times, rows)
        held = a["keys"][0]["hand"]
        free = [s for s in "RL" if s not in held]
        names = ", ".join(f'"{NAMES[t.rstrip("0123456789")]}"' for t in tools)
        out.append(f"\t{act} = {{ every = {round(a['every'], 2):g}, tools = {{ {names} }}," + (f' free = "{free[0]}",' if free else "") + " keys = {")
        out += ["\t\t{ " + ", ".join([f"{times[i]:g}"] + [num(v, kind) for kind, v in rows[i]]) + " }," for i in kept]
        out.append("\t} },")
        print(act, len(rows), "->", len(kept))
    return out


for (name, what, needs), data in zip(FILES, parts, strict=True):
    first = name == "LifeCraft"
    end = "}\nfor _, name in ipairs({ \"LifeCraftTwo\", \"LifeCraftThree\", \"LifeCraftFour\" }) do\n\tfor act, work in pairs((require :: any)(script.Parent:WaitForChild(name))) do\n\t\tcraft[act] = work\n\tend\nend\nreturn craft\n" if first else "}\n"
    text = HEAD.format(name=name, what=what, needs=needs) + ("local craft: { [string]: any } = {\n" if first else "return {\n") + "\n".join(rows_of(data)) + "\n" + end
    assert len(text) < LIMIT, f"{name}: {len(text)} characters, Roblox would refuse it"
    (pathlib.Path(__file__).resolve().parents[1] / "lore" / "shared" / f"{name}.lua").write_text(text)
    print(name, len(text), "characters")

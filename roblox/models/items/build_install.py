"""Builds roblox/install/install_weapons_and_camp.lua: the twelve carved weapons and the camp set, from their measures and the live scripts.

Dependencies: the json files one_file.py writes, a folder of the place's scripts (place_scripts.py). Places are short and exact, so the
installer says by itself when another one has moved them.
Usage: python3 build_install.py <scripts folder> <twelve-weapons.json> <camp-set.json> <out.lua>
"""
import json
import re
import sys
from pathlib import Path

scripts, weapons, camp, out = Path(sys.argv[1]), json.load(open(sys.argv[2])), json.load(open(sys.argv[3])), Path(sys.argv[4])
SWORDS = ["Rapier", "Sabre", "Longsword", "Katana", "Greatsword"]
patches: dict[str, list[tuple[str, str]]] = {}


def text(path):
    return (scripts / f"{path}.lua").read_text(encoding="utf-8", errors="surrogateescape").replace("\r\n", "\n")


def swap(path, old, new):
    assert text(path).count(old) == 1, (path, text(path).count(old), old[:120])
    assert text(path).count(new) == 0 or new in old, ("already there", path, new[:80])
    patches.setdefault(path, []).append((old, new))


def after(path, old, more):
    swap(path, old, old + more)


# --- recipes -------------------------------------------------------------------------------------------------------------------------
def forged(key, name, metal, bars, comps, lvl, hits, damage, weight, weapon=None, note=None):
    comps = ", ".join(f"{k} = {v}" for k, v in comps.items())
    own = ", own = true" if note else ""
    note = f', note = "{note}"' if note else ""
    return (f'\t\t{key} = {{ name = "{name}", station = "Anvil", bars = {bars}, comps = {{ {comps} }}, lvl = {lvl}, hits = {hits}, kind = "weapon", weapon = "{weapon or key}",\n'
            f'\t\t\tmetals = {{ "{metal}" }}, base = {{ Damage = {damage}, Weight = {weight} }}{own}{note} }},\n')


GRIP, TWO = {"WoodenHandle": 1, "LeatherStrap": 1}, {"WoodenHandle": 1, "LeatherStrap": 2}
HAFT = {"WoodenShaft": 1, "LeatherStrap": 1}
TYPES = "".join([
    "\t\t-- The carved weapons: each exists in the one metal it is modelled in. own: its name stands without a metal. (All numbers proposed.)\n",
    forged("Rapier", "Rapier", "Steel", 1, GRIP, 6, 8, 11, 3),
    forged("Sabre", "Cavalry Sabre", "Steel", 2, GRIP, 5, 7, 13, 4),
    forged("Longsword", "Longsword", "Steel", 3, GRIP, 6, 8, 16, 6),
    forged("Katana", "Katana", "Steel", 2, {"WoodenHandle": 1, "ClothWrap": 2}, 8, 10, 14, 4),
    forged("Greatsword", "Greatsword", "Steel", 4, TWO, 8, 9, 20, 11),
    forged("Waraxe", "Battleaxe", "Steel", 3, HAFT, 7, 8, 20, 12, "Battleaxe"),
    forged("Ribcleaver", "Ribcleaver", "Iron", 4, TWO, 20, 9, 22, 12, None, "A spine of old bone, held together by iron straps and patience."),
    forged("Bellbreaker", "Bellbreaker", "Iron", 5, {"WoodenShaft": 1, "LeatherStrap": 2}, 22, 9, 24, 15, None, "It still rings when it lands."),
    forged("GraveScythe", "Grave Scythe", "Iron", 3, HAFT, 24, 9, 18, 9, None, "A mower's blade, set for other work."),
    forged("Gatekey", "Gatekey", "Steel", 3, HAFT, 18, 9, 15, 8, None, "A warden's spear. The bit has worn to fit one lock."),
    forged("Drakespine", "Drakespine", "Steel", 3, TWO, 20, 10, 19, 7, None, "Graded scales run down to the point."),
    forged("Doubletide", "Doubletide", "Steel", 4, {"WoodenHandle": 1, "ClothWrap": 2}, 22, 11, 16, 7, None, "Two blades, one wave, each end breaking the other way."),
])
CC = "ReplicatedStorage.Craft.CraftConfig"
swap(CC, 'Battleaxe = { name = "Battleaxe", station = "Anvil"', 'Battleaxe = { name = "Dane Axe", station = "Anvil"')
line = re.search(r'\t\tArrowheads = \{ name = "Arrowheads", station = "Anvil".*\n', text(CC)).group(0)
swap(CC, line, TYPES + line)
CD = "ReplicatedStorage.Craft.CraftData"
swap(CD, 'local name = gradeName .. M.name .. " " .. T.name ..', 'local name = gradeName .. (if T.own then "" else M.name .. " ") .. T.name ..')
ALL = SWORDS + ["Waraxe", "Bellbreaker", "Ribcleaver", "Drakespine", "GraveScythe", "Doubletide", "Gatekey"]
after("ReplicatedStorage.Craft.Recipes", 'Spear = "Weapons", Battleaxe = "Weapons",\n', "\t" + " ".join(f'{t} = "Weapons",' for t in ALL) + "\n")
FC = "StarterPlayer.StarterPlayerScripts.ForgeClient"
swap(FC, '{ "Dagger", "Sword", "Mace", "Spear", "Battleaxe" } }',
     '{ "Dagger", "Sword", "Mace", "Spear", "Battleaxe", ' + ", ".join(f'"{t}"' for t in SWORDS + ["Waraxe"]) + ' } },\n\t\t{ "Masterworks", { '
     + ", ".join(f'"{t}"' for t in ("Gatekey", "Ribcleaver", "Drakespine", "Bellbreaker", "Doubletide", "GraveScythe")) + " } }")
swap(FC, '(C.Materials[matId].name .. " " .. T.name ..', '((if T.own then "" else C.Materials[matId].name .. " ") .. T.name ..')
swap(FC, '(C.Materials[e.matId].name .. " " .. e.T.name)', '((if e.T.own then "" else C.Materials[e.matId].name .. " ") .. e.T.name)')

# --- pictures and models -------------------------------------------------------------------------------------------------------------
IM = "ReplicatedStorage.ItemModels"
after(IM, 'Spear = "Spear", Battleaxe = "Greataxe", Arrowheads = "Arrowheads", Helm = "PaladinHelm", Cuirass = "PaladinTorso",\n',
      "\t\t" + " ".join(f'{t} = "{"Battleaxe" if t == "Waraxe" else t}",' for t in ALL) + "\n")
DATA = "ReplicatedStorage.ItemModelData"
for s in SWORDS:
    swap(DATA, re.search(rf"\t{s} = \{{.*\n", text(DATA)).group(0), f'\t{s} = {{ meshes = {{ "{s}" }}, triangles = {weapons[s]["triangles"]} }},\n')
first = re.search(r"\tBar = \{.*\n", text(DATA)).group(0)
after(DATA, first, "".join(f'\t{k} = {{ meshes = {{ "{k}" }}, triangles = {v["triangles"]} }},\n' for k, v in weapons.items() if k not in SWORDS))

# --- fighting ------------------------------------------------------------------------------------------------------------------------
WD = "ReplicatedStorage.WeaponData"
swap(WD, 'Class = "greataxe", Carry = "greatsword", Moveset = "Berserker", Model = "Greataxe",', 'Class = "greataxe", Carry = "greatsword", Moveset = "Berserker", Model = "Battleaxe",')
swap(WD, '"Twinsun", "Moonglaive" },', '"Twinsun", "Moonglaive", "Bellbreaker", "Ribcleaver", "Drakespine", "GraveScythe", "Doubletide", "Gatekey" },')


def weapon(key, name, cls, carry, moves, left, reach, butt, start, mode, walk, parry, dmg, poise, hd, hp, cost, fin, stun, tag):
    start = f" StrikeFrom = {start}," if start else ""
    return (f'\t{key} = {{ Name = "{name}", Class = "{cls}", Carry = "{carry}", Moveset = "{moves}", Model = "{key}",\n'
            f"\t\tTwoHanded = true, LeftHand = {{ {left[0]}, {left[1]} }},\n"
            f'\t\tReach = {reach}, Butt = {butt},{start} EdgeMode = "{mode}", Edge = X, GripRoll = 90, WalkSpeed = {walk}, ParryBonus = {parry},\n'
            f"\t\tDamage = {dmg}, Poise = {poise}, HeavyDamage = {hd}, HeavyPoise = {hp}, HeavyCost = {cost}, FinisherPoise = {fin}, Stun = {stun}, Tag = {{ {tag} }} }},\n")


NEW = "".join([
    "\t-- The dark ones. They fight with the blows of the nearest weapon (Moveset; HitboxData gives them its rhythm) until they have their own. (Numbers: those of that weapon.)\n",
    weapon("Bellbreaker", "Bellbreaker", "greathammer", "greatsword", "Berserker", (-1.4, -0.6), 5.6, 1.8, 0.55, "blunt", 12, -2, 14, 28, 30, 70, 20, 38, 0.75, "STR = 100"),
    weapon("Ribcleaver", "Ribcleaver", "greatsword", "greatsword", "Greatsword", (-1.15, -0.45), 5.6, 1.35, 0, "single", 12.5, -2, 14, 26, 30, 68, 20, 36, 0.75, "STR = 100"),
    weapon("Drakespine", "Drakespine", "greatsword", "greatsword", "Longsword", (-1.2, -0.5), 5, 1.65, 0, "single", 15, 0, 10, 15, 22, 48, 17, 24, 0.65, "STR = 50, DEX = 50"),
    weapon("GraveScythe", "Grave Scythe", "spear", "spear", "Moonglaive", (0.7, 1.7), 4.9, 2.55, 0.6, "single", 15, 0, 11, 16, 24, 50, 18, 26, 0.65, "STR = 40, DEX = 60"),
    weapon("Doubletide", "Doubletide", "staff", "staff", "Bo", (0.5, 0.8), 4.4, 4.4, 0.3, "double", 16, 1, 8, 11, 18, 36, 15, 20, 0.65, "DEX = 100"),
    weapon("Gatekey", "Gatekey", "spear", "spear", "Qiang", (0.6, 2.6), 5.8, 3.2, 0.3, "point", 16, 0, 8, 10, 18, 35, 15, 20, 0.65, "DEX = 100"),
])
bare = "\t-- Bare hands. Only characters proficient in the fist style can holster\n"
swap(WD, bare, NEW + "\n" + bare)

HB = "ReplicatedStorage.HitboxData"
LIKE = {"Bellbreaker": ("Battleaxe", 0.45), "Ribcleaver": ("Greatsword", 0.3), "Drakespine": ("Longsword", 0.15), "GraveScythe": ("Moonglaive", 0.35),
        "Doubletide": ("Bo", 0.2), "Gatekey": ("Qiang", 0.2)}
after(HB, "local HEADS: { [string]: number } = { Mace = 0.35, Fists = 0 }\n",
      "-- Weapons that still fight with another one's blows: its chain and its contact frames, their own width.\n"
      "local LIKE: { [string]: { as: string, radius: number } } = {\n"
      + "".join(f'\t{k} = {{ as = "{a}", radius = {r} }},\n' for k, (a, r) in LIKE.items()) +
      "}\nfor id, like in LIKE do\n\tlocal own = HitboxData.Weapons[like.as]\n\tHEADS[id] = like.radius\n\tHitboxData.Strings[id] = HitboxData.Strings[like.as]\n"
      "\tif own then HitboxData.Weapons[id] = { radius = like.radius, light = own.light, heavy = own.heavy, crit = own.crit } end\nend\n")
swap("ReplicatedStorage.Kinematics", "K.GUARD = { Sword = 0.27, Sabre = 0.24, Rapier = 0.14,", "K.GUARD = { Sword = 0.27, Sabre = 0.5, Rapier = 0.5,")
# a class of its own for the bell: it bruises and knocks grass over, where a greataxe cuts
swap("ReplicatedStorage.LimbData", 'mace = "blunt", staff', 'mace = "blunt", greathammer = "blunt", staff')
swap("ReplicatedStorage.GrassReactions", "greataxe = 1.3, spear", "greataxe = 1.3, greathammer = 1.3, spear")
swap("ReplicatedStorage.AnimConfig", "greataxe = { 0.9, 1.4 }, staff", "greataxe = { 0.9, 1.4 }, greathammer = { 0.9, 1.5 }, staff")
SK = "ReplicatedStorage.Skills.SkillConfig"
after(SK, 'Greatsword = "Heavy", Greataxe = "Heavy", Battleaxe = "Heavy", Twinsun = "Heavy",\n',
      '\t\tBellbreaker = "Heavy", Ribcleaver = "Heavy", Drakespine = "Medium", GraveScythe = "Medium", Doubletide = "Medium", Gatekey = "Medium", -- (proposed)\n')
after(SK, "Twinsun = { STR = 70, MAG = 30 }, Moonglaive = { DEX = 60, MAG = 40 }, -- iconic placeholders (proposed)\n",
      "\t\tBellbreaker = { STR = 100 }, Ribcleaver = { STR = 100 }, Drakespine = { STR = 50, DEX = 50 }, GraveScythe = { STR = 40, DEX = 60 },\n"
      "\t\tDoubletide = { DEX = 100 }, Gatekey = { DEX = 100 }, -- (proposed)\n")


# --- writing ------------------------------------------------------------------------------------------------------------------------
def quote(s):
    n = 1
    while "]" + "=" * n + "]" in s:
        n += 1
    return f"[{'=' * n}[\n{s}]{'=' * n}]"


def measures(d):
    return "".join(f"\t{k} = {{ at = Vector3.new({', '.join(f'{x:.4f}' for x in v['at'])}), size = Vector3.new({', '.join(f'{x:.4f}' for x in v['size'])}) }},\n" for k, v in d.items())


lua = ["local PATCHES = {}\n"]
for path, hunks in patches.items():
    lua.append(f'table.insert(PATCHES, {{ path = "{path}", hunks = {{\n' + "".join(f"{{ {quote(a)}, {quote(b)} }},\n" for a, b in hunks) + "} })\n")
lua.append("-- where the middle of each piece lies from its own origin, and its size, in studs\n")
lua.append("local WEAPONS = {\n" + measures(weapons) + "}\nlocal CAMP = {\n" + measures(camp) + "}\n")
template = (Path(__file__).parent / "install_template.lua").read_text()
head, body = template.split("--@DATA\n")
out.write_text(head + "".join(lua) + body, encoding="utf-8")
print(out, out.stat().st_size, {p.split(".")[-1]: len(h) for p, h in patches.items()})

"""Writes the EquipmentData entries for the hunting and lore armour sets, and the sets' cloth.

Purpose: one source for the new sets' item data (names, slots, stats, looks),
generated so the entries stay consistent. Outputs:
- roblox/install/armour_items.lua.txt: inserted into the live EquipmentData by the
  armour installer (before "-- Belts"). Hide and lore pieces.
- roblox/cloth/ClothSetDrapes.lua: the real cloth each set's chest piece wears, read
  from DRAPES in the armour model files (the one source).
Stats are first proposals for the owner to tune. Forged metal pieces are not here:
smithing makes those (CraftData), and ItemModels picks their model by metal.
Dependencies: the armour model files (they need Blender's bpy to import).
Usage: python roblox/tools/make_armour_items.py
"""
from __future__ import annotations

import importlib
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "install" / "armour_items.lua.txt"
DRAPES_OUT = ROOT / "cloth" / "ClothSetDrapes.lua"
sys.path.insert(0, str(ROOT / "models" / "items"))
MODELS = [importlib.import_module(f"armour_{name}") for name in ("smith", "irons", "cast", "noble", "raised", "cuts", "cutsuits", "hunt", "steelmaw", "mithral", "adamant", "lady", "ladies_raised", "ladies_road", "ladies_cuts", "ladies_hunt", "ladies_wolf", "ladies_legend", "ladies_myth", "ladies_saga", "ladies_realms", "ladies_crowns", "legend", "realms", "road")]

# slot: (id suffix, caption word, share of the set's armour, of its poise, of its weight)
SLOTS = [("Helmet", "Helm", "Helmet", 0.2, 0.2, 0.15), ("Chest", "Chest", "Chestpiece", 0.42, 0.42, 0.45),
         ("Gloves", "Gloves", "Gloves", 0.1, 0.1, 0.1), ("Pants", "Greaves", "Pants", 0.18, 0.18, 0.18), ("Boots", "Boots", "Boots", 0.1, 0.1, 0.12)]

# set: name, style (soft/hard look: leather, mail, plate, cloth), rarity, total Armor, Poise, weight, extra stat per piece, glow, helm hides hair, lines
SETS = {
    # hides (Leatherworking from hunting pelts)
    "Hare": ("Harehide Rider", "leather", "common", 10, 2, 4, ("Speed", 0.1), None, True, "A fawn riding jacket and a cap with long ear flaps. Light enough to run in."),
    "Deer": ("Stalker's Suede", "leather", "common", 14, 4, 6, ("Speed", 0.05), None, True, "Knee-length suede and a soft hat banded with stag tines. Quiet in the brush."),
    "Boar": ("Bristleback", "leather", "uncommon", 20, 8, 9, ("Poise", 1), None, True, "Oxblood leather, double-breasted, crossed tusks at the throat. It takes a blow like its first owner."),
    "Wolf": ("Greycoat", "leather", "uncommon", 18, 6, 7, ("Resolve", 1), None, True, "Smoke-grey, collar up, a wolf's muzzle over the mouth. Packs give it a wide berth."),
    "Bear": ("Bearhide Greatcoat", "leather", "rare", 26, 12, 13, ("Health", 4), None, True, "Umber leather under a bear's mantle, claws at the throat. Berserkers swear it remembers."),
    "AlphaWolf": ("Alpha's Greatcoat", "leather", "rare", 22, 9, 8, ("Resolve", 2), None, True, "Near black, lined in wine, a wide hood, white-tipped fur and one fang on a chain. Taken from the one the pack followed."),
    "Moonmarked": ("Moonmarked Greatcoat", "leather", "legendary", 24, 10, 8, ("Ward", 2), None, True, "Ash-blue to the ankle, stitched with the moon's phases. The collar rises over the mouth at night."),
    "Steelmaw": ("Steelmaw", "plate", "rare", 30, 13, 15, ("Resolve", 1), None, True, "Forged steel laced to wolf hide, closed below by the wolf's own jaw. It took a smith and a hunter, or one stubborn enough to be both."),
    # lore
    "WallPaladin": ("Wall Paladin", "plate", "legendary", 40, 20, 26, ("Ward", 2), "#FFE6A0", True, "Plate charged by small reservoirs and a cleric's prayer. On the Wall it glows like moving gold."),
    "Inquisitor": ("Inquisitor", "leather", "rare", 18, 6, 8, ("Ward", 2), "#C8223A", True, "Black coat, iron seal, red cord. It is meant to be seen arriving."),
    "Viatic": ("Viatic Pilgrim", "cloth", "uncommon", 10, 3, 5, ("Resolve", 1), "#E8C070", True, "A road priest's hat and mantle, hung with charms from every waystation passed."),
    "Leviathan": ("Leviathan Bone", "mail", "rare", 28, 12, 15, ("Poise", 1), "#7FD0D8", True, "Siren's End armour of old leviathan bone, handed down from a founder's kill and sealed like a ship's hull."),
    "StormWall": ("StormWall Guard", "plate", "rare", 32, 14, 18, ("Ward", 1), "#BFE8FF", True, "Granite-grey steel and green copper. Every helm carries a rod, as every roof does."),
    "Astorre": ("Astorre Deepguard", "plate", "legendary", 42, 22, 28, ("Health", 4), "#FF9A3C", True, "Dwarven plate from under the mountain, rune-banded, its mask forged with a braided beard."),
    "FellLegion": ("Fell-Legion", "plate", "legendary", 36, 16, 22, ("Resolve", 2), "#5CFF8A", True, "Black iron from the City of Kairos. Fell-fire burns in the seams and behind the mask."),
    "Vessina": ("Vessina Veil", "leather", "rare", 16, 5, 7, ("Ward", 2), "#B01830", True, "A courtier's coat with a pane of house glass over the heart, and a veil against the sun."),
    "Arrendell": ("Arrendell Grownwood", "leather", "rare", 22, 8, 9, ("Health", 3), "#9AD86A", True, "Plates of living wood, grown to the wearer and bound in bark. Nobody left in Arrendell knows how to grow another."),
    "Aesir": ("Aesir Runescale", "mail", "rare", 26, 10, 14, ("Ward", 1), "#8EC8FF", True, "Sun-bronze scale cut with runes, winged helm, fur at the shoulders."),
    "Gladiator": ("Auramvale Gladiator", "plate", "rare", 24, 12, 12, ("Damage", 1), "#E3B23C", True, "The Arena's kit: crested helm, one great armoured arm, the golden road on the belt."),
}
# The sets found in the world, never crafted: names and texts come from armour_legend.SOURCES.
# set: (style, rarity, total Armor, Poise, weight, extra stat per piece, glow, helm hides hair)
FOUND = {
    "Uruk": ("mail", "legendary", 34, 14, 18, ("Resolve", 2), "#5FA8FF", True),
    "Thane": ("plate", "legendary", 38, 20, 26, ("Poise", 2), "#FF9A50", True),
    "Mourner": ("cloth", "rare", 14, 5, 6, ("Resolve", 2), "#9AE070", True),
    "Ledger": ("cloth", "legendary", 14, 5, 6, ("Ward", 3), "#B8C8FF", True),
    "Tide": ("mail", "legendary", 28, 10, 13, ("Ward", 2), "#6FF0E8", True),
    "FirstFlame": ("cloth", "legendary", 16, 6, 8, ("Ward", 3), "#FFA040", True),
    "BornBetween": ("mail", "legendary", 30, 12, 15, ("Speed", 0.1), "#FFE070", True),
    "Noctyr": ("plate", "legendary", 42, 20, 27, ("Damage", 1), "#FF4A6A", True),
    "Nailwarden": ("plate", "legendary", 44, 24, 30, ("Health", 4), "#FF9040", True),
    "OdinUnit": ("plate", "legendary", 38, 16, 20, ("Ward", 2), "#7FD0FF", True),
    "Coachman": ("leather", "rare", 18, 6, 8, ("Speed", 0.1), "#FFD060", True),
    "UnnamedKing": ("mail", "legendary", 30, 12, 13, ("Ward", 2), "#C8FFE8", True),
    "Wyrmscale": ("mail", "legendary", 34, 14, 17, ("Health", 4), "#FFB030", True),
}
for _key, (_style, _rarity, *_stats) in FOUND.items():
    _title, _source, _cloth, _text = importlib.import_module("armour_legend").SOURCES[_key]
    SETS[_key] = (_title, _style, _rarity, *_stats, _text)
SPEED_FOR = {"plate": -0.4, "mail": -0.2}  # heavy chest pieces slow the wearer


def num(v: float) -> str:
    return str(int(v)) if abs(v - round(v)) < 1e-9 else f"{v:.2f}".rstrip("0")


# the hunters' leathers are coats (armour_hunt.py); Hare's is a short riding jacket
COAT_WORD = {"Hare": "Jacket", "Deer": "Coat", "Boar": "Coat", "Wolf": "Coat", "Bear": "Greatcoat", "AlphaWolf": "Greatcoat", "Moonmarked": "Greatcoat"}


# how a found set's name reads in front of a piece, where the set's own name does not fit there
STEM = {"Uruk": "Uruk", "Thane": "Unchained", "Mourner": "Wastes Mourner's", "Ledger": "Appointed Hour", "Tide": "Drowning Light", "FirstFlame": "First Flame",
        "Noctyr": "Crimson King's", "Nailwarden": "Nail Warden's", "Coachman": "Coachman's", "UnnamedKing": "Unnamed King's", "Wyrmscale": "Shed Scale"}
CHEST = {"Mourner": "Robe", "Ledger": "Robe", "FirstFlame": "Vestment", "Coachman": "Greatcoat"}


def chest_word(key: str, style: str) -> str:
    if key in CHEST:
        return CHEST[key]
    if key in COAT_WORD:
        return COAT_WORD[key]
    return "Jerkin" if style in ("leather", "cloth") else "Harness"


def piece_name(title: str, suffix: str, key: str, style: str) -> str:
    title = STEM.get(key, title)
    if suffix != "Chest":
        return f"{title} {suffix}"
    return title if title.lower().endswith("coat") else f"{title} {chest_word(key, style)}"


def entries() -> str:
    lines = ["\t-- [ArmourSets] hide and lore armour (roblox/tools/make_armour_items.py). Stats are first proposals."]
    for key, (title, style, rarity, armor, poise, weight, (extra, amount), glow, hides, desc) in SETS.items():
        for slot, suffix, caption, sa, sp, sw in SLOTS:
            stats = {"Armor": max(1, round(armor * sa)), "Poise": max(0, round(poise * sp))}
            stats[extra] = stats.get(extra, 0) + amount
            if slot == "Chest" and style in SPEED_FOR:
                stats["Speed"] = stats.get("Speed", 0) + SPEED_FOR[style]
            stat_text = ", ".join(f"{k} = {num(v)}" for k, v in stats.items() if v)
            look = f'set = "{key}", style = "{style}", color = hex("{glow or "#ffffff"}")' + (f', helm = "{key}Helm"' if slot == "Helmet" else "")
            hair = ", hidesHair = true" if slot == "Helmet" and hides else ""
            lines.append(f"\t{key}{suffix} = {{")
            lines.append(f'\t\tname = "{piece_name(title, suffix, key, style)}", kind = "armor", slot = "{slot}", set = "{key}", rarity = "{rarity}", stack = 1, weight = {num(round(weight * sw, 1))}{hair},')
            lines.append(f'\t\tcaption = "{caption} · {style}",')
            lines.append(f'\t\tdesc = "{desc}",')
            lines.append(f"\t\tstats = {{ {stat_text} }},")
            lines.append(f"\t\tlook = {{ {look} }},")
            lines.append("\t},")
    return "\n".join(lines) + "\n"


def set_drapes() -> dict[str, list[tuple[str, str]]]:
    """DRAPES of every armour model file: {set: [(cloth kind, colour)]}."""
    return {key: drapes for module in MODELS for key, drapes in module.DRAPES.items() if key in getattr(module, "IN_GAME", module.DRAPES)}


def drapes_module() -> str:
    lines = ["--!strict",
             "-- ClothSetDrapes: the real cloth (ClothData kinds) each armour set's chest piece wears, by look.set.",
             "-- Dependencies: none (data). Generated by roblox/tools/make_armour_items.py from DRAPES in the armour model files: do not edit by hand.",
             "-- Public API: the table { [set] = { { kind = string, color = Color3 } } }, read by ClothWear.drapesFor.",
             "",
             "local function hex(h: string): Color3 return Color3.fromHex(h) end",
             "",
             "return {"]
    for key, drapes in sorted(set_drapes().items()):
        inner = ", ".join(f'{{ kind = "{kind}", color = hex("{colour}") }}' for kind, colour in drapes)
        lines.append(f"\t{key} = {{ {inner} }},")
    lines.append("} :: { [string]: { { kind: string, color: Color3 } } }")
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    text = entries()
    OUT.write_text(text)
    DRAPES_OUT.write_text(drapes_module())
    print(OUT, text.count("kind = \"armor\""), "items;", DRAPES_OUT, len(set_drapes()), "sets")

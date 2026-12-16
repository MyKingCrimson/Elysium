"""Writes the EquipmentData entries for the hide and lore armour sets, and the sets' cloth.

Purpose: one source for the new sets' item data (names, slots, stats, looks),
generated so the entries stay consistent. Outputs:
- roblox/install/armour_items.lua.txt: inserted into the live EquipmentData by the
  armour installer (before "-- Belts"). Hide and lore pieces.
- roblox/cloth/ClothSetDrapes.lua: the real cloth each set's chest piece wears, read
  from DRAPES in armour_forged/hide/lore.py and OWN_WEAR in armour_styles.py (the model files are the one source).
Stats are first proposals for the owner to tune. Forged metal pieces are not here:
smithing makes those (CraftData), and ItemModels picks their model by metal.
Usage: python roblox/tools/make_armour_items.py
"""
from __future__ import annotations

import ast
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "install" / "armour_items.lua.txt"
DRAPES_OUT = ROOT / "cloth" / "ClothSetDrapes.lua"
MODELS = [ROOT / "models" / "items" / f"armour_{name}.py" for name in ("forged", "hide", "lore")]
STYLES = ROOT / "models" / "items" / "armour_styles.py"

# slot: (id suffix, caption word, share of the set's armour, of its poise, of its weight)
SLOTS = [("Helmet", "Helm", "Helmet", 0.2, 0.2, 0.15), ("Chest", "Chest", "Chestpiece", 0.42, 0.42, 0.45),
         ("Gloves", "Gloves", "Gloves", 0.1, 0.1, 0.1), ("Pants", "Greaves", "Pants", 0.18, 0.18, 0.18), ("Boots", "Boots", "Boots", 0.1, 0.1, 0.12)]

# set: name, style (soft/hard look: leather, mail, plate, cloth), rarity, total Armor, Poise, weight, extra stat per piece, glow, helm hides hair, lines
SETS = {
    # hides (Leatherworking from hunting pelts)
    "Hare": ("Harehide Rider", "leather", "common", 10, 2, 4, ("Speed", 0.1), None, True, "A fawn riding jacket and a cap with long ear flaps. Light enough to run in."),
    "Deer": ("Stalker's Suede", "leather", "common", 14, 4, 6, ("Speed", 0.05), None, True, "Knee-length suede and a soft hat banded with stag tines. Quiet in the brush."),
    "Boar": ("Bristleback", "leather", "uncommon", 20, 8, 9, ("Poise", 1), None, True, "Oxblood leather, double-breasted, crossed tusks at the throat. It takes a blow like its first owner."),
    "Wolf": ("Greycoat", "leather", "uncommon", 18, 6, 7, ("Resolve", 1), None, False, "Smoke-grey, collar up, a wolf's muzzle over the mouth. Packs give it a wide berth."),
    "Bear": ("Bearhide Greatcoat", "leather", "rare", 26, 12, 13, ("Health", 4), None, True, "Umber leather under a bear's mantle, claws at the throat. Berserkers swear it remembers."),
    "AlphaWolf": ("Alpha's Greatcoat", "leather", "rare", 22, 9, 8, ("Resolve", 2), None, True, "Near black, lined in wine, a wide hood, white-tipped fur and one fang on a chain. Taken from the one the pack followed."),
    "Moonmarked": ("Moonmarked Greatcoat", "leather", "legendary", 24, 10, 8, ("Ward", 2), None, True, "Ash-blue to the ankle, stitched with the moon's phases. The collar rises over the mouth at night."),
    # lore
    "WallPaladin": ("Wall Paladin", "plate", "legendary", 40, 20, 26, ("Ward", 2), "#FFE6A0", True, "Plate charged by small reservoirs and a cleric's prayer. On the Wall it glows like moving gold."),
    "Inquisitor": ("Inquisitor", "leather", "rare", 18, 6, 8, ("Ward", 2), "#C8223A", False, "Black coat, iron seal, red cord. It is meant to be seen arriving."),
    "Viatic": ("Viatic Pilgrim", "cloth", "uncommon", 10, 3, 5, ("Resolve", 1), "#E8C070", False, "A road priest's hat and mantle, hung with charms from every waystation passed."),
    "Leviathan": ("Leviathan Bone", "mail", "rare", 28, 12, 15, ("Poise", 1), "#7FD0D8", True, "Siren's End armour cut from a leviathan calf, roped together the way they rig their bone ships."),
    "StormWall": ("StormWall Guard", "plate", "rare", 32, 14, 18, ("Ward", 1), "#BFE8FF", True, "Granite-grey steel and green copper. Every helm carries a rod, as every roof does."),
    "Astorre": ("Astorre Deepguard", "plate", "legendary", 42, 22, 28, ("Health", 4), "#FF9A3C", True, "Dwarven plate from under the mountain, rune-banded, its mask forged with a braided beard."),
    "FellLegion": ("Fell-Legion", "plate", "legendary", 36, 16, 22, ("Resolve", 2), "#5CFF8A", True, "Black iron from the City of Kairos. Fell-fire burns in the seams and behind the mask."),
    "Vessina": ("Vessina Veil", "leather", "rare", 16, 5, 7, ("Ward", 2), "#B01830", False, "A courtier's coat with a pane of house glass over the heart, and a veil against the sun."),
    "Arrendell": ("Arrendell Grownwood", "leather", "rare", 22, 8, 9, ("Health", 3), "#9AD86A", True, "Plates of trained living wood, grown to the wearer and bound in bark. Moss keeps it alive."),
    "Aesir": ("Aesir Runescale", "mail", "rare", 26, 10, 14, ("Ward", 1), "#8EC8FF", True, "Sun-bronze scale cut with runes, winged helm, fur at the shoulders."),
    "Gladiator": ("Auramvale Gladiator", "plate", "rare", 24, 12, 12, ("Damage", 1), "#E3B23C", True, "The Colosseum's kit: crested helm, one great armoured arm, the golden road on the belt."),
}
SPEED_FOR = {"plate": -0.4, "mail": -0.2}  # heavy chest pieces slow the wearer


def num(v: float) -> str:
    return str(int(v)) if abs(v - round(v)) < 1e-9 else f"{v:.2f}".rstrip("0")


# the hunters' leathers are coats (armour_hide.py); Hare's is a short riding jacket
COAT_WORD = {"Hare": "Jacket", "Deer": "Coat", "Boar": "Coat", "Wolf": "Coat", "Bear": "Greatcoat", "AlphaWolf": "Greatcoat", "Moonmarked": "Greatcoat"}


def chest_word(key: str, style: str) -> str:
    if key in COAT_WORD:
        return COAT_WORD[key]
    return "Jerkin" if style in ("leather", "cloth") else "Harness"


def piece_name(title: str, suffix: str, key: str, style: str) -> str:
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
    """DRAPES from each model file, read as data (the files need Blender to import)."""
    found: dict[str, list[tuple[str, str]]] = {}
    for path in MODELS:
        for node in ast.parse(path.read_text()).body:
            if isinstance(node, ast.Assign) and any(isinstance(t, ast.Name) and t.id == "DRAPES" for t in node.targets):
                found.update(ast.literal_eval(node.value))
    # the Dexterity and Arcane cuts of the forged metals: OWN_WEAR in armour_styles.py holds (drapes, underarmour) per cut
    for node in ast.parse(STYLES.read_text()).body:
        if isinstance(node, ast.Assign) and any(isinstance(t, ast.Name) and t.id == "OWN_WEAR" for t in node.targets):
            for metal, wear in ast.literal_eval(node.value).items():
                found[metal + "Dex"], found[metal + "Arcane"] = wear["Dex"][0], wear["Arcane"][0]
    return found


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

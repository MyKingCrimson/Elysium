"""Writes the item data of the drawn outfits: every underarmour for the metals, hunts, lore, cities and everyday life.

Purpose: one outfit = one Underarmor item that brings its own legs, so a set of armour always lies over a whole base layer.
Names and texts come from textures/tools/wardrobe_list.py (and FIRST below for the twelve of paint_underarmour.py), so there is one source.
Outputs roblox/install/wardrobe_items.lua.txt, inserted into the live EquipmentData in front of "-- Belts" by the wardrobe installer.
Stats are first proposals for the owner to tune: worn cloth stays far below any armour.
Public API: outfits() -> [Outfit], recipe rows are made from the same list by make_underarmour_recipes.py.
Usage: python roblox/tools/make_wardrobe_items.py
"""
from __future__ import annotations

import sys
from pathlib import Path
from typing import NamedTuple

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "install" / "wardrobe_items.lua.txt"
sys.path.insert(0, str(ROOT / "textures" / "tools"))
from wardrobe_list import WARDROBE  # noqa: E402


class Outfit(NamedTuple):
    key: str        # sheets <key>Shirt and <key>Legs, item id <key>Outfit
    name: str
    text: str
    group: str
    weight: str     # heavy, medium, light, mystic for the metals, else ""
    cloth: str      # main and edge colour, for the item's picture
    trim: str
    style: str      # cloth, leather or mail: how it tears (InjuryFX) and what it is sewn from


# the first twelve (paint_underarmour.py): the heavy cut of every metal, and the hunters' own
FIRST = {
    "Copper": ("Tinker's Jack", "Copper", "Laced at the side with copper tips. It smells of flux and other people's kettles.", "#A9793C", "#6A4426"),
    "Iron": ("Forge Shirt", "Iron", "Madder wool under a leather bib, and a hem that has met the fire before.", "#7A3B30", "#4A3226"),
    "ColdIron": ("Frostwool", "Cold Iron", "Knitted thick for the high passes. The blue nails in the band keep more than wind out.", "#B9BCBC", "#41607A"),
    "Steel": ("Knight's Pourpoint", "Steel", "Midnight quilting drawn in at the waist, with mail where a blade would look first.", "#26335A", "#D0AC58"),
    "Obsidian": ("Ash Bindings", "Obsidian", "Ash-grey linen wound tight and knotted. Glass armour forgives no loose thread.", "#8C8680", "#3A3432"),
    "Crimson": ("Cooling-Drop Gambeson", "Crimson", "Black silk, sewn in long drops, the way the metal looks as it leaves the river.", "#2A2024", "#7A2430"),
    "Mithral": ("Leafstitch", "Mithral", "Sage linen under a shoulder of sewn leaves. It weighs about as much as a promise.", "#A9B596", "#6E8060"),
    "Adamantine": ("Delver's Hide", "Adamantine", "A few heavy panels of hide and stone toggles. Made to be leaned on by a mountain.", "#6A4C34", "#3E2C20"),
    "Silver": ("Night Watch", "Silver", "Black velvet, with the moon counted down the front so the wearer never has to look up.", "#1E1E2A", "#C9CDD6"),
    "Gold": ("Sun Vestment", "Gold", "Fine pleats that open from a golden yoke. It is always a little warm.", "#EDE3C8", "#D0A040"),
    "Platinum": ("Court Silk", "Platinum", "Plum silk, padded in scales and crossed at the breast. Nobody at court calls it armour.", "#5A3552", "#D8D4DC"),
    "Hunter": ("Tracker's Wool", "Hunting", "Moss-grey homespun, a fur collar, horn toggles. The woods stop noticing it after an hour.", "#6A705A", "#5A4230"),
}
WEIGHT_WORD = {"Med": "medium", "Dex": "light", "Arc": "mystic"}
RARITY = {"Copper": "common", "Iron": "common", "Steel": "uncommon", "Silver": "uncommon", "Cold Iron": "uncommon", "Gold": "rare", "Obsidian": "rare", "Crimson": "rare",
          "Platinum": "legendary", "Mithral": "legendary", "Adamantine": "legendary",
          "Farm": "common", "Work": "common", "Town": "common", "Travel": "common", "City": "uncommon", "Occasion": "uncommon", "Hunting": "uncommon", "Lore": "legendary"}
TIER = {"common": 1, "uncommon": 2, "rare": 3, "legendary": 4}
CAPTION = {"Farm": "farm", "Work": "trade", "Town": "town", "Travel": "road", "City": "city", "Occasion": "occasion", "Hunting": "hunting", "Lore": "lore"}
STYLE = {"leather": "leather", "hide": "leather", "scale": "mail"}
# stat = base + step x tier, by what the outfit is for
STATS = {"heavy": {"Armor": (0, 1), "Poise": (1, 1)}, "medium": {"Poise": (1, 1), "Health": (0, 2)}, "light": {"Speed": (0.1, 0.1), "Poise": (0, 1)}, "mystic": {"Ward": (1, 2), "Resolve": (0, 1)},
         "Farm": {"Health": (3, 0)}, "Work": {"Poise": (2, 0), "Health": (1, 0)}, "Town": {"Resolve": (3, 0)}, "Travel": {"Speed": (0.2, 0), "Health": (1, 0)},
         "City": {"Resolve": (1, 1), "Ward": (0, 1)}, "Occasion": {"Resolve": (6, 0)}, "Hunting": {"Speed": (0.2, 0), "Health": (1, 1)}, "Lore": {"Ward": (0, 1), "Resolve": (0, 1), "Health": (0, 1)}}
WEIGHTS = {"heavy": 2.5, "medium": 2, "light": 1, "mystic": 1}


def outfits() -> list[Outfit]:
    out = [Outfit(k, name, text, group, "heavy" if group != "Hunting" else "", cloth, trim, "leather" if k == "Adamantine" else "cloth")
           for k, (name, group, text, cloth, trim) in FIRST.items()]
    for key, spec in WARDROBE.items():
        group = spec["group"]
        out.append(Outfit(key, spec["name"], spec["text"], group, "" if group in CAPTION else WEIGHT_WORD[key[-3:]], spec["cloth"], spec["trim"], STYLE.get(spec["fabric"], "cloth")))
    return out


def rarity(o: Outfit) -> str:
    return RARITY[o.group]


def stats(o: Outfit) -> dict[str, float]:
    tier = TIER[rarity(o)]
    found = {stat: round(base + step * tier, 1) for stat, (base, step) in STATS[o.weight or o.group].items()}
    return {stat: v for stat, v in found.items() if v}


def entry(o: Outfit) -> str:
    caption = CAPTION.get(o.group) or f"{o.group.lower()}, {o.weight}"
    stat_text = ", ".join(f"{k} = {v:g}" for k, v in stats(o).items())
    look = f'style = "{o.style}", color = hex("{o.cloth.lower()}"), trim = hex("{o.trim.lower()}"), sheet = "{o.key}Shirt", legs = "{o.key}Legs", asPainted = true'
    return (f'\t{o.key}Outfit = {{\n\t\tname = "{o.name}", kind = "armor", slot = "Underarmor", rarity = "{rarity(o)}", stack = 1, weight = {WEIGHTS.get(o.weight, 1):g},\n'
            f'\t\tcaption = "Underarmour · {caption}",\n\t\tdesc = "{o.text}",\n\t\tstats = {{ {stat_text} }},\n\t\tlook = {{ {look} }},\n\t}},\n')


def main() -> None:
    every = outfits()
    names = [o.name for o in every]
    twice = {n for n in names if names.count(n) > 1}
    assert not twice, twice
    assert not any('"' in o.name + o.text or "\\" in o.text for o in every)
    OUT.write_text("\t-- [Outfits] drawn outfits, shirt and legs in one (roblox/tools/make_wardrobe_items.py, do not edit by hand). Stats are first proposals.\n" + "".join(map(entry, every)))
    print(OUT, len(every), "outfits")


if __name__ == "__main__":
    main()

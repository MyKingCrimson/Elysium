"""Paints the wardrobe (Dec 22): underlayers for every armour, lore clothes, and what people wear on an ordinary day.
Dependencies: outfit_kit (Outfit), wardrobe_list (WARDROBE, the outfits as data), underarmour_kit (compose), Pillow.
Usage: python paint_wardrobe.py <out-dir> [Name ...]   -> <Name>Shirt.png and <Name>Legs.png, in their own colours (no tint)."""
import sys
from pathlib import Path

from outfit_kit import Outfit
from wardrobe_list import WARDROBE


def paint(name, out):
    spec = WARDROBE[name]
    shirt, legs = Outfit(spec, seed=1 + sum(map(ord, name)) % 97).sheets()
    shirt.save(out / f"{name}Shirt.png")
    legs.save(out / f"{name}Legs.png")


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    for one in sys.argv[2:] or WARDROBE:
        paint(one, folder)
        print(one, flush=True)

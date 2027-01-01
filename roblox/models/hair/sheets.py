"""Labelled preview sheets, one per style group plus one overview, from the images render.py made.

Usage: python sheets.py <render-dir> <out-dir> [changed style ...]   (also reads <render-dir>/peoples/<people>/ and /armour/)
Dependencies: pillow, styles.py. Colours follow the Elysium Game design system (dark panel, ink, bronze rule).
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

import styles

GROUND, INK, MUTED, RULE = "#1b1714", "#e8dcc4", "#a39680", "#8c6a32"
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSerif{}.ttf"


def font(size: int, bold: bool = False):
    return ImageFont.truetype(FONT.format("-Bold" if bold else ""), size)


def page(title: str, note: str, cells: list, cols: int, out: Path):
    """cells: (image, label). Images share one size."""
    w, h = cells[0][0].size
    gap, foot, head = 16, 44, 110
    rows = -(-len(cells) // cols)
    im = Image.new("RGB", (cols * (w + gap) + gap, head + rows * (h + foot + gap)), GROUND)
    d = ImageDraw.Draw(im)
    d.text((gap + 4, 24), title, fill=INK, font=font(40, True))
    d.text((im.width - gap - 4, 44), note, fill=MUTED, font=font(22), anchor="ra")
    d.line((gap, 90, im.width - gap, 90), fill=RULE, width=2)
    for i, (tile, label) in enumerate(cells):
        x, y = gap + i % cols * (w + gap), head + i // cols * (h + foot + gap)
        im.paste(tile, (x, y))
        d.text((x + 6, y + h + 6), label, fill=INK, font=font(22 if w > 400 else 17))
    im.save(out, quality=90)


def tiles(src: Path, names) -> list:
    return [(Image.open(src / f"{n}.png"), styles.STYLES[n]["label"]) for n in names]


def main(src: Path, out: Path, changed=()):
    out.mkdir(parents=True, exist_ok=True)
    everything = []
    for k, group in enumerate(styles.GROUPS):
        cells = []
        for name, st in styles.STYLES.items():
            if st["group"] == group:
                tile = Image.open(src / f"{name}.png")
                cells.append((tile, st["label"]))
                half = tile.crop((0, 0, tile.height, tile.height)).resize((230, 230))
                everything.append((half, st["label"]))
        page(group, f"{len(cells)} styles", cells, 3, out / f"hair-{k + 1:02d}-{group.lower()}.jpg")
    fits = [(Image.open(p), f"{p.parent.name.replace('Elf', ' elf')}: {styles.STYLES[p.stem]['label']}") for p in sorted((src / "peoples").glob("*/*.png")) if p.stem in styles.STYLES]
    if fits:
        page("On other peoples", "ears and horns stay clear", fits, 2, out / "hair-11-peoples.jpg")
    if changed:
        page("Changed styles", "front, side and back", tiles(src, changed), 3, out / "hair-12-changed.jpg")
    if (src / "armour").exists():
        page("Over plate armour", "", tiles(src / "armour", sorted(p.stem for p in (src / "armour").glob("*.png"))), 1, out / "hair-13-armour.jpg")
    page("Hairstyles", f"{len(everything)} styles", everything, 12, out / "hair-00-overview.jpg")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:])

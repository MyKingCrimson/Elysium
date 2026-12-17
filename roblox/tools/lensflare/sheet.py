#!/usr/bin/env python3
"""Draws LensFlareSheet.png for LensFX: 2 x 2 cells of 256 px, white on clear
(the module tints them): glow, ring / hexagon, streak.

    python3 roblox/tools/lensflare/sheet.py [out.png]
"""
import math
import sys

from PIL import Image, ImageDraw, ImageFilter

CELL = 256
SCALE = 2  # drawn larger, then shrunk, for smooth edges


def glow():
    size = CELL * SCALE
    alpha = Image.new("L", (size, size), 0)
    pixels = alpha.load()
    half = size / 2
    for y in range(size):
        for x in range(size):
            d = math.hypot(x + 0.5 - half, y + 0.5 - half) / half
            pixels[x, y] = int(255 * max(0.0, 1 - d) ** 2.2)
    return alpha


def ring():
    size = CELL * SCALE
    alpha = Image.new("L", (size, size), 0)
    edge = size * 0.06
    ImageDraw.Draw(alpha).ellipse((edge, edge, size - edge, size - edge), outline=255, width=int(size * 0.035))
    return alpha.filter(ImageFilter.GaussianBlur(size * 0.012))


def hexagon():
    size = CELL * SCALE
    alpha = Image.new("L", (size, size), 0)
    half, radius = size / 2, size * 0.42
    points = [(half + radius * math.cos(math.pi / 3 * i + 0.3), half + radius * math.sin(math.pi / 3 * i + 0.3)) for i in range(6)]
    ImageDraw.Draw(alpha).polygon(points, fill=200)
    return alpha.filter(ImageFilter.GaussianBlur(size * 0.02))


def streak():
    size = CELL * SCALE
    alpha = Image.new("L", (size, size), 0)
    pixels = alpha.load()
    half = size / 2
    for y in range(size):
        for x in range(size):
            along = abs(x + 0.5 - half) / half
            across = abs(y + 0.5 - half) / half
            pixels[x, y] = int(255 * max(0.0, 1 - along) ** 1.6 * max(0.0, 1 - across) ** 3)
    return alpha


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "LensFlareSheet.png"
    sheet = Image.new("RGBA", (CELL * 2, CELL * 2), (255, 255, 255, 0))
    for (column, row), draw in {(0, 0): glow, (1, 0): ring, (0, 1): hexagon, (1, 1): streak}.items():
        alpha = draw().resize((CELL, CELL), Image.LANCZOS)
        cell = Image.new("RGBA", (CELL, CELL), (255, 255, 255, 0))
        cell.putalpha(alpha)
        sheet.paste(cell, (column * CELL, row * CELL))
    sheet.save(out)


if __name__ == "__main__":
    main()

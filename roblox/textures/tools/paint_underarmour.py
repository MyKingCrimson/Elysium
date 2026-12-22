"""Paints the underarmours that belong under the forged and hunting armours (Dec 22), one shirt and one pair of legs each.
Dependencies: underarmour_kit (relief and light), paint_body_cloth (the template), numpy, Pillow.
Usage: python paint_underarmour.py <out-dir> [Name ...]   -> <Name>Shirt.png and <Name>Legs.png, in their own colours (no tint).

Every design keeps its marks where armour leaves the cloth in sight: the collar, the upper arms, the flanks and the thighs.
Nothing important sits on the left forearm (bone plates of the Aesir) or low in the middle of the back (tails)."""
import sys
from pathlib import Path

import numpy as np

from underarmour_kit import Cloth, compose, smooth

FRONT, LEFT, BACK, RIGHT = 64, 160, 256, 352      # middles of the torso's faces
ARM_F, ARM_IN, ARM_B, ARM_OUT = 32, 96, 160, 224  # middles of a right limb's faces
CUFF, KNEE, ANKLE = 109, 57, 112                  # where the hand starts, the knee and elbow, the top of the foot


class Design:
    """The parts every underarmour shares; a set overrides what it does differently."""
    cloth, second, trim, thread, leather, metal = "#8A7A5A", "#6A5C48", "#5A4636", "#D8C8A0", "#5C4030", "#C8A050"
    bare, seed = CUFF, 1

    def new(self, w, h=128, colour=None, k=0, wrap=True):
        return Cloth(w, h, colour or self.cloth, self.seed * 10 + k, wrap)

    def stuff(self, c, leg=False):
        """The set's cloth, on any piece."""
        return c.grain()

    def plain(self, w, leg=False):
        return self.stuff(self.new(w, 64, self.second if leg else None, 9, False), leg)

    def sole(self):
        return self.new(64, 64, self.leather, 8, False).grain(0.9, 0.12)

    # ---- shirt
    def collar(self, c, y=9.5):
        c.patch(c.band(-4, y), self.trim, 1.6, 2.2)
        return c.stitch([(0.1, y - 2.2), (c.w - 0.1, y - 2.2)], self.thread)

    def body(self, c):
        return self.stuff(c).folds(0.8)

    def torso(self):
        c = self.new(384, k=1)
        self.body(c)
        c.soil(84, 128, 0.25)
        self.front(c)
        self.collar(c)
        return c

    def front(self, c):
        pass

    def neck(self):
        """The top of the shoulders with the collar standing round the neck."""
        c = self.stuff(self.new(128, 64, None, 2, False))
        for s in (-1, 1):
            c.seam([(64 + s * 40, 32), (64 + s * 64, 32)], self.thread)
        c.patch(c.disc(64, 32, 45, 36), self.trim, 1.8, 3)
        c.patch(c.disc(64, 32, 37, 29), self.dark(self.trim), 0.0, 1, print_=0.1, line=0)
        c.lift(-1.6 * smooth(0.5, -0.5, c.disc(64, 32, 37, 29)))
        return c

    def dark(self, colour, k=0.55):
        from underarmour_kit import rgb
        return rgb(colour) * k

    def cap(self):
        c = self.stuff(self.new(64, 64, None, 3, False))
        c.seam([(32, 0), (32, 64)], self.thread)
        return c

    def sleeve(self):
        c = self.new(256, k=4)
        self.stuff(c).folds(0.8, 8, 40)
        c.creases(55, 9, 1.2)
        self.arm(c)
        self.cuff(c)
        return c

    def arm(self, c):
        pass

    def cuff(self, c, h=11):
        c.patch(c.band(CUFF - h, CUFF + 4), self.trim, 1.5, 2)
        return c.stitch([(0.1, CUFF - h + 2.6), (255.9, CUFF - h + 2.6)], self.thread)

    # ---- legs
    def leg(self):
        c = self.new(256, colour=self.second, k=5)
        self.stuff(c, True).folds(0.8, 8, 50)
        c.creases(KNEE, 9, 1.2)
        c.seam([(ARM_OUT, 0), (ARM_OUT, 128)], self.thread)
        self.shin(c)
        c.soil(70, 118, 0.3)
        self.shoe(c)
        return c

    def shin(self, c):
        pass

    def shoe(self, c):
        """A soft turn-shoe: what a bare foot wears under no boots."""
        c.patch(c.band(ANKLE, 140), self.leather, 1.6, 2)
        c.groove(np.abs(c.Y - 124.5), 0.8, 0.9)
        return c.stitch([(0.1, ANKLE + 2.4), (255.9, ANKLE + 2.4)], self.thread)

    def wraps(self, c, y0, y1, colour, step=7.5, lean=5.0, thick=1.1):
        """Cloth strips wound round a limb, each turn lapping the one under it."""
        turn = c.Y + lean * np.sin(2 * np.pi * c.X / c.w) + 0.8 * c.noise(26, 6)
        t = ((turn - y0) / step) % 1
        inside = smooth(0.4, -0.4, c.band(y0, y1))
        c.dye(inside, colour, 0)
        c.H = c.H * (1 - 0.7 * inside) + inside * thick * (1.4 * (1 - t) ** 0.7)
        c.C *= (1 - 0.34 * inside * np.exp(-((1 - t) / 0.09) ** 2) - 0.10 * inside * t)[..., None]
        row = np.floor((turn - y0) / step)
        c.C *= (1 + 0.07 * inside * np.sin(row * 12.9))[..., None]
        c.H += inside * 0.25 * c.noise(5, 2.5)
        return c

    def hips(self):
        c = self.new(384, colour=self.second, k=6)
        self.stuff(c, True)
        c.patch(c.band(96, 107), self.leather, 1.6, 2)
        return c

    def sheets(self):
        return compose(self)


def tubes(c, x0, x1, pitch, deep=2.0, lean=0.0):
    """Quilting sewn in padded rolls; returns the seam mask."""
    x = c.X + lean * (c.Y - 64)
    n = max(1, round((x1 - x0) / pitch))
    p = (x1 - x0) / n
    t = ((x - x0) % p) / p
    m = smooth(0.4, -0.4, np.maximum(x0 - x, x - x1))
    c.H += m * deep * np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1))
    seam = np.exp(-(np.minimum(t, 1 - t) * p / 0.7) ** 2) * m
    c.C *= (1 - 0.30 * seam)[..., None]
    pucker = np.sin(c.Y * 2 * np.pi / 4.4 + 2 * c.noise(12)) * np.exp(-(np.minimum(t, 1 - t) * p / 2.2) ** 2) * m
    c.H += 0.22 * pucker
    return seam


def rings(c, where, colour="#8E949C", size=3.4):
    """Riveted mail: rows of small rings, every other row leaning the other way."""
    row = np.floor(c.Y / (size * 0.62))
    x = (c.X / size + 0.5 * (row % 2)) % 1 - 0.5
    y = (c.Y / (size * 0.62)) % 1 - 0.5
    r = np.hypot(x * 1.0, y * 0.62)
    ring = np.exp(-((r - 0.30) / 0.10) ** 2)
    c.dye(where, tuple(np.array([0.13, 0.13, 0.15])), 0.0)
    c.dye(where * np.clip(ring * 1.25, 0, 1), colour, 0.55)
    c.H = c.H * (1 - 0.5 * where) + where * (0.9 * ring + 0.12 * np.where(row % 2 == 0, x, -x))
    return c


# ---------------------------------------------------------------- the metals

class Copper(Design):
    """Tinker's jack: ochre quilting in upright rolls, closed on the side with copper-tipped laces."""
    seed = 1
    cloth, second, trim, thread, leather, metal = "#A87F3C", "#6E5634", "#6A4328", "#E6CC8C", "#5A3A26", "#C87848"

    def body(self, c):
        c.grain()
        tubes(c, 0, 384, 10.7, 2.3)
        c.creases(92, 8, 0.5)

    def front(self, c):
        c.patch(c.band(-9, 24) + 5 * (np.abs(((c.X - 64) / 128) % 1 - 0.5) * 2 - 0.5), self.leather, 1.7, 2)   # leather yoke, dipping front and back
        pts = [(k, 24 - 5 * (abs(((k - 64) / 128) % 1 - 0.5) * 2 - 0.5) - 2.6) for k in np.arange(0, 385, 8.0)]
        c.stitch(pts, self.thread)
        line = [(92, 10), (90, 60), (86, 128)]
        c.patch(np.maximum(c.path(line)[0] - 5.5, -100), self.leather, 1.6, 1.6)
        c.groove(c.path(line)[0], 0.9, 1.6)
        for y in range(30, 120, 14):
            x = np.interp(y, [10, 60, 128], [92, 90, 86])
            c.cord([(x - 7, y), (x + 7, y + 5)], 1.1, self.thread, 0)
            c.cord([(x + 7, y), (x - 7, y + 5)], 1.1, self.thread, 0)
            for s in (-7, 7):
                c.button(x + s, y, 1.5, self.metal)
                c.button(x + s, y + 5, 1.5, self.metal)
        c.patch(c.band(96, 104), self.leather, 1.8, 2)
        c.patch(c.box(40, 93.5, 53, 106.5, 2), self.metal, 1.5, 1.4, 0.6)
        c.patch(c.box(43.5, 97, 49.5, 103, 1), self.leather, 0.3, 1)

    def cap(self):
        c = self.new(64, 64, self.leather, 3, False).grain(0.9, 0.12)
        c.seam([(32, 0), (32, 64)], self.thread)
        return c

    def neck(self):
        keep, self.cloth = self.cloth, self.leather
        try:
            return super().neck()
        finally:
            self.cloth = keep

    def sleeve(self):
        c = self.new(256, k=4).grain()
        up = smooth(50, 48, c.Y)
        n = c.Y % 9.6 / 9.6
        c.H += up * 2.4 * np.sqrt(np.clip(1 - (2 * n - 1) ** 2, 0, 1))                                      # rolls round the upper arm
        c.C *= (1 - 0.32 * up * np.exp(-(np.minimum(n, 1 - n) * 9.6 / 0.8) ** 2))[..., None]
        c.H += 0.2 * up * np.sin(c.X * 2 * np.pi / 4.4 + 2 * c.noise(9))
        low = smooth(48, 50, c.Y)
        keep = c.H.copy()
        tubes(c, 0, 256, 8.0, 1.9)
        c.H = keep * (1 - low) + c.H * low
        c.patch(c.band(-6, 10), self.leather, 1.6, 2).stitch([(0.1, 7.6), (255.9, 7.6)], self.thread)
        shield = lambda k: [(ARM_B - 17 + k, 40 + k), (ARM_B + 17 - k, 40 + k), (ARM_B + 17 - k, 58), (ARM_B, 72 - 1.3 * k), (ARM_B - 17 + k, 58)]
        c.patch(c.poly(shield(0)), self.leather, 1.6, 2.4).wear(ARM_B, 54, 9, 7, "#B08050", 0.5)
        c.stitch(shield(2.6) + shield(2.6)[:1], self.thread)
        for y in range(68, 98, 9):                                                                          # forearm laced on the inside
            c.cord([(ARM_IN - 5, y), (ARM_IN + 5, y + 4)], 1.0, self.thread, 0)
            c.cord([(ARM_IN + 5, y), (ARM_IN - 5, y + 4)], 1.0, self.thread, 0)
        self.cuff(c)
        return c

    def leg(self):
        c = self.new(256, colour=self.second, k=5).grain()
        up = smooth(47, 45, c.Y)
        keep = c.H.copy()
        tubes(c, 0, 256, 10.7, 2.2)
        c.H = keep * (1 - up) + c.H * up
        c.folds(0.4)
        c.patch(c.box(ARM_F - 24, 42, ARM_F + 24, 73, 6), self.leather, 1.8, 3).wear(ARM_F, 58, 14, 9, "#A87848", 0.5)
        a, b, y0, y1 = ARM_F - 21, ARM_F + 21, 45, 70
        c.stitch([(a, y0), (b, y0), (b, y1), (a, y1), (a, y0)], self.thread)
        self.wraps(c, 78, ANKLE, "#A8926A")
        c.patch(c.band(74, 79), self.leather, 1.5, 1.6)
        c.soil(80, 118, 0.35)
        return self.shoe(c)


class Steel(Design):
    """Knight's pourpoint: midnight blue, padding sewn in lines that draw in to the waist, mail where a blade would find the joint."""
    seed = 4
    cloth, second, trim, thread, leather, metal = "#26335A", "#22283E", "#1A2240", "#C8A860", "#4A3626", "#D0AC58"

    def body(self, c):
        c.grain(1.0, 0.07)
        u = ((c.X - 64) / 128 + 0.5) % 1 - 0.5                                    # 0 on the middle of the front and of the back
        waist = 1 - 0.34 * np.exp(-((c.Y - 92) / 34) ** 2)
        x = u * 128 / waist
        p = 9.0
        t = (x % p) / p
        c.H += 1.8 * np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1))
        c.C *= (1 - 0.34 * np.exp(-(np.minimum(t, 1 - t) * p / 0.7) ** 2))[..., None]
        c.creases(92, 6, 0.4)

    def front(self, c):
        for x in (LEFT, RIGHT):                                                   # mail in the armpit and down the flank
            c.patch(c.disc(x, 4, 27, 44), "#30343C", 0.6, 1.2, print_=0.0)
            rings(c, smooth(0.3, -0.3, c.disc(x, 4, 26, 43)))
            c.stitch([(x + 28.5 * np.cos(a), 4 + 45.5 * np.sin(a)) for a in np.linspace(0, np.pi, 19)], self.thread)
        c.patch(c.box(FRONT - 7, 0, FRONT + 7, 132, 1), self.cloth, 1.7, 2)
        c.seam([(FRONT + 5, 8), (FRONT + 5, 128)], self.thread)
        for y in range(16, 122, 9):
            c.button(FRONT, y, 2.5, self.metal)
        c.patch(c.band(88, 95), self.trim, 1.5, 2)
        for x in range(8, 384, 16):                                               # points to tie the leg harness to
            if abs(x - FRONT) > 10:
                c.cord([(x, 92), (x - 2.4, 105)], 0.9, self.thread, 0)
                c.cord([(x + 1, 92), (x + 3.6, 103)], 0.9, self.thread, 0)
                c.button(x + 0.5, 92, 1.5, self.metal)

    def sleeve(self):
        c = self.new(256, k=4).grain(1.0, 0.07)
        n = (c.Y + 3.2 * np.cos(2 * np.pi * (c.X - ARM_OUT) / 256)) % 8 / 8
        c.H += 1.7 * np.sqrt(np.clip(1 - (2 * n - 1) ** 2, 0, 1))
        c.C *= (1 - 0.34 * np.exp(-(np.minimum(n, 1 - n) * 8 / 0.7) ** 2))[..., None]
        c.patch(c.disc(ARM_IN, 56, 20, 17), "#30343C", 0.6, 1.2, print_=0.0)
        rings(c, smooth(0.3, -0.3, c.disc(ARM_IN, 56, 19, 16)))
        c.stitch([(ARM_IN + 21.6 * np.cos(a), 56 + 18.6 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 29)], self.thread)
        for x in (ARM_OUT - 7, ARM_OUT + 7):
            c.cord([(x, 6), (x - 2.5, 21)], 1.0, self.thread, 0)
            c.cord([(x + 1.5, 6), (x + 4, 19)], 1.0, self.thread, 0)
            c.button(x + 0.7, 6, 1.8, self.metal)
        self.cuff(c)
        for y in (74, 82, 90):
            c.button(ARM_B, y, 1.9, self.metal)
        return c

    def shin(self, c):
        back = np.maximum(np.abs(c.dx(ARM_B)) - 45, np.abs(c.Y - KNEE - 2) - 10)
        c.patch(back, "#30343C", 0.6, 1.2, print_=0.0)                            # mail behind the knee, from side to side
        rings(c, smooth(-0.7, -1.3, back))
        for y in (30, 78):
            c.patch(c.band(y, y + 6), self.leather, 1.4, 1.6)
            c.patch(c.box(ARM_OUT - 4.5, y - 1.2, ARM_OUT + 4.5, y + 7.2, 1.2), self.metal, 1.2, 1.2, 0.6)
            c.patch(c.box(ARM_OUT - 2.2, y + 1.1, ARM_OUT + 2.2, y + 4.9, 0.6), self.leather, 0.2, 0.6)


class Obsidian(Design):
    """Ash bindings: strips of ash-grey linen wound across the chest, held by a knotted cord harness."""
    seed = 5
    cloth, second, trim, thread, leather, metal = "#6E6A68", "#4A4648", "#3A3438", "#A89A94", "#33292A", "#5A4668"

    def stuff(self, c, leg=False):
        return c.grain(1.4, 0.16, 0.07)

    def body(self, c):
        self.stuff(c)
        turn = c.Y + 0.34 * np.abs(((c.X - 64 + 192) % 192) - 96) * 1.0 + 1.0 * c.noise(24, 8)
        step = 10.0
        t = (turn / step) % 1
        c.H += 1.7 * (1 - t) ** 0.7
        c.C *= (1 - 0.40 * np.exp(-((1 - t) / 0.08) ** 2) - 0.12 * t)[..., None]
        row = np.floor(turn / step)
        c.C *= (1 + 0.10 * np.sin(row * 12.9))[..., None]
        c.H += 0.35 * c.noise(6, 3)
        fray = np.exp(-((1 - t) / 0.16) ** 2) * np.clip(c.noise(1.6, 4), 0, 1)
        c.C *= (1 + 0.5 * fray)[..., None]

    def front(self, c):
        for m in (FRONT, BACK):
            for s in (-1, 1):
                c.cord([(m + s * 50, 0), (m, 46), (m + s * 64, 92)], 1.7, self.leather, 4.0, 0.15)
            c.button(m, 46, 4.6, self.metal, 0.7)
        c.cord([(0, 92), (384, 92)], 1.9, self.leather, 4.0, 0.15)
        c.cord([(0, 96.4), (384, 96.4)], 1.9, self.leather, 4.0, 0.15)
        for x, y in ((98, 116), (104, 111)):
            c.cord([(101, 94), (x, y)], 1.5, self.leather, 3.4, 0.15)
        c.button(101, 94, 4.2, self.leather, 0.1)

    def collar(self, c):
        return c.patch(c.band(-4, 7) + 0.6 * c.noise(7), self.trim, 1.6, 2)

    def sleeve(self):
        c = self.stuff(self.new(256, k=4)).folds(0.8, 8, 40)
        self.wraps(c, -4, 130, self.cloth, 9.0, 6.0, 1.2)
        for y in (24, 72):
            c.cord([(0, y), (128, y + 3), (256, y)], 1.6, self.leather, 4.0, 0.15)
        c.button(ARM_OUT, 24.6, 3.4, self.metal, 0.7)
        return c

    def shin(self, c):
        self.wraps(c, 66, ANKLE, self.cloth, 8.0, 6.0, 1.2)
        c.cord([(0, 66), (256, 66)], 1.6, self.leather, 4.0, 0.15)
        for y0, y1 in ((66, 88), (88, 110)):
            c.cord([(0, y0), (64, y1), (128, y0), (192, y1), (256, y0)], 1.2, self.leather, 3.0, 0.15)


class Gold(Design):
    """Sun vestment: ivory linen in fine pleats that open from a golden yoke like rays."""
    seed = 10
    cloth, second, trim, thread, leather, metal = "#D9CDB0", "#A8946C", "#B88A34", "#E8C468", "#6A4A2C", "#E0B040"

    def body(self, c):
        c.grain(0.9, 0.06, 0.03)
        u = ((c.X - 64 + 96) % 192) - 96
        ang = np.degrees(np.arctan2(u, c.Y + 40))
        t = (ang % 4.6) / 4.6
        k = smooth(26, 40, c.Y)
        c.H += k * 1.5 * (1 - np.abs(2 * t - 1)) ** 0.8
        c.C *= (1 - 0.20 * k * np.exp(-(np.minimum(t, 1 - t) / 0.10) ** 2))[..., None]

    def front(self, c):
        yoke = c.Y - 30 - 5 * np.cos(2 * np.pi * (c.X - 64) / 192)
        c.patch(yoke, "#CDB98A", 1.4, 2)
        for m in (FRONT, BACK):                                                    # a sun rising from the hem of the yoke
            u, v = c.dx(m), c.Y - 35
            ang, r = np.degrees(np.arctan2(u, -v)), np.hypot(u, v)
            ray = (np.abs(((ang / 15) % 1) - 0.5) * 2)
            long = np.where(np.floor(ang / 15) % 2 == 0, 27, 20)
            lay = smooth(0.25, -0.25, np.maximum.reduce([yoke, r - long, 11 - r, (ray - 0.62 * (1 - (r - 11) / (long - 11 + 1e-6))) * r * 0.12]))
            c.H += 0.9 * lay
            c.dye(lay, self.metal, 0.35)
            c.patch(np.maximum(yoke, r - 9), self.metal, 1.4, 2, 0.4)
        pts = [(x, 30 + 5 * np.cos(2 * np.pi * (x - 64) / 192)) for x in np.arange(0, 385, 6.0)]
        c.cord(pts, 1.5, self.trim, 3.2, 0.35)
        c.patch(c.band(88, 97), self.trim, 1.6, 2, 0.15)
        c.stitch([(0.1, 90.4), (383.9, 90.4)], self.thread).stitch([(0.1, 94.6), (383.9, 94.6)], self.thread)
        c.patch(c.band(122, 132), self.trim, 1.2, 1.6, 0.15)

    def sleeve(self):
        c = self.new(256, k=4).grain(0.9, 0.06, 0.03)
        t = (c.X % 8) / 8
        c.H += 1.4 * (1 - np.abs(2 * t - 1)) ** 0.8 * smooth(14, 22, c.Y)
        for y in (13, 60):
            c.patch(c.band(y - 3.4, y + 3.4), self.trim, 1.4, 1.8, 0.15)
            c.stitch([(0.1, y), (255.9, y)], self.thread)
        c.patch(c.band(-6, 10), "#CDB98A", 1.2, 1.6)
        self.cuff(c, 14)
        for x in range(8, 256, 16):
            c.button(x, CUFF - 5, 1.7, self.metal)
        return c

    def stuff(self, c, leg=False):
        c.grain(0.9, 0.06, 0.03)
        if leg and c.w == 256:                                                     # full pleated trousers, bound below the knee
            t = (c.X % 10.667) / 10.667
            c.H += 1.6 * (1 - np.abs(2 * t - 1)) ** 0.8 * smooth(72, 60, c.Y)
            c.C *= (1 - 0.22 * smooth(72, 60, c.Y) * np.exp(-(np.minimum(t, 1 - t) / 0.10) ** 2))[..., None]
        return c

    def shin(self, c):
        c.patch(np.abs(c.dx(ARM_OUT)) - 5 + 100 * (c.Y > 70), self.trim, 1.3, 1.6, 0.15)
        c.cord([(ARM_OUT, 0), (ARM_OUT, 70)], 1.2, self.thread, 3.0, 0.3)
        for y in (70, 104):
            c.patch(c.band(y, y + 7), self.trim, 1.3, 1.6, 0.15)
            c.stitch([(0.1, y + 3.5), (255.9, y + 3.5)], self.thread)


class Iron(Design):
    """Forge shirt: madder wool under a smith's leather bib, sleeves tied up, the hem singed."""
    seed = 2
    cloth, second, trim, thread, leather, metal = "#66332B", "#48423C", "#48241D", "#C8A888", "#4A382C", "#8A8C90"

    def stuff(self, c, leg=False):
        return c.grain(1.5, 0.20, 0.06)

    def front(self, c):
        bib = lambda k: [(FRONT - 40 + k, 12 + k), (FRONT + 40 - k, 12 + k), (FRONT + 46 - k, 44), (FRONT + 60 - k, 60 + k), (FRONT + 60 - k, 140), (FRONT - 60 + k, 140), (FRONT - 60 + k, 60 + k), (FRONT - 46 + k, 44)]
        c.patch(c.poly(bib(0)), self.leather, 2.0, 2.6)
        c.stitch(bib(3)[:4], self.thread).stitch(bib(3)[5:] + bib(3)[:1], self.thread)
        inside = smooth(0, -4, c.poly(bib(0)))
        c.C *= (1 + inside * 0.16 * c.noise(18))[..., None]
        for x, y, r in ((44, 74, 5), (78, 58, 3.6), (88, 98, 5.5), (56, 112, 4), (70, 86, 2.4), (36, 100, 2.6)):   # spark burns
            d = np.hypot(c.dx(x), c.Y - y) + 0.9 * c.noise(4)
            c.C *= (1 - 0.55 * smooth(r, r * 0.3, d))[..., None]
            c.H -= 0.5 * smooth(r, r * 0.3, d)
        for s in (-1, 1):                                                          # straps over the shoulders, crossed behind
            c.patch(np.maximum(c.path([(FRONT + s * 36, -4), (FRONT + s * 36, 16)])[0] - 5, -99), self.leather, 1.7, 1.8)
            c.button(FRONT + s * 36, 17, 3.0, self.metal, 0.5)
            c.patch(c.path([(BACK + s * 40, -4), (BACK - s * 62, 92)])[0] - 5, self.leather, 1.7, 1.8)
        c.patch(c.band(88, 97), self.leather, 1.8, 2)
        c.stitch([(0.1, 90), (383.9, 90)], self.thread)
        c.patch(c.box(BACK - 7, 86, BACK + 7, 99, 2), self.metal, 1.5, 1.4, 0.5)
        c.patch(c.box(BACK - 4, 89, BACK + 4, 96, 1), self.leather, 0.3, 1)

    def arm(self, c):
        c.patch(c.band(60, 75) + 0.8 * c.noise(16, 5), "#743C32", 2.4, 4)           # the sleeve rolled up thick
        c.groove(np.abs(c.Y - 66 - 1.2 * c.noise(20)), 0.8, 1.0)
        self.wraps(c, 75, CUFF + 2, "#9A8A74", 6.8, 4.0)
        c.cord([(ARM_OUT, 48), (ARM_OUT, 60)], 1.8, self.leather, 0)
        c.button(ARM_OUT, 47, 2.6, self.metal, 0.5)

    def cuff(self, c, h=11):
        return c

    def shin(self, c):
        c.patch(c.box(ARM_F - 26, 36, ARM_F + 26, 84, 4), "#5C544A", 1.6, 2.4).wear(ARM_F, 58, 15, 12, "#8A8070", 0.5)   # doubled knees
        a, b, y0, y1 = ARM_F - 23, ARM_F + 23, 39, 81
        c.stitch([(a, y0), (b, y0), (b, y1), (a, y1), (a, y0)], self.thread)
        for y in (90, 101):
            c.patch(c.band(y, y + 5.5), self.leather, 1.4, 1.6)
            c.button(ARM_OUT, y + 2.7, 2.4, self.metal, 0.5)


def knit(c, y0, y1, size=4.6, deep=1.1):
    """Stocking stitch: columns of little braided loops."""
    m = smooth(0.4, -0.4, c.band(y0, y1))
    x = (c.X % size) / size - 0.5
    row = ((c.Y - np.abs(x) * size * 0.9) % (size * 0.72)) / (size * 0.72)
    loop = np.clip(1 - np.abs(np.abs(x) - 0.24) / 0.24, 0, 1) ** 0.6 * np.clip(1 - (2 * row - 1) ** 2, 0, 1) ** 0.6
    c.H += m * deep * loop
    c.C *= (1 - 0.30 * m * (1 - loop))[..., None]
    return c


def fleece(c, sd, colour, thick=2.6):
    """Curled wool standing out of an edge."""
    sd = sd + 1.3 * c.noise(5)
    c.patch(sd, colour, thick, 4, print_=0.2)
    m = smooth(0.3, -0.5, sd)
    curl = c.noise(4.0)
    c.H += m * 1.3 * np.clip(1 - np.abs(curl) * 1.4, 0, 1)
    c.C *= (1 - 0.20 * m * np.clip(np.abs(curl) - 0.35, 0, 1))[..., None]
    return c


class ColdIron(Design):
    """Frostwool: thick grey-white knitting with a band of blue ward nails, fleece at neck and wrist."""
    seed = 3
    cloth, second, trim, thread, leather, metal = "#B8B4A8", "#5E6670", "#E4DFD0", "#4A6484", "#4E4238", "#7E8894"

    def stuff(self, c, leg=False):
        if c.wrap:
            knit(c, -2, 130)
        return c.grain(0.9, 0.08)

    def nails(self, c, y, colour):
        """A knitted band of wedge nails, points down, between two lines."""
        x = (c.X % 16) - 8
        nail = np.maximum(np.abs(x) - 4.4 * np.clip((y + 8 - c.Y) / 15, 0, 1), np.abs(c.Y - y) - 8)
        c.dye(0.92 * smooth(0.6, -0.4, nail), colour)
        for k in (-13, -10.4, 10.4, 13):
            c.dye(0.85 * smooth(0.9, 0.3, np.abs(c.Y - y - k)), colour)
        half = ((c.X + 8) % 16) - 8
        return c.dye(0.85 * smooth(1.6, 0.9, np.abs(half) + np.abs(c.Y - y + 4)), colour)

    def front(self, c):
        self.nails(c, 36, self.thread)
        for m in (FRONT, BACK):                                                    # a cable each side of the middle
            for s in (-1, 1):
                for ph in (0, np.pi):
                    pts = [(m + s * 30 + 5 * np.sin(y * 0.24 + ph), y) for y in np.arange(54, 112, 2.0)]
                    c.cord(pts, 2.6, self.cloth, 4.2, 0)
        c.patch(c.band(110, 132), "#A6A296", 1.6, 2)
        t = (c.X % 5.333) / 5.333
        c.H += 1.2 * np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1)) * smooth(111, 113, c.Y)
        c.C *= (1 - 0.25 * np.exp(-(np.minimum(t, 1 - t) / 0.12) ** 2) * smooth(111, 113, c.Y))[..., None]

    def collar(self, c):
        return fleece(c, c.band(-9, 11), self.trim)

    def neck(self):
        c = self.stuff(self.new(128, 64, None, 2, False))
        c.grain(1.2, 0.2)
        fleece(c, c.disc(64, 32, 52, 42), self.trim)
        c.patch(c.disc(64, 32, 36, 28), self.dark(self.trim, 0.4), 0.0, 1, print_=0.1, line=0)
        return c

    def arm(self, c):
        self.nails(c, 26, self.thread)
        for ph in (0, np.pi):
            c.cord([(ARM_OUT + 5 * np.sin(y * 0.24 + ph), y) for y in np.arange(44, 98, 2.0)], 2.6, self.cloth, 4.2, 0)

    def cuff(self, c):
        return fleece(c, c.band(CUFF - 13, CUFF + 8), self.trim)

    def shin(self, c):
        self.wraps(c, 64, ANKLE, "#C6C0B0", 8.0, 5.0)
        for y0, y1 in ((64, 88), (88, 112)):
            c.cord([(0, y0), (64, y1), (128, y0), (192, y1), (256, y0)], 1.7, self.leather, 0)
            c.cord([(0, y1), (64, y0), (128, y1), (192, y0), (256, y1)], 1.7, self.leather, 0)
        fleece(c, c.band(58, 67), self.trim, 2.0)

    def shoe(self, c):
        super().shoe(c)
        return fleece(c, c.band(ANKLE - 5, ANKLE + 4), self.trim, 2.0)


class Crimson(Design):
    """Near-black silk gambeson, sewn in long drops like cooled metal, laced with dark red cord."""
    seed = 6
    cloth, second, trim, thread, leather, metal = "#393137", "#2E282C", "#54202A", "#9A3A42", "#2A2022", "#A84A50"

    def body(self, c):
        c.grain(1.0, 0.07)
        k = np.floor(c.X / 12)
        foot = 60 + 30 * (np.sin(k * 12.9898) * 43758.5453 % 1) + 24 * (k % 2)      # every drop ends at its own height
        t = (c.X % 12) / 12
        body = np.where(c.Y < foot, 1.0, np.clip(1 - ((c.Y - foot) / 8) ** 2, 0, 1))
        c.H += 2.4 * np.sqrt(np.clip(body - (2 * t - 1) ** 2, 0, 1))
        rim = np.abs((2 * t - 1) ** 2 - body)
        c.C *= (1 - 0.35 * np.exp(-(rim / 0.10) ** 2) * (c.Y < foot + 8))[..., None]

    def front(self, c):
        c.patch(c.box(FRONT - 8, -6, FRONT + 8, 140, 1), self.trim, 1.2, 2)
        for s in (-1, 1):
            c.patch(c.path([(FRONT + s * 11, 0), (FRONT + s * 11, 128)])[0] - 3.4, self.leather, 1.8, 1.8, 0.2)
        for y in range(16, 118, 11):
            c.cord([(FRONT - 11, y), (FRONT + 11, y + 6)], 1.3, self.thread, 3.0)
            c.cord([(FRONT + 11, y), (FRONT - 11, y + 6)], 1.3, self.thread, 3.0)
            for s in (-1, 1):
                c.button(FRONT + s * 11, y, 1.9, self.metal)
                c.button(FRONT + s * 11, y + 6, 1.9, self.metal)
        c.patch(c.band(90, 97) + 60 * (np.abs(c.dx(FRONT)) < 15), self.trim, 1.6, 2)
        c.stitch([(FRONT + 16, 93.5), (FRONT + 368, 93.5)], self.thread)

    def sleeve(self):
        c = self.new(256, k=4).grain(1.0, 0.07)
        tiers = []
        for y0, y1, shift in ((0, 36, 0), (30, 74, 8), (68, 124, 0)):                # three tiers of drops, each lapping the next
            t = ((c.X + shift) % 16) / 16
            sd = np.maximum(np.maximum(y0 - c.Y, -99), (c.Y - y1 + 14 * (2 * t - 1) ** 2) * 0.8)
            tiers.append((sd, t))
        for sd, t in tiers[::-1]:
            c.patch(sd, self.cloth, 1.6, 2.4, 0.12, print_=0.0)
            m = smooth(0.2, -0.4, sd)
            c.H += m * 1.7 * np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1))
            c.C *= (1 - 0.30 * m * np.exp(-(np.minimum(t, 1 - t) / 0.05) ** 2))[..., None]
        self.cuff(c)
        return c

    def stuff(self, c, leg=False):
        c.grain(1.0, 0.07)
        if leg and c.w == 256:                                                     # the same drops down the thigh
            k = np.floor(c.X / 12.8)
            foot = 34 + 22 * (np.sin(k * 7.13) * 43758.5453 % 1) + 8 * (k % 2)
            t = (c.X % 12.8) / 12.8
            body = np.where(c.Y < foot, 1.0, np.clip(1 - ((c.Y - foot) / 8) ** 2, 0, 1))
            c.H += 2.2 * np.sqrt(np.clip(body - (2 * t - 1) ** 2, 0, 1))
            c.C *= (1 - 0.35 * np.exp(-(((2 * t - 1) ** 2 - body) / 0.10) ** 2) * (c.Y < foot + 8))[..., None]
        return c

    def shin(self, c):
        for y in (78,):
            c.patch(c.band(y, y + 7), self.trim, 1.5, 1.8)
            c.stitch([(0.1, y + 3.5), (255.9, y + 3.5)], self.thread)
        for y in range(34, 74, 10):
            c.cord([(ARM_OUT - 6, y), (ARM_OUT + 6, y + 5)], 1.2, self.thread, 3.0)
            c.cord([(ARM_OUT + 6, y), (ARM_OUT - 6, y + 5)], 1.2, self.thread, 3.0)


class Mithral(Design):
    """Leafstitch: pale sage linen, shoulders of overlapping stitched leaves, a vine down the sleeve."""
    seed = 7
    cloth, second, trim, thread, leather, metal = "#93A084", "#66705C", "#5A7058", "#D4DEC4", "#5A4A38", "#B8C8C0"

    def leaves(self, c, rows, size=16, tall=17, x0=0.0, wave=None):
        """Rows of leaves lying like shingles, the top row last."""
        for r in range(rows - 1, -1, -1):
            x = ((c.X + x0 + (r % 2) * size / 2) % size) / size * 2 - 1
            y = c.Y - r * tall * 0.62 - (wave if wave is not None else 0)
            tip = tall * 1.1 * (1 - np.abs(x) ** 1.5)
            sd = np.maximum((y - tip) * 0.62, -y - 40)
            shade = np.array([0.62, 0.68, 0.54]) * (0.86 + 0.09 * (r % 3)) * 0.92
            c.patch(sd, tuple(shade), 1.3, 2.2, print_=0.0)
            m = smooth(0.2, -0.6, sd)
            c.H -= m * 0.7 * np.exp(-(x * size / 2 / 0.8) ** 2)
            c.H += m * 0.35 * np.sin((y - np.abs(x) * 7) * 1.5)
            c.dye(0.55 * m * smooth(1.6, 0.8, -sd), self.thread)

    def front(self, c):
        self.leaves(c, 4, 16, 17, 0, 5 * np.cos(2 * np.pi * (c.X - 64) / 192))
        c.patch(c.band(86, 94), self.trim, 1.5, 2)
        pts = [(x, 90 + 1.6 * np.sin(x * 2 * np.pi / 16)) for x in np.arange(0, 385, 2.0)]
        c.cord(pts, 0.9, self.thread, 0)
        for x in range(4, 384, 16):
            for s in (-1, 1):
                c.patch(c.path([(x + 4 * s, 90), (x + 4 * s + 2.4, 90 - 2.6 * s)])[0] - 1.0, self.thread, 0.6, 0.8)
        c.patch(c.band(120, 132), self.trim, 1.3, 2).stitch([(0.1, 123), (383.9, 123)], self.thread)

    def arm(self, c):
        self.leaves(c, 3, 16, 16)
        vine = [(ARM_OUT + 6 * np.sin(y * 0.16), y) for y in np.arange(44, 99, 2.0)]
        c.cord(vine, 1.0, self.thread, 0)
        for k, y in enumerate(range(48, 98, 7)):
            x, s = ARM_OUT + 6 * np.sin(y * 0.16), 1 if k % 2 else -1
            c.patch(c.poly([(x, y), (x + s * 4, y - 4.6), (x + s * 10, y - 5), (x + s * 6.5, y + 0.5)]), self.trim, 0.8, 1.4)

    def shin(self, c):
        for x0 in (ARM_F, ARM_B):                                                  # a leaf stitched over the knee and behind it
            leaf = [(x0, 78), (x0 - 15, 64), (x0 - 17, 50), (x0, 36), (x0 + 17, 50), (x0 + 15, 64)]
            c.patch(c.poly(leaf), self.trim, 1.6, 2.6)
            c.cord([(x0, 38), (x0, 76)], 0.9, self.thread, 0)
            for y in (48, 56, 64):
                for s in (-1, 1):
                    c.stitch([(x0, y + 5), (x0 + s * 11, y - 2)], self.thread, 3.4, 2.4, 0.7)
        vine = [(ARM_OUT + 6 * np.sin(y * 0.16), y) for y in np.arange(4, 62, 2.0)]
        c.cord(vine, 1.0, self.thread, 0)
        for k, y in enumerate(range(8, 60, 7)):
            x, s = ARM_OUT + 6 * np.sin(y * 0.16), 1 if k % 2 else -1
            c.patch(c.poly([(x, y), (x + s * 4, y - 4.6), (x + s * 10, y - 5), (x + s * 6.5, y + 0.5)]), self.cloth, 0.8, 1.4)
        self.wraps(c, 70, ANKLE, "#A8B098", 7.5, 5.0)
        c.patch(c.band(65, 71), self.trim, 1.4, 1.8).stitch([(0.1, 68), (255.9, 68)], self.thread)


class Adamantine(Design):
    """Delver's hide: earth-brown leather in a few heavy panels, sewn with thong and closed with stone toggles."""
    seed = 8
    cloth, second, trim, thread, leather, metal = "#5E4630", "#4A3A2C", "#3E2E20", "#B49A72", "#3A2A1E", "#8A8780"

    def stuff(self, c, leg=False):
        c.grain(2.2, 0.26, 0.05)
        crack = c.noise(7)
        c.H -= 0.5 * np.clip(1 - np.abs(crack) * 7, 0, 1)
        return c

    def thong(self, c, points):
        c.groove(c.path(points)[0], 1.2, 1.6)
        (ax, ay), (bx, by) = points[0], points[-1]
        n = max(2, int(np.hypot(bx - ax, by - ay) / 8))
        ux, uy = (bx - ax), (by - ay)
        size = np.hypot(ux, uy)
        for k in range(n):
            t = (k + 0.5) / n
            x, y = ax + ux * t, ay + uy * t
            px, py = -uy / size * 4.4, ux / size * 4.4
            c.cord([(x - px, y - py), (x + px + ux / size * 2, y + py + uy / size * 2)], 1.2, self.thread, 0)
        return c

    def front(self, c):
        for m in (FRONT, BACK):
            c.patch(c.poly([(m - 62, -9), (m + 62, -9), (m + 62, 26), (m + 34, 38), (m - 34, 38), (m - 62, 26)]), "#6E5238", 2.2, 3)
            self.thong(c, [(m - 34, 38), (m + 34, 38)])
        for x in (LEFT, RIGHT):
            self.thong(c, [(x, 14), (x, 122)])
        c.patch(c.box(FRONT - 9, -5, FRONT + 9, 140, 1), "#50392A", 1.8, 2.4)
        for y in (20, 42, 64, 108):
            c.cord([(FRONT - 15, y), (FRONT + 15, y)], 1.4, self.thread, 3.0)
            c.patch(c.box(FRONT - 7, y - 3.4, FRONT + 7, y + 3.4, 3), self.metal, 2.2, 3, 0.1)
        c.patch(c.band(82, 95), self.leather, 2.2, 2.6)
        c.stitch([(0.1, 85), (383.9, 85)], self.thread, 7, 4.4, 1.1).stitch([(0.1, 92), (383.9, 92)], self.thread, 7, 4.4, 1.1)
        c.patch(c.box(FRONT - 11, 79, FRONT + 11, 98, 3), self.metal, 2.2, 3, 0.15)
        c.patch(c.box(FRONT - 6, 84, FRONT + 6, 93, 1.5), self.leather, 0.2, 1, print_=0.0)

    def arm(self, c):
        c.patch(c.band(-9, 40) + 3 * np.cos(2 * np.pi * (c.X - ARM_OUT) / 128), "#6E5238", 2.2, 3)
        self.thong(c, [(ARM_OUT, 4), (ARM_OUT, 36)])
        self.thong(c, [(ARM_IN, 48), (ARM_IN, 96)])
        c.patch(c.box(ARM_B - 20, 46, ARM_B + 20, 72, 6), "#6E5238", 2.0, 3).wear(ARM_B, 58, 12, 8, "#A08058", 0.4)

    def shin(self, c):
        c.patch(c.poly([(ARM_F - 24, 40), (ARM_F + 24, 40), (ARM_F + 24, 66), (ARM_F, 78), (ARM_F - 24, 66)]), "#6E5238", 2.2, 3).wear(ARM_F, 56, 14, 9, "#A08058", 0.4)
        self.thong(c, [(ARM_OUT, 4), (ARM_OUT, 76)])
        for y in (82, 98):
            c.patch(c.band(y, y + 8), self.leather, 1.8, 2.2)
            c.patch(c.box(ARM_OUT - 6, y - 0.5, ARM_OUT + 6, y + 8.5, 2.5), self.metal, 1.8, 2.4, 0.1)


class Silver(Design):
    """Night watch: black velvet, the moon's phases down the front in pale silk, crescent seams on the sleeve."""
    seed = 9
    cloth, second, trim, thread, leather, metal = "#2E2E36", "#26262C", "#8E929C", "#D0D4DC", "#2A2628", "#C8CCD6"

    def body(self, c):
        c.grain(0.9, 0.06, 0.04).folds(1.1, 10, 80)

    def moon(self, c, x, y, r, phase, colour=None):
        """phase -1..1: how far the shadow has slid across; 0 = full, 1 or -1 = new."""
        disc = c.disc(x, y, r)
        lit = np.maximum(disc, -c.disc(x + np.sign(phase) * 2 * r * (1 - abs(phase)) , y, r)) if phase else disc
        c.groove(np.abs(disc + 0.4), 0.8, 0.5, 0.0)
        c.dye(smooth(0.9, 0.2, np.abs(disc + 0.4)) * 0.8, self.trim)
        m = smooth(0.3, -0.3, lit + 1.0)
        c.H += 0.9 * m
        return c.dye(m, colour or self.thread, 0.15)

    def front(self, c):
        for m in (FRONT, BACK):
            for y, r, ph in ((24, 4.0, 0.75), (37, 5.0, 0.45), (54, 8.0, 0), (71, 5.0, -0.45), (84, 4.0, -0.75)):
                self.moon(c, m, y, r, ph)
            for s in (-1, 1):                                                      # piping beside the moons
                pts = [(m + s * 17, 8), (m + s * 17, 98)]
                c.cord(pts, 1.1, self.trim, 0, 0.25)
        c.patch(c.band(97, 104), self.trim, 1.5, 2, 0.15)
        c.stitch([(0.1, 100.5), (383.9, 100.5)], self.cloth)
        rng = np.random.default_rng(5)
        for _ in range(46):                                                        # a few stitched stars on the flanks
            x, y = rng.uniform(0, 384), rng.uniform(16, 92)
            if min(abs(x - FRONT), abs(x - BACK)) > 34:
                c.dye(smooth(0.9, 0.3, np.minimum(np.abs(c.dx(x)) * 3 + np.abs(c.Y - y), np.abs(c.dx(x)) + np.abs(c.Y - y) * 3) - 0.8) * 0.9, self.thread)

    def arm(self, c):
        for k, y in enumerate((20, 38, 78)):
            pts = [(x, y + 7 * np.cos(2 * np.pi * (x - ARM_OUT) / 256)) for x in np.arange(0, 257, 4.0)]
            c.cord(pts, 1.1, self.trim, 0, 0.25)
        self.moon(c, ARM_OUT, 14, 6, 0.4)

    def shin(self, c):
        for y in (24, 40, 92):
            c.cord([(x, y + 7 * np.cos(2 * np.pi * (x - ARM_OUT) / 256)) for x in np.arange(0, 257, 4.0)], 1.1, self.trim, 0, 0.25)
        c.patch(np.abs(c.dx(ARM_OUT)) - 6 + 100 * (c.Y > 76), self.cloth, 1.2, 1.8)
        for s in (-6, 6):
            c.cord([(ARM_OUT + s, 0), (ARM_OUT + s, 74)], 1.1, self.trim, 0, 0.25)
        for y, ph in ((14, 0.75), (28, 0.4), (42, 0), (56, -0.4), (70, -0.75)):
            self.moon(c, ARM_OUT, y, 3.6, ph)
        for y in (78, 104):
            c.patch(c.band(y, y + 6), self.trim, 1.4, 1.8, 0.15).stitch([(0.1, y + 3), (255.9, y + 3)], self.cloth)


class Platinum(Design):
    """Court silk in plum, padded in raised scales, crossed at the breast and piped with pale cord."""
    seed = 11
    cloth, second, trim, thread, leather, metal = "#5A3A58", "#40304A", "#C8C2CC", "#E2DCE4", "#3A2A34", "#D8D4DC"

    def scales(self, c, size=14, tall=11, where=1.0):
        row = np.floor(c.Y / (tall / 2))
        x = ((c.X + (row % 2) * size / 2) % size) / size * 2 - 1
        y = (c.Y / (tall / 2)) % 1
        arc = np.sqrt(np.clip(1 - x * x, 0, 1))
        upper = y < arc * 1.0
        d = np.where(upper, y / np.maximum(arc, 0.05), 0)
        c.H += where * (1.9 * np.where(upper, d ** 1.4, 0.0))
        c.C *= (1 - where * 0.30 * np.where(upper, np.exp(-(d / 0.35) ** 2), 1))[..., None]
        return c

    def body(self, c):
        self.scales(c.grain(0.8, 0.05, 0.04))
        c.G += 0.10

    def front(self, c):
        edge = [(FRONT + 34, 0), (FRONT + 30, 12), (FRONT - 34, 88)]
        c.patch(c.path(edge)[0] - 5.5, self.second, 1.6, 2)
        for o in (-5, 5):
            c.cord([(x + o * 0.8, y + o * 0.6) for x, y in edge], 1.2, self.trim, 3.0, 0.3)
        c.patch(c.path([(FRONT - 34, 0), (FRONT - 30, 12), (FRONT - 12, 32)])[0] - 5.5, self.second, 1.6, 2)
        c.cord([(FRONT - 30, 0), (FRONT - 26, 11), (FRONT - 8, 30)], 1.2, self.trim, 3.0, 0.3)
        c.patch(c.band(86, 101), self.second, 1.9, 2.4)
        for y in (87, 100):
            c.cord([(0, y), (384, y)], 1.2, self.trim, 3.0, 0.3)
        t = (c.X % 16) - 8
        dia = np.abs(t) / 5 + np.abs(c.Y - 93.5) / 4 - 1
        c.dye(smooth(0.12, -0.12, np.abs(dia) - 0.16) * 0.85, self.trim, 0.2)
        c.patch(c.band(122, 132), self.second, 1.4, 2)
        c.cord([(0, 122), (384, 122)], 1.2, self.trim, 3.0, 0.3)

    def sleeve(self):
        c = self.new(256, k=4).grain(0.8, 0.05, 0.04)
        self.scales(c, where=smooth(56, 54, c.Y))
        c.G += 0.10
        c.folds(0.9, 8, 40)
        c.cord([(0, 55), (256, 55)], 1.4, self.trim, 3.0, 0.3)
        self.cuff(c)
        return c

    def cuff(self, c):
        c.patch(c.band(CUFF - 15, CUFF + 4), self.second, 1.6, 2)
        c.cord([(0, CUFF - 15), (256, CUFF - 15)], 1.2, self.trim, 3.0, 0.3)
        t = (c.X % 16) - 8
        dia = np.abs(t) / 5 + np.abs(c.Y - CUFF + 6.5) / 4 - 1
        return c.dye(smooth(0.12, -0.12, np.abs(dia) - 0.16) * 0.85, self.trim, 0.2)

    def collar(self, c):
        c.patch(c.band(-4, 8) + 40 * (np.abs(c.dx(FRONT)) < 30), self.second, 1.6, 2)
        return c

    def shin(self, c):
        self.scales(c, where=smooth(40, 38, c.Y))
        c.cord([(0, 39), (256, 39)], 1.1, self.trim, 3.0, 0.3)
        c.patch(np.abs(c.dx(ARM_OUT)) - 6 + 100 * (c.Y > 76), self.cloth, 1.4, 1.8)
        for o in (-6, 6):
            c.cord([(ARM_OUT + o, 0), (ARM_OUT + o, 76)], 1.1, self.trim, 3.0, 0.3)
        c.patch(c.band(76, 84), self.cloth, 1.5, 2)
        for y in (76, 84):
            c.cord([(0, y), (256, y)], 1.1, self.trim, 3.0, 0.3)


class Hunter(Design):
    """Tracker's wool: moss-grey homespun with a fur collar, leather shoulders, horn toggles and buckskin legs."""
    seed = 12
    cloth, second, trim, thread, leather, metal = "#5E6250", "#7A5E40", "#4A3A2C", "#C0AE88", "#4E3A2A", "#C8B68E"

    def stuff(self, c, leg=False):
        return c.grain(1.8 if leg else 1.3, 0.20, 0.06)

    def fur(self, c, sd, colour="#8A8074"):
        sd = sd + 2.2 * np.clip(c.noise(3.0, 9), -1, 1)
        c.patch(sd, colour, 2.6, 4, print_=0.1)
        m = smooth(0.3, -0.5, sd)
        hair = c.noise(2.0, 11)
        c.H += m * 1.1 * hair
        c.C *= (1 + 0.22 * m * hair)[..., None]
        return c

    def front(self, c):
        c.seam([(FRONT + 8, 8), (FRONT + 8, 128)], self.thread)
        for y in (28, 48, 68, 112):
            c.cord([(FRONT - 8, y), (FRONT + 20, y)], 1.2, self.leather, 0)
            c.patch(c.path([(FRONT + 6, y - 4), (FRONT + 9, y + 4)])[0] - 2.3, self.metal, 1.9, 2.3, 0.15)
        c.patch(c.path([(FRONT - 62, 18), (FRONT + 20, 88)])[0] - 4.2, self.leather, 1.8, 2)      # game strap
        c.patch(c.path([(BACK + 62, 18), (BACK - 40, 88)])[0] - 4.2, self.leather, 1.8, 2)
        c.patch(c.band(86, 95), self.leather, 1.8, 2)
        c.stitch([(0.1, 88), (383.9, 88)], self.thread)
        c.patch(c.box(FRONT - 9, 83, FRONT + 4, 98, 2), "#8E8C84", 1.6, 1.5, 0.5)
        c.patch(c.box(FRONT - 5.5, 86.5, FRONT + 0.5, 94.5, 1), self.leather, 0.3, 1)

    def collar(self, c):
        return self.fur(c, c.band(-9, 13))

    def neck(self):
        c = self.stuff(self.new(128, 64, None, 2, False))
        self.fur(c, c.disc(64, 32, 54, 44))
        c.patch(c.disc(64, 32, 36, 28), self.dark(self.trim, 0.5), 0.0, 1, print_=0.1, line=0)
        return c

    def cap(self):
        c = self.new(64, 64, self.leather, 3, False).grain(1.0, 0.14)
        c.seam([(32, 0), (32, 64)], self.thread)
        return c

    def arm(self, c):
        foot = c.Y - 30 - 8 * np.cos(2 * np.pi * (c.X - ARM_OUT) / 256)
        c.patch(foot, self.leather, 1.8, 2.4)
        c.stitch([(x, 27.4 + 8 * np.cos(2 * np.pi * (x - ARM_OUT) / 256)) for x in np.arange(0, 257, 6.0)], self.thread)
        self.wraps(c, 72, 100, "#6E5A42", 7, 4.0)
        c.cord([(0, 72), (128, 74), (256, 72)], 1.4, self.leather, 3.2)

    def cuff(self, c):
        return self.fur(c, c.band(CUFF - 10, CUFF + 8))

    def shin(self, c):
        rng = np.random.default_rng(3)
        for y in np.arange(4, 74, 3.4):                                            # fringe down the outer seam
            c.patch(c.path([(ARM_OUT, y), (ARM_OUT + 8 + rng.uniform(-1, 2), y + 7 + rng.uniform(-1, 2))])[0] - 1.0, "#8E7050", 1.0, 1.0)
        c.patch(c.box(ARM_F - 22, 42, ARM_F + 22, 72, 7), "#5E4632", 1.7, 2.6).wear(ARM_F, 57, 13, 8, "#A08058", 0.4)
        self.wraps(c, 82, ANKLE, "#7E7460", 7.0, 5.0)
        self.fur(c, c.band(74, 84))


DESIGNS = {"Copper": Copper, "Iron": Iron, "ColdIron": ColdIron, "Steel": Steel, "Obsidian": Obsidian, "Crimson": Crimson,
           "Mithral": Mithral, "Adamantine": Adamantine, "Silver": Silver, "Gold": Gold, "Platinum": Platinum, "Hunter": Hunter}


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[2:] or DESIGNS:
        shirt, legs = DESIGNS[name]().sheets()
        shirt.save(out / f"{name}Shirt.png")
        legs.save(out / f"{name}Legs.png")


if __name__ == "__main__":
    main()

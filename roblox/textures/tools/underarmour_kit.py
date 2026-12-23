"""Paints cloth with real relief: folds, padding, seams, cords and patches laid on a height field, then lit and scaled down.
Dependencies: numpy, scipy, Pillow. Layout: Roblox classic clothing template, 585 x 559 (64 px a stud).
Public API: Cloth (one wrap of the body or a top face), compose(torso, sleeve, leg, ...) -> (shirt sheet, pants sheet).

Sizes are template pixels. A wrap runs front, left, back, right without a break: the middle of the front is x = 64 on the
torso (width 384) and x = 32 on a limb (width 256). Limbs are drawn as the RIGHT one; compose() mirrors the left."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

from paint_body_cloth import H, LIMB_L, LIMB_R, LIMB_WRAP, TORSO, TORSO_WRAP, W, bleed

K = 4  # drawn at four times the size
LIGHT = np.array([-0.42, -0.62, 0.66])


def rgb(colour):
    if isinstance(colour, str):
        colour = tuple(int(colour[k:k + 2], 16) / 255 for k in (1, 3, 5))
    return np.array(colour, float)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Cloth:
    def __init__(self, w, h, colour, seed=1, wrap=True, sag=0.0):
        """sag: how far bands dip in the middle of a limb's front and back, so they run round it instead of straight across."""
        self.w, self.h, self.wrap = w, h, wrap
        self.rng = np.random.default_rng(seed)
        self.Y, self.X = (np.mgrid[0:h * K, 0:w * K] + 0.5) / K
        shape = self.X.shape
        self.C = np.broadcast_to(rgb(colour), shape + (3,)).copy()
        self.H, self.G, self.A = np.zeros(shape), np.full(shape, 0.0), np.ones(shape)
        self.limb = bool(sag)
        if sag:
            u = (self.X % 64) / 32 - 1
            self.Y = self.Y - sag * np.where((self.X // 64) % 2 == 0, 1 - u * u, 0)

    # ---- fields
    def noise(self, cx, cy=None):
        """Smooth noise, about -1..1, with features cx wide and cy tall; it meets itself round the wrap."""
        cy = cy or cx
        f = max(1, int(min(cx, cy) * K / 6))
        grid = self.rng.standard_normal((self.H.shape[0] // f + 1, self.H.shape[1] // f))
        n = gaussian_filter(grid, (cy * K / f / 2.2, cx * K / f / 2.2), mode=("reflect", "wrap" if self.wrap else "reflect"))
        n = np.repeat(np.repeat(n, f, 0), f, 1)[:self.H.shape[0], :self.H.shape[1]]
        n = np.pad(n, ((0, 0), (0, self.H.shape[1] - n.shape[1])), mode="wrap")
        return gaussian_filter(n, f / 2, mode="nearest") / (n.std() * 2 + 1e-9)

    def dx(self, x):
        d = self.X - x
        return (d + self.w / 2) % self.w - self.w / 2 if self.wrap else d

    def box(self, x0, y0, x1, y1, r=2.0):
        """Signed distance to a rounded box, negative inside."""
        qx = np.abs(self.dx((x0 + x1) / 2)) - (x1 - x0) / 2 + r
        qy = np.abs(self.Y - (y0 + y1) / 2) - (y1 - y0) / 2 + r
        return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r

    def band(self, y0, y1):
        return np.maximum(y0 - self.Y, self.Y - y1)

    def disc(self, x, y, r, ry=None):
        return (np.hypot(self.dx(x) / r, (self.Y - y) / (ry or r)) - 1) * min(r, ry or r)

    def poly(self, points):
        """Signed distance to a polygon (closed), negative inside."""
        n, inside = len(points), np.zeros(self.H.shape, bool)
        ref = points[0][0]
        x = self.dx(ref) + ref
        best = np.full(self.H.shape, 1e9)
        for i in range(n):
            (ax, ay), (bx, by) = points[i], points[(i + 1) % n]
            ex, ey = bx - ax, by - ay
            t = np.clip(((x - ax) * ex + (self.Y - ay) * ey) / (ex * ex + ey * ey + 1e-9), 0, 1)
            best = np.minimum(best, np.hypot(x - ax - t * ex, self.Y - ay - t * ey))
            if ay != by:
                inside ^= ((ay > self.Y) != (by > self.Y)) & (x < ex * (self.Y - ay) / ey + ax)
        return np.where(inside, -best, best)

    def path(self, points):
        """(distance to a line, how far along it)."""
        best, along, run = np.full(self.H.shape, 1e9), np.zeros(self.H.shape), 0.0
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            x = self.dx((ax + bx) / 2) + (ax + bx) / 2
            ex, ey = bx - ax, by - ay
            size = np.hypot(ex, ey)
            t = np.clip(((x - ax) * ex + (self.Y - ay) * ey) / (size ** 2 + 1e-9), 0, 1)
            d = np.hypot(x - ax - t * ex, self.Y - ay - t * ey)
            along = np.where(d < best, run + t * size, along)
            best = np.minimum(best, d)
            run += size
        return best, along

    # ---- marks
    def dye(self, mask, colour, gloss=None):
        self.C = self.C * (1 - mask[..., None]) + rgb(colour) * mask[..., None]
        if gloss is not None:
            self.G = self.G * (1 - mask) + gloss * mask
        return self

    def lift(self, dh):
        self.H = self.H + dh
        return self

    def patch(self, sd, colour, thick=1.4, edge=1.6, gloss=0.0, print_=0.55, line=0.55):
        """A piece laid on top: its own colour, a rounded edge and a dark line where it meets the cloth below."""
        shade = np.exp(-(np.maximum(sd, 0) / 1.3) ** 2) * (sd > 0) * line
        self.C *= (1 - 0.6 * shade)[..., None]
        m = smooth(0.35, -0.35, sd)
        rise = thick * np.sqrt(np.clip(1 - (1 - np.clip(-sd / edge, 0, 1)) ** 2, 0, 1))
        self.H = np.where(sd < 0.2, self.H * print_ + rise, self.H)
        return self.dye(m, colour, gloss)

    def cut(self, sd):
        """Takes the cloth away: the skin, or what lies under it, shows."""
        self.A *= smooth(-0.3, 0.3, sd)
        return self

    def part(self, amount=1.0):
        """Two legs side by side: shadow gathers along their inner edges (x = 64 and 128), and between them."""
        x = self.X
        near = np.where(x < 64, 64 - x, np.where(x > 128, x - 128, 0))
        self.C *= (1 - amount * (0.62 * np.exp(-(near / 3.0) ** 1.5) + 0.25 * np.exp(-(near / 11) ** 2)) * ((x < 64) | ((x > 128) & (x < 192))) - amount * 0.45 * ((x >= 64) & (x <= 128)))[..., None]
        return self

    def groove(self, d, width=0.9, depth=0.8, dark=0.30):
        g = np.exp(-(d / width) ** 2)
        self.H -= depth * g
        self.C *= (1 - dark * g)[..., None]
        return self

    def stitch(self, points, colour, gap=4.2, long=2.6, thick=0.85, rise=0.7):
        d, s = self.path(points)
        m = smooth(thick + 0.35, thick - 0.25, d) * smooth(0.0, 0.5, (s % gap)) * smooth(long + 0.3, long - 0.2, s % gap)
        self.H -= 0.35 * np.exp(-(d / 1.6) ** 2)
        self.H += rise * m
        return self.dye(m, colour, 0.0)

    def cord(self, points, r, colour, twist=2.6, gloss=0.1):
        d, s = self.path(points)
        self.patch(d - r, colour, thick=r * 1.1, edge=r, gloss=gloss, print_=0.8)
        if twist:
            m = smooth(0.3, -0.3, d - r)
            self.H += m * 0.30 * r * np.sin((s / twist + d / r * 0.35) * 2 * np.pi)
        return self

    def seam(self, points, thread=None, gap=4.2, off=0.0):
        d, _ = self.path(points)
        self.groove(d, 0.8, 1.0)
        if thread:
            for o in ((-2.4, 2.4) if off else (2.2,)):
                self.stitch([(x + o, y) for x, y in points], thread, gap)
        return self

    def button(self, x, y, r, colour, gloss=0.6):
        return self.patch(self.disc(x, y, r), colour, thick=r * 0.75, edge=r, gloss=gloss, print_=0.2, line=1.0)

    # ---- whole surfaces
    def folds(self, amount=1.0, wide=9, tall=70, lean=0.0):
        """Hanging folds: a few long crests, each with one soft and one steep side, fading out at both ends."""
        for _ in range(max(3, round(self.w / (wide * 3.2)))):
            x, y, long = self.rng.uniform(0, self.w), self.rng.uniform(0, self.h), self.rng.uniform(0.5, 1.1) * tall
            self._fold(x, y, lean + self.rng.uniform(-0.12, 0.12), long, self.rng.uniform(1.8, 3.2), amount * self.rng.uniform(0.7, 1.3))
        return self

    def _fold(self, x, y, lean, long, wide, high, bow=0.0):
        """One crest running down from (x, y) at a slant; bow bends it."""
        t = (self.Y - y) / long
        d = self.dx(x) - lean * (self.Y - y) - bow * t * t + 0.6 * np.sin(self.Y * 0.21 + x)
        w = np.where(d < 0, wide * 1.7, wide * 0.7)
        self.H += high * np.exp(-(d / w) ** 2) * np.exp(-(2.2 * t) ** 4 / 3)

    def creases(self, y, reach=9, amount=1.0):
        """Cloth sagging where the limb bends: a few long shallow curves that hang one under the other, uneven in length."""
        for j, dy in enumerate((-0.85, -0.25, 0.35, 0.9)):
            for _ in range(max(2, self.w // 90)):
                x, long = self.rng.uniform(0, self.w), self.rng.uniform(20, 38)
                t = self.dx(x) / long
                d = self.Y - y - dy * reach + 3.2 * t * t - self.rng.uniform(-1.5, 1.5) * t
                w = np.where(d > 0, 1.2, 3.0)
                self.H += 0.75 * amount * np.exp(-(d / w) ** 2) * np.exp(-(1.3 * t) ** 4)
        return self

    def grain(self, size=1.1, amount=0.10, colour=0.05):
        """Weave or hide: fine relief with a little uneven dye."""
        fine = self.rng.standard_normal(self.H.shape)
        fine = gaussian_filter(fine, size * K / 3, mode="wrap")
        fine /= fine.std()
        self.H += amount * fine
        self.C *= (1 + colour * 0.5 * fine + colour * 1.6 * self.noise(16))[..., None]
        return self

    def wear(self, x, y, rx, ry, colour, amount=0.35):
        m = np.exp(-(self.dx(x) / rx) ** 2 - ((self.Y - y) / ry) ** 2) * np.clip(0.6 + 0.5 * self.noise(5), 0, 1)
        return self.dye(amount * m, colour)

    def soil(self, y0, y1, amount=0.35):
        self.C *= (1 - amount * smooth(y0, y1, self.Y) * np.clip(0.65 + 0.5 * self.noise(10, 7), 0, 1))[..., None]
        return self

    def flip(self):
        """The same limb for the other side of the body."""
        q = self.w * K // 4
        for name in ("C", "H", "G", "A"):
            setattr(self, name, np.roll(getattr(self, name)[:, ::-1], q, axis=1))
        return self

    # ---- light
    def light(self, faces=None):
        """One soft light from above and the left, shade in the hollows, a paler edge where cloth is rubbed."""
        mode = ("nearest", "wrap" if self.wrap else "nearest")
        h = gaussian_filter(self.H, 0.35 * K, mode=mode)
        gy, gx = np.gradient(h, 1 / K)
        if self.wrap:
            gx[:, 0] = gx[:, -1] = (h[:, 1] - h[:, -2]) * K / 3
        n = np.stack([-gx, -gy, np.full_like(h, 1.25)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        lit = n @ (LIGHT / np.linalg.norm(LIGHT)) / 0.66 * 0.94
        hollow = sum(np.clip(gaussian_filter(h, s * K, mode=mode) - h, 0, 2) * a for s, a in ((1.4, 0.30), (4.0, 0.16)))
        proud = np.clip(h - gaussian_filter(h, 1.6 * K, mode=mode), 0, 1.2)
        shade = (0.42 + 0.62 * np.clip(lit, 0, 1.6)) * (1 - np.clip(hollow, 0, 0.62))
        half = LIGHT / np.linalg.norm(LIGHT) + np.array([0, 0, 1])
        spark = np.clip(n @ (half / np.linalg.norm(half)), 0, 1) ** 26 * self.G
        c = self.C * shade[..., None]
        c = c + (0.10 * proud * (1 - self.G * 0.5))[..., None] * (0.35 + 0.65 * self.C)
        c = c + spark[..., None] * (0.35 + 0.65 * self.C) * 0.9
        deep = np.clip(hollow * 1.2, 0, 0.5)[..., None]          # hollows turn cooler and richer, as a painter would
        c = c * (1 - deep * np.array([0.10, 0.16, 0.02]))
        if faces:
            x = 0
            for fw in faces:
                u = np.linspace(-1, 1, fw * K)
                c[:, x:x + fw * K] *= ((1.07 - 0.30 * np.abs(u) ** 2.4) if self.limb else (1.03 - 0.13 * np.abs(u) ** 3))[None, :, None]
                x += fw * K
        c = np.clip(c, 0, 1) ** 0.96
        image = Image.fromarray((c * 255).astype(np.uint8)).resize((self.w, self.h), Image.LANCZOS)
        image.putalpha(Image.fromarray((self.A * 255).astype(np.uint8)).resize((self.w, self.h), Image.BOX))
        return image


def _put(sheet, rects, wrap, cloth):
    image, x = cloth.light([rects[f][2] for f in wrap]), 0
    for face in wrap:
        fx, fy, fw, fh = rects[face]
        sheet.paste(image.crop((x, 0, x + fw, fh)), (fx, fy))
        x += fw


def compose(design):
    """design: torso, sleeve, leg, hips = wraps; neck = 128 x 64 top face; cap = 64 x 64 shoulder top; under = joint cloth.
    Every face is filled, so no skin shows at a joint; the hand stays bare below design.bare."""
    shirt, pants = Image.new("RGBA", (W, H)), Image.new("RGBA", (W, H))

    def face(sheet, rect, cloth):
        sheet.paste(cloth.light(), rect[:2])
    _put(shirt, TORSO, TORSO_WRAP, design.torso())
    face(shirt, TORSO["up"], design.neck())
    face(shirt, TORSO["down"], design.plain(128))
    _put(pants, TORSO, TORSO_WRAP, design.hips())
    face(pants, TORSO["down"], design.plain(128, leg=True))
    for rects, mirror in ((LIMB_R, False), (LIMB_L, True)):
        for sheet, wrap, cap, under in ((shirt, design.left_sleeve() if mirror else design.sleeve(), design.left_cap() if mirror else design.cap(), design.plain(64)), (pants, design.leg(), design.plain(64, leg=True), design.sole())):
            if mirror:
                wrap.flip()
                for name in ("C", "H", "G", "A"):
                    setattr(cap, name, getattr(cap, name)[:, ::-1])
            _put(sheet, rects, LIMB_WRAP, wrap)
            face(sheet, rects["up"], cap)
            face(sheet, rects["down"], under)
    if design.bare < 128:  # the hand
        clear = np.asarray(shirt).copy()
        for rects in (LIMB_R, LIMB_L):
            for f in LIMB_WRAP:
                x, y, w, h = rects[f]
                clear[y + design.bare:y + h, x:x + w, 3] = 0
            x, y, w, h = rects["down"]
            clear[y:y + h, x:x + w, 3] = 0
        shirt = Image.fromarray(clear, "RGBA")
    return bleed(shirt), bleed(pants)

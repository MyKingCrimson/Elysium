"""Paints the suns and the moon with the game's own layer stacks (SkySystem CFG) into a preview view."""
import os
import re
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from PIL import Image

from luau_run import SRC, module, picture, run


def _cfg():
    src = open(os.path.join(SRC, "SkySystem.lua")).read()
    start = src.index("local CFG = {")
    return module("ElysiumTheme") + "local Theme = ElysiumTheme " + re.sub(r"Enum\.[\w.]+", "nil", src[start:src.index("\nSky.CFG = CFG")])


def paint(kind_specs):
    """{name: Luau expression giving the spec} -> {name: RGBA picture}"""
    head = _cfg() + module("SkyPainter") + "local LOOK = Theme.Sky "

    def one(item):
        name, expr = item
        out = run(head + f"local s={expr} local j=SkyPainter.job(s.Kind,s.Size,s) local t=os.clock() SkyPainter.step(j,math.huge) print(s.Size,os.clock()-t) print(hexdump(j.buffer))")
        size, took = out[0].split("\t")
        return name, picture(out[1], int(size), int(size)), float(took)

    with ThreadPoolExecutor(4) as pool:
        done = list(pool.map(one, kind_specs.items()))
    return {n: p for n, p, _ in done}, {n: t for n, _, t in done}


def images():
    names = run(_cfg() + "for n in CFG.Paint.Images do print(n) end")
    specs = {n: f"CFG.Paint.Images.{n}" for n in names if n}
    for phase in range(1, 5):
        specs[f"Moon{phase}"] = (
            f'{{Kind="moon",Size=CFG.Moon.Resolution,Lit=CFG.Moon.LitFraction[{phase}],Tint=LOOK.Moon.Tint,Sea=LOOK.Moon.Sea,'
            "Earth=LOOK.Moon.Earthshine,Seed=CFG.Moon.Seed,Craters=CFG.Moon.Craters}")
    return paint(specs)


def stack(body, high, low, sky_light=0.0):
    """The layers of a painted body, tinted as SkySystem.paintedLook does: (image, size, colour, alpha, squash)"""
    out = run(_cfg() + f"""
local high, low, B = {high}, {low}, CFG.{body}
local pal = Theme.Sky.{body}.Painted
for _, s in B.Painted.Layers do
	local w = if s.Weight == "high" then high elseif s.Weight == "low" then low else 1
	local c = Color3.new(1, 1, 1)
	if s.Tint then c = if type(s.Tint) == "table" then pal[s.Tint[1]]:Lerp(pal[s.Tint[2]], high) else pal[s.Tint] end
	local q = s.SquashY or (if s.Squash then 1 + (CFG.Paint.Squash - 1) * low else 1)
	local a = if type(s.Alpha) == "table" then s.Alpha[1] + (s.Alpha[2] - s.Alpha[1]) * high else s.Alpha
	print(s.Image, s.Size, c.R, c.G, c.B, a * w, q)
end""")
    rows = [line.split("\t") for line in out if line]
    return [(r[0], float(r[1]), tuple(map(float, r[2:5])), float(r[5]), float(r[6])) for r in rows]


def draw(img, cam, direction, degrees, layers, pics, fade=1.0):
    """Lays a stack over img (h, w, 3) where `direction` projects, as the game's screen discs do."""
    fwd, right, up, f = cam
    d = np.asarray(direction, float) / np.linalg.norm(direction)
    h, w = img.shape[:2]
    z = d @ fwd
    if z <= 0:
        return img
    px, py = w / 2 + d @ right / z * f * h / 2, h / 2 - d @ up / z * f * h / 2
    disc = degrees / (2 * np.degrees(np.arctan(1 / f))) * h
    for name, size, colour, alpha, squash in layers:
        if alpha <= 0:
            continue
        n, m = max(1, round(size * disc)), max(1, round(size * disc * squash))
        pic = Image.fromarray((pics[name] * 255).astype("uint8"), "RGBA").resize((n, m), Image.BILINEAR if n > pics[name].shape[0] else Image.BOX)
        x0, y0 = round(px - n / 2), round(py - m / 2)
        ax, ay, bx, by = max(0, x0), max(0, y0), min(w, x0 + n), min(h, y0 + m)
        if ax >= bx or ay >= by:
            continue
        s = np.asarray(pic, np.float32)[ay - y0:by - y0, ax - x0:bx - x0] / 255
        a = s[..., 3:] * alpha * fade
        img[ay:by, ax:bx] = img[ay:by, ax:bx] * (1 - a) + s[..., :3] * np.asarray(colour) * a
    return img

"""Mock-ups for playtest point 17 (far mountains see-through; the Asthopholes Colum
should be seen from the other end of the continent).

Renders the remade world from heightplan.json (map remake) with a column ray-marcher
(height field, front to back, y-buffer) under a painted sky from paint_skies.py:
  now     real ground to the streaming radius, beyond it holed impostors under the
          place's Atmosphere (an approximation of what Play shows),
  ring    option A, the horizon ring: the whole continent painted with our own
          aerial haze (not Atmosphere), snow, granite west / basalt east,
  taller  option A with the far Colum drawn 2x taller beyond 6k studs (a design choice).

Usage: python3 far_land_preview.py <heightplan.json> <out.jpg>
"""
import json
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, __import__("os").path.dirname(__file__))
from paint_skies import SKIES, paint  # noqa: E402

W, H, FOV = 960, 540, 70
STREAM = 1280  # StreamingTargetRadius in the Remake (far_diag, Dec 17)


def hexc(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


GRASS, FOREST, ROCK, BASALT, SNOW = hexc("74805A"), hexc("4E5E44"), hexc("8E877C"), hexc("46403E"), hexc("E9E3D9")


class Plan:
    def __init__(self, path):
        d = json.load(open(path))
        self.h = np.array(d["heights"], np.float32).reshape(d["h"], d["w"])
        c = d["cfg"]
        self.x0, self.z0, self.cell = c["x0"], c["z0"], c["cell"]

    def height(self, x, z):
        gx = np.clip((x - self.x0) / self.cell, 0, self.h.shape[1] - 1.001)
        gz = np.clip((z - self.z0) / self.cell, 0, self.h.shape[0] - 1.001)
        ix, iz = gx.astype(int), gz.astype(int)
        fx, fz = gx - ix, gz - iz
        h = self.h
        return (h[iz, ix] * (1 - fx) + h[iz, ix + 1] * fx) * (1 - fz) + (h[iz + 1, ix] * (1 - fx) + h[iz + 1, ix + 1] * fx) * fz


def directions(yaw_deg, pitch_deg):
    f = 1 / np.tan(np.radians(FOV) / 2)
    u = (np.arange(W) + 0.5) / W * 2 - 1
    v = 1 - (np.arange(H) + 0.5) / H * 2
    u, v = np.meshgrid(u * W / H, v)
    yaw, pitch = np.radians(yaw_deg), np.radians(pitch_deg)
    # camera looks along yaw (0 = -z, north), pitched up
    fwd = np.array([np.sin(yaw) * np.cos(pitch), np.sin(pitch), -np.cos(yaw) * np.cos(pitch)])
    right = np.array([np.cos(yaw), 0, np.sin(yaw)])
    up = np.cross(right, fwd)
    d = fwd * f + u[..., None] * right + v[..., None] * up
    return d / np.linalg.norm(d, axis=-1, keepdims=True)


def render(plan, cam, yaw_deg, pitch_deg, sky_name, mode):
    sky_look = SKIES[sky_name]
    img = paint(directions(yaw_deg, pitch_deg), sky_look).astype(np.float32)
    haze = hexc(sky_look["Haze"].lstrip("#"))
    cx, cz, eye = cam
    cy = plan.height(np.array([cx]), np.array([cz]))[0] + eye
    f = H / 2 / np.tan(np.radians(FOV) / 2)
    ang = np.radians(yaw_deg) + np.arctan(((np.arange(W) + 0.5) / W * 2 - 1) * (W / H) * np.tan(np.radians(FOV) / 2))
    col_dx, col_dz = np.sin(ang), -np.cos(ang)
    horizon = H / 2 + np.tan(np.radians(pitch_deg)) * f
    ybuf = np.full(W, H, np.float32)
    rows = np.arange(H)[:, None]
    rng = np.random.default_rng(3)
    holes = rng.random((plan.h.shape[0], plan.h.shape[1])) < 0.35
    dist, step = 30.0, 4.0
    lightdir = np.array([0.5, 0.7, 0.4]); lightdir /= np.linalg.norm(lightdir)
    while dist < 42000:
        x, z = cx + col_dx * dist, cz + col_dz * dist
        h = plan.height(x, z)
        if mode == "taller":
            colum = np.clip((-7500 - z) / 2500, 0, 1) * np.clip((dist - 6000) / 6000, 0, 1) * np.clip((h - 300) / 600, 0, 1)
            h = h + (h - 300) * 1.0 * colum
        y = horizon - (h - cy) / (dist * np.cos(ang - np.radians(yaw_deg))) * f
        # shading: slope towards the light, then colour by height and side of the Colum
        hx = plan.height(x + 100, z) - h
        hz = plan.height(x, z + 100) - h
        n = np.stack((-hx, np.full_like(h, 100), -hz), -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        lit = np.clip(n @ lightdir, 0, 1) * 0.65 + 0.45
        steep = 1 - n[:, 1]
        base = np.where((steep > 0.18)[:, None], ROCK, np.where(((h > 120) & (h < 700))[:, None], FOREST, GRASS))
        base = np.where(((x > 4000) & (h > 500))[:, None], BASALT, base)
        base = np.where((h > 1250 - steep * 600)[:, None], SNOW, base)
        col = base * lit[:, None]
        if mode == "now":
            gone = dist > STREAM
            gx = np.clip(((x - plan.x0) / plan.cell).astype(int), 0, plan.h.shape[1] - 1)
            gz = np.clip(((z - plan.z0) / plan.cell).astype(int), 0, plan.h.shape[0] - 1)
            hole = gone & holes[gz, gx]
            fog = 1 - np.exp(-dist / 2600)  # Atmosphere Density 0.3 swallows land within a few thousand studs
            col = col + (haze - col) * fog[..., None] if np.ndim(fog) else col + (haze - col) * fog
            y = np.where(hole, H, y)
        else:
            fog = 1 - np.exp(-dist / 26000)
            col = col + (haze - col) * fog
        yi = np.clip(y, 0, H)
        draw = yi < ybuf
        if draw.any():
            mask = (rows >= yi[None, :]) & (rows < ybuf[None, :]) & draw[None, :]
            img[mask] = np.broadcast_to(col[None, :, :], (H, W, 3))[mask]
            ybuf = np.where(draw, yi, ybuf)
        dist += step
        step *= 1.012
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


def main(plan_path, out_path):
    plan = Plan(plan_path)
    views = [
        ("Auramvale, looking north: the Colum 8-15k studs away", (-3932, -1298, 30), 10, 4),
        ("Kairos, the far side: the Colum 18-27k studs away", (11954, 8022, 30), -25, 3),
    ]
    modes = [("now (approximation of Play)", "now"), ("A: horizon ring", "ring"), ("A + far Colum drawn 2x taller", "taller")]
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 18)
    tw, th = 640, 360
    sheet = Image.new("RGB", (len(modes) * (tw + 10) + 10, len(views) * (th + 64) + 10), (30, 27, 24))
    dr = ImageDraw.Draw(sheet)
    for r, (vlabel, cam, yaw, pitch) in enumerate(views):
        for c, (mlabel, mode) in enumerate(modes):
            tile = render(plan, cam, yaw, pitch, "ClearDay", mode).resize((tw, th))
            x, y = 10 + c * (tw + 10), 10 + r * (th + 64)
            sheet.paste(tile, (x, y + 54))
            if c == 0:
                dr.text((x, y + 4), vlabel, fill=(233, 227, 217), font=font)
            dr.text((x, y + 28), mlabel, fill=(194, 160, 89), font=font)
    sheet.save(out_path, quality=88)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])

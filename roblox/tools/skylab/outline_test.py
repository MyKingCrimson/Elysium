"""Cuts the red giant behind drawn silhouettes with the real SkySystem code, outside Roblox: how many of its pixels
are wrong, how many rays that took, how many strips are drawn, and a picture.

    python3 roblox/tools/skylab/outline_test.py [other revision to compare with] [picture.jpg]
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw

import bodies
from luau_run import module
from smoke_sky import MOCK

W, H, FOV, DISC = 1280, 720, 70, 11
R = H * DISC / FOV / 2  # the disc's radius in pixels
# share of the disc's pixels that may be on the wrong side of the edge at rest, quality 2 and 3. A column keeps one
# stretch of sky, so the gap between a crown and the ground beside its trunk stays dark.
WRONG = {"tree": 0.12, "battlements": 0.07}
RAYS = {"now": (72, 96, 130, 160), "moving": (48, 58, 72, 82)}  # SkySystem CFG.Occlusion.Still, .Moving
STAIR = {"hill": 4, "valley": 4, "gable roof": 5}  # pixels: the tallest step along a slope, on High at rest
SPARE = 15  # the 9 quick rays, and the last column may finish

# silhouettes in disc radii from the disc's middle, y down
FAR = 9
SHAPES = {
    "turret": [[(-1.9, -2.4), (-0.35, -2.4), (-0.35, -1.3), (-0.05, -0.8), (0, 0.6), (0.15, 0.9), (0.15, 1.1), (0, 1.2), (0, FAR), (-2.4, FAR), (-2.4, -0.6), (-1.95, -1.3)], [(2.0, -FAR), (FAR, -FAR), (FAR, FAR), (1.0, FAR), (1.0, -FAR)]],
    "gable roof": [[(-FAR, FAR), (-3, 1.8), (0.2, -0.7), (3.4, 1.8), (FAR, FAR)]],
    "spire": [[(-0.16, 0.7), (-0.16, -0.2), (0.05, -1.7), (0.26, -0.2), (0.26, 0.7)], [(-1.2, FAR), (-1.2, 0.7), (1.4, 0.7), (1.4, FAR)]],
    "battlements": [[(-FAR, FAR), (-FAR, 0.3)] + [p for i in range(-6, 7) for p in ((i * 0.7, 0.3), (i * 0.7, -0.15), (i * 0.7 + 0.35, -0.15), (i * 0.7 + 0.35, 0.3))] + [(FAR, 0.3), (FAR, FAR)]],
    "hill": [[(-FAR, FAR)] + [(x, 0.2 + 0.5 * np.sin(x * 0.9)) for x in np.linspace(-FAR, FAR, 80)] + [(FAR, FAR)]],
    "valley": [[(-FAR, FAR), (-FAR, -0.6), (-0.9, -0.55), (-0.2, 0.2), (0.3, 0.55), (0.9, 0.35), (FAR, -1.6), (FAR, FAR)]],  # the red sun at 18:00 from the golden road
    "tree": [[(0.7 + 1.1 * np.cos(a), -0.1 + 1.1 * np.sin(a)) for a in np.linspace(0, 6.283, 40)], [(0.55, 0.8), (0.85, 0.8), (0.85, FAR), (0.55, FAR)]],
    "arch": [[(-FAR, -1.2), (FAR, -1.2), (FAR, -0.6), (-FAR, -0.6)], [(-1.6, -FAR), (-0.8, -FAR), (-0.8, FAR), (-1.6, FAR)]],
}

DRIVE = r"""
local q = %d
SkySystem.start()
SkySystem.setQuality(q)
now.clock = 12
local d = SkySystem.directions().red
local at = v3(0, 300, 0)
local flat = Vector3.new(d.X, 0, d.Z).Unit
camera.CFrame = CFrame.lookAt(at, at + (flat * 1 + Vector3.new(0, d.Y / math.sqrt(1 - d.Y * d.Y), 0)))
for _ = 1, 400 do stepped(1 / 60) end
local p = camera:WorldToViewportPoint(at + d * 1000)
local rays = 0
local f = 360 / math.tan(math.rad(35))
workspace.Raycast = function(_, _, dir)
	rays += 1
	local z = dir:Dot(camera.CFrame.LookVector)
	local x, y = 640 + dir:Dot(camera.CFrame.RightVector) / z * f, 360 - dir:Dot(camera.CFrame.UpVector) / z * f
	local px, py = math.floor(x), math.floor(y)
	if px < 0 or py < 0 or px >= 1280 or py >= 720 then return nil end
	if string.byte(MASK, py * 1280 + px + 1) == 49 then return { Instance = { Transparency = 0, LocalTransparencyModifier = 0 }, Distance = 10 } end
	return nil
end
local b = SkySystem._bodies.RedGiant
b.measured = -math.huge
SkySystem._measure(b, camera, 1)
b.camAt = at + Vector3.new(MOVING, 0, 0)
rays = 0
SkySystem._measure(b, camera, 1)
b.measured = os.clock()
print(rays, b.clip.size, b.boxLeft, b.boxTop, b.share, SkySystem.visibility("red"))
local t = os.clock()
for i = 1, 200 do b.camAt = at + Vector3.new(MOVING, 0, 0) SkySystem._measure(b, camera, i) end
print((os.clock() - t) / 200 * 1e6)
for _, s in b.clip.strips do
	if s.frame.Visible ~= false then print(s.frame.Position[1], s.frame.Position[2], s.frame.Size[1], s.frame.Size[2]) end
end
"""
MODULES = ("ElysiumTheme", "WeatherData", "ConstellationData", "StarSky", "HorizonData", "HorizonRing", "SkyPainter", "NightClouds", "SkyOutline", "SkyDisc", "SkySystem")


def mask(shape):
    big = Image.new("L", (W * 2, H * 2))
    for poly in SHAPES[shape]:
        ImageDraw.Draw(big).polygon([((W / 2 + x * R) * 2, (H / 2 + y * R) * 2) for x, y in poly], fill=255)
    return np.asarray(big.resize((W, H), Image.BOX)) / 255


def cut(shape, quality, rev=None, moving=False):
    """-> rays, microseconds, strips, picture of what is left open"""
    import re
    names = [n for n in MODULES if not (rev and n in ("SkyOutline", "SkyDisc"))]
    src = "".join(module(n, rev if n == "SkySystem" else None, "CFG.Horizon.Enabled = false Sky._bodies, Sky._measure = bodies, measureBody" if n == "SkySystem" else "") for n in names)
    src = re.sub(r'require\(ReplicatedStorage:WaitForChild\("(\w+)"\)\)', r"\1", src)
    bits = "".join("1" if v else "0" for v in (mask(shape) > 0.5).ravel())
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
        f.write(MOCK + f'local MOVING, MASK = {int(moving)}, "{bits}"\n' + src + DRIVE % quality)
    r = subprocess.run([os.environ.get("LUAU", "luau"), "-O2", f.name], capture_output=True, text=True)
    os.unlink(f.name)
    if r.returncode or r.stderr:
        raise RuntimeError((r.stderr or r.stdout)[-1500:])
    rows = [line.split("\t") for line in r.stdout.strip().split("\n") if not line.startswith("[Sky]")]
    rays, size, left, top = (int(float(v)) for v in rows[0][:4])
    seen = np.zeros((H, W), bool)
    for x, y, w, h in ([int(float(v)) for v in row] for row in rows[2:]):
        x0, y0 = left + x, top + y
        seen[max(0, y0):max(0, y0 + h), max(0, x0):max(0, x0 + w)] = True
    return rays, float(rows[1][0]), len(rows) - 2, seen, (left, top, size), float(rows[0][5])


def stair(seen, disc):
    """-> pixels of the tallest step in the lower edge of what is left open, across the disc"""
    x = np.flatnonzero(disc.any(0) & seen.any(0))
    lowest = H - np.argmax(seen[::-1, x], 0)
    return int(np.abs(np.diff(lowest))[np.diff(x) == 1].max(initial=0))


def picture(shape, seen, box, pics, layers):
    """The sun behind the silhouette, lit so that the edge is easy to judge."""
    v = np.linspace(0, 1, H)[:, None, None]
    back = np.broadcast_to(np.array([0.80, 0.66, 0.74]) * (1 - v) + np.array([0.93, 0.72, 0.62]) * v, (H, W, 3)).astype(np.float32)
    world = mask(shape)[..., None]
    wall = np.array([0.42, 0.27, 0.16]) * (1 - 0.35 * v)
    img = back * (1 - world) + wall * world
    f = 1 / np.tan(np.radians(FOV / 2))
    cam = np.array([0, 0, -1.0]), np.array([1.0, 0, 0]), np.array([0, 1.0, 0]), f
    # the disc's middle sits on the mask's middle
    sun = bodies.draw(img.copy(), cam, (0, 0, -1), DISC, layers, pics)
    img = np.where(seen[..., None], sun, img)
    x0, y0, x1, y1 = (int(c) for c in (W / 2 - 2.4 * R, H / 2 - 2.1 * R, W / 2 + 2.4 * R, H / 2 + 2.1 * R))
    return Image.fromarray((np.clip(img[y0:y1, x0:x1], 0, 1) * 255).astype("uint8"))


def main():
    rev = sys.argv[1] if len(sys.argv) > 1 else None
    out = sys.argv[2] if len(sys.argv) > 2 else None
    yy, xx = np.mgrid[0:H, 0:W]
    disc = np.hypot(xx + 0.5 - W / 2, yy + 0.5 - H / 2) <= R
    bad = False
    shots = {}
    for shape in SHAPES:
        clear = mask(shape) < 0.5
        for name, r, qs in (("before", rev, (3,)), ("moving", None, (0, 1, 2, 3)), ("now", None, (0, 1, 2, 3))):
            if name == "before" and not rev:
                continue
            for q in qs:
                rays, us, strips, seen, box, flare = cut(shape, q, r, name == "moving")
                wrong = (seen != clear)[disc].mean()
                note = ""
                if name != "before" and rays > RAYS[name][q] + SPARE or name == "now" and q >= 2 and wrong > WRONG.get(shape, 0.05):
                    bad, note = True, "  <-- over"
                step = stair(seen, disc) if shape in STAIR else 0
                if name == "now" and q == 3 and step > STAIR.get(shape, 0):
                    bad, note = True, note + "  <-- the slope is a stair"
                if name != "before" and (flare > 0) != bool(clear[H // 2, W // 2]):
                    bad, note = True, note + f"  <-- lens flare {flare:.2f}, wrong for this middle"
                print(f"{shape:12} {name:6} quality {q}: {wrong * 100:5.1f}% of the disc wrong, {rays:3} rays, {us:5.0f} us, {strips:2} strips, flare {flare:.2f}{f', steps of {step} px' if step else ''}{note}")
                shots[shape, name] = seen, box  # the last one: quality 3
    if out:
        pics, _ = bodies.images()
        layers = bodies.stack("RedGiant", 0.35, 0.5)
        cols = [n for n in ("before", "moving", "now") if (next(iter(SHAPES)), n) in shots]
        tiles = {k: picture(k[0], *shots[k], pics, layers) for k in shots}
        w, h = next(iter(tiles.values())).size
        sheet = Image.new("RGB", (len(SHAPES) * w, len(cols) * h))
        for j, name in enumerate(cols):
            for i, shape in enumerate(SHAPES):
                sheet.paste(tiles[shape, name], (i * w, j * h))
        sheet.save(out, quality=92)
    sys.exit(bad)


if __name__ == "__main__":
    main()

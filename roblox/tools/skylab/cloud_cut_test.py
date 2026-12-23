"""Lets a painted cloud card drift past the red giant with the real SkySystem code, outside Roblox: checks that the sun
is gone exactly where the cloud is, times the work, and draws it.

    python3 roblox/tools/skylab/cloud_cut_test.py <folder with *cloudcard<name>.png> [picture.jpg]
"""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

import bodies
import view
from luau_run import module, picture
from smoke_sky import MOCK, sources

W, H = 1280, 720
CARD, ASPECT, WIDTH, FLAT, HEIGHT, ALPHA = 1, 0.5, 760.0, 1100.0, 430.0, 0.72  # heap: a card of CloudCards' first layer
SLIDES = (-420, -190, 0, 240)  # studs the card stands to the side of the sun
QUALITY = 3

DRIVE = r"""
SkySystem.start()
SkySystem.setQuality(%d)
now.clock = 16.5
local at = v3(0, 300, 0)
local d = SkySystem.directions().red
local flat = Vector3.new(d.X, 0, d.Z).Unit
local pitch = %f
camera.CFrame = CFrame.lookAt(at, at + flat + Vector3.new(0, math.tan(pitch), 0))
local side = Vector3.yAxis:Cross(-flat).Unit
local S, map = CloudShapes, buffer.create(CloudShapes.W * CloudShapes.H)
for k = 1, #S.Maps[%d] do buffer.writeu8(map, k - 1, (string.byte(S.Maps[%d], k) - S.First) * 255 // (S.Levels - 1)) end
local slide, card = 0, nil
local function near()
	if not card then return {} end
	local rel = flat * %f + side * slide + Vector3.new(0, %f, 0)
	local away = Vector3.new(rel.X, 0, rel.Z).Unit
	return { { at = rel, away = away, up = Vector3.yAxis, right = away:Cross(Vector3.yAxis), width = %f, height = %f, alpha = %f, shape = { w = S.W, h = S.H, map = map } } }
end
SkySystem.setCloudCover(function() return 0 end, near)
local real, t = os.clock, 0
for _ = 1, 900 do stepped(1 / 60) end
local b = SkySystem._bodies.RedGiant
assert(b.disc.composed, "the sun was never laid")
local p = camera:WorldToViewportPoint(at + d * 1000)
print(b.deg, b.clip.size, p.X, p.Y, side.X, side.Z, camera.CFrame.RightVector.X, camera.CFrame.RightVector.Z)
local function show()
	for _ = 1, 400 do stepped(1 / 60) end
	b.veiledAt = -math.huge
	repeat stepped(1 / 60) until not b.disc.busy
	b.veiledAt = -math.huge
	repeat stepped(1 / 60) until not b.disc.busy
	print(b.disc.aura.n, b.disc.face.n, b.disc.cover)
	print(hexdump(b.disc.aura.shown))
	print(hexdump(b.disc.face.shown))
end
show()
card = true
for _, s in { %s } do slide = s show() end
-- the whole work for one look at the clouds, and for laying the body anew
local V = { dir = b.dir, right = camera.CFrame.RightVector, up = camera.CFrame.UpVector, look = camera.CFrame.LookVector, radius = 0.1 }
local t0 = os.clock()
for _ = 1, 10 do SkyDisc.veil(b.disc, V, near()) SkyDisc.step(b.disc, math.huge) end
local t1 = os.clock()
local looks = (t1 - t0) / 10 * 1000
b.stale, b.veiledAt = true, math.huge
while b.stale do stepped(1 / 60) end
t1 = os.clock()
while b.disc.laying or b.disc.layers do b.disc.busy = false SkyDisc.step(b.disc, math.huge) end
print(looks, (os.clock() - t1) * 1000)
"""
HEX = """local function hexdump(b)
	local out, n = {}, buffer.len(b)
	for i = 0, n - 4, 4 do out[#out + 1] = string.format("%08x", buffer.readu32(b, i)) end
	return table.concat(out)
end
"""


def drive(pitch):
    src = MOCK + HEX + module("CloudShapes") + sources(tails={"SkySystem": "CFG.Horizon.Enabled = false Sky._bodies = bodies"})
    src += DRIVE % (QUALITY, pitch, CARD, CARD, FLAT, HEIGHT, WIDTH, WIDTH * ASPECT, ALPHA, ", ".join(map(str, SLIDES)))
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
        f.write(src)
    r = subprocess.run([os.environ.get("LUAU", "luau"), "-O2", f.name], capture_output=True, text=True)
    os.unlink(f.name)
    if r.returncode or r.stderr:
        raise RuntimeError((r.stderr or r.stdout)[-1500:])
    return [line.split("\t") for line in r.stdout.strip().split("\n") if not line.startswith("[Sky]")]


def lay(img, pic, x, y, size, fade=1.0, keep=None):
    """A square picture (RGBA 0..1) with its middle at x, y."""
    n = round(size)
    s = np.asarray(Image.fromarray((pic * 255).astype("uint8"), "RGBA").resize((n, n), Image.BILINEAR), np.float32) / 255
    x0, y0 = round(x - n / 2), round(y - n / 2)
    ax, ay, bx, by = max(0, x0), max(0, y0), min(W, x0 + n), min(H, y0 + n)
    s = s[ay - y0:by - y0, ax - x0:bx - x0]
    a = s[..., 3:] * fade
    if keep is not None:
        a = a * keep[ay:by, ax:bx]
    out = img.copy()
    out[ay:by, ax:bx] = img[ay:by, ax:bx] * (1 - a) + s[..., :3] * a
    return out


def main():
    folder = Path(sys.argv[1])
    art = np.asarray(Image.open(next(folder.glob("*cloudcardheap.png"))).convert("RGBA"), np.float32) / 255
    pitch = 0.36
    rows = drive(pitch)
    deg, box, sx, sy, dx, dz, rx, rz = map(float, rows[0])
    side = 1 if dx * rx + dz * rz > 0 else -1
    dirs, cam = view.camera(W, H, 70, 0, np.degrees(pitch))
    sky, _ = view.sky(dirs, "CloudyDusk")
    states = []
    for i in range(1, len(rows) - 1, 3):
        a, f, cover = rows[i]
        states.append((picture(rows[i + 1][0], int(a), int(a)), picture(rows[i + 2][0], int(f), int(f)), float(cover)))
    disc = H * deg / 70
    clear = states[0]
    tiles, bad = [], False
    for slide, (aura, face, cover) in zip(SLIDES, states[1:]):
        # the card in the world: where every pixel's ray meets it
        at = np.array([slide * side, HEIGHT, -FLAT])
        away = np.array([at[0], 0, at[2]]) / np.hypot(at[0], at[2])
        right = np.cross(away, [0, 1.0, 0])
        t = (at @ away) / np.maximum(dirs @ away, 1e-6)
        u = (t * (dirs @ right) - at @ right) / WIDTH + 0.5
        v = 0.5 - (t * dirs[..., 1] - at[1]) / (WIDTH * ASPECT)
        inside = ((u > 0) & (u < 1) & (v > 0) & (v < 1))[..., None]
        s = view.bilinear(art, u * art.shape[1], v * art.shape[0])
        a = s[..., 3:] * inside * ALPHA
        behind = sky * (1 - a) + s[..., :3] * np.array([1, 0.62, 0.42]) * a
        n = box / disc
        # what the sun should be: itself, thinned by the cloud in front of every pixel
        thin = (1 - a) ** 1.8
        want = lay(lay(behind, clear[0], sx, sy, n * disc, keep=thin), clear[1], sx, sy, 1.12 * disc, keep=thin)
        got = lay(lay(behind, aura, sx, sy, n * disc), face, sx, sy, 1.12 * disc)
        old = 1 - 0.85 * a[int(sy), int(sx), 0]
        was = lay(lay(behind, clear[0], sx, sy, n * disc, old), clear[1], sx, sy, 1.12 * disc, old)
        yy, xx = np.mgrid[0:H, 0:W]
        on = np.hypot(xx - sx, yy - sy) < disc / 2
        err, err0 = np.abs(got - want)[on].mean() * 255, np.abs(was - want)[on].mean() * 255
        note = "  <-- over" if err > 4 else ""
        bad |= err > 4
        print(f"card {slide:5} studs aside: {cover * 100:3.0f}% of the sun covered, off by {err:4.1f} of 255 (before {err0:4.1f}){note}")
        tiles.append((was, got))
    print("one look at the clouds %s ms, laying the sun anew %s ms (spread over frames)" % tuple(f"{float(x):.1f}" for x in rows[-1]))
    if len(sys.argv) > 2:
        cx, cy, r = int(sx), int(sy), 210
        sheet = np.concatenate([np.concatenate([t[k][cy - r:cy + r, cx - r - 60:cx + r + 60] for t in tiles], 1) for k in (0, 1)], 0)
        Image.fromarray((np.clip(sheet, 0, 1) * 255).astype("uint8")).save(sys.argv[2], quality=93)
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()

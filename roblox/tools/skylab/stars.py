"""Shows the stars as the game draws them: runs the real SkySystem and StarSky outside Roblox (the mock world of
smoke_sky.py), reads where every star label stands, and lays the real painted pictures over a night view.

    from stars import night, draw; img = draw(img, night(clock=21, yaw=20, pitch=25, size=(1920, 1080)))
rev: a commit from before StarSky, for a picture of the old stars.
The places of the nameless stars differ from the game's: Roblox has its own random numbers.
"""
import os
import re
import subprocess
import tempfile

import numpy as np

from bodies import paint
from luau_run import module
from smoke_sky import MOCK

RANDOM = r"""
Random = { new = function(seed)
	local s = (seed or 1) * 7919 % 2147483647
	for _ = 1, 5 do s = s * 48271 % 2147483647 end
	local function next() s = s * 48271 % 2147483647 return s / 2147483647 end
	return { NextNumber = function(_, a, b) a, b = a or 0, b or 1 return a + (b - a) * next() end,
		NextInteger = function(_, a, b) return a + math.floor((b - a + 1) * next()) end }
end }
"""

DRIVE = r"""
now.clock, now.phase, now.season, now.seasonProgress, now.yearFraction, now.moonLight = CLOCK, PHASE, SEASON, 0.5, (SEASON - 0.5) / 4, PHASE / 4
fog.Thick = 0
camera.ViewportSize = Vector2.new(WIDTH, HEIGHT)
camera.FieldOfView = FOV
function camera:WorldToViewportPoint(p)
	local d = p - self.CFrame.Position
	local z = d:Dot(self.CFrame.LookVector)
	local f = HEIGHT / 2 / math.tan(math.rad(FOV / 2))
	return v3(WIDTH / 2 + d:Dot(self.CFrame.RightVector) / z * f, HEIGHT / 2 - d:Dot(self.CFrame.UpVector) / z * f, z)
end
SkySystem.start()
SkySystem.setQuality(QUALITY)
local a, p = math.rad(YAW), math.rad(PITCH)
camera.CFrame = CFrame.lookAt(v3(0, 300, 0), v3(math.sin(a) * math.cos(p), 300 + math.sin(p), -math.cos(a) * math.cos(p)))
for _ = 1, SECONDS * 60 do stepped(1 / 60) end
local function row(kind, x, y, w, h, turn, c, alpha)
	print(string.format("%s %.2f %.2f %.2f %.2f %.2f %.4f %.4f %.4f %.4f", kind, x, y, w, h, turn, c.R, c.G, c.B, alpha))
end
if NEW then
	for _, g in SkySystem._stars.groups do
		if not g.visible then continue end
		for _, l in g.lines do if l.alpha > 0 then local f = l.frame row("line", f.Position[1], f.Position[2], f.Size[1], f.Size[2], f.Rotation, f.BackgroundColor3, l.alpha) end end
		for _, s in g.stars do
			if not (s.onScreen and s.shown > 0) then continue end
			for _, l in { s.label, s.halo or false, s.rays or false } do
				if l then row(l.picture, s.x, s.y, l.Size[1], l.Size[2], l.Rotation or 0, l.ImageColor3, 1 - l.ImageTransparency) end
			end
		end
	end
else
	for _, g in SkySystem._stars.groups do
		if not g.visible then continue end
		for _, l in g.lines do if (l.alpha or 0) > 0 then local f = l.frame row("line", f.Position[1], f.Position[2], f.Size[1], f.Size[2], f.Rotation, f.BackgroundColor3, l.alpha) end end
		for _, s in g.stars do if s.onScreen and s.alpha > 0 then row("dot", s.x, s.y, s.frame.Size[1], s.frame.Size[2], 0, s.frame.BackgroundColor3, s.alpha) end end
	end
end
"""
NAMES = ("ElysiumTheme", "WeatherData", "ConstellationData", "StarSky", "HorizonData", "HorizonRing", "SkyPainter", "SkyOutline", "SkyDisc", "SkySystem")
PICTURES = ("StarCore", "StarWorld", "StarGlow", "StarPoints")
_pics = {}


def night(clock=21.0, yaw=0, pitch=20, fov=70, size=(1920, 1080), season=1, phase=1, quality=3, seconds=6, rev=None):
    tails = {"SkySystem": "Sky._stars = StarSky or { groups = figures }" if not rev else "Sky._stars = { groups = figures }", "StarSky": "StarSky.groups = groups"}
    src = "".join(module(n, rev, tails.get(n, "")) for n in NAMES if not (rev and n == "StarSky"))
    src = re.sub(r'require\(ReplicatedStorage:WaitForChild\("(\w+)"\)\)', r"\1", src)
    src = src.replace("(host :: Host).useImage\n\tif paint then", "(host :: Host).useImage\n\tl.picture = name\n\tif paint then")
    drive = DRIVE
    for k, v in dict(CLOCK=clock, YAW=yaw, PITCH=pitch, FOV=fov, WIDTH=size[0], HEIGHT=size[1], SEASON=season, PHASE=phase, QUALITY=quality, SECONDS=seconds, NEW="false" if rev else "true").items():
        drive = re.sub(rf"\b{k}\b", str(v), drive)
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
        f.write(MOCK + RANDOM + src + drive)
    r = subprocess.run([os.environ.get("LUAU", "luau"), "-O2", f.name], capture_output=True, text=True)
    if r.returncode:
        raise RuntimeError((r.stderr + r.stdout)[-1500:])
    os.unlink(f.name)
    rows = [line.split() for line in r.stdout.split("\n") if re.match(r"(line|dot|Star\w+) ", line)]
    return [(p[0], *map(float, p[1:])) for p in rows]


def pictures():
    if not _pics:
        got, took = paint({n: f"CFG.Paint.Images.{n}" for n in PICTURES})
        _pics.update({n: p[..., 3] for n, p in got.items()})
        print("painting", {n: round(t * 1000, 1) for n, t in took.items()}, "ms")
    return _pics


def sample(pic, u, v):
    n = pic.shape[0]
    x, y = np.clip(u * n - 0.5, 0, n - 1.001), np.clip(v * n - 0.5, 0, n - 1.001)
    i, j = x.astype(int), y.astype(int)
    fx, fy = x - i, y - j
    out = (pic[j, i] * (1 - fx) + pic[j, i + 1] * fx) * (1 - fy) + (pic[j + 1, i] * (1 - fx) + pic[j + 1, i + 1] * fx) * fy
    return out * ((u > 0) & (u < 1) & (v > 0) & (v < 1))


def draw(img, rows, mask=None):
    """img (h, w, 3) 0..1; mask (h, w) 0..1: open sky. A star takes the mask at its middle, as the game's ray does."""
    pics = pictures()
    h, w = img.shape[:2]
    order = {"line": 1, "StarGlow": 2, "StarPoints": 2}
    for kind, x, y, sw, sh, turn, r, g, b, alpha in sorted(rows, key=lambda q: order.get(q[0], 3)):
        if mask is not None:
            alpha *= mask[int(np.clip(y, 0, h - 1)), int(np.clip(x, 0, w - 1))]
        reach = np.hypot(sw, sh) / 2 + 1
        x0, x1, y0, y1 = max(0, int(x - reach)), min(w, int(x + reach) + 2), max(0, int(y - reach)), min(h, int(y + reach) + 2)
        if x0 >= x1 or y0 >= y1 or alpha <= 0:
            continue
        k = 4 if max(sw, sh) < 40 or kind in ("line", "StarPoints") else 1
        ys, xs = np.mgrid[y0 * k:y1 * k, x0 * k:x1 * k].astype(np.float32)
        dx, dy = (xs + 0.5) / k - x, (ys + 0.5) / k - y
        t = np.radians(turn)
        dx, dy = dx * np.cos(t) + dy * np.sin(t), -dx * np.sin(t) + dy * np.cos(t)
        if kind == "line":
            a = ((abs(dx) < sw / 2) & (abs(dy) < sh / 2)).astype(np.float32)
        elif kind == "dot":
            a = (dx * dx + dy * dy < sw * sw / 4).astype(np.float32)
        else:
            a = sample(pics[kind], dx / sw + 0.5, dy / sh + 0.5)
        if k > 1:
            a = a.reshape(y1 - y0, k, x1 - x0, k).mean((1, 3))
        a = (a * alpha)[..., None]
        img[y0:y1, x0:x1] = img[y0:y1, x0:x1] * (1 - a) + np.array([r, g, b], np.float32) * a
    return img

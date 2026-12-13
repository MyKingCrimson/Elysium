"""Debug helper: render a rough perspective picture of the built map from dump_parts.luau output.

    python3 roblox/map/tools/render_preview.py parts.txt out.png  cam_x cam_y cam_z  look_x look_y look_z  [fov] [width]

Painter's algorithm with flat lambert shading; good enough to check layout, scale and colours
without opening Roblox Studio.
"""
import sys
import numpy as np
from PIL import Image, ImageDraw

src, out = sys.argv[1], sys.argv[2]
cam = np.array([float(v) for v in sys.argv[3:6]])
look = np.array([float(v) for v in sys.argv[6:9]])
fov = float(sys.argv[9]) if len(sys.argv) > 9 else 60
W = int(sys.argv[10]) if len(sys.argv) > 10 else 1400
H = int(W * 0.6)
NOFOG = bool(__import__("os").environ.get("NOFOG"))
far = float(sys.argv[11]) if len(sys.argv) > 11 else 30000

fwd = look - cam
fwd /= np.linalg.norm(fwd)
right = np.cross(fwd, [0, 1, 0])
right /= np.linalg.norm(right)
up = np.cross(right, fwd)
focal = (W / 2) / np.tan(np.radians(fov / 2))
sun = np.array([0.45, 0.8, 0.35])
sun /= np.linalg.norm(sun)

BOX = np.array([[-1, -1, -1], [1, -1, -1], [1, 1, -1], [-1, 1, -1], [-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1]]) * 0.5
BOX_F = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (3, 2, 6, 7), (0, 3, 7, 4), (1, 5, 6, 2)]
WED = np.array([[-1, -1, 1], [1, -1, 1], [-1, 1, 1], [1, 1, 1], [-1, -1, -1], [1, -1, -1]]) * 0.5
WED_F = [(0, 1, 3, 2), (0, 4, 5, 1), (2, 3, 5, 4), (0, 2, 4), (1, 5, 3)]

faces = []  # (depth, pts2d, color)
water = []
for line in open(src):
    t = line.split()
    cls, name = t[0], t[1]
    v = list(map(float, t[2:17]))
    pos = np.array(v[0:3])
    R = np.array([v[3:6], v[6:9], v[9:12]]).T  # columns: right, up, back
    size = np.array(v[12:15])
    col = np.array(list(map(int, t[17:20])), float)
    neon = t[20] == "1"
    if name == "SeaFloor":
        continue
    if np.dot(pos - cam, fwd) < -3000 or np.linalg.norm(pos - cam) > far:
        continue
    if name in ("Sea", "SunlessSea"):
        # split big water tiles into small squares so they sort and project sanely
        n = max(1, int(max(size[0], size[2]) / 128))
        for a in range(n):
            for b in range(n):
                x0 = pos[0] - size[0] / 2 + size[0] * a / n
                z0 = pos[2] - size[2] / 2 + size[2] * b / n
                x1, z1 = x0 + size[0] / n, z0 + size[2] / n
                water.append((np.array([[x0, 0, z0], [x1, 0, z0], [x1, 0, z1], [x0, 0, z1]]), col))
        continue
    if cls == "WedgePart":
        verts, fl = WED * size @ R.T + pos, WED_F
    else:
        verts, fl = BOX * size @ R.T + pos, BOX_F
    if verts[:, 1].max() < -0.5 and name != "Segment":
        continue  # under the sea surface
    for fi in fl:
        p = verts[list(fi)]
        c = p.mean(0)
        n = np.cross(p[1] - p[0], p[2] - p[0])
        ln = np.linalg.norm(n)
        if ln < 1e-6:
            continue
        n /= ln
        if np.dot(n, c - pos) < 0:
            n = -n
        if np.dot(n, cam - c) <= 0:
            continue  # back face
        lit = 1.0 if neon else 0.45 + 0.65 * max(0, float(np.dot(n, sun)))
        faces.append((p, col * lit))


def project(p):
    d = p - cam
    z = d @ fwd
    if (z < 1).any():
        return None, None
    x = (d @ right) / z * focal + W / 2
    y = -(d @ up) / z * focal + H / 2
    return list(zip(x, y)), z.mean()


img = Image.new("RGB", (W, H), (176, 200, 222))
dr = ImageDraw.Draw(img)
# sky gradient
for yy in range(H):
    t = yy / H
    dr.line([(0, yy), (W, yy)], fill=(int(150 + 60 * t), int(184 + 40 * t), int(222 + 20 * t)))
items = []
for p, c in water:
    pts, z = project(p)
    if pts:
        items.append((z + 1e5 * 0, pts, c, True))
for p, c in faces:
    pts, z = project(p)
    if pts:
        items.append((z, pts, c, False))
# water first (it is always under everything that pokes out of it), then far to near
wat = sorted([i for i in items if i[3]], key=lambda i: -i[0])
rest = sorted([i for i in items if not i[3]], key=lambda i: -i[0])
fogc = np.array([196, 212, 226], float)
for z, pts, c, _ in wat + rest:
    f = 0 if NOFOG else min(1, max(0, (z - 1500) / 14000)) ** 1.2
    cc = c * (1 - f) + fogc * f
    dr.polygon(pts, fill=tuple(int(max(0, min(255, v))) for v in cc))
img.save(out)
print(out, len(items), "faces")

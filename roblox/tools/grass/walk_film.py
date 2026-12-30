"""A short walk through one of the drawn places, with the game's own rules for what stands how far away (GrassRings bands).
/path/to/python walk_film.py OUTDIR LUAU wood|canal [frames] [width] [samples]   then ffmpeg over OUTDIR/film-<place>/####.png
No wind and no player in it: it is there to look for popping and shimmer."""
import sys, os, math
OUT_, LUAU_, place = sys.argv[1:4]; N, W, S = (int(v) for v in (sys.argv[4:] + ["90", "854", "12"][len(sys.argv) - 4:]))
sys.argv = [sys.argv[0], OUT_, LUAU_]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ground_scenes as G, ground_places as P
from ground_scenes import *

NEAR, TO = 48, 130  # High: moving plants up to NEAR, the last plant stands at TO
BANDS = ((.5, 1, 1, 1), (.68, .97, .72, 1.1), (.84, .9, .48, 1.25), (1, .75, .26, 1.45))  # share of TO, height, kept, width
SMALL = {"Joint", "Dandelion", "Trodden1", "Trodden2"}
STILL = ("Clump", "Sward", "Tuft")
things = []


def rank(x, z, kind):
    r = math.sin(x * 12.9898 + z * 78.233) * 43758.5453 % 1
    return .5 + r / 2 if kind in SMALL else r


def recorded():
    put, count = instances()
    def mine(name, x, y, z, w, h, turn, col, tilt=None):
        put(name, x, y, z, w, h, turn, col, tilt); ob = bpy.context.scene.collection.objects[-1]
        far = None
        if name + "Far" in MESH:
            put(name + "Far", x, y, z, w, h, turn, col, tilt); far = bpy.context.scene.collection.objects[-1]
        things.append((ob, far, x, y, z, w, h, turn, rank(x, y, name.replace("Far", "")), name.startswith(STILL)))
    return mine, count


def at(d, r):
    """(height, width) of a plant of rank r at d studs; it sinks over about two studs of walking, the game takes .45 s"""
    q = d / TO
    for i, (upto, show, keep, wide) in enumerate(BANDS):
        if q <= upto or i == 3:
            gone = r > keep
            if not gone: return show, wide
            start = BANDS[i - 1][0] * TO
            return max(0, 1 - ((d - start) / 2) ** 2) if d - start < 2 and r <= BANDS[i - 1][2] else 0, wide


P.instances = recorded
_grow, _real = G.grow, G.real_meadow
P.grow = lambda put, g, eye=None: _grow(put, g, (0, -999))
P.real_meadow = lambda put, g, spot, wood, rev=None, eye=None, dark=1.0: _real(put, g, spot, wood, rev, (0, -999), dark)
bpy.ops.wm.read_factory_settings(use_empty=True); R.seed(5)
P.SCENES[place]("new")
sc = bpy.context.scene; sc.render.use_persistent_data = True
path = os.path.join(OUT_, "film-" + place); os.makedirs(path, exist_ok=True)
for f in range(N):
    u = f / (N - 1); bob = .10 * math.sin(f * .62)
    if place == "wood": eye = (-1 + 1.6 * u, -9 + 17 * u, P.gz(-1, -9 + 17 * u) + 5.6 + bob); look = (1 + u, 26 + 12 * u, 3.2)
    else: eye = (-16.4 + 1.5 * u, -9 + 19 * u, 8.6 + bob); look = (-3 + 1 * u, 24 + 2 * u, .8)
    sc.camera.location = eye; sc.camera.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    for ob, far, x, y, z, w, h, turn, r, still in things:
        d = math.hypot(x - eye[0], y - eye[1]); show, wide = (1, 1) if still or d < NEAR else at(d, r)
        use_far = far is not None and d >= NEAR; lens = d < 3
        ob.hide_render = lens or use_far or show <= .02
        if far: far.hide_render = not use_far or show <= .02
        t = far if use_far else ob
        t.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Diagonal((w * wide, w * wide, h * max(show, .02), 1))
    render(os.path.join(path, "%04d.png" % f), W, S)

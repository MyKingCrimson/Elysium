"""The captain's chart of the great whirlpool: rings, white arms and three real courses from one spot. Usage: python3 chart.py <out.jpg> (after `luau strokes.luau -a 100 9770 3000 2260 > /tmp/st.bin` and the three rides in /tmp/{good,straight,adrift}.trk)"""
import struct, sys, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
S, K = 2, 0.40 * 2                                  # drawn at twice the size
W, H = 2000, 1250
F = '/tmp/fonts/'
def font(n, s): return ImageFont.truetype({'t': F + 'cinzel.ttf', 'b': F + 'gelasio.ttf', 's': F + 'gelasio-semi.ttf', 'i': F + 'gelasio-it.ttf'}[n], s * S)
cx, cy = 620 * S, 660 * S
def at(x, z): return cx + (x - 9770) * K, cy + (z - 2260) * K
n = np.mgrid[0:H * S // 4, 0:W * S // 4]; r = np.hypot(n[1] * 4 - cx, n[0] * 4 - cy) / K
d = np.clip(1 - (r - 190) / 1810, 0, 1) ** 3.4 * .73 + .27 * np.exp(-np.maximum(r - 190, 0) / 110)
base = np.array([38, 58, 74.]) * (1 - d[..., None] * .82) + np.array([6, 10, 14.])
im = Image.fromarray(base.clip(0, 255).astype('uint8')).resize((W * S, H * S), Image.BICUBIC).convert('RGBA')
b = open('/tmp/st.bin', 'rb').read(); J, C = struct.unpack('<II', b[:8]); f = np.frombuffer(b[8:8 + J * C * 32], '<f4').reshape(C, J * 2, 4)
lay = Image.new('RGBA', im.size, (0, 0, 0, 0)); D = ImageDraw.Draw(lay)
for s in f:
    a = float(s[:, 3].max())
    if a < .12 or np.hypot(s[0, 0] - 9770, s[0, 2] - 2260) < 200: continue
    p = [at(*s[j, [0, 2]]) for j in range(0, J * 2, 2)] + [at(*s[j, [0, 2]]) for j in range(J * 2 - 1, 0, -2)]
    D.polygon(p, fill=(196, 212, 218, int(150 * min(a, 1))))
o = 8 + J * C * 32; J2, C2 = struct.unpack('<II', b[o:o + 8]); f = np.frombuffer(b[o + 8:o + 8 + J2 * C2 * 32], '<f4').reshape(C2, J2 * 2, 4)
for s in f: D.line([at(*s[j, [0, 2]]) for j in range(0, J2 * 2, 2)], (206, 220, 226, 210), 2 * S, joint='curve')
im.alpha_composite(lay); D = ImageDraw.Draw(im)
INK, MUTE = (232, 224, 208), (164, 172, 172)
def ring(rad, col, dash):
    m = int(2 * math.pi * rad * K / dash)
    for i in range(0, m, 2):
        a, b2 = i / m * 360, (i + 1) / m * 360; D.arc([cx - rad * K, cy - rad * K, cx + rad * K, cy + rad * K], a, b2, col, 2 * S)
ring(950, (210, 214, 206), 22 * S); ring(500, (222, 190, 140), 12 * S)
D.ellipse([cx - 190 * K, cy - 190 * K, cx + 190 * K, cy + 190 * K], fill=(8, 12, 16), outline=(214, 120, 88), width=3 * S)
def tag(x, y, a, c=''):
    w = max(D.textlength(a, font('s', 21)), D.textlength(c, font('i', 17)) if c else 0)
    D.text((x * S, y * S), a, INK, font('s', 21), anchor='mm', stroke_width=3 * S, stroke_fill=(14, 20, 26))
    if c: D.text((x * S, (y + 23) * S), c, INK, font('i', 17), anchor='mm', stroke_width=3 * S, stroke_fill=(14, 20, 26))
def track(name, col, end, wide=5):
    p = []
    for l in open('/tmp/%s.trk' % name):
        v = l.split(); q = (float(v[1]), float(v[3])); R = float(v[7])
        if R > 1290: break
        p.append(at(*q))
        if 'taken' in v[12]: break
    D.line(p, (12, 16, 20), (wide + 4) * S, joint='curve'); D.line(p, col, wide * S, joint='curve')
    (x, y), (u, w) = p[-1], p[-12]; a = math.atan2(y - w, x - u); L = 20 * S
    D.polygon([(x + L * math.cos(a), y + L * math.sin(a)), (x + L * .6 * math.cos(a + 2.3), y + L * .6 * math.sin(a + 2.3)), (x + L * .6 * math.cos(a - 2.3), y + L * .6 * math.sin(a - 2.3))], fill=col)
    return p[0]
GOOD, STR, ADR = (150, 206, 170), (232, 176, 96), (220, 104, 82)
track('good', GOOD, 1); track('straight', STR, 0); st = track('adrift', ADR, 0)
D.ellipse([st[0] - 9 * S, st[1] - 9 * S, st[0] + 9 * S, st[1] + 9 * S], fill=INK, outline=(12, 16, 20), width=2 * S)
tag(620, 90, 'The long drift', '2,400 to 950 studs'); tag(620, 385, 'The race', '950 to 500'); tag(620, 517, 'Black water', '500 to 190'); tag(620, 655, 'The brim')
# the page beside it
P = ImageDraw.Draw(im); P.rectangle([1200 * S, 0, W * S, H * S], fill=(20, 19, 18)); X = 1250
D.text((X * S, 44 * S), 'The great whirlpool', INK, font('t', 38)); D.text((X * S, 100 * S), 'Three courses from one spot, 720 studs out, same ship', MUTE, font('i', 21))
y = 150
for col, a, c in [(GOOD, 'Slanting out with the stream', 'Free of the race in 63 seconds.'), (STR, 'Bow straight out', 'Shows her side to the stream. Lost in 24 seconds.'), (ADR, 'Sails set, nobody steering', 'Lost in 27 seconds.')]:
    D.line([(X * S, (y + 14) * S), ((X + 44) * S, (y + 14) * S)], col, 6 * S); D.text(((X + 62) * S, y * S), a, INK, font('s', 23)); D.text(((X + 62) * S, (y + 30) * S), c, MUTE, font('b', 20)); y += 76
y += 14; D.text((X * S, y * S), 'White water and dark water', INK, font('t', 25)); y += 42
for l in ['White arms pull three times as hard as the dark roads', 'between them. One passes under a ship about every', '22 seconds: hold your own on the white, gain on the dark.']: D.text((X * S, y * S), l, (206, 202, 192), font('b', 21)); y += 29
y += 26; D.text((X * S, y * S), 'Last sure point to turn back', INK, font('t', 25)); y += 44
cols = [X, X + 270, X + 415, X + 560]
for x, t in zip(cols[1:], ['full sail', 'every sail', 'full hold']): D.text((x * S, y * S), t, MUTE, font('i', 19))
y += 30
for row in [('Coaster', 760, 600, 840), ('Longship', 640, 660, 700), ('White-oak', 780, 760, 820), ('Jaeger', 720, 720, 760)]:
    D.line([(X * S, (y - 2) * S), ((W - 50) * S, (y - 2) * S)], (58, 54, 50), S)
    for x, t in zip(cols, row): D.text((x * S, (y + 5) * S), str(t), INK if x == X else (206, 202, 192), font('s' if x == X else 'b', 22))
    y += 38
D.text((X * S, (y + 6) * S), 'Studs from the middle; out from 9 of 12 sides, best steering.', MUTE, font('i', 18)); y += 52
D.text((X * S, y * S), 'Inside that', INK, font('t', 25)); y += 42
for l in ['Throw cargo over the side: a full hold is dragged a third', 'harder. Brace on the white. Set every sail and pray for', 'the wind, or take a line from a ship further out.', '', 'Over the brim, a hull with more than 35 percent left goes', 'down the Falls whole, without her mast. A weaker one', 'breaks, and her crew comes up among the wreckage.']: D.text((X * S, y * S), l, (206, 202, 192), font('b', 21)); y += 29
im.convert('RGB').resize((W, H), Image.LANCZOS).save(sys.argv[1], quality=93)

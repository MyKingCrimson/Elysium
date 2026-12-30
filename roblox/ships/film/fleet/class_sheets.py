"""The numbered set of one class: pictures with their facts. python3 class_sheets.py <folder of v_*.jpg> <folder of bp*.jpg (bench)> <out folder>. Fonts in /tmp/fonts (Cinzel, Gelasio)."""
import sys
from PIL import Image, ImageDraw, ImageFont
shots, bench, out = sys.argv[1:4]
F = lambda n, s: ImageFont.truetype('/tmp/fonts/%s.ttf' % n, s)
BG, INK, SOFT, MUTE = (20, 19, 18), (232, 224, 208), (206, 202, 192), (158, 160, 156)
def wrap(d, t, f, w):
    o = ['']
    for q in t.split():
        if d.textlength((o[-1] + ' ' + q).strip(), font=f) > w: o.append(q)
        else: o[-1] = (o[-1] + ' ' + q).strip()
    return o
BOATS = [
    ('one_skiff', 'Harbour skiff', 'Chalk blue paint worn to the wood, two oars, lobster pots. No sail and no weapon. The first boat anyone owns.', [('Price', '30 gold, in every harbour'), ('Length', '27 studs'), ('Speed', '24 studs a second, wind or none'), ('Hull', '120'), ('Aboard', '1 or 2, holds 4 crates')]),
    ('one_coaster', 'Orchard coaster', 'The Orchard fishing boat: apple green, the apple bough on her sail, net on its boom, one bow on the rail.', [('Price', '120 gold'), ('Length', '45 studs'), ('Speed', '40 studs a second in a fair wind'), ('Hull', '320'), ('Aboard', 'up to 4 hired hands, holds 14 crates')]),
    ('one_bell', 'Bell tender', "The diving boat of Siren's End: black tar, a white salt edge, bone at the bow, a bronze bell lashed on deck.", [('Price', "340 gold, 8 ship timbers, 6 copper bars, at StormWall and Siren's End"), ('Length', '51 studs'), ('Speed', '30 studs a second, slow to turn'), ('Hull', '460'), ('Aboard', 'up to 6 hired hands, holds 24 crates')]),
]
PW, PH, W = 1280, 720, 2000
def one():
    im = Image.new('RGB', (W, 3 * PH + 40), BG); d = ImageDraw.Draw(im)
    for i, (k, name, line, facts) in enumerate(BOATS):
        y = i * (PH + 20); im.paste(Image.open(f'{shots}/v_{k}.jpg').resize((PW, PH), Image.LANCZOS), (0, y)); x = PW + 50; y += 60
        d.text((x, y), name, INK, F('cinzel', 44)); y += 76
        for l in wrap(d, line, F('gelasio-it', 29), W - x - 40): d.text((x, y), l, SOFT, F('gelasio-it', 29)); y += 40
        y += 30
        for a, b in facts:
            d.text((x, y), a, MUTE, F('gelasio-semi', 27))
            for l in wrap(d, b, F('gelasio', 27), W - x - 170): d.text((x + 130, y), l, INK, F('gelasio', 27)); y += 38
            y += 16
    im.save(out + '/1-three-boats.jpg', quality=92)
def grid(name, cells):
    w, h, cap = 990, 557, 92; im = Image.new('RGB', (W, 2 * (h + cap) + 10), BG); d = ImageDraw.Draw(im)
    for i, (p, a, b) in enumerate(cells):
        x, y = (i % 2) * (w + 20), (i // 2) * (h + cap + 10); im.paste(Image.open(p).resize((w, h), Image.LANCZOS), (x, y))
        d.text((x + 16, y + h + 8), a, INK, F('gelasio-semi', 30)); d.text((x + 16, y + h + 48), b, SOFT, F('gelasio', 25))
    im.save(f'{out}/{name}.jpg', quality=92)
def helm():
    h = 600; im = Image.new('RGB', (W, 3 * (h + 16)), BG); d = ImageDraw.Draw(im)
    for i, (k, a, b) in enumerate([('see_skiff', 'Skiff', 'The rower faces the stern, as rowers do. You look ahead.'), ('see_coaster', 'Coaster', 'The sail turns see-through where it hides your course.'), ('see_bell', 'Bell tender', 'The bell lies low in front of you and turns see-through too. It is solid for everybody else.')]):
        s = Image.open(f'{shots}/v_{k}.jpg').resize((1500, 844), Image.LANCZOS).crop((90, 150, 1410, 150 + h)); y = i * (h + 16); im.paste(s, (0, y)); x = 1370
        d.text((x, y + 70), a, INK, F('cinzel', 42)); y += 146
        for l in wrap(d, b, F('gelasio', 29), W - x - 40): d.text((x, y), l, SOFT, F('gelasio', 29)); y += 42
    im.save(out + '/2-from-the-helm.jpg', quality=92)
one(); helm()
grid('3-parts-and-damage', [(bench + '/bp1.jpg', 'Coaster with parts from the harbours', 'Iron beak, painted eyes, iron strakes, deeper keel, red lantern. Sails furled.'), (bench + '/bp2.jpg', "Bell tender with parts from Siren's End", 'Salt-drake skull, leviathan-hide skin, drowned lantern.'),
    (bench + '/bp3.jpg', 'Mast shot away', 'It breaks above the deck and goes over the side with its sail. The stump stays.'), (bench + '/bp4.jpg', 'What is left on the sea bed', 'Every boat has a wreck of its own in two halves. Here the coaster.')])

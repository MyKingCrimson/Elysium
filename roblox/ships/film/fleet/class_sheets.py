"""The numbered set of classes one and two: pictures with their facts. Plain sails, by the user's word of Dec 30. python3 class_sheets.py <folder of v_*.jpg> <folder of bp*.jpg (bench)> <out folder>. Fonts in /tmp/fonts (Cinzel, Gelasio)."""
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
ONE = [
    ('one_skiff', 'Harbour skiff', 'Chalk blue paint worn to the wood, rope along both sides, two oars, lobster pots. No sail and no weapon. The first boat anyone owns.', [('Price', '30 gold, in every harbour'), ('Length', '27 studs'), ('Speed', '24 studs a second, wind or none'), ('Hull', '120'), ('Aboard', '1 or 2, holds 4 crates')]),
    ('one_coaster', 'Orchard coaster', 'The Orchard fishing boat: apple green over cream, a rolled stem, carved studs, a stove in the cabin, the net on its boom. Plain cream sails.', [('Price', '120 gold, in every harbour'), ('Length', '45 studs'), ('Speed', '40 studs a second in a fair wind'), ('Hull', '320'), ('Aboard', 'up to 4 hired hands, holds 14 crates')]),
    ('one_bell', 'Bell tender', "The diving boat of Siren's End: black tar, a white salt edge, whale bone at the bow and along the rail, a bronze bell lashed on deck.", [('Price', "340 gold, 8 ship timbers, 6 copper bars, at StormWall and Siren's End"), ('Length', '51 studs'), ('Speed', '30 studs a second, slow to turn'), ('Hull', '460'), ('Aboard', 'up to 6 hired hands, holds 24 crates')]),
]
TWO = [
    ('one_cutter', 'Storm cutter', "StormWall's pilot boat, the fastest of the seven. A carved storm bird under the bowsprit, green copper on her bottom, a lightning rod on the mast.", [('Price', '620 gold, 12 ship timbers, 8 sailcloth, 6 copper bars, at StormWall'), ('Length', '78 studs'), ('Speed', '58 studs a second'), ('Hull', '640'), ('Aboard', 'up to 8 hired hands, holds 20 crates')]),
    ('one_lifter', "Breaker's lifter", 'Two old hulls, a gantry and a great drum of rope. Iron plates over the holes, a wreck slung between the hulls, finds lashed on deck.', [('Price', '780 gold, 20 ship timbers, 10 iron bars, at AshenFell'), ('Length', '89 studs, 45 wide'), ('Speed', '32 studs a second, turns like a barn'), ('Hull', '980'), ('Aboard', 'up to 10 hired hands, holds 48 crates')]),
    ('one_cog', 'Orchard cog', 'The cargo ship. Round as a barrel, frames outside the planking, a wooden fort at each end on carved knees, a crate on the boom.', [('Price', '860 gold, 26 ship timbers, 6 sailcloth, at Hearthholm'), ('Length', '97 studs'), ('Speed', '36 studs a second'), ('Hull', '1,100'), ('Aboard', 'up to 12 hired hands, holds 72 crates')]),
    ('one_longship', 'Dalbry longship', "A wolf's head with teeth and a carved mane, ribbons cut into both necks, painted shields. Twenty oars: the crew rows her under small sail.", [('Price', '900 gold, 18 ship timbers, 6 sailcloth, at Dalbry'), ('Length', '105 studs'), ('Speed', '52 studs a second, runs up any beach'), ('Hull', '760'), ('Aboard', 'up to 20 hired hands, holds 30 crates')]),
]
PW, PH, W = 1280, 720, 2000
def facts(name, ships):
    im = Image.new('RGB', (W, len(ships) * (PH + 20) - 20), BG); d = ImageDraw.Draw(im)
    for i, (k, title, line, rows) in enumerate(ships):
        y = i * (PH + 20); im.paste(Image.open(f'{shots}/v_{k}.jpg').resize((PW, PH), Image.LANCZOS), (0, y)); x = PW + 50; y += 50
        d.text((x, y), title, INK, F('cinzel', 44)); y += 76
        for l in wrap(d, line, F('gelasio-it', 29), W - x - 40): d.text((x, y), l, SOFT, F('gelasio-it', 29)); y += 40
        y += 26
        for a, b in rows:
            d.text((x, y), a, MUTE, F('gelasio-semi', 27))
            for l in wrap(d, b, F('gelasio', 27), W - x - 170): d.text((x + 130, y), l, INK, F('gelasio', 27)); y += 38
            y += 14
    im.save(f'{out}/{name}.jpg', quality=92)
def grid(name, cells):
    w, h, cap = 992, 558, 120
    im = Image.new('RGB', (2 * w + 16, (len(cells) + 1) // 2 * (h + cap)), BG); d = ImageDraw.Draw(im)
    for i, (p, a, b) in enumerate(cells):
        x, y = i % 2 * (w + 16), i // 2 * (h + cap); im.paste(Image.open(p).resize((w, h), Image.LANCZOS), (x, y))
        d.text((x + 16, y + h + 10), a, INK, F('cinzel', 32))
        for n, l in enumerate(wrap(d, b, F('gelasio', 25), w - 32)[:2]): d.text((x + 16, y + h + 50 + n * 30), l, SOFT, F('gelasio', 25))
    im.save(f'{out}/{name}.jpg', quality=92)
V = lambda k: f'{shots}/v_{k}.jpg'
if __name__ == '__main__':
    facts('1-small-boats', ONE); facts('2-small-ships', TWO)
    grid('3-close-to-the-timber', [(V('near_skiff'), 'Skiff', 'New planks over old holes, rope and corks along her side.'), (V('near_coaster'), 'Coaster', 'Rolled stem, carved studs, anchor on the bow, floats on the net.'), (V('near_bell'), 'Bell tender', 'Bronze gone green, bone pegs along the rail, fenders of old rope.'), (V('near_cutter'), 'Storm cutter', 'The storm bird, its wing laid back along the planking. A net under the bowsprit.'),
        (V('trade_lifter'), 'Lifter at work', 'Sails furled, the bow of an old boat hanging in her slings.'), (V('near_cog'), 'Cog', 'The stern fort, thick frames outside the planks, beam ends through the side.'), (V('near_longship'), 'Longship', "The wolf's ears stand 32 studs above the water."), (V('row_longship'), 'Longship under oars', 'Rowers and oars pull together, ten a side.')])
    grid('4-from-the-wheel', [(V('see_cutter'), 'Storm cutter', "The game's own camera, straight behind. Sails turn see-through where they hide your course."), (V('see_lifter'), 'Lifter', 'You look through the gantry.'), (V('see_cog'), 'Cog', 'You steer from the stern fort.'), (V('see_longship'), 'Longship', 'The tiller is beside you, the crew in front.')])
    grid('5-parts-and-damage', [(V('fit_cutter'), 'Cutter with fitted parts', 'Iron beak, painted eyes, iron strakes, a cold lantern, dark storm sails.'), (V('fit_coaster'), 'Coaster with fitted parts', 'Iron beak, painted eyes, iron strakes, red lantern. Sails furled.'),
        (V('fit_bell'), 'Bell tender with fitted parts', 'A drake skull at the bow, hide plating, the lantern of a drowned ship.'), (V('near_lifter'), 'What the lifter carries', 'Sprung planks, bare ribs and weed, two slings under the keel, the drum behind.'), (V('lost_lifter'), 'One mast shot away', 'The lifter keeps her second mast and sails on, slower.'), (bench + '/bp4.jpg', 'On the sea bed', 'Every ship has a wreck of her own in two halves. Here the cog.')])

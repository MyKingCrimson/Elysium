import sys
from PIL import Image, ImageDraw, ImageFont
src, out = '/tmp/inj/chart', '/mnt/project-files/wounds-v2/'
BG, INK, SOFT, WINE = (20, 17, 15), (233, 227, 217), (160, 150, 138), (196, 96, 90)
def font(sz, bold=False):
    for f in ['/usr/share/fonts/truetype/dejavu/DejaVuSerif%s.ttf' % ('-Bold' if bold else '')]:
        try: return ImageFont.truetype(f, sz)
        except OSError: pass
    return ImageFont.load_default()
T = 420
CAUSE = {'cut': 'Cut (sword, axe)', 'pierce': 'Stab (dagger, spear)', 'blunt': 'Blunt (mace, staff, fists)'}
LEVEL = ['Bruised', 'Wounded', 'Broken']
NAMES = {
 'Head': [['nick', 'scalp laceration, bleeds hard', 'scalp split over a sunken skull'], ['puncture', 'deep puncture', 'puncture over a sunken skull'], ['goose egg', 'goose egg + split skin', 'depressed skull fracture']],
 'Eyes': [['brow nick', 'cut brow + black eye', 'socket broken, swollen shut'], ['brow prick', 'puncture + black eye', 'socket broken, swollen shut'], ['black eye', 'black eye + split brow', 'socket broken, swollen shut']],
 'Torso': [['nick', 'gaping laceration (fat, muscle)', 'laceration over broken ribs'], ['puncture', 'deep stab', 'stab over broken ribs'], ['bruise banded on the ribs', 'rib bruise + scrape', 'broken ribs, sunken step']],
 'Core': [['nick', 'gaping laceration', 'laceration in a deep flank bruise'], ['puncture', 'deep stab', 'stab in a deep flank bruise'], ['bruise', 'deep flank bruise', 'crushed side, spreading bruise']],
 'Arms': [['nick', 'laceration along the limb', 'open fracture, bone through'], ['puncture', 'spear wound', 'open fracture, bone through'], ['bruise + scrape', 'split skin', 'closed fracture, bent limb']],
 'Legs': [['nick', 'laceration along the limb', 'open fracture, bone through'], ['puncture', 'spear wound', 'open fracture, bone through'], ['bruise + scrape', 'split skin', 'closed fracture, bent limb']],
}
def sheet(area, prefix='', title=None):
    left, top = 230, 120
    im = Image.new('RGB', (left + 3 * T + 40, top + 3 * (T + 44) + 20), BG)
    d = ImageDraw.Draw(im)
    d.text((24, 26), title or area, font=font(40, True), fill=INK)
    for j, lv in enumerate(LEVEL):
        d.text((left + j * T + T // 2, top - 26), lv, font=font(26, True), fill=WINE if j == 2 else INK, anchor='mm')
    for i, cause in enumerate(CAUSE):
        y = top + i * (T + 44)
        d.multiline_text((20, y + T // 2), CAUSE[cause].replace(' (', '\n('), font=font(22), fill=INK, anchor='lm')
        for j in range(3):
            t = Image.open(f'{src}/{prefix}{area}_{cause}_{j}.jpg').resize((T - 10, T - 10), Image.LANCZOS)
            im.paste(t, (left + j * T, y))
            d.text((left + j * T + (T - 10) // 2, y + T + 6), NAMES[area][i][j], font=font(19), fill=SOFT, anchor='ma')
    return im
for a in ['Head', 'Eyes', 'Torso', 'Core', 'Arms', 'Legs']:
    sheet(a).save(out + f'wounds-v4-anatomy-{a.lower()}.jpg', quality=88)
for a in ['Torso', 'Arms', 'Eyes']:
    sheet(a, 'dark_', a + ' (dark skin)').save(out + f'wounds-v4-anatomy-{a.lower()}-dark-skin.jpg', quality=88)

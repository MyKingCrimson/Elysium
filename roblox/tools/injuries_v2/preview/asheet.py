from PIL import Image, ImageDraw, ImageFont
src, out = '/tmp/inj/achart', '/mnt/project-files/wounds-v2/'
BG, INK, SOFT, WINE = (20, 17, 15), (233, 227, 217), (160, 150, 138), (196, 96, 90)
font = lambda sz, b=False: ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif%s.ttf' % ('-Bold' if b else ''), sz)
T = 420
CAUSE = {'cut': 'Cut (sword, axe)', 'pierce': 'Stab (dagger, spear)', 'blunt': 'Blunt (mace, staff, fists)'}
LEVEL = ['Bruised', 'Wounded', 'Broken']
NAMES = {
 'plate': [['scraped finish', 'gouged through, bleeding', 'torn open, wound inside'], ['dimpled', 'punched through, bleeding', 'spear hole, bleeding'], ['small dent', 'deep dent', 'cracked open, bleeding']],
 'mail': [['scraped rings', 'rings cut, bleeding', 'rings cut wide, soaked'], ['dimpled', 'rings burst, bleeding', 'wide burst, soaked'], ['pressed in', 'deep press', 'rings burst, bleeding']],
 'leather': [['scored', 'cut through, bleeding', 'cut wide, soaked'], ['pricked', 'pierced, bleeding', 'pierced, soaked'], ['scuffed', 'crushed', 'split, bleeding, soaked']],
 'cloth': [['nicked', 'torn, blood soaking in', 'torn wide, soaked'], ['pricked', 'holed, soaking', 'holed, soaked'], ['scuffed', 'scuffed, spotting', 'soaked through']],
}
for mat in NAMES:
    left, top = 230, 120
    im = Image.new('RGB', (left + 3 * T + 40, top + 3 * (T + 44) + 20), BG)
    d = ImageDraw.Draw(im)
    d.text((24, 26), mat.capitalize() + ' armour', font=font(40, True), fill=INK)
    for j, lv in enumerate(LEVEL):
        d.text((left + j * T + T // 2, top - 26), lv, font=font(26, True), fill=WINE if j == 2 else INK, anchor='mm')
    for i, cause in enumerate(CAUSE):
        y = top + i * (T + 44)
        d.multiline_text((20, y + T // 2), CAUSE[cause].replace(' (', '\n('), font=font(22), fill=INK, anchor='lm')
        for j in range(3):
            im.paste(Image.open(f'{src}/arm_{mat}_{cause}_{j}.jpg').resize((T - 10, T - 10), Image.LANCZOS), (left + j * T, y))
            d.text((left + j * T + (T - 10) // 2, y + T + 6), NAMES[mat][i][j], font=font(19), fill=SOFT, anchor='ma')
    im.save(out + f'wounds-v5-armour-{mat}.jpg', quality=88)
h = Image.new('RGB', (1280, 640)); h.paste(Image.open(src + '/hero.jpg'), (0, 0)); h.paste(Image.open(src + '/hero_night.jpg'), (640, 0))
h.save(out + 'wounds-v5-armour-fighter-day-night.jpg', quality=90)

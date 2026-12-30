"""The four pictures of wounds on real armour, before and after. python3 dressed_sheets.py OUTDIR PART OF   (run in the folder with dressed.html, armour.js, old.js, new.js; OF side by side), then: ... OUTDIR sheets"""
import os, subprocess, sys
T, O = 'tiles', sys.argv[1]; os.makedirs(O, exist_ok=True)
SIDE = [('Steel', 'claw3', 'side', 'Steel plate, claws'), ('Steel', 'cut3', 'side', 'Steel plate, cut'), ('IronMed', 'claw3', 'side', 'Iron, claws'), ('Wayfarer', 'claw3', 'side', 'Leather, claws'), ('MithralArcane', 'claw3', 'side', 'Mystic robe, claws'), ('bare', 'blunt3', 'low', 'Skin, bruises')]
NEW = [[('Steel', 'claw3', 'quarter', 'Steel plate, claws'), ('Steel', 'bite3', 'chest', 'Steel plate, bite'), ('Steel', 'blunt2', 'chest', 'Steel plate, a heavy blow'), ('Steel', 'blunt3', 'chest', 'Steel plate, split by a mace'),
        ('Wayfarer', 'cut3', 'quarter', 'Leather, cut'), ('Wayfarer', 'blunt2', 'chest', 'Leather, a heavy blow'), ('MithralArcane', 'claw3', 'quarter', 'Mystic robe, claws'), ('IronMed', 'cut3', 'quarter', 'Iron, cut'), ('Steel', 'cut3', 'quarter', 'Steel plate, cut'), ('IronMed', 'claw3', 'quarter', 'Iron, claws')]]
SKIN = [(s, b, v, f'{n}, {t}') for s, n in (('bare', 'Light skin'), ('dark', 'Dark skin')) for b, v, t in (('blunt1', 'face', 'bruised'), ('blunt2', 'face', 'black eye, egg'), ('blunt3', 'face', 'eye swollen shut'), ('blunt3', 'chest', 'broken ribs'), ('blunt3', 'limb', 'broken shin'))]
jobs = [('old', *j[:3]) for j in SIDE] + [('new', *j[:3]) for j in SIDE + NEW[0] + SKIN] + [('old', *j[:3]) for j in SKIN[:5]]; seen = list(dict.fromkeys(jobs)); name = lambda f, c, w, v: f'{T}-{f}/{c}-{w}-dry_0_{v}.jpg'
if sys.argv[2] != 'sheets':
    mine = seen[int(sys.argv[2])::int(sys.argv[3])]
    for f in ('old', 'new'):
        run = [f'{c}-{w}-dry@0@{v}' for q, c, w, v in mine if q == f]
        if run: subprocess.run(['node', 'creature.cjs', f'{T}-{f}', '520', '520', *run], check=True, env={**os.environ, 'PAGE': 'dressed.html', 'FRAMES': f})
else:
    def sheet(out, tiles, cols, width=480): subprocess.run(['montage', '-font', '/usr/share/fonts/truetype/freefont/FreeSerif.ttf', '-pointsize', '26', '-fill', '#EDE6D8', '-background', '#1d1a20', *[a for label, p in tiles for a in ('-label', label, p)], '-resize', f'{width}x', '-tile', f'{cols}x', '-geometry', '+6+6', '-quality', '92', f'{O}/{out}'], check=True)
    sheet('1-lying-on-it-before-and-after.jpg', [(f'{w}: {j[3]}', name(f, *j[:3])) for f, w in (('old', 'Before'), ('new', 'Now')) for j in SIDE], 6)
    sheet('2-on-the-games-own-armour.jpg', [(j[3], name('new', *j[:3])) for j in NEW[0]], 5, 520)
    sheet('3-bruises.jpg', [(f'Before: {j[3].split(", ", 1)[1]}', name('old', *j[:3])) for j in SKIN[:5]] + [(f'Now: {j[3]}', name('new', *j[:3])) for j in SKIN], 5)

"""Renders and labels the creature wound sheets. Deletes nothing: python3 sheets.py <new folder for tiles>"""
import subprocess, sys, os
T = sys.argv[1]; O = '/mnt/project-files/wounds-v2/creature-wounds'; os.makedirs(O, exist_ok=True)
def shots(d, w, h, jobs): subprocess.run(['node', 'creature.cjs', f'{T}/{d}', str(w), str(h), *jobs], check=True, timeout=110)
LOOK = ['-font', '/usr/share/fonts/truetype/freefont/FreeSerif.ttf', '-pointsize', '26', '-fill', '#EDE6D8', '-background', '#1d1a20']
def sheet(out, tiles, width, cols):
    args = ['montage', *LOOK]
    for label, path in tiles: args += ['-label', label, f'{T}/{path}']
    subprocess.run([*args, '-resize', f'{width}x', '-tile', f'{cols}x', '-geometry', '+6+6', out], check=True)
S = [('bare', 'Skin'), ('dark', 'Dark skin'), ('garment', 'Cloth'), ('leather', 'Leather'), ('mail', 'Mail'), ('plate', 'Plate')]
shots('A', 480, 480, [f'{s}-{c}-dry@0@chest' for c in ('claw', 'bite') for s, _ in S])
rows = ['bare-claw-dry,garment-claw-dry,leather-claw-dry,plate-claw-dry', 'dark-bite-dry,garment-bite-dry,mail-bite-dry,plate-bite-dry']
shots('B', 1500, 440, [r + '@0@row' for r in rows])
shots('C', 480, 480, [f'garment-{c}-{w}@0@flap' for c in ('cut', 'claw', 'bite') for w in ('dry', 'under', 'soaked')])
shots('D', 480, 480, [f'{c}-dry@{f}@chest' for c in ('garment-claw', 'bare-bite') for f in (0, 6, 9, 13, 18)])
shots('E', 480, 480, [f'{s}-{c}-dry@0@face' for s in ('bare', 'dark') for c in ('claw', 'bite')])
sheet(f'{O}/1-claws-and-bites-on-every-surface.jpg', [(f'{n}, {c}', f'A/{s}-{c}-dry_0_chest.jpg') for c in ('claw', 'bite') for s, n in S], 480, 6)
name = lambda r: (r + '@0@row').replace(',', '_').replace('@', '_')[:90] + '.jpg'
sheet(f'{T}/b.jpg', [('Claws: skin, cloth, leather, plate', 'B/' + name(rows[0])), ('Bites: dark skin, cloth, mail, plate', 'B/' + name(rows[1]))], 1500, 1)
sheet(f'{T}/e.jpg', [(f'{n}, {c}', f'E/{s}-{c}-dry_0_face.jpg') for s, n in S[:2] for c in ('claw', 'bite')], 366, 4)
subprocess.run(['convert', '-background', '#1d1a20', '-gravity', 'center', f'{T}/b.jpg', f'{T}/e.jpg', '-append', f'{O}/2-whole-bodies-and-faces.jpg'], check=True)
sheet(f'{O}/3-dry-under-water-soaked.jpg', [(f'{c}, {n}', f'C/garment-{c.lower()}-{w}_0_flap.jpg') for c in ('Cut', 'Claw', 'Bite') for w, n in (('dry', 'dry'), ('under', 'under water'), ('soaked', 'just out of the sea'))], 480, 3)
sheet(f'{O}/4-mend-closes-them.jpg', [('open' if f == 0 else '%.1f s' % (f / 10 - .3), f'D/{c}-dry_{f}_chest.jpg') for c in ('garment-claw', 'bare-bite') for f in (0, 6, 9, 13, 18)], 480, 5)
subprocess.run(['montage', *[f'{O}/{n}' for n in sorted(os.listdir(O))], '-resize', '1000x', '-tile', '2x', '-geometry', '+4+4', f'{T}/all.jpg'], check=True)

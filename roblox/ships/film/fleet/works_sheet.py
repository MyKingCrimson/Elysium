"""The sheet of small works: one cutter without and with them, then each of the ten close up. python3 works_sheet.py <plain.jpg> <all.jpg> <out.jpg> <ten close-ups in the order of T>"""
import sys
from PIL import Image, ImageDraw, ImageFont
T = [('Caulking', 'Repairs made at sea', 'Water through leaks -15%'), ('Stem Bands', 'Ships rammed', 'Ramming +15%'), ('Bolt Racks', 'Bolts that struck home', 'Loading time -6%'), ('Taken Boards', 'Ships sunk or taken', 'Growing dread -12%'), ('Running Gear', 'Minutes under full sail', 'Gathers speed 9% faster'),
     ('Deck Lamps', 'Minutes at sea after dark', 'Lantern oil -18%'), ('Lashed Barrels', 'Voyages finished', 'Stores used -15%'), ('Grapnels', 'Ships boarded', 'Boarding reach +21%'), ('Storm Lines', 'Great waves outlived', 'Harm from waves -12%'), ('Sand Buckets', 'Fires outlived', 'Fires last 21% shorter')]
plain, full, out, *pics = sys.argv[1:]; W, H, C = 760, 456, 128; o = Image.new('RGB', (4 * W + 100, 110 + 920 + 100 + 3 * (H + C) + 20), (24, 21, 24)); d = ImageDraw.Draw(o)
serif, text = '/tmp/fonts/cinzel.ttf', '/tmp/fonts/gelasio.ttf'; ft = lambda f, s: ImageFont.truetype(f, s); INK, SOFT = (232, 222, 205), (178, 168, 156)
d.text((30, 24), 'The same ship, new and after many voyages', font=ft(serif, 50), fill=INK); w = (o.width - 60) // 2; h = int(w * .6)
for i, p in enumerate((plain, full)): o.paste(Image.open(p).resize((w, h), Image.LANCZOS).crop((0, 0, w, min(h, 920))), (20 + i * (w + 20), 110))
y = 110 + 940; d.text((30, y), 'Ten small works: the deed that earns each, and what three steps give', font=ft(serif, 50), fill=INK); y += 90
for i, (p, (n, deed, does)) in enumerate(zip(pics, T)):
    x, yy = 20 + (i % 4) * (W + 20), y + (i // 4) * (H + C)
    if i >= 8: x += W + 20
    o.paste(Image.open(p).resize((W, H), Image.LANCZOS), (x, yy)); d.text((x + 8, yy + H + 4), n, font=ft(serif, 34), fill=INK); d.text((x + 8, yy + H + 44), deed, font=ft(text, 28), fill=SOFT); d.text((x + 8, yy + H + 78), does, font=ft(text, 28), fill=INK)
o.save(out, quality=90)

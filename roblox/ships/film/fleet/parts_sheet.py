"""The sheet of ship parts: twelve models on twelve hulls, each with what it does. python3 parts_sheet.py <folder with pt_<part>.jpg, 1000 x 600> <out.jpg>"""
import sys
from PIL import Image, ImageDraw, ImageFont
A = [('SilentTusk', 'Silent Sickle', 'Ramming +35%'), ('StandingTooth', 'Standing Tooth', 'Ramming +20%, hull +8%'), ('DrownedBell', 'Drowned Bell', 'Waves hurt the hull 20% less'),
     ('CoilKeel', 'Coil Keel', 'Turns 14% better, climbs waves faster'), ('WhirlKeel', 'Whirl Keel', 'Gathers speed 18% faster'), ('ShellRudder', 'Shell Rudder', 'Turns 20% better'), ('ShoreShellPlating', 'Shore-shell Plating', 'Hull +25%, speed -4%')]
B = [('BoardingBridge', 'Boarding Bridges', 'Board from 70% further away'), ('ThornRail', 'Thorn Rail', 'Others must come twice as near to board you'), ('WetHides', 'Wet Hides', 'Fire on board goes out in half the time'),
     ('WaveBoard', 'Wave-board', 'Waves hurt 20% less, half the water on deck'), ('OilKettle', 'Oil Kettle', 'Fire bolts use half the oil, but she burns longer')]
d_, out = sys.argv[1:3]; W, H, C = 1000, 600, 110; o = Image.new('RGB', (3 * W + 80, 2 * 90 + 5 * (H + C) + 60), (24, 21, 24)); d = ImageDraw.Draw(o)
serif, text = '/tmp/fonts/cinzel.ttf', '/tmp/fonts/gelasio.ttf'
ft = lambda f, s: ImageFont.truetype(f, s); y = 30
for head, L in (('Prizes cut from leviathans', A), ('Gear from a shipyard, new', B)):
    d.text((40, y), head, font=ft(serif, 50), fill=(232, 222, 205)); y += 90
    for i, (n, name, does) in enumerate(L):
        x = 20 + (i % 3) * (W + 20); yy = y + (i // 3) * (H + C); o.paste(Image.open(f'{d_}/pt_{n}.jpg').resize((W, H - 10), Image.LANCZOS), (x, yy)); d.text((x + 14, yy + H - 4), name, font=ft(serif, 36), fill=(232, 222, 205)); d.text((x + 14, yy + H + 44), does, font=ft(text, 32), fill=(178, 168, 156))
    y += ((len(L) + 2) // 3) * (H + C)
o.crop((0, 0, o.width, y + 10)).save(out, quality=90)

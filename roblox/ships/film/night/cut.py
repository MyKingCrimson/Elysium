"""Lays the real interface (ui-lab pictures, --clear 1) over the drawn frames and cuts the film. python3 cut.py <frames parent> <hud folder> <out.mp4>"""
import subprocess, sys
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFont
src, hud, out = sys.argv[1:4]
W, H, FPS = 1600, 900, 24
F = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
small = ImageFont.truetype(F, 15)
@lru_cache(None)
def ui(n): return Image.open(f'{hud}/{n}.png').convert('RGBA').resize((W, H), Image.LANCZOS)
def pages(t): return 'book_0' if t < 1.9 else 'book_1' if t < 3.4 else 'book_3'
half = lambda name, last, first=0: lambda t: f'{name}_{min(first + int(t * 2), last):02d}'
SHOTS = [('refit', 132, pages), ('sail', 132, half('sail', 10)), ('dusk', 192, half('dusk', 16)), ('alone', 108, half('dusk', 16, 16)), ('blow', 128, half('blow', 12)), ('mend', 208, half('mend', 20))]
ff = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-', '-c:v', 'libx264', '-crf', '19', '-preset', 'medium', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out], stdin=subprocess.PIPE)
note = "Drawn from the game's own code, models and interface. Not a Roblox photo."
for name, n, over in SHOTS:
    for i in range(n):
        im = Image.open(f'{src}/f_{name}/{i:04d}.jpg')
        if over:
            u = ui(over(i / FPS))
            if name == 'refit': u = u.crop((0, 0, 669, H)) # ashore there is no wheel to show
            im.paste(u, (0, 0), u)
        ImageDraw.Draw(im).text((W - 16, H - 14), note, font=small, fill=(214, 206, 196), anchor='rs')
        k = min(1, (i + 1) / 9, (n - i) / 9) # a short breath of dark between the scenes
        if k < 1: im = im.point(lambda v: int(v * k))
        ff.stdin.write(im.tobytes())
ff.stdin.close(); ff.wait()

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
def pages(t): # the book over the refit
    at = [(0, 'refit_0'), (2, 'refit_1'), (4, 'refit_2'), (6, 'refit_3'), (8.6, 'refit_4'), (11, 'refit_5')]
    return [n for s, n in at if t >= s][-1]
SHOTS = [('refit', 360, pages), ('dusk', 150, lambda t: f'dusk_{int(t * 2):02d}'), ('beam', 168, None), ('mend', 192, lambda t: f'mend_{int(t * 2):02d}')]
ff = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-', '-c:v', 'libx264', '-crf', '19', '-preset', 'medium', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out], stdin=subprocess.PIPE)
note = "Drawn from the game's own code, models and interface. Not a Roblox photo."
for name, n, over in SHOTS:
    for i in range(n):
        im = Image.open(f'{src}/f_{name}/{i:04d}.jpg')
        if over:
            u = ui(over(i / FPS)); im.paste(u, (0, 0), u)
        ImageDraw.Draw(im).text((W - 16, H - 14), note, font=small, fill=(214, 206, 196), anchor='rs')
        k = min(1, (i + 1) / 9, (n - i) / 9) # a short breath of dark between the scenes
        if k < 1: im = im.point(lambda v: int(v * k))
        ff.stdin.write(im.tobytes())
ff.stdin.close(); ff.wait()

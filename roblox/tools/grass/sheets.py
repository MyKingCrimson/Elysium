"""Puts drawings under each other with a title and labels: python3 sheets.py OUT.png "Title" "One sentence" "Label=file.png" ..."""
import sys
from PIL import Image, ImageDraw, ImageFont
out, title, line, *rows = sys.argv[1:]; F = "/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf"
f = lambda s, b="": ImageFont.truetype(F % b, s)
ims = [(r.split("=", 1)[0], Image.open(r.split("=", 1)[1]).convert("RGB")) for r in rows]
ims = [(n, i.resize((1600, round(i.height * 1600 / i.width)), Image.LANCZOS)) for n, i in ims]
H = 130 + sum(i.height + 50 for _, i in ims) + 50; S = Image.new("RGB", (1600, H), (27, 35, 48)); d = ImageDraw.Draw(S)
d.text((28, 18), title, font=f(38, "-Bold"), fill=(236, 226, 204)); d.text((28, 74), line, font=f(23), fill=(200, 196, 186)); y = 120
for n, i in ims:
    d.text((28, y + 8), n, font=f(25, "-Bold"), fill=(214, 184, 120)); S.paste(i, (0, y + 48)); y += i.height + 50
d.text((28, y + 14), "Drawing, not a game photo. Plants stand where the game's own rules put them. Rock, people and trees are simple stand-ins.", font=f(20), fill=(160, 158, 152)); S.save(out, quality=90)

"""The sheet of small works: ships new and much-travelled at fighting distance, then every work with its three steps. python3 works_sheet.py <out.jpg> <folder of close-ups: wx_<Work><step>.jpg> <new.jpg old.jpg> ..."""
import os, re, sys
from PIL import Image, ImageDraw, ImageFont
data = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "CompanyData.lua")).read(); order = re.findall(r'"(\w+)"', re.search(r"Data\.WorkOrder = \{(.*?)\}", data, re.S).group(1)); S = lambda w, k: re.search(r'\n\t%s = \{.*?\b%s = "(.*?)"' % (w, k), data).group(1)
steps = lambda w: re.findall(r'"(.*?)"', re.search(r'\n\t%s = \{.*?looks = \{(.*?)\}' % w, data).group(1)); need = lambda w: [int(v) for v in re.search(r'\n\t%s = \{.*?need = \{(.*?)\}' % w, data).group(1).split(",")]
out, folder, *pairs = sys.argv[1:]; W = 2400; P = (W - 60) // 2; PH = P * 9 // 16; C = (W - 100) // 6; CH = C * 56 // 90; ROW = CH + 138; o = Image.new("RGB", (W, 120 + len(pairs) // 2 * (PH + 20) + 110 + 5 * ROW + 10), (24, 21, 24)); d = ImageDraw.Draw(o)
ft = lambda f, s: ImageFont.truetype(f"/tmp/fonts/{f}.ttf", s); INK, SOFT = (232, 222, 205), (178, 168, 156)
d.text((20, 30), "New from the yard", font=ft("cinzel", 50), fill=INK); d.text((40 + P, 30), "The same ship with all small works", font=ft("cinzel", 50), fill=INK); y = 115
for i, p in enumerate(pairs): o.paste(Image.open(p).convert("RGB").resize((P, PH), Image.LANCZOS), (20 + i % 2 * (P + 20), y + i // 2 * (PH + 20)))
y += len(pairs) // 2 * (PH + 20) + 14; d.text((20, y), "Ten small works, three steps each", font=ft("cinzel", 50), fill=INK); y += 86
def fit_text(x, yy, t, w):
    line = ""
    for word in t.split():
        if d.textlength(line + word, font=ft("gelasio", 25)) > w: d.text((x, yy), line, font=ft("gelasio", 25), fill=SOFT); yy += 29; line = ""
        line += word + " "
    d.text((x, yy), line, font=ft("gelasio", 25), fill=SOFT)
for i, w in enumerate(order):
    x, yy = 20 + i % 2 * (3 * C + 60), y + i // 2 * ROW; d.text((x, yy), S(w, "name"), font=ft("cinzel", 32), fill=INK); d.text((x + 3 * C + 8, yy + 6), S(w, "deed") + ": " + ", ".join(map(str, need(w))), font=ft("gelasio", 26), fill=SOFT, anchor="ra")
    for n in range(3): o.paste(Image.open(f"{folder}/wx_{w}{n + 1}.jpg").convert("RGB").resize((C, CH), Image.LANCZOS), (x + n * (C + 4), yy + 42)); fit_text(x + n * (C + 4) + 4, yy + CH + 46, steps(w)[n], C - 12)
o.save(out, quality=90)

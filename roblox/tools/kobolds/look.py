"""python3 look.py MODELS OUT PAGE.jpg   Near, Mid and Far of every kobold side by side, close up and at the size they are seen at. Uses the film's view.html and shoot.js in MODELS."""
import json, subprocess, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
SRC, OUT = Path(sys.argv[1]), Path(sys.argv[2]); L = ["claw", "horn", "scale", "tail", "full", "young"]; D = ["Near", "Mid", "Far"]
W, H = 420, 380; page = Image.new("RGB", (W * 6, H * 3 + 200)); w = []
for n in L:
    z = np.load(OUT / f"{n}_look.npz"); names = [b["n"] for b in json.load(open(SRC / f"{n}_bones.json"))]
    for d in D:
        t, F = f"{n}{d}", z[d + "|F"].ravel(); raw = b""; pos = {}; uv = z[d + "|UV"].copy(); uv[:, 1] = 1 - uv[:, 1]
        for k, a in dict(P=z[d + "|v"][F].astype("f4"), N=z[d + "|N"].astype("f4"), UV=uv.astype("f4"), k=z[d + "|k"][F].astype("u2"), w=z[d + "|w"][F].astype("f4")).items(): pos[k] = len(raw); b = a.tobytes(); raw += b + b"\0" * (-len(b) % 4)
        (SRC / f"{t}_mesh.bin").write_bytes(raw); json.dump(dict(n=len(F), **pos), open(SRC / f"{t}_mesh.json", "w")); (SRC / f"{t}_bones.json").write_text((SRC / f"{n}_bones.json").read_text())
        for e in ("", "_glow"): Image.open(SRC / f"{n}{e}.png").save(SRC / f"{t}{e}.png")
        m = np.load(SRC / (("" if n == "tail" else n + "_") + "walk_clip.npz"))["m"][[70]].repeat(2, 0); m.astype("f4").transpose(0, 1, 3, 2).tofile(SRC / f"lk_{t}.bin"); s = .72 if n == "young" else 1; far = dict(Near=36, Mid=60, Far=110)[d] * 2.5
        json.dump(dict(f=[dict(eye=[17 * s, -25 * s, 9 * s], at=[-.4, 0, 4.6 * s], fov=27), dict(eye=[far * .56, -far * .82, 9], at=[0, 0, 4], fov=20)]), open(SRC / f"lk_{t}.json", "w")); w.append(t)
from concurrent.futures import ThreadPoolExecutor
def shoot(t): subprocess.run(["node", str(SRC / "shoot.js"), t, f"lk_{t}", str(SRC / f"l_lk_{t}"), str(W), str(H), "0", "1", "9"], stdout=subprocess.DEVNULL)
list(ThreadPoolExecutor(4).map(shoot, w)); g = ImageDraw.Draw(page)
for i, n in enumerate(L):
    for j, d in enumerate(D):
        page.paste(Image.open(SRC / f"l_lk_{n}{d}/00000.jpg"), (W * i, H * j)); g.text((W * i + 10, H * j + 10), f"{n} {d}  {len(np.load(OUT / f'{n}_look.npz')[d + '|F'])}", fill="black")
        page.paste(Image.open(SRC / f"l_lk_{n}{d}/00001.jpg").crop((W // 2 - 70, H // 2 - 100, W // 2 + 70, H // 2 + 100)), (W * i + 140 * j, H * 3))
page.save(sys.argv[3], quality=92)
for t in w:
    for p in SRC.glob(f"{t}*"): p.unlink()
    for p in SRC.glob(f"lk_{t}*"): p.unlink()

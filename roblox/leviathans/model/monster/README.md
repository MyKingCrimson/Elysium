# The five leviathans in the drake's look (concept models, Dec 30)

Design pictures only: nothing here is in the game yet, and no game mesh is made before the owner approves the designs.

- `lk.py`: drawing kit (bodies as one even grid, limbs, plates, webs, eyes, painted sea, the 200 stud ship). It stands on `kit3.py` and `four3.py`, copies of the feral drake's kit (project files, `creatures/dragons/opus-1/`).
- `lotan.py`, `kishar.py`, `shaqum.py`, `nuru.py`, `labbu.py`: one leviathan each. `DET=1.25 python3 lotan.py hero|side|face 1.0` (Lotan also `grip`).
- `sil.py`: the five heads in plain black, the test that each outline can be told apart.
- `sheet.py`: the lettered sheets; `pos.json` holds the places of the letters.

Paths: the kit is expected in `/tmp/o1`, the rest in `/tmp/m`. 1 unit = 10 studs, sea at z 0. Needs `bpy`, `scipy`, `scikit-image`.
`DET` is the fineness of the painted edges, larger is coarser: 1.25 for wide pictures, 0.9 for heads, 1.55 for Labbu's hero. A picture takes up to 8 GB of memory, so run one at a time.

## Round 5: bigger, darker (Dec 30, replaces the colours above)

The owner found the first set too colourful and too small. Same five animals, now 1 unit = 30 studs, near colourless, in storm and mist.

- `dread.py`: `DET=1.25 python3 dread.py lotan|kishar|shaqum|nuru|labbu hero|face 1.0`. Draws the picture and its depth, then lays mist, cloud, rain, glow and foam over it. Use `DET=1.6` for Labbu's hero, or memory runs out.
- `tune.py`: new weather on a picture already drawn, in seconds: `python3 tune.py kishar hero "dict(fog=(57,170,13,1.7))" 2.2`. The delivered Kishar hero uses exactly that. Nuru face: `dict(exp=c.get('exp',1.)*.55)`. Labbu hero: `dict(exp=1.2,lo='#4f4e49',glow='#7d7768',pit=-5.,pitk=7.,whirl=(8.,15.,15.))`. Labbu face: `dict(pit=-3.,pitk=5,exp=1.25,lo='#45443f',hi='#141618',glow='#6f6a5d',fog=(47,110,5,.8))`.
- `size.py`: the five outlines beside the ship at one scale. `sheet2.py` + `shot2.js`: the sheets.

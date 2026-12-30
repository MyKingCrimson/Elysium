# The five leviathans in the drake's look (concept models, Dec 30)

Design pictures only: nothing here is in the game yet, and no game mesh is made before the owner approves the designs.

- `lk.py`: drawing kit (bodies as one even grid, limbs, plates, webs, eyes, painted sea, the 200 stud ship). It stands on `kit3.py` and `four3.py`, copies of the feral drake's kit (project files, `creatures/dragons/opus-1/`).
- `lotan.py`, `kishar.py`, `shaqum.py`, `nuru.py`, `labbu.py`: one leviathan each. `DET=1.25 python3 lotan.py hero|side|face 1.0` (Lotan also `grip`).
- `sil.py`: the five heads in plain black, the test that each outline can be told apart.
- `sheet.py`: the lettered sheets; `pos.json` holds the places of the letters.

Paths: the kit is expected in `/tmp/o1`, the rest in `/tmp/m`. 1 unit = 10 studs, sea at z 0. Needs `bpy`, `scipy`, `scikit-image`.
`DET` is the fineness of the painted edges, larger is coarser: 1.25 for wide pictures, 0.9 for heads, 1.55 for Labbu's hero. A picture takes up to 8 GB of memory, so run one at a time.

# The leviathans as game models
Works beside the concept kit (`../monster`, expected in /tmp/m) in /tmp/g. `python3 WHO_g.py` draws the approved concept again as a light model: pieces under 20,000 triangles and
2,048 studs, four bones a point, one 1024 picture a piece plus a glow picture. Out: `out/WHO/*.npz, *.png, bones.json` (studs, +X ahead, +Z up).
`bash cmp.sh WHO .5` draws approved picture (left) beside game model (right) into `v.png`. `pose.py` bends them the way the game will: `solve` (Lotan's back on a curve), `chain` (an arm on a curve).

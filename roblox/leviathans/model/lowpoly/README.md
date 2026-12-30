# The leviathans as game models
Works beside the concept kit (`../monster`, expected in /tmp/m) in /tmp/g. `python3 WHO_g.py` draws the approved concept again as a light model: pieces under 20,000 triangles and
2,048 studs, four bones a point, one 1024 picture a piece plus a glow picture. Out: `out/WHO/*.npz, *.png, bones.json` (studs, +X ahead, +Z up).
`bash cmp.sh WHO .5` draws approved picture (left) beside game model (right) into `v.png`. `pose.py` bends them the way the game will: `solve` (Lotan's back on a curve), `chain` (an arm on a curve).

Films: `python3 film.py WHO pre "1,3.5,8"` draws stills, `K=.5 python3 film.py WHO START STEP` draws every STEP-th picture at 24 a second (a small painted sea, spray, the ship as in the concept).
`move_WHO.py` holds how each of them moves; run alone it checks itself: turns, slipping feet, how near two parts come. `common.py` = the ship. `pre.py` puts stills on one sheet.
Lotan's head breaks the sea from below and her body follows its road up (`way`), then she looms, strikes past the ship and pours after her head. Kishar walks with planted feet, then the claw. Shaqum: feelers in a crack, the ice breaks, the sickles shut. Nuru: two harbour lights, then the arms close. Labbu: eight stones rise shut like a bud, lean back, the sea falls into the mouth.
`fbx.py OUT` writes the import files (three lengths of detail, glow meshes, bone Root).
`bake.py OUT` turns the movements into `clips/Clip<Who>.lua` for the game (and checks for `offline-tests/motion_test.py`); `build_bodies.py` writes the installer that files the imported meshes.
`boxes.py OUT.lua` bakes the invisible boxes of the striking bones into `LeviathanBoxes.lua`; run it after every change of a `move_WHO.py` and beside `bake.py`.
`face.py` gives the finished models the joints their feelings need (reads `out0/`, writes `out/`): Lotan's brows, snout, throat, gills and hands, Nuru's lids and hood, Labbu's eight throat folds, Shaqum's lips, the ends of Kishar's eye stalks. Run it after `WHO_g.py`, before `fbx.py` and `bake.py`. `feel.py WHO name second` looks at a face close by.

Sea animals, round 5 (Dec 30). One file per creature: `python3 NAME.py SCALE VIEW [bare]` (view 0 whole, 1 face; `bare` leaves the player out), pictures in /tmp/sa.
`sea.py` = tools on top of the feral drake's kit (`drake_kit.py`, from PR 73). `sheet.py OUTDIR` makes the four sheets. 1 unit = 1 stud. 9,500 to 25,000 triangles before slimming.

Round 6: `prop()` in sea.py holds the measured proportions (one table per creature); `compare.py` = before and after. `places.py` = underwater scene kit (water fog in the material, glows, light shafts), `places_a.py` / `places_b.py SCALE LETTER` = places A to I (about 2 minutes each at scale 1), `place_sheets.py OUTDIR`. The old side by side needs the round 5 files (commit before this one) rendered to /tmp/old.

The open sea (J to Q): `python3 places_c.py SCALE LETTER..`, then `python3 ocean_plan.py OUTDIR` for the chart (drawn from the sea's own depth data), the plan page and two sheets.
K must keep `cell=2.2` on its pillars: with small cells the build runs out of memory.

#!/usr/bin/env python3
"""Puts the master moves in proposed/ into the clip bank: python3 proposed.py, then node combat/build.js.
They replace a look the owner approved, so they stay out until the owner says yes. The bank keeps the approved
version of each until then: baking those sets again with bank.py --master also puts the new ones in."""
import pathlib, re
here = pathlib.Path(__file__).resolve().parent
for f in sorted((here / "proposed").glob("*.txt")):
    bank, move = f.stem.split(".")
    p = here.parents[1] / f"combat/clipbank/master/{bank}.lua"
    s = p.read_text()
    a = re.search(rf"^\t{move} = \{{ sig", s, re.M)
    e = re.compile(r"^\t\w+ = \{ sig|^\}", re.M).search(s, a.end())
    p.write_text(s[:a.start()] + f.read_text() + s[e.start():])
    print(bank, move)

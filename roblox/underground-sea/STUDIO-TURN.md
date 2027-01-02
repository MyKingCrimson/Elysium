
## 15. One vault: the ceiling's repairs (script 19, no uploads, about 15 minutes)

Needs script 18 in the file. Edit mode, run `19_one_vault.lua` once. Expected answer: "roof: 3 scripts and 2 lines of Below written (0 were there already)", a number of lights halved (above 0), grey beds on a number of rocks (above 0) with 120 studs a tile, parts of the shelf moved (above 0), "one vault laid". "NOTHING CHANGED ..." means somebody changed one of the scripts since 18: note the names, go on without it. Undo: `_G.BelowUndo = true`, same file, BEFORE the undo of 18.

Then in Play, by way of the Hearthholm stair:

1. Cave, top of the last stair (about -6025, -2975, 3915, looking to the sea): one great colony stands in the opening, rock grey and not like boards, fire about half as strong, nothing in the opening.
2. Quay at Rope Harbour (about -12380, -2940, -2330). Read the rock BETWEEN the colonies in the picture: about 8 to 30 of 255 is right. Pure black: set the number attribute `BelowHaze` on Workspace to 2, then 4. Milky: 0.5. Report the value that looks right; it then goes into `Below.Roof.Haze.Bright` (0.6 times the value) and the attribute is removed.
3. Open water (about -6000, -2985, 4900, looking south) and the winch shaft's foot. No colony may end in a straight cut edge.
4. Two pictures 3 seconds apart at the quay (lights must have changed), and fps at the quay, Halfway Rock and the Tether, High and Lowest, before and after. Under 58 on High: lower `Roof.Specks.Many` first, then `Roof.Haze.On` for that level; never take the roof away.

Measured outside Studio only: no pure black in the roof at seven standing places (before: 40 to 49 % of it); mesh parts as before, plus 168 to 2,304 pinpoints and the haze beams by quality level. NOT measured: the real strength of haze and pinpoints, and fps.

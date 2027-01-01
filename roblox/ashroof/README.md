# The roof of ash over the Sunless Sea

The user's rule: this sea is pitch black at every hour, lit only by burning whale oil and the ships' lanterns. No pictures to upload: the clouds of ash are the cloud cards' own pictures, tinted.

- From 600 studs before the edge the day sinks and the sea turns grey (`Config.Gloom`, `AshRoof.grey()` for the sea), and ash starts to fall.
- From outside, a bank of ash 1,700 studs high stands on the sea along the region's circle (`SeaConfig.Sunless`). From far off it lies low (`Wall.Tall`) and half hazed: from Siren's End it is seen in the south-east, 1,400 to 2,050 studs away. `Wall.FromFar = false` takes that view away; to compare live: `Lighting` attribute `AshBank` = false.
- From everywhere else on the map the whole cloud stands in the sky (`AshStain`, `AshStainView`): a boiling bank, a leaning tower, its top smeared south by the wind, ash falling out of it. One flat picture, painted on the client (two EditableImages of 1020 x 320, nothing to upload), on six pieces 2,600 studs from the eye: behind the painted far land (1,600) and before the painted sky. True direction; true size up to 7,000 studs off, then up to 1.35 times larger (`Show.Grow`) so that it stays a landmark from Hearthholm (16,900 studs, 18 degrees high with that). It always grows on the way there. The bank close by comes out of it between 2,600 and 900 studs (`Wall.Far`), so neither jumps. It hides suns, moon and stars behind it and darkens nothing. Towns behind their gates lie off the map: there it stands as seen from the gate. From the east and south of the Sunless Sea the smear still runs to the right, which is not true there.
- Crossing takes about 300 studs: first the sky closes (weight of the Sunless Sea at the eye 0.1 to 0.6), then the light goes (the sea's own `SeaConfig.Dark.From/Full`), with a strip of daylight left on the open side, torn by hanging ash that sinks lower where less light is left.
- Inside: no sun, moon, stars, flares or lightning flash (thunder is still heard), no far land, no mist; the air is thin and black, so that fire is seen from far off.
- Close by (`AshNear`): falling flakes seen where light falls on them (built-in smoke picture), and thin amber glints on the crests within 60 studs of a burning lantern (every attachment `Lantern` in `workspace.ClientShips`; the ships get a second one at the prow).
- It switches `SeaConfig.Dark.On` on by itself, so the black water never comes without the black sky.
- Only for the upper sea; the seas under the ground are left alone. Under water the sun counts as on the darkest night (one line in `DiveLook`).

Tests: `python3 roblox/ashroof/test/test.py <luau>`. Installer: `python3 roblox/loot/build_install.py --set ashroof`; way back and its test: `python3 roblox/oilfire/make_undo.py --set ashroof [<scripts of the place> <luau>]`.

## In Studio (after the sea's installer; nothing has been run there yet)
1. Back up, run `install_ashroof.lua` in Edit, save a copy. Way back: `undo_ashroof.lua`.
2. `Lighting` attribute `AshRoof`: 1 = pitch black anywhere, 0 = off, unset = by place.
3. Look at the great cloud from Hearthholm, Lumengard, Arrendell, Siren's End, Vessina and Kairos, day and night: how much the Atmosphere (density 0.23 to 0.44) washes out a picture 2,600 studs off. Too pale: first a darker `ElysiumTheme.AshRoof.stain`, then a smaller `Show.Reach` (never under 1,700). Also: clouds that cross it, its foot on the sea's horizon, Lowest. Test switch: `Lighting` attribute `AshStain` = false.
4. Look at: a `CanvasGroup` with a gradient inside a SurfaceGui (the bank's sideways fade), the order of bank, billows and the sky's cloud cards, sheets that far away (4,200 studs) on Lowest, seams of the dome, the view from Siren's End, how much a phone still shows by lantern light, flakes below deck (they fall through roofs), glints beside a hull.
5. Sail in and out by day and by night, in a storm, fall through a whirlpool, dive; fps before and after on High and Lowest.

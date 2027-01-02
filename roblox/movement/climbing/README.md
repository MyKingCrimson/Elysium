# Climb what looks climbable, never get stuck; the quieter base movement; long weapons in vaults
`install_climbing.lua` is one installer: 63 marked places in 9 scripts, two new modules, and a tag on every part that is closed on purpose. It uploads nothing. Playtest file only.
## Studio turn (about 20 minutes)
1. Order: small repairs, the eleven weapons, limb wounds, card deeds, body, ship crews and great ships first; then this one; then `install_rigging.lua`. The weapon installer must come before this one (both change one line of CombatClient; this one knows its form, not the other way round).
2. Edit mode, fresh backup, run with MODE "check": 63 places, 0 that don't fit, and it counts the parts that are closed on purpose (city shell barriers, the Wall of Light's stop walls, buttresses and gate, shut small gates). Read that list: what is on it can't be climbed, everything else can. Then MODE "install". MODE "undo" takes exactly these changes and tags out again.
3. Play around Vessina: the harbour rocks, house walls, the spire half way, the stairs. Hold forward at a wall: up hand over hand; S down, A and D sideways, C lets go, jump kicks off. Walk into tight gaps between rocks: you must always come out.
4. Once with the spear and once with the greatsword: vault, slide, climb. Ladders in the Coal Cave.
5. Two players: does the other one climb cleanly? Gamepad and touch once. fps before and after in Vessina, and while climbing.
6. On a sailing ship: hang on a cabin wall, then on the OUTSIDE of the hull. Whoever is not counted as aboard (ShipDeck.aboard) may be left behind by the ship; if so, tell the movement thread.
7. Hang still for a few seconds: with the progression thread's install_cook.lua breath comes back at 2 a second, moving on the wall costs 3.

It also runs on top of its first version (commit 3ebf5d60), as long as the crouch walk and the rigging are not in yet: those two go after it.
## The pose on the wall
Each hand and foot looks for a real edge near its place (within 70 studs of the camera, at most 15 short rays for one reach; flat walls: the palm on the wall). The pairs take turns: one arm long, the other bent, one knee high, the other leg pushing, hips over the foot that carries. Weapons lie flat on the back, a greatsword hilt at the right shoulder and point down, a shaft past the left side of the head.
## What changes for everybody
- Climbing 7 studs a second up, 8 down, 5.5 sideways, no height limit. Before: a short run up a wall only.
- No changes to run, dash, immunity, damage or reach. Weapons go to the carry a little faster, feet hold their ground better in turns, side steps and stops.
## Checked outside Studio
Check, install, install again, undo on four states of the game's scripts and in the whole row of finished installers. 692 tries at 17 places with the saved world's real collision shapes: 648 reach the top (the live version: 498 of 677).
Not checked: Studio, real physics, lag, phone, gamepad, fps, the ladder pose.
## Build
This file was built with the Locomotion of commit 3ebf5d60 plus the new L.Stow (the softer starts and stops come with the crouch walk's installer), and with `--over DIR` (the scripts as the first version left them).
`python3 ../rigging/build.py LIVE_DIR OUT.lua JOINED_DIR --set .`, then `python3 ../rigging/dryrun.py LUAU LIVE_DIR OUT.lua JOINED_DIR`. places.py says what hooks in where; the places in Parkour come from `tools/animlab/climb/patch.py`.
Then `python3 ../rigging/globals.py LUAU_COMPILE JOINED_DIR/*.lua`: names nobody declares (the dry run only compares text; such a name gave an error every frame in the first climbing installer).

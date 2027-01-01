# Climb what looks climbable, never get stuck; the quieter base movement; long weapons in vaults
`install_climbing.lua` is one installer: 63 marked places in 9 scripts, two new modules, and a tag on every part that is closed on purpose. It uploads nothing. Playtest file only.
## Studio turn (about 20 minutes)
1. Order: small repairs, the eleven weapons, limb wounds, card deeds, body, ship crews and great ships first; then this one; then `install_rigging.lua`. The weapon installer must come before this one (both change one line of CombatClient; this one knows its form, not the other way round).
2. Edit mode, fresh backup, run with MODE "check": 63 places, 0 that don't fit, and it counts the parts that are closed on purpose (city shell barriers, the Wall of Light's stop walls, buttresses and gate, shut small gates). Read that list: what is on it can't be climbed, everything else can. Then MODE "install". MODE "undo" takes exactly these changes and tags out again.
3. Play around Vessina: the harbour rocks, house walls, the spire half way, the stairs. Hold forward at a wall: up hand over hand; S down, A and D sideways, C lets go, jump kicks off. Walk into tight gaps between rocks: you must always come out.
4. Once with the spear and once with the greatsword: vault, slide, climb. Ladders in the Coal Cave.
5. Two players: does the other one climb cleanly? Gamepad and touch once. fps before and after in Vessina, and while climbing.
## What changes for everybody
- Climbing 7 studs a second up, 8 down, 5.5 sideways, no height limit. Before: a short run up a wall only.
- No changes to run, dash, immunity, damage or reach. Weapons go to the carry a little faster, feet hold their ground better in turns, side steps and stops.
## Checked outside Studio
Check, install, install again, undo on four states of the game's scripts and in the whole row of finished installers. 692 tries at 17 places with the saved world's real collision shapes: 648 reach the top (the live version: 498 of 677).
Not checked: Studio, real physics, lag, phone, gamepad, fps, the ladder pose.
## Build
`python3 ../rigging/build.py LIVE_DIR OUT.lua JOINED_DIR --set .`, then `python3 ../rigging/dryrun.py LUAU LIVE_DIR OUT.lua JOINED_DIR`. places.py says what hooks in where; the places in Parkour come from `tools/animlab/climb/patch.py`.

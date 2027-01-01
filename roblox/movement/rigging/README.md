# Climbing the rigging, going over to another ship, legs on a rolling deck, wading
`install_rigging.lua` is one installer: 28 marked places in 10 scripts and five new modules. It uploads nothing. Playtest file only. It NEEDS `install_climbing.lua` (`movement/climbing/`) in place first and says so by not fitting.
## Studio turn (about 25 minutes, one more player at the end)
1. Order: the ship crews and great ships first (`ships/great-ships-upload/`), then climbing, then this one. The crews installer writes ShipClient whole and refuses if this one ran before it. Combat's weapon styles, limb wounds, card deeds, small repairs and diving repairs may come before or after: all were run together outside Studio.
2. Edit mode, fresh backup, run with MODE "check": it must say 28 places, 0 that don't fit. Then MODE "install". MODE "undo" takes exactly these changes out (also after other installers, as long as they left these places alone); undo this one before climbing and before the crews.
3. Play. F2, Ships: put a storm cutter under your feet. Walk to the ropes beside the mainmast: prompt "Climb". Up, rest at the top, C lets go, jump slides down.
4. F2, Tools: "Ship lashed alongside", Same hull. Run at the rail and jump. Again with Longship, and from a Bulwark's wall walk.
5. Run `1f-measure-run.lua`: SteadyBy must say Root (the camera's new way to keep a running figure steady). Compare fps before and after on a full ship, and while climbing.
6. Two players: does the other one hang on the ropes, and land on the deck, without jumping about? Somebody who climbs can be hit but can't strike, block or dodge.
7. Look at both skies and at sails that turn see-through in front of a climber: no flicker. Save only when all of it is clean.
## What changes for everybody
- Deep wading costs up to 40% of the speed: DiveService already sets it, CombatServer now reads it. F2, Tools, "Slower in deep water" sets it, 0 is off.
- A deck steeper than 22 degrees makes you slide without a hold (F2, "Sliding on a steep deck").
- On wide shrouds one climbs along the side one swung in by; they lead to their middle by themselves.
- Climbing 7 studs a second, 8.8 after a moment without a stop, 30 down by sliding. No changes to run, dash, immunity or reach of any weapon.
- A leap works between ships of about the same height, up to 26 studs apart (ShipConfig.Combat.BoardRange). From a small ship to a great one it is refused: that needs her own ropes or a grappling hook. Nobody boards the Ironside by leaping, she has a roof.
- The look of a body on a steep deck (upright, arms uneven, head level last, a hand on the planks) is shared out: DeckLegs here, the pose in Locomotion, which comes with `install_crouch_walk.lua`. Either order works; until both are in, the deck shows the older pose.
## Checked outside Studio
Check, install, install again, undo on the scripts of "part-1-done 1jan 1945", on those with the crews, with the eleven weapons, and with both; the whole row of finished installers in order. Every climb on every hull, every pair of hulls at three distances (`tools/animlab/climbs.luau`, `boarding.luau`).
Not checked: Studio, physics at the landing, real lag, phone, gamepad, fps.
## Build
`python3 build.py LIVE_DIR OUT.lua JOINED_DIR`, then `python3 dryrun.py LUAU LIVE_DIR OUT.lua JOINED_DIR`. LIVE_DIR holds the game's scripts, one file each, named by path. places.py says what hooks in where.
Then `python3 globals.py LUAU_COMPILE JOINED_DIR/*.lua`: names nobody declares (the dry run only compares text).

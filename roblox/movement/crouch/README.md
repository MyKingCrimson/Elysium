# Springier base movement and the legs of the crouch walk
`install_crouch_walk.lua` is one installer: 34 marked places in Locomotion, Footwork and AnimConfig, no new modules, no uploads, pictures only (speeds, dash, immunity and reach stay as they are). Playtest file only.
## Studio turn (about 10 minutes)
1. After `install_climbing.lua` (before or after `install_rigging.lua`, both fit). Edit mode, backup, MODE "check": 34 places, 0 that don't fit; then "install". "undo" takes it out again.
2. Play: start, stop, turn about, side steps, a standing and a running jump, standing still for ten seconds; once without a weapon, once with the greatsword, once in guard.
3. The crouch walk sleeps until `opts.low` is passed (LowStances, with the stances).
## What changes
- Start, stop, turn, landing: hips and feet answer in the first frame, then the chest, the arms and the head swing after one another and a little past before they rest (`AnimConfig.Loco.Late`, `Follow`). The feet keep the same rhythm.
- Landing: the knees give over a few frames instead of in one (`DipSoft`), and the feet go on from where the air left them.
- Standing and guard: breath, weight and gaze never all stand still at once (`Idle.ring`).
## Checked outside Studio (`tools/animlab`: kick_check, settle_check, smooth_check, base_check, move_ground)
Largest one-frame change of a hand's speed, in studs/s, before and after: sprint stop 31 and 14, turn about 57 and 17, standing take-off 46 and 12, landing 39 and 7, landing with a sword 21 and 12 (that one against the first version of this installer). Same picture at 20, 30, 60, 144 and 240 fps. Feet slide 0 to 3%, at worst 8.5% (dagger, slow side step). Every start is seen in frame 1 or 2.
Not checked: Studio, lag, phone, fps.
## Build
`python3 ../rigging/build.py LIVE_DIR OUT.lua JOINED_DIR --set .`, then `../rigging/dryrun.py`. LIVE_DIR must hold the scripts after the climbing installer.
Then `python3 ../rigging/globals.py LUAU_COMPILE JOINED_DIR/*.lua`: names nobody declares (the dry run only compares text; such a name gave an error every frame in the first climbing installer).

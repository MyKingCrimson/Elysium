# Rigging and boarding: where this stopped (Dec 30, at the user's word to save usage)
Done offline: `src/shared/RigClimb.lua`, `BoardLeap.lua` (how it looks), `DeckStand.rail`, scene `tools/animlab/rigging.luau`, film in project files `movement/round-9/` (not yet seen by the critic or the user). Film tools: `tools/animlab/film/`.
Draft, compiles, never run and hooked in nowhere: `src/shared/Rigging.lua` (client driver).
Left:
1. Film for the critic, once. Seen by the frame check, not looked into: a jump at 1-rigging-and-boarding.mp4 frames 194-195 and 238 (the sail turning see-through or the camera), and 93 of the last part.
2. CombatClient: require Rigging, `.start()`, `.plant(char, root, r.joints, dt)` as the last thing done to the joints.
3. TraverseData.States and TraverseService: `rig` and `board`, checked through ShipService.riderAt and ship.lashed; CombatServer `handle`: no blows, block or dodge meanwhile.
4. Patch for the sailing thread, ShipClient: `Rigging.move(ship, dt)` in `carry` before the pin (it may answer another ship id), `ship.id`, `ship.lashed` from the events lashed/unlashed, `under(char)` = ship id. ShipService.onRider: places between two lashed hulls count. `yard.shrouds`: about 36 steps instead of 12.
5. F2 Tools: a lashed ship alongside for testing. `movement/patches.py` (NEW: RigClimb, BoardLeap, Rigging), make_patches, installer, SYSTEMS.md, then the lab checks.

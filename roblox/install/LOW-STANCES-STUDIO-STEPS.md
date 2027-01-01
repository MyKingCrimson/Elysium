# Low stances, fright and rescue: steps for the Studio turn

File: the playtest file "Elysium Playtest 24dec.rbxl" only. The main file stays untouched. Nothing here needs the screen.

Order (coordinator, 1 Jan 2027): this install goes in together with or after the weapon animations' `install_weapon_styles_2.lua` (PR 53, 622d14f3), never before it; otherwise a carried body hangs 0.6 studs too low.

Before: the weapon package, the movement thread's package (PR 75, with the crouch walk) and the progression package (PR 81) are installed, in that order.

1. Not in Play: run `roblox/install/install_low_stances.lua`. It adds `ReplicatedStorage.LowStances` and one exported line at the end of `Reactions`. It changes nothing else and can be run again. Expect the line "LowStances installed".
2. Still not in Play: `require(ReplicatedStorage.LowStances)` and build every clip once: `for _, n in LowStances.Names do LowStances.clip(n, stance) end` with a stance from `StancePoses`. Expect no error and nine clips.
3. Play, clothed player, player's camera. For each of these set the pose and take one still:
   - crouched with a greatsword and with the longest spear, standing and walking (weapon low beside the hip, clear of head, cloak and ground);
   - sitting, and crawling at the reach and at the pull;
   - carrier and carried through `RescueService.pickUp`, from behind and from the side.
4. In Play, check and write down, no picture needed:
   - the weld position: `LowStances.Carried.at` is -0.4, 1.15, 0.56 (offline the carried torso is at most 0.08 studs inside the carrier and an arm 0.25); the weld's default 0.2, 1.75, 0.25 leaves the body 0.8 studs above the shoulders;
   - a large race carrying a small one and the reverse; a cloak and armour on the carried body; a low doorway;
   - the longest spear against a wall and a low ceiling in the vault, the slide and the crouch;
   - with the attribute `Hands` set while sitting, the cook's arm stays at the pot (`LowStances.HandsOver`).
5. Stop Play. Save only if every step passed; otherwise close without saving and report what failed.

What the other threads call (not installed by this file): `LowStances.crouch` and the `Stance` attribute in the pose composer (weapon thread), the crouch gait (movement thread), `fright`, `carrying`, `carriedSway` and the clips `lift`, `carried`, `flat`, `flinch` (progression thread). Speeds are theirs: CarrySpeed 55%, FrightSpeed 112% in F2.

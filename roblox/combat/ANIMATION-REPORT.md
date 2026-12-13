# Combat and movement animation overhaul: report

Everything in this report was built and checked in the Studio playtest place
(`Elysium Playtest.rbxl`). Numbers marked *(proposed)* are first values chosen
by the implementer; they all live in `combat/AnimConfig.lua` and are meant to
be tuned. Checks that were simulated rather than played by people say so.

## How it is built

| Piece | File | What it holds |
| --- | --- | --- |
| Config | `combat/AnimConfig.lua` | Every timing, distance, window, colour and range. One source. |
| Kinematics | `combat/Kinematics.lua` | Forward kinematics of the R15 rig from a pose table: where the hand, the blade, the edge and the point are at any frame, without a character. |
| Clips | `combat/Clips.lua` | Bakes a move (anticipation, action, recovery) into a 60 fps clip with markers `HitStart`, `HitEnd`, `Cancel`, `ChargeAt`, `Glint`, a lunge track in studs, a body-turn track and a weapon-roll track. Holds the edge and thrust solvers of Phase 0. |
| Techniques | `combat/Tech.lua` | Pose builders (cuts, thrusts, guards, steps) that the moveset data is written with. |
| Movesets | `combat/Movesets.lua`, `combat/movesets/*.lua` | Data only: 24 movesets, one per weapon (three for bare hands). |
| Reactions | `combat/Reactions.lua` | Flinch, stagger, guard break, knockdown, get-up, death. |
| Weapons | `src/shared/WeaponData.lua`, `combat/WeaponModels.lua` | Grip, hands, reach, edge, parry bonus, carry class, moveset per weapon; part-built placeholder models for the 17 weapons without a mesh. |
| Locomotion | `src/shared/Locomotion.lua` | Gaits blended by ground speed, transitions, strafes, jump and landings, carry poses, build flavour. |
| Server | `src/server/CombatServer.server.lua` | State, frame loop, hit sweeps, lag compensation, block, parry, dash, reactions. |
| Client | `src/client/CombatClient.client.lua` | Poses every character in range, predicts the player's own moves, effects, input. |
| Tools | `combat/WeaponDebug.lua`, `combat/OrientationAudit.lua`, `combat/CombatTests.lua` | Debug visualiser (F6), the Phase 0 audit, the Phase 6 analysis and bot fights. |
| Installer | `combat/build.js` writes `install/install_combat.lua` | Puts all 22 scripts into a place from Studio's command bar. |

The global rules, and where each is met:

- **Keyframed, not physics-driven.** Lunges, block slides, staggers and dashes
  move the body by the studs the clip's track gives for that frame. No
  velocity is set and no impulse is applied; a ray stops the body short of
  walls and other characters.
- **Hitboxes from animation events.** Between `HitStart` and `HitEnd` the
  server sweeps the weapon (base to tip, from the same kinematics the client
  draws) against each target's body capsule, eight samples a frame. No
  `Touched` events. Targets are rewound by the attacker's ping (at most 200 ms).
- **Anticipation, action, recovery.** `Movesets.validate()` rejects any move
  without all three or outside its frame band: 0 problems in 182 moves.
- **Modular.** A weapon names its moveset in `WeaponData`; a moveset is a data
  table; timings are config.
- **No named character's moves.** Each style is drawn from a real tradition
  or a genre archetype (listed in section 2). The two iconic sets are original.

## 1. Orientation check (Phase 0)

The audit (`OrientationAudit.run()`, or `require(ReplicatedStorage.OrientationAudit).run().text`
in the command bar) checks, for all 22 weapons: grip attachment and where the
hands sit, one or two hands and the off hand, length against character height
per class, where the edge and the head of the model really are, and then every
attack of the weapon's moveset, frame by frame through the active window: the
cutting edge must lead a slash, the point must travel along a thrust, a head
must lead a strike.

The debug visualiser (`WeaponDebug`, **F6** in play) draws, on the player's
weapon: the edge direction (green when it leads, red when it trails), the
direction of travel, the path of the point through the swing, and the frame
markers.

**First run: 79 issues in 167 moves. Final run: {{AUDIT}}.**

What was wrong and how it was fixed:

| Issue | Count | Fix |
| --- | --- | --- |
| Blade led with its flat or its back through part of a cut | 58 | An edge solver now keys the weapon's roll every half frame through the active window so the edge follows the direction of travel. The roll is part of the clip, so server and client agree. |
| Thrusts travelled with the point off the line of the thrust | 14 | A thrust solver aligns the wrist to the line the hand travels on, for every frame from the wind-up to the follow-through. |
| Blows passed beside a target standing straight ahead | all thrusts and overhead blows | Found by the bot fights, not the audit: a blow thrown from the shoulder travels 1.5 studs right of the centre line. The body now turns the weapon shoulder in behind the blow (up to 20 degrees *(proposed)*), eased in during the wind-up. |
| Lunge not counted when measuring the path | all | The measuring code now includes the clip's lunge. |
| Bearded axe: reach longer than the model | 1 | `Reach` 2.3 to 2.0. |
| Twin blades: off-hand grip outside the handle | 1 | `Butt` 0.45 to 0.95. |
| Gladius flagged as too short for a sword | 1 | The sword band now starts at 0.5 of body height; the gladius is correct as it is. |
| Spear and axe shoves typed as thrusts | 2 | They are strikes with the haft; relabelled. |
| The four imported meshes (dagger, sword, spear, great axe) have their flat on the axis the code assumed was the edge | 4 | `Edge = X` and `GripRoll = 90` in `WeaponData`; the audit confirms the edge now leads. |

Still over tolerance (the point strays 18 to 39 degrees from its path, the
tolerance is 18 *(proposed)*): see section 5. These are reverse-grip and
falling stabs where the wrist cannot reach the line; they need hand-keyed poses.

## 2. Movesets and frame data

Every weapon has a fixed moveset. Weapons of the same class do not share a
style: the arming sword, rapier, katana, sabre and gladius are five different
ways of fighting, and no two sets share a clip.

| Weapon | Moveset | Drawn from |
| --- | --- | --- |
| Fists | Pugilism (also Tavern Brawler, Eight Limbs as learnable styles) | Bare-knuckle prize fighting; tavern scraps; Muay Thai |
| Dagger | Knife Fighting | Fiore's dagger plays and street knife work |
| Karambit | Reverse Grip | Pencak silat |
| Arming Sword | Kunst des Fechtens | Liechtenauer's German school, one-handed |
| Rapier | Rapier Fencing | Italian lunge with Spanish wrist cuts |
| Longsword | Longsword | German longsword in two hands |
| Katana | Katana | Kenjutsu and iaijutsu |
| Cavalry Sabre | Cavalry Sabre | Hussar drill: the six cuts and the moulinet |
| Gladius and Scutum | Gladius and Scutum | The Roman legionary: shield first |
| Greatsword | Greatsword | Montante and zweihander rules |
| Infantry Spear | Infantry Spear | Shield-wall and pike drill |
| Qiang | Qiang | Chinese spear |
| Dory and Aspis | Dory and Aspis | The Greek hoplite |
| Bo Staff | Bo Staff | Okinawan and Japanese bojutsu |
| Dane Axe | Dane Axe | Viking-age two-handed axe |
| Battleaxe | Berserker | Saga frenzy fighters |
| Bearded Axe and Shield | Bearded Axe and Shield | Viking axe and round shield |
| Flanged Mace | Flanged Mace | The knightly mace |
| Kali Sticks | Double Stick | Filipino Kali |
| Twin Willow Blades | Twin Willow Blades | Chinese double sword |
| **Twinsun Cleaver** (iconic) | Twinsun Cleaver | Original |
| **Moonphase Glaive** (iconic) | Moonphase Glaive | Original |

Each set has: a light chain of 3 to 5 hits ending in a flourish finisher, a
heavy (most can be charged), a sprint attack, a falling attack, a block pose
and a parry clip. Seven sets also have a unique skill on **T**. The two iconic
weapons have their own heavy, their own skill and share no clip with anything.

Frame bands (60 fps), enforced by `Movesets.validate()`:

| Kind | Startup | Active | Recovery |
| --- | --- | --- | --- |
| Light | 10 to 14 | 3 to 6 | 12 to 18 |
| Heavy | 22 to 32 | 4 to 8 | 24 to 36 |
| Finisher | 14 to 20 | 4 to 8 | 30 to 45 |
| Sprint *(proposed)* | 12 to 18 | 4 to 8 | 18 to 28 |
| Falling *(proposed)* | 10 to 16 | 5 to 12 | 16 to 26 |
| Skill *(proposed)* | 18 to 36 | 4 to 14 | 26 to 45 |

Frame data per move (startup / active / recovery, lunge in studs):

{{FRAMES}}

Attack feel, all in `AnimConfig`:

- Hit-stop 3 frames on a light, 6 on a heavy, finisher or skill, 2 on a block, 8 on a parry.
- Input buffer 10 frames. Dash-cancel and jump-cancel open halfway through
  recovery (85% for a finisher), never in startup, and cost 10 resolve on top
  of the dash. Feints (right mouse) stay: a light can be feinted in the first
  70% of its startup.
- Trails: light attacks thin and pale, heavies wide and in the warning colour.
  A heavy's startup has a glint on the weapon and a sound cue at frame 2.
- One small camera kick on a heavy hit, given or taken. Nothing else moves the camera.

## 3. Dash, block and parry values

**Dash** (key Q; picked by build, the highest of Strength, Dexterity, Magic;
`Dash.WeaponTagOverridesBuild` lets the weapon's scaling tag pick instead, off by default):

| Dash | Build | Frames | Distance | I-frames | Cost | Recovery | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Shoulder charge | STR | 20 | 11 studs | 1 to 4 | 20 | 8 | Super armour throughout; bumps smaller enemies aside |
| Roll | DEX | 26 | 16 | 2 to 15 | 20 | 6 | The default |
| Slide | DEX, from a sprint | 30 | 19 | 2 to 11 | 20 | 8 | Low profile |
| Backflip | DEX, backward input | 28 | 13 | 2 to 17 | 20 | 6 | |
| Blink-step | MAG | 18 | 9 | 4 to 11 | 22 | 7 | Five frames of wind-up with a trail, then the step |

Cooldown 1.5 s. A light pressed within 14 frames of a dash ending is the dash
attack (the weapon's sprint attack). All values *(proposed)*.

**Block** (hold F): guard up after 6 frames, walk speed 8, 20% of damage chips
through, covers about 156 degrees in front. A blocked light slides the blocker
1.6 studs, a heavy 4.5. Each blocked hit costs poise; at zero the guard breaks:
1.2 s stun and 1.5 times damage taken. Strength's poise bonus applies to the
poise pool, as before.

**Parry** (tap F): clip of 34 frames *(proposed; the brief says about 30, see
section 4)*, active for the first 8 frames, plus the weapon's bonus (rapier,
dagger, fists, sticks +2; greatsword and Dane axe -2). Heavies, finishers and
skills are parried in 70% of that window. On success: a pale flash and ring, a
metallic sound, the attacker's swing drags to 35% speed for 0.22 s, the
attacker is staggered for 0.6 s (the riposte window) and loses 40 poise; the
parrier gets 20 back. On a whiff the whole clip plays out and can be punished.
Cooldown 0.5 s after the clip; a press during the cooldown only blocks.
Holding F past frame 18 turns the parry into a block.

## 4. Latency tests and balance (Phase 6)

Two kinds of check were run, both in Studio. **Neither is a test with real
players or real network lag**; a round of human playtests is still needed.

**Frame-data analysis** (`CombatTests.analyse()`): every move of every moveset
against every other, at 0 ms and at 150 ms round trip, with a reaction time of
215 ms *(proposed)*.

| Check | 0 ms | 150 ms |
| --- | --- | --- |
| Heavies, finishers and skills that cannot be reacted to on the wind-up | 0 | 0 (27 of them only because the server back-dates the defender's input by their ping) |
| Finisher match-ups that cannot be punished | 0 | 0 |
| Movesets with no riposte after a parry | 0 | 0 |
| A whiffed parry can be punished by every moveset | yes | yes |
| Infinite combos (loops of guaranteed hits) | 0 | 0 |

Found and fixed by the analysis:

- Two light shoves had 14 frames of startup while classed as knock-back moves
  that must be reactable; now 15.
- At 150 ms the slowest light could not punish a whiffed parry inside a
  30-frame clip. The parry clip is now 34 frames.
- 31 "true links" exist: after a sprint or falling attack lands, the first
  light of the chain cannot be guarded. That is two hits, then the victim can
  act; none of them loops. Left in on purpose and listed under open questions.
- 43 sprint and falling attacks are faster than a reaction to their own
  wind-up. They are read from the run-up or the jump instead. Open question.

Safety nets against stun-locks: super armour after 6 stuns inside 3 seconds,
1 second of stagger immunity after a get-up, 12 invulnerable frames at the
start of the get-up, no new reactions while knocked down.

**Bot fights** (`CombatTests.live()` in a running playtest): for each of the 22
weapons, at 0 and 150 ms of simulated defender ping, two server-driven
characters check that a light connects inside its active frames, that a held
block stops the heavy, that a parry pressed four frames before contact lands,
and that a dash through the blow takes no damage.

**Result: {{BOTS}}.**

Bugs the bot fights found, all fixed:

- Great blades cross their whole arc in one or two frames; at two samples a
  frame the sweep stepped over the target. Now eight samples a frame.
- Thrusts and overhead blows passed beside a target dead ahead (see section 1).
- NPC lunges were set as velocities and drifted; they are now exact stud steps.

Readability from the defender's camera and the feel of the animation were
**not** judged by a person. See section 5.

## 5. Clips that need manual animation work

All animation here is procedural: poses are tables of joint angles, blended in
code. It is consistent and tunable, but it is not hand animation.

- **Everything, for feel.** No one has watched these clips with an animator's
  eye. Weight, overlap and follow-through in the hips and head are generic.
- **Thrusts over tolerance** (point off its path): {{THRUSTS}}.
- **Qiang heavy (overhead slam):** the staff's tip ends below the ground.
- **Bo first light:** strikes down beside the centre line even after the body turn.
- **Reverse-grip stabs** (karambit): the wrist limit keeps the point off its line.
- **Shield straps:** shields sit on the forearm by offset only; the hand does not grip.
- **Two-handed grips:** the left hand follows by IK; on long hafts it slides
  rather than re-gripping.
- **Placeholder models:** 17 weapons are built from parts in `WeaponModels.lua`.
- **Placeholder sounds:** all sounds are stock Roblox files.
- **Idle:** one breathing idle with a weight shift; the design system asks for
  at least two variations.
- **Turn in place, climbing, swimming, mounted combat:** not in the brief, not done.

## 6. Open questions

1. **Parry input.** Tap F is a parry, hold F is a block, a press during the
   cooldown only blocks. Is that the scheme you want, or separate keys?
2. **Sprint and falling attacks** are faster than a reaction and give a
   guaranteed follow-up light. Keep (they need a run-up or a jump), or slow them?
3. **Iconic weapons.** Twinsun Cleaver and Moonphase Glaive are placeholders
   with original movesets. Names, lore, models and how they are obtained?
4. **Bow and magic staff.** Carry poses exist for both; there are no ranged or
   casting movesets. In scope later?
5. **Lock-on.** The 8-direction strafe set is built and used whenever the
   character moves without facing its direction of travel; there is no lock-on
   target system yet to drive it.
6. **Skill key.** Weapon skills are on T with a 6 s cooldown and no cost. Right key, right cost?
7. **Heavy trail colour.** Now the design system's alarm colour; a weapon can set its own.
8. **Defender grace.** Blocks, parries and dashes are back-dated by the
   defender's ping, up to 150 ms. This is what makes heavies fair at 150 ms; it
   also means an attacker sometimes sees a hit that the server refuses.
9. **Position trust.** The client moves its own character (lunges, dashes); the
   server validates reach and timing with a rewind but does not yet reject
   impossible positions. Wanted before public testing.
10. **Reaction time.** 215 ms is assumed for "reactable". Agree?
11. **Fighting styles menu.** Styles are now tied to the weapon; only bare
    hands keep a choice of styles (three). The old per-weapon style choice is gone. Agreed?
12. **Damage and stats** were left alone, as asked.

## What was replaced

- `CombatServer` and `CombatClient` were rewritten. In the playtest place the
  old ones are kept, disabled, as `CombatServer_PreOverhaul` and
  `CombatClient_PreOverhaul`. The hooks other systems use are unchanged
  (`ServerStorage.CombatEquip`, `SpawnDummy`, `CombatNPC`, the `CombatState`
  attribute, the skills and admin patches, riding).
- `Locomotion` was rewritten (same module name and call shape).
- `WeaponData` was rewritten with the new fields; old fields other scripts read are still filled.
- `FightingStyles` became a thin compatibility layer over `Movesets`.
- `WeaponAnims` was extended, not replaced.
- Not touched: `CharacterLayers`, `HitReactions`, `ConditionClient`, the HUD, inventory, crafting, world.

## Technical rules: review gate

The technical rules arrived while this work was being finished. Answers as they stand:

| # | Question | Answer |
| --- | --- | --- |
| 1 | Read SYSTEMS.md, reused services | **No.** There is no SYSTEMS.md and no shared Scheduler, Network, Theme, Pool or Quality service in the repository yet. An entry for this work is in `roblox/SYSTEMS.md` (new). |
| 2 | State and validation on the server | Yes, with the gap in open question 9. |
| 3 | Numbers in config, visuals from the design system | Yes. Colours are the design tokens, read from `ReplicatedStorage.ElysiumTheme` when it is installed, with the same tokens as fallback in `AnimConfig.Hue`. |
| 4 | No polling loops, work on the Scheduler | **No.** The server has one Heartbeat loop over fighters and the client one loop over characters in range, plus a once-a-second scan for new characters. There is no Scheduler to register with. |
| 5 | Pooled or cleaned up | **Partly.** Effects are destroyed on a timer, not pooled. Per-player tables are cleared on leave. |
| 6 | Streaming in and out | Partly. Characters are found as they appear and dropped when they go; not tested with StreamingEnabled. |
| 7 | Effects capped, distance-limited, quality-scaled | **Partly.** Not spawned beyond 150 studs, not posed beyond 260. No quality levels: there is no QualityService. |
| 8 | Remotes validated, rate-limited, minimal | Partly. One remote each way, intents validated against state and cooldowns; no per-second rate limit; no unreliable remote for cosmetics. |
| 9 | Saves | Not applicable: this work saves nothing. |
| 10 | Mouse, touch, gamepad | Partly. Keyboard and mouse directly; touch and gamepad through the existing `ControlsClient` and the `CombatAction` event, not retested. |
| 11 | Measured before and after | **No.** Frame time, memory and network were not measured. |
| 12 | Every feature present, old features retested | Features of the brief are present. Riding, skills and admin hooks were ported; only the server start was retested. |
| 13 | SYSTEMS.md updated | Yes (created). |

- **Services reused / added:** none reused (none exist); added the modules in the table at the top.
- **Measurements:** none taken. The audit bakes all 167 clips in about 3 s once at start-up; that is the only number.
- **Budget status:** unknown.
- **Trade-offs:** distance limits on effects and posing (step 2 of the collision list). Nothing was cut.
- **Not done, and why:** moving onto shared services (they do not exist yet; that is the optimisation pass's job), pooling, quality levels, performance measurements, human playtests.

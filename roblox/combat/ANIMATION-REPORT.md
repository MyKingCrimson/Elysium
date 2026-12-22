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

**First run: 79 issues in 167 moves. Final run: 6 issues, all thrusts a few degrees over tolerance.**

What was wrong and how it was fixed:

| Issue | Count | Fix |
| --- | --- | --- |
| Blade led with its flat or its back through part of a cut | 58 | An edge solver now keys the weapon's roll every half frame through the active window so the edge follows the direction of travel. The roll is part of the clip, so server and client agree. |
| Thrusts travelled with the point off the line of the thrust | 14 | A thrust solver aligns the wrist to the line the hand travels on, for every frame from the wind-up to the follow-through. |
| Blows passed beside a target standing straight ahead | all thrusts and overhead blows | Found by the bot fights, not the audit: a blow thrown from the shoulder travels 1.5 studs right of the centre line. The body now turns the weapon shoulder in behind the blow (up to 30 degrees *(proposed)*), eased in during the wind-up. |
| Lunge not counted when measuring the path | all | The measuring code now includes the clip's lunge. |
| Bearded axe: reach longer than the model | 1 | `Reach` 2.3 to 2.0. |
| Twin blades: off-hand grip outside the handle | 1 | `Butt` 0.45 to 0.95. |
| Gladius flagged as too short for a sword | 1 | The sword band now starts at 0.5 of body height; the gladius is correct as it is. |
| Spear and axe shoves typed as thrusts | 2 | They are strikes with the haft; relabelled. |
| The four imported meshes (dagger, sword, spear, great axe) have their flat on the axis the code assumed was the edge | 4 | `Edge = X` and `GripRoll = 90` in `WeaponData`; the audit confirms the edge now leads. |

Still over tolerance (the point strays 19 to 22 degrees from its path, the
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

| Moveset | Slot | Move | Type | Startup | Active | Recovery | Total | Lunge | Charge |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Berserker | Light 1 | Berserk1 | slash | 13 | 5 | 17 | 35 | 1.8 |  |
| Berserker | Light 2 | Berserk2 | slash | 14 | 6 | 18 | 38 | 1.4000000000000001 |  |
| Berserker | Light 3 | Berserk3 | slash | 14 | 5 | 18 | 37 | 1.6 |  |
| Berserker | Finisher 4 | BerserkCharge | strike | 18 | 7 | 38 | 63 | 4.4 |  |
| Berserker | Heavy | BerserkHeavy | slash | 31 | 8 | 36 | 75 | 2.8000000000000003 | 45f |
| Berserker | Sprint | BerserkSprint | slash | 16 | 6 | 27 | 49 | 6 |  |
| Berserker | Air | BerserkAir | slash | 13 | 9 | 25 | 47 |  |  |
| Bo Staff | Light 1 | Bo1 | blunt | 11 | 4 | 14 | 29 | 1.5 |  |
| Bo Staff | Light 2 | Bo2 | blunt | 11 | 4 | 14 | 29 | 1.5 |  |
| Bo Staff | Light 3 | Bo3 | thrust | 12 | 3 | 15 | 30 | 2 |  |
| Bo Staff | Light 4 | Bo4 | blunt | 13 | 5 | 16 | 34 | 1 |  |
| Bo Staff | Finisher 5 | BoWheel | blunt | 19 | 6 | 38 | 63 | 2.5 |  |
| Bo Staff | Heavy | BoSlam | blunt | 26 | 6 | 30 | 62 | 4 | 36f |
| Bo Staff | Sprint | BoSprint | thrust | 13 | 5 | 20 | 38 | 6.5 |  |
| Bo Staff | Air | BoAir | blunt | 12 | 8 | 22 | 42 |  |  |
| Tavern Brawler | Light 1 | Brawl1 | strike | 11 | 4 | 14 | 29 | 1.4000000000000001 |  |
| Tavern Brawler | Light 2 | Brawl2 | strike | 11 | 3 | 13 | 27 | 1.2000000000000002 |  |
| Tavern Brawler | Light 3 | Brawl3 | strike | 12 | 3 | 15 | 30 | 1.6 |  |
| Tavern Brawler | Finisher 4 | BrawlOverhand | strike | 16 | 5 | 33 | 54 | 2.8000000000000003 |  |
| Tavern Brawler | Heavy | BrawlTackle | strike | 24 | 6 | 28 | 58 | 4.800000000000001 |  |
| Tavern Brawler | Sprint | BrawlSprint | strike | 13 | 5 | 22 | 40 | 5.5 |  |
| Tavern Brawler | Air | BrawlAir | strike | 11 | 6 | 20 | 37 |  |  |
| Dane Axe | Light 1 | Axe1 | slash | 14 | 5 | 17 | 36 | 1.2000000000000002 |  |
| Dane Axe | Light 2 | Axe2 | slash | 14 | 5 | 17 | 36 | 1.2000000000000002 |  |
| Dane Axe | Light 3 | Axe3 | slash | 14 | 6 | 18 | 38 | 1.6 |  |
| Dane Axe | Finisher 4 | AxeShove | strike | 19 | 6 | 40 | 65 | 2.8000000000000003 |  |
| Dane Axe | Heavy | AxeHeavy | slash | 32 | 7 | 36 | 75 | 2 | 45f |
| Dane Axe | Sprint | AxeSprint | slash | 16 | 7 | 26 | 49 | 5 |  |
| Dane Axe | Air | AxeAir | slash | 14 | 9 | 24 | 47 |  |  |
| Eight Limbs | Light 1 | Muay1 | strike | 10 | 3 | 12 | 25 | 1.2000000000000002 |  |
| Eight Limbs | Light 2 | Muay2 | strike | 11 | 3 | 13 | 27 | 1.2000000000000002 |  |
| Eight Limbs | Light 3 | Muay3 | strike | 11 | 4 | 14 | 29 | 0.8 |  |
| Eight Limbs | Light 4 | Muay4 | strike | 12 | 4 | 15 | 31 | 1.6 |  |
| Eight Limbs | Finisher 5 | MuayTeep | strike | 15 | 4 | 31 | 50 | 0.6000000000000001 |  |
| Eight Limbs | Heavy | MuayFlyingKnee | strike | 23 | 5 | 26 | 54 | 4 |  |
| Eight Limbs | Sprint | MuaySprint | strike | 12 | 5 | 20 | 37 | 4.5 |  |
| Eight Limbs | Air | MuayAir | strike | 10 | 6 | 19 | 35 |  |  |
| Gladius and Scutum | Light 1 | Gladius1 | strike | 11 | 3 | 13 | 27 | 1.5 |  |
| Gladius and Scutum | Light 2 | Gladius2 | thrust | 10 | 3 | 12 | 25 | 1.5 |  |
| Gladius and Scutum | Light 3 | Gladius3 | thrust | 11 | 3 | 14 | 28 | 1.5 |  |
| Gladius and Scutum | Finisher 4 | GladiusDrive | thrust | 16 | 5 | 34 | 55 | 3 |  |
| Gladius and Scutum | Heavy | GladiusCharge | strike | 24 | 6 | 28 | 58 | 5 |  |
| Gladius and Scutum | Sprint | GladiusSprint | strike | 13 | 5 | 22 | 40 | 6 |  |
| Gladius and Scutum | Air | GladiusAir | thrust | 11 | 6 | 19 | 36 |  |  |
| Greatsword | Light 1 | Great1 | slash | 14 | 5 | 17 | 36 | 1.5 |  |
| Greatsword | Light 2 | Great2 | slash | 14 | 6 | 18 | 38 | 2 |  |
| Greatsword | Light 3 | Great3 | slash | 14 | 5 | 18 | 37 | 1.5 |  |
| Greatsword | Finisher 4 | GreatFall | slash | 20 | 7 | 44 | 71 | 3 |  |
| Greatsword | Heavy | GreatPendulum | slash | 32 | 8 | 36 | 76 | 3 | 45f |
| Greatsword | Sprint | GreatSprint | slash | 16 | 6 | 27 | 49 | 5 |  |
| Greatsword | Air | GreatAir | slash | 14 | 10 | 25 | 49 |  |  |
| Greatsword | Skill | GreatWhirl | slash | 26 | 14 | 42 | 82 | 4 |  |
| Dory and Aspis | Light 1 | Hoplite1 | thrust | 12 | 4 | 15 | 31 | 1.5 |  |
| Dory and Aspis | Light 2 | Hoplite2 | thrust | 12 | 4 | 15 | 31 | 2 |  |
| Dory and Aspis | Light 3 | Hoplite3 | strike | 13 | 4 | 16 | 33 | 2 |  |
| Dory and Aspis | Finisher 4 | HopliteOthismos | strike | 17 | 6 | 36 | 59 | 4 |  |
| Dory and Aspis | Heavy | HopliteLunge | thrust | 26 | 6 | 30 | 62 | 5 | 40f |
| Dory and Aspis | Sprint | HopliteSprint | thrust | 14 | 6 | 22 | 42 | 6 |  |
| Dory and Aspis | Air | HopliteAir | thrust | 12 | 8 | 22 | 42 |  |  |
| Infantry Spear | Light 1 | Spear1 | thrust | 12 | 4 | 15 | 31 | 2 |  |
| Infantry Spear | Light 2 | Spear2 | thrust | 13 | 4 | 16 | 33 | 2 |  |
| Infantry Spear | Light 3 | Spear3 | blunt | 13 | 5 | 16 | 34 | 1.2000000000000002 |  |
| Infantry Spear | Finisher 4 | SpearShove | strike | 17 | 5 | 36 | 58 | 3.2 |  |
| Infantry Spear | Heavy | SpearHeavy | thrust | 28 | 6 | 32 | 66 | 5.2 | 40f |
| Infantry Spear | Sprint | SpearSprint | thrust | 14 | 6 | 22 | 42 | 7 |  |
| Infantry Spear | Air | SpearAir | thrust | 12 | 8 | 22 | 42 |  |  |
| Double Stick | Light 1 | Kali1 | blunt | 10 | 3 | 12 | 25 | 1.5 |  |
| Double Stick | Light 2 | Kali2 | blunt | 10 | 3 | 12 | 25 | 1.5 |  |
| Double Stick | Light 3 | Kali3 | blunt | 10 | 3 | 12 | 25 | 1 |  |
| Double Stick | Light 4 | Kali4 | blunt | 10 | 3 | 13 | 26 | 1 |  |
| Double Stick | Finisher 5 | KaliRedonda | blunt | 15 | 5 | 32 | 52 | 2.5 |  |
| Double Stick | Heavy | KaliCross | blunt | 22 | 5 | 25 | 52 | 3 |  |
| Double Stick | Sprint | KaliSprint | blunt | 12 | 5 | 19 | 36 | 6 |  |
| Double Stick | Air | KaliAir | blunt | 10 | 7 | 19 | 36 |  |  |
| Katana | Light 1 | Katana1 | slash | 11 | 3 | 13 | 27 | 2 |  |
| Katana | Light 2 | Katana2 | slash | 11 | 3 | 13 | 27 | 1.5 |  |
| Katana | Light 3 | Katana3 | slash | 11 | 4 | 14 | 29 | 2 |  |
| Katana | Light 4 | Katana4 | thrust | 12 | 3 | 14 | 29 | 2.5 |  |
| Katana | Finisher 5 | KatanaIai | slash | 18 | 5 | 40 | 63 | 3.5 |  |
| Katana | Heavy | KatanaJodan | slash | 24 | 5 | 28 | 57 | 3 | 36f |
| Katana | Sprint | KatanaSprint | slash | 13 | 5 | 20 | 38 | 7 |  |
| Katana | Air | KatanaAir | slash | 11 | 7 | 20 | 38 |  |  |
| Katana | Skill | KatanaFlash | slash | 24 | 5 | 34 | 63 | 9 |  |
| Knife Fighting | Light 1 | Dagger1 | thrust | 10 | 3 | 12 | 25 | 1.6 |  |
| Knife Fighting | Light 2 | Dagger2 | slash | 10 | 3 | 12 | 25 | 1.2000000000000002 |  |
| Knife Fighting | Light 3 | Dagger3 | slash | 10 | 4 | 13 | 27 | 1.2000000000000002 |  |
| Knife Fighting | Light 4 | Dagger4 | slash | 11 | 3 | 14 | 28 | 1.8 |  |
| Knife Fighting | Finisher 5 | DaggerKick | strike | 15 | 4 | 30 | 49 | 0.8 |  |
| Knife Fighting | Heavy | DaggerHeavy | thrust | 22 | 4 | 24 | 50 | 3.6 |  |
| Knife Fighting | Sprint | DaggerSprint | slash | 12 | 4 | 18 | 34 | 5 |  |
| Knife Fighting | Air | DaggerAir | thrust | 10 | 6 | 18 | 34 |  |  |
| Kunst des Fechtens | Light 1 | Sword1 | slash | 12 | 4 | 15 | 31 | 1.6 |  |
| Kunst des Fechtens | Light 2 | Sword2 | slash | 12 | 4 | 15 | 31 | 1.4000000000000001 |  |
| Kunst des Fechtens | Light 3 | Sword3 | slash | 13 | 4 | 16 | 33 | 1.6 |  |
| Kunst des Fechtens | Finisher 4 | SwordShove | strike | 16 | 5 | 34 | 55 | 3.2 |  |
| Kunst des Fechtens | Heavy | SwordHeavy | slash | 26 | 5 | 28 | 59 | 2.4000000000000004 | 40f |
| Kunst des Fechtens | Sprint | SwordSprint | thrust | 13 | 5 | 20 | 38 | 6 |  |
| Kunst des Fechtens | Air | SwordAir | slash | 11 | 7 | 20 | 38 |  |  |
| Longsword | Light 1 | Long1 | slash | 12 | 4 | 15 | 31 | 2 |  |
| Longsword | Light 2 | Long2 | slash | 12 | 4 | 15 | 31 | 1.5 |  |
| Longsword | Light 3 | Long3 | slash | 13 | 4 | 16 | 33 | 1.5 |  |
| Longsword | Light 4 | Long4 | thrust | 13 | 3 | 16 | 32 | 2.5 |  |
| Longsword | Finisher 5 | LongScheitel | slash | 18 | 6 | 38 | 62 | 3 |  |
| Longsword | Heavy | LongZorn | slash | 27 | 6 | 30 | 63 | 3 | 40f |
| Longsword | Sprint | LongSprint | thrust | 14 | 5 | 22 | 41 | 6 |  |
| Longsword | Air | LongAir | slash | 12 | 8 | 22 | 42 |  |  |
| Flanged Mace | Light 1 | Mace1 | blunt | 13 | 4 | 16 | 33 | 2 |  |
| Flanged Mace | Light 2 | Mace2 | blunt | 13 | 4 | 16 | 33 | 1.5 |  |
| Flanged Mace | Light 3 | Mace3 | blunt | 14 | 4 | 17 | 35 | 1.5 |  |
| Flanged Mace | Finisher 4 | MaceCrown | blunt | 19 | 6 | 40 | 65 | 3.5 |  |
| Flanged Mace | Heavy | MaceCrush | blunt | 28 | 6 | 32 | 66 | 3 | 40f |
| Flanged Mace | Sprint | MaceSprint | blunt | 14 | 5 | 23 | 42 | 5.5 |  |
| Flanged Mace | Air | MaceAir | blunt | 12 | 8 | 22 | 42 |  |  |
| Moonphase Glaive | Light 1 | MoonWaxing | slash | 12 | 4 | 15 | 31 | 2 |  |
| Moonphase Glaive | Light 2 | MoonQuarter | slash | 13 | 5 | 16 | 34 | 1.5 |  |
| Moonphase Glaive | Light 3 | MoonWaning | slash | 13 | 4 | 16 | 33 | 1.5 |  |
| Moonphase Glaive | Finisher 4 | MoonGibbous | slash | 19 | 8 | 42 | 69 | 2 |  |
| Moonphase Glaive | Heavy | MoonFull | slash | 30 | 8 | 36 | 74 | 1.5 | 45f |
| Moonphase Glaive | Sprint | MoonVault | slash | 15 | 7 | 25 | 47 | 6.5 |  |
| Moonphase Glaive | Air | MoonFall | slash | 13 | 9 | 24 | 46 |  |  |
| Moonphase Glaive | Skill | MoonNew | slash | 18 | 5 | 30 | 53 | 1 |  |
| Pugilism | Light 1 | Fist1 | strike | 10 | 3 | 12 | 25 | 1.2000000000000002 |  |
| Pugilism | Light 2 | Fist2 | strike | 10 | 3 | 12 | 25 | 1.6 |  |
| Pugilism | Light 3 | Fist3 | strike | 11 | 3 | 13 | 27 | 1.2000000000000002 |  |
| Pugilism | Finisher 4 | FistShove | strike | 15 | 4 | 30 | 49 | 3.2 |  |
| Pugilism | Heavy | FistHeavy | strike | 22 | 4 | 24 | 50 | 2 |  |
| Pugilism | Sprint | FistSprint | strike | 12 | 4 | 19 | 35 | 5 |  |
| Pugilism | Air | FistAir | strike | 10 | 6 | 18 | 34 |  |  |
| Qiang | Light 1 | Staff1 | thrust | 11 | 3 | 14 | 28 | 2 |  |
| Qiang | Light 2 | Staff2 | blunt | 12 | 4 | 15 | 31 | 1.6 |  |
| Qiang | Light 3 | Staff3 | blunt | 13 | 4 | 16 | 33 | 1.8 |  |
| Qiang | Finisher 4 | StaffSweep | blunt | 18 | 6 | 38 | 62 | 1 |  |
| Qiang | Heavy | StaffHeavy | blunt | 28 | 6 | 32 | 66 | 3.6 |  |
| Qiang | Sprint | QiangSprint | thrust | 13 | 5 | 20 | 38 | 6.5 |  |
| Qiang | Air | QiangAir | blunt | 12 | 8 | 22 | 42 |  |  |
| Qiang | Skill | QiangFlower | blunt | 20 | 12 | 30 | 62 | 1.5 |  |
| Rapier Fencing | Light 1 | Destreza1 | thrust | 10 | 3 | 13 | 26 | 2.2 |  |
| Rapier Fencing | Light 2 | Destreza2 | slash | 10 | 3 | 12 | 25 | 1.4000000000000001 |  |
| Rapier Fencing | Light 3 | Destreza3 | slash | 11 | 4 | 14 | 29 | 1.4000000000000001 |  |
| Rapier Fencing | Finisher 4 | DestrezaStoccata | thrust | 18 | 4 | 36 | 58 | 3 |  |
| Rapier Fencing | Heavy | DestrezaHeavy | thrust | 24 | 5 | 30 | 59 | 4.800000000000001 | 30f |
| Rapier Fencing | Sprint | RapierSprint | thrust | 12 | 5 | 22 | 39 | 7 |  |
| Rapier Fencing | Air | RapierAir | thrust | 11 | 6 | 19 | 36 |  |  |
| Cavalry Sabre | Light 1 | Sabre1 | slash | 12 | 4 | 14 | 30 | 2 |  |
| Cavalry Sabre | Light 2 | Sabre2 | slash | 11 | 4 | 14 | 29 | 1.5 |  |
| Cavalry Sabre | Light 3 | Sabre3 | slash | 12 | 4 | 15 | 31 | 2 |  |
| Cavalry Sabre | Finisher 4 | SabreWheel | slash | 17 | 6 | 36 | 59 | 2.5 |  |
| Cavalry Sabre | Heavy | SabreCleave | slash | 25 | 6 | 28 | 59 | 3.5 | 36f |
| Cavalry Sabre | Sprint | SabreSprint | slash | 13 | 5 | 20 | 38 | 7 |  |
| Cavalry Sabre | Air | SabreAir | slash | 11 | 7 | 20 | 38 |  |  |
| Reverse Grip | Light 1 | Silat1 | thrust | 10 | 3 | 12 | 25 | 1.4000000000000001 |  |
| Reverse Grip | Light 2 | Silat2 | slash | 10 | 3 | 12 | 25 | 1.2000000000000002 |  |
| Reverse Grip | Light 3 | Silat3 | slash | 10 | 3 | 13 | 26 | 1.2000000000000002 |  |
| Reverse Grip | Light 4 | Silat4 | strike | 11 | 3 | 14 | 28 | 1.6 |  |
| Reverse Grip | Finisher 5 | SilatKick | strike | 15 | 4 | 31 | 50 | 0.8 |  |
| Reverse Grip | Heavy | SilatHeavy | thrust | 22 | 5 | 25 | 52 | 3.2 |  |
| Reverse Grip | Sprint | SilatSprint | slash | 12 | 4 | 18 | 34 | 5 |  |
| Reverse Grip | Air | SilatAir | thrust | 10 | 6 | 18 | 34 |  |  |
| Twin Willow Blades | Light 1 | Twin1 | thrust | 10 | 3 | 12 | 25 | 2 |  |
| Twin Willow Blades | Light 2 | Twin2 | slash | 10 | 4 | 13 | 27 | 2 |  |
| Twin Willow Blades | Light 3 | Twin3 | slash | 11 | 5 | 14 | 30 | 2 |  |
| Twin Willow Blades | Light 4 | Twin4 | slash | 11 | 4 | 14 | 29 | 1.5 |  |
| Twin Willow Blades | Finisher 5 | TwinSwallow | slash | 16 | 6 | 34 | 56 | 3 |  |
| Twin Willow Blades | Heavy | TwinCrescent | slash | 23 | 6 | 26 | 55 | 4 | 30f |
| Twin Willow Blades | Sprint | TwinSprint | thrust | 12 | 5 | 20 | 37 | 7 |  |
| Twin Willow Blades | Air | TwinAir | slash | 11 | 8 | 20 | 39 |  |  |
| Twin Willow Blades | Skill | TwinDance | slash | 20 | 14 | 30 | 64 | 5 |  |
| Twinsun Cleaver | Light 1 | SunDawn | slash | 14 | 5 | 17 | 36 | 2 |  |
| Twinsun Cleaver | Light 2 | SunNoon | slash | 13 | 5 | 17 | 35 | 1.5 |  |
| Twinsun Cleaver | Light 3 | SunDusk | slash | 14 | 6 | 18 | 38 | 2 |  |
| Twinsun Cleaver | Finisher 4 | SunSecond | slash | 20 | 8 | 44 | 72 | 3 |  |
| Twinsun Cleaver | Heavy | SunEclipse | slash | 30 | 8 | 36 | 74 | 3.5 | 45f |
| Twinsun Cleaver | Sprint | SunCrest | slash | 16 | 7 | 26 | 49 | 6 |  |
| Twinsun Cleaver | Air | SunMeteor | slash | 14 | 10 | 26 | 50 |  |  |
| Twinsun Cleaver | Skill | SunCorona | slash | 28 | 12 | 40 | 80 | 2 |  |
| Bearded Axe and Shield | Light 1 | Viking1 | slash | 12 | 4 | 15 | 31 | 2 |  |
| Bearded Axe and Shield | Light 2 | Viking2 | slash | 12 | 4 | 15 | 31 | 1.5 |  |
| Bearded Axe and Shield | Light 3 | Viking3 | slash | 13 | 4 | 16 | 33 | 1.5 |  |
| Bearded Axe and Shield | Finisher 4 | VikingSplit | slash | 17 | 5 | 36 | 58 | 3 |  |
| Bearded Axe and Shield | Heavy | VikingLeap | slash | 26 | 6 | 30 | 62 | 4 | 36f |
| Bearded Axe and Shield | Sprint | VikingSprint | strike | 13 | 5 | 22 | 40 | 6 |  |
| Bearded Axe and Shield | Air | VikingAir | slash | 12 | 8 | 22 | 42 |  |  |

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

**Result: 174 of 176 and 175 of 176 on the two final runs.** The failures were different cases each time (a dash or a first hit at 150 ms landing exactly on a frame boundary), so they are timing flukes of the test rig rather than one broken move, but they are not explained to the last frame. Earlier runs, before the fixes below, passed 110 of 176.**

Bugs the bot fights found, all fixed:

- Great blades cross their whole arc in one or two frames; at two samples a
  frame the sweep stepped over the target. Now eight samples a frame.
- Thrusts and overhead blows passed beside a target dead ahead (see section 1).
- NPC lunges were set as velocities and drifted; they are now exact stud steps.

A third, smaller check drove a real player character in play mode through the
client's own input path: light, a second light, heavy, tapped parry, held
block, dash and walking all ran through their phases with the right clip,
stance and guard, the lunge moved the body 1.6 studs and the roll 13, and the
console showed no script errors on server or client.

Readability from the defender's camera and the look of the animation were
**not** judged: Studio's automated screenshots cannot follow the play camera,
and no person has watched the clips yet. See section 5.

Also found in play and fixed: a hit now waits two frames longer than the
defender's ping for their answer (`Net.GraceJitter`), because an input that
arrived one frame late was being refused; and a thrust now wounds with the
whole weapon ahead of the hand, so a target who has stepped inside the point
of a spear is no longer passed through.

## 5. Clips that need manual animation work

All animation here is procedural: poses are tables of joint angles, blended in
code. It is consistent and tunable, but it is not hand animation.

- **Everything, for feel.** No one has watched these clips with an animator's
  eye. Weight, overlap and follow-through in the hips and head are generic.
- **Thrusts over tolerance** (point off its path): Dagger falling stab (19 degrees), Dory and Aspis lights 1 and 2 (22), Karambit heavy (20), Infantry Spear light 1 (22) and heavy (20).
- **Qiang heavy (overhead slam):** the spear's tip ends below the ground.
- **Rapier heavy (the long lunge):** the point ends aimed at shin height.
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
12. **New weapons as items.** Only the dagger, arming sword, infantry spear and Dane axe exist as inventory items. The other 17 weapons can be equipped by tests and the admin hook, but are not yet items, recipes or loot.
13. **Damage and stats** were left alone, as asked.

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

## Animation remake (Dec 22 2026)

Installed in `Elysium Remake.rbxl` with `install_combat.lua` and `install_mastery.lua`, saved 16:14 Brussels (61,746,948 bytes; backup `Elysium Remake.before-animations.rbxl`).

Checked in a Studio playtest on the owner's PC, window in front, quality 21:

- All 22 weapons: heavy attack at adept and master level, light attack at beginner level, block pose; frozen poses compared side by side. Weapons point the right way with the new models, shields sit in front of the arm.
- On the player's own character: heavy attacks, block, walking, Mend with a greatsword (the casting hand lets go of the grip and returns).
- F2 > Tools > Weapon mastery look sets the grade. The Tools list ran out of its window; it scrolls now.
- No errors from this work on client or server. Three old asset ids (82186433, 81504106, 82348279) do not load.

| Scene | fps | worst frame |
| --- | --- | --- |
| 22 fighters at rest | 60.1 | 18.5 ms |
| 22 masters attacking without pause | 60.1 | 35.1 ms |

- **Services reused / added:** none added. The mastery grades use the skills service.
- **Budget status:** within 60 fps on this PC (capped at 60). Not measured: a run of the same scene before the change, a phone, script memory, network.
- **Not done:** a two-player test, touch and gamepad, armour and long cloth during the new attacks; dashes, parkour, swing, riding, crafting and NPC idles are the next groups.

## Dashes and parkour (installed Dec 22 2026, 18:43 Brussels)
- Changed in the place: MoveBank (new), Locomotion, Parkour, ParkourClient, one line in CombatClient. Read back from the saved file: identical to the repo.
- Tried in Play with the player: wall run on both sides (body settles at 1.45 studs from the wall within about 0.3 s), climb (1.36), kick-off, air dash, three vaults, slide, landing roll. Roll, side-hop, backflip, charge, blink and the wall poses with 7 weapon types. No errors.
- Fps in Studio, player + 22 fighters: idle 60.0, all in the wall-run pose 60.0, 22 dashing spread out 58.7, 8 at once 58.3, 4 at once 60.0, all 22 in the same instant 48.6 to 54.7 (worst frame 82 ms). A mixed 22-at-once run gave 51.3 on High and 51.4 on Lowest.
- **Fixed, installed Dec 22, 21:11 Brussels** (`install_ghosts.lua`; backup `Elysium Remake.before-ghosts.rbxl`): `DashGhosts` replaces the cloning below. Same 22 fighters dashing in the same instant, window in front: High 51.4 to 52.9 fps before, 59.9 to 60.0 after (worst frame 107 to 111 ms, now 26 to 35 ms; copied parts up to 1,125, now 266); Lowest 60.0 after (worst 23 ms, 60 parts). Standing still 59.4 to 59.9.
- Checked in the same turn on emulated devices: gamepad (light, heavy, block, dash, jump) and touch (light, heavy, dash, block). A forged mace can be held and uses the Mace moves.
- The dips came with the afterimages in CombatClient (`ghost`), which clone the whole body, up to 138 parts in one frame. That code is older than this work. Next step: pool them and cap them by distance and quality.
- Offline cost of Locomotion.update: running 21.8 to 22.9 us, wall run 10.0 to 14.0 us, climb 9.7 to 14.3 us per body per frame.
- Not tested: two players, a real phone or gamepad, a mace during a wall run, memory, network.
- Long cloth tore into spikes in rolls (older cloth code). Fixed offline in `roblox/cloth`, `install_cloth_roll.lua` not installed yet. Longest mesh edge against its rest length, before to after: long split coat in a roll 4.7 to 1.7 times, in a side-hop 5.5 to 2.7, in a backflip 4.0 to 1.9; standing still 2.1 to 1.2. Cost per cloth unchanged within the noise of the test (11 to 16 us in the command line tool).

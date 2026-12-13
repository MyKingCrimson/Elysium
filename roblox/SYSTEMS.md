# Systems registry

One entry per service: owner module, public API, events, config keys. Read this
before adding a system; update it when an API changes.

## Combat and animation

| Service | Owner | Public API | Events | Config |
| --- | --- | --- | --- | --- |
| Animation config | `combat/AnimConfig.lua` (ReplicatedStorage.AnimConfig) | The table itself; `sec(frames)`, `frames(seconds)` | none | all of it |
| Kinematics | `combat/Kinematics.lua` | `rigOf(char)`, `stockRig(scale)`, `striker(rig, pose, wdef, src, roll)`, `segDist`, `angle` | none | none |
| Clips | `combat/Clips.lua` | `bake(move, guard, wdef)`, `sample(clip, f, out)`, `track(list, f)`, `measure(clip, wdef, rig)`, `make`, `poseClip` | none | `Keying`, `Frames` |
| Movesets (data) | `combat/Movesets.lua`, `combat/movesets/*` | `forWeapon(wdef)`, `moves(set)`, `moveById(set, id)`, `clip(weapon, wdef, set, move)`, `parryClip(set)`, `attackOf(wdef, move)`, `validate()`, `frameRows()` | none | `Frames` |
| Weapons (data) | `src/shared/WeaponData.lua`, `combat/WeaponModels.lua` | The table; `WeaponModels.ensure()` | none | `Audit.Scale` |
| Reactions | `combat/Reactions.lua` | `clip(name, seconds, stance)`, `Names` | none | `React` |
| Locomotion | `src/shared/Locomotion.lua` | `new()`, `update(state, dt, root, grounded, opts)`, `carryPose(class, run, out)`, `dash(state, seconds, kind, fwd, side)` | none | `Loco` |
| Combat server | `src/server/CombatServer.server.lua` | `ServerStorage.CombatEquip`, `SpawnDummy`, `CombatNPC` (register, attack, state, damage), `CombatTest` (Studio only) | `ReplicatedStorage.CombatEvent` to clients: Swing, SwingCancel, Equip, Dash, Dodged, Parry, Slide, Pushed, GuardBreak, Hit, Blocked, Guard, Charge, React, JumpOk. Attributes on characters: `CombatState`, `CombatPhase`, `Weapon`, `Poise`, `Resolve` | `Net`, `Input`, `Block`, `Parry`, `React`, `Dash` |
| Combat client | `src/client/CombatClient.client.lua` | `CombatAction` (BindableEvent: Light, Heavy, Skill, Feint, Block, Dodge...), `Peek` (BindableFunction) | `ReplicatedStorage.CombatIntent` to server: Light, Heavy, HeavyRelease, Skill, Feint, JumpCancel, BlockStart, BlockEnd, Dodge, Sprint, Equip | `Feel`, `Trail`, `Glint`, `Sounds`, `Sparks`, `Hue` |
| Tools | `combat/WeaponDebug.lua`, `combat/OrientationAudit.lua`, `combat/CombatTests.lua` | `WeaponDebug.step/clear`, `OrientationAudit.run()`, `CombatTests.analyse()`, `CombatTests.live(opts)` | none | `Audit` |

Not yet on shared services (none exist at the time of writing): Scheduler,
Network, Theme, ObjectPool, QualityService. `AnimConfig.Hue` is a copy of the
design tokens and should be read from Theme once it exists.

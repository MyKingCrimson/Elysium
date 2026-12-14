# Systems registry

Read this before adding a service. One row per shared service: its owner module,
public API, events and config keys. Update it whenever a service is added or its
API changes (TECH-RULES.md, Architecture rules). Started Dec 13 2026 with the
interface services; each thread adds the services it owns.

## Theme (design system values)

- Owner: `roblox/src/shared/ElysiumTheme.lua`, in the place `ReplicatedStorage.ElysiumTheme`. Server-safe.
- Source of truth: the Elysium Game design system (`tokens.json`). No colour, font, size or duration is typed anywhere else.
- API: `Theme.Color` (Sunless), `Theme.Vellum`, `Theme.Alpha`, `Theme.Grade[word]`, `Theme.GradeOrder`, `Theme.gradeKey(word)`, `Theme.Rarity[key]` (old rarity keys shown as grades), `Theme.FontFamily`, `Theme.Font`, `Theme.Type[kind]`, `Theme.Space`, `Theme.Radius`, `Theme.Size`, `Theme.Motion`, `Theme.Image`, `Theme.worldLabel(label, kind)`.
- Old token names (Accent, Muted, Line, Panel, Danger, Fast/Base/Slow and others) are aliases onto the new ones, so older scripts keep working. New code uses the new names.
- Events: none. Config: the module is the config.

## UI components, windowing and input

- Owner: `roblox/src/shared/ElysiumUI.lua`, in the place `ReplicatedStorage.ElysiumUI`. Client only. Re-exports every Theme key.
- Screens: `UI.screen(name, displayOrder)` gives one ScreenGui per layer, scaled to 1920 by 1080.
- Windowing: `UI.setOverlay(name, open)`, `UI.anyOverlay(except)`, `UI.dock(panel, side, width, height)`. Menus dock left or right; no blur, no dim.
- Input: `UI.InputMode`, `UI.isTouch()`, `UI.isGamepad()`, `UI.keyIs(input, letter)` (layout-safe letters, the owner types on AZERTY), `UI.select`, `UI.clearSelection`, `UI.selectable`.
- Settings: `UI.Settings`, `UI.setSetting(key, value)`, signals `UI.SettingsChanged`, `UI.OverlayChanged`.
- Building: `UI.new`, `UI.text(kind, text, props)`, `UI.styleText`, `UI.panel`, `UI.topRule`, `UI.divider`, `UI.keycap`, `UI.button`, `UI.choice`, `UI.bar`, `UI.pips`, `UI.grade`, `UI.gradeBorder`, `UI.image`, `UI.stroke`, `UI.corner`, `UI.padding`, `UI.list`, `UI.wash`, `UI.halo`, `UI.track`.
- Motion: `UI.tween(inst, time, props)` (always Cubic Out), `UI.tweenLinear` (bars), `UI.dur(t)` (honours reduced motion).
- Tooltip: `UI.showTooltip(lines, anchor)`, `UI.moveTooltip()`, `UI.hideTooltip()`. One tooltip exists.
- Toasts: `UI.toast(key, title, detail, kind, seconds)`. Right edge, three at most, the rest queue. `kind` is nil, `"warn"` or `"hope"`. Do not build another notice or popup.
- Item thumbnails: `UI.itemIcon(def, parent)` puts a ViewportFrame thumbnail in a slot; `UI.itemModel(def)` returns the model. Templates are built once per item and cached.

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

Combat is not yet on shared services. Scheduler, Network, ObjectPool and
QualityService do not exist yet. `AnimConfig.Hue` is a copy of the design tokens
and should now be read from Theme (above).

## Time of day, moon phase, weather and wind

- TimeOfDay and MoonPhase: `roblox/src/shared/WorldTime.lua` (`ReplicatedStorage.WorldTime`). Server owns the clock (`WT_Epoch`, `WT_Scale` attributes); both sides read `WorldTime.state()`, `WorldTime.clock()`, `WorldTime.moonPhase()`. Events through `WorldTime.on(name, fn)`: `DayStarted`, `NightStarted`, `FullMoon`, `FullMoonEnded`, `HourChanged`, `PhaseChanged`. Server only: `setClock`, `setScale`, `setMoonPhase`.
- Weather: states and blending in `roblox/src/shared/WeatherData.lua` (`WeatherData.current()` on both sides); the state machine is `roblox/src/server/WeatherService.lua` (`WeatherService.set(name, instant)`, `get()`, `setWetness(x)`). Published as `W_*` attributes on ReplicatedStorage; lightning through `ReplicatedStorage.WorldRemotes.Lightning`. Config: `WeatherData.States`, `WeatherService.CFG` (prevailing wind direction and veer per state live here).
- Wind: `roblox/src/shared/WindField.lua` (`ReplicatedStorage.WindField`), client only, the one source of wind. `WindField.at(x, z)` speed at a spot, `WindField.vector(x, z)`, `WindField.direction()`, `WindField.level()`, `WindField.mean()`. Fed only by WeatherFX (`WindField.update`), which also writes `workspace.GlobalWind` from it. Grass, tree sway, rain and wind sound read it; anything new that moves in the wind should too. Config: `WindField.CFG` (lull share, gust spacing, front speed, strength through the day).
- Client effects: `SkySystem` (suns, moon, lighting, clouds; `setContribution`, `flash`), `DawnFog`, `WeatherFX` (rain, snow, lightning, wet ground, puddles, `WindTree` sway), started in that order by `StarterPlayerScripts.WorldClient`.

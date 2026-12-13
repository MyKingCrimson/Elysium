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

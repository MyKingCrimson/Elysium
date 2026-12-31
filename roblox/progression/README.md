# Progression: Combat Rating, stats, perk cards, abilities, jobs

See "Progression" in `roblox/SYSTEMS.md` for the API and what works in a fight today.

- `shared/` config, decks (generated), rules, build changes, the F2 tab. `server/` the service. `client/` the screens.
- `data/`, `gen_data.py`: the approved designs the decks are made from. `data/` also holds cards players must not know about; they are left out of the decks.
- `patches.py`: every change to live scripts. `build_install.py`: makes `roblox/install/install_progression.lua`; `--dry <live scripts>` checks the anchors.
- `patches_cards.py`, `patches_world.py` (bandages, limbs, skinning, mining, movement), `patches_abilities.py`, `patches_jobs.py`: what cards, abilities and job perks change in live scripts, one installer: `python3 roblox/loot/build_install.py --set progression:patches_abilities [--dry <live scripts>]` makes `roblox/install/install_abilities.lua`. The combat patches fit the playtest file and PR 53, the mining ones the playtest file and PR 80 (`EITHER`).
- `art/`, `UPLOADS.md`: pictures.

## Installing (playtest file only)

1. Save a copy of the place. 2. Extract its scripts, run `build_install.py --dry` on them. 3. Edit mode, run the installer in the command bar; it stops without a change when a script is not the version it was made for. 4. Play: F2, tab Fighter; key J; `SkillTests`.
The playtest file starts with empty character slots: its saves are apart from the main game's (`Save` in `ProgressionConfig`).
Undo: `ServerStorage.ProgressionInstallBackup` and the installer's own backup.

## Checks

    python3 roblox/progression/tests/run.py shared
    python3 roblox/progression/tests/run.py cards
    python3 roblox/progression/tests/run.py abilities
    python3 roblox/progression/tests/run.py jobs <live scripts>
    python3 roblox/progression/tests/run.py server <live scripts>
    python3 roblox/progression/tests/screens/run.py <live scripts> <pictures and fonts> <out> [pc|phone|both]

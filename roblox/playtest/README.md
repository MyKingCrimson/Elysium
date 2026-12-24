# The playtest of 24 December 2026

What was repaired or added straight in the playtest file, brought back here so that it does not live in that file only. The playtest is a copy of the game; none of this is in the main file yet, that waits for the owner's yes.

| File | What it is |
|---|---|
| `install_playtest_tools.lua` | F2 tabs Travel and Stats (with the hard mini games), the free mouse in menus, green vineyard rows near Vessina. Command bar, Edit mode. `UNDO = true` takes it out |
| `installer.lua`, `src/`, `build.mjs` | Its sources. `node roblox/playtest/build.mjs` builds it |
| `install_test.luau` | Offline test: installs, runs twice, undoes, refuses when weapon mastery is missing |
| `install_sea-fixed.lua` | The sea installer as it runs in the playtest. The one in `roblox/sea/install` of the sea's branch does not draw the sea yet |
| `sea-repairs.patch` | The same repairs against the sea's own sources (branch `claude/project-thread-ytpdsj`, commit 0c6d99e8). `git apply`, then build again |
| `dive_arrange_models.lua` | Puts the imported diving models in place, with the numbers of the uploaded pictures filled in |

## Order
F2 is patched by many installers. Run `install_playtest_tools.lua` after the skills, alchemy, mining, sea and diving installers. Ships may come before or after.

## What the sea needed
1. `Config.Reef` was written twice, so `From` and `Below` were lost.
2. The foam colour is `UI.Strike.SeaFoam`, not `UI.Color.SeaFoam`.
3. Each painted picture has its own size; the code gave them all the same one.
4. Growing meshes took the whole memory budget and the sky and rivers got nothing: finished meshes are now made anew with a fixed size.
5. Scripts asked for modules that had not arrived yet: `WaitForChild`.

## Diving models
Studio turned every imported .glb by 180 degrees. Turn each model back (`model:PivotTo(model:GetPivot() * CFrame.Angles(0, math.pi, 0))`) before running `dive_arrange_models.lua`. The fish mesh then looks along +Z, so in `DiveLife` the turn of a fish gets `math.pi` more. The two moray .fbx files need no turn; import them with "Keep Zero Influence Bones" on.

## Tested
In Studio, one player: the mouse in the creator, F2, the inventory and the menu; every place in Travel; all levels to 99 and back, a refused and an accepted armour, a hard anvil round; the vineyards; the sea at low and high tide. Not tested: phone, more than one player, the hard rounds of the jeweller and the workbench.
The installer itself: only offline, where it gives exactly the scripts that run in the playtest.

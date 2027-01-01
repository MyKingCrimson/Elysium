# Wounded limbs look wounded

`install_limb_wounds.lua` links the marks players see to the limb wounds of PR 53. 23 places in 10 scripts, no uploads, Edit mode. **After** `install_weapon_styles.lua`.

- Creatures name their mark (`wound` in CreatureData and KoboldData, `Wound` in SkillConfig and in the table given to CombatNPC "damage"). Claw: bear, Clawdragger, the boulder crab's pincers. Bite: wolves, Clinger, Young Kobold, eels (a bite under water bruises a limb and shows wet). Stab: boar, Hornbearer, Lampbearer, the Elder Mind's lances. Cut: the Stooper's sickle. All others bruise.
- Weapons: a thrust leaves a stab, a slash a cut, a kick or shove a bruise, a mace always a bruise (LimbData.causeOf).
- A mark keeps its kind: only a blow that makes the region look worse leaves a new one.

Nothing changes in damage, chances or timing. New: an eel's bite and the boulder crab's blows bruise a limb (never below 45, so without any effect on play).

## Turn in Studio (about 15 minutes)
1. `MODE = "check"`: it must say "everything fits: 23 places in 10 scripts". If not, stop and send the lines.
2. `MODE = "install"`, then play: F2 wolf, bear, Clawdragger, Young Kobold: let each strike until a limb is marked; a sword's thrust and cut on an armed NPC; a mace on the limb already cut (the cut must stay); an eel under water; console without errors.
3. Stills: one clawed, one bitten, one wet. Save. `MODE = "undo"` takes exactly these lines out.

Tests: `build.py SCRIPTS OUT`, `dryrun.py LUAU SCRIPTS OUT`, `test.py LUAU WORKTREE_OF_PR_53 OUT/after`.

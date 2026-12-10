# Weapon models

Low-poly starter weapons made in Blender and exported as FBX (1 Blender unit = 1 stud;
Studio imports them at 100x, so they are scaled by 0.01 after import).

Convention: the origin is the grip point and the blade or head points along +Z in Blender
(+Y in Studio). In Studio each model gets an invisible `Grip` part as its PrimaryPart and
lives in `ReplicatedStorage.Weapons`.

| Weapon | Length | Parts |
| --- | --- | --- |
| Dagger | 1.8 studs | handle, guard, blade, pommel |
| Sword | 4.1 studs | handle, guard, blade, pommel |
| Spear | 8.3 studs | shaft, collar, head, butt cap |
| Greataxe | 6.0 studs | haft, socket, two axe bits, spike, grip wrap |

`build_weapons.py` regenerates the FBX files from Blender's Python console.

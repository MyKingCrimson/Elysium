# Horse overhaul report

Installed and saved in `Elysium Playtest.rbxl` (Edit mode). A backup of the place from before the import is `Elysium Playtest.before-horse-v2.rbxl`.

## 1. Changes per phase

### Phase 1: fixes
- **Coats baked into textures.** Each body has one shared UV atlas, and every pattern is baked into a 1024² mask in Blender: dapple, roan, fleabit, leopard, appaloosa blanket, pinto, dorsal stripe, sooty, ash cracks and feathers. In game a pattern is a SurfaceAppearance (Overlay, tinted by the coat's pattern colour) on the coat itself, so no spots float. Sizes are taken from real horses: leopard spots about 5–12 cm, dapple rings, a blanket over the rump, pinto patches of 30–100+ cm.
- **Ears.** The back of the skull now runs behind the poll and the ears grow out of it, so there is no gap. The forelock and the mane base sit on the crest.
- **Horsemen halos removed.** In their place is a soft light and particle aura centred on the head that breathes slowly (`HorseLook.Aura`).

### Phase 2: systems
- **Locomotion** (`HorseGait`, client): Idle, Walk, Trot, Canter and Gallop are blended by speed, and cadence = speed ÷ stride, so the feet don't slide. Transitions: start, sliding halt, rear (sometimes, when halted hard) and turn on the spot. The horse leans into turns, footfalls fire plant and lift events, and the rider follows the gait (including a new posting trot).
- **Momentum** (`MountClient`): the horse builds speed by its acceleration, eases off by its braking, slides to a halt when you let go at speed, and brakes before it wheels round. It can't reverse instantly. Turn rate falls with speed.
- **Hair** (`HorseHair`): spring links on the mane, forelock, tail and ears. They react to velocity, acceleration, turning, bounce and `Workspace.GlobalWind`, and switch off beyond 80 studs. Breed styles: long flowing, running braid, button braids, roached, wild, full tail, braided tail, knotted war tail, plus leg feathering on Drafts.
- **Hoofprints** (`HorseFX`): a print profile per horse, and dirt prints only on soft ground.
- **Life:** ear flicks, ears pinned back at a gallop, tail swish, breathing, head toss and snort, pawing, grazing on grass, breath vapour at dawn, at night and in the cold, shaking off water when wet, heavy breathing and a lowered neck when winded, and footstep sounds per gait.

### Phase 3: iconics
| Horse | What it does |
|---|---|
| Emberhoof | Ember prints that burn about 2 s, char, and are gone by about 10 s |
| Ashwalker | Ash-grey cracked coat, a drifting ash cloud with a heavier plume at speed, ash puffs, muffled steps |
| Gilded Plenty | Gold prints with a glint, about 8 s |
| Accord | At a gallop, sometimes 2–6 translucent horse-and-rider pairs ride behind it in a wedge (cosmetic, capped at 6) |
| Everbloom | Glowing flowers burst up where a hoof lands and wither over about 1.5 s when it lifts |
| Unswerving | Six legs, 1.4× size, longest stride. Highest top speed (about 72 studs/s) and stamina (about 74 s of gallop). Loses 90% of its turn rate at full gallop and brakes at 45% of normal, so it's only agile at a walk or trot |
| Pale Courser | Golden white-blond feathered coat, long blonde mane, sheds feathers (about 1 in 8 gold), more at speed |
| Hollowstar | Cool-toned and see-through, legs and flanks dissolve and re-form, fog that is thicker when standing and streams behind at a gallop |
| Platinum Star (working name) | Deep purple and heavily muscled, short wild dark mane, an original star-and-broken-ring emblem on the neck. Its dash (F) causes a "world hush" for players within 60 studs: a shockwave ring, grey-violet colour drain and about 1.2 s of silence. Time doesn't stop. The server cooldown is 50 s |

### Phase 4: Primordial Steed
- Built at 1.5× size, from head to tail:
  - Winter: an ice skull with glowing sockets, an ice-chunk neck, and frost breath.
  - Spring: blossom on the chest and forelegs.
  - Summer: a barrel with pollen.
  - Autumn: the quarters, and a leaf tail that sheds a leaf trail.
- Tree-trunk legs with root feet: the front legs are frosted pale wood, the hind legs dark bark. The moss-and-flower mane changes season along its length.
- Front hooves leave frost and hind hooves leave fallen leaves.
- It can't be rolled. The boss fight grants it with `ServerStorage.StableGrant:Invoke(player, "Primordial")`, which returns `true` or a reason, such as a full stable.

## 2. Config values (each module's config table, at the top of the file)
- **`HorseData.Momentum`:**
  - turnFalloff 0.55
  - brake 26 studs/s²
  - haltBrake ×1.35
  - dashCooldown 9 s
  - dashBoost ×1.35
  - dashTime 0.9 s
  - dashStamina 12%
  - hushCooldown 50 s
  - hushRadius 60
- **Unswerving trait:** Drain 0.3, Gallop 1.25, Understeer 0.9, Brake 0.45. Stats: Speed 1.15, Stamina 1.15, Acceleration 0.7, Handling 0.35. Scale 1.4.
- **`MountClient.CONFIG`:** reverseAngle 120°, reverseBelow 8, pushOff 12, accelScale 5.
  - Measured on Unswerving: 0 to canter (33) in 1.5 s, canter to full gallop (72) in about 2.5 s, 72 to 0 in about 5 s.
  - Its turn rate is 224°/s standing, 161°/s at a canter and 22°/s at full gallop.
- **`HorseGait`:**
  - range 150, life range 80
  - walk 7, trot 15
  - strides Walk 4.4 / Trot 6.2 / Canter 8.6 / Gallop 12.5 studs, × the horse's size
  - lean 0.055 (max 16°)
  - rearChance 0.3, grazeAfter 7 s, cold below 6 °C
- **`HorseHair`:** range 80.
- **`HorseFX` caps:**
  - prints 28 per horse, 160 total
  - flowers 220, feathers 70, leaves 90, spectres 6
  - spectre roll every 4 s at 35%, 2–6 riders living 6–9 s
  - hush: tint (176,160,214), saturation −0.85, hold 1.2 s, ring 130 studs

## 3. Manual art still needed
- Real sounds: hoof sounds per surface and gait, snorts and whinnies. Footsteps currently use a built-in Roblox sound.
- Eyelids, if you want blinking (the eyes are single pieces now).
- Face markings (star, blaze, snip) are not drawn on the new bodies yet. They need a face mask texture like the coat patterns.
- Platinum Star's muscle masses are a bit plate-like and could use an artist's pass.
- A final name and emblem for Platinum Star, if you want to change them.

## 4. Performance notes
- Every effect comes from a part pool and has a hard cap. Effects only run within 150 studs of the camera, hair within 80, and density follows the player's graphics quality.
- Spectre riders move with one BulkMoveTo call per frame.
- Hair springs are about 20 motors per horse.
- Coat patterns cost one texture per body and pattern (40 in total), shared by every horse that uses them.

## 5. Open questions
1. **City gates:** what size are the gates? With a rider, Unswerving needs about 15 studs of height and about 17 studs of length to turn. The game's gates are teleport triggers, so I couldn't measure an archway.
2. **Weather:** which attribute does the weather system set when a horse is wet from rain? The shake-off listens for a `Wet` attribute on the horse, and cold breath reads a `Temperature` attribute.
3. **Dash key:** is F free while mounted, or does combat use it?
4. **Platinum Star's hush cooldown:** I picked 50 s from your 45–60 s range.
5. **Physical riding in automated tests:** in my automated Play sessions the ridden horse doesn't move physically. This was true of every horse before the overhaul too. I checked the momentum, braking, turn falloff, dash and hush by their numbers and effects. Leg blending, hair swing and hoofprints in motion still need you to ride in Play.

## Update after your playtest (grounding and weather)
- **Hooves plant now.** While a hoof is down, the leg sweeps back in a straight line at exactly ground speed, then swings forward in the air. The stride is worked out from each horse's real leg length (`HorseGait.duty`: Walk 0.62, Trot 0.46, Canter 0.4, Gallop 0.32).
- **No sideways skating.** The ridden horse points where it is going, and its velocity follows that heading exactly (`MountClient.CONFIG.grip`).
- **Stops are firmer:**
  - Braking went from 26 to 40 studs/s�, and from a trot or slower the horse stops at 70 studs/s�.
  - The sliding halt only happens from a real gallop.
  - Unswerving's braking went from 0.45 to 0.6.
- **Turn lean** is cut from 16� to 6�.
- **Weather:** Rain, Storm and Snow soak a horse out in the open. Under a roof it stays dry. A soaked horse shakes off the water when it stands still, either as soon as it's out of the rain or every 18�35 s while it pours. Snow also shows its breath all day. (`HorseGait.wetStates`, `coldStates`, `soakSecs` 25, `dripSecs` 60)
- **Answered:** F is free while mounted. City gates are large enough, so Unswerving fits through with a rider.

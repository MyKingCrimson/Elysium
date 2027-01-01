# Two players on one ship: the Studio turn

On a copy of the place only. Do it in the same turn as the two-player check of the sea (`sea/STUDIO-TURN.md`). Studio: Test, Clients and Servers, 2 players.
A = captain, B = crew. F2 gives A the Jaeger, a full hold and "To sea". Write down fps (High and Lowest) and received KB/s for both.

| # | Do | Must happen |
|---|---|---|
| 1 | Both go aboard, A steers through swell and storm, B walks fore and aft | B stays on the plank, no jitter; both see each other on the same plank; no water through the deck |
| 2 | B presses E at the port bows | "Ask to sign on"; A gets the card, Y takes B on, also while steering |
| 3 | B takes the port bows | The hired gunner there disappears for both; B looks along the bows, the sight stays level while she rolls |
| 4 | A fires to port, then to starboard | To port B gets the call and nothing flies until B looses; to starboard A's volley flies |
| 5 | B does nothing for three calls | B is relieved, A has the port bows again |
| 6 | B at the sails under half sail for a minute | "The wind shifts. Haul"; speed the same as before once hauled |
| 7 | F2 Hit, wait 12 s, B at the repairs strikes | Hammer in hand, seen by A; hull rises, planks appear on the side; it stops when B stops |
| 8 | B at the lookout looks at a foe (F2 Foe) and clicks | Name and mark for both, following the ship |
| 9 | F2 Prize | Two shares for A, one for B, a line on both screens |
| 10 | A makes B mate, leaves the wheel; B steers | Works; A takes the wheel back with E |
| 11 | F2 Overboard as B | A sees the mark; B climbs back and is still on the roll |
| 12 | Close A's window | B is told and keeps the ship; the ship is taken in after five minutes and B stands on the pier |
| 13 | F2 No hands, both at posts | Speed and loading of the held posts as with a full crew |
| 14 | Twelve characters aboard (dummies), storm, High and Lowest | 60 fps |
| 15 | The same posts with a gamepad and with the phone emulator | Every post can be taken, worked and left |
| 16 | F2 Hit, then B at the repairs, seen by A | B climbs over the rail onto the plank beside a hired hand, stays on it in a swell, and is back inside the rail when the work ends |
| 17 | `install_ship_crews.lua` in Edit (never `install_ships.lua`: the ships are in already), play, F2 "Sail" a White-oak and a Jaeger, a second ship beside her | Ten dressed hands, face forward, no gaps at the joints, clothes drawn, mallet and brush the right way up; nobody inside timber; hands stand to the bows after a shot; controls list names each group once; fps with two full ships beside each other before and after (60 is the bar). Way back: `undo_ship_crews.lua` |
| 18 | Night, F2 dread 80, lantern out, then lit; then 20 | Mist closes in, the lantern pushes most of it back, at 20 it is gone; a foe at bow range stays visible |
| 19 | The great ships, see `great/UPLOAD-LIST.md`: F2 "Sail" the Bulwark, then the Deepmaw | Both walked from bow to stern: every stair up and down on both sides, the bulwark's gallery and wall walk, nobody falls through or sticks; sails open along their own length; hide seen from both sides; mast falls, wreck shows; bow and horizon from the wheel; on sale in StormWall and Siren's End; fps with both side by side and full crews (60 is the bar). Way back: `2_setup_great_ships.lua` MODE "undo" |

## Players at work (ShipHands)
With two players: take each post in turn and look from the other client. Hands on the wheel, on the rope, on the stock; the kick at a shot; a step of one's own lets go; the figure stands on the planks in a rolling sea; dwarf and werewolf heights.

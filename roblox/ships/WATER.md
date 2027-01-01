# The fast water round the ships: Studio turn (no uploads)
1. After install_ship_crews.lua; before or after the ship parts. The new sea (SeaFixed, commit b9ad03e7 or newer) has to be in, or it stays asleep.
2. roblox/install/install_ship_water.lua in Edit, MODE "check", then "install". "undo" puts the old one back.
3. Look: foam and glass see-through on the meshes, colour of the thrown water by day and night, no flicker where foam lies on the sea, water on deck.
4. Measure with the same place as on Jan 1 (one Ironside at the wharf, then under sail in rough weather, then three hulls): fps with the scripts in and out, ShipSpray.spent(), ShipSpray.frame in the script profile (was 2.41 s of 4 s).
Keep it only if the fps stays within 3 of the run without it. Offline, interpreted: about 0.8 ms a step (30 steps a second) for the nearest ship in a storm, sea questions included; 48 ms before. Mesh writes are not in that number.
5. The critic's list: spray rises and falls with weight, foam slides over the waves, no popping, several ships at once, Lowest, no water inside a hull. Also: wet boards on the White Oak dry slowly, and the sea over the Ironside's bow lies on her roof, not through it.

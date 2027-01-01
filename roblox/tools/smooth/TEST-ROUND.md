# The test round

Run in Studio after every second installer, on the playtest file, with the Studio turn from the coordinator. About 25 minutes.
Quality High, one Studio window in front, nothing else heavy on the PC. Write the lines of `_G.T.lines` under "Results" below.

If a row has no number for your file, write the one you read.
Numbers in the last column are from Jan 1 2027, 19:45 Brussels (73,505,812 bytes). A place fails if it is more than 3 fps lower,
if a hitch is more than 50 ms longer, or if a script error is new. Then run that place again once; if it fails twice, undo the
last installer, run it again, and tell the thread it belongs to.

## Before Play

1. `python3 installers_dry.py --place <newest file> --out /tmp/after <installer>...` has no FAIL, TOOBIG, GONE or DOUBLED, and no repair is lost.
2. After installing, before saving: Edit mode, no red lines in the output.

## In Play

Enter: start Play; Client `task.wait(8)`, then `ProfileRemote:InvokeServer("Create", 1, "Tester", "Human")`; click WAKE, then PLAY.
Paste `test-round.lua` into the client. `T` is `_G.T`; `T.admin(...)` is the F2 menu. Calls of execute_luau end at about 175 s.

| # | What | How | Pass | Jan 1 |
|---|------|-----|------|-------|
| 1 | Start | `T.errors()` 20 s after PLAY | "clean" | clean |
| 2 | F2 | `T.start("F2")`, press F2, 3 s, `T.stop()`; then every tab once; each new thing is listed once | worst under 60 ms | 48 ms |
| 3 | City from outside | stand at (-2406, 6550), walk in along x -2406 to (-2406, 5340) with the recorder on | 57 fps, worst under 200 ms, once | 60 fps, 144 ms |
| 4 | City inside | at (-2406, 5340): `T.look("War Road", 12)` | 57 fps | 59 to 60 |
| 5 | Side door | from (-2438, 5628) walk toward -x, and back | under 200 ms, no black, no fall | 120 to 140 ms |
| 6 | Mines | `T.admin("Mines", "go", { site = "LeadCave", deep = true })`, 10 s, `T.look`; the same for RubyCave, EmeraldCave, SapphireCave | 55 fps, Sapphire 35 | 55 to 61, Sapphire 35 to 45 |
| 7 | Ways between mines | walk one way through (Shield Pool first), open its shortcut, walk back through it; leave the game, come back: still open | no fall, no drowning, no hitch over 60 ms | new |
| 8 | Sea | `T.admin("Ship", "sail", { id = "Ironside" })`; sail 60 s with the recorder on, turn hard once | 57 fps | 60 |
| 9 | Leviathan | `T.admin("Leviathan", "call", { kind = "Lotan", stage = "hunt" })`, 60 s; the same with Shaqum; then `"clear"` for both | 50 fps, nothing breaks through a body | 60 with Shaqum |
| 10 | Fight | `T.admin("SpawnEntity", { kind = "bandit", count = 4 })`; fight 60 s: a light chain to its end, a heavy, a parry, a block, a dodge | 57 fps, every blow lands where it is seen | to be read |
| 11 | Strikes | the same with "Force my strike school" and the NPC row on fire, then storm | 55 fps | to be read |
| 12 | Cards | give one new card, use it, `T.errors()` | it does what the card says | new |
| 13 | Meadow in fog | `T.admin("Travel", ...)` or walk to (-7700, -3200); run `grass-carpet/fog-check/fog_check.lua` from the project files, read `_G.FogCheck` after 3 minutes; the same at (-6072, 3728) and at Hearthholm Delve's mouth | fog within 3 fps of clear | 40 fps in fog on Dec 31 |
| 14 | Nobody stays stuck | stand in a known hollow: (-5988, 99, 2344), then at the edge of a hole in the land (5892, 105, 10558) and step in at x 5918 | back on firm ground within 10 s, no damage, in both | Jan 1: first one put back, hole new |
| 15 | View from the wharf | tour: Vessina, Lumengard, Hearthholm's woods, then the wharf of Vessina, turn round once, 8 directions; `Lighting` attributes `TreeGone` 0 and `TreeGrove` 3800 give the old trees to compare | 45 fps in the worst direction, no bare hills | 35 in the worst, before the repair |
| 16 | Gear (after install_gear) | wear a piece to 80% (F2, Fighter, Gear), give it away through a loot bag, the market and the bulk chest, leave and come back after each | one piece, same mark and wear, never two, never none | new |
| 17 | Beside a living crab or drake | F2, spawn one, stand 30 studs away, 12 s | 55 fps | new |
| 18 | Climbing and the repaired town | climb a 218-stud wall of Vessina, hang still, let go with C, leap; walk the vineyard road (-5364, 2714), the church roof (-5711, 2002), the golden road through the gate (-6210, 2202) | nobody gets stuck, nothing unseen in the way | new |
| 19 | Ships' fast water | Ironside at the wharf, then under sail in rough weather, then three hulls; highest level; `ShipSpray.spent()`, server heartbeat | within 3 fps of the run without it, server 60 | new |
| 20 | Campfires | 1, 5 and 15 in view, highest and lowest level | 55 fps | new |
| 21 | Kobolds at home | stand among the eight in the Coal Cave, 12 s | 55 fps | new |
| 22 | Where the River of Wine meets the sea | (-9672, 86): bank, colours, swim and sail from one into the other | no step in the water, the bank is no wall | new |
| 23 | On foot into the underground sea | Coal Cave to the beach, then back up | the water and its own light are there on arrival, daylight again above | new |
| 24 | Amethyst's hall | mine_fps_probe.lua (PR 78) at (-5428, 205, 4901), 90 s | 55 fps | 42 |
| 25 | End | `T.errors()` | "clean" | clean |

## Two players (after the single round)

Edit: `task.spawn(function() game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, {}) end)`. After about 90 s two clients
and a server are listed. On each client: `ProfileRemote` `"Create"`, then `"Play", 1`. Client delay: `settings().Network.IncomingReplicationLag = 0.08`.

1. They stand facing each other. A strikes, B parries, then blocks, then dodges: B's health and A's stagger are the same on both screens.
2. Both on one ship: one steers, one walks the deck for 30 s. Nobody slides, falls through or hangs beside the hull.
3. Both in the same mine: A opens a work, B sees it move and can walk through.
4. Server: `T.errors()` cannot run there; read `LogService:GetLogHistory()`.
5. End: Server `StudioTestService:EndTest("done")`.

## After

Stop Play, wait 8 s, save. Copy the file to `place-backups/` with the name of the installers in it, and note its size here.

Not covered: a phone, a real mouse at the wheel, Roblox's lowest graphics level, more than two players.

## Results

## Once Lumengard's 37 people are in (PR 49)
Fps before and after, High and Lowest, one minute each: the muster square (-2330, 208, 5300), about 50,000 triangles more and 20 people already at the South gate; the High Hall's council door (-2560, 264, 4868), about 35,000 more, only with the map's round 3. Pass: 60 on High, nobody doubled, nobody off the floor.

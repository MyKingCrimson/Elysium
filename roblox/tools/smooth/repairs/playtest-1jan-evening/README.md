# Small repairs, evening of Jan 1 2027

Found by reading the 891 scripts of the playtest file of 19:45 (73,505,812 bytes). `install_small_repairs.lua`, check / install. NOT run in Studio yet.
Tried outside Studio with `installers_dry.py`, before and after Lotan, weapons, cards, crews, Amaria and strikes; a second run changes nothing.

| Script | Fault | Repair |
|---|---|---|
| CreatureService | asked for fighters before CombatServer had made `CombatNPC`: a warning and a second try at every start | waits for the hook |
| Sea | `setRough` wrote a global `roughAt`, not the module's own, which stood further down | declared above both |
| AdminClient | the two strike school rows of F2 stood there twice | one block |
| AdminServer | the time of the last request stayed for everyone who had left | weak keys |
| CaveLook | crystals at cave mouths switched at one distance | go 8% further out than they come |

Left to the ship crews' installer: `DIVE.init` three times and `CompanyService.init` twice in GameServer, doubled diving rows in ItemData and ControlsData. They cost nothing and change nothing in play.

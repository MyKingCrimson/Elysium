"""Movement (Dec 24): feet that keep their spot, springs for the weight, jumps, dust. Same format as roblox/loot/patches.py.
The hunks come from make_patches.py; run that first when the game has changed."""
import json, pathlib
NAME = "Movement"
OUT = "install_movement.lua"
PATCHES = [(path, [tuple(h) for h in hs]) for path, hs in json.loads((pathlib.Path(__file__).parent / "patches.json").read_text(encoding="utf-8"))]
NEW = [
    ("ReplicatedStorage.Footwork", "ModuleScript", "roblox/src/shared/Footwork.lua"),
    ("ReplicatedStorage.Footfall", "ModuleScript", "roblox/src/shared/Footfall.lua"),
    ("ReplicatedStorage.DeckLegs", "ModuleScript", "roblox/src/shared/DeckLegs.lua"), # before DeckStand, before CombatClient
    ("ReplicatedStorage.WaterEdge", "ModuleScript", "roblox/src/shared/WaterEdge.lua"),
    ("ReplicatedStorage.DeckStand", "ModuleScript", "roblox/src/shared/DeckStand.lua"),
    ("ReplicatedStorage.TouchGuess", "ModuleScript", "roblox/combat/TouchGuess.lua"), # before CombatClient, which needs it
    ("ReplicatedStorage.ClearView", "ModuleScript", "roblox/parkour/ClearView.lua"), # before TravelCam
    ("ReplicatedStorage.TravelCam", "ModuleScript", "roblox/parkour/TravelCam.lua"), # before ParkourClient, which needs it
]

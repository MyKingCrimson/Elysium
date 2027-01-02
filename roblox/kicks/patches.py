"""Three kicks that strike forward (Dec 24): SilatKick, Muay3, MuaySprint. Same format as roblox/loot/patches.py.
The hunks come from roblox/movement/make_patches.py. All or nothing: a stored clip and its pose data belong together."""
import json, pathlib
NAME = "Kicks"
OUT = "install_kicks.lua"
PATCHES = [(path, [tuple(h) for h in hs]) for path, hs in json.loads((pathlib.Path(__file__).parent / "patches.json").read_text(encoding="utf-8"))]
NEW = []

"""Ships: new modules, the F2 menu rows and the F1 key list. Build: python3 roblox/loot/build_install.py --set ships
ReplicatedStorage.Sea (the sea thread's module) must be installed first."""
import os, re
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'src')
NAME, OUT = "Ships", "install_ships.lua"

def block(path, start, end):
    """the piece between two marks, read from the repo's own source, so it is written once"""
    s = open(os.path.join(SRC, path), encoding='utf-8').read()
    a = s.index(start)
    return s[a:s.index(end, a)]

SERVER_END = "local lastCall = {}\nlocal function invoke("
CLIENT_ANCHOR = """{ { text = "Spawn", onClick = function() call("LootBag") end } }, 33)\n"""
CONTROLS_ANCHOR = """	{
		name = "World","""
PATCHES = [
    ("ServerScriptService.AdminServer", [(SERVER_END, block('server/AdminServer.server.lua', "-- [ElysiumShips]", SERVER_END) + SERVER_END)]),
    ("StarterPlayer.StarterPlayerScripts.AdminClient", [(CLIENT_ANCHOR, CLIENT_ANCHOR + block('client/AdminClient.client.lua', "	-- [ElysiumShips]", "\n	-- [ElysiumLore] Lore"))]),
    ("ReplicatedStorage.ControlsData", [(CONTROLS_ANCHOR, block('shared/ControlsData.lua', "	{ -- [ElysiumShips]", CONTROLS_ANCHOR) + CONTROLS_ANCHOR)]),
]
SHARED = ["ShipConfig", "ShipSim", "ShipGunnery", "ShipDamage", "ShipWorld", "ShipCaptain", "ShipDeck", "ShipPredict", "ShipView", "ShipClient"]
NEW = [("ReplicatedStorage.Ships", "ModuleScript", "roblox/ships/Ships.lua")]
NEW += [("ReplicatedStorage.Ships." + n, "ModuleScript", "roblox/ships/%s.lua" % n) for n in SHARED]
NEW += [
    ("ServerScriptService.ShipService", "ModuleScript", "roblox/ships/ShipService.lua"),
    ("ServerScriptService.ShipServer", "Script", "roblox/ships/ShipServer.server.lua"),
    ("StarterPlayer.StarterPlayerScripts.ShipBoot", "LocalScript", "roblox/ships/ShipBoot.client.lua"),
]

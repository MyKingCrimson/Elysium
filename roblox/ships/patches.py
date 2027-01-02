"""Ships: new modules, saving, items, the F2 menu rows and the F1 key list. Build: python3 roblox/loot/build_install.py --set ships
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

G = 'server/GameServer.server.lua'
def line(path, mark):
    """one marked line of the source, put behind the line that stands before it"""
    l = open(os.path.join(SRC, path), encoding='utf-8').read().split("\n")
    n = next(i for i, x in enumerate(l) if mark in x)
    # the leviathans' line may stand in between: anchor on what the live game has
    a = next(i for i in range(n - 1, -1, -1) if "[Elysium" not in l[i] or "[ElysiumLore]" in l[i])
    return (l[a] + "\n", l[a] + "\n" + l[n] + "\n")

ITEMS_ANCHOR = "\n-- What a new Ringbearer starts with."
SERVER_END = "local lastCall = {}\nlocal function invoke("
CLIENT_ANCHOR = """{ { text = "Spawn", onClick = function() call("LootBag") end } }, 33)\n"""
CONTROLS_ANCHOR = """	{
		name = "World","""
LAYER_HEAD = "function L.apply(char, key, joint, cf)\n\tlocal s = states[char]\n\tif not s then return cf end\n"
WAITING = ("Deepmaw", "Bulwark") # empty this once their models are in ReplicatedStorage.ShipMeshes
def INSTALLED(text):
    """in the game a module waits for its neighbours: on a player's machine they arrive one by one"""
    text = re.sub(r'require\("\./(\w+)"\)', r'require(script.Parent:WaitForChild("\1")) :: any', text)
    # the playtest file sails on the sea WITH its walled harbours (HarbourSea wraps Sea, PR 77)
    text = text.replace('WaitForChild("Sea"))', 'WaitForChild("HarbourSea"))')
    # ships whose models have not been brought in yet are not for sale and not in F2
    for ship in WAITING:
        text = re.sub(r'^((?:ShipConfig\.HullOrder|\s*hulls) = .*), "%s"' % ship, r'\1', text, flags=re.M)
    return text

# the towns' own dressmaker, opened to the ships: bodies, clothes and hair of hired hands are made where everybody else's are
NPC_START = "function N.start()\n\treg = Quests.registry()\n"
NPC_FIGURE = """-- [ElysiumShips] A dressed body for whoever shows people of their own (ShipSailors). Yields; nil on failure.
-- own = { drawn = as in NpcOutfits.drawn, gear = as in NpcOutfits.gear }. Not before ready().
function N.ready(): boolean
	return reg ~= nil
end

function N.figure(id: string, race: string, look: any, outfit: string, own: any): Model?
	reg.drawn[id], reg.gear[id] = own.drawn, own.gear
	return buildRig(id, race, look, outfit)
end

"""

PATCHES = [
    ("ServerScriptService.NpcService", [(NPC_START, NPC_FIGURE + NPC_START)]),
    ("ReplicatedStorage.CharacterLayers", [(LAYER_HEAD, LAYER_HEAD + block('shared/CharacterLayers.lua', "\t-- [ElysiumShips]", "\tlocal w = s.overW[key]"))]),
    ("ServerScriptService.AdminServer", [(SERVER_END, block('server/AdminServer.server.lua', "-- [ElysiumShips]", SERVER_END) + SERVER_END)]),
    ("StarterPlayer.StarterPlayerScripts.AdminClient", [(CLIENT_ANCHOR, CLIENT_ANCHOR + block('client/AdminClient.client.lua', "	-- [ElysiumShips]", "\n	-- [ElysiumLore] Lore"))]),
    ("ReplicatedStorage.ItemData", [(ITEMS_ANCHOR, block('shared/ItemData.lua', "\n-- [ElysiumShips]", ITEMS_ANCHOR) + ITEMS_ANCHOR)]),
    ("ServerScriptService.GameServer", [line(G, "ship = c.ship,"), line(G, "ship = type(c.ship)"), line(G, 'WaitForChild("CompanyService")')]),
    ("ReplicatedStorage.ControlsData", [(CONTROLS_ANCHOR, block('shared/ControlsData.lua', "	{ -- [ElysiumShips]", CONTROLS_ANCHOR) + CONTROLS_ANCHOR)]),
]
SHARED = ["ShipConfig", "ShipBody", "ShipSim", "ShipGunnery", "ShipDamage", "ShipWhirl", "ShipWorld", "ShipCaptain", "ShipDeck", "ShipPredict", "ShipCamera", "ShipFire", "ThrownSheet", "WashWindow", "DeckWash", "BowWave", "ShipWash", "ShipSkirt", "ShipSpray", "ShipLine", "SailorData", "ShipFigures", "SailorPose", "CrewWatch", "ShipRopes", "ShipCrew", "ShipHands", "ShipView", "ShipGuard", "ShipLoad", "ShipControls", "ShipFleet", "ShipFooting", "ShipHelm", "ShipHud", "ShipEvents", "ShipClient", "Muster", "CompanyData", "Company", "ShipItems", "ShipStation", "MusterClient", "CompanyClient"]
NEW = [("ReplicatedStorage.Ships", "ModuleScript", "roblox/ships/Ships.lua")]
NEW += [("ReplicatedStorage.Ships." + n, "ModuleScript", "roblox/ships/%s.lua" % n) for n in SHARED]
NEW += [
    ("ServerScriptService.ShipService", "ModuleScript", "roblox/ships/ShipService.lua"),
    ("ServerScriptService.MusterService", "ModuleScript", "roblox/ships/MusterService.lua"),
    ("ServerScriptService.CompanyService", "ModuleScript", "roblox/ships/CompanyService.lua"),
    ("ServerScriptService.ShipSailors", "ModuleScript", "roblox/ships/ShipSailors.lua"),
    ("ServerScriptService.ShipServer", "Script", "roblox/ships/ShipServer.server.lua"),
    ("StarterPlayer.StarterPlayerScripts.ShipBoot", "LocalScript", "roblox/ships/ShipBoot.client.lua"),
]

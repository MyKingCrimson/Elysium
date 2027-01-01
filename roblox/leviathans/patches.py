"""Leviathans: new modules, saving, items, the F2 tab and the F1 key list. Build: python3 roblox/loot/build_install.py --set leviathans
The sea (ReplicatedStorage.Sea, ServerScriptService.SeaService) and the ships (ShipService) must be installed first."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'src')
NAME, OUT = "Leviathans", "install_leviathans.lua"
MARK = "[ElysiumLeviathans]"
RENEW = MARK

def hunk(path, anchor, start, end, after=True):
    """the piece between two marks, read from the repo's own source, so it is written once"""
    s = open(os.path.join(SRC, path), encoding='utf-8').read()
    a = s.index(start)
    piece = s[a:s.index(end, a) + len(end)]
    assert MARK in piece and s.count(anchor) == 1, (path, anchor)
    return (anchor, anchor + piece if after else piece + anchor)

END = "-- [ElysiumLeviathans] end\n"
G = 'server/GameServer.server.lua'
PATCHES = [
    ("ReplicatedStorage.ItemData", [hunk('shared/ItemData.lua', "\n-- What a new Ringbearer starts with.", "\n-- [ElysiumLeviathans]", END, False)]),
    ("ReplicatedStorage.ControlsData", [hunk('shared/ControlsData.lua', '"Menu, then Journal" } }, -- [ElysiumLore]\n', "\t\t{ text = \"The sea's favour", "[ElysiumLeviathans]\n")]),
    ("ServerScriptService.GameServer", [
        hunk(G, "pm = c.lore.pm } or c.lore, -- [ElysiumLore]\n", "\t\t\t\tsea = c.sea,", "(SeaFavourService)\n"),
        hunk(G, "quests, flags, standing (QuestService)\n", "\t\t\t\tsea = type(", "on first use\n"),
        hunk(G, 'WaitForChild("StyleService")).init({ current = current, notify = notify })\n', 'require(game:GetService("ServerScriptService"):WaitForChild("SeaFavourService"))', "[ElysiumLeviathans]\n"),
    ]),
    ("ServerScriptService.AdminServer", [hunk('server/AdminServer.server.lua', "-- Test hook: ServerStorage.AdminDebug", "-- [ElysiumLeviathans]", END + "\n", False)]),
    ("StarterPlayer.StarterPlayerScripts.AdminClient", [hunk('client/AdminClient.client.lua', "\tend -- [ElysiumLore] end\n", "\t-- [ElysiumLeviathans]", END)]),
]
SHARED = ["LeviathanConfig", "LeviathanData", "LeviathanItems", "LeviathanBoxes", "LeviathanBoxesLive", "LeviathanHitbox", "LeviathanHunt", "LeviathanBelow", "LeviathanRealms", "GoddessStage", "GoddessPose", "GoddessScene", "SeaFavour", "LeviathanClient"]
NEW = [("ReplicatedStorage.Leviathans", "ModuleScript", "roblox/leviathans/Leviathans.lua")]
NEW += [("ReplicatedStorage.Leviathans." + n, "ModuleScript", "roblox/leviathans/%s.lua" % n) for n in SHARED]
NEW += [
    ("ServerScriptService.SeaFavourService", "ModuleScript", "roblox/leviathans/SeaFavourService.lua"),
    ("ServerScriptService.LeviathanService", "ModuleScript", "roblox/leviathans/LeviathanService.lua"),
    ("ServerScriptService.LeviathanServer", "Script", "roblox/leviathans/LeviathanServer.server.lua"),
    ("StarterPlayer.StarterPlayerScripts.LeviathanBoot", "LocalScript", "roblox/leviathans/LeviathanBoot.client.lua"),
]

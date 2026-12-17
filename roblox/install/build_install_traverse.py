#!/usr/bin/env python3
"""Builds install_traverse.lua: the Studio command-bar installer for pole
swinging, the rope grappling hook and speed lines.

    python3 roblox/install/build_install_traverse.py

Adds the modules in MODULES and patches ItemData (the hook item), GameServer
(CountItem hook), AdminServer and AdminClient (F2 test course) by marker, so it
is safe to run twice. Run it after install_effects.lua (it needs ObjectPool)
and, for momentum hand-over, after install_parkour.lua. Back the place up first.
"""
import os

import build_install_effects as base

HERE = os.path.dirname(os.path.abspath(__file__))
TAG = "[ElysiumTraverse]"

base.BUILDER = "build_install_traverse.py"
base.TITLE = "Installs pole swinging, the grappling hook and speed lines."
base.OUT = os.path.join(HERE, "install_traverse.lua")
base.MODULES = [
    ("ReplicatedStorage", "TraverseData", "ModuleScript", "shared/TraverseData.lua"),
    ("ReplicatedStorage", "TraverseLocal", "ModuleScript", "shared/TraverseLocal.lua"),
    ("ReplicatedStorage", "PoleSwing", "ModuleScript", "shared/PoleSwing.lua"),
    ("ReplicatedStorage", "Grapple", "ModuleScript", "shared/Grapple.lua"),
    ("ReplicatedStorage", "SpeedLines", "ModuleScript", "shared/SpeedLines.lua"),
    ("ServerScriptService", "TraverseService", "ModuleScript", "server/TraverseService.lua"),
    ("ServerScriptService", "TraverseServer", "Script", "server/TraverseServer.server.lua"),
    ("StarterPlayerScripts", "TraverseClient", "LocalScript", "client/TraverseClient.client.lua"),
]
base.PATCHES = [
    ("ReplicatedStorage", "ItemData", "shared/ItemData.lua", "ItemData: the grappling hook item",
     "\t-- " + TAG + " the rope hook", 'that will hold your weight.",\n\t},\n',
     "local Items = {\n"),
    ("ServerScriptService", "GameServer", "server/GameServer.server.lua", "GameServer: CountItem hook",
     "-- " + TAG + " how many of an item", "\treturn total\nend)\n",
     'bindable("GiveItem", function(player, id, count) return addItem(player, id, count or 1) end)\n'),
    ("ServerScriptService", "AdminServer", "server/AdminServer.server.lua", "AdminServer: swing and hook test course",
     "-- " + TAG + " swing bars and hook rings", '\treturn { ok = true, msg = "Swing bars and hook rings are ahead of you." }\nend\n',
     None),
    ("StarterPlayerScripts", "AdminClient", "client/AdminClient.client.lua", "AdminClient: test course row in Tools",
     "\t-- " + TAG + " test course", '\trow(tl, "Swing and hook course"',
     '\trow(tl, "Clear all spawns"'),
]

if __name__ == "__main__":
    base.build()

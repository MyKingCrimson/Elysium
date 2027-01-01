"""Burning whale oil: new scripts and small patches (admin menu, theme colours). See roblox/loot/build_install.py."""
import os
NAME = 'OilFire'
OUT = 'install_oilfire.lua'
MARKER = '[ElysiumOilFire]'
HERE = os.path.dirname(os.path.abspath(__file__))
THEME_AT = "-- Text drawn straight on the world with no plate (a nameplate, a sign, a\n"
SERVER_AT = "-- [ElysiumMagic] for testing healing: breaks every limb region of your character\n"
CLIENT_AT = "\t\trow(tl, \"Break my limbs\", nil,"
with open(os.path.join(HERE, 'src', 'theme_oilfire.lua.txt'), encoding='utf-8') as f:
    THEME = f.read()

PATCHES = [
	("ReplicatedStorage.ElysiumTheme", [(THEME_AT, THEME + "\n" + THEME_AT)]),
	("ServerScriptService.AdminServer", [(SERVER_AT, """-- [ElysiumOilFire] a cask of burning whale oil before you, or all of it out
handlers.OilFire = function(player, what)
	local hook = ServerStorage:FindFirstChild("OilAdmin")
	if not hook then return { ok = false, msg = "Burning oil is not installed." } end
	local ok, msg = hook:Invoke(player, tostring(what))
	return { ok = ok, msg = msg }
end

""" + SERVER_AT)]),
	("StarterPlayer.StarterPlayerScripts.AdminClient", [(CLIENT_AT, """		-- [ElysiumOilFire]
		row(tl, "Burning whale oil", nil, "A CASK BURSTS ON THE WATER BEFORE YOU", {
			{ text = "Drop", variant = "primary", onClick = function() call("OilFire", "drop") end },
			{ text = "Put out", width = 90, onClick = function() call("OilFire", "clear") end },
		}, 29)
""" + CLIENT_AT)]),
]

FOLDER = "roblox/oilfire/src/"
NEW = [
	("ReplicatedStorage.OilFire", "Folder", None),
	("ReplicatedStorage.OilFire.OilConfig", "ModuleScript", FOLDER + "shared/OilConfig.lua"),
	("ReplicatedStorage.OilFire.OilField", "ModuleScript", FOLDER + "shared/OilField.lua"),
	("ReplicatedStorage.OilFire.OilStore", "ModuleScript", FOLDER + "shared/OilStore.lua"),
	("ReplicatedStorage.OilFire.OilLook", "ModuleScript", FOLDER + "shared/OilLook.lua"),
	("ReplicatedStorage.OilFire.OilSheet", "ModuleScript", FOLDER + "shared/OilSheet.lua"),
	("ReplicatedStorage.OilFire.OilWater", "ModuleScript", FOLDER + "shared/OilWater.lua"),
	("ReplicatedStorage.OilFire.OilView", "ModuleScript", FOLDER + "client/OilView.lua"),
	("ServerScriptService.OilService", "ModuleScript", FOLDER + "server/OilService.lua"),
	("ServerScriptService.OilServer", "Script", FOLDER + "server/OilServer.server.lua"),
	("StarterPlayer.StarterPlayerScripts.OilClient", "LocalScript", FOLDER + "client/OilClient.client.lua"),
]

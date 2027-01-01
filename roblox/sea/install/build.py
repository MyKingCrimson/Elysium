#!/usr/bin/env python3
"""Builds install_sea.lua and undo_sea.lua from ../src and patches.py.

    python3 roblox/sea/install/build.py [folder with the live scripts, to check the patches against] [-] [folder with the playtest's scripts]

Run install_sea.lua in Studio's command bar (Edit mode) on a COPY of the place. It checks every line
it hangs on to first and changes nothing if one is missing; it is safe to run twice.
With the folder of the playtest file's scripts as third argument it also builds update_sea_playtest.lua and
undo_sea_playtest.lua: they replace the sea that file already has and touch nobody else's scripts.
undo_sea.lua takes the same lines and scripts out again and puts the old Terrain water back.
"""
import json
import os
import subprocess
import sys

import patches

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "src")
SHARED = ["SeaConfig", "SeaBedData", "SeaShoreData", "SeaPoolData", "SeaCoastData1", "SeaCoastData2", "SeaCoastData3", "SeaField", "SeaWhirl", "SeaBeast", "SeaWater", "Sea", "SeaStrokes", "SeaClock", "SeaFloat", "SeaLight", "SeaClear", "SeaFar", "SeaChurn", "SeaSurface", "SeaMirror"]
MODULES = [("ReplicatedStorage", n, "ModuleScript", f"shared/{n}.lua") for n in SHARED] + [
    ("ServerScriptService", "SeaService", "ModuleScript", "server/SeaService.lua"),
    ("ServerScriptService", "SeaFinds", "ModuleScript", "server/SeaFinds.lua"),
    ("ServerScriptService", "SeaFocus", "ModuleScript", "server/SeaFocus.lua"),
    ("ServerScriptService", "SeaServer", "Script", "server/SeaServer.server.lua"),
    ("StarterPlayerScripts", "SeaPaint", "ModuleScript", "client/SeaPaint.lua"),
    ("StarterPlayerScripts", "SeaFixed", "ModuleScript", "client/SeaFixed.lua"),
    ("StarterPlayerScripts", "SeaCollar", "ModuleScript", "client/SeaCollar.lua"),
    ("StarterPlayerScripts", "SeaSpray", "ModuleScript", "client/SeaSpray.lua"),
    ("StarterPlayerScripts", "SeaGlint", "ModuleScript", "client/SeaGlint.lua"),
    ("StarterPlayerScripts", "SeaPools", "ModuleScript", "client/SeaPools.lua"),
    ("StarterPlayerScripts", "SeaCoast", "ModuleScript", "client/SeaCoast.lua"),
    ("StarterPlayerScripts", "SeaHeart", "ModuleScript", "client/SeaHeart.lua"),
    ("StarterPlayerScripts", "SeaVault", "ModuleScript", "client/SeaVault.lua"),
    ("StarterPlayerScripts", "SeaRender", "ModuleScript", "client/SeaRender.lua"),
    ("StarterPlayerScripts", "SeaSwim", "ModuleScript", "client/SeaSwim.lua"),
    ("StarterPlayerScripts", "SeaClient", "LocalScript", "client/SeaClient.client.lua"),
]


def read(*path):
    with open(os.path.join(*path), encoding="utf-8") as f:
        return f.read()


def quote(text):
    level = 1
    while "]" + "=" * level + "]" in text:
        level += 1
    eq = "=" * level
    return f"[{eq}[\n{text}]{eq}]"


def all_patches():
    theme = read(SRC, "theme_sea.lua.txt").rstrip() + "\n"
    return patches.PATCHES + [("ReplicatedStorage", "ElysiumTheme", "the sea's colours", "\nreturn UI", "\n" + theme, "before")]


def check(folder):
    """Applies the patches to exported scripts named Place.Name.lua, the way the installer does."""
    out = {}
    for place, name, label, find, put, how in all_patches():
        parent = "StarterPlayer.StarterPlayerScripts" if place == "StarterPlayerScripts" else place
        key = f"{parent}.{name}.lua"
        src = out.get(key) or read(folder, key)
        assert src.count(find) == 1, (name, label, src.count(find))
        a = src.index(find)
        b = a + len(find)
        if how == "before":
            src = src[:a] + put + src[a:]
        elif how == "after":
            line = src.index("\n", b - 1) + 1
            src = src[:line] + put + src[line:]
        else:
            src = src[:a] + put + src[b:]
        out[key] = src
    return out


def build():
    head = "-- Built by roblox/sea/install/build.py. %s\n-- Command bar, Edit mode, on a COPY of the place. Safe to run twice.\n"
    mods = ["local MODULES = {"]
    for place, name, cls, path in MODULES:
        mods.append("{ place = %s, name = %s, class = %s, source = %s }," % (*map(json.dumps, (place, name, cls)), quote(read(SRC, path))))
    mods.append("}\nlocal PATCHES = {")
    for place, name, label, find, put, how in all_patches():
        mods.append("{ place = %s, name = %s, label = %s, how = %s, find = %s, put = %s }," % (
            *map(json.dumps, (place, name, label, how)), quote(find), quote(put)))
    mods.append("}")
    body = "\n".join(mods) + "\n" + read(HERE, "runtime.luau")
    for file, undo, title in (("install_sea.lua", "false", "Installs the sea."), ("undo_sea.lua", "true", "Takes the sea out again.")):
        with open(os.path.join(HERE, file), "w", encoding="utf-8") as f:
            f.write(head % title + f"local UNDO = {undo}\n" + body)
        print(file, os.path.getsize(os.path.join(HERE, file)))


LANDMARKS = ["rib1__bone", "rib2__bone", "rib3__bone", "vert__bone", "hall__army_stone", "hall__slate", "hall__plain", "titan__bone", "titan__plain", "skull__bone", "skull__plain"]


# What the playtest's other scripts give up now that all water is ours: (place, name, find, put). Undo puts the kept script back.
THEME = read(SRC, "theme_sea.lua.txt")


def theme_block(first, last):
    """The lines of theme_sea.lua.txt from the one that begins with first up to the one that begins with last."""
    return THEME[THEME.index("\n" + first) + 1:THEME.index("\n" + last) + 1]


UPDATE_PATCHES = [
    ("ReplicatedStorage", "ElysiumTheme", "\tfoam = UI.Strike.SeaFoam, sand =", theme_block("\t-- the seas under the ground", "\tfoam = UI.Strike") + "\tfoam = UI.Strike.SeaFoam, sand ="),
    ("ReplicatedStorage", "ElysiumTheme", "\tUnder = { Tint", theme_block("\tBelow = {", "\tUnder = {") + "\tUnder = { Tint"),
    ("StarterPlayerScripts", "BelowClient", """local function waters()
	local terrain = workspace.Terrain
	terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance = LOOK.Water, 0.1, 0.5
	terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0.12, 6
end

""", ""),
    ("StarterPlayerScripts", "BelowClient", """	was.water = { terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize, terrain.WaterWaveSpeed }
""", ""),
    ("StarterPlayerScripts", "BelowClient", "	waters()\n	hide(", "	hide("),
    ("StarterPlayerScripts", "BelowClient", "look() waters() end", "look() end"),
    ("StarterPlayerScripts", "BelowClient", """	if was.water then
		local terrain, w = workspace.Terrain, was.water
		terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize, terrain.WaterWaveSpeed = w[1], w[2], w[3], w[4], w[5]
	end
""", ""),
    ("StarterPlayerScripts", "BelowClient", """	for i = -4, LOOK.Far and 3 or -5 do
		for j = -4, 3 do
			local x, z = i * 1024 + 512, j * 1024 + 512
			-- near by it lies deep, under the bed of the water that is there; far off just under the surface
			sheet(`floor{i},{j}`, 1024, x, LOOK.Floor - (if math.sqrt(x * x + z * z) > 1400 then 66 else 120), z, LOOK.Far, 120)
		end
	end
""", ""),
    # the lamps' broken light lay half a stud over flat water; our calm waves reach 1.2
    ("ReplicatedStorage", "BelowAir", "sea + 0.55", "sea + 1.3"),
    # the River of Wine read as blood: dark violet like grape skins, and seen from the sea it keeps its colour, since no sea is engine water any more
    ("ReplicatedStorage", "WaterSystem", "WineDeep = Color3.fromRGB(58, 6, 18)", "WineDeep = Color3.fromRGB(33, 13, 37)"),
    ("ReplicatedStorage", "WaterSystem", "WineEdge = Color3.fromRGB(84, 20, 34)", "WineEdge = Color3.fromRGB(62, 30, 54)"),
    ("ReplicatedStorage", "WaterSystem", "WineFoam = Color3.fromRGB(168, 104, 116)", "WineFoam = Color3.fromRGB(196, 164, 188)"),
    ("StarterPlayerScripts", "WineWater", 'wine = Color3.fromHex("5A1A22"), full = 200, none = 620', 'wine = Color3.fromHex("3C1B34"), full = 700, none = 1300'),
]
# flat plates of older waters that lay on the sea: the mouth of the River of Wine, and the far ring of the core's hall
PLATES = ["NLA_Water20_1_7", "NLA_Water21_0_8", "NLA_Water21_1_9", "NLA_Water21_2_12", "NLA_Water22_0_10", "NLA_Water22_1_11", "NLA_Water22_2_13", "FarWater"]


def checksum(text):
    text = text.replace("\r\n", "\n").rstrip().encode()
    n = len(text)
    for byte in text:
        n = (n * 31 + byte) % 1000000007
    return n


# small changes other threads' installers may have made to an old script before ours comes: that text is known as well, ours holds the change already
ALSO_KNOWN = {"SeaRender": [("	if nearest > REST.Asleep then\n", '	if nearest > REST.Asleep or folder:GetAttribute("Unseen") then\n')]}  # roblox/install/mine_faults.lua


def build_update(folder):
    """The update for a file that has the sea already: each old script is known by its checksum."""
    mods = ["local MODULES = {"]
    earlier = json.loads(read(HERE, "earlier.json"))  # checksums of this update's own earlier versions (c78dd739, 56b030f9, c335face, b9ad03e7, fff26e73; for SeaRender also b9ad03e7 with the mines' wording of the Unseen line): they are simply replaced
    for place, name, cls, path in MODULES:
        if name == "SeaSwim":  # belongs to the diving thread there
            continue
        parent = "StarterPlayer.StarterPlayerScripts" if place == "StarterPlayerScripts" else place
        there = os.path.join(folder, f"{parent}.{name}.lua")
        old = "nil"
        if os.path.exists(there):
            was = read(there).replace("\r\n", "\n")
            sums = [checksum(was)]
            for find, put in ALSO_KNOWN.get(name, []):
                assert was.count(find) == 1, (name, find)
                sums.append(checksum(was.replace(find, put)))
            old = "{ %s }" % ", ".join(map(str, sums))
        mods.append("{ place = %s, name = %s, class = %s, old = %s, ours = { %s }, source = %s }," % (*map(json.dumps, (place, name, cls)), old, ", ".join(map(str, earlier.get(name, []))), quote(read(SRC, path))))
    mods.append("}\nlocal PATCHES = {")
    for place, name, find, put in UPDATE_PATCHES:
        parent = "StarterPlayer.StarterPlayerScripts" if place == "StarterPlayerScripts" else place
        assert read(folder, f"{parent}.{name}.lua").replace("\r\n", "\n").count(find) == 1, (name, find)
        mods.append("{ place = %s, name = %s, find = %s, put = %s }," % (*map(json.dumps, (place, name)), quote(find), quote(put)))
    old_water = json.loads(read(HERE, "old_water.json"))  # the Terrain water at sea level, as boxes { x0, z0, x1, z1 }, read from the saved file
    mods.append("}\nlocal PLATES = { %s }\nlocal OLD_WATER = {" % ", ".join(map(json.dumps, PLATES)))
    for key, top, deep in (("above", 0, 52), ("below", -3000, 40), ("core", -6400, 40)):
        mods.append("{ top = %d, deep = %d, boxes = {%s} }," % (top, deep, ",".join("{%d,%d,%d,%d}" % tuple(b) for b in old_water[key])))
    mods.append("}\nlocal LANDMARKS = { %s }" % ", ".join(map(json.dumps, LANDMARKS)))
    body = "\n".join(mods) + "\n" + read(HERE, "runtime_update.luau")
    for file, undo in (("update_sea_playtest.lua", "false"), ("undo_sea_playtest.lua", "true")):
        with open(os.path.join(HERE, file), "w", encoding="utf-8") as f:
            f.write("-- Built by roblox/sea/install/build.py for the playtest file. Command bar or execute, Edit mode. Safe to run twice.\n" + f"local UNDO = {undo}\n" + body)
        print(file, os.path.getsize(os.path.join(HERE, file)))


if __name__ == "__main__":
    if len(sys.argv) > 1:
        target = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] != "-" else None
        for key, src in check(sys.argv[1]).items():
            if target:
                os.makedirs(target, exist_ok=True)
                with open(os.path.join(target, key), "w", encoding="utf-8") as f:
                    f.write(src)
            print("fits", key)
    build()
    if len(sys.argv) > 3:
        build_update(sys.argv[3])

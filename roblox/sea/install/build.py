#!/usr/bin/env python3
"""Builds install_sea.lua and undo_sea.lua from ../src and patches.py.

    python3 roblox/sea/install/build.py [folder with the live scripts, to check the patches against]

Run install_sea.lua in Studio's command bar (Edit mode) on a COPY of the place. It checks every line
it hangs on to first and changes nothing if one is missing; it is safe to run twice.
undo_sea.lua takes the same lines and scripts out again and puts the old Terrain water back.
"""
import json
import os
import subprocess
import sys

import patches

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "src")
SHARED = ["SeaConfig", "SeaBedData", "SeaShoreData", "SeaPoolData", "SeaField", "SeaWhirl", "SeaBeast", "Sea", "SeaStrokes", "SeaClock", "SeaFloat", "SeaLight", "SeaClear", "SeaFar", "SeaChurn", "SeaSurface"]
MODULES = [("ReplicatedStorage", n, "ModuleScript", f"shared/{n}.lua") for n in SHARED] + [
    ("ServerScriptService", "SeaService", "ModuleScript", "server/SeaService.lua"),
    ("ServerScriptService", "SeaFinds", "ModuleScript", "server/SeaFinds.lua"),
    ("ServerScriptService", "SeaServer", "Script", "server/SeaServer.server.lua"),
    ("StarterPlayerScripts", "SeaPaint", "ModuleScript", "client/SeaPaint.lua"),
    ("StarterPlayerScripts", "SeaMesh", "ModuleScript", "client/SeaMesh.lua"),
    ("StarterPlayerScripts", "SeaCollar", "ModuleScript", "client/SeaCollar.lua"),
    ("StarterPlayerScripts", "SeaSpray", "ModuleScript", "client/SeaSpray.lua"),
    ("StarterPlayerScripts", "SeaGlint", "ModuleScript", "client/SeaGlint.lua"),
    ("StarterPlayerScripts", "SeaPools", "ModuleScript", "client/SeaPools.lua"),
    ("StarterPlayerScripts", "SeaHeart", "ModuleScript", "client/SeaHeart.lua"),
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


if __name__ == "__main__":
    if len(sys.argv) > 1:
        target = sys.argv[2] if len(sys.argv) > 2 else None
        for key, src in check(sys.argv[1]).items():
            if target:
                os.makedirs(target, exist_ok=True)
                with open(os.path.join(target, key), "w", encoding="utf-8") as f:
                    f.write(src)
            print("fits", key)
    build()

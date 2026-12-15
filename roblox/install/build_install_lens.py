#!/usr/bin/env python3
"""Builds install_lens.lua: the Studio command-bar installer for the lens
flares and the eye adaptation (client only, no patches).

    python3 roblox/install/build_install_lens.py

Needs SkySystem and ElysiumTheme in the place. Safe to run twice. Back the
place up first. After uploading tools/lensflare's sheet, set CFG.Sheet in
src/shared/LensFX.lua to its asset id and rebuild.
"""
import os

import build_install_effects as base

HERE = os.path.dirname(os.path.abspath(__file__))

base.BUILDER = "build_install_lens.py"
base.TITLE = "Installs the lens flares and the eye adaptation."
base.OUT = os.path.join(HERE, "install_lens.lua")
base.MODULES = [
    ("ReplicatedStorage", "LensFX", "ModuleScript", "shared/LensFX.lua"),
    ("StarterPlayerScripts", "LensClient", "LocalScript", "client/LensClient.client.lua"),
]
base.PATCHES = []

if __name__ == "__main__":
    base.build()

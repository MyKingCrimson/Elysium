#!/usr/bin/env python3
"""Builds ../install/install_craft_rhythm.lua: rewrites only the rhythm minigame's
modules (RecipeConfig, Recipes, RhythmMap, RhythmGame) in ReplicatedStorage.Craft.

Use it on a place that already has the crafting framework: unlike the full
install_craft.lua it leaves mining, smithing and the book's other scripts alone."""
import pathlib
d = pathlib.Path(__file__).resolve().parent
NAMES = ["RecipeConfig", "Recipes", "RhythmMap", "RhythmGame"]
out = ["-- Elysium: crafting rhythm minigame rework (bigger board, steady beat, count-in,",
       "-- lines to the next note, early/late meter, difficulty rising with Crafting level).",
       "-- Run in Studio (Edit mode), command bar. Rewrites only these ModuleScripts in",
       "-- ReplicatedStorage.Craft: " + ", ".join(NAMES) + ". Safe to rerun.",
       "local craft = game:GetService(\"ReplicatedStorage\"):WaitForChild(\"Craft\")",
       "local report = {}",
       "local function put(name, source)",
       "\tlocal s = craft:FindFirstChild(name)",
       "\tif s and not s:IsA(\"ModuleScript\") then s:Destroy() s = nil end",
       "\tif not s then s = Instance.new(\"ModuleScript\") s.Name = name s.Parent = craft end",
       "\ts.Source = source",
       "\ttable.insert(report, \"wrote \" .. s:GetFullName() .. \" (\" .. #source .. \")\")",
       "end"]
for n in NAMES:
    src = (d / f"{n}.lua").read_text(encoding="utf-8").lstrip("﻿")
    if "]==========]" in src:
        raise SystemExit(f"{n} contains the long-string closer")
    out.append(f'put("{n}", [==========[{src}]==========])')
out.append('print("[ElysiumRhythm] " .. table.concat(report, "; "))')
out.append('game:GetService("ReplicatedStorage"):SetAttribute("_RhythmInstall", table.concat(report, "; "))')
t = "\n".join(out) + "\n"
p = d.parent / "install" / "install_craft_rhythm.lua"
p.write_text(t, encoding="utf-8", newline="\n")
print(f"built {p.name} ({len(t)} chars)")

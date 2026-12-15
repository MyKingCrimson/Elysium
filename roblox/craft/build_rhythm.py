#!/usr/bin/env python3
"""Builds ../install/install_craft_rhythm.lua for the crafting rhythm minigame.

- Rewrites the minigame's own modules in ReplicatedStorage.Craft:
  RecipeConfig, Recipes, RhythmMap, RhythmGame.
- Patches (does not replace) CraftFramework, RecipeService (ServerScriptService)
  and CraftBookClient (StarterPlayerScripts) with the add-ons: practice runs,
  personal bests, the timing tip. Each patch is the change between the default
  branch and this folder, applied by exact text; a patch already in place is
  skipped, one whose old text is missing is reported (DRIFT) and left alone, so
  live edits by other threads survive.
Use it on a place that already has the crafting framework: it leaves mining,
smithing and the rest alone (unlike the full install_craft.lua)."""
import difflib, pathlib, subprocess
d = pathlib.Path(__file__).resolve().parent
BASE = "origin/claude/elysium-world-database-ysdxud"
WHOLE = ["RecipeConfig", "Recipes", "RhythmMap", "RhythmGame"]
PATCH = [("ServerScriptService", "CraftFramework"), ("ServerScriptService", "RecipeService"),
         ("StarterPlayer.StarterPlayerScripts", "CraftBookClient")]
CLOSE = "]==========]"

def read(n):
    return (d / f"{n}.lua").read_text(encoding="utf-8").lstrip("﻿")

def hunks(old, new):
    a, b = old.splitlines(keepends=True), new.splitlines(keepends=True)
    out = []
    for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag == "equal":
            continue
        ctx = 2
        while True:
            lo, hi = max(0, i1 - ctx), min(len(a), i2 + ctx)
            o = "".join(a[lo:hi])
            n = "".join(a[lo:i1]) + "".join(b[j1:j2]) + "".join(a[i2:hi])
            if old.count(o) == 1 or ctx > 12:
                break
            ctx += 1
        assert old.count(o) == 1, "ambiguous hunk"
        out.append((o, n))
    return out

L = lambda s: f"[==========[{s}{CLOSE}"
out = ["-- Elysium: crafting rhythm minigame (rework + add-ons). Run in Studio (Edit mode), command bar.",
       "-- Rewrites ReplicatedStorage.Craft: " + ", ".join(WHOLE) + ".",
       "-- Patches in place: " + ", ".join(n for _, n in PATCH) + " (practice runs, personal bests, timing tip).",
       "-- Safe to rerun.",
       "local craft = game:GetService(\"ReplicatedStorage\"):WaitForChild(\"Craft\")",
       "local report = {}",
       "local function put(name, source)",
       "\tlocal s = craft:FindFirstChild(name)",
       "\tif s and not s:IsA(\"ModuleScript\") then s:Destroy() s = nil end",
       "\tif not s then s = Instance.new(\"ModuleScript\") s.Name = name s.Parent = craft end",
       "\ts.Source = source",
       "\ttable.insert(report, \"wrote \" .. name)",
       "end",
       "local function find(path, name)",
       "\tlocal p = game",
       "\tfor part in string.gmatch(path, \"[^.]+\") do p = p and (p == game and game:GetService(part) or p:FindFirstChild(part)) end",
       "\treturn p and p:FindFirstChild(name)",
       "end",
       "local function patch(path, name, hunks)",
       "\tlocal s = find(path, name)",
       "\tif not s then table.insert(report, \"MISSING \" .. name) return end",
       "\tlocal src, done, skip, drift = s.Source, 0, 0, 0",
       "\tfor _, h in ipairs(hunks) do",
       "\t\tlocal a = string.find(src, h[1], 1, true)",
       "\t\tif string.find(src, h[2], 1, true) then skip += 1",
       "\t\telseif a then src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, a + #h[1]) done += 1",
       "\t\telse drift += 1 end",
       "\tend",
       "\tif drift > 0 then table.insert(report, (\"DRIFT %s: %d hunk(s) not found, script left unchanged\"):format(name, drift)) return end",
       "\ts.Source = src",
       "\ttable.insert(report, (\"patched %s: %d applied, %d already in\"):format(name, done, skip))",
       "end"]
for n in WHOLE:
    src = read(n)
    assert CLOSE not in src
    out.append(f'put("{n}", {L(src)})')
for path, n in PATCH:
    old = subprocess.run(["git", "show", f"{BASE}:roblox/craft/{n}.lua"], capture_output=True, text=True, check=True, cwd=d).stdout.lstrip("﻿")
    hs = hunks(old, read(n))
    body = ",\n".join("\t{ " + L(o) + ", " + L(nw) + " }" for o, nw in hs)
    out.append(f'patch("{path}", "{n}", {{\n{body}\n}})')
out.append('print("[ElysiumRhythm] " .. table.concat(report, "; "))')
out.append('game:GetService("ReplicatedStorage"):SetAttribute("_RhythmInstall", table.concat(report, "; "))')
t = "\n".join(out) + "\n"
p = d.parent / "install" / "install_craft_rhythm.lua"
p.write_text(t, encoding="utf-8", newline="\n")
print(f"built {p.name} ({len(t)} chars)")

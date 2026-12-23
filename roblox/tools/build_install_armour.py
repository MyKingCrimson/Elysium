"""Builds roblox/install/install_armour_roster.lua (armour) and install_outfits.lua (drawn outfits): item data and recipe wiring.

Purpose: the hide and lore items go into the live EquipmentData, and the forged armour's four
cuts (recipes, looks, skill gates) are patched into the live crafting and skill modules in place,
hunk by hunk, so other threads' newer code in the place is kept.
Dependencies: git (the hunks are this branch's changes since BASE), roblox/install/armour_items.lua.txt.
The outfits come in on their own (their sheets are uploaded separately, install/upload_outfits.lua), so either can go first.
Usage: python roblox/tools/build_install_armour.py [base-commit] [--place <scripts of the main .rbxl, from rbxl_scripts.py>]
With --place the changes are merged into the place's own modules first, so newer work of other threads there does not stop a hunk; where
both changed the same lines the place's stay (ALSO holds what must still go in there).
Run in Studio (edit mode) after install_armour_refresh.lua and install_cloth_sim.lua. Safe to run again.
"""
from __future__ import annotations

import difflib
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ARGS = sys.argv[1:]
PLACE = Path(ARGS.pop(ARGS.index("--place") + 1)) if "--place" in ARGS else None
BASE = next((a for a in ARGS if a != "--place"), "origin/claude/elysium-world-database-ysdxud")
ALSO = {"ItemModels": [("LowerArm = 0.035, Hand = 0.025, LowerLeg = 0.035,", "LowerArm = 0.035, Hand = 0.025, UpperLeg = 0.02, LowerLeg = 0.035,")]}
PATCHED = ["craft/CraftConfig.lua", "craft/CraftData.lua", "craft/Recipes.lua", "craft/ForgeClient.lua", "skills/SkillConfig.lua", "skills/SkillData.lua",
           "src/shared/ItemModels.lua", "src/shared/ArmorVisuals.lua", "src/client/EquipmentClient.client.lua",
           "craft/RecipeConfig.lua", "craft/CraftFramework.lua", "craft/BulkService.lua", "craft/CraftBookClient.lua"]
OUTFIT_PATCHED = ["craft/RecipeConfig.lua", "src/server/EquipmentService.lua"]
OUTFIT_WHOLE = ["src/shared/BodyCloth.lua", "src/shared/WardrobeConfig.lua", "src/server/Wardrobe.lua", "src/client/WardrobeClient.client.lua"]  # written whole: they belong to the drawn clothes only
OUTFIT_ROW = 'Outfit"'  # marks the recipe hunks that belong to the outfits

HEAD = r"""-- Elysium: %WHAT%. Edit mode. Safe to run again.
local SS = game:GetService("ServerStorage")
local lines = {}
local function note(text) table.insert(lines, text) end
local function find(name)
	local found
	for _, d in ipairs(game:GetDescendants()) do
		local ok, isModule = pcall(function() return d:IsA("LuaSourceContainer") and d.Name == name end)
		if ok and isModule and not d:IsDescendantOf(SS) then
			if found then note(name .. ": more than one copy, not patched: " .. d:GetFullName()) end
			found = found or d
		end
	end
	return found
end
-- Replaces `old` by `new` once; reports when the place already has it or has drifted.
local function hunk(name, index, old, new)
	local m = find(name)
	if not m then note(name .. ": NOT FOUND") return end
	local src = m.Source
	if string.find(src, new, 1, true) then note(name .. " hunk " .. index .. ": already in place") return end
	local a, b = string.find(src, old, 1, true)
	if not a then note(name .. " hunk " .. index .. ": NOT APPLIED (the place differs here)") return end
	m.Source = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
	note(name .. " hunk " .. index .. ": applied")
end
"""

ITEMS = r"""
-- %TITLE%, in EquipmentData. The outfits' block sits before the armour sets', and both before the belts.
do
	local m = find("EquipmentData")
	local block = [==[%ITEMS%]==]
	if not m then
		note("EquipmentData: NOT FOUND")
	else
		local from = string.find(m.Source, "\t-- [%MARK%]", 1, true)
		local to = string.find(m.Source, "\t-- Belts", from or 1, true)
		local nextBlock = string.find(m.Source, "\t-- [ArmourSets]", (from or 0) + 1, true)
		if nextBlock and to and nextBlock < to then to = nextBlock end
		if to then
			m.Source = string.sub(m.Source, 1, (from or to) - 1) .. block .. string.sub(m.Source, to)
			note("EquipmentData: %TITLE% " .. (if from then "replaced" else "added"))
		else
			note("EquipmentData: NOT APPLIED (no Belts anchor)")
		end
	end
end
"""

# The first three sets got models of their own: their looks name the set, once the meshes are in the place.
FIRST_SETS = r"""
do
	local m, meshes = find("EquipmentData"), game:GetService("ReplicatedStorage"):FindFirstChild("ItemMeshes")
	if m then
		local out, set, named = {}, nil, 0
		for _, line in ipairs(string.split(m.Source, "\n")) do
			if string.find(line, "kind = ", 1, true) then set = if string.find(line, 'slot = "Belt"', 1, true) then nil else string.match(line, 'kind = "armor".- set = "(%w+)"') end
			if (set == "Wayfarer" or set == "Warden" or set == "Vanguard") and meshes and meshes:FindFirstChild(set .. "Torso") then
				local a, b = string.find(line, "look = { ", 1, true)
				if a and not string.find(line, "set = ", b, true) then
					local helm = if meshes:FindFirstChild(set .. "Helm") then string.format('helm = "%sHelm", ', set) else ""
					line = string.sub(line, 1, b) .. string.format('set = "%s", ', set) .. helm .. string.sub(line, b + 1)
					named += 1
				end
			end
			if string.find(line, 'name = "Wayfarer Hood"', 1, true) then line = string.gsub(line, "Wayfarer Hood", "Wayfarer Headgear") named += 1 end -- hers is a rain hat
			table.insert(out, line)
		end
		if named > 0 then m.Source = table.concat(out, "\n") end
		note("EquipmentData: " .. named .. " looks of the first sets named (15 and one new name the first time, 0 after that or while their pack is not imported)")
	end
end
"""

WHOLE = r"""
do
	local m = find("%NAME%")
	if m then m.Source = %SOURCE% note("%NAME%: written") else note("%NAME%: NOT FOUND") end
end
"""

TAIL = r"""
local report = SS:FindFirstChild("%REPORT%") or Instance.new("StringValue")
report.Name = "%REPORT%"
report.Value = table.concat(lines, "\n")
report.Parent = SS
print(report.Value)
"""


def long_string(text: str) -> str:
    level = 2
    while "]" + "=" * level + "]" in text:
        level += 1
    return f"[{'=' * level}[\n{text}]{'=' * level}]" if text.startswith("\n") else f"[{'=' * level}[{text}]{'=' * level}]"


def hunks(old: str, new: str) -> list[tuple[str, str]]:
    """This branch's changes to one file as (old text, new text) pairs, each old text unique in the old file."""
    a, b = old.splitlines(keepends=True), new.splitlines(keepends=True)
    out = []
    for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag == "equal":
            continue
        before, after = 1, 1
        while True:  # widen the context until the old text is found once only
            lo, hi = max(0, i1 - before), min(len(a), i2 + after)
            text = "".join(a[lo:hi])
            if old.count(text) == 1 or (lo == 0 and hi == len(a)):
                break
            before, after = before + 1, after + 1
        out.append((text, "".join(a[lo:i1]) + "".join(b[j1:j2]) + "".join(a[i2:hi])))
    return out


def merged(name: str, base: str, ours: str) -> tuple[str, str]:
    """The module as it is in the place, and the same with this branch's changes in it."""
    index = json.loads((PLACE / "_index.json").read_text())
    found = [e for e in index if e["path"].split(".")[-1] == name and not e["path"].startswith("ServerStorage")]
    if len(found) != 1:
        raise SystemExit(f"{name}: {len(found)} copies in the place")
    place = (PLACE / found[0]["file"]).read_text()
    with tempfile.TemporaryDirectory() as tmp:
        files = [Path(tmp, part) for part in ("place", "base", "ours")]
        for file, text in zip(files, (place, base, ours)):
            file.write_text(text)
        new = subprocess.run(["git", "merge-file", "-p", "--ours", *map(str, files)], capture_output=True, text=True, check=True).stdout
    for old, more in ALSO.get(name, []):
        if new.count(old) == 1:
            new = new.replace(old, more)
        elif more not in new:
            raise SystemExit(f"{name}: no place for {more}")
    return place, new


def patches(paths: list[str], outfits: bool) -> list[str]:
    """The hunk calls of these files; of the recipe list, only the outfits' rows or only the rest."""
    calls = []
    for path in paths:
        old = subprocess.run(["git", "show", f"{BASE}:roblox/{path}"], capture_output=True, text=True, check=True, cwd=ROOT).stdout
        new = (ROOT / path).read_text()
        if PLACE:
            old, new = merged(Path(path).name.split(".")[0], old, new)
        for index, (was, now) in enumerate(hunks(old, new), 1):
            if path.endswith("RecipeConfig.lua") and (OUTFIT_ROW in now) != outfits:
                continue
            calls.append(f'hunk("{Path(path).name.split('.')[0]}", {index}, {long_string(was)}, {long_string(now)})\n')
    return calls


def write(target: str, what: str, report: str, title: str, mark: str, items: str, calls: list[str]) -> None:
    block = ITEMS.replace("%TITLE%", title).replace("%MARK%", mark).replace("%ITEMS%", (ROOT / "install" / items).read_text())
    text = HEAD.replace("%WHAT%", what) + block + "".join(calls) + TAIL.replace("%REPORT%", report)
    (ROOT / "install" / target).write_text(text)
    print(target, len(text), "bytes;", len(calls), "steps")


def main() -> None:
    write("install_armour_roster.lua", "armour roster data (hunting and lore items, forged armour in four cuts, Steelmaw's two-skill recipes, optional thigh guards, race parts under armour)",
          "ArmourRosterReport", "Hide and lore armour items", "ArmourSets", "armour_items.lua.txt", [FIRST_SETS, *patches(PATCHED, False)])
    whole = [WHOLE.replace("%NAME%", Path(path).name.split(".")[0]).replace("%SOURCE%", long_string((ROOT / path).read_text())) for path in OUTFIT_WHOLE]
    write("install_outfits.lua", "drawn outfits (underarmour with its own legs), their recipes and the bigger wardrobe",
          "OutfitsReport", "Drawn outfits", "Outfits", "wardrobe_items.lua.txt", whole + patches(OUTFIT_PATCHED, True))


if __name__ == "__main__":
    main()

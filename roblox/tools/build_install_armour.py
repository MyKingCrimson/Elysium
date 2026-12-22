"""Builds roblox/install/install_armour_roster.lua: item data and recipe wiring for the armour roster.

Purpose: the hide and lore items go into the live EquipmentData, and the forged armour's four
cuts (recipes, looks, skill gates) are patched into the live crafting and skill modules in place,
hunk by hunk, so other threads' newer code in the place is kept.
Dependencies: git (the hunks are this branch's changes since BASE), roblox/install/armour_items.lua.txt.
Usage: python roblox/tools/build_install_armour.py [base-commit]
Run in Studio (edit mode) after install_armour_refresh.lua and install_cloth_sim.lua. Safe to run again.
"""
from __future__ import annotations

import difflib
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASE = sys.argv[1] if len(sys.argv) > 1 else "origin/claude/elysium-world-database-ysdxud"
PATCHED = ["craft/CraftConfig.lua", "craft/CraftData.lua", "craft/Recipes.lua", "craft/ForgeClient.lua", "skills/SkillConfig.lua", "skills/SkillData.lua",
           "src/shared/ItemModels.lua", "src/shared/ArmorVisuals.lua"]

HEAD = r"""-- Elysium: armour roster data (hunting and lore items, forged armour in four cuts, optional thigh guards, race parts under armour). Edit mode. Safe to run again.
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
-- Hide and lore armour items, before the belts in EquipmentData.
do
	local m = find("EquipmentData")
	local block = [==[%ITEMS%]==]
	if not m then
		note("EquipmentData: NOT FOUND")
	elseif string.find(m.Source, "[ArmourSets]", 1, true) then
		local a = string.find(m.Source, "\t-- [ArmourSets]", 1, true)
		local b = string.find(m.Source, "\t-- Belts", 1, true)
		if a and b and a < b then
			m.Source = string.sub(m.Source, 1, a - 1) .. block .. string.sub(m.Source, b)
			note("EquipmentData: armour sets replaced")
		else
			note("EquipmentData: NOT APPLIED (markers out of order)")
		end
	else
		local b = string.find(m.Source, "\t-- Belts", 1, true)
		if b then
			m.Source = string.sub(m.Source, 1, b - 1) .. block .. string.sub(m.Source, b)
			note("EquipmentData: armour sets added")
		else
			note("EquipmentData: NOT APPLIED (no Belts anchor)")
		end
	end
end
"""

TAIL = r"""
local report = SS:FindFirstChild("ArmourRosterReport") or Instance.new("StringValue")
report.Name = "ArmourRosterReport"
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


def main() -> None:
    text = HEAD + ITEMS.replace("%ITEMS%", (ROOT / "install" / "armour_items.lua.txt").read_text())
    count = 0
    for path in PATCHED:
        old = subprocess.run(["git", "show", f"{BASE}:roblox/{path}"], capture_output=True, text=True, check=True, cwd=ROOT).stdout
        name = Path(path).stem
        for index, (was, now) in enumerate(hunks(old, (ROOT / path).read_text()), 1):
            text += f"hunk({name!r}, {index}, {long_string(was)}, {long_string(now)})\n".replace(f"hunk('{name}'", f'hunk("{name}"')
            count += 1
    target = ROOT / "install" / "install_armour_roster.lua"
    target.write_text(text + TAIL)
    print(target, len(text), "bytes;", count, "hunks")


if __name__ == "__main__":
    main()

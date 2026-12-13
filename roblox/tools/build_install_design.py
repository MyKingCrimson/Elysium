#!/usr/bin/env python3
"""Builds the design system installer(s) for Roblox Studio's command bar.

    python3 roblox/tools/build_install_design.py <live-dir> [max-part-bytes]

<live-dir> holds the scripts read out of the place the installer is for (one
file per script and _index.json, as written by tools/rbxl_scripts.py). For
every script below the installer carries the new source and the hash of the
live source it was made against. In Studio it writes a script only when the
live source still has that hash, so work another thread installed since is
never overwritten: such scripts are skipped and listed in the report.
"""
import json, pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SPS = "StarterPlayer.StarterPlayerScripts."
# repo file -> (path in the place, class)
SCRIPTS = {
    "src/shared/ElysiumTheme.lua": ("ReplicatedStorage.ElysiumTheme", "ModuleScript"),
    "src/shared/ElysiumUI.lua": ("ReplicatedStorage.ElysiumUI", "ModuleScript"),
    "src/shared/LimbData.lua": ("ReplicatedStorage.LimbData", "ModuleScript"),
    "src/shared/EquipmentData.lua": ("ReplicatedStorage.EquipmentData", "ModuleScript"),
    "src/client/MenuClient.client.lua": (SPS + "MenuClient", "LocalScript"),
    "src/client/HUDClient.client.lua": (SPS + "HUDClient", "LocalScript"),
    "src/client/InventoryClient.client.lua": (SPS + "InventoryClient", "LocalScript"),
    "src/client/EquipmentClient.client.lua": (SPS + "EquipmentClient", "LocalScript"),
    "src/client/StyleClient.client.lua": (SPS + "StyleClient", "LocalScript"),
    "src/client/ConditionClient.client.lua": (SPS + "ConditionClient", "LocalScript"),
    "src/client/ControlsClient.client.lua": (SPS + "ControlsClient", "LocalScript"),
    "src/client/AdminClient.client.lua": (SPS + "AdminClient", "LocalScript"),
    "src/server/AdminServer.server.lua": ("ServerScriptService.AdminServer", "Script"),
    "skills/SkillsClient.lua": (SPS + "SkillsClient", "LocalScript"),
    "craft/CraftConfig.lua": ("ReplicatedStorage.Craft.CraftConfig", "ModuleScript"),
    "craft/RhythmGame.lua": ("ReplicatedStorage.Craft.RhythmGame", "ModuleScript"),
    "craft/CraftBookClient.lua": (SPS + "CraftBookClient", "LocalScript"),
    "craft/CraftClient.lua": (SPS + "CraftClient", "LocalScript"),
    "craft/ForgeClient.lua": (SPS + "ForgeClient", "LocalScript"),
    "craft/MarketClient.lua": (SPS + "MarketClient", "LocalScript"),
    "craft/CraftWorld.lua": ("ServerScriptService.CraftWorld", "ModuleScript"),
    "stable/StableClient.lua": (SPS + "StableClient", "LocalScript"),
    "stable/MountClient.lua": (SPS + "MountClient", "LocalScript"),
    "stable/StableServer.lua": ("ServerScriptService.MountServer", "Script"),
    "map/runtime/CityGates.client.lua": (SPS + "CityGatesClient", "LocalScript"),
    "src/shared/GrassSystem.lua": ("ReplicatedStorage.GrassSystem", "ModuleScript"),
}
OPEN, CLOSE = "[==========[", "]==========]"

def norm(text: str) -> str:
    return text.replace("\r", "").lstrip("\ufeff").lstrip("\n")

def djb2(text: str) -> int:
    h = 5381
    for b in norm(text).encode("utf-8"):
        h = (h * 33 + b) % 4294967296
    return h

HEAD = '''-- Elysium Game design system installer, part %d of %d. Run in Studio (Edit mode),
-- parts in order. Built by roblox/tools/build_install_design.py: do not edit.
-- Writes a script only when its live source is the one this was built against
-- (or it is already installed); anything else is skipped and reported.
local FORCE = {} -- e.g. { ["ReplicatedStorage.ElysiumUI"] = true } to overwrite a changed script
local report = {}
local function hash(s)
	local h = 5381
	local started = false
	for i = 1, #s do
		local b = string.byte(s, i)
		if b ~= 13 and (started or b ~= 10) then
			started = true
			h = (h * 33 + b) %% 4294967296
		end
	end
	return h
end
local function put(path, class, expected, source)
	local parts = string.split(path, ".")
	local parent = game:GetService(parts[1])
	for i = 2, #parts - 1 do
		parent = parent and parent:FindFirstChild(parts[i])
	end
	if not parent then table.insert(report, "MISSING PARENT  " .. path) return end
	local name = parts[#parts]
	local s = parent:FindFirstChild(name)
	if not s then
		if expected ~= "new" then table.insert(report, "NOT FOUND, skipped  " .. path) return end
		s = Instance.new(class)
		s.Name = name
		s.Source = source
		s.Parent = parent
		table.insert(report, "created  " .. path)
		return
	end
	local live = hash(s.Source)
	if live == hash(source) then table.insert(report, "already installed  " .. path) return end
	if expected ~= "new" and live ~= expected and not FORCE[path] then
		table.insert(report, "CHANGED SINCE READ, skipped  " .. path)
		return
	end
	s.Source = source
	table.insert(report, "wrote  " .. path)
end
'''
TAIL = '''
local text = table.concat(report, "\\n")
local out = game:GetService("ServerStorage"):FindFirstChild("DesignInstallReport%d") or Instance.new("StringValue")
out.Name = "DesignInstallReport%d"
out.Value = text
out.Parent = game:GetService("ServerStorage")
print("Elysium design system, part %d:\\n" .. text)
'''

def main():
    live_dir = pathlib.Path(sys.argv[1])
    limit = int(sys.argv[2]) if len(sys.argv) > 2 else 180_000
    index = {e["path"]: e for e in json.load(open(live_dir / "_index.json"))}
    entries = []
    for rel, (path, cls) in SCRIPTS.items():
        src = norm((ROOT / rel).read_text(encoding="utf-8"))
        if CLOSE in src:
            raise SystemExit(f"{rel} contains the long-string closer")
        live = index.get(path)
        expected = "new" if not live else str(djb2((live_dir / live["file"]).read_text(encoding="utf-8")))
        if live and expected == str(djb2(src)):
            continue  # the place already holds this source
        exp = '"new"' if expected == "new" else expected
        entries.append(f'put("{path}", "{cls}", {exp}, {OPEN}\n{src}{CLOSE})\n')
    parts, cur = [], []
    for e in entries:
        if cur and sum(map(len, cur)) + len(e) > limit:
            parts.append(cur); cur = []
        cur.append(e)
    if cur:
        parts.append(cur)
    outdir = ROOT / "install"
    for old in outdir.glob("install_design_system_*.lua"):
        old.unlink()
    for i, p in enumerate(parts, 1):
        text = HEAD % (i, len(parts)) + "".join(p) + TAIL % (i, i, i)
        (outdir / f"install_design_system_{i}.lua").write_text(text, encoding="utf-8", newline="\n")
        print(f"part {i}: {len(p)} scripts, {len(text)} chars")

if __name__ == "__main__":
    main()

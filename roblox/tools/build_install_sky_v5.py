"""Builds the Studio installer for the painted sky bodies (sky-bodies v5) and Kairos green.

Usage: python3 roblox/tools/build_install_sky_v5.py <out.lua>

What the installer does in the place (command bar, edit mode), all or nothing:
  * ReplicatedStorage.SkySystem: replaced whole, only if it still equals commit 5696974 (sun fix 4,
    length + byte sum), the version live in Elysium Remake since Dec 17 05:05.
  * ReplicatedStorage.SkyPainter, HorizonRing, HorizonData: new ModuleScripts (the far-land ring, point 17).
  * ElysiumTheme, FogService: patched by hunks (each old block must be found exactly once), so
    other threads' changes to those scripts stay.
  * The CityGates LocalScript: its Kairos preset (two lines, whatever values the place has now;
    the bugfix thread's sync of Dec 17 changed them) is replaced by the Theme.Sky.Kairos one.
  * Copies of every changed script go to ServerStorage.SkyV5Backup first.
"""
import difflib
import subprocess
import sys

BASE = "5696974"
SKY = "roblox/src/shared/SkySystem.lua"
PATCHED = {
    "ElysiumTheme": ("roblox/src/shared/ElysiumTheme.lua", 'RS:FindFirstChild("ElysiumTheme")'),
    "FogService": ("roblox/src/shared/FogService.lua", 'RS:FindFirstChild("FogService")'),
}


def show(rev, path):
    return subprocess.check_output(["git", "show", f"{rev}:{path}"]).decode()


def byte_sum(text):
    return sum(text.encode()) % 2147483647


def long_string(text):
    level = 1
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    return f"[{eq}[\n{text}]{eq}]"


def hunks(old, new, context=2):
    """(old block, new block) pairs with a little context, from the line diff."""
    a, b = old.splitlines(keepends=True), new.splitlines(keepends=True)
    out = []
    for group in difflib.SequenceMatcher(None, a, b).get_grouped_opcodes(context):
        i1, i2 = group[0][1], group[-1][2]
        j1, j2 = group[0][3], group[-1][4]
        out.append(("".join(a[i1:i2]), "".join(b[j1:j2])))
    return out


def main(out_path):
    head = "HEAD"
    sky_old, sky_new = show(BASE, SKY), show(head, SKY)
    painter = show(head, "roblox/src/shared/SkyPainter.lua")
    ring = show(head, "roblox/src/shared/HorizonRing.lua")
    ring_data = show(head, "roblox/src/shared/HorizonData.lua")
    lua = [
        "-- Sky-bodies v5 installer (built by roblox/tools/build_install_sky_v5.py). Edit mode, command bar.",
        "-- All or nothing: checks everything first, backs up to ServerStorage.SkyV5Backup, then writes.",
        'local RS = game:GetService("ReplicatedStorage")',
        'local SS = game:GetService("ServerStorage")',
        "local function sum(s) local t = 0 for i = 1, #s do t = (t + string.byte(s, i)) % 2147483647 end return t end",
        "local function findLocal(name)",
        '\tfor _, d in ipairs(game:GetService("StarterPlayer"):GetDescendants()) do',
        '\t\tif d.Name == name and d:IsA("LocalScript") then return d end',
        "\tend",
        "end",
        "local problems, writes = {}, {}",
        f"local sky = RS:FindFirstChild(\"SkySystem\")",
        f"local skyNew = {long_string(sky_new)}",
        f"if not sky then table.insert(problems, \"SkySystem missing\")",
        f"elseif #sky.Source ~= {len(sky_old.encode())} or sum(sky.Source) ~= {byte_sum(sky_old)} then",
        f"\ttable.insert(problems, \"SkySystem is not {BASE}: \" .. #sky.Source .. \" \" .. sum(sky.Source))",
        "else table.insert(writes, { sky, skyNew }) end",
        f"local painterSource = {long_string(painter)}",
        f"local ringSource = {long_string(ring)}",
        f"local ringDataSource = {long_string(ring_data)}",
    ]
    for name, (path, finder) in PATCHED.items():
        pairs = hunks(show(BASE, path), show(head, path))
        lua.append(f"do -- {name}: {len(pairs)} hunks")
        lua.append(f"\tlocal s = {finder}")
        lua.append(f'\tif not s then table.insert(problems, "{name} missing") else')
        lua.append("\t\tlocal src = s.Source")
        for old, new in pairs:
            lua.append(f"\t\tlocal old, new = {long_string(old)}, {long_string(new)}")
            lua.append("\t\tlocal at = string.find(src, old, 1, true)")
            lua.append("\t\tif not at or string.find(src, old, at + 1, true) then")
            lua.append(f'\t\t\ttable.insert(problems, "{name}: a block is not found exactly once: " .. string.sub(old, 1, 60))')
            lua.append("\t\telse src = string.sub(src, 1, at - 1) .. new .. string.sub(src, at + #old) end")
        lua.append("\t\ttable.insert(writes, { s, src })")
        lua.append("\tend")
        lua.append("end")
    kairos = [l for l in show(head, "roblox/map/runtime/CityGates.client.lua").splitlines(keepends=True)]
    at = next(i for i, l in enumerate(kairos) if l.startswith('\t["The City of Kairos"] = {'))
    kairos_new = "".join(kairos[at - 1:at + 2])  # its comment line and the two preset lines
    lua += [
        "do -- CityGates: the Kairos preset",
        '\tlocal s = findLocal("CityGatesClient") or findLocal("CityGates") -- the place names it CityGatesClient',
        '\tif not s then table.insert(problems, "CityGates missing") else',
        '\t\tlocal src = s.Source',
        r"""		local a, b = string.find(src, '\t%["The City of Kairos"%] = {[^\n]*\n[^\n]*\n')""",
        r"""		if not a or string.find(src, '%["The City of Kairos"%] = {', b) then""",
        r"""			table.insert(problems, "CityGates: the Kairos preset is not found exactly once")""",
        "\t\telse",
        f"\t\t\tsrc = string.sub(src, 1, a - 1) .. {long_string(kairos_new)} .. string.sub(src, b + 1)",
        r"""			src = string.gsub(src, "Kairos's violet dusk", "Kairos's green twilight")""",
        "\t\t\ttable.insert(writes, { s, src })",
        "\t\tend",
        "\tend",
        "end",
    ]
    lua += [
        "if #problems > 0 then",
        '\tprint("SKYV5 nothing changed:") for _, p in ipairs(problems) do print("SKYV5  ", p) end',
        "\treturn",
        "end",
        'local backup = SS:FindFirstChild("SkyV5Backup") or Instance.new("Folder")',
        'backup.Name = "SkyV5Backup"',
        "backup.Parent = SS",
        "for _, w in ipairs(writes) do",
        "\tif not backup:FindFirstChild(w[1].Name) then w[1]:Clone().Parent = backup end",
        "end",
        "for _, w in ipairs(writes) do w[1].Source = w[2] end",
        'local p = RS:FindFirstChild("SkyPainter") or Instance.new("ModuleScript")',
        'p.Name = "SkyPainter"',
        "p.Source = painterSource",
        "p.Parent = RS",
        "for name, source in pairs({ HorizonRing = ringSource, HorizonData = ringDataSource }) do",
        '\tlocal m = RS:FindFirstChild(name) or Instance.new("ModuleScript")',
        "\tm.Name = name",
        "\tm.Source = source",
        "\tm.Parent = RS",
        "end",
        'print("SKYV5 installed:", #writes, "scripts patched, SkyPainter + HorizonRing + HorizonData added", "; backups in ServerStorage.SkyV5Backup")',
    ]
    with open(out_path, "w") as f:
        f.write("\n".join(lua) + "\n")
    print(out_path, sum(len(l) + 1 for l in lua), "bytes")


if __name__ == "__main__":
    main(sys.argv[1])

"""Builds the Studio installer for the sky v5 critic fixes (in-game review round 1, Dec 17).

Usage: python3 roblox/tools/build_install_sky_v5b.py <base rev> <out.lua>
  <base rev>: the commit whose scripts are live in the place (sky v5 as installed by install_sky_v5.lua).

What the installer does in the place (command bar, edit mode), all or nothing:
  * ReplicatedStorage.SkySystem, ElysiumTheme, HorizonRing: patched by hunks (each old block
    must be found exactly once), so other threads' changes to those scripts stay.
  * Copies of every changed script go to ServerStorage.SkyV5bBackup first.
"""
import difflib
import subprocess
import sys

PATCHED = {
    "SkySystem": "roblox/src/shared/SkySystem.lua",
    "ElysiumTheme": "roblox/src/shared/ElysiumTheme.lua",
    "HorizonRing": "roblox/src/shared/HorizonRing.lua",
}


def show(rev, path):
    return subprocess.check_output(["git", "show", f"{rev}:{path}"]).decode()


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


def main(base, out_path):
    lua = [
        "-- Sky v5b installer (built by roblox/tools/build_install_sky_v5b.py). Edit mode, command bar.",
        "-- All or nothing: checks everything first, backs up to ServerStorage.SkyV5bBackup, then writes.",
        'local RS = game:GetService("ReplicatedStorage")',
        'local SS = game:GetService("ServerStorage")',
        "local problems, writes = {}, {}",
    ]
    for name, path in PATCHED.items():
        pairs = hunks(show(base, path), show("HEAD", path))
        lua.append(f"do -- {name}: {len(pairs)} hunks")
        lua.append(f'\tlocal s = RS:FindFirstChild("{name}")')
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
    lua += [
        "if #problems > 0 then",
        '\tprint("SKYV5B nothing changed:") for _, p in ipairs(problems) do print("SKYV5B  ", p) end',
        "\treturn",
        "end",
        'local backup = SS:FindFirstChild("SkyV5bBackup") or Instance.new("Folder")',
        'backup.Name = "SkyV5bBackup"',
        "backup.Parent = SS",
        "for _, w in ipairs(writes) do",
        "\tif not backup:FindFirstChild(w[1].Name) then w[1]:Clone().Parent = backup end",
        "end",
        "for _, w in ipairs(writes) do w[1].Source = w[2] end",
        'print("SKYV5B installed:", #writes, "scripts patched; backups in ServerStorage.SkyV5bBackup")',
    ]
    with open(out_path, "w") as f:
        f.write("\n".join(lua) + "\n")
    print(out_path, sum(len(l) + 1 for l in lua), "bytes")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])

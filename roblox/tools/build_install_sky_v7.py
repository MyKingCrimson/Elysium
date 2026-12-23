"""Builds the Studio installer for sky v7: new suns, moon, far mountains, painted skies and cloud cards.

Usage: python3 roblox/tools/build_install_sky_v7.py <base rev> <out.lua>
  <base rev>: the commit whose sky scripts are live in the place (bcd7125 = sky v5b).
Upload the pictures, fill sky_ids.json and cloud_card_ids.json, run sky_theme_block.py and commit first.

What the installer does in the place (command bar, edit mode), all or nothing:
  * SkySystem, SkyPainter, HorizonRing, HorizonData: replaced whole, only if the live script still
    equals <base rev> (length + byte sum).
  * ElysiumTheme: patched by hunks (each old block must be found exactly once), so other threads'
    changes to it stay.
  * Copies of every changed script go to ServerStorage.SkyV7Backup first.
"""
import difflib
import subprocess
import sys

SHARED = "roblox/src/shared/"
WHOLE = ("SkySystem", "SkyPainter", "HorizonRing", "HorizonData")
THEME = "ElysiumTheme"


def byte_sum(text):
    return sum(text.encode()) % 2147483647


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
        "-- Sky v7 installer (built by roblox/tools/build_install_sky_v7.py). Edit mode, command bar.",
        "-- All or nothing: checks everything first, backs up to ServerStorage.SkyV7Backup, then writes.",
        'local RS = game:GetService("ReplicatedStorage")',
        'local SS = game:GetService("ServerStorage")',
        "local problems, writes = {}, {}",
        "local function sum(text)",
        "\tlocal total = 0",
        "\tfor i = 1, #text, 4096 do",
        "\t\tfor _, b in ipairs({ string.byte(text, i, math.min(i + 4095, #text)) }) do total += b end",
        "\tend",
        "\treturn total % 2147483647",
        "end",
        "local function whole(name, bytes, check, new)",
        "\tlocal s = RS:FindFirstChild(name)",
        "\tif not s then table.insert(problems, name .. \" missing\") return end",
        "\tif #s.Source ~= bytes or sum(s.Source) ~= check then",
        "\t\ttable.insert(problems, name .. \" is not the expected version (\" .. #s.Source .. \" bytes)\")",
        "\t\treturn",
        "\tend",
        "\ttable.insert(writes, { s, new })",
        "end",
    ]
    for name in WHOLE:
        old, new = show(base, f"{SHARED}{name}.lua"), show("HEAD", f"{SHARED}{name}.lua")
        lua.append(f'whole("{name}", {len(old.encode())}, {byte_sum(old)}, {long_string(new)})')
    pairs = hunks(show(base, f"{SHARED}{THEME}.lua"), show("HEAD", f"{SHARED}{THEME}.lua"))
    lua += [f"do -- {THEME}: {len(pairs)} hunks", f'\tlocal s = RS:FindFirstChild("{THEME}")',
            f'\tif not s then table.insert(problems, "{THEME} missing") else', "\t\tlocal src = s.Source"]
    for old, new in pairs:
        lua += [
            f"\t\tlocal old, new = {long_string(old)}, {long_string(new)}",
            "\t\tlocal at = string.find(src, old, 1, true)",
            "\t\tif not at or string.find(src, old, at + 1, true) then",
            f'\t\t\ttable.insert(problems, "{THEME}: a block is not found exactly once: " .. string.sub(old, 1, 60))',
            "\t\telse src = string.sub(src, 1, at - 1) .. new .. string.sub(src, at + #old) end",
        ]
    lua += [
        "\t\ttable.insert(writes, { s, src })",
        "\tend",
        "end",
        "if #problems > 0 then",
        '\tprint("SKYV7 nothing changed:") for _, p in ipairs(problems) do print("SKYV7  ", p) end',
        "\treturn",
        "end",
        'local backup = SS:FindFirstChild("SkyV7Backup") or Instance.new("Folder")',
        'backup.Name = "SkyV7Backup"',
        "backup.Parent = SS",
        "for _, w in ipairs(writes) do",
        "\tif not backup:FindFirstChild(w[1].Name) then w[1]:Clone().Parent = backup end",
        "end",
        "for _, w in ipairs(writes) do w[1].Source = w[2] end",
        'print("SKYV7 installed:", #writes, "scripts; backups in ServerStorage.SkyV7Backup")',
    ]
    with open(out_path, "w") as f:
        f.write("\n".join(lua) + "\n")
    print(out_path, sum(len(l) + 1 for l in lua), "bytes")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])

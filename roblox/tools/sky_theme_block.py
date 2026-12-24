"""Writes the Theme.Sky.Skies block (between the BEGIN/END SKIES markers of
ElysiumTheme.lua) from sky_ids.json (uploaded asset ids per face) and the haze
and lit-cloud colours in paint_skies.COLOURS and MIST_COLOURS. Only skies with all five faces are written.
Skies called Mist<Sky> go into Theme.Sky.MistSkies as <Sky> (BEGIN/END MIST SKIES): they stand in for it in the mist look.
Also writes Theme.Sky.CloudCards from cloud_card_ids.json (BEGIN/END CLOUD CARDS).
Usage: python roblox/tools/sky_theme_block.py
"""
import json
import pathlib
import re

HERE = pathlib.Path(__file__).parent
THEME = HERE.parent / "src" / "shared" / "ElysiumTheme.lua"
MIST = "Mist"
FACES = (("Lf", "lf"), ("Bk", "bk"), ("Rt", "rt"), ("Ft", "ft"), ("Up", "up"))


def colours():
    # read the table as text so this tool does not need numpy
    src = (HERE / "paint_skies.py").read_text()
    bodies = [part.split("\n}", 1)[0] for part in src.split("COLOURS = {")[1:]]
    cols = {m[0]: m[1].split() for body in bodies for m in re.findall(r'"(\w+)":\s*"([^"]+)"', body)}
    sunsets = {m[0]: (int(m[1]), m[2].split()) for m in re.findall(r'"(\w+)": dict\(Az=(\d+), .*?Away="([^"]+)"', src)}
    dawns = {n: int(a) for n, a in re.findall(r'"(\w+)": (\d+)', re.search(r"^SUNRISE = \{(.*?)\}", src, re.S | re.M)[1])}
    rain = int(re.search(r"^SHAFT = dict\(Az=(\d+)", src, re.M)[1])
    return cols, sunsets, dawns, rain


def between(a, b):
    """The colour half way: the land and the cloud cards have one colour all round, a sunset has two sides."""
    return "".join(f"{(int(a[i:i + 2], 16) + int(b[i:i + 2], 16)) // 2:02X}" for i in (0, 2, 4))


def sky_rows(ids, cols, sunsets, dawns, rain, prefix):
    """The table rows of the skies with this prefix ("" = those without one), named without it."""
    rows = []
    for name in sorted(ids):
        faces = ids[name]
        if name.startswith(MIST) != bool(prefix) or any(k not in faces for _, k in FACES):
            continue
        parts = [f'{lua} = "rbxassetid://{faces[k]}"' for lua, k in FACES]
        colour = cols.get(name) or cols[name[len(prefix):]]  # a mist night keeps the night's own colours
        warm = colour
        at, away = sunsets.get(name, (dawns.get(name), colour))
        colour = [between(a, b) for a, b in zip(colour, away)]
        parts.append(f'Haze = hex("#{colour[6]}")')
        parts.append(f'Cloud = hex("#{colour[5]}")')
        if at is not None:
            parts.append(f"SunAt = {at}")
        if name.startswith(MIST + "Storm"):
            parts.append(f"RainAt = {rain}")
        if name in sunsets:
            parts.append(f'HazeSun = hex("#{warm[6]}")')
            parts.append(f'HazeAway = hex("#{away[6]}")')
        rows.append(f"\t\t{name[len(prefix):]} = {{ {', '.join(parts)} }},")
    return rows


def main():
    ids = json.loads((HERE / "sky_ids.json").read_text())
    cols, sunsets, dawns, rain = colours()
    new, count = THEME.read_text(), 0
    for mark, table, prefix in (("SKIES", "Skies", ""), ("MIST SKIES", "MistSkies", MIST)):
        rows = sky_rows(ids, cols, sunsets, dawns, rain, prefix)
        count += len(rows)
        block = "\n".join([f"\t-- BEGIN {mark} (generated)", f"\t{table} = {{", *rows, "\t},", f"\t-- END {mark}"])
        new = re.sub(rf"\t-- BEGIN {mark} \(generated\).*?\t-- END {mark}", lambda _: block, new, flags=re.S)
    cards = json.loads((HERE / "cloud_card_ids.json").read_text())
    images = ", ".join(f'"rbxassetid://{cards[k]}"' for k in sorted(cards))
    block = f"\t-- BEGIN CLOUD CARDS (generated)\n\tCloudCards = {{ Images = {{ {images} }} }},\n\t-- END CLOUD CARDS"
    new = re.sub(r"\t-- BEGIN CLOUD CARDS \(generated\).*?\t-- END CLOUD CARDS", lambda _: block, new, flags=re.S)
    THEME.write_text(new)
    print(count, "skies and", len(cards), "cloud cards written")


if __name__ == "__main__":
    main()

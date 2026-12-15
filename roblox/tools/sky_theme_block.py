"""Writes the Theme.Sky.Skies block (between the BEGIN/END SKIES markers of
ElysiumTheme.lua) from sky_ids.json (uploaded asset ids per face) and the haze
and lit-cloud colours in paint_skies.COLOURS. Only skies with all five faces are written.
Also writes Theme.Sky.CloudCards from cloud_card_ids.json (BEGIN/END CLOUD CARDS).
Usage: python roblox/tools/sky_theme_block.py
"""
import json
import pathlib
import re

HERE = pathlib.Path(__file__).parent
THEME = HERE.parent / "src" / "shared" / "ElysiumTheme.lua"
FACES = (("Lf", "lf"), ("Bk", "bk"), ("Rt", "rt"), ("Ft", "ft"), ("Up", "up"))


def colours():
    # read the table as text so this tool does not need numpy
    src = (HERE / "paint_skies.py").read_text()
    body = src.split("COLOURS = {", 1)[1].split("\n}", 1)[0]
    return {m[0]: m[1].split() for m in re.findall(r'"(\w+)":\s*"([^"]+)"', body)}


def main():
    ids = json.loads((HERE / "sky_ids.json").read_text())
    cols = colours()
    lines = ["\t-- BEGIN SKIES (generated)", "\tSkies = {"]
    for name in sorted(ids):
        faces = ids[name]
        if any(k not in faces for _, k in FACES):
            continue
        parts = [f'{lua} = "rbxassetid://{faces[k]}"' for lua, k in FACES]
        parts.append(f'Haze = hex("#{cols[name][6]}")')
        parts.append(f'Cloud = hex("#{cols[name][5]}")')
        lines.append(f"\t\t{name} = {{ {', '.join(parts)} }},")
    lines += ["\t},", "\t-- END SKIES"]
    text = THEME.read_text()
    new = re.sub(r"\t-- BEGIN SKIES \(generated\).*?\t-- END SKIES", lambda _: "\n".join(lines), text, flags=re.S)
    cards = json.loads((HERE / "cloud_card_ids.json").read_text())
    images = ", ".join(f'"rbxassetid://{cards[k]}"' for k in sorted(cards))
    block = f"\t-- BEGIN CLOUD CARDS (generated)\n\tCloudCards = {{ Images = {{ {images} }} }},\n\t-- END CLOUD CARDS"
    new = re.sub(r"\t-- BEGIN CLOUD CARDS \(generated\).*?\t-- END CLOUD CARDS", lambda _: block, new, flags=re.S)
    THEME.write_text(new)
    print(len(lines) - 4, "skies and", len(cards), "cloud cards written")


if __name__ == "__main__":
    main()

#!/bin/sh
# Starts the sea's own scripts in a stand-in for the engine. sh test/start_test.sh <luau> <folder with exported scripts named Place.Name.lua>
set -e
here=$(cd "$(dirname "$0")/.." && pwd); tmp=$(mktemp -d)
python3 - "$here" "$2" "$tmp" <<'P'
import glob, os, re, sys
here, live, tmp = sys.argv[1:]
NAMES = "game workspace task os Vector3 Vector2 Color3 CFrame UDim2 Instance Content RaycastParams NumberRange NumberSequence NumberSequenceKeypoint ColorSequence Random warn Enum require script".split()
head = "".join(f"local {n} = G.{n} " for n in NAMES)
out = ["--!nocheck", "local mods = {}"]
for path in sorted(glob.glob(here + "/src/*/*.lua")):
    name = os.path.basename(path).split(".")[0]
    text = re.sub(r"^export type", "type", open(path).read(), flags=re.M)
    out.append(f"mods.{name} = function(G: any): any {head}\n{text}\nend")
    config = re.findall(r"^Config\.(\w+) =", text, re.M) if name == "SeaConfig" else []
    twice = {k for k in config if config.count(k) > 1}
    if twice:
        sys.exit(f"FAIL  set twice in SeaConfig, the second one wins: {', '.join(sorted(twice))}")
live_theme = open(live + "/ReplicatedStorage.ElysiumTheme.lua").read().replace("\r\n", "\n")
def table(name):  # one of the live theme's own tables of colours
    return re.search(rf"^UI\.{name} = {{.*?^}}", live_theme, re.M | re.S).group(0)
sea = open(here + "/src/theme_sea.lua.txt").read()
out.append("local function theme(Color3: any): any local hex, UI = Color3.fromHex, {} :: any\n" + "\n".join([table("Color"), table("Strike"), sea]) + "\nreturn UI end")
out.append("require('./start_test')(mods, theme, require)")
open(tmp + "/go.luau", "w").write("\n".join(out))
P
cp "$here/test/start_test.luau" "$tmp/"; cd "$tmp" && "$1" -O2 go.luau; rm -rf "$tmp"

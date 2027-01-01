#!/bin/sh
# sh test/update_test.sh <luau> <folder with the live scripts> <folder with the playtest's scripts>, files named Place.Name.lua
set -e
here=$(cd "$(dirname "$0")/.." && pwd); tmp=$(mktemp -d)
python3 "$here/install/build.py" "$2" - "$3" > /dev/null
python3 - "$here" "$3" "$tmp" <<'P'
import sys, os
here, live, tmp = sys.argv[1:]
sys.path.insert(0, here + "/install")
import build
out = ["--!nocheck", "local env: any = {}", "local real = require", "local game, Instance, workspace, print, Region3, Vector3, Enum, task",
       "local function use() game, Instance, workspace, print, Region3, Vector3, Enum, task = env.game, env.Instance, env.workspace, env.print, env.Region3, env.Vector3, env.Enum, env.task end", "local files = {"]
for f in sorted(os.listdir(live)):
    place, name = f[:-4].rsplit(".", 1)
    place = place.replace("StarterPlayer.StarterPlayerScripts", "StarterPlayerScripts")
    if place in ("ReplicatedStorage", "ServerScriptService", "StarterPlayerScripts") and name.isalnum() and (name.startswith("Sea") or name in ("WaterSystem", "ElysiumTheme", "AdminServer", "BelowClient", "BelowAir", "WineWater")):
        out.append(f'["{place}.{name}"] = {build.quote(build.read(live, f))},')
out.append("}")
for n, file in (("update", "update_sea_playtest.lua"), ("undo", "undo_sea_playtest.lua")):
    out.append(f"local function {n}() use()\n" + build.read(here, "install", file) + "\nend")
out.append("real('./update_test')(files, update, undo, env)")
open(tmp + "/go.luau", "w").write("\n".join(out))
P
cp "$here/test/update_test.luau" "$tmp/"; "$1" "$tmp/go.luau"; rm -rf "$tmp"

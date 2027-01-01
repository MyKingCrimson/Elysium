#!/bin/sh
# sh test/install_test.sh <luau> <folder with exported scripts named Place.Name.lua>
set -e
here=$(cd "$(dirname "$0")/.." && pwd); tmp=$(mktemp -d)
python3 "$here/install/build.py" "$2" > /dev/null
python3 - "$here" "$2" "$tmp" <<'P'
import sys, os
here, live, tmp = sys.argv[1:]
sys.path.insert(0, here + "/install")
import build
keys = {}
for place, name, *_ in build.all_patches():
    parent = "StarterPlayer.StarterPlayerScripts" if place == "StarterPlayerScripts" else place
    keys[f"{place}.{name}"] = build.read(live, f"{parent}.{name}.lua")
out = ["local env: any = {}", "local real = require", "local game, Instance, Enum, Vector3, Region3, workspace, task: any, print",
       "local function use() game, Instance, Enum, Vector3, Region3, workspace, task, print = env.game, env.Instance, env.Enum, env.Vector3, env.Region3, env.workspace, env.task, env.print end",
       "local function require(m: any) return real('./run/Sea') end", "local files = {"]
out += [f"[{k!r}] = {build.quote(v)}," for k, v in keys.items()] + ["}"]
for n in ("install", "undo"):
    out.append(f"local function {n}() use()\n" + build.read(here, "install", n + "_sea.lua") + "\nend")
out.append("real('./install_test')(files, install, undo, env)")
open(tmp + "/go.luau", "w").write("\n".join(out))
os.mkdir(tmp + "/run")
import re
for f in os.listdir(here + "/src/shared"):
    s = build.read(here, "src/shared", f).replace("local here = script.Parent :: any\n", "")
    open(f"{tmp}/run/{f}u", "w").write(re.sub(r'require\(here:WaitForChild\("(\w+)"\)\)', r'require("./\1")', s))
P
cp "$here/test/install_test.luau" "$tmp/"; "$1" "$tmp/go.luau"; rm -rf "$tmp"

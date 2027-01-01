#!/bin/sh
# Offline test of the sea. $1 = the luau command (https://github.com/luau-lang/luau/releases)
set -e
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
for f in Sea SeaWater SeaWhirl SeaBeast SeaStrokes SeaChurn SeaFar SeaConfig SeaField SeaSurface SeaBedData SeaShoreData SeaLight SeaClear SeaMirror; do
	sed -E 's/^local here = script.Parent :: any$//; s/require\(here:WaitForChild\("([A-Za-z]+)"\)\)/require(".\/\1")/' "$here/src/shared/$f.lua" > "$tmp/$f.luau"
done
cp "$here/test/sea_test.luau" "$tmp/"
(cd "$tmp" && "$1" -O2 sea_test.luau)
rm -r "$tmp"

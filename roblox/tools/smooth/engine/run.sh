#!/bin/sh
# run.sh <work folder> <play.luau> [final scripts folder, place.rbxl, pattern of F2 entities]  The last two only when the scripts changed.
set -e
here=$(cd "$(dirname "$0")" && pwd); w=$1; play=$2; args=$5; mkdir -p "$w"
[ -n "$NOCOPY" ] || cp "$here"/datatypes.luau "$here"/engine.luau "$here"/*play*.luau "$here"/boot.luau "$here"/player.luau "$here"/models.luau "$w"/ 2>/dev/null || true
[ -n "$3" ] && python3 -I "$here"/make_tree.py "$4" "$3" "$w"/api.luau "$w"/tree.luau
cd "$w" && exec stdbuf -oL "${LUAU:-luau}" --codegen-lazy "$play" ${args:+-a "$args"}

set -e
cd /home/user/Elysium/roblox/tools/grass; python3 make_meadow_meshes.py /tmp/q/r3.json | grep "Poppy\|Mull\|Dock\|Brack\|Bramb\|Clump1\|Sward1"; /tmp/gp/v/bin/python export_meadow.py look | tail -1
cd /tmp/q; python3 mkshapes.py >/dev/null; node shapes.js; python3 shsheet.py

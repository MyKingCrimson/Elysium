"""Writes the small playtest fix for the ship cameras: only the four modules it touches, over ships that are already installed. Usage: build_camera_fix.py <out.lua>"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from patches import INSTALLED
NAMES = ("ShipCamera", "ShipView", "ShipStation", "ShipClient")
out = ["-- Ship cameras in the middle, sails before the captain see-through. Edit mode, after 7 or 7b. Harmless to run twice; to go back, run 7b again.",
       'local Ships = game:GetService("ReplicatedStorage"):FindFirstChild("Ships")', 'assert(Ships, "[ShipsCamera] ships are not installed: nothing changed")', "local NEW = {"]
for n in NAMES:
    src = INSTALLED(open(os.path.join(HERE, n + ".lua"), encoding="utf-8").read())
    assert "]====]" not in src
    out.append('{ "%s", [====[\n%s]====] },' % (n, src))
out += ["}", 'for _, n in NEW do assert(Ships:FindFirstChild(n[1]), "[ShipsCamera] missing " .. n[1] .. ": nothing changed") end',
        "for _, n in NEW do (Ships :: any)[n[1]].Source = n[2] end", 'print("[ShipsCamera] done: " .. #NEW .. " written")', ""]
open(sys.argv[1], "w", encoding="utf-8").write("\n".join(out))

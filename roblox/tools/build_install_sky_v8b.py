"""Builds the Studio installer for the lens flare fix after sky v8: no flare once the sun's middle is covered.

Usage: python3 roblox/tools/build_install_sky_v8b.py <base rev> <out.lua>
  <base rev>: the commit whose SkySystem is live in the place (5a118a1 = sky v8). Commit the new one first.

Command bar, edit mode. Patches SkySystem by hunks, all or nothing, safe to run twice; the old one goes to ServerStorage.SkyV8bBackup.
"""
import sys

from build_install_sky_v7 import SHARED, hunks, long_string, show
from build_install_sky_v8 import HEAD

TAIL = """
if #problems > 0 then
	print("SKYV8B nothing changed:") for _, p in ipairs(problems) do print("SKYV8B  ", p) end
	return
end
if #writes == 0 then print("SKYV8B already installed") return end
local backup = SS:FindFirstChild("SkyV8bBackup") or Instance.new("Folder")
backup.Name = "SkyV8bBackup"
backup.Parent = SS
for _, w in ipairs(writes) do
	if not backup:FindFirstChild(w[1].Name) then w[1]:Clone().Parent = backup end
	w[1].Source = w[2]
end
print("SKYV8B installed:", #writes, "changed script; backup in ServerStorage.SkyV8bBackup")
"""


def main(base, out_path):
    path = f"{SHARED}SkySystem.lua"
    pairs = ",\n".join(f"{{ {long_string(a)}, {long_string(b)} }}" for a, b in hunks(show(base, path), show("HEAD", path)))
    lua = HEAD.replace("Sky v8 installer (built by roblox/tools/build_install_sky_v8.py)", "Sky v8b installer (built by roblox/tools/build_install_sky_v8b.py)")
    lua += f'patch("SkySystem", {{\n{pairs}\n}})\n' + TAIL
    with open(out_path, "w") as f:
        f.write(lua)
    print(out_path, len(lua.encode()), "bytes")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])

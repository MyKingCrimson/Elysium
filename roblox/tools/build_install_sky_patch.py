"""Builds a small Studio installer that takes sky modules from one commit to another.

Usage: python3 roblox/tools/build_install_sky_patch.py <name> <from rev> <to rev> <out.lua> [Module ...]
  <name>: labels the messages and the backup folder, e.g. SkyV8b. <from rev>: the commit whose modules are live in the place.
  Modules default to SkySystem. Swap the two revs for a file that takes the change out again.
  A module that <from rev> does not have yet is created; the file that takes the change out again leaves it in place, unused.
  Lens flare fix: SkyV8b 5a118a1 87036bc; shade: SkyShade 87036bc HEAD, SkySystem and ElysiumTheme.
  Mist skies and new stars: SkyMist 44a0139 HEAD, StarSky SkyPainter ElysiumTheme SkySystem.

Command bar, edit mode. Patches by hunks, all or nothing, safe to run twice; the old modules go to ServerStorage.<name>Backup.
"""
import subprocess
import sys

from build_install_sky_v7 import SHARED, hunks, long_string, show
from build_install_sky_v8 import HEAD

TAIL = """
if #problems > 0 then
	print("NAME nothing changed:") for _, p in ipairs(problems) do print("NAME  ", p) end
	return
end
local made = 0
for name, source in pairs(fresh) do
	local module = RS:FindFirstChild(name)
	if module and module.Source == source then continue end
	module = module or Instance.new("ModuleScript")
	module.Name = name
	module.Source = source
	module.Parent = RS
	made += 1
end
if #writes == 0 and made == 0 then print("NAME already installed") return end
local backup = SS:FindFirstChild("NAMEBackup") or Instance.new("Folder")
backup.Name = "NAMEBackup"
backup.Parent = SS
for _, w in ipairs(writes) do
	if not backup:FindFirstChild(w[1].Name) then w[1]:Clone().Parent = backup end
	w[1].Source = w[2]
end
print("NAME installed:", made, "new and", #writes, "changed scripts; backup in ServerStorage.NAMEBackup")
"""


def exists(rev, path):
    return subprocess.run(["git", "cat-file", "-e", f"{rev}:{path}"], capture_output=True).returncode == 0


def main(name, old_rev, new_rev, out_path, *modules):
    lua = HEAD.replace("Sky v8 installer (built by roblox/tools/build_install_sky_v8.py)", f"{name} installer (built by roblox/tools/build_install_sky_patch.py)")
    # an inserted block still contains the text it was put next to: look for the finished block first
    first = "\tfor _, p in ipairs(pairsOf) do\n"
    assert lua.count(first) == 1
    lua = lua.replace(first, first + "\t\tif #p[2] > #p[1] and string.find(src, p[2], 1, true) then continue end\n")
    fresh = "local fresh = {\n"
    for module in modules or ("SkySystem",):
        path = f"{SHARED}{module}.lua"
        if not exists(new_rev, path):
            continue
        if not exists(old_rev, path):
            fresh += f"{module} = {long_string(show(new_rev, path))},\n"
            continue
        pairs = ",\n".join(f"{{ {long_string(a)}, {long_string(b)} }}" for a, b in hunks(show(old_rev, path), show(new_rev, path)))
        lua += f'patch("{module}", {{\n{pairs}\n}})\n'
    lua += fresh + "}" + TAIL.replace("NAME", name)
    with open(out_path, "w") as f:
        f.write(lua)
    print(out_path, len(lua.encode()), "bytes")


if __name__ == "__main__":
    main(*sys.argv[1:])

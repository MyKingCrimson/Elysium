"""Builds the Studio installer for sky v8: suns and moon cut to the pixel at towers, thinner rain, stricter flashes.

Usage: python3 roblox/tools/build_install_sky_v8.py <base rev> <out.lua>
Upload the five StormDusk faces, put their ids in sky_ids.json, run sky_theme_block.py and commit first.
  <base rev>: the commit whose sky scripts are live in the place (eee8868 = sky v7).

All or nothing, in the command bar in edit mode: SkySystem is replaced whole if the live one still equals
<base rev>; WeatherFX and ElysiumTheme (red low sun, storm dusk) are patched by hunks; SkyOutline is new. Copies go to ServerStorage.SkyV8Backup first.
"""
import sys

from build_install_sky_v7 import SHARED, byte_sum, hunks, long_string, show

HEAD = """-- Sky v8 installer (built by roblox/tools/build_install_sky_v8.py). Edit mode, command bar.
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local problems, writes = {}, {}
local function sum(text)
	local total = 0
	for i = 1, #text, 4096 do
		for _, b in ipairs({ string.byte(text, i, math.min(i + 4095, #text)) }) do total += b end
	end
	return total % 2147483647
end
local function whole(name, bytes, check, new)
	local s = RS:FindFirstChild(name)
	if not s then table.insert(problems, name .. " missing") return end
	if s.Source == new then return end
	if #s.Source ~= bytes or sum(s.Source) ~= check then
		table.insert(problems, name .. " is not the expected version (" .. #s.Source .. " bytes)")
		return
	end
	table.insert(writes, { s, new })
end
local function patch(name, pairsOf)
	local s = RS:FindFirstChild(name)
	if not s then table.insert(problems, name .. " missing") return end
	local src = s.Source
	for _, p in ipairs(pairsOf) do
		local at = string.find(src, p[1], 1, true)
		if not at or string.find(src, p[1], at + 1, true) then
			if string.find(src, p[2], 1, true) then continue end
			table.insert(problems, name .. ": a block is not found exactly once: " .. string.sub(p[1], 1, 60))
			return
		end
		src = string.sub(src, 1, at - 1) .. p[2] .. string.sub(src, at + #p[1])
	end
	if src ~= s.Source then table.insert(writes, { s, src }) end
end
"""
TAIL = """
if #problems > 0 then
	print("SKYV8 nothing changed:") for _, p in ipairs(problems) do print("SKYV8  ", p) end
	return
end
local backup = SS:FindFirstChild("SkyV8Backup") or Instance.new("Folder")
backup.Name = "SkyV8Backup"
backup.Parent = SS
for _, w in ipairs(writes) do
	if not backup:FindFirstChild(w[1].Name) then w[1]:Clone().Parent = backup end
end
local module = RS:FindFirstChild("SkyOutline") or Instance.new("ModuleScript")
module.Name = "SkyOutline"
module.Source = outline
module.Parent = RS
for _, w in ipairs(writes) do w[1].Source = w[2] end
print("SKYV8 installed: SkyOutline and", #writes, "changed scripts; backups in ServerStorage.SkyV8Backup")
"""


def main(base, out_path):
    def both(name):
        return show(base, f"{SHARED}{name}.lua"), show("HEAD", f"{SHARED}{name}.lua")

    old, new = both("SkySystem")
    lua = HEAD + f'whole("SkySystem", {len(old.encode())}, {byte_sum(old)}, {long_string(new)})\n'
    for name in ("WeatherFX", "ElysiumTheme"):
        pairs = ",\n".join(f"{{ {long_string(a)}, {long_string(b)} }}" for a, b in hunks(*both(name)))
        lua += f'patch("{name}", {{\n{pairs}\n}})\n'
    lua += "local outline = " + long_string(show("HEAD", f"{SHARED}SkyOutline.lua")) + TAIL
    with open(out_path, "w") as f:
        f.write(lua)
    print(out_path, len(lua.encode()), "bytes")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])

"""Builds install_wolf_snout.lua from src: the werewolf's snout (slot Muzzle) and what hides it.
Run: python3 roblox/install/build_install_snout.py"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]
race = (ROOT / "src/shared/RaceBodies.lua").read_text()
look = (ROOT / "src/shared/RaceLookData.lua").read_text()


def cut(text: str, start: str, end: str) -> str:
    a = text.index(start)
    return text[a:text.index(end, a) + len(end)]


HIDE = cut(race, "	HideWhenCovered = {", "\n")
UNDER = "m.on or CFG.HideWhenCovered[slot.slot])"
FIXED = cut(look, 'bloom = Color3', "},\n")
wolf = look[look.index("\n\t\tWerewolf = {"):]
SLOT = cut(wolf[wolf.index('slot = "Cuffs"'):], '\t\t\t\t{\n\t\t\t\t\tslot = "Muzzle"', "\n\t\t\t\t},\n")
CUFFS = cut(wolf, '\t\t\t\t\t\t\t\t{ name = "RacePart_Cuffs_Fur_Hair_R"', "\n\t\t\t\t},\n")
sizes = dict(re.findall(r'name = "(RacePart_Muzzle_Wolf_\w+)".*?size = \{ (.*?) \}', SLOT))
assert len(sizes) == 2
EDITS = [
    ("RaceLookData", FIXED.split(", fang")[0] + " },\n", FIXED),
    ("RaceLookData", CUFFS, CUFFS + SLOT),
    ("RaceBodies", "	HideWhenCovered = { Tusks = true, Ruff = true },\n", HIDE),
    ("RaceBodies", "m.on or (if CFG.HideWhenCovered[slot.slot] then slot.slot else nil))", UNDER),
]


def text(s: str) -> str:
    return "[==[\n" + s + "]==]"


out = """-- Elysium: the werewolf's snout
-- (built by install/build_install_snout.py). Edit mode in Elysium Remake.rbxl, after
-- importing wolf_snout.fbx (3D Importer, two meshes, no pictures). Moves the two meshes into ReplicatedStorage.RaceParts and
-- patches RaceLookData and RaceBodies. Checks everything first and changes nothing if something is missing or different.
-- A second run changes nothing. Every werewolf wears it; the creator offers it as a part that can be left off.
local RS = game:GetService("ReplicatedStorage")
local MESHES = { """ + ", ".join(f'{n} = Vector3.new({s})' for n, s in sizes.items()) + """ }
local EDITS = {
""" + "".join(f'\t{{ "{m}", {text(a)},\n{text(b)} }},\n' for m, a, b in EDITS) + """}
local function stop(why) error("[ElysiumSnout] stopped, nothing changed: " .. why, 0) end
local folder = RS:FindFirstChild("RaceParts") or stop("no RaceParts")
local found = {}
for name, size in pairs(MESHES) do
	local p = folder:FindFirstChild(name) or workspace:FindFirstChild(name, true)
	if not (p and p:IsA("MeshPart")) then stop("import wolf_snout.fbx first, missing " .. name) end
	if (p.Size.Unit - size.Unit).Magnitude > 0.03 then stop("wrong proportions (import axes?): " .. name) end
	found[name] = p
end
local source, changed = {}, 0
for i, e in ipairs(EDITS) do
	local m = RS:FindFirstChild(e[1]) or stop("no " .. e[1])
	local src = source[m] or string.gsub(m.Source, "\\r", "")
	if not string.find(src, e[3], 1, true) then
		local a, b = string.find(src, e[2], 1, true)
		if not (a and b) then stop(("place %d in %s looks different"):format(i, e[1])) end
		src = string.sub(src, 1, a - 1) .. e[3] .. string.sub(src, b + 1)
		changed += 1
	end
	source[m] = src
end
for _, p in pairs(found) do
	local top = p.Parent
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = folder
	if top ~= folder and top ~= workspace and #top:GetChildren() == 0 then top:Destroy() end
end
if changed > 0 then
	for m, src in pairs(source) do m.Source = src end
end
print(("[ElysiumSnout] installed, %d of %d places changed"):format(changed, #EDITS))
"""
(ROOT / "install/install_wolf_snout.lua").write_text(out)
print("wrote install_wolf_snout.lua,", len(out) // 1024, "KB")

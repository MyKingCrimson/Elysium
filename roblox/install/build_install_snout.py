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
RUFF_OLD = '{ name = "RacePart_Ruff_Mane_Hair", channel = "hair", size = { 2.1128, 1.1954, 1.5599 }, offset = { 0, -0.4023, 0.0554 } }'  # in the place since Dec 22
RUFF = cut(wolf, '{ name = "RacePart_Ruff_Mane_Hair"', "} }")
sizes = dict(re.findall(r'name = "(RacePart_\w+)".*?size = \{ (.*?) \}', SLOT + RUFF))
assert len(sizes) == 3
EDITS = [
    ("RaceLookData", FIXED.split(", fang")[0] + " },\n", FIXED),
    ("RaceLookData", CUFFS, CUFFS + SLOT),
    ("RaceLookData", RUFF_OLD, RUFF),
    ("RaceBodies", "	HideWhenCovered = { Tusks = true, Ruff = true },\n", HIDE),
    ("RaceBodies", "m.on or (if CFG.HideWhenCovered[slot.slot] then slot.slot else nil))", UNDER),
]


def text(s: str) -> str:
    return "[==[\n" + s + "]==]"


out = """-- Elysium: the werewolf's snout, and its ruff with pointed locks
-- (built by install/build_install_snout.py). Edit mode in Elysium Remake.rbxl, after
-- importing wolf_snout.fbx (3D Importer, three meshes, no pictures). Moves the meshes into ReplicatedStorage.RaceParts and
-- patches RaceLookData and RaceBodies. Checks everything first and changes nothing if something is missing or different.
-- A second run changes nothing. Every werewolf wears it; the creator offers it as a part that can be left off.
-- MARKS_ID: the uploaded Race2_Werewolf_Marks.png (fur strokes round the snout). 0 keeps the picture that is there.
local MARKS_ID = 0
local RS = game:GetService("ReplicatedStorage")
local MESHES = { """ + ", ".join(f'{n} = Vector3.new({s})' for n, s in sizes.items()) + """ }
local EDITS = {
""" + "".join(f'\t{{ "{m}", {text(a)},\n{text(b)} }},\n' for m, a, b in EDITS) + """}
local function stop(why) error("[ElysiumSnout] stopped, nothing changed: " .. why, 0) end
local folder = RS:FindFirstChild("RaceParts") or stop("no RaceParts")
local found = {}
local fang = workspace:FindFirstChild("RacePart_Muzzle_Wolf_Fang", true)
local import = fang and fang.Parent -- the new ruff has the name of the old one, so the import goes first
for name, size in pairs(MESHES) do
	local p = import and import:FindFirstChild(name) or folder:FindFirstChild(name)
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
for name, p in pairs(found) do
	local top, old = p.Parent, folder:FindFirstChild(name)
	if old and old ~= p then old:Destroy() end
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = folder
	if top ~= folder and top ~= workspace and #top:GetChildren() == 0 then top:Destroy() end
end
if MARKS_ID ~= 0 then
	local ids = RS:FindFirstChild("RaceAssetIds")
	if ids then ids.Source = string.gsub(ids.Source, '(%["Race2_Werewolf_Marks"%] = )%d+', "%1" .. string.format("%d", MARKS_ID)) end
end
if changed > 0 then
	for m, src in pairs(source) do m.Source = src end
end
print(("[ElysiumSnout] installed, %d of %d places changed"):format(changed, #EDITS))
"""
(ROOT / "install/install_wolf_snout.lua").write_text(out)
print("wrote install_wolf_snout.lua,", len(out) // 1024, "KB")

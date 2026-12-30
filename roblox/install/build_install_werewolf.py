"""Builds install_werewolf_human.lua from src: the werewolf as a broad, hairy human, its wolf parts kept for the beast form.
Run: python3 roblox/install/build_install_werewolf.py"""
import pathlib
import subprocess

ROOT = pathlib.Path(__file__).resolve().parents[1]
IN_PLACE = "aee7a420"  # the commit whose race scripts are in the main place


def block(text: str) -> str:
    a = text.index("\n\t\tWerewolf = {") + 1
    return text[a:text.index("\n\t\tHighElf = {", a) + 1]


def line(text: str, start: str) -> str:
    a = text.index(start)
    return text[a:text.index("\n", a) + 1]


def old(path: str) -> str:
    return subprocess.run(["git", "show", f"{IN_PLACE}:roblox/{path}"], cwd=ROOT, capture_output=True, text=True, check=True).stdout


LOOK, RACE = "src/shared/RaceLookData.lua", "src/shared/RaceBodies.lua"
look, race = (ROOT / LOOK).read_text(), (ROOT / RACE).read_text()
was = old(RACE)
ANCHOR = "	ClothColliderSlots = { Tail = true },\n"
SHAPE = "		local shape = slot.shapes[l.parts[i]]\n"
EDITS = [
    ("RaceLookData", block(old(LOOK)), block(look)),
    ("RaceBodies", ANCHOR, line(race, "	FormAttr =") + ANCHOR),
    ("RaceBodies", SHAPE, line(race, "		if slot.form and") + SHAPE),
    ("RaceBodies", line(was, "		if shown(f, l) and imageId"), line(race, '		if f.layer ~= "Marks"')),
    ("RaceBodies", line(was, "		if shown(f, l) then faceDecal("), line(race, "		if shown(f, l) and imageId(imageName(r, l, f)) ~= 0 then faceDecal(")),
]


def text(s: str) -> str:
    return "[==[\n" + s + "]==]"


out = """-- Elysium: the werewolf as a broad, hairy human (built by install/build_install_werewolf.py).
-- Run in Edit mode in Elysium Remake.rbxl. No imports. One picture: upload Race2_Werewolf_Hair.png (sideburns) and put its id
-- in HAIR_ID; with 0 the werewolf simply has no sideburns, and the script can run again later with the id.
-- Ears, tail, ruff and forearm fur stay in the data and in ReplicatedStorage.RaceParts: they show on a character with the
-- attribute ElysiumForm = "Beast". Saved characters keep all their choices. Patches RaceLookData and RaceBodies, checks
-- everything first and changes nothing if a place looks different. A second run changes nothing.
local HAIR_ID = 0
local RS = game:GetService("ReplicatedStorage")
local EDITS = {
""" + "".join(f'\t{{ "{m}", {text(a)},\n{text(b)} }},\n' for m, a, b in EDITS) + """}
local function stop(why) error("[ElysiumWerewolf] stopped, nothing changed: " .. why, 0) end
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
if HAIR_ID ~= 0 then
	local ids = RS:FindFirstChild("RaceAssetIds") or stop("no RaceAssetIds")
	local src = string.gsub(string.gsub(ids.Source, "\\r", ""), '\\n[ \\t]*%["Race2_Werewolf_Hair"%] = %d+,', "")
	local a, b = string.find(src, '\\n[ \\t]*%["Face2_Steady_Face"%] = %d+,')
	if not a then stop("RaceAssetIds looks different") end
	ids.Source = string.sub(src, 1, b) .. string.format('\\n\\t\\t["Race2_Werewolf_Hair"] = %d,', HAIR_ID) .. string.sub(src, b + 1)
end
if changed > 0 then
	for m, src in pairs(source) do m.Source = src end
end
print(("[ElysiumWerewolf] installed, %d of %d places changed"):format(changed, #EDITS))
"""
(ROOT / "install/install_werewolf_human.lua").write_text(out)
print("wrote install_werewolf_human.lua,", len(out) // 1024, "KB")

"""Builds install_antler_brace.lua from src: the antler's second pose, without the lower end of its temple brace.
Run: python3 roblox/install/build_install_antler.py"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]
race = (ROOT / "src/shared/RaceBodies.lua").read_text()
look = (ROOT / "src/shared/RaceLookData.lua").read_text()


def cut(text: str, start: str, end: str) -> str:
    a = text.index(start)
    return text[a:text.index(end, a) + len(end)]


SKIP = cut(race, "				if hung.name == shape.meshes[i].name", "\n")
POSE = "				OTHER_POSE[shape.meshes[i].name] ="
BACKUP = cut(race, "			if hung and not t then", "\n			end\n")
LOOP_NEW = cut(race, "		for j, m in ipairs(shape and", "template(m.name)\n")
COVERED = cut(look[look.index('shape = "Graft_Antler"'):], "							covered = {\n", "\n							},\n")
GOLD = cut(look, '								{ name = "RacePart_Graft_Antler_Gold"', "\n							},\n")
sizes = {n: s for n, s in re.findall(r'name = "(RacePart_Graft_AntlerBare_\w+)".*?size = \{ (.*?) \}', COVERED)}
assert len(sizes) == 2
EDITS = [
    ("RaceLookData", GOLD, GOLD + COVERED),
    ("RaceBodies", '"OpenCap", "OpenCrown" },', '"OpenCap", "OpenCrown", "Graft" },'),
    ("RaceBodies", POSE, SKIP + POSE),
    ("RaceBodies", LOOP_NEW.replace("for j, m", "for _, m"), LOOP_NEW + BACKUP),
]


def text(s: str) -> str:
    return "[==[\n" + s + "]==]"


out = """-- Elysium: the Aesir's antler without the lower end of its temple brace, for under a brow band or brim
-- (built by install/build_install_antler.py). Edit mode in Elysium Remake.rbxl, AFTER install_races_opencap.lua and after
-- importing antler_bare.fbx (3D Importer, two meshes, no pictures). Moves the two meshes into ReplicatedStorage.RaceParts and
-- patches RaceLookData and RaceBodies. Checks everything first and changes nothing if something is missing or different.
-- A second run changes nothing. Shows nothing until ArmorVisuals passes Graft = true to setCovered.
local RS = game:GetService("ReplicatedStorage")
local MESHES = { """ + ", ".join(f'{n} = Vector3.new({s})' for n, s in sizes.items()) + """ }
local EDITS = {
""" + "".join(f'\t{{ "{m}", {text(a)},\n{text(b)} }},\n' for m, a, b in EDITS) + """}
local function stop(why) error("[ElysiumAntler] stopped, nothing changed: " .. why, 0) end
local folder = RS:FindFirstChild("RaceParts") or stop("no RaceParts")
local found = {}
for name, size in pairs(MESHES) do
	local p = folder:FindFirstChild(name) or workspace:FindFirstChild(name, true)
	if not (p and p:IsA("MeshPart")) then stop("import antler_bare.fbx first, missing " .. name) end
	if (p.Size.Unit - size.Unit).Magnitude > 0.03 then stop("wrong proportions (import axes?): " .. name) end
	found[name] = p
end
local source, changed = {}, 0
for i, e in ipairs(EDITS) do
	local m = RS:FindFirstChild(e[1]) or stop("no " .. e[1])
	local src = source[m] or string.gsub(m.Source, "\\r", "")
	if not string.find(src, e[3], 1, true) then
		local a, b = string.find(src, e[2], 1, true)
		if not (a and b) then stop(("place %d in %s looks different (install_races_opencap.lua first?)"):format(i, e[1])) end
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
print(("[ElysiumAntler] installed, %d of %d places changed"):format(changed, #EDITS))
"""
(ROOT / "install/install_antler_brace.lua").write_text(out)
print("wrote install_antler_brace.lua,", len(out) // 1024, "KB")

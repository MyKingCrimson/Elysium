"""Builds install_face_guard.lua from src: FaceGuard, its client script and the five places in RaceBodies.
Run: python3 roblox/install/build_install_face_guard.py"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]
race = (ROOT / "src/shared/RaceBodies.lua").read_text()


def block(start: str, end: str) -> str:
    """the text of RaceBodies from start up to (not including) end"""
    a = race.index(start)
    return race[a:race.index(end, a)]


CONFIG = block("	-- [ElysiumFaceGuard] FaceGuard (client)", "	FaceTag = ")
TAG = block("	FaceTag = ", "	LitEye = 235")  # shared with FaceBake
TAG_CALL = re.search(r"\t\tCollectionService:AddTag\(surface, CFG.FaceTag.*\n", race).group(0)
FUNCTION = block("-- [ElysiumFaceGuard] writes the stand-in", "-- The old face: two eye parts")
CALL = re.search(r"\t\tstandInFace\(surface.*\n", race).group(0)
EYES = "		eyeTargets(char, surface, r, l)\n"
EDITS = [  # the shared tag first, then the guard's lines before it, so that a second run finds every text whole
    ("	LitEye = 235 / 255,", TAG + "	LitEye = 235 / 255,"),
    (TAG, CONFIG + TAG),
    ("-- The old face: two eye parts", FUNCTION + "-- The old face: two eye parts"),
    (EYES, TAG_CALL + EYES),
    (TAG_CALL, CALL + TAG_CALL),
]


def text(s: str) -> str:
    return "[==[\n" + s + "]==]"


out = """-- Elysium: whole faces while a picture does not load (built by install/build_install_face_guard.py).
-- Run once in Edit mode in Elysium Remake.rbxl. No uploads, no imports. Writes ReplicatedStorage.FaceGuard and
-- StarterPlayerScripts.FaceGuardClient and patches five places in RaceBodies; any order with the other installers.
-- It checks everything first and changes nothing if a place looks different. A second run changes nothing.
local RS = game:GetService("ReplicatedStorage")
local race = RS:FindFirstChild("RaceBodies")
if not race then error("[ElysiumFaceGuard] stopped, nothing changed: RaceBodies is not in this place", 0) end
local EDITS = {
""" + "".join(f"\t{{ {text(a)},\n{text(b)} }},\n" for a, b in EDITS) + """}
local src, changed = string.gsub(race.Source, "\\r", ""), 0
for i, e in ipairs(EDITS) do
	if not string.find(src, e[2], 1, true) then
		local a, b = string.find(src, e[1], 1, true)
		if not (a and b) then error(("[ElysiumFaceGuard] stopped, nothing changed: place %d in RaceBodies looks different"):format(i), 0) end
		src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)
		changed += 1
	end
end
local function write(class, name, parent, source)
	local s = parent:FindFirstChild(name) or Instance.new(class)
	s.Name = name
	if s.Source ~= source then s.Source = source end
	s.Parent = parent
end
if changed > 0 then race.Source = src end
write("ModuleScript", "FaceGuard", RS, """ + text((ROOT / "src/shared/FaceGuard.lua").read_text()) + """)
write("LocalScript", "FaceGuardClient", game:GetService("StarterPlayer").StarterPlayerScripts, """ + text((ROOT / "src/client/FaceGuardClient.client.lua").read_text()) + """)
print(("[ElysiumFaceGuard] installed, %d of %d places changed in RaceBodies"):format(changed, #EDITS))
"""
(ROOT / "install/install_face_guard.lua").write_text(out)
print("wrote install_face_guard.lua,", len(out) // 1024, "KB")

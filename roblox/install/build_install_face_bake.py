"""Builds install_face_bake.lua from src: FaceBake, its client script and the two places in RaceBodies that tag a drawn head.
Run: python3 roblox/install/build_install_face_bake.py"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]
race = (ROOT / "src/shared/RaceBodies.lua").read_text()
TAG = re.search(r"\tFaceTag = .*\n", race).group(0)
CALL = re.search(r"\t\tCollectionService:AddTag\(surface, CFG.FaceTag.*\n", race).group(0)
EYES = "		eyeTargets(char, surface, r, l)\n"
EDITS = [("	LitEye = 235 / 255,", TAG + "	LitEye = 235 / 255,"), (EYES, CALL + EYES)]


def text(s: str) -> str:
    return "[==[\n" + s + "]==]"


out = """-- Elysium: every face drawn as one picture instead of four to six (built by install/build_install_face_bake.py).
-- Run once in Edit mode in Elysium Remake.rbxl. No uploads, no imports. Writes ReplicatedStorage.FaceBake and
-- StarterPlayerScripts.FaceBakeClient and patches two places in RaceBodies; any order with the other installers.
-- It checks everything first and changes nothing if a place looks different. A second run changes nothing.
-- Needs Game Settings > Security > "Allow Mesh / Image APIs"; without it every face simply stays as it is now.
-- Undo: delete StarterPlayerScripts.FaceBakeClient.
local RS = game:GetService("ReplicatedStorage")
local race = RS:FindFirstChild("RaceBodies")
if not race then error("[ElysiumFaceBake] stopped, nothing changed: RaceBodies is not in this place", 0) end
local EDITS = {
""" + "".join(f"\t{{ {text(a)},\n{text(b)} }},\n" for a, b in EDITS) + """}
local src, changed = string.gsub(race.Source, "\\r", ""), 0
for i, e in ipairs(EDITS) do
	if not string.find(src, e[2], 1, true) then
		local a, b = string.find(src, e[1], 1, true)
		if not (a and b) then error(("[ElysiumFaceBake] stopped, nothing changed: place %d in RaceBodies looks different"):format(i), 0) end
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
write("ModuleScript", "FaceBake", RS, """ + text((ROOT / "src/shared/FaceBake.lua").read_text()) + """)
write("LocalScript", "FaceBakeClient", game:GetService("StarterPlayer").StarterPlayerScripts, """ + text((ROOT / "src/client/FaceBakeClient.client.lua").read_text()) + """)
print(("[ElysiumFaceBake] installed, %d of %d places changed in RaceBodies"):format(changed, #EDITS))
"""
(ROOT / "install/install_face_bake.lua").write_text(out)
print("wrote install_face_bake.lua,", len(out) // 1024, "KB")

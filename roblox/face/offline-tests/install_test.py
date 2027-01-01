"""Runs install_face.lua over the scripts as they were before it and checks the result is the repo's own files, also on a second run.

Usage: python3 roblox/face/offline-tests/install_test.py <luau>
"""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from build_install_face import FILES, PATCHES, long_string  # noqa: E402


def before(where: str) -> tuple[str, str]:
    now = (ROOT / "src" / FILES[where]).read_text()
    old = now
    for w, anchor, mode, text in PATCHES:
        if w == where:
            new = {"after": anchor + text, "before": text + anchor, "replace": text}[mode]
            assert old.count(new) == 1, (where, new[:80])
            old = old.replace(new, anchor)
    assert "[ElysiumFace]" not in old, where
    return old, now


code = (ROOT / "creator/offline-tests/roblox_stub.luau").read_text() + "\nlocal say = print\nlocal scripts, want = {}, {}\n"
code += "local sps = Instance.new('Folder', game:GetService('StarterPlayer')) sps.Name = 'StarterPlayerScripts'\n"
for i, where in enumerate(FILES):
    old, now = before(where)
    parent = "sps" if where.startswith("StarterPlayer.") else f"game:GetService('{where.split('.')[0]}')"
    code += f"scripts[{i + 1}] = Instance.new('ModuleScript', {parent}) scripts[{i + 1}].Name = '{where.split('.')[-1]}'\n"
    code += f"scripts[{i + 1}].Source = {long_string(old)}\nwant[{i + 1}] = {long_string(now)}\n"
code += f"""
local shapes = (function()\n{(ROOT / 'face/FaceItemShapes.lua').read_text()}\nend)()
local rs = game:GetService('ReplicatedStorage')
local data = Instance.new('ModuleScript', rs)
data.Name = 'FaceItemShapes'
rawset(rs, 'FaceItemShapes', data)
function require() return shapes end
for _, name in ipairs({{ 'Beard_Boxed_Hair', 'Wear_RoadCoin_Metal' }}) do Instance.new('MeshPart', workspace).Name = name end
print = function() end
local function install()\n{(ROOT / 'install/install_face.lua').read_text()}\nend
for run = 1, 2 do
	install()
	local report = game:GetService('ServerStorage'):FindFirstChild('FaceInstallReport').Value
	for i, s in ipairs(scripts) do assert(s.Source == want[i], s.Name .. ' differs after run ' .. run .. ': ' .. report:sub(-1500)) end
	assert(not report:find('ANCHOR') and report:find('FaceItemMeshes holds 2 meshes, 80 missing'), report)
end
"""
with tempfile.NamedTemporaryFile("w", suffix=".luau") as f:
    f.write(code)
    f.flush()
    done = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True)
sys.exit(done.stdout[-1500:] + done.stderr[-1500:] if done.returncode or done.stdout.strip() else print("installer test passed"))

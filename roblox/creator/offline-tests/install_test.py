"""Runs install_creator.lua over an older MenuClient and checks the result is the repo's own file, also on a second run.

Usage: python3 roblox/creator/offline-tests/install_test.py <luau>
"""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "creator"))
from build_install_creator import long_string  # noqa: E402

REV = "388cd08"  # the last commit before the creator


def old(path: str) -> str:
    return subprocess.run(["git", "show", f"{REV}:roblox/{path}"], cwd=ROOT, capture_output=True, text=True, check=True).stdout


names = ["RaceBodies", "HairData", "HairVisuals", "FaceItems", "FaceItemVisuals", "ArmorVisuals", "EquipmentData", "ElysiumUI", "QualityService"]
stub = "MODS = {}\n" + (ROOT / "creator/offline-tests/roblox_stub.luau").read_text()
run = f"local INSTALL = loadstring and nil\nlocal function install()\n{(ROOT / 'install/install_creator.lua').read_text()}\nend\n"
code = stub + "\nlocal RS = game:GetService('ReplicatedStorage')\n" + "".join(f"Instance.new('ModuleScript', RS).Name = '{n}'\n" for n in names) + f"""
local sps = Instance.new('Folder', nil) sps.Name = 'StarterPlayerScripts'
rawset(game:GetService('StarterPlayer'), 'StarterPlayerScripts', sps)
local menu = Instance.new('LocalScript', sps) menu.Name = 'MenuClient' menu.Source = {long_string(old('src/client/MenuClient.client.lua'))}
local pv = Instance.new('ModuleScript', RS) pv.Name = 'CharacterPreview' rawset(RS, 'CharacterPreview', pv) pv.Source = ''
local rd = Instance.new('ModuleScript', RS) rd.Name = 'RaceData' rawset(RS, 'RaceData', rd) rd.Source = {long_string(old('src/shared/RaceData.lua'))}
print = function() end
{run}
install()
local WANT = {long_string((ROOT / 'src/client/MenuClient.client.lua').read_text())}
local report = game:GetService('ServerStorage'):FindFirstChild('CreatorInstallReport')
assert(menu.Source == WANT, 'MenuClient differs: ' .. report.Value)
assert(rd.Source == {long_string((ROOT / 'src/shared/RaceData.lua').read_text())}, 'RaceData differs')
assert(pv.Source ~= '' and RS:FindFirstChild('CharacterCreator').Source ~= '')
install()
assert(menu.Source == WANT, 'a second run changed MenuClient')
menu.Source = 'something else'
install()
assert(menu.Source == 'something else' and report.Value:find('STOPPED'), 'an unknown MenuClient is left alone')
"""
with tempfile.NamedTemporaryFile("w", suffix=".luau") as f:
    f.write(code)
    f.flush()
    done = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True)
sys.exit(done.stdout[-1500:] + done.stderr[-1500:] if done.returncode or done.stdout.strip() else print("installer test passed"))

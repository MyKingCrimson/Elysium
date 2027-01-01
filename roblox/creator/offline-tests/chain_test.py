"""Runs install_hair.lua, install_face.lua and install_creator.lua one after the other over the scripts of another branch
(the ones live in the place), twice, and stops on any anchor that is not found. No mesh is imported here.

Usage: python3 roblox/creator/offline-tests/chain_test.py <luau> <git revision> [folder for the patched scripts]
"""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "creator")]
from build_install_creator import long_string  # noqa: E402
from build_install_face import FILES as FACE_FILES  # noqa: E402
from build_install_hair import FILES as HAIR_FILES  # noqa: E402

LUAU, REV = sys.argv[1:3]
OUT = pathlib.Path(sys.argv[3]) if len(sys.argv) > 3 else None
FILES = HAIR_FILES | FACE_FILES | {f"ReplicatedStorage.{n}": f"shared/{n}.lua" for n in ("RaceData", "CharacterPreview")}
MARK = "\n@@@ "

code = (ROOT / "creator/offline-tests/roblox_stub.luau").read_text() + "\nlocal say, scripts = print, {}\nlocal RS = game:GetService('ReplicatedStorage')\n"
code += "local sps = Instance.new('Folder', game:GetService('StarterPlayer')) sps.Name = 'StarterPlayerScripts'\nrawset(game:GetService('StarterPlayer'), 'StarterPlayerScripts', sps)\n"
for where, rel in FILES.items():
    now = subprocess.run(["git", "show", f"{REV}:roblox/src/{rel}"], cwd=ROOT, capture_output=True, text=True, check=True).stdout
    name = where.split(".")[-1]
    home = where.split(".")[0]
    code += f"do local home = game:GetService('{home}') local s = Instance.new('ModuleScript', {'sps' if home == 'StarterPlayer' else 'home'}) s.Name = '{name}' s.Source = {long_string(now)} table.insert(scripts, {{ '{rel}', s }})"
    code += " end\n" if home == "StarterPlayer" else f" rawset(home, '{name}', s) end\n"
code += "for _, n in { 'EquipmentData', 'ElysiumUI', 'QualityService' } do Instance.new('ModuleScript', RS).Name = n end\nlocal SHAPES = {}\n"
for name, rel in (("HairShapes", "hair"), ("FaceItemShapes", "face")):
    code += f"SHAPES.{name} = (function()\n{(ROOT / rel / f'{name}.lua').read_text()}\nend)()\ndo local m = Instance.new('ModuleScript', RS) m.Name = '{name}' rawset(RS, '{name}', m) end\n"
code += "local wanted\nfunction require() return SHAPES[wanted] end\nprint = function() end\n"
for step, shapes in (("hair", "HairShapes"), ("face", "FaceItemShapes"), ("creator", "")):
    code += f"local function {step}()\nwanted = '{shapes}'\n{(ROOT / f'install/install_{step}.lua').read_text()}\nend\n"
code += """
local first = {}
for run = 1, 2 do
	hair() face() creator()
	for _, r in { 'HairInstallReport', 'FaceInstallReport', 'CreatorInstallReport' } do
		for line in (game:GetService('ServerStorage'):FindFirstChild(r).Value):gmatch('[^\\n]+') do
			-- a later hair run finds the old picker gone: the creator took its place
			local replaced = run == 2 and line:find('ANCHOR NOT FOUND in StarterPlayer.StarterPlayerScripts.MenuClient', 1, true)
			if not replaced and not line:find('^MISSING MESH') and (run == 1 or line:find('ANCHOR') or line:find('STOPPED')) then say(r .. ': ' .. line) end
		end
	end
	for i, s in ipairs(scripts) do
		if run == 1 then first[i] = s[2].Source elseif first[i] ~= s[2].Source then say('SECOND RUN CHANGED ' .. s[1]) end
	end
end
"""
code += f"for _, s in ipairs(scripts) do say({long_string(MARK)} .. s[1] .. '\\n' .. s[2].Source) end\n"
with tempfile.NamedTemporaryFile("w", suffix=".luau") as f:
    f.write(code)
    f.flush()
    done = subprocess.run([LUAU, f.name], capture_output=True, text=True)
report, *patched = done.stdout.split(MARK)
print(report.strip(), done.stderr[-1500:])
if OUT:
    for text in patched:
        rel, source = text.split("\n", 1)
        (OUT / rel).parent.mkdir(parents=True, exist_ok=True)
        (OUT / rel).write_text(source)
bad = done.returncode or len(patched) != len(FILES) or any(w in report for w in ("ANCHOR", "STOPPED", "SECOND RUN", "skipped"))
sys.exit("chain test FAILED" if bad else print("chain test passed"))

"""Checks tools/life/life_switch.lua: off and on again gives the same text, in the repo's files and in the built installer,
and people without daily life still pose without an error.

Usage: python3 roblox/lore/offline-tests/switch_test.py <path to luau>
"""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
switch = (ROOT / "tools" / "life" / "life_switch.lua").read_text()
names = ("LifeData", "LifeActs", "LoreUiConfig")
installer = (ROOT / "install" / "install_lore.lua").read_text()
quote = lambda t: "[====[\n" + t + "]====]"
fake = "local S = {" + ", ".join(f"{n} = {{ Name = '{n}', Source = {quote((ROOT / 'lore' / 'shared' / (n + '.lua')).read_text())} }}" for n in names) + """}
local lore = { FindFirstChild = function(_, n) return S[n] end }
local game = { GetService = function() return { WaitForChild = function() return lore end } end }
local first = {} for n, s in pairs(S) do first[n] = s.Source end
"""
body = lambda on: "do\n" + switch.replace("local ON = false", f"local ON = {on}") + "\nend\n"
test = fake + body("false") + "for n, s in pairs(S) do assert(s.Source ~= first[n], n) end\n" + body("false") + body("true") + """
for n, s in pairs(S) do assert(s.Source == first[n], n .. " differs") end
print("SWITCH OK")"""
for line in switch.split("local EDITS = {")[1].split("\n}")[0].splitlines()[1:]:
    awake = line.split('"')[3]
    assert awake in installer, "not in install_lore.lua: " + awake
with tempfile.TemporaryDirectory() as tmp:
    path = pathlib.Path(tmp) / "switch.luau"
    path.write_text(test)
    sys.exit(subprocess.run([sys.argv[1], str(path)]).returncode)

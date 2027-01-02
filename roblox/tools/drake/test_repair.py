"""python3 test_repair.py LUAU   Runs install/repair_drake_pictures.lua on stand-ins: looks only without numbers, changes nine meshes with them, twice is once, undo brings the old ones back."""
import pathlib, re, subprocess, sys, tempfile
SRC = (pathlib.Path(__file__).resolve().parents[2] / "install/repair_drake_pictures.lua").read_text(); n = iter(range(11, 17))
FULL = re.sub(r"(Color|Roughness) = 0", lambda m: f"{m[1]} = {next(n)}", SRC); UNDO = SRC.replace("UNDO = false", "UNDO = true"); q = lambda t: "[==[\n" + t + "]==]"
TEST = r'''
local looks, kids = {}, {}
for _, g in { "Body", "Wings", "Ends" } do for _, d in { "", "Mid", "Far" } do
	local a = {} local l = { ColorMap = "old" .. g, RoughnessMap = "oldr" .. g, AlphaMode = { Name = "x" }, GetAttribute = function(_, k) return a[k] end, SetAttribute = function(_, k, v) a[k] = v end }
	looks[g .. d] = l kids[g .. d] = { TextureID = "", FindFirstChildOfClass = function() return l end }
end end
local function box(t) return { FindFirstChild = function(_, n) return t[n] end } end
game = { GetService = function() return box({ Creatures = box({ Drake = box(kids) }) }) end }
local function run(s) assert(loadstring(s))() end
local function now(g, c, r) for _, d in { "", "Mid", "Far" } do local l = looks[g .. d] assert(l.ColorMap == c and l.RoughnessMap == r, g .. d) end end
run(LOOK) now("Body", "oldBody", "oldrBody")
for _ = 1, 2 do run(FULL) now("Body", "rbxassetid://11", "rbxassetid://12") now("Wings", "rbxassetid://13", "rbxassetid://14") now("Ends", "rbxassetid://15", "rbxassetid://16") end
for _ = 1, 2 do run(UNDO) for _, g in { "Body", "Wings", "Ends" } do now(g, "old" .. g, "oldr" .. g) end end
print("the pictures' repair: all pass")
'''
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "t.luau"; f.write_text(f"local LOOK, FULL, UNDO = {q(SRC)}, {q(FULL)}, {q(UNDO)}\n{TEST}"); sys.exit(subprocess.run([sys.argv[1], str(f)]).returncode)

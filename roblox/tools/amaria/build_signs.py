"""python3 build_signs.py PACK [LUAU]   Writes install/install_amaria_signs.lua: the five signs of a wish inside a house, one mesh each (project files, amaria-corruption/house-signs).
PACK: the folder with Back.json ... (size, centre). Studs from the spot on the floor; -Z is toward whoever comes in. With LUAU: runs the installer on stand-in instances."""
import json, pathlib, subprocess, sys, tempfile
ROOT = pathlib.Path(__file__).resolve().parents[2]
WARM, LOW = (255, 190, 120), (255, 168, 96)
chair = lambda x, z: ((x, .8, z), (1.5, 1.6, 1.5))
# solid: what one bumps into; lights: where, how far, how bright, colour; panel: the morning behind the shutter; pillow: where "to rest" may lay a head
SIGNS = {
    "Back": dict(solid=[((0, 1.3, 0), (4.4, 2.6, 2.9)), chair(3.55, -.35), chair(-2.95, .1)], lights=[((0, 3.5, .15), 13, .8, LOW)]),
    "Held": dict(solid=[], lights=[((0, 4.4, -.2), 17, 1, WARM)], panel=((0, 4.62, 1.95), (3.5, 4.2, .04), (255, 214, 158))),
    "Seen": dict(solid=[((0, 1., 1.2), (1.4, 2., 1.4))], lights=[((0, 3., .5), 14, .8, LOW)]),
    "Known": dict(solid=[((1.3, 2.1, .1), (3.9, 4.2, 3.2)), ((-2.6, .5, .7), (2.3, 1., 1.4))], lights=[]),
    "Rest": dict(solid=[((0, .85, 0), (3.9, 1.7, 7.4)), ((-3.1, .85, 2.6), (1.4, 1.7, 1.4))], lights=[], pillow=((0, 2., 2.6), (2.6, .4, 1.35))),
}
import math
for q, r in ((-74, 3.), (-40, 3.5), (33, 2.75), (70, 3.05), (-4, 5.2), (-25, 5.6), (17, 5.3)): # the seats before the mirror
    b = math.radians(q - 90); SIGNS["Seen"]["solid"].append(chair(round(-r * math.cos(b), 2), round(r * math.sin(b) + 1.2, 2)))
v = lambda p: "Vector3.new(%s)" % ", ".join(f"{x:g}" for x in p)
c = lambda p: "Color3.fromRGB(%d, %d, %d)" % p
def main():
    rows = []
    for name, s in SIGNS.items():
        j = json.loads((pathlib.Path(sys.argv[1]) / f"{name}.json").read_text())
        row = [f"size = {v(j['size'])}", f"centre = {v(j['centre'])}", "solid = { " + ", ".join(f"{{ {v(a)}, {v(b)} }}" for a, b in s["solid"]) + " }", "lights = { " + ", ".join(f"{{ {v(a)}, {far}, {bright:g}, {c(col)} }}" for a, far, bright, col in s["lights"]) + " }"]
        for k in ("flames", "smoke"): # where the candles of the model burn, and the one that has gone out
            if j.get(k): row.append(k + " = { " + ", ".join(v(p) for p in j[k]) + " }")
        if "panel" in s: row.append("panel = { %s, %s, %s }" % (v(s["panel"][0]), v(s["panel"][1]), c(s["panel"][2])))
        if "pillow" in s: row.append("pillow = { %s, %s }" % (v(s["pillow"][0]), v(s["pillow"][1])))
        rows.append(f"	{name} = {{ {', '.join(row)} }},")
    text = (ROOT / "amaria-life/signs_template.lua").read_text().replace("--ROWS--", "\n".join(rows))
    out = ROOT / "install/install_amaria_signs.lua"; out.write_text(text); print("wrote", out, len(text))
    if len(sys.argv) < 3: return
    test = (ROOT / "tools/amaria/test_body.py").read_text().split("TEST = r'''", 1)[1].split("local function import(", 1)[0].replace("AlphaMode = {", "CollisionFidelity2 = {}, MeshType = { Sphere = \"Sphere\" }, AlphaMode = {")
    test += '''
CFrame = CFrame
local made = { new = function(...) return { ... } end }
NumberSequence, ColorSequence, NumberRange, NumberSequenceKeypoint = made, made, made, made
local tags = {} game:GetService("CollectionService").AddTag = nil
M.AddTag = function(_, o, t) tags[o] = t end
M.GetPivot = function(o) return o.PrimaryPart.CFrame end
local function bring(name, size, centre, picture) local mesh = new("MeshPart", name .. ".001", new("Model", name, workspace)) mesh.Size, mesh.TextureID = size, if picture then "rbxassetid://1" else "" local b = new("Bone", "Root", mesh) b.CFrame = CFrame.new(centre):Inverse() end
local function run() assert(loadstring(INSTALL))() return services.ServerStorage:FindFirstChild("AmariaSignReport").Value end
assert(string.find(run(), "NOT THERE YET"))
for name, d in DATA do bring("Amaria_Sign_" .. name, d.size, d.centre, name ~= "Rest") end
local said = run() assert(string.find(said, "Rest: NOT FILED: it brought no picture") and string.find(said, "Back: filed"), said)
workspace:GetChildren()[1].Parent = nil bring("Amaria_Sign_Rest", DATA.Rest.size, DATA.Rest.centre, true) said = run() assert(string.find(said, "Rest: filed") and string.find(said, "Back: nothing imported, the filed one stays"), said)
local kept = services.ServerStorage:FindFirstChild("AmariaSigns") assert(#kept:GetChildren() == 5 and #workspace:GetChildren() == 0)
for _, set in kept:GetChildren() do
	assert(set.PrimaryPart.Name == "Spot" and set.PrimaryPart.CFrame.Position.Magnitude < 1e-6)
	local mesh = set:FindFirstChild("Things") assert((mesh.CFrame.Position - DATA[set.Name].centre).Magnitude < 1e-3, set.Name)
	for _, p in set:GetDescendants() do if p.ClassName == "Part" or p.ClassName == "MeshPart" then assert(p.Anchored and not p.CanTouch, p.Name) end end
end
local burning = 0 for _, set in kept:GetChildren() do for _, p in set:GetChildren() do if p.Name == "Flame" then burning += 1 assert(p:FindFirstChildOfClass("SpecialMesh")) elseif p.Name == "Smoke" then assert(set.Name == "Rest" and p:FindFirstChildOfClass("ParticleEmitter")) end end end assert(burning == 3)
local n = 0 for o, t in tags do n += 1 assert(t == "AmariaPillow" and o.Name == "Pillow") end assert(n >= 1) print("the signs' installer: all pass, 5 signs")
'''
    data = "local DATA = {\n" + "\n".join(rows) + "\n}\n"
    q = lambda t: "[======[\n" + t + "]======]"
    with tempfile.TemporaryDirectory() as d:
        f = pathlib.Path(d) / "t.luau"; f.write_text((ROOT / "tools/animlab/shim.luau").read_text() + "\nlocal INSTALL = " + q(text) + test.replace("CFrame = CFrame\n", "Color3.fromRGB = Color3.fromRGB\n" + data))
        sys.exit(subprocess.run([sys.argv[2], str(f)]).returncode)
main()

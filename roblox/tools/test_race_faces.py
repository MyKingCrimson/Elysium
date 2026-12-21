"""Checks the race face code outside Studio: runs RaceBodies with small Roblox stand-ins in Luau.

    python3 roblox/tools/test_race_faces.py /path/to/luau

Every people, skin and face (with and without extras) is decorated; each must give the right decals
in the right order, with a picture that exists in assets/races/faces.
"""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
SHARED = ROOT / "src" / "shared"

STUBS = r"""
local V = {}
V.new = function(x, y, z)
	local v = { X = x or 0, Y = y or 0, Z = z or 0 }
	return setmetatable(v, { __mul = function(a, k) return V.new(a.X * k, a.Y * k, a.Z * k) end })
end
V.one = V.new(1, 1, 1)
local CF = {}
CF.new = function() return setmetatable({}, { __mul = function(a) return a end }) end
CF.Angles, CF.identity = CF.new, CF.new()
local C = {}
C.new = function(r, g, b)
	return { R = r, G = g, B = b, Lerp = function(a, o, t) return C.new(a.R + (o.R - a.R) * t, a.G + (o.G - a.G) * t, a.B + (o.B - a.B) * t) end }
end
C.fromHex = function(h)
	local function at(i) return tonumber(string.sub(h, i, i + 1), 16) / 255 end
	return C.new(at(2), at(4), at(6))
end
local E = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, n) return k .. "." .. n end }) end })
local methods = {}
function methods.FindFirstChild(self, name) for _, c in self.kids do if c.Name == name then return c end end return nil end
function methods.FindFirstChildOfClass(self, class) for _, c in self.kids do if c.ClassName == class then return c end end return nil end
function methods.GetChildren(self) return table.clone(self.kids) end
function methods.IsA(self, class) return self.ClassName == class or (class == "BasePart" and (self.ClassName == "Part" or self.ClassName == "MeshPart")) end
function methods.SetAttribute(self, k, v) self.attrs[k] = v end
function methods.GetAttribute(self, k) return self.attrs[k] end
function methods.Destroy(self) self.Parent = nil end
local I = {}
I.new = function(class)
	local raw = { ClassName = class, Name = class, kids = {}, attrs = {}, props = {} }
	return setmetatable(raw, {
		__index = function(_, k) return methods[k] or raw.props[k] end,
		__newindex = function(self, k, v)
			if k == "Parent" then
				local old = raw.props.Parent
				if old then table.remove(old.kids, table.find(old.kids, self) :: number) end
				if v then table.insert(v.kids, self) end
			end
			raw.props[k] = v
		end,
	})
end
local modules = {}
local RS = { WaitForChild = function(_, n) return n end, FindFirstChild = function() return nil end }
local game = { GetService = function() return RS end }
local require = function(n) return modules[n] end
local Vector3, CFrame, Color3, Enum, Instance = V, CF, C, E, I
"""

TEST = r"""
local RB, checked = modules.RaceBodies, 0
local function body()
	local char = Instance.new("Model")
	local head = Instance.new("MeshPart")
	head.Name = "Head"
	head.Size = Vector3.new(1.2, 1.2, 1.2)
	head.CFrame = CFrame.new()
	head.Parent = char
	return char
end
local function decals(char)
	local out, shell = {}, char:FindFirstChild("ElysiumHeadShell")
	assert(shell, "no drawn face")
	for _, d in shell:GetChildren() do if d.ClassName == "Decal" then out[string.gsub(d.Name, "ElysiumFace_", "")] = d end end
	return out
end
local function count(t) local n = 0 for _ in t do n += 1 end return n end
for id, r in RB.Races do
	assert(RB.FaceById[r.face].grade == "Common", id .. " default face")
	for _, st in RB.FaceStyles do
		for skin = 1, #r.skins do
			for brow = 1, #r.brows do
				local char = body()
				local look = { face = st.id, skin = skin, brow = brow, extras = { { id = "Freckles", color = 1 }, { id = "WarPaint", color = 5 } } }
				RB.decorate(char, id, look)
				RB.decorate(char, id, look) -- again: replaces, never stacks
				local d = decals(char)
				local marks = id ~= "Human"
				local want = 4 + (marks and 1 or 0) + (st.noIris and 0 or 1)
				assert(count(d) == want, ("%s %s: %d decals, wanted %d"):format(id, st.id, count(d), want))
				assert(count(d) <= 6, "over the decal budget")
				for name, dec in d do
					assert(dec.ZIndex == table.find(RB.CFG.FaceOrder, name), name .. " order")
					assert(string.match(dec.Texture, "%d+$") ~= "0", name)
				end
				local deep = string.find(NAMES[tonumber(string.match(d.Face.Texture, "%d+$"))], "_deep") ~= nil
				assert(deep == (r.skins[skin].deep == true), id .. " tone")
				if st.lit then assert(math.max(d.Iris.Color3.R, d.Iris.Color3.G, d.Iris.Color3.B) >= 0.92, id .. " lit eye") end
				checked += 1
			end
		end
	end
end
local hidden = body()
RB.decorate(hidden, "Orc", { marks = false })
assert(not decals(hidden).Marks, "hidden markings")
modules.RaceAssetIds.Faces.Face2_Steady_Face = 0
local bare = body()
RB.decorate(bare, "Human", { face = "Steady" })
assert(not bare:FindFirstChild("ElysiumHeadShell") and #bare:FindFirstChild("ElysiumFace"):GetChildren() == 4, "fallback face")
print(("ok: %d looks"):format(checked))
"""


def module(name: str) -> str:
    return f"modules.{name} = (function()\n{(SHARED / (name + '.lua')).read_text().replace('--!strict', '', 1)}\nend)()\n"


names = sorted(p.stem for p in (ROOT / "assets" / "races" / "faces").glob("*.png"))
ids = "local NAMES = {" + ", ".join(f'"{n}"' for n in names) + "}\nmodules.RaceAssetIds = { Faces = {} }\nfor i, n in NAMES do modules.RaceAssetIds.Faces[n] = i end\n"
with tempfile.TemporaryDirectory() as tmp:
    script = pathlib.Path(tmp) / "test.luau"
    script.write_text(STUBS + ids + module("RaceLookData") + module("RaceBodies") + TEST)
    sys.exit(subprocess.run([sys.argv[1], str(script)]).returncode)

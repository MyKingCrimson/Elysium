"""Checks the race code (faces and race parts) outside Studio: runs RaceBodies with small Roblox stand-ins in Luau.

    python3 roblox/tools/test_races.py /path/to/luau

Every people, skin and face (with and without extras) is decorated; each must give the right decals
in the right order, with a picture that exists in assets/races/faces. Every shape of every race part is worn
once: right meshes, right body part and place, hidden under helmets and bracers. Both bodies are built for every
people: same size, the female torso meshes, and looks saved with the old builds (1, 2, 3) get the standard body.
"""
import json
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
	return setmetatable(v, { 
		__mul = function(a, k) if type(k) == "number" then k = V.new(k, k, k) end return V.new(a.X * k.X, a.Y * k.Y, a.Z * k.Z) end,
		__div = function(a, k) if type(k) == "number" then k = V.new(k, k, k) end return V.new(a.X / k.X, a.Y / k.Y, a.Z / k.Z) end,
	})
end
V.one = V.new(1, 1, 1)
local CF = {}
-- positions only: nothing here is turned
CF.new = function(x, y, z)
	local p = if type(x) == "table" then x else V.new(x, y, z)
	return setmetatable({ Position = p, ToObjectSpace = function(a, b) return CF.new(b.Position.X - a.Position.X, b.Position.Y - a.Position.Y, b.Position.Z - a.Position.Z) end }, { __mul = function(a, b) return CF.new(a.Position.X + b.Position.X, a.Position.Y + b.Position.Y, a.Position.Z + b.Position.Z) end })
end
CF.identity = CF.new()
CF.Angles = function() return CF.identity end
local C = {}
C.new = function(r, g, b)
	return { R = r, G = g, B = b, Lerp = function(a, o, t) return C.new(a.R + (o.R - a.R) * t, a.G + (o.G - a.G) * t, a.B + (o.B - a.B) * t) end }
end
C.fromHex = function(h)
	local function at(i) return tonumber(string.sub(h, i, i + 1), 16) / 255 end
	return C.new(at(2), at(4), at(6))
end
local E = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, n) return k .. "." .. n end }) end })
local I = {}
local methods = {}
function methods.FindFirstChild(self, name) for _, c in self.kids do if c.Name == name then return c end end return nil end
function methods.FindFirstChildOfClass(self, class) for _, c in self.kids do if c.ClassName == class then return c end end return nil end
function methods.GetChildren(self) return table.clone(self.kids) end
function methods.IsA(self, class) return self.ClassName == class or (class == "BasePart" and (self.ClassName == "Part" or self.ClassName == "MeshPart")) end
function methods.SetAttribute(self, k, v) self.attrs[k] = v end
function methods.GetAttribute(self, k) return self.attrs[k] end
function methods.ApplyMesh(self, m) self.MeshId, self.Size = m.MeshId, m.Size end
function methods.Destroy(self) self.Parent = nil end
function methods.Clone(self)
	local c = I.new(self.ClassName)
	c.Name = self.Name
	return c
end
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
local folders = {}
local RS = { WaitForChild = function(_, n) return n end, FindFirstChild = function(_, n) return folders[n] end, AddTag = function(_, p, tag) p:SetAttribute("Tag" .. tag, true) end }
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
	local out, holder = {}, char:FindFirstChild("ElysiumHead")
	local shell = holder and holder:FindFirstChild("ElysiumHeadShell")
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
assert(not bare:FindFirstChild("ElysiumHead") and #bare:FindFirstChild("ElysiumFace"):GetChildren() == 4, "fallback face")
print(("ok: %d looks"):format(checked))

-- race parts
local store = Instance.new("Folder")
folders.RaceParts = store
for _, name in MESHES do
	local m = Instance.new("MeshPart")
	m.Name = name
	m.Parent = store
end
local used = {}
local function wear(id, look, form)
	local char = body()
	char:SetAttribute("ElysiumForm", form)
	for name, at in { LowerTorso = { 0, -2, 0, 2, 0.4, 1 }, LeftLowerArm = { -1.5, -2.3, 0, 1, 1.05, 1 }, RightLowerArm = { 1.5, -2.3, 0, 1, 1.05, 1 } } do
		local p = Instance.new("MeshPart")
		p.Name = name
		p.CFrame = CFrame.new(at[1], at[2], at[3])
		p.Size = Vector3.new(at[4], at[5], at[6])
		p.Parent = char
	end
	RB.decorate(char, id, look)
	RB.decorate(char, id, look)
	return char, char:FindFirstChild("ElysiumRaceParts")
end
local shapes = 0
for id, r in RB.Races do
	for i, slot in r.slots or {} do
		assert(RB.cleanLook(id, {}).parts[i] == (slot.default or 1), id .. " default shape")
		for k, shape in slot.shapes do
			local look = { parts = {} }
			for j, other in r.slots do look.parts[j] = other.optional and 0 or 1 end
			look.parts[i] = k
			if slot.form then -- waits for its form
				local _, plain = wear(id, look)
				for _, p in plain:GetChildren() do assert(p:GetAttribute("RaceSlot") ~= slot.slot, shape.shape .. " on the everyday body") end
			end
			local char, holder = wear(id, look, slot.form)
			local mine = {}
			for _, p in holder:GetChildren() do if p:GetAttribute("RaceSlot") == slot.slot then mine[p.Name] = p end end
			assert(count(mine) == #shape.meshes, ("%s %s: %d meshes, wanted %d"):format(id, shape.shape, count(mine), #shape.meshes))
			for _, m in shape.meshes do
				used[m.name] = true
				local p = mine[m.name]
				local on = p:FindFirstChild("Weld").Part0.Name
				assert(on == (m.on or (slot.anchor == "Waist" and "LowerTorso") or "Head"), m.name .. " welded to " .. on)
				if m.on then assert((p.CFrame.Position.X < 0) == (m.on == "LeftLowerArm"), m.name .. " side") end
				if slot.anchor == "Waist" then assert(p.CFrame.Position.Z > 0.5, m.name .. " behind the back") end
				assert(p.Transparency == 0, m.name .. " shows")
				RB.setCovered(char, { LeftLowerArm = true, RightLowerArm = true })
				assert(p.Transparency == (m.on and 1 or 0), m.name .. " under a bracer")
				RB.setCovered(char, { Tusks = true, Ruff = true })
				assert(p.Transparency == ((slot.slot == "Tusks" or slot.slot == "Ruff") and 1 or 0), m.name .. " under a mask or collar")
				RB.setCovered(char, {})
				assert(p.Transparency == 0, m.name .. " shows again")
			end
			RB.setCovered(char, { LeftLowerArm = true, RightLowerArm = true })
			-- under a cape: the second pose takes over, also after a rebuild, and goes back
			for i, hung in shape.covered or {} do
				used[hung.name] = true
				local open = shape.meshes[i].name
				if open == hung.name then continue end
				local function worn(want, gone, when)
					local now = char:FindFirstChild("ElysiumRaceParts")
					local p = now:FindFirstChild(want)
					assert(p and not now:FindFirstChild(gone), want .. " " .. when)
					assert(p:GetAttribute("RaceSlot") == slot.slot and p.Color == mine[open].Color, want .. " keeps slot and dye")
				end
				RB.setCovered(char, { [slot.slot] = true })
				worn(hung.name, open, "under a cape")
				RB.decorate(char, id, look)
				worn(hung.name, open, "rebuilt under a cape")
				RB.setCovered(char, {})
				worn(open, hung.name, "without a cape")
			end
			-- rebuilt while covered: stays hidden
			char:SetAttribute(RB.CFG.HeadCoveredAttr, true)
			RB.setCovered(char, { LeftLowerArm = true, RightLowerArm = true, Tusks = true, Ruff = true })
			RB.decorate(char, id, look)
			for _, p in char:FindFirstChild("ElysiumRaceParts"):GetChildren() do
				assert(p.Transparency == ((p:GetAttribute("HideUnder") or p:GetAttribute("HideUnderHelm")) and 1 or 0), p.Name .. " covered")
			end
			shapes += 1
		end
	end
end
for _, name in MESHES do assert(used[name], name .. " is in no slot") end
print(("ok: %d race part shapes, %d meshes"):format(shapes, #MESHES))

-- male and female
for _, cut in { "Female", "FemaleBroad", "FemaleStout" } do
	for _, part in RB.CFG.TorsoParts do
		local m = Instance.new("MeshPart")
		m.Name = "Body_" .. cut .. "_" .. part
		m.MeshId = m.Name
		m.Size = Vector3.new(7, 7, 7) -- never the size of the character's part
		m.Parent = store
	end
end
for id, r in RB.Races do
	local function torso(look)
		local char = body()
		for _, part in RB.CFG.TorsoParts do
			local p = Instance.new("MeshPart")
			p.Name, p.MeshId, p.Size = part, "standard", Vector3.new(2, 1.6, 1)
			p.CFrame = CFrame.new()
			p.Parent = char
		end
		RB.decorate(char, id, look)
		RB.decorate(char, id, look)
		for _, part in RB.CFG.TorsoParts do assert(char:FindFirstChild(part).Size.X == 2, id .. " torso size") end
		return char:FindFirstChild("UpperTorso").MeshId
	end
	assert(torso({ body = "Female" }) == (({ Dwarf = "Body_FemaleStout_UpperTorso", Werewolf = "Body_FemaleBroad_UpperTorso" })[id] or "Body_Female_UpperTorso"), id .. " female")
	for _, old in { 1, 2, 3, "Male", "Lean", false } do assert(torso({ body = old }) == "standard", id .. " standard body") end
	assert(torso({}) == "standard", id .. " no body saved")
	assert(RB.cleanLook(id, RB.cleanLook(id, { body = "Female" })).body == "Female", id .. " female is kept")
	local char = body()
	local p = Instance.new("MeshPart")
	p.Name, p.MeshId, p.Size, p.CFrame, p.Parent = "UpperTorso", "standard", Vector3.new(2, 1.6, 1), CFrame.new(), char
	RB.decorate(char, id, { body = "Female" })
	local own = p.MeshId
	assert(math.abs(RB.sunk(p, "Left", 0, -0.28) - (({ Dwarf = 0.105, Werewolf = 0.14 })[id] or 0.21)) < 0.012, id .. " waist")
	assert(RB.sunk(p, "Front", 0, 0.095) < 0.012 and RB.sunk(p, "Front", 0, -0.28) > 0.1, id .. " bust and waist")
	assert(RB.sunk(p, "Right", 0.3, 0.4) == 0 and RB.sunk(p, "Back", -9, 9) < 0.06, id .. " shoulders, out of range")
	p.MeshId = "standard"
	assert(RB.sunk(p, "Front", 0, -0.28) == 0, id .. " a plain box")
	p.MeshId = own
	RB.setCovered(char, { Torso = true })
	RB.decorate(char, id, { body = "Female" })
	assert(p.MeshId == "Body_Female_UpperTorso" and p.Size.X == 2, id .. " under a chest piece")
	RB.setCovered(char, {})
	assert(p.MeshId == own, id .. " own shape again")
	local male, female = RB.describe(id, { body = "Male" }), RB.describe(id, { body = "Female" })
	for _, k in { "HeightScale", "WidthScale", "DepthScale", "HeadScale", "BodyTypeScale", "ProportionScale" } do
		assert(male[k] == female[k] and male[k] ~= nil, id .. " " .. k)
	end
end
local circlets = 0
-- under a helmet the ears stay in sight with OpenCap and the horns with OpenCrown, each on its own (critic, Dec 23)
local KEY = { Ears = "OpenCap", Horns = "OpenCrown", Growth = "OpenCrown", Graft = "OpenCrown" }
for id, r in RB.Races do
	local char = body()
	local function check(helmet, keys, when)
		char:SetAttribute(RB.CFG.HeadCoveredAttr, helmet)
		for _, again in { false, true } do
			RB.setCovered(char, keys)
			if again then RB.decorate(char, id, {}) end
			for _, p in char:FindFirstChild(RB.CFG.PartsModel) and char:FindFirstChild(RB.CFG.PartsModel):GetChildren() or {} do
				local slot = p:GetAttribute("RaceSlot")
				local hidden = helmet and RB.CFG.HideUnderHelm[slot] == true and not (KEY[slot] and keys[KEY[slot]])
				assert((p.Transparency == 1) == hidden, id .. " " .. slot .. " " .. when)
			end
		end
	end
	RB.decorate(char, id, {})
	check(false, {}, "bare")
	check(true, {}, "closed helmet")
	check(true, { OpenCap = true }, "ears only")
	check(true, { OpenCrown = true }, "horns only")
	check(true, { OpenCap = true, OpenCrown = true }, "open cap")
	check(true, {}, "closed again")
	check(false, {}, "bare again")
	local model = char:FindFirstChild(RB.CFG.PartsModel)
	for _, p in model and model:GetChildren() or {} do
		if p:GetAttribute("RaceSlot") == "Circlet" then
			circlets += 1
			p:SetAttribute("UnderFaceItem", true)
			for _, helmet in { false, true } do
				char:SetAttribute(RB.CFG.HeadCoveredAttr, helmet)
				RB.setCovered(char, { OpenCap = helmet })
				assert(p.Transparency == 1, id .. " circlet under a face item")
			end
			p:SetAttribute("UnderFaceItem", nil)
			char:SetAttribute(RB.CFG.HeadCoveredAttr, false)
			RB.setCovered(char, {})
			assert(p.Transparency == 0, id .. " circlet after the face item")
		end
	end
end
assert(circlets > 0, "no circlet tested")
print("ok: ears and horns under open caps and closed helmets")
print("ok: male and female on every people, old saves keep the standard body")
"""


def module(name: str) -> str:
    return f"modules.{name} = (function()\n{(SHARED / (name + '.lua')).read_text().replace('--!strict', '', 1)}\nend)()\n"


parts = json.loads((ROOT / "tools" / "races" / "race-parts.json").read_text())
meshes = sorted({m["name"] for slots in parts.values() for s in slots for shape in s["shapes"] for m in shape["meshes"] + shape.get("covered", [])})
names = sorted(p.stem for p in (ROOT / "assets" / "races" / "faces").glob("*.png"))
ids = "local MESHES = {" + ", ".join(f'"{n}"' for n in meshes) + "}\nlocal NAMES = {" + ", ".join(f'"{n}"' for n in names) + "}\nmodules.RaceAssetIds = { Faces = {} }\nfor i, n in NAMES do modules.RaceAssetIds.Faces[n] = i end\n"
with tempfile.TemporaryDirectory() as tmp:
    script = pathlib.Path(tmp) / "test.luau"
    script.write_text(STUBS + ids + module("RaceLookData") + module("RaceTorsoData") + module("RaceBodies") + TEST)
    sys.exit(subprocess.run([sys.argv[1], str(script)]).returncode)

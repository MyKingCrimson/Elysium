-- Files the imported KoboldCorner.glb away for KoboldHome. Studio, Edit: import the glb (Import 3D, scale unit studs, "Insert in workspace" on), then run this once. Takes nothing else away.
-- Written by tools/kobolds/nest.py. It reads from the places of the shapes how the importer turned and scaled them, and says so.
local V = Vector3.new
local WANT = {
	KoboldSacks = { at = V(8.294, -249.521, -50.670), size = V(5.354, 1.246, 4.138) }, -- 3410 triangles
	KoboldCloth = { at = V(8.290, -249.676, -50.163), size = V(4.578, 0.634, 4.137) }, -- 1008 triangles
	KoboldStraw = { at = V(8.483, -249.659, -50.186), size = V(5.304, 0.903, 4.245) }, -- 1260 triangles
	KoboldCrate = { at = V(3.735, -249.555, -48.238), size = V(2.356, 0.984, 2.390) }, -- 836 triangles
	KoboldSack = { at = V(8.600, -249.719, -42.424), size = V(2.443, 0.877, 0.943) }, -- 968 triangles
	KoboldCage = { at = V(3.640, -248.786, -48.422), size = V(0.480, 0.660, 0.457) }, -- 328 triangles
	KoboldScratches = { at = V(3.994, -246.639, -49.862), size = V(6.339, 3.630, 4.095) }, -- 474 triangles
}
local found, missing = {}, {}
for _, one in workspace:GetDescendants() do
	if one:IsA("MeshPart") and WANT[one.Name] then
		assert(not found[one.Name], "two shapes are called " .. one.Name .. ": take one import away first")
		found[one.Name] = one
	end
end
for name in WANT do if not found[name] then table.insert(missing, name) end end
assert(#missing == 0, "not imported: " .. table.concat(missing, ", "))
local function level(v) return Vector3.new(v.X, 0, v.Z) end
local function angle(v) return math.atan2(v.X, v.Z) end
local a, b = "KoboldSack", "KoboldScratches" -- the two farthest from each other
local is, should = level(found[b].Position - found[a].Position), level(WANT[b].at - WANT[a].at)
local scale = should.Magnitude / is.Magnitude
local back = CFrame.Angles(0, angle(should) - angle(is), 0)
local folder = Instance.new("Folder")
folder.Name = "KoboldCorner"
local worst = 0
for name, want in WANT do
	local off = back * ((found[name].Position - found[a].Position) * scale) + WANT[a].at - want.at
	worst = math.max(worst, off.Magnitude)
	local turned = back * found[name].CFrame.Rotation
	local size = found[name].Size * scale
	local lies = Vector3.zero
	for i, axis in { turned.XVector, turned.YVector, turned.ZVector } do lies += Vector3.new(math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)) * ({ size.X, size.Y, size.Z })[i] end
	assert((lies - want.size).Magnitude < 0.15, name .. " has another size than it should: " .. tostring(lies) .. " for " .. tostring(want.size))
end
assert(worst < 0.15, "the shapes do not lie as they should: " .. worst)
local old = game:GetService("ServerStorage"):FindFirstChild("KoboldCorner")
for name in WANT do
	local part = found[name]
	local turned = back * part.CFrame.Rotation
	part.Size *= scale
	part:SetAttribute("Turn", turned)
	part.Material, part.Color = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1) -- their colours are in their points
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Parent = folder
end
if old then old:Destroy() end
folder.Parent = game:GetService("ServerStorage")
print(string.format("KoboldCorner: 7 shapes filed, turned by %.0f degrees, scaled by %.3f, at most %.3f studs off", math.deg(angle(should) - angle(is)) % 360, scale, worst))

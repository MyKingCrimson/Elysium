-- Elysium, the underground sea: files the imported meshes as a library. Built by /underground-sea/studio-turn/src/gen.py. Edit mode, after each import group; safe to run again.
-- Every mesh is checked for its size and place against the table; a wrong one is named and NOT filed. Undo: _G.BelowUndo = true, then run again.
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end

local FILES = {
	Below_Winch1 = {
		{ "NewBasaltA", "shore", -314.845, 1.05, 106.006, 323.602, 34.1, 174.904, 0 },
		{ "NewBasaltA", "basalt_col", -307.292, 217.5, 101.172, 341.265, 425, 359.799, 0 },
		{ "NewBasaltB", "shore", -69.568, -4.06, 8.96, 176.189, 23.88, 22.465, 0 },
		{ "NewBasaltB", "basalt_col", -70.376, 217.5, -85.892, 178.267, 425, 212.169, 0 },
		{ "NewBasaltC", "shore", 101.711, -4.075, 14.144, 174.275, 23.85, 32.828, 0 },
		{ "NewBasaltC", "basalt_col", 103.041, 217.5, -104.936, 180.877, 425, 270.989, 0 },
		{ "NewBasaltD", "shore", 329.689, 1.05, 65.177, 287.622, 34.1, 250.813, 0 },
		{ "NewBasaltD", "basalt_col", 332.304, 217.5, 48.668, 306.019, 425, 448.866, 0 },
		{ "NewBasaltBack", "palette2", 4.035, 207, 9.325, 954.676, 446, 475.336, 0 },
		{ "TurnARock", "cave", 170.1, 368.657, -500, 53.8, 20.545, 50, 0 },
		{ "TurnA", "woodwet", 172, 360, -500, 19.783, 0, 19.792, 0 },
		{ "TurnA", "wooddamp", 165.535, 365.217, -494.457, 31.369, 12.466, 29.432, 0 },
		{ "TurnA", "palette2", 166.1, 360.005, -496.701, 33, 0.61, 27.797, 0 },
		{ "TurnBRock", "cave", -235.941, 368.7, -35.086, 50.118, 20.631, 53.8, 0 },
		{ "TurnB", "woodwet", -236, 360, -36.986, 19.7, 0, 18.103, 0 },
		{ "TurnB", "wooddamp", -229.101, 365.217, -36.04, 26.999, 12.466, 42.409, 0 },
		{ "TurnB", "palette2", -232.61, 360.005, -34.384, 27.98, 0.61, 39.597, 0 },
		{ "ThroatRock", "cave", -235.655, 366.483, 6.007, 17.624, 17.045, 35.986, 0 },
		{ "ThroatRock", "basalt_col", -246.934, 377, 23.06, 115.855, 78, 24.834, 0 },
		{ "Throat", "wooddamp", -236, 365.912, 8.014, 15.2, 12.975, 27.86, 0 },
		{ "Throat", "woodworn", -236.057, 359.7, 4.014, 14.098, 0.55, 31.86, 0 },
		{ "Throat", "palette2", -236, 360.14, 26.807, 4.1, 0.3, 89.586, 0 },
		{ "WinchHall", "woodwet", -246, 345.099, 78, 75.66, 123.801, 129.281, 0 },
		{ "WinchHall", "wooddamp", -248.35, 381.997, 77.951, 81.3, 49.995, 111.901, 0 },
		{ "WinchHall", "woodworn", -246, 367.479, 66.96, 67.3, 16.538, 89.78, 0 },
		{ "WinchHall", "woodtar", -246, 398.329, 78, 78, 21.898, 150.562, 0 },
		{ "WinchHall", "hemp", -248.383, 374.783, 91.805, 72.992, 26.192, 54.615, 0 },
		{ "WinchHall", "palette2", -248.825, 374, 78.305, 71.65, 28, 46.29, 0 },
		{ "WinchHall", "gravel", -223.777, 361.662, 44.073, 14.954, 3.549, 30.699, 0 },
		{ "WinchDrum", "wooddamp", -1.425, 0, -0, 39.65, 13.918, 13.729, 0 },
		{ "WinchDrum", "palette2", 0, 0, -0, 52.8, 17.526, 17.593, 0 },
		{ "WinchDrum", "woodwet", -1.25, 0, -0, 40.7, 16.4, 16.4, 0 },
		{ "WinchDrum", "hemp", 0, 0, -0, 36.045, 11.916, 12.1, 0 },
		{ "WinchWeight", "rock_beds", -0.039, -10.8, -0.612, 8.194, 11.2, 7.089, 0 },
		{ "WinchWeight", "hemp", 0, -9.221, -0, 8.89, 18.594, 8.89, 0 },
		{ "WinchBrake", "woodworn", 0, 2.857, -0.348, 1, 6.404, 1.692, 0 },
		{ "WinchBrake", "palette2", 0, 3.674, -0.511, 1.1, 7.413, 2.08, 0 },
		{ "WinchRamp", "wooddamp", 0, 0.91, 4.7, 17.4, 2.504, 9.455, 0 },
		{ "WinchRamp", "woodwet", 0, 0.375, 4.7, 14.7, 2.537, 9.535, 0 },
		{ "WinchBar", "wooddamp", 0, 2.712, -0, 10.9, 4.975, 0.55, 0 },
		{ "WinchBar", "woodworn", 0, 2.45, 0.05, 11.022, 3.881, 0.4, 0 },
		{ "WinchBar", "palette2", 0, 2.45, -0, 10.9, 4.02, 1.18, 0 },
		{ "NewGround1", "rock_beds", -73.559, 27.339, 26.843, 158.81, 36.377, 75.845, 0 },
		{ "NewGround1", "shingle", -113.308, 14.913, 70.781, 238.691, 63.189, 164.172, 0 },
		{ "NewGround1", "shore", -98.617, -1.087, 64.591, 208.562, 23.811, 150.359, 0 },
		{ "NewGround2", "rock_beds", 75.197, 26.283, 22.279, 141.694, 40.079, 66.792, 0 },
		{ "NewGround2", "shingle", 109.409, 15.075, 67.465, 210.356, 63.082, 157.613, 0 },
		{ "NewGround2", "shore", 89.161, -0.896, 65.805, 169.247, 23.734, 154.018, 0 },
		{ "NewGround3", "rock_beds", -72.98, 25.302, -66.641, 157.118, 41.78, 112.495, 0 },
		{ "NewGround3", "shingle", -109.988, 15.032, -91.303, 232.037, 63.224, 162.691, 0 },
		{ "NewGround3", "shore", -81.794, -1.278, -84.11, 173.855, 24.404, 147.432, 0 },
		{ "NewGround4", "rock_beds", 89.127, 25.495, -67.382, 169.43, 41.073, 114.573, 0 },
		{ "NewGround4", "shingle", 113.565, 15.049, -91.282, 219.139, 63.249, 162.7, 0 },
		{ "NewGround4", "shore", 94.548, 2.571, -81.58, 179.177, 16.838, 141.754, 0 },
	},
}
local SURFACES = { "basalt_col", "rock_beds"
}
local BOTH = { ["NewBasaltBack"] = true, ["WinchHall"] = true
}
local NEON = { glow = { 235, 145, 72 }, lamp = { 235, 145, 72 }, green = { 120, 215, 130 }, flame = { 255, 120, 40 }, magma = { 255, 105, 30 }, ember = { 150, 52, 20 }, worm = { 52, 128, 118 }, wormdim = { 18, 52, 48 }, eyeglint = { 255, 100, 28 }, Glow = { 235, 145, 72 }, Pane = { 235, 145, 72 } }
local SHINE = { core_fire = 2.2, holder_hot = 0.7 } -- how strong a surface glows where its picture says so
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
if undo then
	local old = ServerStorage:FindFirstChild("BelowLibrary")
	if old then old.Parent = nil end
	log("library taken out")
	return done("Library")
end
local lib = ServerStorage:FindFirstChild("BelowLibrary") or Instance.new("Folder")
lib.Name, lib.Parent = "BelowLibrary", ServerStorage
local plates = lib:FindFirstChild("Surfaces") or Instance.new("Folder")
plates.Name, plates.Parent = "Surfaces", lib
local pieces = lib:FindFirstChild("Pieces") or Instance.new("Folder")
pieces.Name, pieces.Parent = "Pieces", lib

-- what lies in Workspace, by name (the importer may put files inside each other or add .001)
local seen = {}
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and (string.find(d.Name, "__", 1, true)) then seen[(string.gsub(d.Name, "%.%d%d%d$", ""))] = d end
end
local function sorted(v) local t = { v.X, v.Y, v.Z } table.sort(t) return t end
local filed, wrong, missing = 0, {}, {}
for _, name in SURFACES do
	local p = seen["Surf__" .. name]
	if p then
		p.Name, p.Anchored, p.Parent = name, true, plates
		if not p:FindFirstChildOfClass("SurfaceAppearance") and p.TextureID == "" then table.insert(wrong, "surface without a picture: " .. name) end
		local a = p:FindFirstChildOfClass("SurfaceAppearance")
		if a and SHINE[name] then
			local ok, mask = pcall(function() (a :: any).EmissiveStrength = SHINE[name] return (a :: any).EmissiveMaskContent end)
			log(("%s glows: %s"):format(name, tostring(ok and mask ~= nil and mask ~= Content.none)))
		end
		filed += 1
	elseif not plates:FindFirstChild(name) then table.insert(missing, "surface " .. name) end
end
for file, list in FILES do
	local o, x, y = seen["MarkO__" .. file], seen["MarkX__" .. file], seen["MarkY__" .. file]
	if o and x and y then
		local s = (x.Position - o.Position).Magnitude / 40
		local ex, ez = (x.Position - o.Position).Unit, -(y.Position - o.Position).Unit
		local T = CFrame.fromMatrix(o.Position, ex, ez:Cross(ex), ez)
		if math.abs(s - 1) > 0.001 then log(("%s came in %.3f times its size, put right"):format(file, s)) end
		local good = 0
		for _, m in list do
			local piece, surface, cx, cy, cz, sx, sy, sz = table.unpack(m)
			local name = piece .. "__" .. surface
			local p = seen[name]
			if p then
				local rel = T:ToObjectSpace(p.CFrame)
				local at, size = rel.Position / s, p.Size / s
				local a, b = sorted(size), sorted(Vector3.new(sx, sy, sz))
				local off = math.max(math.abs(a[1] - b[1]), math.abs(a[2] - b[2]), math.abs(a[3] - b[3]))
				local far = (at - Vector3.new(cx, cy, cz)).Magnitude
				local most = math.max(sx, sy, sz)
				if off > 0.06 + 0.004 * most or far > 0.06 + 0.004 * most then
					table.insert(wrong, ("%s: size off %.2f, place off %.2f"):format(name, off, far))
				else
					local q = p:Clone()
					q.Name = name
					q.Size = size
					q.CFrame = rel - rel.Position + at
					q:SetAttribute("Surface", surface)
					q.Anchored, q.CanTouch, q.CanQuery, q.Massless = true, false, true, true
					q.Material, q.Color = Enum.Material.Slate, Color3.new(1, 1, 1)
					local neon = NEON[surface]
					if neon then
						for _, c in q:GetChildren() do if c:IsA("SurfaceAppearance") then c.Parent = nil end end
						q.TextureID = ""
						q.Material, q.Color = Enum.Material.Neon, Color3.fromRGB(neon[1], neon[2], neon[3])
					end
					if BOTH[piece] then q.DoubleSided = true end
					q.CanCollide = m[9] ~= 0
					if m[9] == 0 then q.CanQuery = false end
					-- the property alone does not change the real collision and clones lose it: the mesh has to be made with it
					local fidelity = if m[9] == 2 then Enum.CollisionFidelity.Hull
						elseif m[9] == 0 or m[9] == 1 then Enum.CollisionFidelity.Box
						else Enum.CollisionFidelity.PreciseConvexDecomposition
					q:ApplyMesh(game:GetService("AssetService"):CreateMeshPartAsync(q.MeshContent,
						{ CollisionFidelity = fidelity, RenderFidelity = Enum.RenderFidelity.Automatic }))
					q.Size = size
					q.CastShadow = most > 20 and not neon and m[9] ~= 0
					local model = pieces:FindFirstChild(piece) or Instance.new("Folder")
					model.Name, model.Parent = piece, pieces
					local was = model:FindFirstChild(name)
					if was then was.Parent = nil end
					q.Parent = model
					p.Parent = nil
					filed += 1
					good += 1
				end
			else
				local model = pieces:FindFirstChild(piece)
				if not (model and model:FindFirstChild(name)) then table.insert(missing, file .. " / " .. name) end
			end
		end
		if good == #list then -- whole: its marks and empty shell go
			local top = o
			while top.Parent and top.Parent ~= workspace do top = top.Parent end
			o.Parent, x.Parent, y.Parent = nil, nil, nil
			local left = false
			for _, d in top:GetDescendants() do if d:IsA("BasePart") then left = true end end
			if not left then top.Parent = nil end
		end
		log(("%s: %d of %d filed"):format(file, good, #list))
	else
		local n = 0
		for _, m in list do local f = pieces:FindFirstChild(m[1]) if f and f:FindFirstChild(m[1] .. "__" .. m[2]) then n += 1 end end
		if n < #list then table.insert(missing, ("file %s (%d of %d here)"):format(file, n, #list)) end
	end
end
local sky = {} -- the roof's meshes go where the client can copy them
for _, f in pieces:GetChildren() do if string.sub(f.Name, 1, 5) == "roof." then table.insert(sky, f) end end
if #sky > 0 then
	local shelf = RS:FindFirstChild("BelowRoofMeshes") or Instance.new("Folder")
	shelf.Name, shelf.Parent = "BelowRoofMeshes", RS
	for _, f in sky do
		local name = string.sub(f.Name, 6)
		local was, part = shelf:FindFirstChild(name), f:GetChildren()[1]:Clone()
		if was then was.Parent = nil end
		part.Name, part.CanCollide, part.CanQuery, part.CastShadow = name, false, false, false
		part.Parent = shelf
	end
	log(#sky .. " meshes for the roof of stars")
end
log(("filed now %d; wrong %d; missing %d"):format(filed, #wrong, #missing))
for _, w in wrong do log("WRONG " .. w) end
for i, w in missing do if i <= 40 then log("missing " .. w) end end
return done("Library")

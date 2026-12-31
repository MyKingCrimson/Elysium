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
	Below_Repairs1 = {
		{ "Lid0", "hide_big", 239.175, 19.924, -0, 244.05, 637.708, 676, 0 },
		{ "Lid1", "hide_big", 236.014, 19.924, -0, 240.846, 635.191, 676, 0 },
		{ "Lid2", "hide_big", 242.122, 19.924, -0, 250.387, 630.26, 676, 0 },
		{ "Inner0", "flow", 1276.26, 87.906, -530.776, 242.621, 345.572, 628.246, 0 },
		{ "Inner1", "flow", 757.688, 410.317, -1061.47, 810.43, 877.494, 444.696, 0 },
		{ "Inner2", "flow", -40.145, 487.297, -1182.74, 815.023, 1148.64, 390.255, 0 },
		{ "Inner3", "flow", -633.011, 545.278, -934.334, 621.802, 1265.15, 886.818, 0 },
		{ "Inner4", "flow", -1025.61, 687.065, -365.439, 699.82, 975.27, 730.877, 0 },
		{ "Inner5", "flow", -1060.69, 590.138, 421.722, 746.428, 1169.12, 843.443, 0 },
		{ "Inner6", "flow", -922.61, 521.768, 833.995, 476.579, 1218.56, 613.474, 0 },
		{ "Inner7", "flow", 35.252, 864.844, 1051.34, 677.17, 649.261, 488.589, 0 },
		{ "Inner8", "flow", 700.761, 551.03, 823.243, 877.07, 1271.22, 654.614, 0 },
		{ "Inner9", "flow", 1047.5, 547.487, 430.809, 729.801, 1264.76, 793.877, 0 },
		{ "Basin1", "wet", 0.06, -9.045, 3.006, 59.307, 19.03, 42.786, 0 },
		{ "Basin1", "run", -4.192, -9.255, 17.022, 53.377, 19.61, 16.905, 0 },
		{ "Basin2", "wet", -0.513, -8.446, 2.209, 46.424, 17.832, 35.484, 0 },
		{ "Basin2", "run", 2.906, -7.612, 12.557, 37.781, 16.324, 13.784, 0 },
		{ "Basin3", "wet", -0.924, -8.018, 1.76, 37.196, 16.976, 27.637, 0 },
		{ "Basin3", "run", 1.379, -6.927, 9.062, 29.206, 14.954, 9.483, 0 },
		{ "Basin4", "wet", -0.426, -10.277, 1.321, 73.761, 21.494, 55.589, 0 },
		{ "Basin4", "run", 2.272, -10.212, 19.833, 63.225, 21.523, 21.421, 0 },
	},
}
local SURFACES = { "cliff_big", "hide_big", "tower_big"
}
local BOTH = { ["Basin1"] = true, ["Basin2"] = true, ["Basin3"] = true, ["Basin4"] = true, ["Inner0"] = true, ["Inner1"] = true, ["Inner2"] = true, ["Inner3"] = true, ["Inner4"] = true, ["Inner5"] = true, ["Inner6"] = true, ["Inner7"] = true, ["Inner8"] = true, ["Inner9"] = true, ["Lid0"] = true, ["Lid1"] = true, ["Lid2"] = true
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

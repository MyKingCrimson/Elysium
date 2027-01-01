-- Studio, once after importing out/fbx/*.fbx with the 3D Importer: moves the pieces into the folders the game expects:
-- WoundPieceData's into ReplicatedStorage.WoundPieceMeshes, MendPieceData's (models/mend) into ReplicatedStorage.MendPieceMeshes.
-- A freshly imported piece replaces the one the folder has; the old one goes to ServerStorage.WoundPiecesBefore.
-- Can be run again after more files are imported; it says what is still missing and what does not match the data.
local RS = game:GetService("ReplicatedStorage")
local SETS = { WoundPieceData = "WoundPieceMeshes", MendPieceData = "MendPieceMeshes" }
local lines = {}
local missing = 0
local wanted: { [string]: boolean } = {}
for moduleName in SETS do
	for name in require((assert(RS:FindFirstChild(moduleName), "install the game code first: ReplicatedStorage." .. moduleName .. " is missing")):Clone()) do wanted[name] = true end
end
local fresh: { [string]: MeshPart } = {} -- just imported, still in the workspace
for _, found in workspace:GetDescendants() do
	if wanted[found.Name] and found:IsA("MeshPart") then fresh[found.Name] = found end
end
local shells: { [Instance]: boolean } = {} -- the importer's own models, empty once their pieces have moved
for moduleName, folderName in SETS do
	local module = assert(RS:FindFirstChild(moduleName), "install the game code first: ReplicatedStorage." .. moduleName .. " is missing")
	local Data = require(module:Clone())
	local folder = RS:FindFirstChild(folderName) or Instance.new("Folder")
	folder.Name = folderName
	for name, data in Data do
		local part = folder:FindFirstChild(name)
		local source = nil
		if fresh[name] then
			if part then
				local before = game:GetService("ServerStorage"):FindFirstChild("WoundPiecesBefore") or Instance.new("Folder")
				before.Name = "WoundPiecesBefore"
				before.Parent = game:GetService("ServerStorage")
				part.Parent = before
			end
			part, source = fresh[name], fresh[name]
		end
		if not part then
			missing += 1
			table.insert(lines, "MISSING " .. name)
			continue
		end
		if source then
			-- every bone hangs straight on the part, at the same place as before
			local bones = {}
			local root = part:FindFirstAncestorOfClass("Model")
			if root then shells[root] = true end
			for _, holder in { part, root } do
				for _, bone in holder:GetDescendants() do
					if bone:IsA("Bone") and not bones[bone.Name] then bones[bone.Name] = { bone = bone, at = part.CFrame:ToObjectSpace(bone.WorldCFrame) } end
				end
			end
			for _, entry in data.Bones or {} do
				local held = bones[entry[1]]
				if held then
					held.bone.Parent = part
					held.bone.CFrame = held.at
				end
			end
			for _, child in part:GetChildren() do
				local keep = false
				for _, entry in data.Bones or {} do
					if child.Name == entry[1] and child:IsA("Bone") then keep = true end
				end
				if not keep then child.Parent = nil end
			end
		end
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Color = Color3.new(1, 1, 1)
		part.TextureID = ""
		-- the importer of Dec 2026 leaves the root bone out: put it back where the drawing has it
		for _, entry in data.Bones or {} do
			if entry[1] == "Rest" and not part:FindFirstChild("Rest") then
				local rest = Instance.new("Bone")
				rest.Name = "Rest"
				rest.CFrame = CFrame.new(Vector3.new(entry[2], entry[3], 0) - data.Middle)
				rest.Parent = part
			end
		end
		local off, bad = 0, 0
		for _, entry in data.Bones or {} do
			local bone = part:FindFirstChild(entry[1])
			if bone then
				off = math.max(off, (bone.CFrame.Position - (Vector3.new(entry[2], entry[3], 0) - data.Middle)).Magnitude)
			else
				bad += 1
			end
		end
		local wrong = (part.Size - data.Size).Magnitude
		table.insert(lines, string.format("%s %s size off %.3f, bones missing %d, bones off %.3f", if wrong > 0.02 or bad > 0 or off > 0.02 then "CHECK" else "ok", name, wrong, bad, off))
		part.Parent = folder
	end
	folder.Parent = RS
end
for shell in shells do
	if not shell:FindFirstChildWhichIsA("BasePart", true) then shell:Destroy() end
end
table.sort(lines)
table.insert(lines, 1, string.format("WoundPieces: %d missing", missing))
local text = table.concat(lines, "\n")
print(text)
-- also on screen, over the 3D view: the Output window is often closed on this PC. Destroy CoreGui.PiecesOut when read.
local CoreGui = game:GetService("CoreGui")
local gui = CoreGui:FindFirstChild("PiecesOut") or Instance.new("ScreenGui")
gui.Name = "PiecesOut"
local label = gui:FindFirstChild("L") or Instance.new("TextLabel")
label.Name = "L"
label.Size = UDim2.fromOffset(620, 260)
label.Position = UDim2.fromOffset(10, 330)
label.TextSize = 15
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextYAlignment = Enum.TextYAlignment.Top
label.Text = text
label.Parent = gui
gui.Parent = CoreGui
return text

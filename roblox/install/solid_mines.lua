-- Elysium mines, step 3: the unseen ground and walls one stands on. Run in Studio (Edit mode) after arrange_mines.lua. Safe to run again.
-- Asks for mines_solid.json (made by tools/mines/collide.py and build.py): triangles become pairs of wedges behind the rock, beams and stones boxes.
local ServerStorage, HttpService = game:GetService("ServerStorage"), game:GetService("HttpService")
local text = _G.MINES_SOLID or game:GetService("StudioService"):PromptImportFileAsync({ "json" }):GetBinaryContents()
local MATERIAL = { Floor = "Ground", Turf = "Grass", Timber = "Wood", Bark = "Wood", Root = "Wood", Bronze = "Metal", LeadBar = "Metal", GreatSeam = "Metal", Brick = "Brick", Stone = "Slate", OldStone = "Slate", Crystal = "Glass", CrystalGlow = "Glass", CoalFace = "Slate" }
local THICK = 1.2

local function make(class, surface, name, home)
	local p = Instance.new(class)
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, true, false, true
	p.Transparency, p.CastShadow = 1, false
	p.Material = (Enum.Material :: any)[MATERIAL[surface] or "Rock"]
	p.Parent = home
	return p
end

-- a part of a moving piece goes with it and is solid when the piece is
local function mark(p, piece)
	p:SetAttribute("Unseen", true)
	p:SetAttribute("Clear", 1)
	p:SetAttribute("Solid", piece and true or nil)
end

-- one triangle, its face towards the open side, as two wedges behind it
local function lay(surface, a, b, c, home, piece)
	local out = (b - a):Cross(c - a)
	if out.Magnitude < 0.02 then return 0 end
	out = out.Unit
	local ab, bc, ca = (b - a).Magnitude, (c - b).Magnitude, (a - c).Magnitude
	if bc >= ab and bc >= ca then a, b, c = b, c, a elseif ca >= ab and ca >= bc then a, b, c = c, a, b end -- a-b is the longest side now
	local along = (b - a).Unit
	local foot = a + along * (c - a):Dot(along)
	local high = (c - foot).Magnitude
	if high < 0.05 then return 0 end
	local up, back, n = (c - foot).Unit, out * (THICK / 2), 0
	for _, q in { { a, foot, -along }, { b, foot, along } } do -- the wedge slopes down from its back (+z) to its front
		local long = (q[1] - q[2]).Magnitude
		if long > 0.05 then
			local z = -q[3]
			local p = make("WedgePart", surface, piece or "Ground", home)
			p.Size = Vector3.new(THICK, high, long)
			p.CFrame = CFrame.fromMatrix((q[1] + q[2]) / 2 + up * (high / 2) - back, up:Cross(z), up, z)
			if piece then mark(p, true) end
			n += 1
		end
	end
	return n
end

for site, d in HttpService:JSONDecode(text) do
	local model = ServerStorage.MineModels:FindFirstChild(site)
	if not model then
		print("[mines] " .. site .. " has no model yet")
		continue
	end
	for _, x in model:GetDescendants() do
		if x:GetAttribute("Unseen") then x.Parent = nil end
	end
	local home = Instance.new("Folder")
	home.Name = "Solid"
	home:SetAttribute("Unseen", true)
	local n, boxes = 0, 0
	for i, t in d.tris do
		local piece = t[11] and t[11] ~= "" and model.Pieces:FindFirstChild(t[11]) or nil
		n += lay(t[1], Vector3.new(t[2], t[3], t[4]), Vector3.new(t[5], t[6], t[7]), Vector3.new(t[8], t[9], t[10]), piece or home, piece and t[12])
		if i % 1000 == 0 then task.wait() end
	end
	for _, b in d.boxes do
		local piece = b[2] ~= "" and model.Pieces:FindFirstChild(b[2]) or nil
		local p = make("Part", b[1], b[3], b[3]:sub(1, 4) == "Step" and model or piece or home)
		p.Size = Vector3.new(b[16], b[17], b[18])
		p.CFrame = CFrame.new(b[4], b[5], b[6], b[7], b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15])
		mark(p, piece ~= nil)
		boxes += 1
	end
	home.Parent = model
	print(("[mines] %s: %d wedges, %d boxes"):format(site, n, boxes))
	task.wait()
end

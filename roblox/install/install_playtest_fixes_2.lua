-- Elysium: PlaytestFix installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[PlaytestFixInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(PATCHES, { path = 'ReplicatedStorage.TraverseData', hunks = { { [=[
	-- server (which sees the tree at rest, not swaying) finds it inside.
	Trees = { Tag = "WindTree", Height = 0.72, AimCone = 0.06, WideCone = 0.22, MinHeight = 8, Inset = 0.6, MaxChecked = 400 },
	-- Finding a hold when you are not looking at one: rays ahead and up, the highest hold ahead wins.
]=], [=[
	-- server (which sees the tree at rest, not swaying) finds it inside.
	-- Folders: forest folders under workspace.ElysiumMap whose children are trees (models or lone parts) even untagged.
	Trees = { Tag = "WindTree", Folders = { "ForestPilot", "Forest", "Nature" }, Height = 0.72, AimCone = 0.06, WideCone = 0.22, MinHeight = 8, Inset = 0.6, MaxChecked = 400 },
	-- Finding a hold when you are not looking at one: rays ahead and up, the highest hold ahead wins.
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Grapple', hunks = { { [=[
	local checked = 0
	for _, tree in CollectionService:GetTagged(TREES.Tag) do
		if tree:IsA("Model") and tree:IsDescendantOf(workspace) then
			local base = tree:GetPivot().Position
			local flatGap = (base - root.Position) * Vector3.new(1, 0, 1)
			if flatGap.Magnitude <= GRAPPLE.Range then
				checked += 1
				if checked > TREES.MaxChecked then break end
				local box, size = tree:GetBoundingBox()
				local spot = box.Position + UP * (size.Y * (TREES.Height - 0.5))
				local off = 1 - (spot - origin).Unit:Dot(look)
				if off < bestOff and spot.Y - root.Position.Y >= TREES.MinHeight then
					-- the anchored part of the tree nearest to that spot holds the hook
					local holder: BasePart? = nil
					local holderGap = math.huge
					for _, part in tree:GetDescendants() do
						if part:IsA("BasePart") and part.Anchored and not CollectionService:HasTag(part, GRAPPLE.NeverTag) then
							local gap = (intoBox(part, spot, 0) - spot).Magnitude
							if gap < holderGap then holder, holderGap = part, gap end
						end
					end
					if holder then
						local point = intoBox(holder, spot, TREES.Inset)
						local distance = (point - root.Position).Magnitude
						if distance <= GRAPPLE.Range and distance >= GRAPPLE.MinRange then
							best, bestPoint, bestOff = holder, point, off
						end
					end
				end
			end
]=], [=[
	local checked = 0
	-- one tree: a Model (its anchored part nearest the spot holds) or a lone part (it holds itself)
	local function consider(tree: Instance)
		local isModel = tree:IsA("Model")
		if not (isModel or tree:IsA("BasePart")) or not tree:IsDescendantOf(workspace) then return end
		local base = if isModel then (tree :: Model):GetPivot().Position else (tree :: BasePart).Position
		local flatGap = (base - root.Position) * Vector3.new(1, 0, 1)
		if flatGap.Magnitude > GRAPPLE.Range then return end
		checked += 1
		local box: CFrame, size: Vector3
		if isModel then
			box, size = (tree :: Model):GetBoundingBox()
		else
			box, size = (tree :: BasePart).CFrame, (tree :: BasePart).Size
		end
		local spot = box.Position + UP * (size.Y * (TREES.Height - 0.5))
		local off = 1 - (spot - origin).Unit:Dot(look)
		if off >= bestOff or spot.Y - root.Position.Y < TREES.MinHeight then return end
		local holder: BasePart? = nil
		if isModel then
			local holderGap = math.huge
			for _, part in tree:GetDescendants() do
				if part:IsA("BasePart") and part.Anchored and not CollectionService:HasTag(part, GRAPPLE.NeverTag) then
					local gap = (intoBox(part, spot, 0) - spot).Magnitude
					if gap < holderGap then holder, holderGap = part, gap end
				end
			end
		elseif (tree :: BasePart).Anchored and not CollectionService:HasTag(tree, GRAPPLE.NeverTag) then
			holder = tree :: BasePart
		end
		if holder then
			local point = intoBox(holder, spot, TREES.Inset)
			local distance = (point - root.Position).Magnitude
			if distance <= GRAPPLE.Range and distance >= GRAPPLE.MinRange then
				best, bestPoint, bestOff = holder, point, off
			end
		end
	end
	for _, tree in CollectionService:GetTagged(TREES.Tag) do
		if checked >= TREES.MaxChecked then break end
		consider(tree)
	end
	-- forests whose trees carry no tag: the children of the map's forest folders
	local map = workspace:FindFirstChild("ElysiumMap")
	for _, name in TREES.Folders do
		local forest = map and map:FindFirstChild(name)
		if forest then
			for _, tree in forest:GetChildren() do
				if checked >= TREES.MaxChecked then break end
				consider(tree)
			end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.GrassSystem', hunks = { { [=[
rayParams.IgnoreWater = true
local started = false
]=], [=[
rayParams.IgnoreWater = true
-- leaves, crowns and other walk-through decoration do not hide the ground under them (map parts became
-- queryable on Dec 17 so the sun can be hidden by them); roofs and floors still do
rayParams.RespectCanCollide = true
local started = false
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("PlaytestFixInstallBackup") or Instance.new("Folder")
backup.Name = "PlaytestFixInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("PlaytestFixInstallReport") or Instance.new("StringValue")
rv.Name = "PlaytestFixInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[PlaytestFixInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


-- Shared by install_sea.lua and undo_sea.lua (pasted in by build.py). UNDO is set by build.py.
local RS = game:GetService("ReplicatedStorage")
local SP = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local PLACES = { ReplicatedStorage = RS, ServerScriptService = game:GetService("ServerScriptService"), StarterPlayerScripts = SP }
local log = {}

-- 1. check every line we hang on to before anything changes
local missing = {}
for _, p in PATCHES do
	local s = PLACES[p.place]:FindFirstChild(p.name)
	local src = s and s.Source or ""
	local done = string.find(src, p.put, 1, true) ~= nil
	if not done and not UNDO then
		local a, b = string.find(src, p.find, 1, true)
		local head = string.match(p.put, "^%s*([^\n]+)\n.*%S") -- the first of several lines: there already, so an older sea wrote them
		if head and string.find(src, head, 1, true) then
			table.insert(missing, p.name .. ": holds the lines of another version of the sea; use update_sea_playtest.lua: " .. p.label)
		elseif not a then
			table.insert(missing, p.name .. ": " .. p.label)
		elseif string.find(src, p.find, b + 1, true) then
			table.insert(missing, p.name .. ": found twice: " .. p.label)
		end
	end
end
if #missing > 0 then
	error("Nothing was changed. These scripts look different from what the installer knows:\n" .. table.concat(missing, "\n"))
end

-- 2. scripts of the sea itself
for _, m in MODULES do
	local parent = PLACES[m.place]
	local s = parent:FindFirstChild(m.name)
	if UNDO then
		if s and s:GetAttribute("ElysiumSea") then
			s:Destroy()
		end
	else
		if s and s.ClassName ~= m.class then
			s:Destroy()
			s = nil
		end
		s = s or Instance.new(m.class)
		s.Name = m.name
		s.Source = m.source
		s:SetAttribute("ElysiumSea", true)
		s.Parent = parent
	end
end
table.insert(log, (UNDO and "removed " or "installed ") .. #MODULES .. " sea scripts")

-- 3. the few lines in other systems' scripts
for i = 1, #PATCHES do
	local p = PATCHES[UNDO and #PATCHES + 1 - i or i]
	local s = PLACES[p.place]:FindFirstChild(p.name)
	local src = s and s.Source or ""
	local a, b = string.find(src, p.put, 1, true)
	if UNDO then
		if a then
			s.Source = string.sub(src, 1, a - 1) .. (p.how == "replace" and p.find or "") .. string.sub(src, b + 1)
			table.insert(log, "taken out: " .. p.name .. ", " .. p.label)
		end
	elseif not a then
		a, b = string.find(src, p.find, 1, true)
		if p.how == "before" then
			s.Source = string.sub(src, 1, a - 1) .. p.put .. string.sub(src, a)
		elseif p.how == "after" then
			local line = string.find(src, "\n", b, true) or #src
			s.Source = string.sub(src, 1, line) .. p.put .. string.sub(src, line + 1)
		else
			s.Source = string.sub(src, 1, a - 1) .. p.put .. string.sub(src, b + 1)
		end
		table.insert(log, "changed: " .. p.name .. ", " .. p.label)
	end
end

-- 4. the old Terrain water leaves the open sea (rivers, lakes and the city copies keep theirs)
local folder = Instance.new("Folder")
for _, m in MODULES do -- fresh copies: the command bar remembers old ones
	if m.place == "ReplicatedStorage" then
		local c = Instance.new("ModuleScript")
		c.Name, c.Source, c.Parent = m.name, m.source, folder
	end
end
local Sea = require(folder.Sea)
local T = workspace.Terrain
local WATER, AIR = Enum.Material.Water, Enum.Material.Air
local FROM, TO, BLOCK, CELL = Vector3.new(-19456, 0, -14848), Vector3.new(19456, 0, 21504), 256, 32
local blocks, cells = 0, 0
local function swap(x, z, size)
	-- top of the old sheet is 0; on the way back only what lies under it is filled
	local region = Region3.new(Vector3.new(x, -64, z), Vector3.new(x + size, UNDO and 0 or 4, z + size))
	T:ReplaceMaterial(region, 4, UNDO and AIR or WATER, UNDO and WATER or AIR)
end
local function riverAbove(x, z, size)
	local mats = T:ReadVoxels(Region3.new(Vector3.new(x, 4, z), Vector3.new(x + size, 44, z + size)), 4)
	for i = 1, mats.Size.X do
		for j = 1, mats.Size.Y do
			for k = 1, mats.Size.Z do
				if mats[i][j][k] == WATER then
					return true
				end
			end
		end
	end
	return false
end
local clock = os.clock()
for x = FROM.X, TO.X - BLOCK, BLOCK do
	for z = FROM.Z, TO.Z - BLOCK, BLOCK do
		local mid = BLOCK / 2
		if Sea.shore(x + mid, z + mid) > 300 and Sea.covers(x, z) and Sea.covers(x + BLOCK, z) and Sea.covers(x, z + BLOCK) and Sea.covers(x + BLOCK, z + BLOCK) then
			swap(x, z, BLOCK)
			blocks += 1
		else
			for cx = x, x + BLOCK - CELL, CELL do
				for cz = z, z + BLOCK - CELL, CELL do
					if Sea.covers(cx + CELL / 2, cz + CELL / 2) and not riverAbove(cx, cz, CELL) then
						swap(cx, cz, CELL)
						cells += 1
					end
				end
			end
		end
		if os.clock() - clock > 0.5 then
			task.wait()
			clock = os.clock()
		end
	end
end
folder:Destroy()
table.insert(log, ("Terrain water %s: %d large blocks, %d small ones"):format(UNDO and "put back" or "taken out", blocks, cells))
print("[ElysiumSea]\n" .. table.concat(log, "\n"))
return table.concat(log, "\n")

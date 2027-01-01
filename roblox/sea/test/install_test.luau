-- Runs install_sea.lua, runs it twice, then undo_sea.lua, against exported scripts in a stand-in for Studio.
-- Built and started by install_test.sh; `files` maps "Place.Name" to a script's text.
return function(files: { [string]: string }, install: () -> any, undo: () -> any, env: any)
	local before = table.clone(files)
	local tree: { [string]: any } = {}
	local function node(name, class)
		local n: any = { Name = name, ClassName = class, kids = {}, attr = {} }
		function n:FindFirstChild(k) return self.kids[k] end
		function n:WaitForChild(k) return self.kids[k] end
		function n:SetAttribute(k, v) self.attr[k] = v end
		function n:GetAttribute(k) return self.attr[k] end
		function n:Destroy() if self.up then self.up.kids[self.Name] = nil end end
		return setmetatable({}, {
			__index = function(_, k) return if n[k] ~= nil then n[k] else n.kids[k] end,
			__newindex = function(p, k, v)
				if k == "Parent" then n.up = v v.kids[n.Name] = p else n[k] = v end
			end,
		})
	end
	for _, place in { "ReplicatedStorage", "ServerScriptService", "StarterPlayerScripts" } do tree[place] = node(place, "Folder") end
	for key, text in files do
		local place, name = string.match(key, "^(%w+)%.(%w+)$")
		local s = node(name, "ModuleScript")
		s.Source = text
		s.Parent = tree[place :: string]
	end
	tree.StarterPlayer = node("StarterPlayer", "Folder")
	tree.StarterPlayerScripts.Parent = tree.StarterPlayer
	local swaps = 0
	env.game = { GetService = function(_, n) return tree[n] end }
	env.Instance = { new = function(c) return node(c, c) end }
	env.Enum = { Material = { Water = "Water", Air = "Air" } }
	env.Vector3 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
	env.Region3 = { new = function(a, b) return { a, b } end }
	env.workspace = { Terrain = {
		ReplaceMaterial = function() swaps += 1 end,
		ReadVoxels = function() return { Size = { X = 0, Y = 0, Z = 0 } } end,
	} }
	env.task = { wait = function() end }
	env.print = function() end
	local function text(key) local p, n = string.match(key, "^(%w+)%.(%w+)$") return tree[p :: string].kids[n].Source end
	install()
	local first, n1 = {}, swaps
	for key in files do first[key] = text(key) assert(first[key] ~= before[key], key .. " was not changed") end
	assert(tree.ReplicatedStorage.kids.Sea and tree.ServerScriptService.kids.SeaServer and tree.StarterPlayerScripts.kids.SeaClient)
	install()
	for key in files do assert(text(key) == first[key], key .. " changed again the second time") end
	undo()
	for key in files do assert(text(key) == before[key], key .. " did not come back as it was") end
	assert(not tree.ReplicatedStorage.kids.Sea and not tree.ServerScriptService.kids.SeaServer)
	assert(swaps == n1 * 3 and n1 > 0)
	print("installer: in, twice in, out again: every script back to the letter; water pieces per run:", n1)
end

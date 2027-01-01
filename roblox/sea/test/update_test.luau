-- Runs update_sea_playtest.lua against the playtest's scripts in a stand-in for Studio: in, twice in, a strange script, out again.
-- Built and started by update_test.sh; `files` maps "Place.Name" to a script's text.
return function(files: { [string]: string }, update: () -> any, undo: () -> any, env: any)
	local tree: { [string]: any } = {}
	local tags: { [any]: boolean } = {}
	local function node(name, class)
		local n: any = { Name = name, ClassName = class, kids = {}, attr = {} }
		local me: any = {}
		function n:FindFirstChild(k) for kid in n.kids do if kid.Name == k then return kid end end return nil end
		function n:FindFirstChildOfClass() return nil end
		function n:WaitForChild(k) return me:FindFirstChild(k) end
		function n:GetDescendants()
			local out = {}
			for kid in n.kids do table.insert(out, kid) for _, k in kid:GetDescendants() do table.insert(out, k) end end
			return out
		end
		function n:ClearAllChildren() table.clear(n.kids) end
		function n:IsA(c) return c == class or c == "BaseScript" and (class == "Script" or class == "LocalScript") end
		function n:SetAttribute(k, v) n.attr[k] = v end
		function n:GetAttribute(k) return n.attr[k] end
		function n:AddTag() tags[me] = true end
		function n:RemoveTag() tags[me] = nil end
		function n:Clone() local c = node(n.Name, class) c:SetAttribute("Landmark", n.attr.Landmark) return c end
		function n:Destroy() if n.up then n.up.kids[me] = nil end n.up = nil end
		return setmetatable(me, {
			__index = function(_, k) return n[k] end,
			__newindex = function(_, k, v)
				if k == "Parent" then
					if n.up then n.up.kids[me] = nil end
					n.up = v
					v.kids[me] = true
				else n[k] = v end
			end,
		})
	end
	for _, place in { "ReplicatedStorage", "ServerScriptService", "StarterPlayerScripts", "ServerStorage", "StarterPlayer" } do tree[place] = node(place, "Folder") end
	tree.StarterPlayerScripts.Parent = tree.StarterPlayer
	local KIND = { SeaServer = "Script", SeaClient = "LocalScript" }
	for key, text in files do
		local place, name = string.match(key, "^(%w+)%.(%w+)$")
		local s = node(name, KIND[name :: string] or "ModuleScript")
		s.Source, s.Parent = text, tree[place :: string]
	end
	local map, town = node("ElysiumMap", "Folder"), node("SirensEndNew", "Folder")
	local ws = node("Workspace", "Workspace")
	map.Parent, town.Parent = ws, map
	for _, name in { "rib1__bone", "rib1__bone", "skull__bone", "house" } do node(name, "MeshPart").Parent = town end
	tree.CollectionService = { GetTagged = function() local out = {} for part in tags do table.insert(out, part) end return out end }
	env.game = { GetService = function(_, n) return tree[n] end }
	env.Instance = { new = function(c) return node(c, c) end }
	env.workspace, env.print = ws, function() end
	local function shot(): { [string]: string }
		local out = {}
		for _, place in { "ReplicatedStorage", "ServerScriptService", "StarterPlayerScripts" } do
			for kid in tree[place].kids do
				if kid.Source then
					assert(not out[place .. "." .. kid.Name], kid.Name .. " is there twice")
					assert(kid.Enabled ~= false, kid.Name .. " is switched off")
					out[place .. "." .. kid.Name] = kid.Source
				end
			end
		end
		return out
	end
	local function same(a, b, what)
		for k, v in a do assert(b[k] == v, `{k} {what}`) end
		for k in b do assert(a[k], `{k} {what}`) end
	end
	local before = shot()
	local clock = tree.ReplicatedStorage:FindFirstChild("SeaClock")
	local old = clock.Source
	clock.Source = old .. "\n-- somebody was here"
	local strange = shot()
	assert(not pcall(update), "it writes over a script somebody has changed")
	same(strange, shot(), "changed though the update refused")
	clock.Source = string.gsub(old, "\n", "\r\n") -- Studio may hand back other line ends
	update()
	clock.Source = old
	local after = shot()
	assert(after["StarterPlayerScripts.SeaSwim"] == before["StarterPlayerScripts.SeaSwim"], "the diving thread's SeaSwim is gone")
	assert(after["StarterPlayerScripts.SeaCoast"] and after["ServerScriptService.SeaFocus"])
	assert(after["StarterPlayerScripts.SeaRender"] ~= before["StarterPlayerScripts.SeaRender"])
	for key, text in before do
		if not string.find(key, "%.Sea") then assert(after[key] == text, key .. " is not the sea's") end
	end
	assert(#tree.ReplicatedStorage:FindFirstChild("CoastLandmarks"):GetDescendants() == 3, "landmarks")
	update()
	same(after, shot(), "changed the second time")
	assert(#tree.ReplicatedStorage:FindFirstChild("CoastLandmarks"):GetDescendants() == 3, "landmarks twice")
	undo()
	same(before, shot(), "did not come back")
	assert(next(tags) == nil and not tree.ServerStorage:FindFirstChild("SeaBefore_1jan") and not tree.ReplicatedStorage:FindFirstChild("CoastLandmarks"))
	print("update: refuses a changed script, in, twice in, out again: every script back to the letter")
end

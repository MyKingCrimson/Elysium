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
		function n:GetChildren() local out = {} for kid in n.kids do table.insert(out, kid) end return out end
		function n:GetDescendants()
			local out = {}
			for kid in n.kids do table.insert(out, kid) for _, k in kid:GetDescendants() do table.insert(out, k) end end
			return out
		end
		function n:ClearAllChildren() table.clear(n.kids) end
		function n:IsA(c) return c == class or c == "BasePart" and (class == "Part" or class == "MeshPart") or c == "BaseScript" and (class == "Script" or class == "LocalScript") end
		function n:SetAttribute(k, v) n.attr[k] = v end
		function n:GetAttribute(k) return n.attr[k] end
		function n:AddTag() tags[me] = true end
		function n:RemoveTag() tags[me] = nil end
		function n:Clone() local c = node(n.Name, class) c:SetAttribute("Landmark", n.attr.Landmark) return c end
		function n:Destroy() if n.up then n.up.kids[me] = nil end n.up = nil end
		return setmetatable(me, {
			__index = function(_, k) return if n[k] ~= nil then n[k] elseif k == "Parent" then n.up else n:FindFirstChild(k) end,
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
	local KIND = { SeaServer = "Script", SeaClient = "LocalScript", BelowClient = "LocalScript" }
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
	for _, name in { "NLA_Water20_0_6", "NLA_Water20_1_7", "FarWater", "FarWater" } do node(name, "MeshPart").Parent = map end
	local diving = node("Diving", "Folder")
	diving.Parent = tree.ReplicatedStorage
	local inner = node("InnerWater", "ModuleScript")
	inner.Source, inner.Parent = "return nil", diving
	-- the engine's water, as square studs taken out and put back by height
	local flow: { [number]: number } = {}
	env.Enum = { Material = { Water = "Water", Air = "Air" } }
	env.Vector3 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
	env.Region3 = { new = function(a, b) return { a = a, b = b } end }
	env.task = { wait = function() end }
	ws.Terrain = { ReplaceMaterial = function(_, region, size, from, to)
		local a, b = region.a, region.b
		assert(size == 4 and a.X < b.X and a.Z < b.Z and a.Y < b.Y and a.X % 4 == 0 and a.Z % 4 == 0 and b.X - a.X <= 512 and b.Z - a.Z <= 512, "region")
		flow[b.Y] = (flow[b.Y] or 0) + (b.X - a.X) * (b.Z - a.Z) * (if from == "Water" and to == "Air" then -1 else 1)
	end }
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
	assert(not pcall(update), "it goes in before the divers know the seas below")
	same(before, shot(), "changed though the update refused")
	assert(next(flow) == nil, "the engine's water was touched though the update refused")
	inner.Source = "return Sea.at"
	local clock = tree.ReplicatedStorage:FindFirstChild("SeaClock")
	local old = clock.Source
	clock.Source = old .. "\n-- somebody was here"
	local strange = shot()
	assert(not pcall(update), "it writes over a script somebody has changed")
	same(strange, shot(), "changed though the update refused")
	clock.Source = string.gsub(old, "\n", "\r\n") -- Studio may hand back other line ends
	local render = tree.StarterPlayerScripts:FindFirstChild("SeaRender") -- the mines' installer may have been here first
	local plainRender = render.Source
	local a, b = string.find(string.gsub(plainRender, "\r\n", "\n"), "nearest > REST.Asleep then", 1, true)
	local text = string.gsub(plainRender, "\r\n", "\n")
	render.Source = string.sub(text, 1, a - 1) .. 'nearest > REST.Asleep or folder:GetAttribute("Unseen") then' .. string.sub(text, b + 1)
	update()
	clock.Source, render.Source = old, plainRender
	local after = shot()
	assert(after["StarterPlayerScripts.SeaSwim"] == before["StarterPlayerScripts.SeaSwim"], "the diving thread's SeaSwim is gone")
	assert(after["StarterPlayerScripts.SeaCoast"] and after["ServerScriptService.SeaFocus"])
	assert(after["StarterPlayerScripts.SeaRender"] ~= before["StarterPlayerScripts.SeaRender"])
	for key, text in before do
		if string.find(key, "ElysiumTheme") then
			assert(string.find(after[key], "\tBelow = {", 1, true) and string.find(after[key], "\tunder = {", 1, true), "colours")
		elseif string.find(key, "BelowClient") then
			assert(not string.find(after[key], "WaterColor", 1, true) and not string.find(after[key], "waters", 1, true) and not string.find(after[key], "`floor", 1, true), "old water in BelowClient")
			assert(string.find(after[key], "`lid", 1, true) and string.find(after[key], "hide(terrain", 1, true), "too much taken out of BelowClient")
		elseif string.find(key, "BelowAir") then
			assert(string.find(after[key], "sea + 1.3, lamp.Z", 1, true), "lamp light still lies in the waves")
		elseif string.find(key, "WaterSystem") or string.find(key, "WineWater") then
			assert(after[key] ~= text and not string.find(after[key], "58, 6, 18", 1, true) and not string.find(after[key], "5A1A22", 1, true), "the river still reads as blood")
		elseif not string.find(key, "%.Sea") then assert(after[key] == text, key .. " is not the sea's") end
	end
	assert(#tree.ReplicatedStorage:FindFirstChild("CoastLandmarks"):GetDescendants() == 3, "landmarks")
	assert(flow[0] < -82.0e6 and flow[0] > -82.2e6 and flow[-3000] == -55772864 and flow[-6400] == -28195200, "the engine's water")
	local function plates() local n = 0 for _, kid in map:GetChildren() do if string.find(kid.Name, "Water") then n += 1 end end return n end
	assert(plates() == 1, "old plates")
	update()
	same(after, shot(), "changed the second time")
	assert(not after["StarterPlayerScripts.SeaMesh"], "the ships' bow water would wake up")
	assert(#tree.ReplicatedStorage:FindFirstChild("CoastLandmarks"):GetDescendants() == 3, "landmarks twice")
	table.clear(flow)
	undo()
	same(before, shot(), "did not come back")
	assert(flow[-3000] == 55772864 and plates() == 4, "the old water did not come back")
	assert(next(tags) == nil and not tree.ServerStorage:FindFirstChild("SeaBefore_1jan") and not tree.ReplicatedStorage:FindFirstChild("CoastLandmarks"))
	print("update: refuses a changed script, in, twice in, out again: every script back to the letter")
end

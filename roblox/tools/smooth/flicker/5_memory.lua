-- Memory by kind. Looks only, answers at once (a hitch of up to a second). Run the same file at every point of the list in README.md: EDIT mode, SERVER in Play, CLIENT in Play.
-- In Studio the edit window, the server and the client live in one program, so a total there is never what a player's machine needs: only the differences, and what this client HOLDS, say something.
local Stats, Run = game:GetService("Stats"), game:GetService("RunService")
local out = {}
local function say(...) table.insert(out, string.format(...)) end
local cam = workspace.CurrentCamera
local at = if cam then cam.CFrame.Position else Vector3.zero
say("%s | camera %d, %d, %d | total %.0f MB | Lua here %.0f MB", if not Run:IsRunning() then "EDIT" elseif Run:IsServer() then "SERVER" else "CLIENT", at.X, at.Y, at.Z, Stats:GetTotalMemoryUsageMb(), gcinfo() / 1024)
local tags = {}
for _, tag in Enum.DeveloperMemoryTag:GetEnumItems() do
	local ok, mb = pcall(Stats.GetMemoryUsageMbForTag, Stats, tag)
	if ok and mb > 0.5 then table.insert(tags, { tag.Name, mb }) end
end
table.sort(tags, function(a, b) return a[2] > b[2] end)
local words, known = {}, 0
for _, t in tags do
	known += t[2]
	table.insert(words, string.format("%s %.0f", t[1], t[2]))
end
say("by kind, MB: %s | together %.0f", table.concat(words, ", "), known)

-- what this side holds: places, classes, and how many different meshes and pictures they name
local PICTURES = { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" }
for _, name in { "Workspace", "ReplicatedStorage", "ServerStorage", "MaterialService" } do
	local ok, home = pcall(game.GetService, game, name)
	if not ok then continue end
	local n, parts, bones, meshes, pictures, nm, np = 0, 0, 0, {}, {}, 0, 0
	local function picture(id: any)
		if type(id) == "string" and id ~= "" and not pictures[id] then pictures[id] = true np += 1 end
	end
	local tops: { [string]: number } = {}
	for _, top in home:GetChildren() do
		local key = if top.Name == "ElysiumMap" then nil else top.Name
		for _, d in top:GetDescendants() do
			n += 1
			if key then tops[key] = (tops[key] or 0) + 1 end
			if d:IsA("BasePart") then
				parts += 1
				if d:IsA("MeshPart") then
					local id = d.MeshId
					if id ~= "" and not meshes[id] then meshes[id] = true nm += 1 end
					picture(d.TextureID)
				end
			elseif d:IsA("SurfaceAppearance") or d:IsA("MaterialVariant") then
				for _, p in PICTURES do
					local fine, id = pcall(function() return (d :: any)[p] end)
					if fine then picture(id) end
				end
			elseif d:IsA("Decal") then
				picture(d.Texture)
			elseif d:IsA("Bone") then
				bones += 1
			end
		end
		if not key then
			for _, group in top:GetChildren() do tops["map " .. group.Name] = #group:GetDescendants() end
		end
	end
	local list = {}
	for k, v in tops do table.insert(list, { k, v }) end
	table.sort(list, function(a, b) return a[2] > b[2] end)
	local big = {}
	for i = 1, math.min(#list, 10) do table.insert(big, list[i][1] .. " " .. list[i][2]) end
	say("%s: %d things, %d parts, %d bones, %d different meshes, %d different pictures | most: %s", name, n, parts, bones, nm, np, table.concat(big, ", "))
end
return table.concat(out, "\n")

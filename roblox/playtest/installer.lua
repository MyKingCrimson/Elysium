-- Purpose: F2 tabs Travel and Stats, the free mouse in menus and the green vineyard rows. Built by build.mjs, edit installer.lua and src/ instead.
-- Command bar, Edit mode. Safe to run twice. It looks at every line it hangs on to first and changes nothing if one is missing.
-- Run it after the other installers that add F2 tabs; ships may come before or after. Needs weapon mastery (Skills.SkillConfig.Mastery).
local UNDO = false -- true takes everything out again

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerScripts = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")

local MODULES = {
	{ parent = ServerScriptService, name = "TravelService", class = "ModuleScript", source = __TravelService.lua__ },
	{ parent = PlayerScripts, name = "MenuMouse", class = "LocalScript", source = __MenuMouse.client.lua__ },
}
-- find must stand exactly once in the script; put replaces it
local PATCHES = {
	{ script = "SkillService", mark = "function S.setWeaponXP(", find = "-- set XP directly (admin / tests)\n", before = __weapon_xp.lua__ },
	{ script = "AdminServer", mark = "-- [ElysiumStats] ", find = "local lastCall = {}\nlocal function invoke(", before = __admin_server.lua__ },
	{ script = "AdminClient", mark = "Size = UDim2.new(1, -48, 0, 72) }, window) -- [ElysiumTravel]", find = "Size = UDim2.new(1, -48, 0, 34) }, window)\n", put = "Size = UDim2.new(1, -48, 0, 72) }, window) -- [ElysiumTravel] two rows of tabs\n" },
	{ script = "AdminClient", mark = "FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)", find = "FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)", put = "FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)" },
	{ script = "AdminClient", mark = "UDim2.fromOffset(24, 168), Size = UDim2.new(1, -48, 1, -218)", find = "UDim2.fromOffset(24, 130), Size = UDim2.new(1, -48, 1, -180)", put = "UDim2.fromOffset(24, 168), Size = UDim2.new(1, -48, 1, -218)" },
	{ script = "AdminClient", mark = "-- [ElysiumStats] ", find = "\tshowTab(\"Items\")\n\tbuilt = true\n", before = __admin_client.lua__ },
}

local function find(name)
	for _, place in ipairs({ ServerScriptService, PlayerScripts, ReplicatedStorage, game:GetService("StarterPlayer"), game:GetService("StarterGui") }) do
		for _, d in ipairs(place:GetDescendants()) do
			if d:IsA("LuaSourceContainer") and d.Name == name then return d end
		end
	end
	return nil
end
local function count(text, piece)
	local n, at = 0, 1
	while true do
		local a, b = string.find(text, piece, at, true)
		if not a then return n end
		n, at = n + 1, b + 1
	end
end
local function swap(text, from, to)
	local a, b = string.find(text, from, 1, true)
	return string.sub(text, 1, a - 1) .. to .. string.sub(text, b + 1)
end

-- 1. look at everything first
local new, faults, done = {}, {}, 0
for _, p in ipairs(PATCHES) do
	local s = find(p.script)
	if not s then
		table.insert(faults, p.script .. " is not in this place")
	else
		local text = new[s] or string.gsub(s.Source, "\r", "")
		local put = p.put or (p.before .. p.find)
		if UNDO then
			if count(text, put) == 1 then text = swap(text, put, p.find) done += 1 end
		elseif count(text, p.mark) == 0 then
			local n = count(text, p.find)
			if n == 1 then
				text = swap(text, p.find, put)
				done += 1
			else
				table.insert(faults, ("%s: this line stands %d times instead of once: %s"):format(p.script, n, string.sub(p.find, 1, 60)))
			end
		end
		new[s] = text
	end
end
local skills = ReplicatedStorage:FindFirstChild("Skills")
local config = skills and skills:FindFirstChild("SkillConfig")
if not UNDO and not (config and string.find(config.Source, "Mastery", 1, true)) then
	table.insert(faults, "SkillConfig has no weapon mastery: install the skills first")
end
if #faults > 0 then
	error("[PlaytestTools] nothing changed:\n" .. table.concat(faults, "\n"), 0)
end

-- 2. change
for s, text in pairs(new) do
	if s.Source ~= text then s.Source = text end
end
for _, m in ipairs(MODULES) do
	local s = m.parent:FindFirstChild(m.name)
	if UNDO then
		if s then s.Parent = nil end
	else
		s = s or Instance.new(m.class)
		s.Name, s.Source = m.name, m.source
		s.Parent = m.parent
	end
end

-- 3. The vineyard rows near Vessina carry their own dark greens in the mesh, so the part colour on top of them must be light.
local vines = 0
local map = workspace:FindFirstChild("ElysiumMap")
for _, d in ipairs(map and map:GetDescendants() or {}) do
	if d.Name == "VineRow2" and d:IsA("MeshPart") then
		local was = d:GetAttribute("VineWas")
		if UNDO and was then
			d.Color = was
			d:SetAttribute("VineWas", nil)
			vines += 1
		elseif not UNDO and not was then
			d:SetAttribute("VineWas", d.Color)
			d.Color = if d.Color.G > d.Color.R then Color3.fromRGB(255, 255, 225) else Color3.fromRGB(255, 222, 205)
			vines += 1
		end
	end
end
print(("[PlaytestTools] %s: %d changes in scripts, %d vine rows"):format(UNDO and "taken out" or "installed", done, vines))

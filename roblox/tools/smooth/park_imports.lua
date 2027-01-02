-- Elysium playtest: parks freshly imported models in ServerStorage, and brings them back just before their installer runs.
-- Why: most installers look for their models only in the workspace. They stay as they are; this moves the models instead.
-- Edit, Play stopped. MODE "check" only tells, "park" moves workspace -> ServerStorage, "back" moves them into the workspace again. SET = one name of SETS, or "all" (never "all" for "back").
-- Every import stays one thing of its own, directly under ServerStorage and never together in one folder: the installers throw the emptied import away, and a shared folder would take the others with it.
local MODE: string, SET: string = MODE or "check", SET or "all"
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "stopped, this file is not the playtest" end
if game:GetService("RunService"):IsRunning() then return "stopped, end Play first" end
local SS = game:GetService("ServerStorage")
local MARK = "ParkedImport" -- attribute on what is parked: the name of its set
-- set -> names its meshes have (patterns), and how many different ones there should be
local SETS: { [string]: { like: { string }, count: number } } = {
	leviathans = { like = { "^Lev_Shaqum_" }, count = 9 }, -- install_leviathan_living_shaqum.lua
	ceiling = { like = { "^Vault", "^Mark%a__Below_Vault1$" }, count = 122 }, -- 18_living_roof.lua: 119 shapes and 3 marks
	winch = { like = { "^Mark%a__Below_Winch1$", "^Surf__" }, count = 0 }, -- 14_library_winch.lua: counts its own pieces
	hunting = { like = { "^Hunt_" }, count = 13 }, -- install_hunt_animals.lua
	wolves = { like = { "^Wolf_His", "^Wolf_Hers" }, count = 6 }, -- install_werewolves.lua
	amaria = { like = { "^Amaria_" }, count = 0 }, -- install_amaria_bodies.lua and install_amaria_signs.lua: count their own pieces
	drake = { like = { "^Drake_" }, count = 27 }, -- install_drake_body.lua
	wetskin = { like = { "^FieldKeeper_", "^Clinger%a*_%a+_Skin$", "^Cradle%a*_%a+_Skin$", "^Elder%a+_%a+_Skin$", "^Stooper_%a+_Skin$" }, count = 29 }, -- install_creatures_skin.lua: 6 pieces of the Keeper, 23 squares
	koboldcorner = { like = { "^KoboldSacks$", "^KoboldCloth$", "^KoboldStraw$", "^KoboldCrate$", "^KoboldSack$", "^KoboldCage$", "^KoboldScratches$" }, count = 7 }, -- install_kobold_corner.lua
}
-- Not here because they find their own in ServerStorage: weapons + camp, the trees and Arrendell (0-park-imports.lua). The two great ships: 2_setup_great_ships.lua.
if SET ~= "all" and not SETS[SET] then return "stopped, no set is called " .. SET end
if MODE ~= "check" and MODE ~= "park" and MODE ~= "back" then return "stopped, MODE is check, park or back" end
if MODE == "back" and SET == "all" then return "stopped, bring back one set at a time" end

local function bare(name: string): string return (string.gsub(name, "%.%d+$", "")) end -- the importer may add .001
-- what an import holds: name -> how often, and which set; nil if it is no import (the game's own things are folders or hold scripts)
local function read(top: Instance): (string?, { [string]: number })
	local names: { [string]: number } = {}
	if not (top:IsA("Model") or top:IsA("MeshPart")) then return nil, names end
	local all = top:GetDescendants()
	table.insert(all, top)
	for _, d in all do if d:IsA("LuaSourceContainer") or d:IsA("Humanoid") then return nil, names end end
	local set: string? = nil
	for id, s in SETS do
		for _, d in all do
			if not d:IsA("MeshPart") then continue end
			local n = bare(d.Name)
			for _, like in s.like do
				if string.find(n, like) then
					set, names[n] = id, (names[n] or 0) + 1
					break
				end
			end
		end
		if set then break end
	end
	return set, names
end

local from: Instance, to: Instance = if MODE == "back" then SS else workspace, if MODE == "back" then workspace else SS
local move: { Instance }, sets: { [string]: { [string]: number } }, here: { string } = {}, {}, {}
for _, place in { workspace :: Instance, SS } do
	for _, top in place:GetChildren() do
		if place == SS and top:GetAttribute(MARK) == nil then continue end
		local set, names = read(top)
		if not set or (SET ~= "all" and set ~= SET) then continue end
		sets[set] = sets[set] or {}
		for n, k in names do sets[set][n] = (sets[set][n] or 0) + k end
		table.insert(here, top:GetFullName())
		if place == from then table.insert(move, top) end
	end
end
local say, stop = {}, false
for id, got in sets do
	local n, twice = 0, {}
	for name, k in got do
		n += 1
		if k > 1 then table.insert(twice, name) end
	end
	local want = SETS[id].count
	table.insert(say, string.format("%s: %d shapes%s%s", id, n, if want > 0 and n ~= want then ", SHOULD BE " .. want else "", if #twice > 0 then ", THERE TWICE: " .. table.concat(twice, " ") else ""))
	stop = stop or #twice > 0
end
table.sort(say)
local report = (if #say == 0 then "no import found" else table.concat(say, "; ")) .. ". In: " .. table.concat(here, ", ")
if MODE == "check" then return report end
if stop then return "STOPPED, nothing moved: one import came in twice. " .. report end
for _, top in move do
	top:SetAttribute(MARK, if MODE == "park" then (read(top)) else nil)
	top.Parent = to
end
return string.format("%s %d imports. %s", if MODE == "park" then "parked" else "brought back", #move, report)

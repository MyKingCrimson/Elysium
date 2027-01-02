-- Elysium mines, step 1: the code of the seven refined mines. Run in Studio (Edit mode). Safe to run again. One undo step.
-- Then run install_mines_data.lua, and arrange_mines.lua once the models are imported.
-- Without models in ServerStorage.MineModels nothing changes in the game: every mine stays the old cave until its model is there.
-- Changes four older scripts at marked places, all or nothing. To undo everything: set UNDO = true and run again.
local UNDO = false
local FILES = {
--FILES--
}
local PATCHES = {
--PATCHES--
}
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer"):FindFirstChildOfClass("StarterPlayerScripts")
local PLACES = { ReplicatedStorage = RS, ServerScriptService = SSS, StarterPlayerScripts = SPS }

local function script(name)
	for _, at in ipairs({ SSS, RS, SPS, game:GetService("StarterGui") }) do
		local s = at and at:FindFirstChild(name, true)
		if s and s:IsA("LuaSourceContainer") then return s end
	end
	return nil
end
local changed = {}
for _, p in ipairs(PATCHES) do
	local s = script(p[1])
	if not s then
		warn("[mines] " .. p[1] .. " not found, nothing changed")
		return
	end
	local text = changed[s] or s.Source
	local from, to = p[2], p[3]
	if UNDO then from, to = to, from end
	local done = #to > #from and text:find(to, 1, true) or (#to < #from and not text:find(from, 1, true))
	if not done then
		local a, b = text:find(from, 1, true)
		if not a or text:find(from, b + 1, true) then
			warn("[mines] " .. p[1] .. " is written differently in this file, nothing changed: " .. from:sub(1, 60))
			return
		end
		text = text:sub(1, a - 1) .. to .. text:sub(b + 1)
	end
	changed[s] = text
end
for s, text in pairs(changed) do
	if s.Source ~= text then s.Source = text end
end
local home = RS:FindFirstChild("Mines")
if UNDO then
	if home then home:Destroy() end
	for _, f in ipairs(FILES) do
		local s = PLACES[f[1]] and f[1] ~= "ReplicatedStorage" and PLACES[f[1]]:FindFirstChild(f[3])
		if s then s:Destroy() end
	end
	print("[mines] taken out again")
	return
end
if not home then
	home = Instance.new("Folder")
	home.Name = "Mines"
	home.Parent = RS
end
for _, f in ipairs(FILES) do
	local at = f[1] == "ReplicatedStorage" and home or PLACES[f[1]]
	local s = at:FindFirstChild(f[3])
	if s and s.ClassName ~= f[2] then
		s:Destroy()
		s = nil
	end
	if not s then
		s = Instance.new(f[2])
		s.Name = f[3]
		s.Parent = at
	end
	s.Source = f[4]
end
print("[mines] code is in: " .. #FILES .. " scripts, " .. #PATCHES .. " places changed in older ones")

-- 18_living_roof.lua: the roof of lights that sparkles and moves (tools/roof.py builds this). No uploads. Edit mode; safe to run again.
-- It may run before or after 14 to 16 and the sea's installer: Below and BelowClient are changed only at their marked lines.
-- Undo: _G.BelowUndo = true, then run again.
--@BASE
local Starter = game:GetService("StarterPlayer").StarterPlayerScripts
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local NEW = {
	BelowStars = [==[@STARS]==],
	BelowWalls = [==[@WALLS]==],
}
local ROOF = [==[@ROOFLUA]==]
local BLOCK = [==[@BLOCK]==]
local CLIENT = { -- old text, new text
	{ [==[@OLD1]==], [==[@NEW1]==] },
	{ [==[@OLD2]==], [==[@NEW2]==] },
}
local lib = assert(ServerStorage:FindFirstChild("BelowLibrary"), "no BelowLibrary")
local data = assert(RS:FindFirstChild("Below"), "no Below")
local roof = assert(RS:FindFirstChild("BelowRoof"), "no BelowRoof")
local client = assert(Starter:FindFirstChild("BelowClient"), "no BelowClient")
local function trim(s) return (string.gsub(string.gsub(s, "^\n", ""), "\n$", "")) end
local function swap(src, old, new, what)
	old, new = trim(old), trim(new)
	local is, was = string.find(src, new, 1, true), string.find(src, old, 1, true)
	if is and (not was or #new > #old) then return src end -- done already (the longer text may hold the shorter one)
	local a = assert(string.find(src, old, 1, true), "line not found: " .. what)
	assert(not string.find(src, old, a + 1, true), "line found twice: " .. what)
	return src:sub(1, a - 1) .. new .. src:sub(a + #old)
end
local function block(src, new) -- the part Roof = { ... } of Below
	local a = assert(string.find(src, "\n\tRoof = {", 1, true), "no Roof in Below")
	local _, b = string.find(src, "\n\t},", a, true)
	return src:sub(1, a) .. trim(new) .. src:sub(assert(b) + 1), src:sub(a + 1, b)
end
local kept = lib:FindFirstChild("RoofKept")
local d, c = data.Source:gsub("\r\n", "\n"), client.Source:gsub("\r\n", "\n")
if undo then
	if not kept then log("nothing to take back") return done("LivingRoof") end
	data.Source = block(d, kept.Block.Value)
	for i, p in CLIENT do c = swap(c, p[2], p[1], "client " .. i) end
	client.Source, roof.Source = c, kept.Roof.Value
	for name in NEW do local s = RS:FindFirstChild(name) if s then s.Parent = nil end end
	kept.Parent = nil
	log("the old roof is back")
	return done("LivingRoof")
end
-- all changes are made in the air first: if a line is missing, nothing is touched
local newData, oldBlock = block(d, BLOCK)
for i, p in CLIENT do c = swap(c, p[1], p[2], "client " .. i) end
for name, src in { Below = newData, BelowClient = c, BelowRoof = ROOF, BelowStars = NEW.BelowStars, BelowWalls = NEW.BelowWalls } do
	local f, e = loadstring(src, name)
	assert(f, e)
end
if not kept then
	kept = Instance.new("Folder")
	kept.Name = "RoofKept"
	for name, text in { Block = oldBlock, Roof = roof.Source } do
		local v = Instance.new("StringValue")
		v.Name, v.Value, v.Parent = name, text, kept
	end
	kept.Parent = lib
end
for name, src in NEW do
	local s = RS:FindFirstChild(name) or Instance.new("ModuleScript")
	s.Name, s.Source, s.Parent = name, trim(src) .. "\n", RS
end
data.Source, client.Source, roof.Source = newData, c, trim(ROOF) .. "\n"
log("living roof laid: 5 scripts")
return done("LivingRoof")

-- Elysium: the sea rests where a diver cannot see it (diving's half; the sea's half is c335face, PR 71).
-- Run in Edit mode, over the diving install of Jan 1 (fd580235). Safe to run twice; the newer full diving installer runs over it.
-- It changes one script, ReplicatedStorage.Diving.DiveLook, by three small pieces and nothing else. The script as it was: ServerStorage.DiveSeaRestBackup (to undo, put its Source back).
local HUNKS = {
	{ [==[
function Look.step(dt: number, under: boolean]==], [==[
-- The drawn sea only needs to move as far as a diver sees: SeaRender reads how many studs that is, and does the whole sea again when it is gone.
local drawn: Instance? -- kept: a cave takes it out of the world while it still has to be told
local told: number?
local function tellSea(sight: number?)
	sight = sight and math.ceil(sight / 10) * 10
	local found = workspace:FindFirstChild("ClientSea")
	if sight == told and (not sight or not found or found == drawn) then
		return
	end
	drawn, told = found or drawn, sight
	if drawn then
		drawn:SetAttribute("Diver", sight)
	end
end

function Look.step(dt: number, under: boolean]==] },
	{ [==[
ownShare else 0)
	if not under or inner then
]==], [==[
ownShare else 0)
	if not under or inner then
		tellSea(nil)
]==] },
	{ [==[
Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = fog, from, sight
]==], [==[
Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = fog, from, sight
	tellSea(sight)
]==] },
}
local set = game:GetService("ReplicatedStorage"):FindFirstChild("Diving")
local look = set and set:FindFirstChild("DiveLook")
assert(look, "no ReplicatedStorage.Diving.DiveLook: the diving install of Jan 1 comes first")
local src = look.Source:gsub("\r\n", "\n")
if string.find(src, "tellSea(sight)", 1, true) then
	print("[DiveSeaRest] already there, nothing changed")
	return "already there"
end
for i, h in ipairs(HUNKS) do -- all found first, or nothing is touched
	local at, last = string.find(src, h[1], 1, true)
	assert(at, "piece " .. i .. " not found, nothing changed")
	assert(not string.find(src, h[1], last + 1, true), "piece " .. i .. " found twice, nothing changed")
	src = src:sub(1, at - 1) .. h[2] .. src:sub(last + 1)
end
local ServerStorage = game:GetService("ServerStorage")
if not ServerStorage:FindFirstChild("DiveSeaRestBackup") then
	local copy = look:Clone()
	copy.Name = "DiveSeaRestBackup"
	copy.Parent = ServerStorage
end
look.Source = src
print("[DiveSeaRest] done: DiveLook, 3 pieces")
return "done"

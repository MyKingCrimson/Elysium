-- Purpose: story people and quest spots of Hearthholm stand in the village that is in the game now, not inside its hill;
--   people on a hand-placed post stand on the real ground.
--   Studio, EDIT mode, once; safe to run again. In the repo already: the next install_lore.lua brings it too.
-- Dependencies: ServerScriptService.NpcService, ServerStorage.Lore.LoreConfig. Report: ServerStorage.HeadFixReport.
local report = {}
local RS = { FindFirstChild = function(_, name)
	return if name == "LoreConfig" then game:GetService("ServerStorage").Lore:FindFirstChild(name) else game:GetService("ServerScriptService"):FindFirstChild(name)
end }
local PATCHES = {
	{ [=[
LoreConfig]=], [=[
	RetryAnchorTimes = 6,
]=], [=[
replace]=], [=[
	RetryAnchorTimes = 6,
	PostRayUp = 5.9, -- a hand-placed post lower than a person under the real ground is lifted onto it
	-- The village that stands until the new Hearthholm comes: its hill covers the Hearthholm marker, so the places get spots of
	-- their own (x, just above the ground, z). Used only while that hill (Part) is there; a marker of the place's name still wins.
	Interim = {
		Village = "Hearthholm", Part = "Rise",
		Places = {
			["hearthholm.green"] = { -3046, 209.8, 1948 },
			["hearthholm.tavern"] = { -3053, 209.3, 1981.6 },
			["hearthholm.shrine_aranyi"] = { -3027, 214, 1927 },
			["hearthholm.smithy"] = { -3103, 209.9, 1933 },
			["hearthholm.mansion"] = { -3015, 209, 1842 },
			["hearthholm.graveyard"] = { -3015, 209.1, 1825 },
			["hearthholm.carriage"] = { -3106, 209.7, 1998 },
			["hearthholm.keep_gate"] = { -2848, 243, 1917 }, -- before the boarded gate on the hill
			["hearthholm.keep_side_door"] = { -2860.5, 243, 1893 },
			["gilded_path.vessina_road"] = { -3100, 209, 1890 },
		},
		Nudge = { smith = { 0, 0, -3.2 } }, -- off his post: a pillar of the forge stands right in front of it
	},
]=] },
	{ [=[
NpcService]=], [=[
	for _, name in ipairs(place.anchors) do
		local p = anchorPosition(name)
]=], [=[
replace]=], [=[
	local spare = oldVillage() and CFG.Interim.Places[placeId]
	if spare then
		local pos = Vector3.new(spare[1], spare[2], spare[3])
		placeCache[placeId], exactPlace[placeId] = pos, true
		return pos
	end
	for _, name in ipairs(place.anchors) do
		local p = anchorPosition(name)
]=] },
	{ [=[
NpcService]=], [=[
-- Which places the map marks itself: conditions `marked` / `notMarked` read it.
]=], [=[
replace]=], [=[
-- Is the village still the one with the hill over its marker (Config.Npc.Interim)?
local function oldVillage(): boolean
	local map = workspace:FindFirstChild("ElysiumMap")
	local villages = map and map:FindFirstChild("RemakeVillages")
	local village = villages and villages:FindFirstChild(CFG.Interim.Village)
	return village ~= nil and village:FindFirstChild(CFG.Interim.Part) ~= nil
end

-- Which places the map marks itself: conditions `marked` / `notMarked` read it.
]=] },
	{ [=[
NpcService]=], [=[
	if post then
		return post
	end
	local base]=], [=[
replace]=], [=[
	if post then
		local nudge = oldVillage() and CFG.Interim.Nudge[id]
		local at = post.Position + (if nudge then Vector3.new(nudge[1], nudge[2], nudge[3]) else Vector3.zero)
		return post.Rotation + groundAt(at, true, CFG.PostRayUp)
	end
	local base]=] },
	{ [=[
NpcService]=], [=[
local function groundAt(pos: Vector3, exact: boolean?): Vector3
]=], [=[
replace]=], [=[
local function groundAt(pos: Vector3, exact: boolean?, rayUp: number?): Vector3
]=] },
	{ [=[
NpcService]=], [=[
Vector3.new(0, exact and CFG.ExactRayUp or CFG.GroundRayUp, 0)]=], [=[
replace]=], [=[
Vector3.new(0, rayUp or (exact and CFG.ExactRayUp) or CFG.GroundRayUp, 0)]=] },
}
for i, p in ipairs(PATCHES) do
	local module = RS:FindFirstChild(p[1])
	local src = module and module.Source or ""
	local a, b = string.find(src, p[2], 1, true)
	if string.find(src, p[4], 1, true) then
		table.insert(report, i .. " already in")
	elseif not a then
		table.insert(report, i .. " ANCHOR NOT FOUND in " .. p[1])
	else
		module.Source = string.sub(src, 1, if p[3] == "after" then b else a - 1) .. p[4] .. string.sub(src, if p[3] == "before" then a else b + 1)
		table.insert(report, i .. " patched " .. p[1])
	end
end
local out = game:GetService("ServerStorage"):FindFirstChild("HeadFixReport") or Instance.new("StringValue")
out.Name, out.Value, out.Parent = "HeadFixReport", table.concat(report, "\n"), game:GetService("ServerStorage")

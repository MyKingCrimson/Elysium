-- Elysium playtest: far trees the haze hides are let go (one script, StarterPlayerScripts.ForestLOD). Edit mode, no uploads, safe to run again.
-- MODE "check" changes nothing, "install", "undo" puts the old text back.
local MODE = "check"
if game:GetService("RunService"):IsRunning() then return "stopped, end Play first" end
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "stopped, not the playtest file: " .. game.Name end
local home = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
local at: any = home and home:FindFirstChild("ForestLOD")
if not at then return "stopped, nothing changed: no ForestLOD" end
local EDITS = {
	{ [==[
-- 5 = far groves: trees of one kind that stand together share one wide crown (Lighting.TreeGrove, studs; 0 = off).]==], [==[
-- 5 = far groves: trees of one kind that stand together share one wide crown (Lighting.TreeGrove, studs; 0 = off).
-- 6 = nothing: from Lighting.TreeGone studs on (0 = off) the haze hides a grove whole. Without it every wood once visited stood there for good, thousands of parts behind the haze.]==] },
	{ [==[
local CONFIG = { near = 95, far = 420, horizon = 1300, crownOnly = 3000, grove = 3800, cell = 120, storey = 40, overlap = 0.88, fade = 0.7, jitter = 40, perFrame = 250, nearQuality = 2,]==], [==[
local CONFIG = { near = 95, far = 420, horizon = 1300, crownOnly = 2200, grove = 3000, gone = 5500, cell = 120, storey = 40, overlap = 0.88, fade = 0.7, jitter = 40, perFrame = 250, nearQuality = 2,]==] },
	{ [==[
	s = {}]==], [==[
	s = {}
	if level == 6 then
		e.sets[level] = s
		return s
	end]==] },
	{ [==[
		for l = 0, 5 do if l ~= e.level then show(e, l, 0) end end]==], [==[
		for l = 0, 6 do if l ~= e.level then show(e, l, 0) end end]==] },
	{ [==[
for _, n in { "TreeGrove", "TreeNear", "TreeFar" } do]==], [==[
for _, n in { "TreeGrove", "TreeGone", "TreeNear", "TreeFar" } do]==] },
	{ [==[
		if cam and (cam.CFrame.Position - g.at).Magnitude > edge * (if e.level == 5 then CONFIG.overlap else 1) then return 5 end]==], [==[
		local away = if cam then (cam.CFrame.Position - g.at).Magnitude else 0
		local gone: number = setting.TreeGone or CONFIG.gone
		if gone > edge and away > gone * (if e.level == 6 then 0.95 else 1) then return 6 end
		if away > edge * (if e.level >= 5 then CONFIG.overlap else 1) then return 5 end]==] },
}
local text, todo = at.Source, 0
for i, e in EDITS do
	local from, to = e[1], e[2]
	if MODE == "undo" then from, to = to, from end
	local there = string.find(text, to, 1, true) and (MODE == "undo" or not string.find(from, to, 1, true))
	if there and not (MODE == "undo" and string.find(text, from, 1, true)) then continue end
	local a, b = string.find(text, from, 1, true)
	if not a then return "stopped, nothing changed: text " .. i .. " is not in ForestLOD" end
	text, todo = string.sub(text, 1, a - 1) .. to .. string.sub(text, b + 1), todo + 1
end
if MODE == "check" then return "ready: " .. todo .. " of " .. #EDITS .. " texts to change" end
if todo > 0 then game:GetService("ScriptEditorService"):UpdateSourceAsync(at, function() return text end) end
return MODE .. ": " .. todo .. " texts changed, ForestLOD has " .. #at.Source .. " characters"
